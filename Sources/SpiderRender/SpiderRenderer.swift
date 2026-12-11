import CoreGraphics
import Foundation
import SpiderCore

/// Draws a spider (or an exuvia) from a `SpiderPose` into a CGContext whose user space is
/// global desktop coordinates (y-up). All shading is procedural: no bitmaps are used.
public enum SpiderRenderer {
    /// Light comes from the top-left; shadows fall bottom-right.
    static let lightDir = Vec2(-0.6, 0.8).normalized
    static let shadowDir = Vec2(0.55, -0.75)

    // Body anatomy in the body frame at scale 1 (x forward, y left).
    static let cephCenter = Vec2(1, 0)
    static let cephRadii = Vec2(10.5, 8.4)
    static let abdCenter = Vec2(-19.5, 0)
    static let abdRadii = Vec2(14.5, 10.8)

    public static func draw(_ pose: SpiderPose, in ctx: CGContext, shadow: Bool = true) {
        switch pose.style {
        case .pixel: PixelSpiderRenderer.draw(pose, in: ctx, shadow: shadow); return
        case .cute: CuteSpiderRenderer.draw(pose, in: ctx, shadow: shadow); return
        case .realistic: break
        }
        let base = pose.isExuvia ? SpiderAppearance.exuvia(seed: pose.appearanceSeed)
                                 : SpiderAppearance(seed: pose.appearanceSeed, moltCount: pose.moltCount)
        let look = pose.isExuvia ? base : base.tinted(teneral: pose.teneral, premolt: pose.premolt)
        let s = pose.scale

        ctx.saveGState()
        // Lifting toward the viewer enlarges the spider slightly around its centre.
        let lift = 1 + pose.elevation * 0.09
        if lift != 1 {
            ctx.translateBy(x: pose.position.x, y: pose.position.y)
            ctx.scaleBy(x: lift, y: lift)
            ctx.translateBy(x: -pose.position.x, y: -pose.position.y)
        }

        if shadow && !pose.isExuvia { drawShadow(pose, ctx: ctx) }
        drawLegs(pose, look: look, ctx: ctx)

        ctx.saveGState()
        ctx.translateBy(x: pose.position.x, y: pose.position.y)
        ctx.rotate(by: pose.heading)
        ctx.scaleBy(x: s, y: s)
        drawAbdomen(pose, look: look, ctx: ctx)
        drawPedicel(look: look, ctx: ctx)
        drawPalpsAndChelicerae(pose, look: look, ctx: ctx)
        drawCephalothorax(pose, look: look, ctx: ctx)
        ctx.restoreGState()

        ctx.restoreGState()
    }

    // MARK: Shadow

    private static func drawShadow(_ pose: SpiderPose, ctx: CGContext) {
        let s = pose.scale
        let lift = pose.hipHeight + pose.elevation * 40 * s
        let off = shadowDir * (lift * 0.75)
        let alpha = 0.30 * (1 - pose.elevation * 0.45)
        // Soft edge from stacked, progressively larger translucent passes (no blur filter:
        // a Gaussian blur per frame costs far more than it adds at this size).
        let spread = 1 + lift / (14 * s) + pose.elevation * 0.6
        let passes: [(Double, Double)] = [(1.0 + 0.55 * spread, 0.18), (1.0 + 0.25 * spread, 0.30), (1.0, 0.52)]
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        let legPaths = CGMutablePath()
        for leg in pose.legs {
            let pts = [leg.hip, leg.knee, leg.ankle, leg.foot].map { j in (j.p + shadowDir * (j.h * 0.75 + pose.elevation * 30 * s)).cg }
            legPaths.addLines(between: pts)
        }
        for (grow, a) in passes {
            ctx.addPath(legPaths)
            ctx.setStrokeColor(CGColor(gray: 0, alpha: alpha * a * 0.7))
            ctx.setLineWidth(1.7 * s * grow)
            ctx.strokePath()
        }
        ctx.translateBy(x: pose.position.x + off.x, y: pose.position.y + off.y)
        ctx.rotate(by: pose.heading)
        ctx.scaleBy(x: s, y: s)
        for (grow, a) in passes {
            ctx.setFillColor(CGColor(gray: 0, alpha: alpha * a))
            let g = 1 + (grow - 1) * 0.35
            ctx.fillEllipse(in: ellipse(cephCenter, cephRadii * g))
            ctx.fillEllipse(in: ellipse(abdCenter, abdRadii * g))
        }
        ctx.restoreGState()
    }

    // MARK: Legs

    private static func drawLegs(_ pose: SpiderPose, look: SpiderAppearance, ctx: CGContext) {
        let s = pose.scale
        // Lower legs first so raised legs overlap them.
        let order = pose.legs.indices.sorted { avgHeight(pose.legs[$0]) < avgHeight(pose.legs[$1]) }
        ctx.saveGState()
        ctx.setLineCap(.round)
        for i in order {
            let leg = pose.legs[i]
            let pair = i % 4
            let thick = (pair == 0 || pair == 3 ? 1.08 : 1.0) * s
            let segs: [(Joint, Joint, Double, Double)] = [
                (leg.hip, leg.knee, 3.7 * thick, 3.0 * thick),
                (leg.knee, leg.ankle, 2.9 * thick, 2.2 * thick),
                (leg.ankle, leg.foot, 1.9 * thick, 0.9 * thick),
            ]
            for (k, (a, b, wa, wb)) in segs.enumerated() {
                let h = (a.h + b.h) / 2
                // Higher segments catch more light.
                let shade = (0.85 + min(h / (22 * s), 1) * 0.35)
                var color = look.base.scaled(shade * (k == 2 ? 0.82 : 1))
                if pose.isExuvia { color = look.base }
                taperedSegment(ctx, a.p, b.p, wa, wb, color: color, outline: look.dark.alpha(look.dark.a * 0.45))
                // Specular streak along the light-facing edge.
                let dir = (b.p - a.p).normalized
                var n = dir.perpendicular
                if n.dot(lightDir) < 0 { n = -n }
                ctx.setStrokeColor(look.light.alpha(pose.isExuvia ? 0.25 : 0.28 + min(h / (30 * s), 0.25)).cg)
                ctx.setLineWidth(wa * 0.28)
                ctx.move(to: (a.p + n * (wa * 0.2)).cg)
                ctx.addLine(to: (b.p + n * (wb * 0.2) - dir * wb).cg)
                ctx.strokePath()
                // Dark annulation near the distal joint.
                if look.bandedLegs && k < 2 {
                    let bandAt = a.p.lerp(to: b.p, 0.82)
                    let bandEnd = a.p.lerp(to: b.p, 0.96)
                    ctx.setStrokeColor(look.dark.alpha(look.dark.a * (0.35 + look.patternContrast * 0.5)).cg)
                    ctx.setLineWidth((wa + wb) * 0.5)
                    ctx.setLineCap(.butt)
                    ctx.move(to: bandAt.cg); ctx.addLine(to: bandEnd.cg)
                    ctx.strokePath()
                    ctx.setLineCap(.round)
                }
                drawSetae(ctx, a.p, b.p, count: look.hairDensity * 2 + 2, length: 1.5 * s,
                          color: look.hair.alpha(look.hair.a * 0.6), width: 0.28 * s, seed: i * 7 + k)
                // Long dark spines (macrosetae) on femur and tibia.
                if k < 2 {
                    drawSetae(ctx, a.p, b.p, count: 3 + look.hairDensity / 2, length: 3.0 * s,
                              color: look.dark.alpha(look.dark.a * 0.8), width: 0.36 * s, seed: i * 13 + k + 5)
                }
            }
            // Joint knobs.
            for j in [leg.knee, leg.ankle] {
                ctx.setFillColor(look.dark.mix(look.base, 0.5).alpha(look.base.a).cg)
                let r = (j.h > 0 ? 1.25 : 1.1) * thick
                ctx.fillEllipse(in: CGRect(x: j.p.x - r, y: j.p.y - r, width: 2 * r, height: 2 * r))
            }
            // Claw tuft at the tarsus tip.
            ctx.setFillColor(look.dark.alpha(look.dark.a * 0.9).cg)
            let fr = 0.7 * s
            ctx.fillEllipse(in: CGRect(x: leg.foot.p.x - fr, y: leg.foot.p.y - fr, width: 2 * fr, height: 2 * fr))
        }
        ctx.restoreGState()
    }

    private static func avgHeight(_ l: LegPose) -> Double { (l.knee.h + l.ankle.h + l.foot.h) / 3 }

    static func taperedSegment(_ ctx: CGContext, _ a: Vec2, _ b: Vec2, _ wa: Double, _ wb: Double, color: RGBA, outline: RGBA? = nil) {
        let d = b - a
        guard d.length > 0.01 else { return }
        let dir = d.normalized
        let n = dir.perpendicular
        // Capsule: straight flanks with round caps, slightly bulged (muscle) in the first third.
        let path = CGMutablePath()
        let bulge = (wa + wb) * 0.08
        path.move(to: (a + n * (wa / 2)).cg)
        path.addQuadCurve(to: (b + n * (wb / 2)).cg, control: (a.lerp(to: b, 0.35) + n * (wa / 2 + bulge)).cg)
        path.addArc(center: b.cg, radius: wb / 2, startAngle: (n).angle, endAngle: (-n).angle, clockwise: true)
        path.addQuadCurve(to: (a - n * (wa / 2)).cg, control: (a.lerp(to: b, 0.35) - n * (wa / 2 + bulge)).cg)
        path.addArc(center: a.cg, radius: wa / 2, startAngle: (-n).angle, endAngle: n.angle, clockwise: true)
        path.closeSubpath()
        ctx.addPath(path)
        ctx.setFillColor(color.cg)
        ctx.fillPath()
        if let outline {
            ctx.addPath(path)
            ctx.setStrokeColor(outline.cg)
            ctx.setLineWidth(max(0.3, wb * 0.18))
            ctx.strokePath()
        }
    }

    /// Dense short hairs lying back along the body axis: gives the cuticle a furry texture.
    static func drawFur(_ ctx: CGContext, center: Vec2, radii: Vec2, count: Int, seed: UInt64, look: SpiderAppearance, length: Double) {
        var rng = SeededRandom(seed: seed)
        ctx.setLineCap(.round)
        for pass in 0..<2 {
            let color = pass == 0 ? look.dark.alpha(look.dark.a * 0.28) : look.hair.alpha(look.hair.a * 0.38)
            ctx.setStrokeColor(color.cg)
            ctx.setLineWidth(pass == 0 ? 0.42 : 0.32)
            for _ in 0..<(count / 2) {
                // Uniform point in ellipse.
                let r = rng.unit().squareRoot(), a = rng.range(0, 2 * .pi)
                let p = center + Vec2(cos(a) * radii.x * r, sin(a) * radii.y * r)
                // Hairs point backwards and slightly outward from the midline.
                let out = (p.y - center.y) / radii.y
                let dir = Vec2(-1, out * 0.6 + rng.range(-0.25, 0.25)).normalized
                let l = length * rng.range(0.6, 1.2)
                ctx.move(to: p.cg)
                ctx.addLine(to: (p + dir * l).cg)
            }
            ctx.strokePath()
        }
    }

    private static func drawSetae(_ ctx: CGContext, _ a: Vec2, _ b: Vec2, count: Int, length: Double, color: RGBA, width: Double, seed: Int) {
        let dir = (b - a).normalized
        guard count > 0, (b - a).length > 2 else { return }
        ctx.setStrokeColor(color.cg)
        ctx.setLineWidth(width)
        for i in 0..<count {
            let t = (Double(i) + 0.5) / Double(count)
            let p = a.lerp(to: b, t)
            let side: Double = (i + seed) % 2 == 0 ? 1 : -1
            let ang = side * (0.55 + 0.25 * sin(Double(seed * 31 + i * 17)))
            let h = dir.rotated(by: ang) * length
            ctx.move(to: p.cg)
            ctx.addLine(to: (p + h).cg)
        }
        ctx.strokePath()
    }

    // MARK: Body parts (body frame, scale 1)

    private static func drawAbdomen(_ pose: SpiderPose, look: SpiderAppearance, ctx: CGContext) {
        ctx.saveGState()
        // Abdomen pivots at the pedicel.
        ctx.translateBy(x: -9, y: 0)
        ctx.rotate(by: pose.abdomenSwing)
        ctx.translateBy(x: 9, y: 0)
        let breathe = pose.isExuvia ? 1 : 1 + 0.018 * sin(pose.breathing * 2.4)
        let r = Vec2(abdRadii.x * breathe, abdRadii.y * breathe * (pose.isExuvia ? 0.82 : 1))
        let rect = ellipse(abdCenter, r)

        // Body fill with off-centre radial gradient (volume).
        ctx.saveGState()
        ctx.addEllipse(in: rect)
        ctx.clip()
        let hl = abdCenter + Vec2(3, 3.5)
        radialFill(ctx, center: hl, radius: r.x * 1.25,
                   colors: [look.base.mix(look.light, 0.18), look.base, look.dark.mix(look.base, 0.35)])

        // Folium: central leaf-shaped mark with chevrons.
        let c = look.patternContrast
        ctx.setFillColor(look.dark.alpha(look.dark.a * c * 0.55).cg)
        let leaf = CGMutablePath()
        leaf.move(to: CGPoint(x: -8, y: 0))
        leaf.addCurve(to: CGPoint(x: -33, y: 0), control1: CGPoint(x: -14, y: 7.5), control2: CGPoint(x: -26, y: 5))
        leaf.addCurve(to: CGPoint(x: -8, y: 0), control1: CGPoint(x: -26, y: -5), control2: CGPoint(x: -14, y: -7.5))
        ctx.addPath(leaf)
        ctx.fillPath()
        ctx.setStrokeColor(look.light.alpha(look.light.a * c * 0.5).cg)
        ctx.setLineWidth(0.9)
        ctx.setLineCap(.round)
        for k in 0..<5 {
            let x = -12.5 - Double(k) * 4.0
            let w = 5.2 - Double(k) * 0.75
            ctx.move(to: CGPoint(x: x - 2.2, y: w))
            ctx.addLine(to: CGPoint(x: x, y: 0))
            ctx.addLine(to: CGPoint(x: x - 2.2, y: -w))
        }
        ctx.strokePath()
        // Cardiac mark.
        ctx.setFillColor(look.light.alpha(look.light.a * c * 0.5).cg)
        ctx.fillEllipse(in: CGRect(x: -13, y: -1.1, width: 6, height: 2.2))
        // Paired muscle dots (sigilla).
        ctx.setFillColor(look.dark.alpha(look.dark.a * c).cg)
        for k in 0..<3 {
            let x = -14.0 - Double(k) * 5
            for side in [-1.0, 1.0] {
                ctx.fillEllipse(in: CGRect(x: x - 0.7, y: side * (3.2 - Double(k) * 0.5) - 0.7, width: 1.4, height: 1.4))
            }
        }
        drawFur(ctx, center: abdCenter, radii: r, count: 90 + look.hairDensity * 40, seed: look.patternSeed, look: look, length: 1.9)
        ctx.restoreGState()

        // Setae fringe along the silhouette.
        ctx.setStrokeColor(look.hair.alpha(look.hair.a * 0.55).cg)
        ctx.setLineWidth(0.35)
        let n = 46
        for k in 0..<n {
            let a = Double(k) / Double(n) * 2 * .pi
            let p = abdCenter + Vec2(cos(a) * r.x, sin(a) * r.y)
            let out = Vec2(cos(a) / r.x, sin(a) / r.y).normalized
            let len = 1.2 + 0.6 * sin(Double(k) * 12.9898)
            ctx.move(to: (p - out * 0.6).cg)
            ctx.addLine(to: (p + out.rotated(by: -0.5) * len).cg)
        }
        ctx.strokePath()

        // Specular sheen.
        if !pose.isExuvia {
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.10))
            ctx.fillEllipse(in: ellipse(abdCenter + Vec2(2, 4.2), Vec2(7.5, 3.4)))
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.16))
            ctx.fillEllipse(in: ellipse(abdCenter + Vec2(3, 5), Vec2(3, 1.4)))
        } else {
            // Split seam of the shed skin.
            ctx.setStrokeColor(look.dark.alpha(0.6).cg)
            ctx.setLineWidth(0.6)
            ctx.move(to: CGPoint(x: -8, y: 0.4))
            ctx.addLine(to: CGPoint(x: -15, y: -0.6))
            ctx.addLine(to: CGPoint(x: -20, y: 0.5))
            ctx.strokePath()
        }

        // Spinnerets.
        ctx.setFillColor(look.dark.mix(look.base, 0.3).alpha(look.base.a).cg)
        let tip = abdCenter.x - r.x
        ctx.fillEllipse(in: CGRect(x: tip - 1.6, y: -1.6, width: 2.6, height: 1.4))
        ctx.fillEllipse(in: CGRect(x: tip - 1.6, y: 0.2, width: 2.6, height: 1.4))
        ctx.restoreGState()
    }

    private static func drawPedicel(look: SpiderAppearance, ctx: CGContext) {
        ctx.setFillColor(look.dark.mix(look.base, 0.4).alpha(look.base.a).cg)
        ctx.fillEllipse(in: CGRect(x: -10.5, y: -2.2, width: 4.5, height: 4.4))
    }

    private static func drawCephalothorax(_ pose: SpiderPose, look: SpiderAppearance, ctx: CGContext) {
        // Egg shape: wide thorax, narrower head region.
        let path = CGMutablePath()
        let rx = cephRadii.x, ry = cephRadii.y
        let cx = cephCenter.x
        path.move(to: CGPoint(x: cx + rx, y: 0))
        path.addCurve(to: CGPoint(x: cx - 1, y: ry), control1: CGPoint(x: cx + rx, y: ry * 0.62), control2: CGPoint(x: cx + rx * 0.45, y: ry))
        path.addCurve(to: CGPoint(x: cx - rx, y: 0), control1: CGPoint(x: cx - rx * 0.62, y: ry), control2: CGPoint(x: cx - rx, y: ry * 0.62))
        path.addCurve(to: CGPoint(x: cx - 1, y: -ry), control1: CGPoint(x: cx - rx, y: -ry * 0.62), control2: CGPoint(x: cx - rx * 0.62, y: -ry))
        path.addCurve(to: CGPoint(x: cx + rx, y: 0), control1: CGPoint(x: cx + rx * 0.45, y: -ry), control2: CGPoint(x: cx + rx, y: -ry * 0.62))
        path.closeSubpath()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        radialFill(ctx, center: Vec2(cx + 1.5, 2.5), radius: rx * 1.3,
                   colors: [look.base.mix(look.light, 0.22), look.base, look.dark.mix(look.base, 0.3)])
        let c = look.patternContrast
        // Light marginal bands and dark median band.
        ctx.setStrokeColor(look.light.alpha(look.light.a * c * 0.6).cg)
        ctx.setLineWidth(1.6)
        ctx.addPath(path)
        ctx.strokePath()
        ctx.setFillColor(look.dark.alpha(look.dark.a * c * 0.7).cg)
        ctx.fillEllipse(in: CGRect(x: cx - rx * 0.85, y: -2.4, width: rx * 1.55, height: 4.8))
        // Radiating striae from the fovea.
        ctx.setStrokeColor(look.dark.alpha(look.dark.a * (0.25 + c * 0.3)).cg)
        ctx.setLineWidth(0.55)
        let fovea = Vec2(cx - 2.5, 0)
        for k in 0..<8 {
            let a = (Double(k) + 0.5) / 8 * 2 * .pi
            ctx.move(to: (fovea + Vec2.fromAngle(a, length: 1.8)).cg)
            ctx.addLine(to: (fovea + Vec2(cos(a) * rx * 0.8, sin(a) * ry * 0.8)).cg)
        }
        ctx.strokePath()
        ctx.setStrokeColor(look.dark.alpha(look.dark.a * 0.9).cg)
        ctx.setLineWidth(0.9)
        ctx.move(to: CGPoint(x: fovea.x - 1.4, y: 0)); ctx.addLine(to: CGPoint(x: fovea.x + 1.4, y: 0))
        ctx.strokePath()
        drawFur(ctx, center: cephCenter, radii: cephRadii, count: 60 + look.hairDensity * 20, seed: look.patternSeed &+ 7, look: look, length: 1.4)
        ctx.restoreGState()

        if pose.isExuvia {
            // The carapace lifts off along the front margin.
            ctx.setStrokeColor(look.dark.alpha(0.55).cg)
            ctx.setLineWidth(0.7)
            ctx.move(to: CGPoint(x: cx + rx * 0.9, y: -ry * 0.5))
            ctx.addCurve(to: CGPoint(x: cx + rx * 0.9, y: ry * 0.5), control1: CGPoint(x: cx + rx * 0.55, y: -ry * 0.2), control2: CGPoint(x: cx + rx * 0.55, y: ry * 0.2))
            ctx.strokePath()
        } else {
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.12))
            ctx.fillEllipse(in: ellipse(Vec2(cx + 1, 3), Vec2(4.5, 2.2)))
        }
        drawEyes(pose, look: look, ctx: ctx)
    }

    private static func drawEyes(_ pose: SpiderPose, look: SpiderAppearance, ctx: CGContext) {
        // Front row: large anterior medians flanked by laterals; two further rows behind.
        let eyes: [(Vec2, Double)] = [
            (Vec2(9.6, 1.5), 1.25), (Vec2(9.6, -1.5), 1.25),
            (Vec2(9.0, 3.8), 0.8), (Vec2(9.0, -3.8), 0.8),
            (Vec2(7.2, 2.4), 0.6), (Vec2(7.2, -2.4), 0.6),
            (Vec2(5.6, 3.9), 0.85), (Vec2(5.6, -3.9), 0.85),
        ]
        for (p, r) in eyes {
            if pose.isExuvia {
                ctx.setStrokeColor(look.dark.alpha(0.5).cg)
                ctx.setLineWidth(0.3)
                ctx.strokeEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
                continue
            }
            ctx.setFillColor(CGColor(srgbRed: 0.03, green: 0.03, blue: 0.04, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.75 * pose.eyesShine))
            let hr = r * 0.38
            ctx.fillEllipse(in: CGRect(x: p.x + r * 0.15 - hr, y: p.y + r * 0.3 - hr, width: 2 * hr, height: 2 * hr))
        }
    }

    private static func drawPalpsAndChelicerae(_ pose: SpiderPose, look: SpiderAppearance, ctx: CGContext) {
        // Chelicerae with fangs that open while biting/eating.
        let open = pose.isExuvia ? 0 : pose.chelicerae
        for side in [-1.0, 1.0] {
            let c = Vec2(11.6, side * (2.0 + open * 0.8))
            ctx.setFillColor(look.base.mix(look.dark, 0.35).cg)
            ctx.fillEllipse(in: ellipse(c, Vec2(3.0, 2.0)))
            ctx.setFillColor(CGColor(gray: 1, alpha: pose.isExuvia ? 0.05 : 0.12))
            ctx.fillEllipse(in: ellipse(c + Vec2(0.6, 0.5), Vec2(1.2, 0.7)))
            if open > 0.2 {
                ctx.setStrokeColor(look.dark.cg)
                ctx.setLineWidth(0.7)
                ctx.move(to: (c + Vec2(2.4, 0)).cg)
                ctx.addLine(to: (c + Vec2(3.6, -side * 1.4 * open)).cg)
                ctx.strokePath()
            }
        }
        // Pedipalps: two-segment feelers that twitch and wave.
        for side in [-1.0, 1.0] {
            let phase = pose.palpPhase + (side > 0 ? 0 : 1.7)
            let wave = sin(phase) * 0.22 + pose.palpRaise * 0.25
            let base = Vec2(9.5, side * 4.4)
            let mid = base + Vec2.fromAngle(side * (0.55 + wave), length: 4.2)
            let tip = mid + Vec2.fromAngle(side * (0.15 + wave * 0.6), length: 3.6)
            taperedSegment(ctx, base, mid, 1.7, 1.4, color: look.base.scaled(0.95))
            taperedSegment(ctx, mid, tip, 1.4, 1.5, color: look.base.mix(look.dark, 0.3))
            drawSetae(ctx, base, tip, count: 4, length: 1.3, color: look.hair.alpha(look.hair.a * 0.7), width: 0.3, seed: side > 0 ? 3 : 4)
        }
    }

    // MARK: Hit testing

    /// Pixel-accurate-enough test against the drawn silhouette (body + legs), in world space.
    public static func hitTest(_ pose: SpiderPose, point p: Vec2, tolerance: Double = 3) -> Bool {
        if pose.style != .realistic { return CuteSpiderRenderer.hitTest(pose, point: p, tolerance: tolerance) }
        let s = pose.scale * (1 + pose.elevation * 0.09)
        let local = (p - pose.position).rotated(by: -pose.heading) / s
        func inEllipse(_ c: Vec2, _ r: Vec2) -> Bool {
            let d = local - c
            let t = tolerance / s
            return pow(d.x / (r.x + t), 2) + pow(d.y / (r.y + t), 2) <= 1
        }
        if inEllipse(cephCenter, cephRadii) || inEllipse(abdCenter, abdRadii) || inEllipse(Vec2(12, 0), Vec2(4, 6)) { return true }
        for leg in pose.legs {
            let pts = [leg.hip.p, leg.knee.p, leg.ankle.p, leg.foot.p]
            for k in 0..<3 where distanceToSegment(p, pts[k], pts[k + 1]) < 1.6 * pose.scale + tolerance {
                return true
            }
        }
        return false
    }

    // MARK: Helpers

    static func ellipse(_ c: Vec2, _ r: Vec2) -> CGRect {
        CGRect(x: c.x - r.x, y: c.y - r.y, width: 2 * r.x, height: 2 * r.y)
    }

    static func radialFill(_ ctx: CGContext, center: Vec2, radius: Double, colors: [RGBA]) {
        let cgColors = colors.map(\.cg) as CFArray
        let locations: [CGFloat] = colors.count == 3 ? [0, 0.55, 1] : (0..<colors.count).map { CGFloat($0) / CGFloat(colors.count - 1) }
        guard let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: cgColors, locations: locations) else { return }
        ctx.drawRadialGradient(g, startCenter: center.cg, startRadius: 0, endCenter: center.cg, endRadius: radius,
                               options: [.drawsAfterEndLocation])
    }
}

public extension Vec2 {
    var cg: CGPoint { CGPoint(x: x, y: y) }
    init(_ p: CGPoint) { self.init(Double(p.x), Double(p.y)) }
}

extension SpiderPose {
    /// Quantised fingerprint of everything that changes the drawing: equal keys draw the same
    /// image, so the sprite need not be redrawn (the breathing of a still spider is sub-pixel).
    public func drawKey() -> [Int32] {
        let pos = style == .pixel ? max(0.5, look.pixelSize) : 0.25
        func q(_ v: Double, _ step: Double) -> Int32 { Int32(clamping: Int((v / step).rounded())) }
        var k: [Int32] = [q(position.x, pos), q(position.y, pos), q(heading, 0.01), q(hipHeight, 0.25), q(elevation, 0.25),
                          q(scale, 0.005), q(abdomenSwing, 0.02), q(sin(palpPhase), 0.1), q(palpRaise, 0.05), q(chelicerae, 0.1),
                          q(sin(breathing * 2.2) * scale * 0.4, pos), q(teneral, 0.02), q(premolt, 0.02), q(eyesShine, 0.1),
                          q(lookAngle, 0.05), q(lookAmount, 0.1), q(blink, 0.1), q(bounce, 0.05),
                          Int32(moltCount), isExuvia ? 1 : 0, Int32(truncatingIfNeeded: appearanceSeed)]
        for l in legs {
            for j in [l.hip, l.knee, l.ankle, l.foot] { k.append(q(j.p.x, pos)); k.append(q(j.p.y, pos)); k.append(q(j.h, 0.5)) }
        }
        return k
    }
}
