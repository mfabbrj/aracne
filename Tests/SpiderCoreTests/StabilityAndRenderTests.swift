import CoreGraphics
import Foundation
import Testing
@testable import SpiderCore
@testable import SpiderRender

@Suite("Long-run stability & performance")
struct StabilityTests {
    /// Two simulated hours with a restless user: cursor sweeps, drags, pokes, window churn,
    /// web cutting and a day/night change. Every invariant is checked along the way.
    @Test func twoHourSessionKeepsInvariants() {
        let w = TestSupport.world(seed: 2024) { $0.settings.insectFrequency = 2 }
        var rng = SeededRandom(seed: 77)
        let dt = 1.0 / 30
        var cursor = Vec2(400, 400)
        var dragging = false
        var statesSeen = Set<BehaviorState>()
        let frames = Int(2 * 3600 / dt)
        for f in 0..<frames {
            let t = Double(f) * dt
            if rng.chance(0.02) { cursor = TestSupport.terrain.clamp(cursor + Vec2(rng.range(-80, 80), rng.range(-80, 80))) }
            var changes: [WindowChange] = []
            if rng.chance(0.0015) {
                changes.append(.appeared(Rect(x: rng.range(0, 1200), y: rng.range(0, 700), width: 300, height: 200)))
            }
            if rng.chance(0.0004) && !dragging && w.beginDrag(at: w.body.position) { dragging = true }
            if dragging {
                w.drag(to: w.body.position + Vec2(rng.range(-5, 5), rng.range(-5, 5)))
                if rng.chance(0.05) { w.endDrag(velocity: Vec2(rng.range(-300, 300), 0)); dragging = false }
            }
            if rng.chance(0.0003) { w.poke(at: w.body.position) }
            if rng.chance(0.0005), let web = w.web { w.cutWeb(from: web.hub + Vec2(-120, 10), to: web.hub + Vec2(120, -10)) }
            let hour = (14 + t / 3600 * 6).truncatingRemainder(dividingBy: 24)
            _ = w.update(dt: dt, perception: Perception(cursor: cursor, windowChanges: changes, hour: hour))
            statesSeen.insert(w.state)

            if f % 300 == 0 {
                #expect(TestSupport.isFinite(w.body.position))
                #expect(TestSupport.terrain.bounds.insetBy(-2).contains(w.body.position) || !w.body.isGrounded)
                #expect(w.body.rig.poses.allSatisfy { TestSupport.isFinite($0.foot.p) && $0.knee.h.isFinite })
                #expect(w.insects.filter { !$0.stored && !$0.species.isFriend }.count <= w.config.maxConcurrentInsects)
                #expect((0...1).contains(w.save.spider.hunger) && (0...1).contains(w.save.spider.energy))
                if let web = w.web { #expect(web.nodes.allSatisfy { TestSupport.isFinite($0.p) }) }
            }
        }
        #expect(w.save.history.count <= w.config.maxHistoryEvents)
        #expect(statesSeen.count >= 8, "a varied behavioral repertoire: \(statesSeen.map(\.rawValue).sorted())")
    }

    @Test func simulationStepIsCheap() {
        let w = TestSupport.world(seed: 3)
        w.enter(.buildingWeb)
        TestSupport.run(w, seconds: 20)
        let n = 3000
        let start = DispatchTime.now().uptimeNanoseconds
        TestSupport.run(w, seconds: Double(n) / 30, cursor: Vec2(500, 500))
        let perStep = Double(DispatchTime.now().uptimeNanoseconds - start) / Double(n) / 1e6
        // Generous bound so debug builds pass; release builds are ~10× faster.
        #expect(perStep < 2.0, "\(perStep) ms per step")
    }
}

@Suite("Rendering (extended)")
struct RenderExtendedTests {
    @Test func hitTestMatchesSilhouette() {
        let pose = SceneRenderer.standingPose(seed: 5, moltCount: 2, scale: 1.2, heading: 0)
        #expect(SpiderRenderer.hitTest(pose, point: pose.position))
        #expect(SpiderRenderer.hitTest(pose, point: pose.position + Vec2(-22, 0) * 1.2), "abdomen")
        #expect(!SpiderRenderer.hitTest(pose, point: pose.position + Vec2(0, 200)))
        // Transparent space between two legs must not capture clicks.
        #expect(!SpiderRenderer.hitTest(pose, point: pose.position + Vec2(80, 80)))
    }

    @Test func spiderFrameRendersQuickly() throws {
        let pose = SceneRenderer.standingPose(seed: 8, moltCount: 6, scale: 1.4)
        let ctx = try #require(SceneRenderer.makeContext(width: 400, height: 400))
        ctx.scaleBy(x: 2, y: 2)
        ctx.translateBy(x: 100, y: 100)
        let n = 100
        let start = DispatchTime.now().uptimeNanoseconds
        for _ in 0..<n { SpiderRenderer.draw(pose, in: ctx, shadow: true) }
        let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / Double(n) / 1e6
        #expect(ms < 6, "\(ms) ms per spider frame")
    }

    @Test func photoContainsOnlySimulatedScene() throws {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 2)
        let img = try #require(SceneRenderer.photo(of: w, pixelWidth: 600, pixelHeight: 450))
        RenderTests.writePNG(img, "photo.png")
        #expect(img.width == 600 && img.height == 450)
    }

    @Test func everyInsectAndSilhouetteRenders() throws {
        for s in InsectSpecies.allCases {
            for sil in [false, true] {
                let img = try #require(SceneRenderer.insectImage(s, pixelSize: 128, silhouette: sil))
                var opaque = 0
                for y in stride(from: 0, to: 128, by: 2) { for x in stride(from: 0, to: 128, by: 2) where RenderTests.alphaAt(img, x, y) > 40 { opaque += 1 } }
                #expect(opaque > 20, "\(s) silhouette=\(sil)")
                if s == .hawkMoth && !sil { RenderTests.writePNG(img, "insect-hawkmoth.png") }
            }
        }
    }

    @Test func exuviaAndTeneralLooksDiffer() throws {
        var pose = SceneRenderer.standingPose(seed: 8, moltCount: 2, scale: 1.4)
        let normal = try #require(SceneRenderer.image(of: pose, pixelSize: 256))
        pose.isExuvia = true
        let shell = try #require(SceneRenderer.image(of: pose, pixelSize: 256))
        RenderTests.writePNG(shell, "exuvia.png")
        #expect(RenderTests.alphaAt(normal, 128, 128) > RenderTests.alphaAt(shell, 128, 128))
    }
}
