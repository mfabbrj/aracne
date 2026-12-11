import CoreGraphics
import Foundation
import Testing
@testable import SpiderCore
@testable import SpiderRender

@Suite("Cute style")
struct CuteStyleTests {
    /// Contact sheet: every palette (rows) × every expression (columns).
    @Test func contactSheetRendersAllPalettesAndExpressions() throws {
        let expressions: [SpiderExpression] = [.neutral, .happy, .scared, .sleepy, .focused]
        let cell = 220
        let rows = CuteSpiderRenderer.Palette.all.count
        let ctx = try #require(SceneRenderer.makeContext(width: cell * expressions.count, height: cell * rows))
        ctx.setFillColor(CGColor(gray: 0.93, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cell * expressions.count, height: cell * rows))
        for r in 0..<rows {
            for (c, e) in expressions.enumerated() {
                var pose = SceneRenderer.standingPose(seed: UInt64(r), moltCount: r, scale: 1.6, heading: .pi / 2)
                pose.expression = e
                pose.lookAngle = 0.6
                pose.lookAmount = 1
                ctx.saveGState()
                ctx.translateBy(x: CGFloat(c * cell + cell / 2), y: CGFloat(r * cell + cell / 2 - 10))
                SpiderRenderer.draw(pose, in: ctx, shadow: true)
                ctx.restoreGState()
            }
        }
        let img = try #require(ctx.makeImage())
        RenderTests.writePNG(img, "cute-sheet.png")
        #expect(img.width == cell * expressions.count)
    }

    @Test func cuteHitTestCoversBodyNotGaps() {
        let pose = SceneRenderer.standingPose(seed: 1, moltCount: 0, scale: 1.2, heading: 0, style: .cute)
        #expect(SpiderRenderer.hitTest(pose, point: pose.position))
        #expect(SpiderRenderer.hitTest(pose, point: pose.position + Vec2(-18, 0) * 1.2))
        #expect(!SpiderRenderer.hitTest(pose, point: pose.position + Vec2(80, 80)))
    }

    @Test func worldPoseCarriesStyleAndExpression() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 1)
        #expect(w.pose.style == .cute)
        w.enter(.sleeping)
        #expect(w.pose.expression == .sleepy)
        w.mutateSave { $0.settings.spiderStyle = .realistic }
        #expect(w.pose.style == .realistic)
    }
}

extension CuteStyleTests {
    @Test func closeUpPortrait() throws {
        var pose = SceneRenderer.standingPose(seed: 0, moltCount: 3, scale: 1.6, style: .cute)
        pose.lookAngle = 0.5; pose.lookAmount = 1
        let img = try #require(SceneRenderer.image(of: pose, pixelSize: 512))
        RenderTests.writePNG(img, "cute-portrait.png")
    }
}
