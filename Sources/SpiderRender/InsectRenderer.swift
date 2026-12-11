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
        var broadWings: Bool        // moths: wide, scaled wings
        var longLegs: Bool
    }

    static func look(_ s: InsectSpecies) -> Look {
        switch s {
        case .gnat:
            return Look(body: RGBA(0.45, 0.33, 0.18), head: RGBA(0.75, 0.25, 0.12), wing: RGBA(0.9, 0.92, 1, 0.35),
                        wingVein: RGBA(0.4, 0.4, 0.45, 0.4), bodyLength: 1, wingLength: 0.9, wingWidth: 0.35, broadWings: false, longLegs: false)
        case .mosquito:
            return Look(body: RGBA(0.30, 0.27, 0.24), head: RGBA(0.2, 0.18, 0.16), wing: RGBA(0.9, 0.9, 0.95, 0.3),
                        wingVein: RGBA(0.35, 0.33, 0.3, 0.45), bodyLength: 1, wingLength: 0.75, wingWidth: 0.18, broadWings: false, longLegs: true)
        case .housefly:
            return Look(body: RGBA(0.18, 0.18, 0.19), head: RGBA(0.45, 0.12, 0.08), wing: RGBA(0.85, 0.88, 0.95, 0.38),
                        wingVein: RGBA(0.25, 0.25, 0.28, 0.5), bodyLength: 1, wingLength: 0.75, wingWidth: 0.32, broadWings: false, longLegs: false)
        case .moth:
            return Look(body: RGBA(0.62, 0.55, 0.42), head: RGBA(0.55, 0.48, 0.36), wing: RGBA(0.78, 0.71, 0.56, 0.95),
                        wingVein: RGBA(0.45, 0.38, 0.28, 0.6), bodyLength: 0.8, wingLength: 0.75, wingWidth: 0.42, broadWings: true, longLegs: false)
        case .hawkMoth:
            return Look(body: RGBA(0.42, 0.36, 0.30), head: RGBA(0.38, 0.32, 0.26), wing: RGBA(0.52, 0.44, 0.36, 0.97),
                        wingVein: RGBA(0.86, 0.55, 0.22, 0.85), bodyLength: 0.85, wingLength: 0.7, wingWidth: 0.3, broadWings: true, longLegs: false)
        case .firefly:
            return Look(body: RGBA(0.20, 0.18, 0.16), head: RGBA(0.85, 0.45, 0.30), wing: RGBA(0.25, 0.22, 0.20, 0.9),
                        wingVein: RGBA(0.75, 0.62, 0.30, 0.5), bodyLength: 1, wingLength: 0.6, wingWidth: 0.22, broadWings: false, longLegs: false)
        }
    }

    /// Draws one insect at its world position.
    public static func draw(_ ins: Insect, in ctx: CGContext, silhouette: Bool = false) {
        draw(species: ins.species, at: ins.position, heading: ins.heading, wingPhase: ins.wingPhase,
             glow: ins.glow, struggle: ins.struggle, phase: ins.phase, in: ctx, silhouette: silhouette, scale: 1)
    }

    public static func draw(species: InsectSpecies, at p: Vec2, heading: Double, wingPhase: Double, glow: Double,
                            struggle: Double, phase: InsectPhase, in ctx: CGContext, silhouette: Bool, scale: Double) {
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
            drawWrapped(size: size, ctx: ctx)
            ctx.restoreGState()
            return
        }

        let sil = RGBA(0, 0, 0, 0.28)
        let flying: Bool
        switch phase {
        case .flying, .leaving: flying = true
        default: flying = false
        }

        // Firefly glow halo (under everything).
        if species == .firefly && glow > 0.01 && !silhouette {
            let c = RGBA(0.75, 1.0, 0.35, 0.55 * glow)
            let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                               colors: [c.cg, c.alpha(0).cg] as CFArray, locations: [0, 1])!
            let center = CGPoint(x: -size * 0.35, y: 0)
            ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: size * 1.6, options: [])
        }

        // Legs.
        ctx.setStrokeColor((silhouette ? sil : L.body.scaled(0.8)).cg)
        ctx.setLineWidth(max(0.35, size * 0.04))
        ctx.setLineCap(.round)
        let legLen = size * (L.longLegs ? 0.9 : 0.42)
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

        // Wings: flapping is shown as a sweep between two positions with motion blur.
        let beat = flying ? sin(wingPhase) : -0.6
        let fast = species.wingBeatHz > 20 && flying
        let sweeps: [Double] = fast ? [-0.9, -0.2, 0.5] : [beat]
        for sw in sweeps {
            for side in [-1.0, 1.0] {
                let spread = L.broadWings ? (0.55 + 0.75 * (sw * 0.5 + 0.5)) : (0.35 + 0.6 * (sw * 0.5 + 0.5))
                let angle = .pi - side * spread
                var color = silhouette ? sil : L.wing
                if fast { color = color.alpha(color.a * 0.45) }
                drawWing(ctx, root: CGPoint(x: size * 0.1, y: side * size * 0.06), angle: angle, length: size * L.wingLength,
                         width: size * L.wingWidth, broad: L.broadWings, color: color, vein: silhouette ? sil : L.wingVein, side: side)
            }
        }

        // Abdomen, thorax, head.
        let bodyColor = silhouette ? sil : L.body
        let abdLen = size * 0.55 * L.bodyLength
        ctx.setFillColor(bodyColor.cg)
        ctx.fillEllipse(in: CGRect(x: -abdLen - size * 0.05, y: -size * 0.13, width: abdLen, height: size * 0.26))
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
        if !silhouette {
            // Segment lines.
            ctx.setStrokeColor(L.body.scaled(0.6).alpha(0.6).cg)
            ctx.setLineWidth(max(0.25, size * 0.025))
            for k in 1..<4 {
                let x = -size * 0.05 - abdLen * Double(k) / 4
                ctx.move(to: CGPoint(x: x, y: -size * 0.11)); ctx.addLine(to: CGPoint(x: x, y: size * 0.11))
            }
            ctx.strokePath()
        }
        ctx.setFillColor((silhouette ? sil : L.body.scaled(1.1)).cg)
        ctx.fillEllipse(in: CGRect(x: -size * 0.1, y: -size * 0.16, width: size * 0.32, height: size * 0.32))
        ctx.setFillColor((silhouette ? sil : L.head).cg)
        ctx.fillEllipse(in: CGRect(x: size * 0.18, y: -size * 0.12, width: size * 0.2, height: size * 0.24))
        if !silhouette {
            // Compound-eye sheen and thorax highlight.
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.35))
            ctx.fillEllipse(in: CGRect(x: size * 0.27, y: size * 0.02, width: size * 0.06, height: size * 0.05))
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.18))
            ctx.fillEllipse(in: CGRect(x: -size * 0.02, y: size * 0.02, width: size * 0.12, height: size * 0.08))
        }

        // Antennae (feathery for moths) and proboscis for mosquitoes.
        ctx.setStrokeColor((silhouette ? sil : L.body.scaled(0.9)).cg)
        ctx.setLineWidth(max(0.3, size * (L.broadWings ? 0.05 : 0.03)))
        for side in [-1.0, 1.0] {
            ctx.move(to: CGPoint(x: size * 0.34, y: side * size * 0.05))
            ctx.addQuadCurve(to: CGPoint(x: size * 0.62, y: side * size * 0.3), control: CGPoint(x: size * 0.55, y: side * size * 0.05))
        }
        if species == .mosquito {
            ctx.move(to: CGPoint(x: size * 0.38, y: 0)); ctx.addLine(to: CGPoint(x: size * 0.7, y: 0))
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawWing(_ ctx: CGContext, root: CGPoint, angle: Double, length: Double, width: Double,
                                 broad: Bool, color: RGBA, vein: RGBA, side: Double) {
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
        ctx.setStrokeColor(vein.cg)
        ctx.setLineWidth(max(0.2, length * 0.02))
        ctx.move(to: .zero); ctx.addLine(to: CGPoint(x: length * 0.92, y: side * width * 0.15))
        ctx.move(to: CGPoint(x: length * 0.3, y: 0)); ctx.addLine(to: CGPoint(x: length * 0.75, y: side * width * 0.55))
        if broad {
            // Moth wing markings.
            ctx.strokePath()
            ctx.setFillColor(vein.alpha(vein.a * 0.7).cg)
            ctx.fillEllipse(in: CGRect(x: length * 0.55, y: side * width * 0.25 - width * 0.12, width: width * 0.24, height: width * 0.24))
        } else {
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawWrapped(size: Double, ctx: CGContext) {
        let r = CGRect(x: -size * 0.55, y: -size * 0.3, width: size * 1.1, height: size * 0.6)
        ctx.setFillColor(CGColor(srgbRed: 0.95, green: 0.94, blue: 0.9, alpha: 0.92))
        ctx.fillEllipse(in: r)
        ctx.setStrokeColor(CGColor(srgbRed: 0.7, green: 0.7, blue: 0.68, alpha: 0.8))
        ctx.setLineWidth(0.35)
        for k in 0..<7 {
            let x = -size * 0.5 + Double(k) * size * 0.16
            ctx.move(to: CGPoint(x: x, y: -size * 0.28))
            ctx.addLine(to: CGPoint(x: x + size * 0.18, y: size * 0.28))
        }
        ctx.strokePath()
    }
}
