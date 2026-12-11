import CoreGraphics
import Foundation
import Testing
@testable import SpiderCore
@testable import SpiderRender

@Suite("Behaviour details and web shapes")
struct HabitsAndShapesTests {

    static func webbed(hunger: Double = 0.3, configure: (inout SaveData) -> Void = { _ in }) -> World {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false; s.spider.hunger = hunger; configure(&s) }
        TestSupport.run(w, seconds: 0.5)
        LifeAndVisitsTests.completeWeb(w)
        return w
    }

    static func stick(_ w: World, _ s: InsectSpecies) -> Int {
        let web = w.web!
        let node = web.threads.first { $0.kind == .spiral && $0.built }!.a
        var ins = w.spawner.make(s, at: web.nodes[node].p, exit: .zero, rng: &w.rng)
        ins.phase = .stuck(node: node)
        w.insects.append(ins)
        return ins.id
    }

    @Test func fullSpiderStoresPreyAndEatsItLater() {
        let w = Self.webbed(hunger: 0.1)
        let id = Self.stick(w, .housefly)
        w.mutateSave { $0.spider.energy = 1 }
        var stored = false
        for _ in 0..<12 where !stored {
            if ![.hunting, .attacking].contains(w.state) { w.enter(.hunting) }
            let ev = TestSupport.run(w, seconds: 5)
            stored = ev.contains(.preyStored(.housefly))
        }
        #expect(stored)
        #expect(w.insects.first { $0.id == id }?.stored == true)
        #expect(w.save.larder == [.housefly])
        #expect(w.diaryToday.stored == 1)

        w.mutateSave { $0.spider.hunger = 0.8 }
        var eaten = false
        for _ in 0..<12 where !eaten {
            if ![.hunting, .attacking, .eating].contains(w.state) { w.enter(.hunting) }
            eaten = TestSupport.run(w, seconds: 5).contains(.insectEaten(.housefly))
        }
        #expect(eaten)
        #expect(w.save.larder == nil)
    }

    @Test func larderFollowsThePreyInTheWeb() throws {
        let w = Self.webbed(hunger: 0.1)
        let a = Self.stick(w, .gnat), b = Self.stick(w, .lacewing)
        for id in [a, b] {
            let i = try #require(w.insects.firstIndex { $0.id == id })
            w.insects[i].stored = true
        }
        TestSupport.run(w, seconds: 0.1)
        #expect(w.save.larder?.count == 2)
        // Picked up and let go elsewhere: no longer in the larder.
        w.beginCarry(insect: a, at: Vec2(900, 500))
        w.releaseCarried(at: Vec2(900, 500), velocity: .zero)
        TestSupport.run(w, seconds: 0.1)
        #expect(w.save.larder == [.lacewing])
        // Interrupted while going for larder prey: it stays in the web.
        w.mutateSave { $0.spider.hunger = 0.45 }
        w.targetInsect = b
        w.enter(.attacking)
        TestSupport.run(w, seconds: 0.3)
        w.enter(.idle)
        TestSupport.run(w, seconds: 0.1)
        let prey = try #require(w.insects.first { $0.id == b })
        #expect(prey.isStuck)
        #expect(w.save.larder == [.lacewing])
    }

    @Test func rareCatchLeavesATrophyThatGoesWithTheWeb() {
        let w = Self.webbed()
        w.body.teleport(to: w.web!.hub)
        _ = Self.stick(w, .dragonfly)
        w.consume(insectAt: w.insects.count - 1)
        #expect(w.trophies.count == 1 && w.trophies[0].species == .dragonfly)
        w.abandonWeb()
        #expect(w.trophies.isEmpty && w.save.trophies == nil)
    }

    @Test func litterIsCleanedOutOfTheWeb() {
        let w = Self.webbed()
        #expect(w.dropLitter())
        w.enter(.idle)
        w.cleanCheck = 0
        let ev = TestSupport.run(w, seconds: 40)
        #expect(ev.contains(.webCleaned))
        #expect(w.litter.allSatisfy { $0.falling })
        TestSupport.run(w, seconds: 10)
        #expect(w.litter.isEmpty)
    }

    @Test func tooMuchLitterMeansANewWeb() {
        let w = Self.webbed()
        w.cleanCheck = 10_000
        for _ in 0..<4 { w.dropLitter() }
        #expect(w.web == nil)
    }

    @Test func walkingLeavesFadingTrails() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false }
        TestSupport.run(w, seconds: 0.5)
        for _ in 0..<4 { w.enter(.walking); TestSupport.run(w, seconds: 4) }
        #expect(w.trail.count > 3)
        TestSupport.run(w, seconds: World.trailLife + 1)
        #expect(w.trail.isEmpty)
        for _ in 0..<3 { w.enter(.walking); TestSupport.run(w, seconds: 4) }
        #expect(!w.trail.isEmpty)
        w.mutateSave { $0.settings.showTrails = false }
        TestSupport.run(w, seconds: 0.1)
        #expect(w.trail.isEmpty)
    }

    @Test func trailsFadeAwayOnceBackHome() {
        let w = Self.webbed()
        for k in 0..<10 { w.trail.append(TrailPoint(p: Vec2(300 + Double(k) * 20, 400), t: w.simTime, joined: k > 0)) }
        w.body.teleport(to: w.web!.hub)
        w.enter(.resting)
        TestSupport.run(w, seconds: 2)
        #expect(w.trailFade < 0.7)
        #expect(w.trailFade > 0)
        TestSupport.run(w, seconds: 3)
        #expect(w.trail.isEmpty)
        #expect(w.trailFade == 1)
    }

    @Test func preyInTheWebIsFeltBeforeTheHunt() {
        let w = Self.webbed()
        w.body.teleport(to: w.web!.hub)
        w.enter(.idle)
        w.feelVibration(at: w.web!.hub + Vec2(50, 0))
        #expect(w.pluckTimer > 0)
        TestSupport.run(w, seconds: 1.2)
        #expect(w.pluckTimer <= 0)
    }

    @Test func courtshipRaisesAffinity() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false }
        TestSupport.run(w, seconds: 0.5)
        w.courtship(partner: w.body.position + Vec2(40, 0), partnerName: "Tessa")
        w.adjustAffinity(0.08)
        #expect(w.state == .idle && w.courtTimer > 0)
        #expect(w.companionAffinity > 0)
        TestSupport.run(w, seconds: 6)
        #expect(w.diaryToday.dances == ["Tessa"])
    }

    @Test func affectionAndBadDays() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false }
        TestSupport.run(w, seconds: 0.5)
        let before = w.affection
        w.emit(.petted); w.emit(.handFed(.gnat))
        #expect(w.affection > before)
        for _ in 0..<4 { w.emit(.poked) }
        #expect(w.isWary)
        #expect(w.pettingLiking == 0)
        #expect(w.diaryToday.badDay)
        #expect(w.makeBrainInput().wary)
        w.emit(.handFed(.gnat))
        #expect(!w.isWary)
    }

    @Test func learnsYourHoursAndWaitsForYou() {
        let w = TestSupport.world { s in
            s.settings.insectsEnabled = false
            var h = Array(repeating: 0.0, count: 24)
            for k in 9..<18 { h[k] = 3 * 3600 }
            s.hourly = h
            for d in 1...5 { s.calendar["2026-12-0\(d)"] = 3600 }
        }
        #expect(w.usualHours?.start == 9 && w.usualHours?.end == 18)
        w.habitTimer = 0
        let ev = TestSupport.run(w, seconds: 2, perFrame: { _ in Perception(cursor: Vec2(300, 300), userIdleSeconds: 1, hour: 9.2) })
        #expect(ev.contains(.waitedForYou))
        w.habitTimer = 0
        w.enter(.idle)
        TestSupport.run(w, seconds: 1, perFrame: { _ in Perception(cursor: Vec2(300, 300), userIdleSeconds: 1, hour: 17.8) })
        #expect(w.state == .sleeping)
    }

    @Test func dreamsNightmaresAndStretching() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false; s.spider.energy = 0.1 }
        TestSupport.run(w, seconds: 0.5)
        w.mutateSave { $0.bestiary[.moth] = { var e = BestiaryEntry(species: .moth); e.captures = 2; return e }() }
        w.enter(.sleeping)
        w.dreamTimer = 0
        w.emote = nil
        TestSupport.run(w, seconds: 0.2)
        #expect(w.emote?.kind == .dream)

        w.mutateSave { $0.waryUntil = Date().addingTimeInterval(600) }
        w.dreamTimer = 0
        w.emote = nil
        TestSupport.run(w, seconds: 0.2)
        #expect(w.emote?.kind == .nightmare)

        w.enter(.idle)
        #expect(w.stretchTimer > 0)
        TestSupport.run(w, seconds: 1.4)
        #expect(w.chelicerae > 0.3)                               // yawning
        TestSupport.run(w, seconds: 1.5)
        #expect(w.stretchTimer <= 0)
    }

    @Test func flatBatteryMakesItSleepyAndChargingWakesIt() {
        let w = TestSupport.world { s in s.settings.insectsEnabled = false; s.spider.energy = 1 }
        TestSupport.run(w, seconds: 0.5)
        w.enter(.idle)
        var low = Perception(cursor: Vec2(100, 100), hour: 14)
        low.battery = 0.08; low.charging = false
        let a = TestSupport.run(w, seconds: 1, perFrame: { _ in low })
        #expect(a.contains(.batteryLow))
        #expect(w.state == .sleeping)
        var plugged = low
        plugged.charging = true
        let b = TestSupport.run(w, seconds: 1, perFrame: { _ in plugged })
        #expect(b.contains(.batteryCharged))
        #expect(w.state != .sleeping)
    }

    // MARK: Shapes

    static let region = Rect(x: 0, y: 0, width: 1440, height: 875)

    static func onEdge(_ p: Vec2, _ r: Rect = region) -> Bool {
        min(abs(p.x - r.minX), abs(p.x - r.maxX), abs(p.y - r.minY), abs(p.y - r.maxY)) < 1.5
    }

    @Test func everyShapeIsAnchoredToTheScreenEdges() throws {
        let t = TestSupport.terrain
        let corner = Vec2(150, 720)
        for shape in [WebShape.triangle, .orb, .tangle] {
            for seed in 1...6 {
                let web = SpiderWeb(hub: corner, radius: 90, terrain: t, seed: UInt64(seed), style: WebStyle(shape: shape))
                while !web.isComplete { web.completeCurrentStep() }
                #expect(web.blueprint.layout == (shape == .tangle ? 5 : shape == .orb ? 2 : 3))
                let pinned = web.nodes.filter { $0.pinned }
                #expect(pinned.count >= 3)
                #expect(pinned.allSatisfy { Self.onEdge($0.home) }, "\(shape) seed \(seed)")
                #expect(web.nodes.allSatisfy { t.contains($0.home) || Self.onEdge($0.home) })
                // Every node hangs on silk that leads to a pinned point.
                var reached = Set(web.nodes.indices.filter { web.nodes[$0].pinned })
                var grew = true
                while grew {
                    grew = false
                    for th in web.threads where reached.contains(th.a) != reached.contains(th.b) {
                        reached.insert(th.a); reached.insert(th.b); grew = true
                    }
                }
                let used = Set(web.threads.flatMap { [$0.a, $0.b] })
                #expect(used.isSubset(of: reached), "\(shape) seed \(seed): floating silk")
                // Restored from its blueprint it is the same web.
                let bp = try JSONDecoder().decode(WebBlueprint.self, from: JSONEncoder().encode(web.blueprint))
                #expect(World.isCurrentLayout(bp, t))
                #expect(SpiderWeb(blueprint: bp).threads.count == web.threads.count)
            }
        }
    }

    @Test func ovalOrbsStayWithinTheRoundWeb() {
        let t = TestSupport.terrain
        let hub = Vec2(700, 700)
        let round = SpiderWeb(hub: hub, radius: 90, terrain: t, seed: 4, style: WebStyle(shape: .orb))
        let oval = SpiderWeb(hub: hub, radius: 90, terrain: t, seed: 4, style: WebStyle(shape: .orb, aspect: 1.18, tilt: 0))
        let rr = round.radialEnds.map { round.nodes[$0].home.distance(to: hub) }
        let ro = oval.radialEnds.map { oval.nodes[$0].home.distance(to: hub) }
        #expect(zip(rr, ro).allSatisfy { $0.1 <= $0.0 + 0.001 })
        #expect((ro.max()! - ro.min()!) > (rr.max()! - rr.min()!) + 10)
    }

    @Test func websBuiltByTheSpiderComeInSeveralShapes() {
        var seen = Set<WebShape>()
        for seed in 1...40 {
            let w = TestSupport.world(seed: UInt64(seed)) { s in s.settings.insectsEnabled = false }
            if let s = w.makeWebStyle().shape { seen.insert(s) }
        }
        #expect(seen == [.triangle, .orb, .tangle])
    }

    @Test func renderShapesAndDetails() throws {
        guard ProcessInfo.processInfo.environment["ARACNE_RENDER_DIR"] != nil else { return }
        let size = 1200, h = 560
        let ctx = CGContext(data: nil, width: size, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(srgbRed: 0.18, green: 0.24, blue: 0.32, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: size, height: h))
        // Four "screens" side by side: triangle, corner orb, tangle, oval orb along the top edge.
        let styles: [WebStyle] = [WebStyle(shape: .triangle), WebStyle(shape: .orb), WebStyle(shape: .tangle),
                                  WebStyle(shape: .orb, aspect: 1.18, tilt: 0)]
        for (i, st) in styles.enumerated() {
            let r = Rect(x: Double(i) * 300, y: 0, width: 296, height: Double(h))
            ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.25)); ctx.stroke(CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height))
            let t = Terrain(regions: [r])
            let hub = i == 3 ? Vec2(r.center.x, r.maxY - 130) : Vec2(r.minX + 110, r.maxY - 110)
            let web = SpiderWeb(hub: hub, radius: 80, terrain: t, seed: UInt64(20 + i), style: st)
            while !web.isComplete { web.completeCurrentStep() }
            WebRenderer.draw(web, opacity: 1, in: ctx)
            if i == 0 {
                DetailRenderer.drawTrophy(Trophy(species: .dragonfly, anchor: web.nodes[web.radialEnds[2]].home, webSeed: 1), in: ctx)
                for (k, kind) in [0, 1, 2].enumerated() {
                    ctx.saveGState(); ctx.translateBy(x: 60 + Double(k) * 30, y: 380); DetailRenderer.drawLitter(kind: kind, seed: 1.2, in: ctx); ctx.restoreGState()
                }
            }
        }
        var trail: [TrailPoint] = []
        for k in 0..<40 { trail.append(TrailPoint(p: Vec2(40 + Double(k) * 25, 60 + sin(Double(k) * 0.4) * 30), t: Double(k) * 6, joined: k > 0)) }
        for (k, p) in DetailRenderer.trailPaths(trail, now: 240, origin: .zero).enumerated() {
            ctx.addPath(p); ctx.setStrokeColor(CGColor(gray: 1, alpha: [0.42, 0.28, 0.15][k])); ctx.setLineWidth(0.5); ctx.strokePath()
        }
        for (k, kind) in [EmoteKind.dream, .nightmare].enumerated() {
            var e = Emote(kind: kind, duration: 3)
            e.age = 1
            e.dream = .dragonfly
            EmoteRenderer.draw(e, at: Vec2(500 + Double(k) * 80, 120), size: 26, pixel: 0, in: ctx)
        }
        RenderTests.writePNG(ctx.makeImage()!, "shapes-and-details.png")
    }
}
