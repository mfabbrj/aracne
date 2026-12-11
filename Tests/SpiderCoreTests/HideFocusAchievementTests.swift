import Foundation
import Testing
@testable import SpiderCore

@Suite("Hide and seek, focus mode, achievements")
struct HideFocusAchievementTests {

    static func onEdge(_ p: Vec2, _ t: Terrain, within d: Double) -> Bool {
        t.regions.contains { r in min(abs(p.x - r.minX), abs(r.maxX - p.x), abs(p.y - r.minY), abs(r.maxY - p.y)) < d }
    }

    @Test func hideAndSeekPeeksFromAnEdgeAndIsFoundByClicking() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false }
        TestSupport.run(w, seconds: 0.5)
        w.startGame(.hide)
        TestSupport.run(w, seconds: 1.5, cursor: Vec2(700, 430))
        let g = try! #require(w.game)
        #expect(g.hidden)
        #expect(Self.onEdge(w.body.position, w.terrain, within: 12))
        // It stays put while hidden.
        let spot = w.body.position
        TestSupport.run(w, seconds: 3, cursor: Vec2(700, 430))
        #expect(w.body.position.distance(to: spot) < 3)

        w.poke(at: w.body.position + w.body.forward * 4 * w.body.scale)
        #expect(w.game?.found == 1)
        #expect((w.game?.score ?? 0) > 10)
        #expect(w.game?.hidden == false)

        // Remaining rounds: let them time out, then the game ends and the record is kept.
        TestSupport.run(w, seconds: 70, cursor: Vec2(700, 430))
        #expect(w.game == nil)
        #expect(w.save.games.hideFound == 1)
        #expect(w.save.games.hideBest > 10)
    }

    @Test func focusModeSleepsStaysStillAndEnds() {
        let w = TestSupport.world { s in s.settings.insectFrequency = 1 }
        TestSupport.run(w, seconds: 0.5)
        w.startFocus(until: Date().addingTimeInterval(4))
        #expect(w.isFocusing)
        let before = w.insects.count
        TestSupport.run(w, seconds: 2, cursor: w.body.position)
        #expect(w.state == .sleeping)
        #expect(w.insects.count <= before)
        w.startGame(.rush)                       // a game wakes it up
        #expect(!w.isFocusing)
        w.endGame()

        w.startFocus(until: Date().addingTimeInterval(1))
        TestSupport.run(w, seconds: 0.2)
        #expect(w.isFocusing)
        Thread.sleep(forTimeInterval: 1.1)
        TestSupport.run(w, seconds: 0.2)
        #expect(!w.isFocusing)
        #expect(w.save.focusUntil == nil)
    }

    @Test func achievementsUnlockQuietlyForOldSavesThenWithEvents() {
        let w = TestSupport.world { s in s.spider.insectsEaten = 60 }
        var events = TestSupport.run(w, seconds: 0.5)
        #expect(w.save.achievements?["hunter"] != nil)
        #expect(!events.contains { if case .achievementUnlocked = $0 { return true }; return false })

        w.mutateSave { $0.stats.timesPetted = 50 }
        events = TestSupport.run(w, seconds: 3.5)
        #expect(events.contains(.achievementUnlocked("cuddly")))
        #expect(Achievements.isPaletteUnlocked(11, in: w.save))
        #expect(!Achievements.isPaletteUnlocked(9, in: w.save))   // gourmet: 200 insects
        #expect(Achievements.isPaletteUnlocked(3, in: w.save))
    }

    @Test func oldGameStatsStillDecode() throws {
        let json = #"{"handFed":3,"lureGames":1,"lureCatches":2,"lureBest":2,"rushGames":0,"rushBest":0}"#
        let g = try JSONDecoder().decode(GameStats.self, from: Data(json.utf8))
        #expect(g.handFed == 3 && g.hideFound == 0)
    }

    @Test func smallFastInsectsAreEasyToGrab() {
        let w = TestSupport.world()
        var mosquito = w.spawner.make(.mosquito, at: Vec2(400, 400), exit: Vec2(0, 0), rng: &w.rng)
        mosquito.velocity = Vec2(160, 0)
        mosquito.phase = .leaving
        w.insects.append(mosquito)
        #expect(w.insectAt(Vec2(413, 400)) == mosquito.id)
    }
}
