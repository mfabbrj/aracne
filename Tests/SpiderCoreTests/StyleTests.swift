import CoreGraphics
import Foundation
import Testing
@testable import SpiderCore
@testable import SpiderRender

@Suite("Stylised spider")
struct StyleTests {
    static let expressions: [SpiderExpression] = [.neutral, .happy, .scared, .sleepy, .focused]

    static func sheet(_ name: String, rows: Int, pose: (Int, SpiderExpression) -> SpiderPose) throws -> CGImage {
        let cell = 220
        let ctx = try #require(SceneRenderer.makeContext(width: cell * expressions.count, height: cell * rows))
        ctx.setFillColor(CGColor(gray: 0.93, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cell * expressions.count, height: cell * rows))
        for r in 0..<rows {
            for (c, e) in expressions.enumerated() {
                var p = pose(r, e)
                p.expression = e
                p.lookAngle = 0.6
                p.lookAmount = 1
                ctx.saveGState()
                ctx.translateBy(x: CGFloat(c * cell + cell / 2) - p.position.x, y: CGFloat(r * cell + cell / 2 - 10) - p.position.y)
                SpiderRenderer.draw(p, in: ctx, shadow: true)
                ctx.restoreGState()
            }
        }
        let img = try #require(ctx.makeImage())
        RenderTests.writePNG(img, name)
        return img
    }

    /// Every palette (rows) × every expression (columns), in the default pixel style.
    @Test func pixelSheetRendersAllPalettesAndExpressions() throws {
        let rows = SpiderPalettes.count
        let img = try Self.sheet("pixel-sheet.png", rows: rows) { r, _ in
            SceneRenderer.standingPose(seed: UInt64(r), moltCount: r, scale: 1.6, heading: .pi / 2)
        }
        #expect(img.width == 220 * Self.expressions.count)
    }

    /// Customisation options in the smooth style: one row per pattern, varying eyes and shape.
    @Test func lookOptionsSheet() throws {
        let patterns = SpiderPattern.allCases
        _ = try Self.sheet("look-sheet.png", rows: patterns.count) { r, e in
            var look = SpiderLook()
            look.paletteIndex = r
            look.pattern = patterns[r]
            look.eyeSize = EyeSize.allCases[r % 3]
            look.blush = r % 2 == 1
            look.outline = r != 0
            look.chubbiness = 0.9 + Double(r) * 0.075
            return SceneRenderer.standingPose(seed: 0, moltCount: 2, scale: 1.6, heading: .pi / 2, style: .cute, look: look)
        }
    }

    @Test func pixelOutputIsGridAligned() throws {
        var look = SpiderLook()
        look.pixelSize = 4
        var pose = SceneRenderer.standingPose(seed: 3, moltCount: 1, scale: 1.4, heading: 0.7, style: .pixel, look: look)
        pose.position = Vec2(129.3, 121.7)   // off-grid on purpose
        let size = 256
        let ctx = try #require(SceneRenderer.makeContext(width: size, height: size))
        SpiderRenderer.draw(pose, in: ctx, shadow: true)
        let data = try #require(ctx.data).bindMemory(to: UInt32.self, capacity: size * ctx.bytesPerRow / 4)
        let row = ctx.bytesPerRow / 4
        var opaque = 0, mismatched = 0
        for by in stride(from: 0, to: size, by: 4) {
            for bx in stride(from: 0, to: size, by: 4) {
                let ref = data[by * row + bx]
                if ref >> 24 == 0xFF { opaque += 1 }
                for y in by..<(by + 4) { for x in bx..<(bx + 4) where data[y * row + x] != ref { mismatched += 1 } }
            }
        }
        #expect(opaque > 100)
        #expect(mismatched == 0)
    }

    @Test func stylisedHitTestCoversBodyNotGaps() {
        for style in [SpiderStyle.pixel, .cute] {
            let pose = SceneRenderer.standingPose(seed: 1, moltCount: 0, scale: 1.2, heading: 0, style: style)
            #expect(SpiderRenderer.hitTest(pose, point: pose.position))
            #expect(SpiderRenderer.hitTest(pose, point: pose.position + Vec2(-18, 0) * 1.2))
            #expect(!SpiderRenderer.hitTest(pose, point: pose.position + Vec2(80, 80)))
        }
    }

    @Test func worldPoseCarriesStyleLookAndExpression() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 1)
        #expect(w.pose.style == .pixel)
        #expect(w.pose.look == SpiderLook())
        w.enter(.sleeping)
        #expect(w.pose.expression == .sleepy)
        var s = w.settings
        s.spiderStyle = .realistic
        s.look.pattern = .heart
        w.apply(settings: s)
        #expect(w.pose.style == .realistic)
        #expect(w.pose.look.pattern == .heart)
    }

    @Test func legLengthScalesTheRig() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 0.5)
        func reach() -> Double { w.pose.legs.map { $0.foot.p.distance(to: w.pose.position) }.max() ?? 0 }
        var s = w.settings
        s.look.legLength = 0.75
        w.apply(settings: s)
        TestSupport.run(w, seconds: 0.1)
        let short = reach()
        s.look.legLength = 1.1
        w.apply(settings: s)
        TestSupport.run(w, seconds: 0.1)
        #expect(reach() > short * 1.2)
        #expect(w.pose.legs.allSatisfy { TestSupport.isFinite($0.foot.p) })
    }

    @Test func lookDecodingIsTolerantAndClamped() throws {
        let json = #"{"pattern":"zigzag","eyeSize":"large","legLength":9,"chubbiness":0.1,"pixelSize":12,"blush":true}"#
        let look = try JSONDecoder().decode(SpiderLook.self, from: Data(json.utf8))
        #expect(look.pattern == SpiderLook().pattern)
        #expect(look.eyeSize == .large)
        #expect(look.legLength == 1.1)
        #expect(look.chubbiness == 0.9)
        #expect(look.pixelSize == 4)
        #expect(look.blush)
        // Older saves without these keys get the defaults.
        let s = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        #expect(s.spiderStyle == .pixel)
        #expect(s.look == SpiderLook())
    }

    @Test func closeUpPortraits() throws {
        for style in [SpiderStyle.pixel, .cute] {
            var pose = SceneRenderer.standingPose(seed: 0, moltCount: 3, scale: 1.6, style: style)
            pose.lookAngle = 0.5; pose.lookAmount = 1
            let img = try #require(SceneRenderer.image(of: pose, pixelSize: 512))
            RenderTests.writePNG(img, "\(style.rawValue)-portrait.png")
        }
    }
}

extension StyleTests {
    /// Showcase strips used in the README.
    @Test func showcaseStrips() throws {
        func strip(_ name: String, _ poses: [SpiderPose]) throws {
            let cell = 300
            let ctx = try #require(SceneRenderer.makeContext(width: cell * poses.count, height: cell))
            ctx.setFillColor(CGColor(srgbRed: 0.97, green: 0.93, blue: 0.85, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: cell * poses.count, height: cell))
            for (i, p) in poses.enumerated() {
                ctx.saveGState()
                ctx.translateBy(x: CGFloat(i * cell + cell / 2) - p.position.x, y: CGFloat(cell / 2 - 8) - p.position.y)
                SpiderRenderer.draw(p, in: ctx, shadow: true)
                ctx.restoreGState()
            }
            let img = try #require(ctx.makeImage())
            RenderTests.writePNG(img, name)
            #expect(img.width == cell * poses.count)
        }
        try strip("styles.png", [SpiderStyle.pixel, .cute, .realistic].map {
            SceneRenderer.standingPose(seed: 0, moltCount: 3, scale: 2.0, style: $0)
        })
        let variants: [(Int, SpiderPattern, EyeSize, Bool)] = [(1, .spots, .small, false), (3, .stripes, .medium, false),
                                                                (4, .heart, .large, true), (5, .chevrons, .medium, false),
                                                                (8, .none, .small, false)]
        try strip("looks.png", variants.map { v in
            var look = SpiderLook()
            look.paletteIndex = v.0; look.pattern = v.1; look.eyeSize = v.2; look.blush = v.3
            return SceneRenderer.standingPose(seed: 0, moltCount: 2, scale: 2.0, style: .pixel, look: look)
        })
    }
}
