import Foundation
import Testing
@testable import SpiderCore

@Suite("Second spider")
struct CompanionTests {

    @Test func lodgerHasItsOwnIdentityAndNoInsects() {
        var main = SaveData()
        main.settings.insectsEnabled = true
        main.settings.look.paletteIndex = 3
        let s = World.companionSave(from: main)
        #expect(!s.spider.name.isEmpty)
        #expect(s.spider.appearanceSeed != main.spider.appearanceSeed)
        #expect(!s.settings.insectsEnabled && !s.settings.notificationsEnabled && !s.settings.soundEnabled)
        #expect(s.settings.look.paletteIndex == -1)
    }

    @Test func disputeMakesTheLoserBackOff() {
        let a = TestSupport.world(seed: 1) { s in s.settings.insectsEnabled = false }
        let b = World(save: World.companionSave(from: a.save), terrain: TestSupport.terrain, seed: 2)
        TestSupport.run(a, seconds: 0.5)
        TestSupport.run(b, seconds: 0.5)
        a.enter(.idle); b.enter(.idle)
        #expect(a.canDispute && b.canDispute)
        a.territoryDispute(rival: b.body.position, rivalName: b.spider.name, won: true)
        b.territoryDispute(rival: a.body.position, rivalName: "A", won: false)
        #expect(a.emote?.kind == .angry)
        #expect(b.emote?.kind == .scared)
        #expect([.startled, .escaping].contains(b.state))
        #expect(a.save.history.last?.detail.contains(b.spider.name) == true)
    }
}
