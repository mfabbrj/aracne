import Foundation
import Testing
@testable import SpiderCore

@Suite("Hunger and company")
struct CareAndCompanyTests {

    @Test func hungerIsAnnouncedShownAndSlowsTheSpider() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false; s.spider.hunger = 0.9 }
        let events = TestSupport.run(w, seconds: 0.5)
        #expect(events.contains(.hungerChanged(2)))
        #expect(w.emote?.kind == .hungry)
        #expect(w.hungerSpeedFactor < 1)
        #expect(w.mood == .hungry)

        w.mutateSave { $0.spider.hunger = 0.1 }
        let fed = TestSupport.run(w, seconds: 0.5)
        #expect(fed.contains(.hungerChanged(0)))
        #expect(w.hungerSpeedFactor == 1)
    }

    @Test func dozesWhenTheUserIsAwayAndGreetsOnReturn() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false; s.spider.energy = 1 }
        TestSupport.run(w, seconds: 0.5)
        w.enter(.idle)
        TestSupport.run(w, seconds: 1, perFrame: { _ in Perception(cursor: Vec2(200, 200), userIdleSeconds: 400, hour: 14) })
        #expect(w.state == .sleeping)
        let back = TestSupport.run(w, seconds: 2, perFrame: { _ in Perception(cursor: Vec2(200, 200), userIdleSeconds: 0, hour: 14) })
        #expect(back.contains(.userReturned))
        #expect(w.state != .sleeping)
        #expect(w.emote?.kind == .love)
    }

    @Test func sitsOnTheTopEdgeOfTheWindowInUse() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false; s.spider.energy = 0.5 }
        TestSupport.run(w, seconds: 0.5)
        let win = Rect(x: 300, y: 150, width: 700, height: 450)
        var sat = false
        for seed in 0..<6 where !sat {
            w.companionTimer = 0
            w.enter(.idle)
            _ = seed
            TestSupport.run(w, seconds: 40, perFrame: { _ in
                Perception(cursor: Vec2(600, 300), windows: [win], activeWindow: win, userIdleSeconds: 2, hour: 14)
            })
            let p = w.body.position
            if w.state == .resting, abs(p.y - win.maxY) < 12, p.x > win.minX, p.x < win.maxX { sat = true }
        }
        #expect(sat)
    }
}
