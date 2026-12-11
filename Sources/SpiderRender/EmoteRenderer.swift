import CoreGraphics
import CoreText
import Foundation
import SpiderCore

/// Little reaction symbols drawn above the spider (hearts, anger mark, sweat drop, Zzz…).
public enum EmoteRenderer {
    static let ink = RGBA(0.12, 0.09, 0.08)

    /// Draws `emote` centred at `c` (world coordinates). `pixel` > 0 renders it on a pixel grid.
    public static func draw(_ emote: Emote, at c: Vec2, size: Double, pixel: Double, in ctx: CGContext) {
        let a = emote.visibility
        guard a > 0.01 else { return }
        if pixel > 0 {
            let box = CGRect(x: c.x - size, y: c.y - size, width: 2 * size, height: 2 * size)
            PixelSpiderRenderer.rasterize(box: box, px: pixel, into: ctx) { b in
                drawShape(emote, at: c, size: size, in: b)
            }
            return
        }
        ctx.saveGState()
        ctx.setAlpha(a)
        drawShape(emote, at: c, size: size, in: ctx)
        ctx.restoreGState()
    }

    static func drawShape(_ e: Emote, at c: Vec2, size s: Double, in ctx: CGContext) {
        let t = e.age
        let pop = 0.75 + 0.25 * min(1, t / 0.18)          // quick pop-in
        let k = s / 13 * pop
        ctx.saveGState()
        ctx.translateBy(x: c.x, y: c.y)
        ctx.scaleBy(x: k, y: k)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        switch e.kind {
        case .love:
            heart(ctx, Vec2(-3, t * 6), 8, RGBA(1.0, 0.36, 0.52))
            if t > 0.35 { heart(ctx, Vec2(8, 6 + (t - 0.35) * 7), 5, RGBA(1.0, 0.55, 0.68)) }
        case .annoyed:
            // Puff of steam.
            for (i, p) in [Vec2(-6, -2), Vec2(0, 3), Vec2(7, -1)].enumerated() {
                let r = 4.5 + Double(i % 2) * 1.5
                blob(ctx, p + Vec2(0, t * 4), r, RGBA(0.80, 0.80, 0.82))
            }
        case .angry:
            let pulse = 1 + 0.12 * sin(t * 14)
            ctx.scaleBy(x: pulse, y: pulse)
            angerMark(ctx)
        case .scared:
            drop(ctx, Vec2(2, 2 - t * 3), RGBA(0.45, 0.75, 1.0))
            ctx.setStrokeColor(ink.cg); ctx.setLineWidth(1.6)
            for d in [Vec2(-9, 6), Vec2(-11, 0)] { ctx.move(to: d.cg); ctx.addLine(to: (d + Vec2(-4, 1)).cg) }
            ctx.strokePath()
        case .alert:
            glyph(ctx, "!", 22, RGBA(1.0, 0.78, 0.2))
        case .curious:
            glyph(ctx, "?", 20, RGBA(0.55, 0.8, 1.0), wobble: sin(t * 5) * 0.12)
        case .sleepy:
            for i in 0..<3 {
                let phase = t - Double(i) * 0.5
                guard phase > 0 else { continue }
                ctx.saveGState()
                ctx.translateBy(x: -6 + Double(i) * 7 + sin(phase * 2) * 2, y: -6 + phase * 6)
                glyph(ctx, "z", 11 + Double(i) * 4, RGBA(0.85, 0.88, 1.0))
                ctx.restoreGState()
            }
        case .yum:
            for (i, p) in [Vec2(-7, 2), Vec2(6, 6), Vec2(1, -5)].enumerated() {
                let tw = 0.6 + 0.4 * sin(t * 9 + Double(i) * 2)
                star(ctx, p + Vec2(0, t * 3), 5 * tw + 1.5, RGBA(1.0, 0.86, 0.3))
            }
        case .proud:
            star(ctx, Vec2(0, t * 3), 10, RGBA(1.0, 0.82, 0.25))
            star(ctx, Vec2(-11, -3 + t * 4), 4, RGBA(1.0, 0.92, 0.55))
            star(ctx, Vec2(11, 2 + t * 4), 4, RGBA(1.0, 0.92, 0.55))
        case .hungry:
            // Thought bubble with a little fly in it.
            let bob = sin(t * 3) * 1.2
            blob(ctx, Vec2(-9, -9 + bob * 0.3), 1.8, RGBA(1, 1, 1))
            blob(ctx, Vec2(-5, -4 + bob * 0.5), 2.8, RGBA(1, 1, 1))
            blob(ctx, Vec2(3, 5 + bob), 10, RGBA(1, 1, 1))
            let f = Vec2(3, 4 + bob)
            let flap = 0.65 + 0.35 * sin(t * 30)
            // Wings, body and head of a fly, big enough to read at emote size.
            let wing = RGBA(0.62, 0.82, 1.0)
            for side in [-1.0, 1.0] {
                let wr = CGRect(x: f.x + (side < 0 ? -6.5 : 0.5), y: f.y + 0.5, width: 6, height: 5 * flap)
                outlined(ctx, CGPath(ellipseIn: wr, transform: nil), wing, width: 1.2)
            }
            ctx.setFillColor(ink.cg)
            ctx.fillEllipse(in: CGRect(x: f.x - 4.5, y: f.y - 3.2, width: 8, height: 5))
            ctx.fillEllipse(in: CGRect(x: f.x + 2.6, y: f.y - 2.6, width: 3.8, height: 3.8))
        case .coffee:
            // Steaming cup: time for a break.
            let cup = CGMutablePath()
            cup.move(to: CGPoint(x: -8, y: 4))
            cup.addLine(to: CGPoint(x: 6, y: 4))
            cup.addCurve(to: CGPoint(x: -1, y: -8), control1: CGPoint(x: 6, y: -4), control2: CGPoint(x: 3, y: -8))
            cup.addCurve(to: CGPoint(x: -8, y: 4), control1: CGPoint(x: -5, y: -8), control2: CGPoint(x: -8, y: -4))
            cup.closeSubpath()
            let handle = CGPath(ellipseIn: CGRect(x: 3.5, y: -4, width: 7, height: 6.5), transform: nil)
            ctx.addPath(handle); ctx.setStrokeColor(ink.cg); ctx.setLineWidth(4.2); ctx.strokePath()
            ctx.addPath(handle); ctx.setStrokeColor(RGBA(0.98, 0.94, 0.86).cg); ctx.setLineWidth(1.8); ctx.strokePath()
            outlined(ctx, cup, RGBA(0.98, 0.94, 0.86))
            ctx.setFillColor(RGBA(0.45, 0.28, 0.16).cg)
            ctx.fillEllipse(in: CGRect(x: -6.5, y: 1.6, width: 11, height: 2.6))
            ctx.setStrokeColor(RGBA(0.85, 0.88, 0.95).cg)
            ctx.setLineWidth(1.6)
            for i in 0..<2 {
                let x = -4 + Double(i) * 5, rise = (t * 6 + Double(i) * 3).truncatingRemainder(dividingBy: 6)
                ctx.move(to: CGPoint(x: x, y: 6 + rise))
                ctx.addCurve(to: CGPoint(x: x, y: 13 + rise), control1: CGPoint(x: x + 2.5, y: 8 + rise), control2: CGPoint(x: x - 2.5, y: 11 + rise))
            }
            ctx.strokePath()
        case .dream, .nightmare:
            // Thought cloud: a dream (an insect, or the cursor) or a dark nightmare scribble.
            let bob = sin(t * 2.2) * 1.0
            let dark = e.kind == .nightmare
            let fill = dark ? RGBA(0.42, 0.40, 0.48) : RGBA(0.94, 0.95, 1.0)
            blob(ctx, Vec2(-10, -10 + bob * 0.3), 1.8, fill)
            blob(ctx, Vec2(-6, -5 + bob * 0.5), 2.8, fill)
            for (p, r) in [(Vec2(-2, 6), 7.5), (Vec2(8, 7), 7.0), (Vec2(3, 12), 7.0), (Vec2(3, 4), 8.5)] as [(Vec2, Double)] {
                blob(ctx, p + Vec2(0, bob), r, fill)
            }
            ctx.setFillColor(fill.cg)
            for (p, r) in [(Vec2(-2, 6), 6.6), (Vec2(8, 7), 6.1), (Vec2(3, 12), 6.1), (Vec2(3, 4), 7.6)] as [(Vec2, Double)] {
                let c = p + Vec2(0, bob)
                ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            }
            let mid = Vec2(3, 7 + bob)
            if dark {
                ctx.setStrokeColor(RGBA(0.12, 0.10, 0.14).cg)
                ctx.setLineWidth(1.4)
                ctx.move(to: (mid + Vec2(-7, 1)).cg)
                for k in 1...7 { ctx.addLine(to: (mid + Vec2(-7 + Double(k) * 2, (k % 2 == 0 ? 1.0 : -1.0) * 3 * (0.6 + 0.4 * sin(t * 9 + Double(k))))).cg) }
                ctx.strokePath()
                ctx.setFillColor(RGBA(1.0, 0.85, 0.2).cg)
                let bolt = CGMutablePath()
                bolt.addLines(between: [CGPoint(x: 12, y: -2), CGPoint(x: 9, y: -8), CGPoint(x: 11.5, y: -8), CGPoint(x: 8.5, y: -14), CGPoint(x: 14, y: -6), CGPoint(x: 11.5, y: -6)])
                bolt.closeSubpath()
                outlined(ctx, bolt, RGBA(1.0, 0.85, 0.2), width: 1)
            } else if let s = e.dream {
                ctx.saveGState()
                ctx.translateBy(x: mid.x, y: mid.y)
                let k = 11 / max(s.size, 8)
                ctx.scaleBy(x: k, y: k)
                InsectRenderer.draw(Insect.portrait(s, at: .zero, heading: .pi / 2), in: ctx)
                ctx.restoreGState()
            } else {
                // The cursor arrow.
                let a = CGMutablePath()
                a.addLines(between: [CGPoint(x: mid.x - 3, y: mid.y + 6), CGPoint(x: mid.x - 3, y: mid.y - 5), CGPoint(x: mid.x, y: mid.y - 2),
                                     CGPoint(x: mid.x + 2.5, y: mid.y - 6.5), CGPoint(x: mid.x + 4, y: mid.y - 5.5), CGPoint(x: mid.x + 1.5, y: mid.y - 1),
                                     CGPoint(x: mid.x + 5, y: mid.y - 1)])
                a.closeSubpath()
                outlined(ctx, a, RGBA(1, 1, 1), width: 1.2)
            }
        case .dizzy:
            for i in 0..<3 {
                let a = t * 5 + Double(i) * 2 * .pi / 3
                star(ctx, Vec2(cos(a) * 10, sin(a) * 4), 4, RGBA(1.0, 0.86, 0.3))
            }
        }
        ctx.restoreGState()
    }

    // MARK: Shapes (outlined so they read on any wallpaper)

    private static func outlined(_ ctx: CGContext, _ path: CGPath, _ fill: RGBA, width: Double = 2.2) {
        ctx.addPath(path); ctx.setStrokeColor(ink.cg); ctx.setLineWidth(width); ctx.strokePath()
        ctx.addPath(path); ctx.setFillColor(fill.cg); ctx.fillPath()
    }

    private static func heart(_ ctx: CGContext, _ c: Vec2, _ r: Double, _ color: RGBA) {
        let p = CGMutablePath()
        let bottom = c + Vec2(0, -r)
        p.move(to: bottom.cg)
        p.addCurve(to: (c + Vec2(0, r * 0.45)).cg, control1: (c + Vec2(-r * 1.4, -r * 0.1)).cg, control2: (c + Vec2(-r * 0.9, r * 1.25)).cg)
        p.addCurve(to: bottom.cg, control1: (c + Vec2(r * 0.9, r * 1.25)).cg, control2: (c + Vec2(r * 1.4, -r * 0.1)).cg)
        outlined(ctx, p, color)
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.7))
        ctx.fillEllipse(in: CGRect(x: c.x - r * 0.65, y: c.y + r * 0.05, width: r * 0.35, height: r * 0.3))
    }

    private static func blob(_ ctx: CGContext, _ c: Vec2, _ r: Double, _ color: RGBA) {
        outlined(ctx, CGPath(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r), transform: nil), color, width: 1.6)
    }

    private static func drop(_ ctx: CGContext, _ c: Vec2, _ color: RGBA) {
        let p = CGMutablePath()
        p.move(to: (c + Vec2(0, 8)).cg)
        p.addCurve(to: (c + Vec2(0, -6)).cg, control1: (c + Vec2(-3, 3)).cg, control2: (c + Vec2(-7, -6)).cg)
        p.addCurve(to: (c + Vec2(0, 8)).cg, control1: (c + Vec2(7, -6)).cg, control2: (c + Vec2(3, 3)).cg)
        outlined(ctx, p, color)
    }

    /// Four bulging arcs: the classic cross-vein anger mark.
    private static func angerMark(_ ctx: CGContext) {
        let red = RGBA(0.95, 0.22, 0.2)
        for q in 0..<4 {
            let a = Double(q) * .pi / 2 + .pi / 4
            let corner = Vec2.fromAngle(a, length: 9.5)
            let p = CGMutablePath()
            p.addArc(center: corner.cg, radius: 6, startAngle: a + .pi - 0.85, endAngle: a + .pi + 0.85, clockwise: false)
            ctx.addPath(p); ctx.setStrokeColor(ink.cg); ctx.setLineWidth(5.4); ctx.strokePath()
            ctx.addPath(p); ctx.setStrokeColor(red.cg); ctx.setLineWidth(3); ctx.strokePath()
        }
    }

    private static func star(_ ctx: CGContext, _ c: Vec2, _ r: Double, _ color: RGBA) {
        let p = CGMutablePath()
        for i in 0..<8 {
            let rr = i % 2 == 0 ? r : r * 0.38
            let pt = c + Vec2.fromAngle(Double(i) * .pi / 4 + .pi / 2, length: rr)
            if i == 0 { p.move(to: pt.cg) } else { p.addLine(to: pt.cg) }
        }
        p.closeSubpath()
        outlined(ctx, p, color, width: 1.6)
    }

    private static func glyph(_ ctx: CGContext, _ text: String, _ size: Double, _ color: RGBA, wobble: Double = 0) {
        let font = CTFontCreateWithName("Helvetica-Bold" as CFString, size, nil)
        guard let path = glyphPath(text, font: font) else { return }
        let b = path.boundingBoxOfPath
        ctx.saveGState()
        ctx.rotate(by: wobble)
        ctx.translateBy(x: -b.midX, y: -b.midY)
        ctx.addPath(path); ctx.setStrokeColor(ink.cg); ctx.setLineWidth(size * 0.16); ctx.strokePath()
        ctx.addPath(path); ctx.setFillColor(color.cg); ctx.fillPath()
        ctx.restoreGState()
    }

    private static func glyphPath(_ text: String, font: CTFont) -> CGPath? {
        let chars = Array(text.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: chars.count)
        guard CTFontGetGlyphsForCharacters(font, chars, &glyphs, chars.count) else { return nil }
        let out = CGMutablePath()
        var x = 0.0
        for g in glyphs {
            if let gp = CTFontCreatePathForGlyph(font, g, nil) { out.addPath(gp, transform: CGAffineTransform(translationX: x, y: 0)) }
            var adv = CGSize.zero
            CTFontGetAdvancesForGlyphs(font, .horizontal, [g], &adv, 1)
            x += adv.width
        }
        return out
    }
}
