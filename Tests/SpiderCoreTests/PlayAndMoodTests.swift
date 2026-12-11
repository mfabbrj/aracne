import Foundation
import Testing
@testable import SpiderCore

@Suite("Play, prey handling and moods")
struct PlayAndMoodTests {
    static func flyingInsect(_ w: World, at p: Vec2, species: InsectSpecies = .housefly) -> Int {
        var ins = w.spawner.make(species, at: p, exit: p, rng: &w.rng)
        ins.phase = .landed(remaining: 30)
        w.insects.append(ins)
        return ins.id
    }

    @Test func handFeedingMakesTheSpiderEatIt() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 1)
        let eaten = w.save.spider.insectsEaten
        let id = Self.flyingInsect(w, at: w.body.position + Vec2(300, 0))
        #expect(w.insectAt(w.insects.last!.position) == id)
        #expect(w.beginCarry(insect: id, at: w.insects.last!.position))
        w.carry(to: w.body.position + Vec2(10, 5))
        #expect(w.releaseCarried(at: w.body.position + Vec2(10, 5), velocity: .zero) == .fed)
        #expect(w.save.games.handFed == 1)
        TestSupport.run(w, seconds: 20)
        #expect(w.save.spider.insectsEaten == eaten + 1)
    }

    @Test func releasedAwayFromTheSpiderItFliesOff() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 0.5)
        let far = w.body.position + Vec2(400, 200)
        let id = Self.flyingInsect(w, at: far)
        #expect(w.beginCarry(insect: id, at: far))
        #expect(w.releaseCarried(at: far, velocity: Vec2(200, 0)) == .freed)
        #expect(w.insects.first { $0.id == id }?.phase == .flying)
    }

    @Test func preyHandlingCanBeTurnedOff() {
        let w = TestSupport.world { $0.settings.preyHandlingEnabled = false }
        let id = Self.flyingInsect(w, at: Vec2(200, 200))
        #expect(w.insectAt(Vec2(200, 200)) == nil)
        #expect(!w.beginCarry(insect: id, at: Vec2(200, 200)))
    }

    @Test func lureGameRunsScoresAndCleansUp() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 1)
        w.startGame(.lure)
        #expect(w.game?.kind == .lure)
        #expect(w.insects.contains { $0.phase == .lure })
        // Cursor wanders near the spider, pausing now and then (when the spider pounces).
        let base = w.body.position
        TestSupport.run(w, seconds: 61) { t in
            let slow = Int(t / 1.5) % 2 == 0
            let c = base + Vec2(cos(t * (slow ? 0.2 : 1.3)) * 140, sin(t * (slow ? 0.2 : 1.1)) * 90)
            return Perception(cursor: c, hour: 14)
        }
        #expect(w.game == nil)
        #expect(!w.insects.contains { $0.phase == .lure })
        #expect(w.save.games.lureGames == 1)
        #expect(w.save.games.lureBest == w.save.games.lureCatches)
    }

    @Test func insectRainSpawnsAroundTheSpiderAndEnds() {
        let w = TestSupport.world { $0.settings.insectsEnabled = false }
        TestSupport.run(w, seconds: 1)
        w.startGame(.rush)
        TestSupport.run(w, seconds: 10)
        #expect(w.insects.count >= 4)
        TestSupport.run(w, seconds: 40)
        #expect(w.game == nil)
        #expect(w.save.games.rushGames == 1)
    }

    @Test func wreckingTheWebMakesItAngryAndItCoolsDown() {
        let w = TestSupport.world()
        let web = SpiderWeb(hub: Vec2(300, 700), radius: 80, terrain: w.terrain, seed: 2)
        while !web.isComplete { web.completeCurrentStep() }
        w.web = web
        for k in 0..<6 {
            let y = 640 + Double(k) * 20
            w.cutWeb(from: Vec2(200, y), to: Vec2(400, y + 5))
        }
        #expect(w.anger > 0.45)
        #expect(w.mood == .angry)
        #expect(w.emote?.kind == .angry)
        #expect(w.pose.expression == .angry || w.state == .startled || w.state == .escaping)
        TestSupport.run(w, seconds: 60)
        #expect(w.anger < 0.2)
    }

    @Test func pettingShowsLoveWhenItLikesItAndAnnoyanceWhenAngry() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 0.5)
        w.enter(.idle)
        for _ in 0..<40 { w.pet(amount: 20) }
        #expect(w.emote?.kind == .love)
        w.anger = 1
        w.emote = nil
        for _ in 0..<40 { w.pet(amount: 20) }
        #expect(w.emote?.kind == .annoyed)
    }

    @Test func restingSpiderDozesWithZzz() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false }
        TestSupport.run(w, seconds: 0.5)
        w.enter(.resting)
        var dozed = false
        for _ in 0..<(60 * 180) where !dozed {
            _ = w.update(dt: 1.0 / 60, perception: Perception(hour: 14))
            if w.state == .resting, w.emote?.kind == .sleepy { dozed = true }
            if w.state != .resting && w.state.tier < 2 { w.enter(.resting) }
        }
        #expect(dozed)
    }

    @Test func rubbingTheCursorOverTheSpiderPetsIt() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 0.5)
        w.enter(.idle)
        let before = w.save.stats.timesPetted
        var t = 0.0
        var startled = false
        // Quick back-and-forth scrubbing over the body, ~3 strokes per second.
        for i in 0..<120 {
            t += 1.0 / 60
            let c = w.body.position + Vec2(sin(t * 2 * .pi * 3) * 14 * w.body.scale, 0).rotated(by: w.body.heading)
            _ = w.update(dt: 1.0 / 60, perception: Perception(cursor: c, hour: 14))
            if [.startled, .escaping].contains(w.state) { startled = true }
            _ = i
        }
        #expect(!startled)
        #expect(w.save.stats.timesPetted > before)
        #expect(w.emote?.kind == .love)
    }

    @Test func disconnectingADisplayMovesEverythingInsteadOfDeletingIt() {
        let w = World(save: SaveData(), terrain: TestSupport.dualTerrain, seed: 5)
        // Web in the top-right corner of the second display.
        let second = TestSupport.dualTerrain.regions[1]
        let hub = Vec2(second.maxX - 120, second.maxY - 120)
        let web = SpiderWeb(hub: hub, radius: 70, terrain: w.terrain, seed: 9)
        while !web.isComplete { web.completeCurrentStep() }
        let before = web.hub
        w.web = web
        w.summon(to: hub)
        var shell = w.pose
        shell.isExuvia = true
        w.exuviae.append(Exuvia(id: UUID(), pose: shell, age: 0))

        w.setTerrain(TestSupport.terrain)
        let main = TestSupport.terrain.regions[0]
        let moved = try! #require(w.web)
        #expect(moved.isComplete)
        #expect(TestSupport.terrain.contains(moved.hub))
        // Same corner, same distance from the edges.
        #expect(abs((main.maxX - moved.hub.x) - (second.maxX - before.x)) < 1 && abs((main.maxY - moved.hub.y) - (second.maxY - before.y)) < 1)
        #expect(moved.blueprint.anchors.allSatisfy { WebAnchorTests.onEdge($0, of: TestSupport.terrain) || TestSupport.terrain.contains($0) })
        #expect(w.exuviae.count == 1 && TestSupport.terrain.contains(w.exuviae[0].pose.position))
        #expect(TestSupport.terrain.contains(w.body.position))
    }

    @Test func languageSwitch() {
        let was = L10n.isEnglish
        defer { L10n.isEnglish = was }
        L10n.apply(.english)
        #expect(InsectSpecies.ladybug.displayName == "Ladybird")
        #expect(Mood.angry.localizedName == "Angry")
        L10n.apply(.italian)
        #expect(InsectSpecies.ladybug.displayName == "Coccinella")
        #expect(BehaviorState.sleeping.localizedName == "Dorme")
    }
}
