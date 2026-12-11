import Foundation
import Testing
@testable import SpiderCore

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
    let current = World(save: save, terrain: terrain, seed: 1)
    #expect(current.web != nil)
}
