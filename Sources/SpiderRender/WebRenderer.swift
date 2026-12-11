import CoreGraphics
import Foundation
import SpiderCore

/// Draws silk: the orb web, threads being laid, draglines and broken fragments.
/// Every thread is drawn twice (faint dark halo + bright core) so it reads on both light
/// and dark wallpapers.
public enum WebRenderer {

    public static func draw(_ web: SpiderWeb, opacity: Double, in ctx: CGContext) {
        guard opacity > 0.01 else { return }
        ctx.saveGState()
        ctx.setLineCap(.round)

        var structural = CGMutablePath()
        var spiral = CGMutablePath()
        for t in web.threads where t.built && t.intact {
            let a = web.nodes[t.a].p.cg, b = web.nodes[t.b].p.cg
            switch t.kind {
            case .spiral, .hub:
                spiral.move(to: a); spiral.addLine(to: b)
            default:
                structural.move(to: a); structural.addLine(to: b)
            }
        }
        strokeSilk(ctx, structural, width: 0.75, alpha: 0.62 * opacity)
        strokeSilk(ctx, spiral, width: 0.5, alpha: 0.5 * opacity)

        // Glue droplets on the capture spiral catch the light.
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.55 * opacity))
        for t in web.threads where t.built && t.intact && t.kind == .spiral {
            let a = web.nodes[t.a].p, b = web.nodes[t.b].p
            let n = Int(a.distance(to: b) / 5.5)
            guard n > 0 else { continue }
            for k in 1...n {
                let p = a.lerp(to: b, Double(k) / Double(n + 1))
                ctx.fillEllipse(in: CGRect(x: p.x - 0.42, y: p.y - 0.42, width: 0.84, height: 0.84))
            }
        }

        // Morning dew: bigger beads on some threads, with a glint.
        if web.dew > 0.01 {
            for (i, t) in web.threads.enumerated() where t.built && t.intact && i % 3 == 0 {
                let a = web.nodes[t.a].p, b = web.nodes[t.b].p
                let n = min(4, Int(a.distance(to: b) / 14))
                guard n > 0 else { continue }
                for k in 1...n {
                    let p = a.lerp(to: b, (Double(k) + Double(i % 5) * 0.13) / Double(n + 1))
                    let r = 0.9 + Double((i + k) % 3) * 0.45
                    ctx.setFillColor(CGColor(red: 0.80, green: 0.90, blue: 1.0, alpha: 0.55 * web.dew * opacity))
                    ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
                    ctx.setFillColor(CGColor(gray: 1, alpha: 0.9 * web.dew * opacity))
                    ctx.fillEllipse(in: CGRect(x: p.x - r * 0.45, y: p.y + r * 0.1, width: r * 0.5, height: r * 0.5))
                }
            }
        }

        // Falling fragments.
        if !web.debris.isEmpty {
            for d in web.debris {
                let fade = max(0, 1 - d.age / SilkDebris.lifetime)
                let path = CGMutablePath()
                path.move(to: d.a.cg)
                path.addQuadCurve(to: d.b.cg, control: (d.a.lerp(to: d.b, 0.5) + Vec2(0, -6 * d.age)).cg)
                strokeSilk(ctx, path, width: 0.5, alpha: 0.5 * opacity * fade)
            }
        }
        structural = CGMutablePath(); spiral = CGMutablePath()
        ctx.restoreGState()
    }

    /// A single strand (thread in progress, dragline).
    public static func drawStrand(from a: Vec2, to b: Vec2, opacity: Double, sag: Double = 0, in ctx: CGContext) {
        let path = CGMutablePath()
        path.move(to: a.cg)
        if sag > 0 {
            path.addQuadCurve(to: b.cg, control: (a.lerp(to: b, 0.5) + Vec2(0, -sag)).cg)
        } else {
            path.addLine(to: b.cg)
        }
        ctx.saveGState()
        ctx.setLineCap(.round)
        strokeSilk(ctx, path, width: 0.6, alpha: 0.7 * opacity)
        ctx.restoreGState()
    }

    static func strokeSilk(_ ctx: CGContext, _ path: CGPath, width: Double, alpha: Double) {
        ctx.addPath(path)
        ctx.setStrokeColor(CGColor(gray: 0, alpha: alpha * 0.22))
        ctx.setLineWidth(width + 0.9)
        ctx.strokePath()
        ctx.addPath(path)
        ctx.setStrokeColor(CGColor(srgbRed: 0.97, green: 0.97, blue: 1, alpha: alpha))
        ctx.setLineWidth(width)
        ctx.strokePath()
    }
}
