import Foundation
import Testing
@testable import SpiderCore

@Suite("Thread fishing and web defence")
struct FishingDefenseTests {

    @Test func fishingHangsFollowsScrollAndMouseAndCatches() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false }
        TestSupport.run(w, seconds: 0.5)
        w.startGame(.fishing)
        #expect(w.state == .hanging)
        let top = TestSupport.terrain.regions[0].maxY
        TestSupport.run(w, seconds: 2, cursor: Vec2(500, 300))
        let shallow = top - w.body.position.y
        w.fishingScroll(-60)                       // reel out
        TestSupport.run(w, seconds: 3, cursor: Vec2(500, 300))
        #expect(top - w.body.position.y > shallow + 150)
        #expect(abs(w.body.position.x - 500) < 120)

        // Put an insect right in its path: it gets caught and scores.
        var g = w.game!
        var ins = w.spawner.make(.housefly, at: w.body.position + Vec2(-40, 0), exit: .zero, rng: &w.rng)
        ins.phase = .scripted
        ins.velocity = Vec2(60, 0)
        w.insects.append(ins)
        g.scriptedIds.append(ins.id)
        w.game = g
        TestSupport.run(w, seconds: 1.5, cursor: Vec2(500, 300))
        #expect((w.game?.score ?? 0) >= 2)
        w.endGame()
        #expect(w.save.games.fishingBest >= 2)
        #expect(!w.insects.contains { $0.phase == .scripted })
    }

    @Test func defenseNeedsAWebAndWaspsTearItUnlessShooed() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false }
        TestSupport.run(w, seconds: 0.5)
        w.startGame(.defense)
        #expect(w.game == nil)                       // no web yet

        let web = SpiderWeb(hub: Vec2(700, 500), radius: 90, terrain: w.terrain, seed: 2)
        while !web.isComplete { web.completeCurrentStep() }
        w.web = web
        w.startGame(.defense)
        #expect(w.game?.kind == .defense)

        var stuck = false, waspSeen = false, shooed = false
        for _ in 0..<(30 * 50) {
            _ = w.update(dt: 1.0 / 30, perception: Perception(cursor: Vec2(100, 100), hour: 14))
            guard let g = w.game else { break }
            if w.insects.contains(where: { $0.isStuck }) { stuck = true }
            if let id = w.insects.first(where: { g.scriptedIds.contains($0.id) && $0.species == .wasp })?.id {
                waspSeen = true
                if !shooed, let p = w.insects.first(where: { $0.id == id })?.position { shooed = w.shooWasp(at: p) }
            }
        }
        #expect(stuck)
        #expect(waspSeen && shooed)
        #expect((w.game?.shooed ?? 1) >= 1)
    }
}
