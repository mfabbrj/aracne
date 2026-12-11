import Foundation
import Testing
@testable import SpiderCore

@Suite("Math & terrain")
struct MathTests {
    @Test func wrapAngleStaysInRange() {
        for a in stride(from: -20.0, through: 20.0, by: 0.37) {
            let w = wrapAngle(a)
            #expect(w > -.pi - 1e-9 && w <= .pi + 1e-9)
            #expect(abs(sin(w) - sin(a)) < 1e-9)
        }
    }

    @Test func segmentIntersection() {
        #expect(segmentsIntersect(Vec2(0, 0), Vec2(10, 10), Vec2(0, 10), Vec2(10, 0)))
        #expect(!segmentsIntersect(Vec2(0, 0), Vec2(1, 1), Vec2(5, 5), Vec2(6, 7)))
    }

    @Test func terrainClampAcrossMonitors() {
        let t = TestSupport.dualTerrain
        #expect(t.contains(Vec2(1500, 500)))
        #expect(!t.contains(Vec2(1500, 50)))           // gap below the taller second display
        let c = t.clamp(Vec2(1500, 50))
        #expect(t.contains(c))
        #expect(c.distance(to: Vec2(1500, 50)) <= 60)
        var rng = SeededRandom(seed: 3)
        for _ in 0..<500 { #expect(t.contains(t.randomPoint(margin: 40, using: &rng))) }
    }
}

@Suite("Locomotion & IK")
struct LocomotionTests {
    @Test func ikPreservesBoneLengths() {
        let loco = Locomotion(position: Vec2(300, 300), heading: 0.3, scale: 1.2)
        let t = TestSupport.terrain
        var cmd = MotorCommand(moveTarget: Vec2(900, 500), speed: 80)
        for _ in 0..<240 { loco.update(dt: 1.0 / 60, command: cmd, terrain: t, speedMultiplier: 1) }
        cmd = .stop
        for _ in 0..<60 { loco.update(dt: 1.0 / 60, command: cmd, terrain: t, speedMultiplier: 1) }
        for (i, leg) in loco.rig.poses.enumerated() {
            let a = loco.rig.anatomy[i]
            let femur3D = (pow(leg.knee.p.distance(to: leg.hip.p), 2) + pow(leg.knee.h - leg.hip.h, 2)).squareRoot()
            // The lateral knee bias adds ~0.5% length; anything else would be a solver bug.
            #expect(abs(femur3D - a.femur * 1.2) / (a.femur * 1.2) < 0.02, "leg \(i)")
            #expect(leg.knee.h > leg.foot.h, "knees stay above feet")
        }
    }

    @Test func gaitKeepsSupportAndAlternatesNeighbours() {
        let loco = Locomotion(position: Vec2(200, 400), heading: 0, scale: 1)
        let t = TestSupport.terrain
        var minPlanted = 8
        var steppedLegs = Set<Int>()
        for f in 0..<900 {
            let target = f < 450 ? Vec2(1300, 400) : Vec2(200, 600)
            loco.update(dt: 1.0 / 60, command: MotorCommand(moveTarget: target, speed: 160), terrain: t, speedMultiplier: 1)
            let stepping = (0..<8).filter { loco.rig.legs[$0].stepping }
            steppedLegs.formUnion(stepping)
            minPlanted = min(minPlanted, 8 - stepping.count)
            for i in stepping {
                // Contralateral partner never in the air at the same time.
                #expect(!stepping.contains((i + 4) % 8))
            }
        }
        #expect(minPlanted >= 5)
        #expect(steppedLegs.count == 8, "every leg takes steps")
    }

    @Test func reachesTargetAndStops() {
        let loco = Locomotion(position: Vec2(200, 200), heading: 0, scale: 1)
        let t = TestSupport.terrain
        let target = Vec2(700, 500)
        for _ in 0..<(60 * 20) { loco.update(dt: 1.0 / 60, command: MotorCommand(moveTarget: target, speed: 90), terrain: t, speedMultiplier: 1) }
        #expect(loco.position.distance(to: target) < 8)
        #expect(loco.speed < 15)
    }

    @Test func jumpLandsAtTarget() {
        let loco = Locomotion(position: Vec2(300, 300), heading: 0, scale: 1)
        let t = TestSupport.terrain
        #expect(loco.beginJump(to: Vec2(380, 340), terrain: t))
        var landed = false
        for _ in 0..<60 where !landed { landed = loco.update(dt: 1.0 / 60, command: .stop, terrain: t, speedMultiplier: 1) }
        #expect(landed)
        #expect(loco.position.distance(to: Vec2(380, 340)) < 1)
    }

    @Test func fallingSettlesOnDragline() {
        let loco = Locomotion(position: Vec2(500, 700), heading: 0, scale: 1)
        let t = TestSupport.terrain
        loco.beginFall(initialVelocity: Vec2(200, 0))
        for _ in 0..<(60 * 6) { loco.update(dt: 1.0 / 60, command: .stop, terrain: t, speedMultiplier: 1) }
        let anchor = try! #require(loco.draglineAnchor)
        #expect(loco.position.distance(to: anchor) <= 151)
        #expect(loco.position.y < anchor.y)
        #expect(loco.speed < 80)
    }
}

@Suite("Behavior selection")
struct BehaviorSelectorTests {
    @Test func hungerAndPreyLeadToHunting() {
        var i = BrainInput()
        i.hunger = 0.8; i.insectsVisible = 1; i.nearestInsectDistance = 120
        #expect(BehaviorSelector.best(i).0 == .hunting)
    }

    @Test func noPreyNoHunting() {
        var i = BrainInput()
        i.hunger = 1
        #expect(BehaviorSelector.score(.hunting, i) == nil)
    }

    @Test func exhaustionLeadsToRestOrSleep() {
        var i = BrainInput()
        i.energy = 0.05
        let best = BehaviorSelector.best(i).0
        #expect(best == .sleeping || best == .resting)
    }

    @Test func pendingMoltWinsWhenCalm() {
        var i = BrainInput()
        i.pendingMolt = true; i.hunger = 0.9; i.insectsVisible = 1; i.nearestInsectDistance = 100
        #expect(BehaviorSelector.best(i).0 == .molting)
        i.fear = 0.6
        #expect(BehaviorSelector.score(.molting, i) == nil)
    }

    @Test func preyLikeCursorAttractsCuriousSpider() {
        var i = BrainInput()
        i.personality.cursorInterest = 0.9; i.personality.shyness = 0.2
        i.cursorDistance = 150; i.cursorPreyLikeness = 0.9; i.cursorRecentlyMoved = true
        i.webAllowed = false
        #expect([.chasingCursor, .watchingCursor].contains(BehaviorSelector.best(i).0))
        i.cursorEnabled = false
        #expect(BehaviorSelector.score(.chasingCursor, i) == nil)
        #expect(BehaviorSelector.score(.watchingCursor, i) == nil)
    }

    @Test func webBuildingRespectsSetting() {
        var i = BrainInput()
        i.hasWeb = true; i.webComplete = false
        #expect(BehaviorSelector.best(i).0 == .buildingWeb)
        i.webAllowed = false
        #expect(BehaviorSelector.score(.buildingWeb, i) == nil)
    }

    @Test func circadianFollowsNocturnality() {
        let dayNight = BehaviorSelector.circadianSleepiness(hour: 3, nocturnality: 0.2)
        let dayNoon = BehaviorSelector.circadianSleepiness(hour: 14, nocturnality: 0.2)
        let nightNoon = BehaviorSelector.circadianSleepiness(hour: 14, nocturnality: 0.9)
        #expect(dayNight > dayNoon)
        #expect(nightNoon > dayNoon)
    }
}

@Suite("Progression & personality")
struct ProgressionTests {
    @Test func levelCurveIsMonotonicAndInvertible() {
        var prev = -1.0
        for l in 1...200 {
            let xp = Progression.xpRequired(forLevel: l)
            #expect(xp > prev)
            prev = xp
            #expect(Progression.level(forXP: xp) == l)
            if l > 1 { #expect(Progression.level(forXP: xp - 0.001) == l - 1) }
        }
        #expect(Progression.level(forXP: 1e9) > 1000, "no level cap")
    }

    @Test func moltScheduleAndGrowth() {
        #expect(Progression.moltLevel(forMolt: 1) == 4)
        #expect(Progression.moltLevel(forMolt: 2) == 7)
        #expect(Progression.isMoltDue(level: 4, moltCount: 0))
        #expect(!Progression.isMoltDue(level: 6, moltCount: 1))
        var g = 0.0
        for m in 0...30 { let n = Progression.growthFactor(moltCount: m); #expect(n > g); g = n }
        #expect(g < 1.4)
    }

    @Test func offlineTimeGivesNoProgression() {
        var save = SaveData()
        save.spider.totalXP = 500
        save.spider.hunger = 0.2
        save.spider.activeSeconds = 1000
        save.lastSessionEnd = Date().addingTimeInterval(-30 * 24 * 3600)
        World.applyOfflineTime(to: &save, now: Date())
        #expect(save.spider.totalXP == 500)
        #expect(save.spider.activeSeconds == 1000)
        #expect(save.spider.hunger <= 0.2 + SimulationConfig.standard.offlineHungerCap + 1e-9)
        #expect(save.spider.energy == 1)
    }

    @Test func personalityStartsNeutralAndFollowsEvidence() {
        var s = BehaviorStats()
        let p0 = Personality.derive(from: s)
        #expect(abs(p0.shyness - 0.5) < 0.01 && abs(p0.curiosity - 0.5) < 0.05)
        s.cursorFlees = 40; s.timesStartled = 30; s.windowStartles = 20
        let shy = Personality.derive(from: s)
        #expect(shy.shyness > 0.8)
        #expect(shy.dominantTraits.contains("Timido"))
        s = BehaviorStats()
        s.activeSecondsNight = 20 * 3600; s.activeSecondsDay = 2 * 3600
        #expect(Personality.derive(from: s).nocturnality > 0.8)
        // A couple of events cannot swing a trait to an extreme.
        s = BehaviorStats(); s.cursorFlees = 2
        #expect(Personality.derive(from: s).shyness < 0.65)
    }
}
