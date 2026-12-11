import CoreGraphics
import Foundation
import SpiderCore

/// Stylised spider used by the "cute" and "pixel" styles: rounded body, expressive eyes,
/// outlined legs, flat cel shading. Every option comes from `SpiderLook`.
enum CuteSpiderRenderer {
    struct Palette {
        var name: String
        var body: RGBA
        var outline: RGBA
        var accent: RGBA      // feet, knee bands, pattern, blush
        var shade: RGBA

        static let all: [Palette] = [
            Palette(name: "Bosco", body: RGBA(0.44, 0.31, 0.22), outline: RGBA(0.16, 0.10, 0.06), accent: RGBA(0.86, 0.66, 0.42), shade: RGBA(0.32, 0.21, 0.14)),
            Palette(name: "Notte", body: RGBA(0.22, 0.21, 0.25), outline: RGBA(0.06, 0.06, 0.08), accent: RGBA(0.92, 0.78, 0.36), shade: RGBA(0.15, 0.14, 0.18)),
            Palette(name: "Cenere", body: RGBA(0.52, 0.50, 0.48), outline: RGBA(0.18, 0.17, 0.17), accent: RGBA(0.86, 0.84, 0.80), shade: RGBA(0.38, 0.36, 0.35)),
            Palette(name: "Ruggine", body: RGBA(0.62, 0.32, 0.18), outline: RGBA(0.24, 0.10, 0.05), accent: RGBA(0.98, 0.78, 0.50), shade: RGBA(0.47, 0.22, 0.12)),
            Palette(name: "Prugna", body: RGBA(0.38, 0.27, 0.46), outline: RGBA(0.15, 0.09, 0.20), accent: RGBA(1.00, 0.56, 0.72), shade: RGBA(0.27, 0.18, 0.34)),
            Palette(name: "Laguna", body: RGBA(0.20, 0.40, 0.46), outline: RGBA(0.05, 0.15, 0.18), accent: RGBA(0.56, 0.96, 0.84), shade: RGBA(0.13, 0.29, 0.34)),
            Palette(name: "Fragola", body: RGBA(0.80, 0.30, 0.32), outline: RGBA(0.32, 0.08, 0.10), accent: RGBA(1.00, 0.90, 0.68), shade: RGBA(0.62, 0.20, 0.23)),
            Palette(name: "Lilla", body: RGBA(0.62, 0.52, 0.84), outline: RGBA(0.26, 0.18, 0.40), accent: RGBA(1.00, 0.76, 0.86), shade: RGBA(0.48, 0.39, 0.70)),
            Palette(name: "Muschio", body: RGBA(0.36, 0.42, 0.24), outline: RGBA(0.12, 0.15, 0.06), accent: RGBA(0.86, 0.90, 0.56), shade: RGBA(0.26, 0.31, 0.16)),
            // Rewards (Achievements.rewardPalette).
            Palette(name: "Oro", body: RGBA(0.80, 0.60, 0.18), outline: RGBA(0.32, 0.21, 0.04), accent: RGBA(1.00, 0.93, 0.58), shade: RGBA(0.62, 0.44, 0.10)),
            Palette(name: "Ghiaccio", body: RGBA(0.60, 0.78, 0.90), outline: RGBA(0.14, 0.28, 0.40), accent: RGBA(0.96, 0.99, 1.00), shade: RGBA(0.46, 0.63, 0.78)),
            Palette(name: "Corallo", body: RGBA(0.95, 0.48, 0.40), outline: RGBA(0.40, 0.13, 0.10), accent: RGBA(1.00, 0.87, 0.66), shade: RGBA(0.78, 0.36, 0.30)),
            Palette(name: "Ossidiana", body: RGBA(0.13, 0.12, 0.16), outline: RGBA(0.02, 0.02, 0.03), accent: RGBA(0.70, 0.45, 1.00), shade: RGBA(0.08, 0.07, 0.11)),
            Palette(name: "Aurora", body: RGBA(0.20, 0.36, 0.52), outline: RGBA(0.05, 0.10, 0.17), accent: RGBA(0.58, 1.00, 0.66), shade: RGBA(0.32, 0.22, 0.52)),
            Palette(name: "Smeraldo", body: RGBA(0.10, 0.52, 0.34), outline: RGBA(0.02, 0.18, 0.10), accent: RGBA(0.82, 1.00, 0.70), shade: RGBA(0.06, 0.38, 0.24)),
        ]

        static func index(seed: UInt64, look: SpiderLook) -> Int {
            // Automatic colours only use the base palettes, so adding rewards never changes a spider's look.
            look.paletteIndex >= 0 && look.paletteIndex < all.count ? look.paletteIndex : Int(seed % UInt64(Achievements.basePalettes))
        }

        static func make(seed: UInt64, look: SpiderLook, teneral: Double, premolt: Double, exuvia: Bool) -> Palette {
            var p = all[index(seed: seed, look: look)]
            if exuvia {
                return Palette(name: p.name, body: RGBA(0.95, 0.88, 0.74, 0.55), outline: RGBA(0.70, 0.58, 0.42, 0.7),
                               accent: RGBA(0.98, 0.92, 0.80, 0.5), shade: RGBA(0.86, 0.76, 0.60, 0.5))
            }
            let pale = RGBA(0.98, 0.93, 0.86)
            p.body = p.body.mix(pale, teneral * 0.65).scaled(1 - premolt * 0.3)
            p.shade = p.shade.mix(pale, teneral * 0.5).scaled(1 - premolt * 0.3)
            p.outline = p.outline.mix(pale, teneral * 0.3)
            return p
        }
    }

    // Body frame at scale 1 (x forward, y left).
    static let headC = Vec2(2.5, 0), headR = Vec2(11.5, 10.5)
    static let abdC = Vec2(-16, 0), abdR = Vec2(15.5, 13)

    static func bodyK(_ look: SpiderLook) -> Double { look.chubbiness }

    static func draw(_ pose: SpiderPose, in ctx: CGContext, shadow: Bool) {
        let look = pose.look
        let pal = Palette.make(seed: pose.appearanceSeed, look: look, teneral: pose.teneral, premolt: pose.premolt, exuvia: pose.isExuvia)
        let s = pose.scale
        let k = bodyK(look)
        ctx.saveGState()
        let lift = 1 + pose.elevation * 0.1
        if lift != 1 {
            ctx.translateBy(x: pose.position.x, y: pose.position.y)
            ctx.scaleBy(x: lift, y: lift)
            ctx.translateBy(x: -pose.position.x, y: -pose.position.y)
        }
        if shadow && !pose.isExuvia { drawShadow(pose, k: k, ctx: ctx) }
        drawLegs(pose, pal: pal, ctx: ctx)

        ctx.saveGState()
        ctx.translateBy(x: pose.position.x, y: pose.position.y)
        ctx.rotate(by: pose.heading)
        ctx.scaleBy(x: s * k, y: s * k)
        let b = pose.isExuvia ? 0 : pose.bounce * 0.035 + sin(pose.breathing * 2.2) * 0.01
        ctx.scaleBy(x: 1 + b, y: 1 - b)
        drawAbdomen(pose, pal: pal, ctx: ctx)
        drawPalps(pose, pal: pal, ctx: ctx)
        drawHead(pose, pal: pal, ctx: ctx)
        ctx.restoreGState()
        ctx.restoreGState()
    }

    // MARK: Parts

    private static func drawShadow(_ pose: SpiderPose, k: Double, ctx: CGContext) {
        let s = pose.scale
        let off = SpiderRenderer.shadowDir * ((pose.hipHeight + pose.elevation * 40 * s) * 0.6)
        let alpha = 0.26 * (1 - pose.elevation * 0.4)
        ctx.saveGState()
        ctx.setLineCap(.round)
        let legs = CGMutablePath()
        for leg in pose.legs {
            legs.addLines(between: [leg.hip, leg.knee, leg.foot].map { ($0.p + SpiderRenderer.shadowDir * ($0.h * 0.6 + pose.elevation * 30 * s)).cg })
        }
        ctx.addPath(legs)
        ctx.setStrokeColor(CGColor(gray: 0, alpha: alpha * 0.45))
        ctx.setLineWidth(3.2 * s)
        ctx.strokePath()
        ctx.translateBy(x: pose.position.x + off.x, y: pose.position.y + off.y)
        ctx.rotate(by: pose.heading)
        ctx.scaleBy(x: s * k, y: s * k)
        for (g, a) in [(1.22, 0.25), (1.1, 0.4), (1.0, 0.6)] {
            ctx.setFillColor(CGColor(gray: 0, alpha: alpha * a))
            ctx.fillEllipse(in: rect(headC, headR * g))
            ctx.fillEllipse(in: rect(abdC, abdR * g))
        }
        ctx.restoreGState()
    }

    private static func drawLegs(_ pose: SpiderPose, pal: Palette, ctx: CGContext) {
        let s = pose.scale
        let outline = pose.look.outline
        let order = pose.legs.indices.sorted { pose.legs[$0].knee.h < pose.legs[$1].knee.h }
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        for i in order {
            let leg = pose.legs[i]
            // Two straight segments (femur, tibia+tarsus) read more spider-like than a curve.
            let path = CGMutablePath()
            path.addLines(between: [leg.hip.p.cg, leg.knee.p.cg, leg.foot.p.cg])
            if outline {
                ctx.addPath(path)
                ctx.setStrokeColor(pal.outline.cg)
                ctx.setLineWidth(5.0 * s)
                ctx.strokePath()
            }
            let raised = min(leg.knee.h / (24 * s), 1)
            ctx.addPath(path)
            ctx.setStrokeColor(pal.shade.mix(pal.body, 0.4 + raised * 0.6).cg)
            ctx.setLineWidth(3.2 * s)
            ctx.strokePath()
            ctx.addPath(path)
            ctx.setStrokeColor(CGColor(gray: 1, alpha: pose.isExuvia ? 0.08 : 0.14))
            ctx.setLineWidth(0.9 * s)
            ctx.strokePath()
            // Pale band below the knee and a small tarsus tip.
            let band = leg.knee.p.lerp(to: leg.foot.p, 0.18)
            dot(ctx, band, 1.4 * s, fill: pal.accent.alpha(pal.accent.a * 0.75), outline: outline ? pal.outline : nil, width: 0.7 * s)
            dot(ctx, leg.foot.p, 1.9 * s, fill: pal.accent.mix(pal.body, 0.35), outline: outline ? pal.outline : nil, width: 0.9 * s)
        }
        ctx.restoreGState()
    }

    private static func drawAbdomen(_ pose: SpiderPose, pal: Palette, ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: -6, y: 0)
        ctx.rotate(by: pose.abdomenSwing)
        ctx.translateBy(x: 6, y: 0)
        let r = rect(abdC, abdR)
        celFill(ctx, ellipse: r, pal: pal, outline: pose.look.outline)
        ctx.saveGState()
        ctx.addEllipse(in: r)
        ctx.clip()
        drawPattern(pose.look.pattern, molts: pose.moltCount, pal: pal, exuvia: pose.isExuvia, ctx: ctx)
        ctx.restoreGState()
        gloss(ctx, center: abdC + Vec2(4, 5.5), radii: Vec2(4.5, 2.4), exuvia: pose.isExuvia)
        dot(ctx, abdC - Vec2(abdR.x + 0.5, 0), 1.5, fill: pal.shade, outline: pose.look.outline ? pal.outline : nil, width: 1)
        ctx.restoreGState()
    }

    private static func drawPattern(_ pattern: SpiderPattern, molts: Int, pal: Palette, exuvia: Bool, ctx: CGContext) {
        let accent = pal.accent.alpha(pal.accent.a * (exuvia ? 0.35 : 0.8))
        ctx.setFillColor(accent.cg)
        ctx.setStrokeColor(accent.cg)
        ctx.setLineCap(.round)
        // Each molt adds a little detail.
        let extra = min(molts, 4)
        switch pattern {
        case .none:
            break
        case .spots:
            for k in 0..<(2 + extra) {
                let x = abdC.x + 6 - Double(k) * 4.2
                for side in [-1.0, 1.0] { ctx.fillEllipse(in: rect(Vec2(x, side * (4.5 - Double(k) * 0.5)), Vec2(1.5, 1.5))) }
            }
        case .stripes:
            ctx.setLineWidth(2.2)
            for k in 0..<(2 + extra / 2) {
                let x = abdC.x + 4 - Double(k) * 5.5
                ctx.move(to: CGPoint(x: x, y: -abdR.y)); ctx.addLine(to: CGPoint(x: x - 1.5, y: abdR.y))
            }
            ctx.strokePath()
        case .chevrons:
            ctx.setLineWidth(1.6)
            for k in 0..<(3 + extra / 2) {
                let x = abdC.x + 7 - Double(k) * 4.0
                let w = 5.5 - Double(k) * 0.6
                ctx.move(to: CGPoint(x: x - 2.4, y: w)); ctx.addLine(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x - 2.4, y: -w))
            }
            ctx.strokePath()
        case .heart:
            heart(ctx, center: abdC + Vec2(-1, 0), size: 7)
            for k in 0..<extra {
                let side: Double = k % 2 == 0 ? 1 : -1
                ctx.fillEllipse(in: rect(abdC + Vec2(-1 - Double(k / 2) * 3.2, side * 8), Vec2(1.4, 1.4)))
            }
        }
    }

    private static func drawPalps(_ pose: SpiderPose, pal: Palette, ctx: CGContext) {
        for side in [-1.0, 1.0] {
            let wave = sin(pose.palpPhase + (side > 0 ? 0 : 1.6)) * 0.25 + pose.palpRaise * 0.3
            let base = Vec2(10, side * 5.5)
            let tip = base + Vec2.fromAngle(side * (0.45 + wave), length: 5.5)
            ctx.setLineCap(.round)
            if pose.look.outline {
                ctx.setStrokeColor(pal.outline.cg)
                ctx.setLineWidth(4.0)
                ctx.move(to: base.cg); ctx.addLine(to: tip.cg); ctx.strokePath()
            }
            ctx.setStrokeColor(pal.body.cg)
            ctx.setLineWidth(2.3)
            ctx.move(to: base.cg); ctx.addLine(to: tip.cg); ctx.strokePath()
        }
    }

    private static func drawHead(_ pose: SpiderPose, pal: Palette, ctx: CGContext) {
        let r = rect(headC, headR)
        celFill(ctx, ellipse: r, pal: pal, outline: pose.look.outline)
        gloss(ctx, center: headC + Vec2(-5.5, 4.5), radii: Vec2(3, 1.6), exuvia: pose.isExuvia)

        // Fangs.
        let open = pose.isExuvia ? 0 : pose.chelicerae
        for side in [-1.0, 1.0] {
            let c = Vec2(13.4, side * (1.3 + open * 0.9))
            let path = CGMutablePath()
            path.move(to: (c + Vec2(-1.0, side * 0.8)).cg)
            path.addLine(to: (c + Vec2(1.8, -side * 0.1)).cg)
            path.addLine(to: (c + Vec2(-1.0, -side * 0.8)).cg)
            path.closeSubpath()
            ctx.addPath(path)
            ctx.setFillColor(pal.accent.mix(RGBA(1, 1, 1), 0.6).alpha(pose.isExuvia ? 0.4 : 1).cg)
            ctx.fillPath()
            if pose.look.outline {
                ctx.addPath(path)
                ctx.setStrokeColor(pal.outline.cg)
                ctx.setLineWidth(0.7)
                ctx.strokePath()
            }
        }

        let R = eyeRadius(pose.look.eyeSize)
        if pose.look.blush && !pose.isExuvia {
            ctx.setFillColor(pal.accent.alpha(pose.expression == .happy ? 0.7 : 0.4).cg)
            for side in [-1.0, 1.0] { ctx.fillEllipse(in: rect(Vec2(2.5, side * (R * 2 + 0.6)), Vec2(2.2, 1.3))) }
        }
        // Small eyes keep the second spider eye pair visible behind the main ones.
        if pose.look.eyeSize == .small && !pose.isExuvia {
            ctx.setFillColor(CGColor(srgbRed: 0.05, green: 0.04, blue: 0.06, alpha: 1))
            for side in [-1.0, 1.0] { ctx.fillEllipse(in: rect(Vec2(3.4, side * 7.6), Vec2(1.3, 1.3))) }
        }
        for side in [-1.0, 1.0] { drawEye(pose, at: Vec2(8.6, side * (R + 1.3)), side: side, R: R, pal: pal, ctx: ctx) }
    }

    static func eyeRadius(_ e: EyeSize) -> Double {
        switch e {
        case .small: return 3.3
        case .medium: return 4.3
        case .large: return 5.4
        }
    }

    private static func drawEye(_ pose: SpiderPose, at c: Vec2, side: Double, R: Double, pal: Palette, ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        if pose.isExuvia {
            ctx.setStrokeColor(pal.outline.cg)
            ctx.setLineWidth(0.8)
            ctx.strokeEllipse(in: rect(c, Vec2(R, R)))
            return
        }
        let closed = pose.expression == .sleepy || (pose.expression == .happy && pose.chelicerae < 0.2)
        if closed || pose.blink > 0.85 {
            ctx.setStrokeColor(pal.outline.cg)
            ctx.setLineWidth(1.3)
            ctx.setLineCap(.round)
            if pose.expression == .happy {
                ctx.addArc(center: (c - Vec2(1, 0)).cg, radius: R * 0.75, startAngle: -.pi / 2.2, endAngle: .pi / 2.2, clockwise: false)
            } else {
                ctx.move(to: (c + Vec2(0, -R * 0.8)).cg)
                ctx.addQuadCurve(to: (c + Vec2(0, R * 0.8)).cg, control: (c + Vec2(1.4, 0)).cg)
            }
            ctx.strokePath()
            return
        }
        let eye = rect(c, Vec2(R, R * (1 - pose.blink)))
        // Small eyes are glossy black like a real spider's; larger ones show a pupil.
        let glossyBlack = pose.look.eyeSize == .small
        ctx.setFillColor(glossyBlack ? CGColor(srgbRed: 0.05, green: 0.04, blue: 0.06, alpha: 1) : CGColor(gray: 1, alpha: 1))
        ctx.fillEllipse(in: eye)
        ctx.addEllipse(in: eye)
        ctx.clip()
        let look = Vec2.fromAngle(pose.lookAngle, length: R * 0.35 * max(pose.lookAmount, 0.35))
        if glossyBlack {
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.9))
            let hr = R * (pose.expression == .scared ? 0.22 : 0.34)
            ctx.fillEllipse(in: rect(c + Vec2(-0.3, 0.8) + look, Vec2(hr, hr)))
        } else {
            let pupilR = R * (pose.expression == .scared ? 0.34 : 0.62)
            let pc = c + Vec2(0.8, 0) + look * ((R - pupilR) / max(R * 0.35, 0.01))
            ctx.setFillColor(CGColor(srgbRed: 0.06, green: 0.05, blue: 0.08, alpha: 1))
            ctx.fillEllipse(in: rect(pc, Vec2(pupilR, pupilR)))
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.95))
            ctx.fillEllipse(in: rect(pc + Vec2(-0.5, 0.8), Vec2(pupilR * 0.4, pupilR * 0.4)))
        }
        if pose.expression == .angry {
            // Frowning lid: low over the inner front corner of each eye.
            ctx.setFillColor(pal.body.cg)
            let lid = CGMutablePath()
            lid.move(to: (c + Vec2(R * 1.4, side * R * 1.3)).cg)
            lid.addLine(to: (c + Vec2(R * 1.4, -side * R * 1.4)).cg)
            lid.addLine(to: (c + Vec2(-R * 0.2, -side * R * 1.4)).cg)
            lid.closeSubpath()
            ctx.addPath(lid)
            ctx.fillPath()
        }
        if pose.expression == .focused {
            ctx.setFillColor(pal.body.cg)
            let lid = CGMutablePath()
            lid.move(to: (c + Vec2(-R, side * R * 1.2)).cg)
            lid.addLine(to: (c + Vec2(R * 1.2, side * R * 1.2)).cg)
            lid.addLine(to: (c + Vec2(R * 1.2, side * R * 0.15)).cg)
            lid.addLine(to: (c + Vec2(-R, side * R * 0.75)).cg)
            lid.closeSubpath()
            ctx.addPath(lid)
            ctx.fillPath()
        }
        ctx.resetClip()
        if pose.look.outline {
            ctx.setStrokeColor(pal.outline.cg)
            ctx.setLineWidth(0.9)
            ctx.strokeEllipse(in: eye)
        }
        if pose.expression == .angry {
            // V-shaped brows: inner ends low over the eyes.
            ctx.setStrokeColor(pal.outline.cg)
            ctx.setLineWidth(max(1.4, R * 0.42))
            ctx.setLineCap(.round)
            ctx.move(to: (c + Vec2(R * 0.9, -side * R * 0.7)).cg)
            ctx.addLine(to: (c + Vec2(R * 2.0, side * R * 0.9)).cg)
            ctx.strokePath()
        }
    }

    // MARK: Helpers

    static func rect(_ c: Vec2, _ r: Vec2) -> CGRect { CGRect(x: c.x - r.x, y: c.y - r.y, width: 2 * r.x, height: 2 * r.y) }

    private static func celFill(_ ctx: CGContext, ellipse r: CGRect, pal: Palette, outline: Bool) {
        ctx.saveGState()
        ctx.addEllipse(in: r)
        ctx.clip()
        ctx.setFillColor(pal.shade.cg)
        ctx.fill(r)
        ctx.setFillColor(pal.body.cg)
        ctx.fillEllipse(in: r.insetBy(dx: r.width * 0.06, dy: r.height * 0.06).offsetBy(dx: -r.width * 0.05, dy: r.height * 0.07))
        ctx.restoreGState()
        if outline {
            ctx.setStrokeColor(pal.outline.cg)
            ctx.setLineWidth(1.3)
            ctx.strokeEllipse(in: r)
        }
    }

    private static func gloss(_ ctx: CGContext, center: Vec2, radii: Vec2, exuvia: Bool) {
        ctx.setFillColor(CGColor(gray: 1, alpha: exuvia ? 0.12 : 0.22))
        ctx.fillEllipse(in: rect(center, radii))
    }

    private static func dot(_ ctx: CGContext, _ c: Vec2, _ r: Double, fill: RGBA, outline: RGBA?, width: Double) {
        let rr = CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
        ctx.setFillColor(fill.cg)
        ctx.fillEllipse(in: rr)
        if let outline {
            ctx.setStrokeColor(outline.cg)
            ctx.setLineWidth(width)
            ctx.strokeEllipse(in: rr)
        }
    }

    private static func heart(_ ctx: CGContext, center c: Vec2, size: Double) {
        let p = CGMutablePath()
        let tip = c + Vec2(-size * 0.75, 0)
        p.move(to: tip.cg)
        p.addCurve(to: (c + Vec2(size * 0.45, size * 0.05)).cg, control1: (c + Vec2(-size * 0.2, size * 0.9)).cg, control2: (c + Vec2(size * 0.75, size * 0.75)).cg)
        p.addCurve(to: tip.cg, control1: (c + Vec2(size * 0.75, -size * 0.75)).cg, control2: (c + Vec2(-size * 0.2, -size * 0.9)).cg)
        ctx.addPath(p)
        ctx.fillPath()
    }

    static func hitTest(_ pose: SpiderPose, point p: Vec2, tolerance: Double) -> Bool {
        let s = pose.scale * bodyK(pose.look) * (1 + pose.elevation * 0.1)
        let local = (p - pose.position).rotated(by: -pose.heading) / s
        let t = tolerance / s
        func inE(_ c: Vec2, _ r: Vec2) -> Bool { pow((local.x - c.x) / (r.x + t), 2) + pow((local.y - c.y) / (r.y + t), 2) <= 1 }
        if inE(headC, headR) || inE(abdC, abdR) || inE(Vec2(13, 0), Vec2(4, 8)) { return true }
        for leg in pose.legs {
            if distanceToSegment(p, leg.hip.p, leg.knee.p) < 2.6 * pose.scale + tolerance ||
                distanceToSegment(p, leg.knee.p, leg.foot.p) < 2.6 * pose.scale + tolerance { return true }
        }
        return false
    }
}

/// Palettes of the stylised spider, for customisation UIs.
public enum SpiderPalettes {
    public static var count: Int { CuteSpiderRenderer.Palette.all.count }
    public static func name(_ i: Int) -> String {
        let it = CuteSpiderRenderer.Palette.all[i].name
        let en = ["Bosco": "Forest", "Notte": "Night", "Cenere": "Ash", "Ruggine": "Rust", "Prugna": "Plum",
                  "Laguna": "Lagoon", "Fragola": "Strawberry", "Lilla": "Lilac", "Muschio": "Moss",
                  "Oro": "Gold", "Ghiaccio": "Ice", "Corallo": "Coral", "Ossidiana": "Obsidian", "Aurora": "Aurora", "Smeraldo": "Emerald"]
        return tr(it, en[it] ?? it)
    }
    public static func colors(_ i: Int) -> (body: RGBA, accent: RGBA, outline: RGBA) {
        let p = CuteSpiderRenderer.Palette.all[i]
        return (p.body, p.accent, p.outline)
    }
    /// Palette used when the look asks for the automatic choice.
    public static func automaticIndex(seed: UInt64) -> Int { CuteSpiderRenderer.Palette.index(seed: seed, look: SpiderLook()) }
}
