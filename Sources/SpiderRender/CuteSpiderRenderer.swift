import CoreGraphics
import Foundation
import SpiderCore

/// Arcade look: round chunky body, big expressive eyes, chubby outlined legs, flat
/// cel shading with a gloss highlight, squash & stretch while walking.
enum CuteSpiderRenderer {
    struct Palette {
        var body: RGBA
        var outline: RGBA
        var accent: RGBA      // feet, blush, pattern
        var shade: RGBA

        static let all: [Palette] = [
            Palette(body: RGBA(0.38, 0.27, 0.46), outline: RGBA(0.15, 0.09, 0.20), accent: RGBA(1.00, 0.56, 0.72), shade: RGBA(0.27, 0.18, 0.34)), // plum
            Palette(body: RGBA(0.47, 0.32, 0.23), outline: RGBA(0.19, 0.11, 0.07), accent: RGBA(1.00, 0.74, 0.46), shade: RGBA(0.35, 0.22, 0.15)), // chocolate
            Palette(body: RGBA(0.20, 0.40, 0.46), outline: RGBA(0.05, 0.15, 0.18), accent: RGBA(0.56, 0.96, 0.84), shade: RGBA(0.13, 0.29, 0.34)), // teal
            Palette(body: RGBA(0.26, 0.26, 0.31), outline: RGBA(0.07, 0.07, 0.09), accent: RGBA(1.00, 0.84, 0.36), shade: RGBA(0.18, 0.18, 0.22)), // charcoal
            Palette(body: RGBA(0.84, 0.33, 0.35), outline: RGBA(0.34, 0.09, 0.11), accent: RGBA(1.00, 0.92, 0.70), shade: RGBA(0.66, 0.22, 0.25)), // strawberry
            Palette(body: RGBA(0.62, 0.52, 0.84), outline: RGBA(0.26, 0.18, 0.40), accent: RGBA(1.00, 0.76, 0.86), shade: RGBA(0.48, 0.39, 0.70)), // lilac
        ]

        static func make(seed: UInt64, teneral: Double, premolt: Double, exuvia: Bool) -> Palette {
            var p = all[Int(seed % UInt64(all.count))]
            if exuvia {
                return Palette(body: RGBA(0.95, 0.88, 0.74, 0.55), outline: RGBA(0.70, 0.58, 0.42, 0.7),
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
    static let headC = Vec2(3, 0), headR = Vec2(12.5, 12)
    static let abdC = Vec2(-16, 0), abdR = Vec2(16, 14.5)
    /// Whole-body size relative to the rig: chubby body on short legs.
    static let bodyK = 1.08

    static func draw(_ pose: SpiderPose, in ctx: CGContext, shadow: Bool) {
        let pal = Palette.make(seed: pose.appearanceSeed, teneral: pose.teneral, premolt: pose.premolt, exuvia: pose.isExuvia)
        let s = pose.scale
        ctx.saveGState()
        let lift = 1 + pose.elevation * 0.1
        if lift != 1 {
            ctx.translateBy(x: pose.position.x, y: pose.position.y)
            ctx.scaleBy(x: lift, y: lift)
            ctx.translateBy(x: -pose.position.x, y: -pose.position.y)
        }
        if shadow && !pose.isExuvia { drawShadow(pose, ctx: ctx) }
        drawLegs(pose, pal: pal, ctx: ctx)

        ctx.saveGState()
        ctx.translateBy(x: pose.position.x, y: pose.position.y)
        ctx.rotate(by: pose.heading)
        ctx.scaleBy(x: s * bodyK, y: s * bodyK)
        // Squash & stretch with the gait; gentle breathing when idle.
        let b = pose.isExuvia ? 0 : pose.bounce * 0.06 + sin(pose.breathing * 2.2) * 0.012
        ctx.scaleBy(x: 1 + b, y: 1 - b)
        drawAbdomen(pose, pal: pal, ctx: ctx)
        drawPalps(pose, pal: pal, ctx: ctx)
        drawHead(pose, pal: pal, ctx: ctx)
        ctx.restoreGState()
        ctx.restoreGState()
    }

    // MARK: Parts

    private static func drawShadow(_ pose: SpiderPose, ctx: CGContext) {
        let s = pose.scale
        let off = SpiderRenderer.shadowDir * ((pose.hipHeight + pose.elevation * 40 * s) * 0.6)
        let alpha = 0.26 * (1 - pose.elevation * 0.4)
        ctx.saveGState()
        ctx.setLineCap(.round)
        let legs = CGMutablePath()
        for leg in pose.legs {
            legs.addLines(between: [leg.hip, leg.knee, leg.foot].map { (($0.p + SpiderRenderer.shadowDir * ($0.h * 0.6 + pose.elevation * 30 * s))).cg })
        }
        ctx.addPath(legs)
        ctx.setStrokeColor(CGColor(gray: 0, alpha: alpha * 0.45))
        ctx.setLineWidth(3.6 * s)
        ctx.strokePath()
        ctx.translateBy(x: pose.position.x + off.x, y: pose.position.y + off.y)
        ctx.rotate(by: pose.heading)
        ctx.scaleBy(x: s * bodyK, y: s * bodyK)
        for (g, a) in [(1.22, 0.25), (1.1, 0.4), (1.0, 0.6)] {
            ctx.setFillColor(CGColor(gray: 0, alpha: alpha * a))
            ctx.fillEllipse(in: rect(headC, headR * g))
            ctx.fillEllipse(in: rect(abdC, abdR * g))
        }
        ctx.restoreGState()
    }

    private static func drawLegs(_ pose: SpiderPose, pal: Palette, ctx: CGContext) {
        let s = pose.scale
        let order = pose.legs.indices.sorted { pose.legs[$0].knee.h < pose.legs[$1].knee.h }
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        for i in order {
            let leg = pose.legs[i]
            let path = CGMutablePath()
            path.move(to: leg.hip.p.cg)
            path.addQuadCurve(to: leg.foot.p.cg, control: (leg.knee.p * 2 - leg.hip.p.lerp(to: leg.foot.p, 0.5)).cg)
            // Outline, fill, then a soft highlight along the top.
            ctx.addPath(path)
            ctx.setStrokeColor(pal.outline.cg)
            ctx.setLineWidth(6.4 * s)
            ctx.strokePath()
            let raised = min(leg.knee.h / (24 * s), 1)
            ctx.addPath(path)
            ctx.setStrokeColor(pal.shade.mix(pal.body, 0.4 + raised * 0.6).cg)
            ctx.setLineWidth(4.2 * s)
            ctx.strokePath()
            ctx.addPath(path)
            ctx.setStrokeColor(CGColor(gray: 1, alpha: pose.isExuvia ? 0.1 : 0.18))
            ctx.setLineWidth(1.0 * s)
            ctx.strokePath()
            // Knee band and round little foot.
            dot(ctx, leg.knee.p, 1.5 * s, fill: pal.accent.alpha(pal.accent.a * 0.8), outline: pal.outline, width: 0.9 * s)
            dot(ctx, leg.foot.p, 3.0 * s, fill: pal.accent, outline: pal.outline, width: 1.1 * s)
        }
        ctx.restoreGState()
    }

    private static func drawAbdomen(_ pose: SpiderPose, pal: Palette, ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: -6, y: 0)
        ctx.rotate(by: pose.abdomenSwing)
        ctx.translateBy(x: 6, y: 0)
        let r = rect(abdC, abdR)
        celFill(ctx, ellipse: r, pal: pal)
        ctx.saveGState()
        ctx.addEllipse(in: r)
        ctx.clip()
        // Pattern grows richer with every molt: heart, then spots around it.
        let accent = pal.accent.alpha(pal.accent.a * (pose.isExuvia ? 0.4 : 0.85))
        ctx.setFillColor(accent.cg)
        heart(ctx, center: abdC + Vec2(-1, 0), size: 7.5)
        let spots = min(pose.moltCount, 6)
        for k in 0..<spots {
            let side: Double = k % 2 == 0 ? 1 : -1
            let row = Double(k / 2)
            let c = abdC + Vec2(-7 - row * 3.2 + 6, side * (8.5 - row * 0.8))
            ctx.fillEllipse(in: rect(c, Vec2(1.6, 1.6)))
        }
        ctx.restoreGState()
        gloss(ctx, center: abdC + Vec2(4, 5.5), radii: Vec2(5.5, 3), exuvia: pose.isExuvia)
        // Spinneret nub.
        dot(ctx, abdC - Vec2(abdR.x + 0.5, 0), 1.6, fill: pal.shade, outline: pal.outline, width: 1)
        ctx.restoreGState()
    }

    private static func drawPalps(_ pose: SpiderPose, pal: Palette, ctx: CGContext) {
        for side in [-1.0, 1.0] {
            let wave = sin(pose.palpPhase + (side > 0 ? 0 : 1.6)) * 0.25 + pose.palpRaise * 0.3
            let base = Vec2(11, side * 7)
            let tip = base + Vec2.fromAngle(side * (0.45 + wave), length: 6)
            ctx.setLineCap(.round)
            ctx.setStrokeColor(pal.outline.cg)
            ctx.setLineWidth(4.6)
            ctx.move(to: base.cg); ctx.addLine(to: tip.cg); ctx.strokePath()
            ctx.setStrokeColor(pal.body.cg)
            ctx.setLineWidth(2.6)
            ctx.move(to: base.cg); ctx.addLine(to: tip.cg); ctx.strokePath()
            dot(ctx, tip, 1.9, fill: pal.accent, outline: pal.outline, width: 0.9)
        }
    }

    private static func drawHead(_ pose: SpiderPose, pal: Palette, ctx: CGContext) {
        let r = rect(headC, headR)
        celFill(ctx, ellipse: r, pal: pal)
        gloss(ctx, center: headC + Vec2(-6, 5), radii: Vec2(3.2, 1.8), exuvia: pose.isExuvia)
        // Fangs: two tiny white teeth that chew while eating.
        let open = pose.isExuvia ? 0 : pose.chelicerae
        for side in [-1.0, 1.0] {
            let c = Vec2(14.2, side * (1.3 + open * 0.9))
            let path = CGMutablePath()
            path.move(to: (c + Vec2(-1.0, side * 0.8)).cg)
            path.addLine(to: (c + Vec2(1.6, -side * 0.1)).cg)
            path.addLine(to: (c + Vec2(-1.0, -side * 0.8)).cg)
            path.closeSubpath()
            ctx.addPath(path)
            ctx.setFillColor(CGColor(gray: 1, alpha: pose.isExuvia ? 0.4 : 1))
            ctx.fillPath()
            ctx.addPath(path)
            ctx.setStrokeColor(pal.outline.cg)
            ctx.setLineWidth(0.7)
            ctx.strokePath()
        }

        // Blush.
        if !pose.isExuvia {
            ctx.setFillColor(pal.accent.alpha(pose.expression == .happy ? 0.75 : 0.45).cg)
            for side in [-1.0, 1.0] { ctx.fillEllipse(in: rect(Vec2(2.8, side * 9.6), Vec2(2.6, 1.6))) }
        }
        for side in [-1.0, 1.0] { drawEye(pose, at: Vec2(8.2, side * 5.6), side: side, pal: pal, ctx: ctx) }
    }

    private static func drawEye(_ pose: SpiderPose, at c: Vec2, side: Double, pal: Palette, ctx: CGContext) {
        let R = 5.4
        ctx.saveGState()
        if pose.isExuvia {
            ctx.setStrokeColor(pal.outline.cg)
            ctx.setLineWidth(0.8)
            ctx.strokeEllipse(in: rect(c, Vec2(R, R)))
            ctx.restoreGState()
            return
        }
        let closed: Bool
        switch pose.expression {
        case .sleepy: closed = true
        case .happy: closed = pose.chelicerae < 0.2   // ^ ^ when content
        default: closed = false
        }
        if closed || pose.blink > 0.85 {
            ctx.setStrokeColor(pal.outline.cg)
            ctx.setLineWidth(1.4)
            ctx.setLineCap(.round)
            if pose.expression == .happy {
                // Happy arc ∩ (seen from above: bulging toward the front).
                ctx.addArc(center: (c - Vec2(1, 0)).cg, radius: R * 0.75, startAngle: -.pi / 2.2, endAngle: .pi / 2.2, clockwise: false)
            } else {
                ctx.move(to: (c + Vec2(0, -R * 0.8)).cg)
                ctx.addQuadCurve(to: (c + Vec2(0, R * 0.8)).cg, control: (c + Vec2(1.6, 0)).cg)
            }
            ctx.strokePath()
            ctx.restoreGState()
            return
        }
        let openY = R * (1 - pose.blink)
        let eye = rect(c, Vec2(R, openY))
        ctx.setFillColor(CGColor(gray: 1, alpha: 1))
        ctx.fillEllipse(in: eye)
        ctx.addEllipse(in: eye)
        ctx.clip()
        // Pupil follows the gaze.
        let pupilR = pose.expression == .scared ? 1.8 : 3.4
        let look = Vec2.fromAngle(pose.lookAngle, length: (R - pupilR - 0.4) * max(pose.lookAmount, 0.35))
        let pc = c + Vec2(0.9, 0) + look
        ctx.setFillColor(CGColor(srgbRed: 0.06, green: 0.05, blue: 0.08, alpha: 1))
        ctx.fillEllipse(in: rect(pc, Vec2(pupilR, pupilR)))
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.95))
        ctx.fillEllipse(in: rect(pc + Vec2(-0.6, 0.9), Vec2(pupilR * 0.42, pupilR * 0.42)))
        ctx.fillEllipse(in: rect(pc + Vec2(0.8, -0.8), Vec2(pupilR * 0.18, pupilR * 0.18)))
        // Focused: an upper lid slants over the eye.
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
        ctx.setStrokeColor(pal.outline.cg)
        ctx.setLineWidth(1.1)
        ctx.strokeEllipse(in: eye)
        ctx.restoreGState()
    }

    // MARK: Helpers

    static func rect(_ c: Vec2, _ r: Vec2) -> CGRect { CGRect(x: c.x - r.x, y: c.y - r.y, width: 2 * r.x, height: 2 * r.y) }

    private static func celFill(_ ctx: CGContext, ellipse r: CGRect, pal: Palette) {
        ctx.saveGState()
        ctx.addEllipse(in: r)
        ctx.clip()
        ctx.setFillColor(pal.shade.cg)
        ctx.fill(r)
        // Lit part: same ellipse nudged toward the light.
        ctx.setFillColor(pal.body.cg)
        ctx.fillEllipse(in: r.insetBy(dx: r.width * 0.06, dy: r.height * 0.06).offsetBy(dx: -r.width * 0.05, dy: r.height * 0.07))
        ctx.restoreGState()
        ctx.setStrokeColor(pal.outline.cg)
        ctx.setLineWidth(1.4)
        ctx.strokeEllipse(in: r)
    }

    private static func gloss(_ ctx: CGContext, center: Vec2, radii: Vec2, exuvia: Bool) {
        ctx.setFillColor(CGColor(gray: 1, alpha: exuvia ? 0.15 : 0.35))
        ctx.fillEllipse(in: rect(center, radii))
        ctx.setFillColor(CGColor(gray: 1, alpha: exuvia ? 0.2 : 0.6))
        ctx.fillEllipse(in: rect(center + Vec2(radii.x * 0.45, radii.y * 0.2), Vec2(radii.y * 0.45, radii.y * 0.45)))
    }

    private static func dot(_ ctx: CGContext, _ c: Vec2, _ r: Double, fill: RGBA, outline: RGBA, width: Double) {
        let rr = CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
        ctx.setFillColor(fill.cg)
        ctx.fillEllipse(in: rr)
        ctx.setStrokeColor(outline.cg)
        ctx.setLineWidth(width)
        ctx.strokeEllipse(in: rr)
    }

    private static func heart(_ ctx: CGContext, center c: Vec2, size: Double) {
        // Points toward the tail (−x) so it reads upright when the spider faces up.
        let p = CGMutablePath()
        let tip = c + Vec2(-size * 0.75, 0)
        p.move(to: tip.cg)
        p.addCurve(to: (c + Vec2(size * 0.45, size * 0.05)).cg, control1: (c + Vec2(-size * 0.2, size * 0.9)).cg, control2: (c + Vec2(size * 0.75, size * 0.75)).cg)
        p.addCurve(to: tip.cg, control1: (c + Vec2(size * 0.75, -size * 0.75)).cg, control2: (c + Vec2(-size * 0.2, -size * 0.9)).cg)
        ctx.addPath(p)
        ctx.fillPath()
    }

    static func hitTest(_ pose: SpiderPose, point p: Vec2, tolerance: Double) -> Bool {
        let s = pose.scale * bodyK * (1 + pose.elevation * 0.1)
        let local = (p - pose.position).rotated(by: -pose.heading) / s
        let t = tolerance / s
        func inE(_ c: Vec2, _ r: Vec2) -> Bool { pow((local.x - c.x) / (r.x + t), 2) + pow((local.y - c.y) / (r.y + t), 2) <= 1 }
        if inE(headC, headR) || inE(abdC, abdR) || inE(Vec2(13, 0), Vec2(4, 8)) { return true }
        for leg in pose.legs {
            if distanceToSegment(p, leg.hip.p, leg.knee.p) < 2.8 * pose.scale + tolerance ||
                distanceToSegment(p, leg.knee.p, leg.foot.p) < 2.8 * pose.scale + tolerance { return true }
        }
        return false
    }
}
