import Foundation
import Testing
@testable import SpiderCore
import SpiderRender
import CoreGraphics

@Suite("Web anchoring")
struct WebAnchorTests {
    static func onEdge(_ p: Vec2, of t: Terrain) -> Bool {
        t.regions.contains { r in
            r.insetBy(-0.5).contains(p) && min(p.x - r.minX, r.maxX - p.x, p.y - r.minY, r.maxY - p.y) < 2
        }
    }

    @Test func chosenSitesAnchorEveryLineToAScreenEdge() {
        for seed in UInt64(1)...30 {
            let w = TestSupport.world(seed: seed)
            guard let site = w.webSite() else { Issue.record("no site for seed \(seed)"); continue }
            let web = SpiderWeb(hub: site, radius: w.webRadius(), terrain: w.terrain, seed: seed)
            let anchors = web.blueprint0.anchors
            #expect(anchors.count >= 3)
            #expect(anchors.allSatisfy { Self.onEdge($0, of: w.terrain) }, "seed \(seed)")
        }
    }

    @Test func cornerHubGetsAnchorsOnBothEdges() {
        var rng = SeededRandom(seed: 3)
        let t = TestSupport.terrain
        let anchors = SpiderWeb.edgeAnchors(hub: Vec2(130, 745), radius: 90, terrain: t, rng: &rng)
        #expect(anchors.count >= 3)
        #expect(anchors.contains { $0.x < 2 })
        #expect(anchors.contains { $0.y > 873 })
    }

    @Test func farFromEdgesFallsBackToFreeAnchors() {
        let web = SpiderWeb(hub: Vec2(720, 437), radius: 60, terrain: TestSupport.terrain, seed: 1)
        #expect(web.blueprint0.anchors.count == 5)
    }
}

@Test func legacyFreeHangingWebIsReplaced() {
    let terrain = TestSupport.terrain
    var save = SaveData()
    save.web = WebBlueprint(seed: 7, hub: Vec2(700, 450), radius: 90,
                            anchors: [Vec2(600, 350), Vec2(800, 350), Vec2(700, 560)],
                            stepsCompleted: 999, brokenThreads: [], createdAt: Date())
    let old = World(save: save, terrain: terrain, seed: 1)
    #expect(old.web == nil)
    #expect(old.save.web == nil)

    save.web?.layout = 2
    save.web?.hub = Vec2(140, 760)
    #expect(World(save: save, terrain: terrain, seed: 1).web == nil)   // 1.3.x round web in a corner

    save.web?.hub = Vec2(700, 450)
    let current = World(save: save, terrain: terrain, seed: 1)
    #expect(current.web != nil)
}

@Test func cornerWebFillsTheCorner() throws {
    let t = TestSupport.terrain
    let web = SpiderWeb(hub: Vec2(130, 745), radius: 80, terrain: t, seed: 5)
    #expect(web.blueprint0.layout == 3)
    while !web.isComplete { web.completeCurrentStep() }
    for _ in 0..<120 { web.step(dt: 1.0 / 60, wind: .zero) }
    // Radials glued to the two screen edges, so the silk reaches into the corner.
    let pinned = web.nodes.filter(\.pinned).map(\.home)
    #expect(pinned.filter { $0.x < 2 }.count >= 3)
    #expect(pinned.filter { $0.y > 872 }.count >= 3)
    #expect(web.nodes.allSatisfy { t.contains($0.p) || t.edgeDistance($0.p) < 2 || $0.pinned })

    // Picture: two corners side by side.
    let w = 460, h = 280
    let ctx = try #require(CGContext(data: nil, width: w * 2, height: h * 2, bitsPerComponent: 8, bytesPerRow: 0,
                                     space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    ctx.scaleBy(x: 2, y: 2)
    ctx.setFillColor(CGColor(red: 0.13, green: 0.13, blue: 0.15, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    let small = Terrain(regions: [Rect(x: 0, y: 0, width: Double(w), height: Double(h))])
    for (hub, seed) in [(Vec2(70, 210), UInt64(5)), (Vec2(390, 200), UInt64(8))] {
        let wb = SpiderWeb(hub: hub, radius: 50, terrain: small, seed: seed)
        while !wb.isComplete { wb.completeCurrentStep() }
        for _ in 0..<120 { wb.step(dt: 1.0 / 60, wind: .zero) }
        WebRenderer.draw(wb, opacity: 1, in: ctx)
    }
    RenderTests.writePNG(try #require(ctx.makeImage()), "corner-web.png")
}

@Test func webSitesVaryAndAvoidThePreviousSpot() {
    var corners = Set<String>()
    for seed in UInt64(1)...24 {
        let w = TestSupport.world(seed: seed)
        guard let c = w.webSite() else { continue }
        corners.insert("\(c.x < 720 ? "L" : "R")\(c.y < 437 ? "B" : "T")")
    }
    #expect(corners.count >= 3)

    var moved = 0
    for seed in UInt64(1)...20 {
        let w = TestSupport.world(seed: seed)
        guard let first = w.webSite() else { continue }
        w.previousWebHub = first
        if let next = w.webSite(), next.distance(to: first) > w.webRadius() * 5 { moved += 1 }
    }
    #expect(moved >= 18)
}

@Test func oldWebIsRecycledWhenCalm() {
    let w = TestSupport.world { s in s.settings.insectsEnabled = false }
    TestSupport.run(w, seconds: 0.5)
    let fresh = SpiderWeb(hub: Vec2(140, 760), radius: 70, terrain: w.terrain, seed: 3)
    var bp = fresh.blueprint
    bp.createdAt = Date().addingTimeInterval(-7 * 3600)
    let old = SpiderWeb(blueprint: bp)
    while !old.isComplete { old.completeCurrentStep() }
    w.web = old
    w.enter(.idle)
    for _ in 0..<(60 * 3) { _ = w.update(dt: 1.0 / 60, perception: Perception(hour: 14)) }
    #expect(w.web == nil || w.web !== old)
    #expect(w.previousWebHub == old.hub)
}
