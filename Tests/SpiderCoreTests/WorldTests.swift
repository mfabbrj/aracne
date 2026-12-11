import Foundation
import Testing
@testable import SpiderCore

@Suite("World state transitions")
struct WorldTests {
    @Test func dragDropHangThenLand() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 1)
        let p = w.body.position
        #expect(w.beginDrag(at: p))
        #expect(w.state == .held)
        for k in 0..<30 { w.drag(to: p + Vec2(Double(k) * 3, 60)); TestSupport.run(w, seconds: 1.0 / 30) }
        w.endDrag(velocity: Vec2(150, 0))
        #expect(w.state == .falling)
        let events = TestSupport.run(w, seconds: 8)
        #expect(events.contains(.stateChanged(from: .falling, to: .hanging)))
        TestSupport.run(w, seconds: 40)
        #expect(w.state != .held && w.state != .falling)
        #expect(w.body.isGrounded || w.state == .hanging)
        #expect(w.save.stats.timesDragged == 1)
    }

    @Test func draggingDisabledIsRespected() {
        let w = TestSupport.world { $0.settings.draggingEnabled = false }
        #expect(!w.beginDrag(at: w.body.position))
        #expect(w.state != .held)
    }

    @Test func fastCursorApproachStartles() {
        let w = TestSupport.world { $0.settings.cursorSensitivity = 1 }
        TestSupport.run(w, seconds: 3)
        let spider = w.body.position
        var startled = false
        // Cursor rushes at the spider from the left at ~3000 pt/s.
        let events = TestSupport.run(w, seconds: 0.5) { t in
            Perception(cursor: spider + Vec2(-160 + t * 3000, 0), hour: 14)
        }
        startled = events.contains(.startled)
        #expect(startled)
        #expect(w.save.stats.cursorFlees >= 1)
    }

    @Test func pokeIncreasesFear() {
        let w = TestSupport.world { $0.settings.interactionIntensity = 1 }
        TestSupport.run(w, seconds: 2)
        w.poke(at: w.body.position)
        #expect(w.save.stats.timesPoked == 1)
        #expect(w.fear > 0.2 || w.body.isJumping)
    }

    @Test func pettingIsRecognisedAndRewarded() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 1)
        w.enter(.idle)
        let xp = w.save.spider.totalXP
        for _ in 0..<40 { w.pet(amount: 10) }
        #expect(w.save.stats.timesPetted >= 1)
        #expect(w.save.spider.totalXP > xp)
    }

    @Test func moltCycleProducesExuviaAndRecord() {
        let w = TestSupport.world { s in
            s.spider.totalXP = Progression.xpRequired(forLevel: 4) + 1
            s.spider.pendingMolt = true
            s.spider.energy = 0.9
            s.settings.insectsEnabled = false
            s.settings.webBuildingEnabled = false
        }
        let scaleBefore = w.save.spider.growth
        let events = TestSupport.run(w, seconds: 45)
        #expect(events.contains(.moltStarted))
        #expect(events.contains { if case .moltCompleted = $0 { return true }; return false })
        #expect(w.save.spider.moltCount == 1)
        #expect(!w.save.spider.pendingMolt)
        #expect(w.save.molts.count == 1)
        #expect(w.save.spider.growth > scaleBefore)
        #expect(w.exuviae.count == 1)
    }

    @Test func huntingEatingUpdatesBestiaryAndXP() {
        let w = TestSupport.world { s in
            s.spider.hunger = 0.95
            s.settings.webBuildingEnabled = false
            s.settings.insectFrequency = 3
        }
        let events = TestSupport.run(w, seconds: 900)
        let eaten = events.filter { if case .insectEaten = $0 { return true }; return false }.count
        #expect(eaten > 0, "a starving spider catches something in 15 minutes")
        #expect(w.save.bestiary.values.contains { $0.captures > 0 })
        #expect(w.save.spider.insectsEaten == eaten)
        #expect(w.save.stats.huntsStarted >= eaten)
    }

    @Test func buildsACompleteWeb() {
        let w = TestSupport.world { s in
            s.settings.insectsEnabled = false
            s.spider.energy = 1
            s.spider.hunger = 0
        }
        w.enter(.buildingWeb)
        var completed = false
        for _ in 0..<(600 * 30) where !completed {
            let e = w.update(dt: 1.0 / 30, perception: Perception(hour: 22))
            if e.contains(.webCompleted) { completed = true }
            if w.state != .buildingWeb && !(w.web?.isComplete ?? false) && w.state.tier < 2 { w.enter(.buildingWeb) }
        }
        #expect(completed)
        #expect(w.web?.integrity == 1)
        #expect(w.save.stats.websBuilt == 1)
        #expect(w.save.web != nil)
    }

    @Test func windowChangeNearbyIsPerceivedOnlyWhenAllowed() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 1)
        let near = Rect(x: w.body.position.x + 30, y: w.body.position.y - 50, width: 300, height: 200)
        _ = w.update(dt: 1.0 / 30, perception: Perception(windowChanges: [.appeared(near)], hour: 14))
        let reacted = w.save.stats.windowStartles + w.save.stats.windowInvestigations
        #expect(reacted == 1)

        let p = TestSupport.world { $0.settings.privacyMode = true }
        TestSupport.run(p, seconds: 1)
        let near2 = Rect(x: p.body.position.x + 30, y: p.body.position.y - 50, width: 300, height: 200)
        _ = p.update(dt: 1.0 / 30, perception: Perception(windowChanges: [.appeared(near2)], hour: 14))
        #expect(p.save.stats.windowStartles + p.save.stats.windowInvestigations == 0)
    }

    @Test func presenceIsRecordedInCalendar() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 60)
        let key = DayKey.key(for: Date())
        #expect(abs((w.save.calendar[key] ?? 0) - 60) < 1)
        #expect(abs(w.save.spider.activeSeconds - 60) < 1)
    }

    @Test func multiMonitorTerrainChange() {
        let w = World(save: SaveData(), terrain: TestSupport.dualTerrain, seed: 5)
        w.summon(to: Vec2(3000, 600))
        #expect(TestSupport.dualTerrain.contains(w.body.position))
        // Second display unplugged: the spider is brought back onto the remaining one.
        w.setTerrain(TestSupport.terrain)
        #expect(TestSupport.terrain.contains(w.body.position))
    }
}

@Suite("Web")
struct WebTests {
    func completeWeb(seed: UInt64 = 11) -> SpiderWeb {
        let web = SpiderWeb(hub: Vec2(500, 500), radius: 110, terrain: TestSupport.terrain, seed: seed)
        while !web.isComplete { web.completeCurrentStep() }
        return web
    }

    @Test func planContainsAllThreadKinds() {
        let web = completeWeb()
        let kinds = Set(web.threads.map(\.kind))
        #expect(kinds == [.anchor, .frame, .radial, .hub, .spiral, .safety])
        #expect(web.integrity == 1)
        #expect(web.threads.allSatisfy { $0.built })
    }

    @Test func cuttingBreaksAndRepairRestores() {
        let web = completeWeb()
        let n = web.cut(from: Vec2(380, 520), to: Vec2(620, 480))
        #expect(n > 3)
        #expect(web.damage > 0)
        for t in web.brokenThreadIndices { web.repair(thread: t) }
        #expect(web.damage == 0)
    }

    @Test func blueprintRoundTripRestoresState() {
        let web = completeWeb()
        web.cut(from: Vec2(380, 520), to: Vec2(620, 480))
        let restored = SpiderWeb(blueprint: web.blueprint)
        #expect(restored.threads.count == web.threads.count)
        #expect(restored.brokenThreadIndices == web.brokenThreadIndices)
        #expect(restored.isComplete)
    }

    @Test func physicsStaysStableUnderAbuse() {
        let web = completeWeb()
        for i in 0..<3000 {
            if i % 20 == 0 { web.pluck(at: Vec2(500 + Double(i % 7) * 10, 500), strength: 5, radius: 120) }
            web.step(dt: 1.0 / 60, wind: Vec2(sin(Double(i) * 0.01) * 20, 0))
        }
        #expect(web.nodes.allSatisfy { TestSupport.isFinite($0.p) && $0.p.distance(to: $0.home) < 60 })
        // Left alone it calms down and stops costing CPU.
        for _ in 0..<600 { web.step(dt: 1.0 / 60, wind: .zero) }
        #expect(web.isAsleep)
    }

    @Test func insectsGetCaughtCrossingSilk() {
        let web = completeWeb()
        #expect(web.captureCheck(from: Vec2(400, 500), to: Vec2(600, 500)) != nil)
        #expect(web.captureCheck(from: Vec2(0, 0), to: Vec2(50, 50)) == nil)
    }
}

@Suite("Insects")
struct InsectTests {
    @Test func spawnRateMatchesConfiguredMeanAndCap() {
        var rng = SeededRandom(seed: 1)
        let cfg = SimulationConfig.standard
        var spawner = InsectSpawner(rng: &rng, config: cfg)
        var count = 0
        let hours = 20.0
        var t = 0.0
        while t < hours * 3600 {
            if spawner.update(dt: 1, frequency: 1, currentCount: 0, isNight: false, terrain: TestSupport.terrain, config: cfg, rng: &rng) != nil { count += 1 }
            t += 1
        }
        let expected = hours * 3600 / cfg.insectBaseInterval
        #expect(Double(count) > expected * 0.75 && Double(count) < expected * 1.25)
        var capped = 0
        for _ in 0..<20_000 {
            if spawner.update(dt: 1, frequency: 3, currentCount: cfg.maxConcurrentInsects, isNight: true, terrain: TestSupport.terrain, config: cfg, rng: &rng) != nil { capped += 1 }
        }
        #expect(capped == 0)
    }

    @Test func storedPreyDoesNotBlockNewInsects() throws {
        let w = HabitsAndShapesTests.webbed(hunger: 0.1) { $0.settings.insectsEnabled = true; $0.settings.insectFrequency = 3 }
        for _ in 0..<SimulationConfig.standard.maxConcurrentInsects {
            let id = HabitsAndShapesTests.stick(w, .gnat)
            let i = try #require(w.insects.firstIndex { $0.id == id })
            w.insects[i].stored = true
        }
        w.spawner.timeUntilNext = 0
        TestSupport.run(w, seconds: 1)
        #expect(w.insects.contains { !$0.stored })
    }

    @Test func raisingTheFrequencyShortensThePendingGap() {
        var rng = SeededRandom(seed: 3)
        var spawner = InsectSpawner(rng: &rng, config: .standard)
        _ = spawner.update(dt: 0, frequency: 0.5, currentCount: 0, isNight: false, terrain: TestSupport.terrain, config: .standard, rng: &rng)
        spawner.timeUntilNext = 300
        _ = spawner.update(dt: 0, frequency: 2.5, currentCount: 0, isNight: false, terrain: TestSupport.terrain, config: .standard, rng: &rng)
        #expect(spawner.timeUntilNext < 61)
    }

    @Test func firefliesOnlyOnSummerNights() {
        var rng = SeededRandom(seed: 9)
        let july = DateComponents(calendar: .current, year: 2026, month: 7, day: 10, hour: 23).date!
        let december = DateComponents(calendar: .current, year: 2026, month: 12, day: 10, hour: 23).date!
        for _ in 0..<5000 { #expect(InsectSpawner.pickSpecies(isNight: false, date: july, hour: 14, rng: &rng) != .firefly) }
        var seen = false
        for _ in 0..<20_000 where InsectSpawner.pickSpecies(isNight: true, date: july, hour: 23, rng: &rng) == .firefly { seen = true }
        #expect(seen)
        for _ in 0..<5000 { #expect(InsectSpawner.pickSpecies(isNight: true, date: december, hour: 23, rng: &rng) != .firefly) }
    }

    @Test func eventSpeciesOnlyInTheirWindow() {
        var rng = SeededRandom(seed: 4)
        let juneEvening = DateComponents(calendar: .current, year: 2026, month: 6, day: 20, hour: 21).date!
        let marchEvening = DateComponents(calendar: .current, year: 2026, month: 3, day: 20, hour: 21).date!
        var beetle = false
        for _ in 0..<20_000 where InsectSpawner.pickSpecies(isNight: true, date: juneEvening, hour: 21, rng: &rng) == .stagBeetle { beetle = true }
        #expect(beetle)
        for _ in 0..<5000 { #expect(InsectSpawner.pickSpecies(isNight: true, date: marchEvening, hour: 21, rng: &rng) != .stagBeetle) }
        // Full moon of 2026-08-28; new moon of 2026-08-12.
        let fullMoon = DateComponents(calendar: .current, year: 2026, month: 8, day: 28, hour: 23).date!
        let newMoon = DateComponents(calendar: .current, year: 2026, month: 8, day: 12, hour: 23).date!
        #expect(Moon.isFull(fullMoon))
        #expect(!Moon.isFull(newMoon))
        var moth = false
        for _ in 0..<20_000 where InsectSpawner.pickSpecies(isNight: true, date: fullMoon, hour: 23, rng: &rng) == .peacockMoth { moth = true }
        #expect(moth)
        for _ in 0..<5000 { #expect(InsectSpawner.pickSpecies(isNight: true, date: newMoon, hour: 23, rng: &rng) != .peacockMoth) }
    }

    @Test func noInsectsWhenDisabled() {
        let w = TestSupport.world { $0.settings.insectsEnabled = false; $0.settings.insectFrequency = 3 }
        TestSupport.run(w, seconds: 1200)
        #expect(w.insects.isEmpty)
    }
}
