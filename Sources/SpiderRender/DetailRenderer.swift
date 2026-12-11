import CoreGraphics
import Foundation
import SpiderCore

/// Small things around the web: litter caught in the silk, trophies of rare prey, walking trails.
public enum DetailRenderer {

    /// Litter drawn centred on the origin (the layer rotates it).
    public static func drawLitter(kind: Int, seed: Double, in ctx: CGContext) {
        ctx.saveGState()
        switch kind {
        case 0:
            // Leaf: autumn colours, a midrib and a stalk.
            let warm = seed / 3
            let leaf = CGMutablePath()
            leaf.move(to: CGPoint(x: -7, y: 0))
            leaf.addQuadCurve(to: CGPoint(x: 7, y: 0), control: CGPoint(x: 0, y: 6))
            leaf.addQuadCurve(to: CGPoint(x: -7, y: 0), control: CGPoint(x: 0, y: -6))
            ctx.addPath(leaf)
            ctx.setFillColor(CGColor(srgbRed: 0.62 + 0.3 * warm, green: 0.48 - 0.15 * warm, blue: 0.14, alpha: 1))
            ctx.fillPath()
            ctx.addPath(leaf)
            ctx.setStrokeColor(CGColor(srgbRed: 0.30, green: 0.20, blue: 0.08, alpha: 0.9))
            ctx.setLineWidth(0.6)
            ctx.strokePath()
            ctx.move(to: CGPoint(x: -9, y: 0)); ctx.addLine(to: CGPoint(x: 6, y: 0))
            ctx.strokePath()
        case 1:
            // Petal.
            ctx.setFillColor(CGColor(srgbRed: 1.0, green: 0.74, blue: 0.82, alpha: 0.95))
            ctx.fillEllipse(in: CGRect(x: -5, y: -3, width: 10, height: 6))
            ctx.setFillColor(CGColor(srgbRed: 1.0, green: 0.88, blue: 0.92, alpha: 0.9))
            ctx.fillEllipse(in: CGRect(x: -3, y: -1, width: 5, height: 2.5))
        default:
            // Fluff / dust.
            ctx.setFillColor(CGColor(srgbRed: 0.78, green: 0.77, blue: 0.74, alpha: 0.85))
            for k in 0..<6 {
                let a = Double(k) * 1.05 + seed
                ctx.fillEllipse(in: CGRect(x: cos(a) * 2.5 - 2.5, y: sin(a) * 2.5 - 2.5, width: 5, height: 5))
            }
            ctx.setStrokeColor(CGColor(srgbRed: 0.85, green: 0.84, blue: 0.82, alpha: 0.8))
            ctx.setLineWidth(0.4)
            for k in 0..<5 {
                let a = Double(k) * 1.3 + seed
                ctx.move(to: .zero); ctx.addLine(to: CGPoint(x: cos(a) * 6.5, y: sin(a) * 6.5))
            }
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    public static func trophyBounds(_ t: Trophy) -> Rect {
        Rect(x: t.anchor.x - 12, y: t.anchor.y - 34, width: 24, height: 36)
    }

    /// A souvenir hanging on a short thread below a frame point: a wing, a jaw or a firefly lantern.
    public static func drawTrophy(_ t: Trophy, in ctx: CGContext) {
        let top = t.anchor, c = t.anchor - Vec2(0, 20)
        let thread = CGMutablePath()
        thread.move(to: top.cg)
        thread.addLine(to: (c + Vec2(0, 4)).cg)
        WebRenderer.strokeSilk(ctx, thread, width: 0.5, alpha: 0.75)
        let look = InsectRenderer.look(t.species)
        ctx.saveGState()
        ctx.translateBy(x: c.x, y: c.y)
        switch t.species {
        case .stagBeetle:
            // One antler-like mandible.
            let m = CGMutablePath()
            m.move(to: CGPoint(x: -1, y: 4))
            m.addCurve(to: CGPoint(x: 2, y: -9), control1: CGPoint(x: -5, y: -1), control2: CGPoint(x: -3, y: -8))
            m.addCurve(to: CGPoint(x: 1.5, y: 4), control1: CGPoint(x: 0, y: -6), control2: CGPoint(x: 0, y: 0))
            ctx.addPath(m)
            ctx.setFillColor(look.body.cg)
            ctx.fillPath()
        case .firefly:
            ctx.setFillColor(CGColor(srgbRed: 1.0, green: 0.95, blue: 0.45, alpha: 0.35))
            ctx.fillEllipse(in: CGRect(x: -6, y: -8, width: 12, height: 12))
            ctx.setFillColor(CGColor(srgbRed: 1.0, green: 0.93, blue: 0.4, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: -2.5, y: -5, width: 5, height: 7))
        default:
            // A single wing, with its veins and, where the species has them, an eyespot or dark tip.
            let len = look.broadWings ? 13.0 : 15.0, wid = look.broadWings ? 8.0 : 4.5
            let wing = CGPath(ellipseIn: CGRect(x: -wid / 2, y: -len + 3, width: wid, height: len), transform: nil)
            ctx.addPath(wing)
            ctx.setFillColor(CGColor(srgbRed: look.wing.r, green: look.wing.g, blue: look.wing.b, alpha: max(look.wing.a, 0.55)))
            ctx.fillPath()
            if let tip = look.wingTip {
                ctx.saveGState(); ctx.addPath(wing); ctx.clip()
                ctx.setFillColor(tip.cg); ctx.fillEllipse(in: CGRect(x: -wid, y: -len + 1, width: wid * 2, height: len * 0.35))
                ctx.restoreGState()
            }
            if look.eyeSpots {
                ctx.setFillColor(CGColor(srgbRed: 0.15, green: 0.12, blue: 0.10, alpha: 1))
                ctx.fillEllipse(in: CGRect(x: -2.2, y: -6.5, width: 4.4, height: 4.4))
                ctx.setFillColor(CGColor(srgbRed: 0.95, green: 0.75, blue: 0.3, alpha: 1))
                ctx.fillEllipse(in: CGRect(x: -1, y: -5.3, width: 2, height: 2))
            }
            ctx.setStrokeColor(look.wingVein.cg)
            ctx.setLineWidth(0.5)
            ctx.move(to: CGPoint(x: 0, y: 3)); ctx.addLine(to: CGPoint(x: 0, y: -len + 4))
            ctx.move(to: CGPoint(x: 0, y: -2)); ctx.addLine(to: CGPoint(x: wid * 0.35, y: -len * 0.6))
            ctx.move(to: CGPoint(x: 0, y: -2)); ctx.addLine(to: CGPoint(x: -wid * 0.35, y: -len * 0.6))
            ctx.strokePath()
            ctx.addPath(wing)
            ctx.setStrokeColor(CGColor(gray: 0, alpha: 0.35))
            ctx.setLineWidth(0.6)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    /// Trail paths by age (fresh, older, oldest), offset by `-origin`.
    public static func trailPaths(_ trail: [TrailPoint], now: Double, origin: CGPoint) -> [CGPath] {
        let paths = [CGMutablePath(), CGMutablePath(), CGMutablePath()]
        var prev: TrailPoint?
        for p in trail {
            if let q = prev, p.joined {
                let age = now - p.t
                let k = age < 80 ? 0 : age < 160 ? 1 : 2
                paths[k].move(to: CGPoint(x: q.p.x - origin.x, y: q.p.y - origin.y))
                paths[k].addLine(to: CGPoint(x: p.p.x - origin.x, y: p.p.y - origin.y))
            }
            prev = p
        }
        return paths
    }
}
