import CoreGraphics
import Foundation
import Testing
@testable import SpiderCore
@testable import SpiderRender

@Suite("Eggs, visitors, breaks, diary, webs, displays")
struct LifeAndVisitsTests {

    static func completeWeb(_ w: World, hub: Vec2 = Vec2(700, 520), style: WebStyle? = nil) {
        let web = SpiderWeb(hub: hub, radius: 90, terrain: w.terrain, seed: 3, style: style)
        while !web.isComplete { web.completeCurrentStep() }
        w.web = web
    }

    @Test func adultLaysEggsAndSpiderlingsHatchAndBalloonAway() throws {
        let w = TestSupport.world { s in
            s.settings.insectsEnabled = false
            s.spider.totalXP = 5000
            s.spider.birthDate = Date().addingTimeInterval(-30 * 86400)
        }
        TestSupport.run(w, seconds: 0.5)
        Self.completeWeb(w)
        w.enter(.idle)
        #expect(w.canLayEggs)
        #expect(w.startLaying())
        let laid = TestSupport.run(w, seconds: 60)
        #expect(laid.contains(.eggSacLaid))
        let sac = try #require(w.save.eggSac)
        #expect(w.diaryToday.eggsLaid)
        #expect(!w.canLayEggs)                                    // one at a time

        w.mutateSave { $0.eggSac?.hatchAt = Date().addingTimeInterval(-1) }
        let hatched = TestSupport.run(w, seconds: 1)
        #expect(hatched.contains { if case .eggsHatched = $0 { return true } else { return false } })
        #expect(w.save.eggSac == nil)
        #expect(w.spiderlings.count >= 10)
        #expect(w.spiderlings.allSatisfy { $0.position.distance(to: sac.position) < 40 })
        TestSupport.run(w, seconds: 70)
        #expect(w.spiderlings.isEmpty)                            // all floated off
        #expect(w.save.broodsHatched == 1)
        #expect(w.save.achievements?["brood"] != nil)
    }

    @Test func friendlyVisitorPerchesAndLeavesUneaten() throws {
        let w = TestSupport.world { s in s.settings.insectsEnabled = true; s.settings.insectFrequency = 0.25 }
        TestSupport.run(w, seconds: 0.5)
        w.insects.removeAll()
        w.enter(.idle)
        #expect(w.startVisit(force: true))
        let id = try #require(w.visitor?.id)
        var events: [WorldEvent] = []
        var gone = false
        for _ in 0..<(30 * 90) {
            events += w.update(dt: 1.0 / 30, perception: Perception(cursor: Vec2(100, 100), hour: 12))
            if let ins = w.insects.first(where: { $0.id == id }) {
                #expect(ins.phase == .scripted)                   // never stuck, grabbed or eaten
            } else { gone = true; break }
        }
        #expect(events.contains { if case .friendVisited = $0 { return true } else { return false } })
        #expect(gone)
        #expect((w.save.visits ?? [:]).values.reduce(0, +) == 1)
        #expect(!events.contains { if case .insectEaten(let s) = $0 { return s.isFriend } else { return false } })
        #expect(InsectSpecies.prey.allSatisfy { !$0.isFriend })
    }

    @Test func breakReminderLowersTheSpiderAndEndsWhenTheUserStepsAway() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false; s.settings.breakReminder = true; s.settings.breakMinutes = 20 }
        let win = Rect(x: 300, y: 150, width: 700, height: 500)
        let working: (Double) -> Perception? = { _ in Perception(cursor: Vec2(600, 300), windows: [win], activeWindow: win, userIdleSeconds: 2, hour: 14) }
        TestSupport.run(w, seconds: 0.5, perFrame: working)
        w.enter(.idle)
        w.workStreak = 20 * 60
        let events = TestSupport.run(w, seconds: 40, perFrame: working)
        #expect(events.contains(.breakReminder))
        #expect(w.state == .hanging)
        #expect(abs(w.body.position.x - win.center.x) < 80)
        #expect(w.body.position.y < 875 - 100)                    // well down from the top edge
        TestSupport.run(w, seconds: 25, perFrame: { _ in Perception(cursor: Vec2(600, 300), activeWindow: win, userIdleSeconds: 30, hour: 14) })
        #expect(w.state != .hanging)
        #expect(w.breakPhase == 0)
        #expect(w.diaryToday.breaks == 1)
    }

    @Test func diaryCollectsTheDayAndWritesAPage() throws {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false }
        TestSupport.run(w, seconds: 0.5)
        w.emit(.insectEaten(.housefly)); w.emit(.insectEaten(.housefly)); w.emit(.insectEaten(.gnat))
        w.emit(.newSpecies(.housefly))
        w.emit(.petted)
        w.emit(.friendVisited(.bumblebee))
        w.emit(.gameEnded(.rush, score: 9, record: true))
        let d = w.diaryToday
        #expect(d.totalCaught == 3 && d.caught[.housefly] == 2)
        #expect(d.petted == 1 && d.games == 1 && d.bestGame == 9)
        let page = Diary.page(d)
        #expect(page.count >= 4)
        #expect(page.contains { $0.contains(InsectSpecies.housefly.displayName) })

        // Old pages are trimmed and missing fields decode as zero.
        let json = #"{"petted":2}"#.data(using: .utf8)!
        #expect(try JSONDecoder().decode(DiaryDay.self, from: json).petted == 2)
        var days: [String: DiaryDay] = [:]
        for i in 0..<60 { days[String(format: "2026-01-%02d", i)] = DiaryDay() }
        w.mutateSave { $0.diary = days }
        w.emit(.petted)
        #expect(w.save.diary?.count == Diary.keptDays)
    }

    @Test func webCharacterAndDecorationsArePersisted() throws {
        let plain = SpiderWeb(hub: Vec2(700, 520), radius: 90, terrain: TestSupport.terrain, seed: 5)
        let dense = SpiderWeb(hub: Vec2(700, 520), radius: 90, terrain: TestSupport.terrain, seed: 5,
                              style: WebStyle(ringDelta: 2, radialDelta: 1, wobble: 0.5, decoration: .word, word: "ciao"))
        #expect(dense.threads.filter { $0.kind == .spiral }.count > plain.threads.filter { $0.kind == .spiral }.count)
        let data = try JSONEncoder().encode(dense.blueprint)
        let back = try JSONDecoder().decode(WebBlueprint.self, from: data)
        #expect(back.style?.word == "ciao" && back.style?.decoration == .word)
        #expect(SpiderWeb(blueprint: back).threads.count == dense.threads.count)
        // A pre-1.7 blueprint has no style and keeps its exact geometry.
        var old = plain.blueprint
        old.style = nil
        #expect(SpiderWeb(blueprint: old).nodes.map(\.home) == plain.nodes.map(\.home))
    }

    @Test func walkingToAnotherDisplayCrossesTheSharedBorder() throws {
        let a = TestSupport.dualTerrain.regions[0], b = TestSupport.dualTerrain.regions[1]
        let c = try #require(Terrain.crossing(from: a, to: b, near: Vec2(1800, 600)))
        #expect(a.contains(c.exit) && b.contains(c.entry))

        var save = SaveData(spider: SpiderRecord(appearanceSeed: 99))
        save.settings.insectsEnabled = false
        save.lastPosition = Vec2(900, 500)
        let w = World(save: save, terrain: TestSupport.dualTerrain, seed: 3)
        TestSupport.run(w, seconds: 0.5)
        var arrived = false
        for _ in 0..<40 where !arrived {
            if w.state != .walking { w.enter(.walking) }
            w.target = Vec2(2200, 600)
            TestSupport.run(w, seconds: 1)
            arrived = b.contains(w.body.position)
        }
        #expect(arrived)
    }

    @Test func renderDecorationsBroodAndVisitors() throws {
        guard ProcessInfo.processInfo.environment["ARACNE_RENDER_DIR"] != nil else { return }
        let size = 900, h = 520
        let ctx = CGContext(data: nil, width: size, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(srgbRed: 0.18, green: 0.24, blue: 0.32, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: size, height: h))
        let t = Terrain(regions: [Rect(x: 0, y: 0, width: Double(size), height: Double(h))])
        let styles: [WebStyle] = [WebStyle(decoration: .zigzag), WebStyle(ringDelta: 2, decoration: .cross),
                                  WebStyle(wobble: 0.6, decoration: .word, word: "Manuel")]
        for (i, st) in styles.enumerated() {
            let web = SpiderWeb(hub: Vec2(150 + Double(i) * 300, 330), radius: 100, terrain: t, seed: UInt64(10 + i), style: st)
            while !web.isComplete { web.completeCurrentStep() }
            WebRenderer.draw(web, opacity: 1, in: ctx)
        }
        BroodRenderer.drawSac(EggSac(laidAt: Date(), hatchAt: Date(), position: Vec2(80, 90), attach: Vec2(80, 30)), in: ctx)
        var rng = SeededRandom(seed: 4)
        var lings: [Spiderling] = []
        for k in 0..<8 {
            var s = Spiderling(position: Vec2(160 + Double(k) * 22, 80 + Double(k % 3) * 18), velocity: Vec2(10, 3), crawl: k % 2 == 0 ? 0 : 99, sway: 0)
            s.age = k % 2 == 0 ? 2 : 0.5
            s.thread = k % 2 == 0 ? 26 : 0
            lings.append(s)
        }
        let p = BroodRenderer.spiderlingPaths(lings, origin: .zero)
        ctx.addPath(p.threads); ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.7)); ctx.setLineWidth(0.5); ctx.strokePath()
        ctx.addPath(p.legs); ctx.setStrokeColor(CGColor(srgbRed: 0.22, green: 0.16, blue: 0.12, alpha: 1)); ctx.setLineWidth(0.55); ctx.strokePath()
        ctx.addPath(p.bodies); ctx.setFillColor(CGColor(srgbRed: 0.3, green: 0.22, blue: 0.16, alpha: 1)); ctx.fillPath()
        var sp = InsectSpawner(rng: &rng, config: .standard)
        for (k, s) in [InsectSpecies.bumblebee, .swallowtail].enumerated() {
            var ins = sp.make(s, at: Vec2(520 + Double(k) * 120, 80), exit: .zero, rng: &rng)
            ins.heading = .pi / 2
            ins.wingPhase = 1
            InsectRenderer.draw(ins, in: ctx)
        }
        RenderTests.writePNG(ctx.makeImage()!, "life-and-visits.png")
    }
}
