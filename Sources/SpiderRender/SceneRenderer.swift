import CoreGraphics
import Foundation
import SpiderCore

/// Off-screen rendering for photos, portraits and collection thumbnails.
/// These images are composed only from simulation state: the desktop is never captured.
public enum SceneRenderer {

    public static func makeContext(width: Int, height: Int) -> CGContext? {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    /// Photo of the spider, its web, nearby insects and shells, on a neutral studio backdrop.
    public static func photo(of world: World, pixelWidth: Int = 1200, pixelHeight: Int = 900) -> CGImage? {
        let pose = world.pose
        var focus = pose.position
        var span = 80 * max(pose.scale, 0.7)
        if let w = world.web, w.hub.distance(to: pose.position) < w.radius * 1.6 {
            focus = focus.lerp(to: w.hub, 0.6)
            span = max(span, w.radius * 1.5 + focus.distance(to: pose.position))
        }
        let aspect = Double(pixelWidth) / Double(pixelHeight)
        let worldW = span * 2 * aspect, worldH = span * 2
        guard let ctx = makeContext(width: pixelWidth, height: pixelHeight) else { return nil }
        drawBackdrop(ctx, width: Double(pixelWidth), height: Double(pixelHeight))
        let k = Double(pixelHeight) / worldH
        ctx.scaleBy(x: k, y: k)
        ctx.translateBy(x: -(focus.x - worldW / 2), y: -(focus.y - worldH / 2))
        drawScene(world, in: ctx, webOpacity: 1)
        return ctx.makeImage()
    }

    /// Draws everything the overlay shows, in world coordinates.
    public static func drawScene(_ world: World, in ctx: CGContext, webOpacity: Double) {
        if let w = world.web { WebRenderer.draw(w, opacity: webOpacity, in: ctx) }
        for e in world.exuviae { ctx.setAlpha(e.opacity); SpiderRenderer.draw(e.pose, in: ctx, shadow: false); ctx.setAlpha(1) }
        for ins in world.insects where ins.isStuck { InsectRenderer.draw(ins, in: ctx) }
        if let silk = world.activeSilk { WebRenderer.drawStrand(from: silk.from, to: silk.to, opacity: webOpacity, in: ctx) }
        if let a = world.draglineAnchor { WebRenderer.drawStrand(from: a, to: world.spinneretsPosition, opacity: max(webOpacity, 0.6), in: ctx) }
        SpiderRenderer.draw(world.pose, in: ctx, shadow: world.settings.showShadow)
        for ins in world.insects where !ins.isStuck { InsectRenderer.draw(ins, in: ctx) }
    }

    static func drawBackdrop(_ ctx: CGContext, width: Double, height: Double) {
        let colors = [RGBA(0.86, 0.84, 0.80).cg, RGBA(0.62, 0.60, 0.56).cg] as CFArray
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 1])!
        let c = CGPoint(x: width * 0.45, y: height * 0.55)
        ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: max(width, height) * 0.8,
                               options: [.drawsAfterEndLocation])
    }

    /// Settled standing pose of a spider, for portraits.
    public static func standingPose(seed: UInt64, moltCount: Int, scale: Double, heading: Double = .pi / 2, style: SpiderStyle = .pixel, look: SpiderLook = SpiderLook()) -> SpiderPose {
        let loco = Locomotion(position: .zero, heading: heading, scale: scale, seed: seed)
        loco.rig.legScale = World.legScale(style: style, look: look)
        loco.rig.reset(position: .zero, heading: heading, scale: scale)
        let terrain = Terrain(regions: [Rect(x: -1000, y: -1000, width: 2000, height: 2000)])
        for _ in 0..<40 { loco.update(dt: 1.0 / 30, command: .stop, terrain: terrain, speedMultiplier: 1) }
        var pose = SpiderPose(position: .zero, heading: heading, hipHeight: loco.hipHeight, elevation: 0, scale: scale,
                          abdomenSwing: 0, legs: loco.rig.poses, palpPhase: 0.6, palpRaise: 0.2, chelicerae: 0,
                          breathing: 0, teneral: 0, premolt: 0, appearanceSeed: seed, moltCount: moltCount,
                          isExuvia: false, eyesShine: 1)
        pose.style = style
        pose.look = look
        return pose
    }

    /// Transparent-background image of a pose, centered.
    public static func image(of pose: SpiderPose, pixelSize: Int, shadow: Bool = true) -> CGImage? {
        guard let ctx = makeContext(width: pixelSize, height: pixelSize) else { return nil }
        let worldSpan = 120 * pose.scale
        let k = Double(pixelSize) / worldSpan
        ctx.scaleBy(x: k, y: k)
        ctx.translateBy(x: worldSpan / 2 - pose.position.x + 8 * pose.scale * cos(pose.heading),
                        y: worldSpan / 2 - pose.position.y + 8 * pose.scale * sin(pose.heading))
        SpiderRenderer.draw(pose, in: ctx, shadow: shadow)
        return ctx.makeImage()
    }

    public static func insectImage(_ species: InsectSpecies, pixelSize: Int, silhouette: Bool) -> CGImage? {
        guard let ctx = makeContext(width: pixelSize, height: pixelSize) else { return nil }
        let span = species.size * 2.2
        let k = Double(pixelSize) / span
        ctx.scaleBy(x: k, y: k)
        InsectRenderer.draw(species: species, at: Vec2(span / 2, span / 2), heading: .pi / 2, wingPhase: 0.8,
                            glow: species == .firefly ? 1 : 0, struggle: 0, phase: .landed(remaining: 1),
                            in: ctx, silhouette: silhouette, scale: 1)
        return ctx.makeImage()
    }
}

public extension World {
    var spinneretsPosition: Vec2 { body.position - body.forward * 26 * body.scale }
}
