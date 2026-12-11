import CoreGraphics
import Foundation
import SpiderCore

/// Procedural insects. Each species has its own silhouette, wings and coloring.
public enum InsectRenderer {

    struct Look {
        var body: RGBA
        var head: RGBA
        var wing: RGBA
        var wingVein: RGBA
        var bodyLength: Double      // in units of species.size
        var wingLength: Double
        var wingWidth: Double
        var broadWings: Bool        // moths and butterflies: wide wings
        var legLength: Double = 0.42
        var stripes: RGBA? = nil    // abdomen bands (wasp)
        var wingTip: RGBA? = nil    // dark wingtips (butterfly)
        var beetle = false          // domed spotted wing cases (ladybird)
        var tails = false           // three tail filaments (mayfly)
        var fourWings = false       // dragonfly
        var bodyWidth = 0.26
        var spots = true            // ladybird spots on the wing cases
        var mandibles = false       // stag beetle "antlers"
        var eyeSpots = false        // peacock moth
    }

    static func look(_ s: InsectSpecies) -> Look {
        switch s {
        case .gnat:
            return Look(body: RGBA(0.45, 0.33, 0.18), head: RGBA(0.75, 0.25, 0.12), wing: RGBA(0.9, 0.92, 1, 0.35),
                        wingVein: RGBA(0.4, 0.4, 0.45, 0.4), bodyLength: 1, wingLength: 0.9, wingWidth: 0.35, broadWings: false)
        case .mosquito:
            return Look(body: RGBA(0.30, 0.27, 0.24), head: RGBA(0.2, 0.18, 0.16), wing: RGBA(0.9, 0.9, 0.95, 0.3),
                        wingVein: RGBA(0.35, 0.33, 0.3, 0.45), bodyLength: 1, wingLength: 0.75, wingWidth: 0.18, broadWings: false, legLength: 0.9)
        case .housefly:
            return Look(body: RGBA(0.18, 0.18, 0.19), head: RGBA(0.45, 0.12, 0.08), wing: RGBA(0.85, 0.88, 0.95, 0.38),
                        wingVein: RGBA(0.25, 0.25, 0.28, 0.5), bodyLength: 1, wingLength: 0.75, wingWidth: 0.32, broadWings: false)
        case .moth:
            return Look(body: RGBA(0.62, 0.55, 0.42), head: RGBA(0.55, 0.48, 0.36), wing: RGBA(0.78, 0.71, 0.56, 0.95),
                        wingVein: RGBA(0.45, 0.38, 0.28, 0.6), bodyLength: 0.8, wingLength: 0.75, wingWidth: 0.42, broadWings: true)
        case .hawkMoth:
            return Look(body: RGBA(0.42, 0.36, 0.30), head: RGBA(0.38, 0.32, 0.26), wing: RGBA(0.52, 0.44, 0.36, 0.97),
                        wingVein: RGBA(0.86, 0.55, 0.22, 0.85), bodyLength: 0.85, wingLength: 0.7, wingWidth: 0.3, broadWings: true)
        case .firefly:
            return Look(body: RGBA(0.20, 0.18, 0.16), head: RGBA(0.85, 0.45, 0.30), wing: RGBA(0.25, 0.22, 0.20, 0.9),
                        wingVein: RGBA(0.75, 0.62, 0.30, 0.5), bodyLength: 1, wingLength: 0.6, wingWidth: 0.22, broadWings: false)
        case .cranefly:
            return Look(body: RGBA(0.52, 0.42, 0.30), head: RGBA(0.40, 0.32, 0.24), wing: RGBA(0.88, 0.86, 0.80, 0.35),
                        wingVein: RGBA(0.45, 0.38, 0.30, 0.5), bodyLength: 1.1, wingLength: 0.7, wingWidth: 0.14, broadWings: false,
                        legLength: 1.25, bodyWidth: 0.16)
        case .ladybug:
            return Look(body: RGBA(0.86, 0.14, 0.10), head: RGBA(0.08, 0.07, 0.07), wing: RGBA(0.85, 0.80, 0.75, 0.4),
                        wingVein: RGBA(0.3, 0.25, 0.25, 0.4), bodyLength: 1, wingLength: 0.8, wingWidth: 0.3, broadWings: false,
                        legLength: 0.3, beetle: true)
        case .lacewing:
            return Look(body: RGBA(0.52, 0.80, 0.38), head: RGBA(0.62, 0.86, 0.42), wing: RGBA(0.80, 0.95, 0.80, 0.35),
                        wingVein: RGBA(0.40, 0.70, 0.35, 0.7), bodyLength: 0.9, wingLength: 0.95, wingWidth: 0.26, broadWings: false,
                        bodyWidth: 0.18)
        case .mayfly:
            return Look(body: RGBA(0.78, 0.68, 0.48), head: RGBA(0.55, 0.45, 0.30), wing: RGBA(0.92, 0.90, 0.80, 0.45),
                        wingVein: RGBA(0.45, 0.40, 0.30, 0.6), bodyLength: 1.1, wingLength: 0.7, wingWidth: 0.3, broadWings: false,
                        tails: true, bodyWidth: 0.18)
        case .butterfly:
            return Look(body: RGBA(0.15, 0.14, 0.14), head: RGBA(0.18, 0.17, 0.17), wing: RGBA(0.97, 0.96, 0.92, 0.97),
                        wingVein: RGBA(0.20, 0.20, 0.20, 0.8), bodyLength: 0.7, wingLength: 0.75, wingWidth: 0.5, broadWings: true,
                        wingTip: RGBA(0.15, 0.15, 0.15, 0.95), bodyWidth: 0.16)
        case .wasp:
            return Look(body: RGBA(0.98, 0.80, 0.12), head: RGBA(0.98, 0.80, 0.12), wing: RGBA(0.85, 0.70, 0.40, 0.4),
                        wingVein: RGBA(0.45, 0.35, 0.20, 0.5), bodyLength: 1, wingLength: 0.65, wingWidth: 0.2, broadWings: false,
                        stripes: RGBA(0.10, 0.08, 0.06))
        case .dragonfly:
            return Look(body: RGBA(0.20, 0.55, 0.80), head: RGBA(0.25, 0.65, 0.45), wing: RGBA(0.88, 0.94, 1.0, 0.3),
                        wingVein: RGBA(0.30, 0.35, 0.40, 0.55), bodyLength: 1.45, wingLength: 0.62, wingWidth: 0.12, broadWings: false,
                        legLength: 0.25, fourWings: true, bodyWidth: 0.12)
        case .stagBeetle:
            return Look(body: RGBA(0.36, 0.20, 0.12), head: RGBA(0.16, 0.10, 0.07), wing: RGBA(0.70, 0.60, 0.50, 0.45),
                        wingVein: RGBA(0.3, 0.25, 0.25, 0.4), bodyLength: 1, wingLength: 0.8, wingWidth: 0.3, broadWings: false,
                        legLength: 0.36, beetle: true, spots: false, mandibles: true)
        case .peacockMoth:
            return Look(body: RGBA(0.42, 0.36, 0.33), head: RGBA(0.36, 0.30, 0.27), wing: RGBA(0.56, 0.50, 0.46, 0.97),
                        wingVein: RGBA(0.90, 0.86, 0.80, 0.8), bodyLength: 0.7, wingLength: 0.62, wingWidth: 0.36, broadWings: true,
                        eyeSpots: true)
        case .bumblebee:
            return Look(body: RGBA(0.98, 0.78, 0.18), head: RGBA(0.12, 0.10, 0.08), wing: RGBA(0.88, 0.90, 0.98, 0.45),
                        wingVein: RGBA(0.35, 0.35, 0.40, 0.5), bodyLength: 0.9, wingLength: 0.55, wingWidth: 0.24, broadWings: false,
                        stripes: RGBA(0.10, 0.08, 0.06), bodyWidth: 0.5)
        case .swallowtail:
            return Look(body: RGBA(0.12, 0.11, 0.10), head: RGBA(0.14, 0.12, 0.10), wing: RGBA(0.99, 0.86, 0.36, 0.98),
                        wingVein: RGBA(0.12, 0.10, 0.08, 0.9), bodyLength: 0.7, wingLength: 0.72, wingWidth: 0.5, broadWings: true,
                        wingTip: RGBA(0.12, 0.10, 0.08, 0.95), bodyWidth: 0.15, eyeSpots: true)
        }
    }

    /// Draws one insect at its world position.
    public static func draw(_ ins: Insect, in ctx: CGContext, silhouette: Bool = false) {
        draw(species: ins.species, at: ins.position, heading: ins.heading, wingPhase: ins.wingPhase,
             glow: ins.glow, struggle: ins.struggle, phase: ins.phase, wrap: ins.wrap, eaten: ins.eaten,
             in: ctx, silhouette: silhouette, scale: 1)
    }

    public static func draw(species: InsectSpecies, at p: Vec2, heading: Double, wingPhase: Double, glow: Double,
                            struggle: Double, phase: InsectPhase, wrap: Double = 0, eaten: Double = 0,
                            in ctx: CGContext, silhouette: Bool, scale: Double) {
        let L = look(species)
        let size = species.size * scale
        ctx.saveGState()
        var pos = p
        if struggle > 0 {
            pos = pos + Vec2(sin(wingPhase * 0.13) * struggle * 1.2, cos(wingPhase * 0.11) * struggle * 1.2)
        }
        ctx.translateBy(x: pos.x, y: pos.y)
        ctx.rotate(by: heading)

        if phase == .wrapped {
            drawMeal(L, species: species, size: size, wrap: wrap, eaten: eaten, wingPhase: wingPhase, ctx: ctx)
            ctx.restoreGState()
            return
        }
        let flying: Bool
        switch phase {
        case .flying, .leaving, .lure, .carried, .scripted: flying = true
        default: flying = false
        }
        drawInsect(L, species: species, size: size, flying: flying, wingPhase: wingPhase, glow: glow, silhouette: silhouette, ctx: ctx)
        ctx.restoreGState()
    }

    static func drawInsect(_ L: Look, species: InsectSpecies, size: Double, flying: Bool, wingPhase: Double, glow: Double,
                           silhouette: Bool, ctx: CGContext) {
        let sil = RGBA(0, 0, 0, 0.28)

        // Firefly glow halo (under everything).
        if species == .firefly && glow > 0.01 && !silhouette {
            let c = RGBA(0.75, 1.0, 0.35, 0.55 * glow)
            let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                               colors: [c.cg, c.alpha(0).cg] as CFArray, locations: [0, 1])!
            let center = CGPoint(x: -size * 0.35, y: 0)
            ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: size * 1.6, options: [])
        }

        // Legs.
        ctx.setStrokeColor((silhouette ? sil : L.body.scaled(0.7)).cg)
        ctx.setLineWidth(max(0.35, size * 0.035))
        ctx.setLineCap(.round)
        let legLen = size * L.legLength
        for k in 0..<3 {
            for side in [-1.0, 1.0] {
                let base = CGPoint(x: size * (0.12 - Double(k) * 0.12), y: 0)
                let a = side * (0.9 + Double(k) * 0.45) + (flying ? side * 0.4 : 0)
                let knee = CGPoint(x: base.x + cos(a) * legLen * 0.55, y: base.y + sin(a) * legLen * 0.55)
                let foot = CGPoint(x: knee.x + cos(a + side * 0.5 * (k == 2 ? -1 : 1)) * legLen * 0.6,
                                   y: knee.y + sin(a + side * 0.5) * legLen * 0.6)
                ctx.move(to: base); ctx.addLine(to: knee); ctx.addLine(to: foot)
            }
        }
        ctx.strokePath()

        let abdLen = size * 0.55 * L.bodyLength
        if L.tails {
            ctx.setStrokeColor((silhouette ? sil : L.body.scaled(0.8)).cg)
            ctx.setLineWidth(max(0.25, size * 0.02))
            let tip = CGPoint(x: -abdLen - size * 0.05, y: 0)
            for k in -1...1 {
                ctx.move(to: tip)
                ctx.addQuadCurve(to: CGPoint(x: tip.x - size * 0.75, y: Double(k) * size * 0.28),
                                 control: CGPoint(x: tip.x - size * 0.4, y: Double(k) * size * 0.05))
            }
            ctx.strokePath()
        }

        // Wings: fast beats are shown as a blurred sweep.
        if !(L.beetle && !flying) {
            let beat = flying ? sin(wingPhase) : -0.6
            let fast = species.wingBeatHz > 20 && flying
            let sweeps: [Double] = fast ? [-0.9, -0.2, 0.5] : [beat]
            let roots: [Double] = L.fourWings ? [0.12, -0.05] : [0.1]
            for sw in sweeps {
                for (ri, rx) in roots.enumerated() {
                    for side in [-1.0, 1.0] {
                        var spread = L.broadWings ? (0.55 + 0.75 * (sw * 0.5 + 0.5)) : (0.35 + 0.6 * (sw * 0.5 + 0.5))
                        if L.fourWings { spread = (flying ? 1.45 : 1.35) + (ri == 0 ? -0.25 : 0.2) + sw * 0.08 }
                        let angle = .pi - side * spread
                        var color = silhouette ? sil : L.wing
                        if fast { color = color.alpha(color.a * 0.45) }
                        drawWing(ctx, root: CGPoint(x: size * rx, y: side * size * 0.06), angle: angle, length: size * L.wingLength * (L.fourWings ? 1.4 : 1),
                                 width: size * L.wingWidth, broad: L.broadWings, color: color, vein: silhouette ? sil : L.wingVein,
                                 tip: silhouette ? nil : L.wingTip, eyeSpot: L.eyeSpots && !silhouette, side: side)
                    }
                }
            }
        }

        // Abdomen, thorax, head.
        let bodyColor = silhouette ? sil : L.body
        let w = size * L.bodyWidth
        let abd = CGRect(x: -abdLen - size * 0.05, y: -w / 2, width: abdLen, height: w)
        if L.beetle {
            // Domed wing cases covering the whole body.
            let dome = CGRect(x: -size * 0.5, y: -size * 0.42, width: size * 0.84, height: size * 0.84)
            ctx.setFillColor(bodyColor.cg)
            ctx.fillEllipse(in: dome)
            if !silhouette {
                ctx.setFillColor(L.head.cg)
                for (x, y) in [(-0.1, 0.0), (-0.28, 0.2), (-0.28, -0.2), (0.05, 0.22), (0.05, -0.22), (-0.38, 0.0), (0.12, 0.0)] where !(x == 0.12) && L.spots {
                    ctx.fillEllipse(in: CGRect(x: size * x - size * 0.07, y: size * y - size * 0.07, width: size * 0.14, height: size * 0.14))
                }
                ctx.setStrokeColor(L.head.alpha(0.7).cg)
                ctx.setLineWidth(max(0.25, size * 0.03))
                ctx.move(to: CGPoint(x: size * 0.3, y: 0)); ctx.addLine(to: CGPoint(x: -size * 0.48, y: 0))
                ctx.strokePath()
                ctx.setFillColor(CGColor(gray: 1, alpha: 0.35))
                ctx.fillEllipse(in: CGRect(x: -size * 0.05, y: size * 0.12, width: size * 0.2, height: size * 0.12))
            }
        } else {
            ctx.setFillColor(bodyColor.cg)
            ctx.fillEllipse(in: abd)
            if let st = L.stripes, !silhouette {
                ctx.saveGState()
                ctx.addEllipse(in: abd)
                ctx.clip()
                ctx.setFillColor(st.cg)
                for k in 0..<4 {
                    ctx.fill(CGRect(x: abd.minX + abd.width * (0.08 + Double(k) * 0.24), y: abd.minY, width: abd.width * 0.1, height: abd.height))
                }
                ctx.restoreGState()
            }
        }
        if species == .firefly && !silhouette {
            ctx.setFillColor(RGBA(0.85, 0.95, 0.45, 0.35 + 0.65 * glow).cg)
            ctx.fillEllipse(in: CGRect(x: -abdLen - size * 0.05, y: -size * 0.1, width: abdLen * 0.4, height: size * 0.2))
        }
        if species == .hawkMoth && !silhouette {
            ctx.setFillColor(RGBA(0.9, 0.55, 0.2, 0.8).cg)
            for k in 0..<3 {
                ctx.fill(CGRect(x: -abdLen * (0.3 + Double(k) * 0.22), y: -size * 0.12, width: abdLen * 0.06, height: size * 0.24))
            }
        }
        if !silhouette && !L.beetle && L.stripes == nil {
            // Segment lines.
            ctx.setStrokeColor(L.body.scaled(0.6).alpha(0.6).cg)
            ctx.setLineWidth(max(0.25, size * 0.025))
            for k in 1..<4 {
                let x = -size * 0.05 - abdLen * Double(k) / 4
                ctx.move(to: CGPoint(x: x, y: -w * 0.42)); ctx.addLine(to: CGPoint(x: x, y: w * 0.42))
            }
            ctx.strokePath()
        }
        if !L.beetle {
            let t = max(w * 1.15, size * 0.2)
            ctx.setFillColor((silhouette ? sil : (L.stripes != nil ? L.stripes! : L.body.scaled(1.1))).cg)
            ctx.fillEllipse(in: CGRect(x: -size * 0.1, y: -t / 2, width: size * 0.3, height: t))
        }
        ctx.setFillColor((silhouette ? sil : L.head).cg)
        let hx = L.beetle ? size * 0.28 : size * 0.18
        let headW = L.fourWings ? size * 0.2 : size * 0.2
        let headH = L.fourWings ? size * 0.3 : size * 0.24
        ctx.fillEllipse(in: CGRect(x: hx, y: -headH / 2, width: headW, height: headH))
        if L.mandibles {
            ctx.setStrokeColor((silhouette ? sil : L.body.scaled(0.9)).cg)
            ctx.setLineWidth(max(0.6, size * 0.07))
            for side in [-1.0, 1.0] {
                ctx.move(to: CGPoint(x: hx + headW * 0.8, y: side * size * 0.06))
                ctx.addCurve(to: CGPoint(x: hx + headW + size * 0.32, y: side * size * 0.04),
                             control1: CGPoint(x: hx + headW + size * 0.1, y: side * size * 0.24),
                             control2: CGPoint(x: hx + headW + size * 0.3, y: side * size * 0.2))
            }
            ctx.strokePath()
        }
        if !silhouette {
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.35))
            ctx.fillEllipse(in: CGRect(x: hx + size * 0.09, y: size * 0.02, width: size * 0.06, height: size * 0.05))
        }

        // Antennae and mosquito proboscis.
        ctx.setStrokeColor((silhouette ? sil : L.body.scaled(0.8)).cg)
        ctx.setLineWidth(max(0.3, size * (L.broadWings ? 0.04 : 0.025)))
        let antenna = species == .lacewing ? 1.6 : (L.fourWings ? 0.4 : 1.0)
        for side in [-1.0, 1.0] {
            ctx.move(to: CGPoint(x: hx + headW * 0.8, y: side * size * 0.05))
            ctx.addQuadCurve(to: CGPoint(x: hx + headW * 0.8 + size * 0.28 * antenna, y: side * size * 0.3 * antenna),
                             control: CGPoint(x: hx + headW * 0.8 + size * 0.21 * antenna, y: side * size * 0.05))
        }
        if species == .mosquito {
            ctx.move(to: CGPoint(x: size * 0.38, y: 0)); ctx.addLine(to: CGPoint(x: size * 0.7, y: 0))
        }
        ctx.strokePath()
        if species == .butterfly && !silhouette {
            // Clubbed antenna tips.
            ctx.setFillColor(L.body.cg)
            for side in [-1.0, 1.0] {
                let tip = CGPoint(x: hx + headW * 0.8 + size * 0.28, y: side * size * 0.3)
                ctx.fillEllipse(in: CGRect(x: tip.x - size * 0.03, y: tip.y - size * 0.03, width: size * 0.06, height: size * 0.06))
            }
        }
    }

    /// Prey held by the spider: wings folded, silk strands growing with `wrap`, shrinking as it is eaten.
    private static func drawMeal(_ L: Look, species: InsectSpecies, size: Double, wrap: Double, eaten: Double,
                                 wingPhase: Double, ctx: CGContext) {
        let k = 1 - eaten * 0.65
        let fade = eaten > 0.85 ? (1 - eaten) / 0.15 : 1
        ctx.saveGState()
        ctx.setAlpha(fade)
        // Small twitches while being eaten.
        ctx.rotate(by: sin(wingPhase * 0.05) * 0.08 * (1 - eaten))
        ctx.scaleBy(x: k, y: k)
        var folded = L
        folded.legLength *= 0.6
        if folded.broadWings { folded.wingWidth *= 0.6 }
        drawInsect(folded, species: species, size: size, flying: false, wingPhase: 0, glow: 0, silhouette: false, ctx: ctx)
        if wrap > 0.01 {
            let strands = Int((wrap * 7).rounded(.up))
            ctx.setStrokeColor(CGColor(srgbRed: 0.97, green: 0.97, blue: 0.95, alpha: 0.55))
            ctx.setLineWidth(max(0.3, size * 0.03))
            ctx.setLineCap(.round)
            for i in 0..<strands {
                let x = size * (0.25 - Double(i) * 0.12)
                let skew = (i % 2 == 0 ? 1.0 : -1.0) * size * 0.06
                ctx.move(to: CGPoint(x: x - skew, y: -size * 0.2))
                ctx.addLine(to: CGPoint(x: x + skew, y: size * 0.2))
            }
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawWing(_ ctx: CGContext, root: CGPoint, angle: Double, length: Double, width: Double,
                                 broad: Bool, color: RGBA, vein: RGBA, tip: RGBA? = nil, eyeSpot: Bool = false, side: Double) {
        ctx.saveGState()
        ctx.translateBy(x: root.x, y: root.y)
        ctx.rotate(by: angle)
        let path = CGMutablePath()
        path.move(to: .zero)
        if broad {
            path.addCurve(to: CGPoint(x: length, y: side * width * 0.2), control1: CGPoint(x: length * 0.2, y: side * width * 1.1), control2: CGPoint(x: length * 0.9, y: side * width * 0.9))
            path.addCurve(to: .zero, control1: CGPoint(x: length * 0.85, y: -side * width * 0.5), control2: CGPoint(x: length * 0.3, y: -side * width * 0.4))
        } else {
            path.addCurve(to: CGPoint(x: length, y: 0), control1: CGPoint(x: length * 0.3, y: side * width), control2: CGPoint(x: length * 0.95, y: side * width * 0.6))
            path.addCurve(to: .zero, control1: CGPoint(x: length * 0.9, y: -side * width * 0.35), control2: CGPoint(x: length * 0.3, y: -side * width * 0.3))
        }
        ctx.addPath(path)
        ctx.setFillColor(color.cg)
        ctx.fillPath()
        if let tip {
            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()
            ctx.setFillColor(tip.cg)
            ctx.fillEllipse(in: CGRect(x: length * 0.72, y: side * width * 0.2 - width * 0.5, width: length * 0.5, height: width))
            ctx.fillEllipse(in: CGRect(x: length * 0.45, y: side * width * 0.35 - width * 0.1, width: width * 0.2, height: width * 0.2))
            ctx.restoreGState()
            ctx.addPath(path)
            ctx.setStrokeColor(vein.alpha(0.45).cg)
            ctx.setLineWidth(max(0.3, length * 0.025))
            ctx.strokePath()
        }
        ctx.setStrokeColor(vein.cg)
        ctx.setLineWidth(max(0.2, length * 0.02))
        ctx.move(to: .zero); ctx.addLine(to: CGPoint(x: length * 0.92, y: side * width * 0.15))
        ctx.move(to: CGPoint(x: length * 0.3, y: 0)); ctx.addLine(to: CGPoint(x: length * 0.75, y: side * width * 0.55))
        if broad {
            // Moth wing markings.
            ctx.strokePath()
            ctx.setFillColor(vein.alpha(vein.a * 0.7).cg)
            ctx.fillEllipse(in: CGRect(x: length * 0.55, y: side * width * 0.25 - width * 0.12, width: width * 0.24, height: width * 0.24))
            if eyeSpot {
                // Peacock eye: dark ring, rust iris, white glint.
                let c = CGPoint(x: length * 0.5, y: side * width * 0.3)
                for (r, col) in [(0.3, RGBA(0.12, 0.10, 0.10)), (0.22, RGBA(0.72, 0.42, 0.22)), (0.12, RGBA(0.10, 0.08, 0.08))] {
                    ctx.setFillColor(col.cg)
                    ctx.fillEllipse(in: CGRect(x: c.x - width * r, y: c.y - width * r, width: width * r * 2, height: width * r * 2))
                }
                ctx.setFillColor(CGColor(gray: 1, alpha: 0.85))
                ctx.fillEllipse(in: CGRect(x: c.x - width * 0.02, y: c.y + width * 0.03, width: width * 0.07, height: width * 0.07))
            }
        } else {
            ctx.strokePath()
        }
        ctx.restoreGState()
    }
}
