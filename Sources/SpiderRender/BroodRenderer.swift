import CoreGraphics
import Foundation
import SpiderCore

/// Egg sac (a fluffy silk ball tied to the screen edge) and hatchling spiderlings.
public enum BroodRenderer {
    static let radius = 7.5

    public static func sacBounds(_ s: EggSac) -> Rect {
        let r = radius + 4
        let minX = min(s.position.x - r, s.attach.x - 2), maxX = max(s.position.x + r, s.attach.x + 2)
        let minY = min(s.position.y - r, s.attach.y - 2), maxY = max(s.position.y + r, s.attach.y + 2)
        return Rect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    public static func drawSac(_ s: EggSac, in ctx: CGContext) {
        let c = s.position, r = radius
        // Silk tying it to the edge, fanned out a little.
        let strands = CGMutablePath()
        let side = (s.attach - c).perpendicular.normalized
        for k in [-1.0, 0, 1] {
            strands.move(to: (c + side * (k * r * 0.6)).cg)
            strands.addLine(to: (s.attach + side * (k * 5)).cg)
        }
        WebRenderer.strokeSilk(ctx, strands, width: 0.6, alpha: 0.7)
        // Fluffy ball: soft halo, body, tufts, a few wrapping threads.
        ctx.saveGState()
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.18))
        ctx.fillEllipse(in: CGRect(x: c.x - r - 1.2, y: c.y - r * 0.92 - 1.2, width: 2 * r + 2.4, height: 1.84 * r + 2.4))
        ctx.setFillColor(CGColor(srgbRed: 0.93, green: 0.89, blue: 0.80, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r * 0.92, width: 2 * r, height: 1.84 * r))
        ctx.setFillColor(CGColor(srgbRed: 0.98, green: 0.96, blue: 0.91, alpha: 1))
        for i in 0..<9 {
            let a = Double(i) * 2 * .pi / 9 + 0.3
            let p = c + Vec2(cos(a) * r * 0.62, sin(a) * r * 0.55 + r * 0.08)
            let t = r * (0.34 + 0.08 * Double(i % 3))
            ctx.fillEllipse(in: CGRect(x: p.x - t, y: p.y - t, width: 2 * t, height: 2 * t))
        }
        ctx.setFillColor(CGColor(srgbRed: 0.80, green: 0.74, blue: 0.62, alpha: 0.55))
        ctx.fillEllipse(in: CGRect(x: c.x - r * 0.7, y: c.y - r * 0.85, width: r * 1.4, height: r * 0.55))
        let wrap = CGMutablePath()
        for k in 0..<3 {
            let a = Double(k) * 1.1 - 1.1
            let d = Vec2.fromAngle(a, length: r * 0.95)
            wrap.move(to: (c - d).cg)
            wrap.addQuadCurve(to: (c + d).cg, control: (c + d.perpendicular * 0.35).cg)
        }
        ctx.addPath(wrap)
        ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.75))
        ctx.setLineWidth(0.5)
        ctx.strokePath()
        ctx.restoreGState()
    }

    /// Paths for every spiderling, offset by `-origin`: bodies (fill), legs and silk streamers (stroke).
    public static func spiderlingPaths(_ list: [Spiderling], origin: CGPoint) -> (bodies: CGPath, legs: CGPath, threads: CGPath) {
        let bodies = CGMutablePath(), legs = CGMutablePath(), threads = CGMutablePath()
        func pt(_ v: Vec2) -> CGPoint { CGPoint(x: v.x - origin.x, y: v.y - origin.y) }
        for s in list {
            let p = s.position
            let h = s.isBallooning ? -Double.pi / 2 : s.velocity.angle
            let f = Vec2.fromAngle(h, length: 1), side = f.perpendicular
            let head = p + f * 1.4, belly = p - f * 1.3
            bodies.addEllipse(in: CGRect(origin: pt(head - Vec2(1.15, 1.15)), size: CGSize(width: 2.3, height: 2.3)))
            bodies.addEllipse(in: CGRect(origin: pt(belly - Vec2(1.7, 1.7)), size: CGSize(width: 3.4, height: 3.4)))
            let wiggle = sin(s.age * 18) * 0.5
            for k in 0..<4 {
                let along = 1.4 - Double(k) * 0.55
                for sd in [-1.0, 1.0] {
                    let root = head + side * (sd * 0.6)
                    let tip = root + side * (sd * 3.2) + f * (along + wiggle * sd * (k % 2 == 0 ? 1 : -1))
                    legs.move(to: pt(root)); legs.addLine(to: pt(tip))
                }
            }
            if s.thread > 0.5 {
                threads.move(to: pt(head))
                let top = head + Vec2(sin(s.age * 1.3 + s.age) * 4, s.thread)
                threads.addQuadCurve(to: pt(top), control: pt(head + Vec2(-3, s.thread * 0.5)))
            }
        }
        return (bodies, legs, threads)
    }
}
