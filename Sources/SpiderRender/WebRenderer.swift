import CoreGraphics
import CoreText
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

        if web.isComplete, web.style.decoration != .none { drawDecoration(web, opacity: opacity, in: ctx) }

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

    /// Stabilimentum (zigzag band or X) or a word, spun in denser white silk.
    static func drawDecoration(_ web: SpiderWeb, opacity: Double, in ctx: CGContext) {
        let r = web.radius, hub = web.hub, u = web.decorationAxis
        switch web.style.decoration {
        case .zigzag, .cross:
            let axes: [Vec2] = web.style.decoration == .zigzag
                ? [u, u * -1]
                : [u.rotated(by: .pi / 4), u.rotated(by: 3 * .pi / 4), u.rotated(by: -.pi / 4), u.rotated(by: -3 * .pi / 4)]
            let path = CGMutablePath()
            for a in axes {
                let v = a.perpendicular
                let from = r * 0.2, to = r * (web.style.decoration == .zigzag ? 0.72 : 0.6)
                let step = r * 0.032
                var d = from, side = 1.0
                path.move(to: (hub + a * d).cg)
                while d < to {
                    let f = (d - from) / (to - from)
                    let amp = r * 0.075 * sin(.pi * min(1, f * 1.15 + 0.08))
                    d += step
                    path.addLine(to: (hub + a * d + v * (amp * side)).cg)
                    side = -side
                }
            }
            ctx.saveGState()
            ctx.setLineJoin(.round)
            ctx.addPath(path)
            ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.22 * opacity))
            ctx.setLineWidth(3.2)
            ctx.strokePath()
            strokeSilk(ctx, path, width: 1.3, alpha: 0.85 * opacity)
            ctx.restoreGState()
        case .word:
            guard let word = web.style.word, !word.isEmpty else { return }
            let font = CTFontCreateWithName("Noteworthy-Bold" as CFString, 100, nil)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: word, attributes: [kCTFontAttributeName as NSAttributedString.Key: font]))
            let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            guard bounds.width > 0 else { return }
            let k = min(r * 1.15 / bounds.width, r * 0.42 / max(bounds.height, 1))
            let centre = web.blueprint0.layout == 3 ? hub + u * (r * 0.5) : hub - u * (r * 0.52)
            let glyphs = CGMutablePath()
            for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
                let n = CTRunGetGlyphCount(run)
                var gs = [CGGlyph](repeating: 0, count: n), ps = [CGPoint](repeating: .zero, count: n)
                CTRunGetGlyphs(run, CFRange(location: 0, length: n), &gs)
                CTRunGetPositions(run, CFRange(location: 0, length: n), &ps)
                let runFont = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont? ?? font
                for i in 0..<n {
                    var t = CGAffineTransform(translationX: ps[i].x, y: ps[i].y)
                    if let g = CTFontCreatePathForGlyph(runFont, gs[i], &t) { glyphs.addPath(g) }
                }
            }
            var place = CGAffineTransform(translationX: centre.x, y: centre.y).scaledBy(x: k, y: k)
                .translatedBy(x: -bounds.midX, y: -bounds.midY)
            guard let placed = glyphs.copy(using: &place) else { return }
            ctx.saveGState()
            ctx.addPath(placed)
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.3 * opacity))
            ctx.fillPath()
            strokeSilk(ctx, placed, width: 0.8, alpha: 0.9 * opacity)
            ctx.restoreGState()
        case .none:
            break
        }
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
