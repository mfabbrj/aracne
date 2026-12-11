import AppKit
import QuartzCore
import SpiderCore
import SpiderRender

/// CALayer that draws through a closure, with implicit animations disabled.
final class DrawLayer: CALayer {
    var drawer: ((CGContext) -> Void)?
    override init() {
        super.init()
        contentsFormat = .RGBA8Uint   // 8-bit backing store: half the memory traffic of the default on wide-gamut screens
    }
    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { super.init(coder: coder) }
    override func draw(in ctx: CGContext) { drawer?(ctx) }
    override func action(forKey event: String) -> CAAction? { NSNull() }
}

final class StrandLayer: CAShapeLayer {
    override func action(forKey event: String) -> CAAction? { NSNull() }
}

protocol OverlayInteractionDelegate: AnyObject {
    func overlayMouseDown(at p: Vec2)
    func overlayMouseDragged(to p: Vec2)
    func overlayMouseUp(at p: Vec2)
    func overlayMouseMoved(at p: Vec2)
    func overlayRightMouseDown(at p: Vec2, event: NSEvent, view: NSView)
}

/// Layer-hosting view that renders the part of the scene falling on its display.
/// Each visual element has its own small layer, redrawn only when it changes, so the
/// full-screen surface itself is never repainted.
final class OverlayView: NSView {
    weak var interaction: OverlayInteractionDelegate?
    private let root = CALayer()
    private let webLayer = DrawLayer()
    private let spiderLayer = DrawLayer()
    private let emoteLayer = DrawLayer()
    private let hudLayer = CATextLayer()
    private let strandHalo = StrandLayer()
    private let strand = StrandLayer()
    private let sacLayer = DrawLayer()
    private var lastSac: EggSac?
    private let lingThreads = StrandLayer()
    private let lingLegs = StrandLayer()
    private let lingBodies = StrandLayer()
    private var litterLayers: [Int: DrawLayer] = [:]
    private var trophyLayers: [String: DrawLayer] = [:]
    private let trailLayers = [StrandLayer(), StrandLayer(), StrandLayer()]
    private var lastTrailRevision = -1
    private var lastTrailTime = 0.0
    private var insectLayers: [Int: DrawLayer] = [:]
    private var exuviaLayers: [UUID: DrawLayer] = [:]
    private var lastSpiderKey: [Int32] = []
    private var lastSpiderLook: (SpiderStyle, SpiderLook, SpiderExpression, Bool)?
    private var insectDrawnAt: [Int: CFTimeInterval] = [:]
    private var lastWebRevision = -1
    private var lastWebOpacity = -1.0
    private var lastWebBounds = CGRect.zero
    /// Global (AppKit) origin of this view's display.
    var screenOrigin: CGPoint = .zero
    /// Draws a second spider on top of the main view; never takes mouse events.
    var passive = false

    override func hitTest(_ point: NSPoint) -> NSView? { passive ? nil : super.hitTest(point) }

    override init(frame: NSRect) {
        super.init(frame: frame)
        layer = root
        wantsLayer = true
        root.isGeometryFlipped = false
        root.actions = ["sublayers": NSNull()]
        hudLayer.fontSize = 12
        hudLayer.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
        hudLayer.foregroundColor = CGColor(gray: 1, alpha: 1)
        hudLayer.backgroundColor = CGColor(gray: 0.08, alpha: 0.72)
        hudLayer.cornerRadius = 9
        hudLayer.alignmentMode = .center
        hudLayer.actions = ["contents": NSNull(), "position": NSNull(), "bounds": NSNull(), "hidden": NSNull()]
        for (l, z) in [(webLayer, 0.0), (sacLayer, 1.5), (spiderLayer, 4.0), (emoteLayer, 7.0), (hudLayer, 8.0)] as [(CALayer, CGFloat)] {
            l.zPosition = z
            l.isHidden = true
            root.addSublayer(l)
        }
        for s in [strandHalo, strand] {
            s.zPosition = 3
            s.fillColor = nil
            s.lineCap = .round
            root.addSublayer(s)
        }
        strandHalo.strokeColor = CGColor(gray: 0, alpha: 0.18)
        strandHalo.lineWidth = 1.5
        strand.strokeColor = CGColor(srgbRed: 0.97, green: 0.97, blue: 1, alpha: 0.75)
        strand.lineWidth = 0.6
        for (s, z) in [(lingThreads, 3.5), (lingLegs, 3.6), (lingBodies, 3.7)] as [(StrandLayer, CGFloat)] {
            s.zPosition = z
            s.lineCap = .round
            root.addSublayer(s)
        }
        lingThreads.fillColor = nil
        lingThreads.strokeColor = CGColor(srgbRed: 0.97, green: 0.97, blue: 1, alpha: 0.7)
        lingThreads.lineWidth = 0.5
        lingLegs.fillColor = nil
        lingLegs.strokeColor = CGColor(srgbRed: 0.22, green: 0.16, blue: 0.12, alpha: 0.95)
        lingLegs.lineWidth = 0.55
        for (k, l) in trailLayers.enumerated() {
            l.zPosition = 0.5
            l.fillColor = nil
            l.lineCap = .round
            l.lineJoin = .round
            l.lineWidth = 0.5
            l.strokeColor = CGColor(srgbRed: 0.97, green: 0.97, blue: 1, alpha: [0.42, 0.28, 0.15][k])
            root.addSublayer(l)
        }
        lingBodies.fillColor = CGColor(srgbRed: 0.30, green: 0.22, blue: 0.16, alpha: 1)
        lingBodies.strokeColor = CGColor(gray: 1, alpha: 0.35)
        lingBodies.lineWidth = 0.4
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func updateContentsScale(_ scale: CGFloat) {
        for l in [root, webLayer, sacLayer, spiderLayer, emoteLayer, hudLayer, strand, strandHalo, lingThreads, lingLegs, lingBodies] { l.contentsScale = scale }
        lastSac = nil
        for l in insectLayers.values { l.contentsScale = scale }
        for l in Array(litterLayers.values) + Array(trophyLayers.values) { l.contentsScale = scale; l.setNeedsDisplay() }
        for l in trailLayers { l.contentsScale = scale }
        for l in exuviaLayers.values { l.contentsScale = scale }
        lastWebRevision = -1
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        guard !passive else { return }
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
    }

    // MARK: Rendering

    private func local(_ r: Rect) -> CGRect {
        CGRect(x: r.minX - screenOrigin.x, y: r.minY - screenOrigin.y, width: r.width, height: r.height)
    }

    private var visibleGlobal: Rect {
        Rect(x: screenOrigin.x, y: screenOrigin.y, width: bounds.width, height: bounds.height)
    }

    func render(world: World, webOpacity: Double, showShadow: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let scale = layer?.contentsScale ?? 2
        let vis = visibleGlobal.insetBy(-200)

        // Spider.
        let pose = world.pose
        let ext = pose.extent + (showShadow ? 25 * pose.scale : 4)
        let spiderRect = Rect(x: pose.position.x - ext, y: pose.position.y - ext, width: 2 * ext, height: 2 * ext)
        if spiderRect.intersects(vis) {
            // Redraw only when the picture would change.
            let key = pose.drawKey()
            let look = (pose.style, pose.look, pose.expression, showShadow)
            let same = key == lastSpiderKey && lastSpiderLook.map { $0.0 == look.0 && $0.1 == look.1 && $0.2 == look.2 && $0.3 == look.3 } == true
            if !same || spiderLayer.isHidden || spiderLayer.contentsScale != scale {
                lastSpiderKey = key
                lastSpiderLook = look
                spiderLayer.isHidden = false
                spiderLayer.frame = local(spiderRect)
                spiderLayer.contentsScale = scale
                spiderLayer.drawer = { ctx in
                    ctx.translateBy(x: -spiderRect.minX, y: -spiderRect.minY)
                    SpiderRenderer.draw(pose, in: ctx, shadow: showShadow)
                }
                spiderLayer.setNeedsDisplay()
            }
        } else {
            spiderLayer.isHidden = true
        }

        // Emotion above the spider, then the game indicator above that.
        let lift = 38 * pose.scale + 16
        let emoteSize = 16 * min(max(pose.scale, 0.9), 1.5)
        if let em = world.emote {
            let c = pose.position + Vec2(0, lift)
            let r = Rect(x: c.x - emoteSize * 2, y: c.y - emoteSize * 2, width: emoteSize * 4, height: emoteSize * 4)
            if r.intersects(vis) {
                emoteLayer.isHidden = false
                emoteLayer.frame = local(r)
                emoteLayer.contentsScale = scale
                let pixel = pose.style == .pixel ? pose.look.pixelSize : 0
                emoteLayer.opacity = Float(em.visibility)
                emoteLayer.drawer = { ctx in
                    ctx.translateBy(x: -r.minX, y: -r.minY)
                    EmoteRenderer.draw(em, at: c, size: emoteSize, pixel: pixel, in: ctx)
                }
                emoteLayer.setNeedsDisplay()
            } else { emoteLayer.isHidden = true }
        } else if !emoteLayer.isHidden {
            emoteLayer.isHidden = true
        }
        // While hiding, the score box would give the spider away.
        if let g = world.game, !g.hidden {
            let text = g.kind == .hide
                ? "\(g.kind.localizedName)  ·  \(g.found)/\(g.round)  ·  \(tr("punti", "points")): \(g.score)"
                : "\(g.kind.localizedName)  ·  \(Int(g.remaining.rounded(.up))) s  ·  \(g.kind == .lure || g.kind == .rush ? tr("prese", "catches") : tr("punti", "points")): \(g.score)"
            let c = pose.position + Vec2(0, lift + emoteSize * 2 + 14)
            let w = 210.0, h = 20.0
            let r = Rect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h)
            hudLayer.isHidden = !r.intersects(vis)
            hudLayer.frame = local(r)
            if (hudLayer.string as? String) != text { hudLayer.string = text }
        } else if !hudLayer.isHidden {
            hudLayer.isHidden = true
        }

        // Web (redrawn only when the simulation changed it).
        if let web = world.web, web.bounds.insetBy(-10).intersects(vis) {
            let wb = web.bounds.insetBy(-6)
            let frame = local(wb)
            webLayer.isHidden = false
            if web.revision != lastWebRevision || webOpacity != lastWebOpacity || frame != lastWebBounds {
                lastWebRevision = web.revision
                lastWebOpacity = webOpacity
                lastWebBounds = frame
                webLayer.frame = frame
                webLayer.contentsScale = scale
                webLayer.drawer = { ctx in
                    ctx.translateBy(x: -wb.minX, y: -wb.minY)
                    WebRenderer.draw(web, opacity: webOpacity, in: ctx)
                }
                webLayer.setNeedsDisplay()
            }
        } else if !webLayer.isHidden {
            webLayer.isHidden = true
            webLayer.contents = nil
            lastWebRevision = -1
        }

        // Silk strands (thread being laid, dragline).
        let path = CGMutablePath()
        if let silk = world.activeSilk {
            path.move(to: CGPoint(x: silk.from.x - screenOrigin.x, y: silk.from.y - screenOrigin.y))
            path.addLine(to: CGPoint(x: silk.to.x - screenOrigin.x, y: silk.to.y - screenOrigin.y))
        }
        if let s = world.lureString {
            path.move(to: CGPoint(x: s.from.x - screenOrigin.x, y: s.from.y - screenOrigin.y))
            path.addLine(to: CGPoint(x: s.to.x - screenOrigin.x, y: s.to.y - screenOrigin.y))
        }
        if let a = world.draglineAnchor {
            let b = world.spinneretsPosition
            path.move(to: CGPoint(x: a.x - screenOrigin.x, y: a.y - screenOrigin.y))
            path.addLine(to: CGPoint(x: b.x - screenOrigin.x, y: b.y - screenOrigin.y))
        }
        strand.path = path
        strandHalo.path = path
        strand.opacity = Float(max(webOpacity, 0.5))
        strandHalo.opacity = strand.opacity

        renderInsects(world: world, vis: vis, scale: scale)
        renderExuviae(world: world, vis: vis, scale: scale)
        renderBrood(world: world, vis: vis, scale: scale)
        renderDetails(world: world, vis: vis, scale: scale)
        CATransaction.commit()
    }

    private func renderDetails(world: World, vis: Rect, scale: CGFloat) {
        // Litter in the web: drawn once, moved and turned with the layer transform.
        var alive = Set<Int>()
        for item in world.litter where vis.insetBy(-12).contains(item.position) {
            alive.insert(item.id)
            let l = litterLayers[item.id] ?? {
                let l = DrawLayer()
                l.contentsScale = scale
                l.zPosition = 2
                l.bounds = CGRect(x: 0, y: 0, width: 22, height: 22)
                let kind = item.kind, seed = item.seed
                l.drawer = { ctx in
                    ctx.translateBy(x: 11, y: 11)
                    DetailRenderer.drawLitter(kind: kind, seed: seed, in: ctx)
                }
                root.addSublayer(l)
                l.setNeedsDisplay()
                litterLayers[item.id] = l
                return l
            }()
            l.position = CGPoint(x: item.position.x - screenOrigin.x, y: item.position.y - screenOrigin.y)
            l.setAffineTransform(CGAffineTransform(rotationAngle: item.angle))
            l.opacity = item.falling ? 0.9 : 1
        }
        for (id, l) in litterLayers where !alive.contains(id) { l.removeFromSuperlayer(); litterLayers[id] = nil }

        // Trophies: static, redrawn only when they appear.
        var keep = Set<String>()
        for t in world.trophies where DetailRenderer.trophyBounds(t).intersects(vis) {
            let key = "\(t.species.rawValue)@\(Int(t.anchor.x)),\(Int(t.anchor.y))"
            keep.insert(key)
            guard trophyLayers[key] == nil else { continue }
            let b = DetailRenderer.trophyBounds(t)
            let l = DrawLayer()
            l.contentsScale = scale
            l.zPosition = 1.2
            l.frame = local(b)
            l.drawer = { ctx in
                ctx.translateBy(x: -b.minX, y: -b.minY)
                DetailRenderer.drawTrophy(t, in: ctx)
            }
            root.addSublayer(l)
            l.setNeedsDisplay()
            trophyLayers[key] = l
        }
        for (k, l) in trophyLayers where !keep.contains(k) { l.removeFromSuperlayer(); trophyLayers[k] = nil }

        // Trails: rebuilt when a point is added or removed, and every few seconds as they age.
        if world.trailRevision != lastTrailRevision || world.simTime - lastTrailTime > 3 {
            lastTrailRevision = world.trailRevision
            lastTrailTime = world.simTime
            let paths = DetailRenderer.trailPaths(world.trail, now: world.simTime, origin: screenOrigin)
            for (k, l) in trailLayers.enumerated() { l.path = paths[k] }
        }
        let fade = Float(world.trailFade)
        if abs(trailLayers[0].opacity - fade) > 0.02 || (fade == 1 && trailLayers[0].opacity != 1) {
            for l in trailLayers { l.opacity = fade }
        }
    }

    private func renderBrood(world: World, vis: Rect, scale: CGFloat) {
        if let sac = world.save.eggSac, BroodRenderer.sacBounds(sac).intersects(vis) {
            if sac != lastSac || sacLayer.isHidden {
                lastSac = sac
                let b = BroodRenderer.sacBounds(sac)
                sacLayer.isHidden = false
                sacLayer.frame = local(b)
                sacLayer.contentsScale = scale
                sacLayer.drawer = { ctx in
                    ctx.translateBy(x: -b.minX, y: -b.minY)
                    BroodRenderer.drawSac(sac, in: ctx)
                }
                sacLayer.setNeedsDisplay()
            }
        } else if !sacLayer.isHidden {
            sacLayer.isHidden = true
            sacLayer.contents = nil
            lastSac = nil
        }
        if world.spiderlings.isEmpty {
            if lingBodies.path != nil { lingBodies.path = nil; lingLegs.path = nil; lingThreads.path = nil }
            return
        }
        let p = BroodRenderer.spiderlingPaths(world.spiderlings.filter { vis.insetBy(-40).contains($0.position) }, origin: screenOrigin)
        lingBodies.path = p.bodies
        lingLegs.path = p.legs
        lingThreads.path = p.threads
    }

    private func renderInsects(world: World, vis: Rect, scale: CGFloat) {
        var alive = Set<Int>()
        for ins in world.insects {
            let ext = ins.species.size * 2.2 + (ins.species == .firefly ? 12 : 0)
            let r = Rect(x: ins.position.x - ext, y: ins.position.y - ext, width: 2 * ext, height: 2 * ext)
            guard r.intersects(vis) else { continue }
            alive.insert(ins.id)
            let layer = insectLayers[ins.id] ?? {
                let l = DrawLayer()
                l.contentsScale = scale
                root.addSublayer(l)
                insectLayers[ins.id] = l
                return l
            }()
            layer.zPosition = ins.isStuck ? 2 : 5
            layer.frame = local(r)                       // the layer follows the insect every frame…
            // …but its picture (wings, struggle, glow) is redrawn at most ~30 times a second.
            let now = CACurrentMediaTime()
            if now - (insectDrawnAt[ins.id] ?? 0) >= 1.0 / 32 {
                insectDrawnAt[ins.id] = now
                let snapshot = ins
                layer.drawer = { ctx in
                    ctx.translateBy(x: -r.minX, y: -r.minY)
                    InsectRenderer.draw(snapshot, in: ctx)
                }
                layer.setNeedsDisplay()
            }
        }
        for (id, l) in insectLayers where !alive.contains(id) {
            l.removeFromSuperlayer()
            insectLayers[id] = nil
            insectDrawnAt[id] = nil
        }
    }

    private func renderExuviae(world: World, vis: Rect, scale: CGFloat) {
        var alive = Set<UUID>()
        for e in world.exuviae {
            let ext = e.pose.extent
            let r = Rect(x: e.pose.position.x - ext, y: e.pose.position.y - ext, width: 2 * ext, height: 2 * ext)
            guard r.intersects(vis) else { continue }
            alive.insert(e.id)
            if exuviaLayers[e.id] == nil {
                let l = DrawLayer()
                l.contentsScale = scale
                l.zPosition = 1
                l.frame = local(r)
                let pose = e.pose
                l.drawer = { ctx in
                    ctx.translateBy(x: -r.minX, y: -r.minY)
                    SpiderRenderer.draw(pose, in: ctx, shadow: false)
                }
                root.addSublayer(l)
                l.setNeedsDisplay()
                exuviaLayers[e.id] = l
            }
            exuviaLayers[e.id]?.opacity = Float(e.opacity)
        }
        for (id, l) in exuviaLayers where !alive.contains(id) {
            l.removeFromSuperlayer()
            exuviaLayers[id] = nil
        }
    }

    /// Drops all drawn content (used when hidden to free backing stores).
    func clear() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        spiderLayer.isHidden = true
        spiderLayer.contents = nil
        webLayer.isHidden = true
        webLayer.contents = nil
        sacLayer.isHidden = true
        sacLayer.contents = nil
        lastSac = nil
        lingBodies.path = nil; lingLegs.path = nil; lingThreads.path = nil
        litterLayers.values.forEach { $0.removeFromSuperlayer() }
        litterLayers.removeAll()
        trophyLayers.values.forEach { $0.removeFromSuperlayer() }
        trophyLayers.removeAll()
        trailLayers.forEach { $0.path = nil }
        lastTrailRevision = -1
        strand.path = nil
        strandHalo.path = nil
        insectLayers.values.forEach { $0.removeFromSuperlayer() }
        insectLayers.removeAll()
        exuviaLayers.values.forEach { $0.removeFromSuperlayer() }
        exuviaLayers.removeAll()
        lastWebRevision = -1
        CATransaction.commit()
    }

    // MARK: Mouse

    private func global(_ e: NSEvent) -> Vec2 {
        guard let w = window else { return .zero }
        let p = w.convertPoint(toScreen: e.locationInWindow)
        return Vec2(Double(p.x), Double(p.y))
    }

    override func mouseDown(with e: NSEvent) { interaction?.overlayMouseDown(at: global(e)) }
    override func mouseDragged(with e: NSEvent) { interaction?.overlayMouseDragged(to: global(e)) }
    override func mouseUp(with e: NSEvent) { interaction?.overlayMouseUp(at: global(e)) }
    override func mouseMoved(with e: NSEvent) { interaction?.overlayMouseMoved(at: global(e)) }
    override func rightMouseDown(with e: NSEvent) { interaction?.overlayRightMouseDown(at: global(e), event: e, view: self) }
}
