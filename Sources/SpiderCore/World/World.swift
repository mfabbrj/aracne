import Foundation

/// The simulation: owns the persistent spider state (`save`), its body, web, insects and
/// behavior. Single-threaded by design: call everything from the main thread.
public final class World {
    public internal(set) var save: SaveData
    public let config: SimulationConfig
    public private(set) var terrain: Terrain
    public let body: Locomotion
    public internal(set) var web: SpiderWeb?
    public internal(set) var insects: [Insect] = []
    public internal(set) var exuviae: [Exuvia] = []
    public internal(set) var state: BehaviorState = .idle
    public internal(set) var stateTime = 0.0

    var rng: SeededRandom
    var spawner: InsectSpawner
    var pendingEvents: [WorldEvent] = []
    public internal(set) var simTime = 0.0

    // Drives.
    public internal(set) var fear = 0.0
    var boredom = 0.35

    // Perception state.
    var perception = Perception()
    var cursorPrev: Vec2?
    var cursorVel = Vec2.zero
    var cursorStill = 0.0
    var cursorPrey = 0.0
    var lastCursorMoveTime = -100.0
    var lastThreatTime = -100.0
    var lastCursorIgnoredTime = -100.0
    var insectSeen: [Int: Double] = [:]
    var insectIgnored: Set<Int> = []
    var investigateTarget: Vec2?

    // Decision state.
    var reevalTimer = 0.0
    var lastExit: [BehaviorState: Double] = [:]

    // Per-state working data.
    var target: Vec2?
    var targetInsect: Int?
    var carriedInsect: Int?
    public internal(set) var game: GameSession?
    var threat: Vec2?
    var seqPhase = 0
    var seqTimer = 0.0
    var seqDuration = 0.0
    var progressCheck = (pos: Vec2.zero, time: 0.0)
    var buildPathIndex = 0
    var buildApproaching = true
    var repairThread: Int?
    var hangLength = 0.0
    var groomMode = Posture.GroomMode.frontLegs
    var idleLook: Vec2?
    var petGlow = 0.0
    public internal(set) var anger = 0.0
    public internal(set) var emote: Emote?
    var lastMealTime = -1000.0
    var petAccumulator = 0.0
    var lastStrokeTime = -100.0
    var stillTime = 0.0
    var achievementTimer = 0.0
    var lastHungerLevel = 0
    var hungerEmoteTimer = 20.0
    var dozedForAway = false
    var greetPending = 0.0
    var companionSpot: Vec2?
    var companionTimer = 90.0
    var webCooldown = 0.0
    var secondsSinceGroom = 30.0
    var secondsSinceHang = 120.0
    var lastRareTime = -10_000.0
    var lastStepCount = 0
    var webCheckTimer = 0.0
    var previousWebHub: Vec2?
    // Egg sac, friendly visitors, break reminder, diary, several displays.
    var layingSpot: Vec2?
    var layingAttach: Vec2?
    var layingTimer = 0.0
    var layingWalk = 0.0
    var broodTimer = 60.0
    var broodWind = 1.0
    public internal(set) var spiderlings: [Spiderling] = []
    var visitor: VisitorState?
    var visitTimer = 2400.0
    var workStreak = 0.0
    var breakPhase = 0
    var breakTarget: Vec2?
    var breakTimer = 0.0
    var breakSnooze = 0.0
    var diaryActive = 0.0
    var diaryTimer = 60.0
    var lastTornDiary = -100.0
    var screenAway = 0.0
    // Behaviour details: larder, litter, trails, vibrations, courtship, bond, habits, sleep, battery.
    public internal(set) var litter: [WebLitter] = []
    var litterSerial = 0
    var litterTimer = 1800.0
    var cleanCheck = 15.0
    var cleaningId: Int?
    var cleanTimer = 0.0
    var cleanWalk = 0.0
    public internal(set) var trail: [TrailPoint] = []
    public internal(set) var trailRevision = 0
    /// 1 = trail fully visible; drops to 0 while the spider is back home, then the trail is wiped.
    public internal(set) var trailFade = 1.0
    var wrapNode: Int?
    var pluckTimer = 0.0
    var pluckAt: Vec2?
    var lastWebFeel = -100.0
    var courtTimer = 0.0
    var courtFace: Vec2?
    var sinceInteraction = 0.0
    var upsetTimes: [Double] = []
    var lastUserCut = -100.0
    var habitTimer = 5.0
    var lastHabitDay: String?
    var batteryLowState = false
    var dreamTimer = 40.0
    var twitchTimer = 0.0
    var stretchTimer = 0.0
    var yawn = 0.0
    var lastDropTime = -100.0
    /// First name of the user, written in silk now and then (local only).
    public var userFirstName: String?

    // Molting / growth visuals.
    public internal(set) var moltProgress = 0.0
    var teneral = 0.0
    var premolt = 0.0
    var targetScale: Double

    // Rendering helpers.
    public internal(set) var activeSilk: (from: Vec2, to: Vec2)?
    var palpPhase = 0.0
    var lookAngle = 0.0
    var lookAmount = 0.0
    var blink = 0.0
    var blinkTimer = 3.0
    var blinkT = 0.0
    var chelicerae = 0.0

    public init(save: SaveData, terrain: Terrain, config: SimulationConfig = .standard, seed: UInt64? = nil) {
        self.save = save
        self.config = config
        self.terrain = terrain
        var r = SeededRandom(seed: seed ?? UInt64.random(in: 1...UInt64.max))
        spawner = InsectSpawner(rng: &r, config: config)
        let start = save.lastPosition.flatMap { terrain.contains($0) ? $0 : nil } ?? terrain.randomPoint(margin: 120, using: &r)
        rng = r
        let scale = save.settings.spiderScale * save.spider.growth
        targetScale = scale
        body = Locomotion(position: start, heading: rng.range(-.pi, .pi), scale: scale, config: config, seed: save.spider.appearanceSeed)
        body.rig.legScale = World.legScale(style: save.settings.spiderStyle, look: save.settings.look)
        body.rig.reset(position: start, heading: body.heading, scale: scale)
        // Outdated layouts are dropped so the spider spins a current one.
        if let bp = save.web, World.isCurrentLayout(bp, terrain), terrain.contains(bp.hub) {
            web = SpiderWeb(blueprint: bp, config: config)
        }
        self.save.web = web?.blueprint
        restoreLarder()
    }

    /// Pre-1.3.0 webs hang in the void; 1.3.x round webs in a corner are now triangular corner webs.
    static func isCurrentLayout(_ bp: WebBlueprint, _ t: Terrain) -> Bool {
        switch bp.layout {
        case 3, 5: return true
        case 2:
            if bp.style?.shape == .orb { return true }
            var r = SeededRandom(seed: 1)
            return SpiderWeb.cornerFrame(hub: bp.hub, radius: bp.radius, terrain: t, rng: &r) == nil
        default: return false
        }
    }

    // MARK: Public read-outs

    public var spider: SpiderRecord { save.spider }
    public var settings: AppSettings { save.settings }
    public var personality: Personality { save.personality }
    public var level: Int { save.spider.level }
    public var scale: Double { body.scale }

    public var pose: SpiderPose {
        var p = SpiderPose(position: body.position + body.bodyRoll, heading: body.heading, hipHeight: body.hipHeight,
                   elevation: body.elevation, scale: body.scale, abdomenSwing: body.abdomenSwing,
                   legs: body.rig.poses, palpPhase: palpPhase, palpRaise: body.posture.alert * 0.6 + body.posture.frontRaise * 0.4,
                   chelicerae: chelicerae, breathing: simTime, teneral: teneral, premolt: premolt,
                   appearanceSeed: save.spider.appearanceSeed, moltCount: save.spider.moltCount,
                   isExuvia: false, eyesShine: state == .sleeping ? 0.4 : 1)
        p.style = save.settings.spiderStyle
        p.look = save.settings.look
        p.expression = expression
        p.lookAngle = lookAngle
        p.lookAmount = lookAmount
        p.blink = blink
        p.bounce = sin(simTime * 13) * min(body.speed / (90 * max(body.scale, 0.5)), 1)
        return p
    }

    var expression: SpiderExpression {
        switch state {
        case .sleeping, .molting: return .sleepy
        case .startled, .escaping, .held, .falling: return .scared
        case .hunting, .attacking, .chasingCursor: return .focused
        case .eating: return .happy
        default:
            if petGlow > 0.15 { return .happy }
            if anger > 0.45 { return .angry }
            if state == .resting { return .sleepy }
            return fear > 0.35 ? .scared : .neutral
        }
    }

    /// Gaze target: prey while hunting, otherwise the cursor when it is near.
    private func updateGaze(dt: Double) {
        var target: Vec2?
        if let idx = insectIndex(targetInsect) { target = insects[idx].position }
        else if let c = cursorPerceived, c.distance(to: body.position) < 600 * max(body.scale, 0.7) { target = c }
        var angle = 0.0, amount = 0.0
        if let t = target {
            angle = wrapAngle((t - body.position).angle - body.heading).clamped(-1.2, 1.2)
            amount = 1
        }
        lookAngle = damp(lookAngle, angle, rate: 10, dt: dt)
        lookAmount = damp(lookAmount, amount, rate: 6, dt: dt)
        // Blink every few seconds (more often when sleepy, never while scared).
        if blinkTimer <= 0 {
            blinkTimer = rng.range(2.2, 6) * (state == .resting ? 0.5 : 1)
            blinkT = 0.16
        }
        blinkTimer -= dt
        blinkT = max(0, blinkT - dt)
        blink = expression == .scared ? 0 : (blinkT > 0 ? sin(blinkT / 0.16 * .pi) : 0)
    }

    public var draglineAnchor: Vec2? { body.draglineAnchor }

    /// Activity level for adaptive frame rate.
    public var activity: ActivityLevel {
        if state == .held || state == .falling || body.isJumping || state == .hanging { return .high }
        if body.speed > 2 * body.scale || body.rig.anyStepping { return .high }
        // Insects and trembling silk look smooth at 30 fps; only the spider's own motion needs more.
        if insects.contains(where: { $0.phase == .flying || $0.phase == .leaving || $0.phase == .scripted }) { return .normal }
        if let w = web, !w.isAsleep || !w.debris.isEmpty { return .normal }
        if !exuviae.isEmpty && exuviae.contains(where: { $0.age > Exuvia.lifetime - 20 }) { return .normal }
        if !spiderlings.isEmpty { return .normal }
        switch state {
        case .sleeping: return insects.isEmpty ? .dormant : .calm
        case .resting: return .calm
        case .grooming, .watchingCursor, .eating, .molting, .attacking: return .normal
        default: return .calm
        }
    }

    // MARK: Configuration

    public func apply(settings: AppSettings) {
        let old = save.settings
        save.settings = settings
        targetScale = settings.spiderScale * save.spider.growth
        body.rig.legScale = World.legScale(style: settings.spiderStyle, look: settings.look)
        if old.spiderScale != settings.spiderScale || old.spiderStyle != settings.spiderStyle || old.look.legLength != settings.look.legLength {
            body.scale = targetScale
            body.rig.reset(position: body.position, heading: body.heading, scale: body.scale)
        }
        if !settings.insectsEnabled { insects.removeAll { $0.isCatchable && !$0.isStuck } }
    }

    public static func legScale(style: SpiderStyle, look: SpiderLook) -> Double { style == .realistic ? 1 : look.legLength }

    /// New set of displays. Nothing is destroyed: whatever was on a display that is no longer
    /// part of the terrain moves to the first remaining display, at the same place relative to
    /// the nearest corner (a web in the top-left corner stays in the top-left corner).
    public func setTerrain(_ t: Terrain) {
        let old = terrain
        terrain = t
        guard !t.regions.isEmpty else { return }

        if let w = web, !t.contains(w.hub) {
            let d = World.transfer(w.hub, from: old, to: t)
            var b = w.blueprint
            b.hub = b.hub + d
            b.anchors = b.anchors.map { t.clamp($0 + d) }
            web = SpiderWeb(blueprint: b, config: config)
            save.web = b
            // The spider travels with its web when it is on or near it.
            if body.position.distance(to: w.hub) < w.radius * 2.5 && !t.contains(body.position) {
                body.teleport(to: t.clamp(body.position + d))
            }
            for i in insects.indices where insects[i].isStuck { insects[i].position = insects[i].position + d }
        }
        if !t.contains(body.position) {
            body.teleport(to: t.clamp(body.position + World.transfer(body.position, from: old, to: t)))
        }
        for i in insects.indices where !t.contains(insects[i].position) {
            switch insects[i].phase {
            case .lure, .carried, .scripted: continue
            default: insects[i].position = t.clamp(insects[i].position + World.transfer(insects[i].position, from: old, to: t))
            }
        }
        for i in exuviae.indices where !t.contains(exuviae[i].pose.position) {
            let p = exuviae[i].pose.position
            exuviae[i].pose = exuviae[i].pose.translated(by: t.clamp(p + World.transfer(p, from: old, to: t)) - p)
        }
    }

    /// Offset that moves `p` from its display in `old` to the first display of `new`,
    /// keeping its distance from the nearest corner.
    static func transfer(_ p: Vec2, from old: Terrain, to new: Terrain) -> Vec2 {
        guard let dst = new.regions.first else { return .zero }
        let src = old.region(containing: p) ?? old.regions.min { $0.center.distance(to: p) < $1.center.distance(to: p) } ?? dst
        let x = p.x - src.minX < src.maxX - p.x ? dst.minX + (p.x - src.minX) : dst.maxX - (src.maxX - p.x)
        let y = p.y - src.minY < src.maxY - p.y ? dst.minY + (p.y - src.minY) : dst.maxY - (src.maxY - p.y)
        return Vec2(x, y) - p
    }

    public func rename(_ name: String) {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(32))
        guard trimmed != save.spider.name else { return }
        save.spider.name = trimmed
        save.appendHistory(HistoryEvent(date: Date(), kind: .renamed, detail: tr("Nuovo nome: ", "New name: ") + trimmed), cap: config.maxHistoryEvents)
    }

    public func mutateSave(_ f: (inout SaveData) -> Void) { f(&save) }

    // MARK: Main update

    /// Advances the simulation. Call only while the spider is visible and not paused.
    @discardableResult
    public func update(dt rawDt: Double, perception p: Perception) -> [WorldEvent] {
        let dt = min(max(rawDt, 0), 1.0 / 15)
        guard dt > 0 else { return [] }
        simTime += dt
        perception = p
        stateTime += dt

        updateCursor(dt: dt)
        updateNeeds(dt: dt, isNight: p.isNight)
        handleWindowChanges()
        updateInsects(dt: dt, isNight: p.isNight)
        updateGame(dt: dt)
        updateFocus()
        updateAchievements(dt: dt)
        updateCare(dt: dt)
        updateBrood(dt: dt)
        updateVisitor(dt: dt)
        updateBreak(dt: dt)
        updateScreens(dt: dt)
        updateDiary(dt: dt)
        updateLitter(dt: dt)
        syncLarder()
        updateTrail(dt: dt)
        updateWebFeel()
        updateBond(dt: dt)
        updateHabits(dt: dt)
        updateBattery()
        updateSleep(dt: dt)
        if simTime - lastDropTime < 12 && body.isGrounded { afterLanding() }

        reevalTimer -= dt
        if reevalTimer <= 0 {
            reevalTimer = config.reevaluateInterval
            considerSwitch()
        }
        var command = routed(runState(dt: dt))
        if twitchTimer > 0 { command.posture.alert = max(command.posture.alert, 0.7 * abs(sin(simTime * 30))) }

        let speedMul = save.settings.movementSpeed * hungerSpeedFactor
        if hungerLevel == 2 { command.posture.crouch = max(command.posture.crouch, 0.3) }   // droopy when starving
        body.scale = damp(body.scale, targetScale, rate: 0.05, dt: dt)
        if body.update(dt: dt, command: command, terrain: terrain, speedMultiplier: speedMul) {
            emit(.landedJump)
        }
        if body.rig.stepCounter - lastStepCount >= 4 {
            lastStepCount = body.rig.stepCounter
            emit(.footstep)
        }

        updateWeb(dt: dt)
        updateAnimationChannels(dt: dt)
        updateGaze(dt: dt)
        updateExuviae(dt: dt)

        save.lastPosition = body.position
        let events = pendingEvents
        pendingEvents.removeAll(keepingCapacity: true)
        return events
    }

    func emit(_ e: WorldEvent) {
        pendingEvents.append(e)
        react(to: e)
        recordDiary(e)
        bondReact(e)
        if e == .dropped { lastDropTime = simTime }
    }

    // MARK: Needs, time and progression

    private func updateNeeds(dt: Double, isNight: Bool) {
        var s = save.spider
        s.activeSeconds += dt
        s.hunger = (s.hunger + config.hungerPerSecond * dt).clamped01
        switch state {
        case .sleeping: s.energy += config.energyRegenSleeping * dt
        case .resting: s.energy += config.energyRegenResting * dt
        case .escaping, .chasingCursor, .attacking: s.energy -= config.energyDrainRunning * dt
        case .walking, .exploring, .hunting, .buildingWeb, .climbingWeb: s.energy -= config.energyDrainWalking * dt
        case .molting: s.energy -= config.energyDrainWalking * 2 * dt
        default: s.energy -= config.energyDrainIdle * dt
        }
        s.energy = s.energy.clamped01
        save.spider = s

        fear = max(0, fear - config.fearDecayPerSecond * dt * (state == .escaping ? 0.5 : 1))
        switch state {
        case .idle, .resting, .grooming, .walking: boredom = min(1, boredom + dt / 150)
        case .sleeping: boredom = max(0.1, boredom - dt / 600)
        case .exploring, .hunting, .chasingCursor, .watchingCursor, .buildingWeb: boredom = max(0, boredom - dt / 90)
        default: break
        }
        secondsSinceGroom += dt
        if state != .hanging { secondsSinceHang += dt }
        webCooldown = max(0, webCooldown - dt)

        save.stats.addTime(state, dt, isNight: isNight)
        let key = DayKey.key(for: perception.date)
        save.calendar[key, default: 0] += dt
        addXP(Progression.xpPerActiveMinute / 60 * dt)
    }

    func addXP(_ amount: Double) {
        let before = save.spider.level
        save.spider.totalXP += amount
        let after = save.spider.level
        guard after > before else { return }
        for l in (before + 1)...after {
            emit(.levelUp(l))
            save.appendHistory(HistoryEvent(date: perception.date, kind: .levelUp, detail: tr("Raggiunto il livello \(l)", "Reached level \(l)")), cap: config.maxHistoryEvents)
        }
        if Progression.isMoltDue(level: after, moltCount: save.spider.moltCount) {
            save.spider.pendingMolt = true
        }
    }

    // MARK: Cursor perception

    private func updateCursor(dt: Double) {
        guard let c = perception.cursor else { cursorPrev = nil; return }
        if let prev = cursorPrev {
            let v = (c - prev) / dt
            let oldDir = cursorVel
            cursorVel = cursorVel.lerp(to: v, min(1, dt * 14))
            let speed = cursorVel.length
            if speed < 6 { cursorStill += dt } else { cursorStill = 0; lastCursorMoveTime = simTime }
            // Prey-like = moderate speed with frequent direction changes, or slow creeping.
            let turn = (oldDir.length > 10 && v.length > 10) ? abs(wrapAngle(v.angle - oldDir.angle)) : 0
            var instant = 0.0
            if speed > 15 && speed < 520 { instant = 0.55 + min(turn * 2, 0.45) }
            if speed > 900 { instant = 0 }
            cursorPrey = damp(cursorPrey, instant, rate: 1.2, dt: dt)
            // Rubbing the cursor over the body is petting (read from the cursor, not from window events).
            let d = c.distance(to: prev)
            if d > 0.5, d / dt < 1800, !isFocusing, bodyContains(c, tolerance: 8) {
                lastStrokeTime = simTime
                pet(amount: min(d, 40))
            }
        }
        if simTime - lastStrokeTime > 2.5 { petAccumulator = 0 }
        cursorPrev = c

        guard save.settings.cursorInteractionEnabled, !isFocusing, game?.hidden != true else { return }
        detectCursorThreat(cursor: c)
        // Ignored cursor: it passes close by but the spider keeps doing something else.
        let d = c.distance(to: body.position)
        if d < 220 * body.scale && cursorVel.length > 30 && simTime - lastCursorIgnoredTime > 25 &&
            ![.watchingCursor, .chasingCursor, .startled, .escaping, .held, .falling].contains(state) && stateTime > 5 {
            lastCursorIgnoredTime = simTime
            save.stats.cursorIgnored += 1
        }
    }

    private func detectCursorThreat(cursor c: Vec2) {
        let toSpider = body.position - c
        let dist = toSpider.length
        let sens = save.settings.cursorSensitivity
        let radius = config.cursorThreatRadius * max(body.scale, 0.7) * (0.6 + sens)
        guard dist < radius, simTime - lastThreatTime > 2.5 else { return }
        // A cursor already stroking the spider is not an incoming threat.
        guard simTime - lastStrokeTime > 1.2, !bodyContains(c, tolerance: 10) else { return }
        let approach = cursorVel.dot(toSpider.normalized)
        var threshold = config.cursorThreatSpeed * (1.5 - sens)
        if state == .chasingCursor || state == .hunting { threshold *= 1 + personality.aggression }
        if state == .sleeping { threshold *= 0.7 }
        guard approach > threshold else { return }
        lastThreatTime = simTime
        save.stats.cursorFlees += 1
        startle(source: c, strength: 0.35 + 0.4 * personality.shyness + 0.2 * sens)
    }

    var cursorPerceived: Vec2? {
        guard save.settings.cursorInteractionEnabled, let c = perception.cursor else { return nil }
        return c
    }

    // MARK: Startle / fear

    func startle(source: Vec2, strength: Double) {
        fear = min(1, fear + strength)
        guard state.tier < 3, state != .molting else { return }
        let threshold = 0.3 - (personality.shyness - 0.5) * 0.25
        guard fear > threshold else { return }
        threat = source
        save.stats.timesStartled += 1
        emit(.startled)
        if body.isGrounded == false && state != .hanging { return }
        if state == .hanging { body.land() }
        enter(.startled)
    }

    private func handleWindowChanges() {
        guard save.settings.sensesWindows, !perception.windowChanges.isEmpty else { return }
        for change in perception.windowChanges {
            let r = change.rect
            let d = r.distance(to: body.position)
            let range = 170 * max(body.scale, 0.7)
            guard d < range else { continue }
            let proximity = 1 - d / range
            let curious = personality.curiosity > 0.55 && fear < 0.25
            if curious && proximity < 0.6 {
                investigateTarget = terrain.clamp(r.clamp(body.position))
                boredom = min(1, boredom + 0.4)
                save.stats.windowInvestigations += 1
            } else {
                save.stats.windowStartles += 1
                startle(source: r.center, strength: 0.25 * (0.6 + personality.shyness) * (0.4 + proximity))
            }
        }
    }

    // MARK: Insects

    private func updateInsects(dt: Double, isNight: Bool) {
        if save.settings.insectsEnabled, !isFocusing,
           let ins = spawner.update(dt: dt, frequency: save.settings.insectFrequency * Season.of(perception.date).insectActivity,
                                    currentCount: insects.filter { !$0.stored && !$0.species.isFriend }.count, isNight: isNight, date: perception.date, hour: perception.hour, terrain: terrain, config: config, rng: &rng) {
            insects.append(ins)
            registerAppearance(of: ins)
        }

        let light = perception.cursor
        for i in insects.indices {
            let prev = insects[i].position
            insects[i].update(dt: dt, terrain: terrain, lightSource: light, spider: body.position, rng: &rng)
            // Web capture.
            if insects[i].phase == .flying, let w = web,
               let node = w.captureCheck(from: prev, to: insects[i].position),
               rng.chance(insects[i].species.webStickiness) {
                insects[i].phase = .stuck(node: node)
                insects[i].velocity = .zero
                w.pluck(at: insects[i].position, strength: 2.5, radius: w.radius * 0.8)
                emit(.insectStuckInWeb(insects[i].species))
                feelVibration(at: insects[i].position)
            }
            if case .stuck(let node) = insects[i].phase, let w = web {
                insects[i].position = w.nodes[node].p
                if rng.chance(dt * 1.5) { w.pluck(at: insects[i].position, strength: 0.8 * insects[i].struggle, radius: 40) }
                // Large insects can tear free if left alone long enough.
                if !insects[i].stored && insects[i].age > insects[i].lifetime + 40 && rng.chance(dt * 0.02 * insects[i].species.size / 10) && targetInsect != insects[i].id {
                    w.cut(from: insects[i].position + Vec2(-6, -6), to: insects[i].position + Vec2(6, 6))
                    insects[i].phase = .leaving
                    emit(.insectEscaped(insects[i].species))
                }
            } else if case .stuck = insects[i].phase {
                insects[i].phase = .leaving   // web vanished
                insects[i].stored = false
            }

            // Ignored insects (personality evidence).
            if insects[i].phase == .flying, targetInsect != insects[i].id,
               insects[i].position.distance(to: body.position) < 400 * max(body.scale, 0.7) {
                insectSeen[insects[i].id, default: 0] += dt
                if insectSeen[insects[i].id]! > 15, !insectIgnored.contains(insects[i].id) {
                    insectIgnored.insert(insects[i].id)
                    save.stats.insectsIgnored += 1
                }
            }
        }
        insects.removeAll { ins in
            let gone = ins.hasLeft || (ins.phase == .leaving && !terrain.bounds.insetBy(-80).contains(ins.position))
            if gone { insectSeen[ins.id] = nil; insectIgnored.remove(ins.id) }
            return gone
        }
    }

    func insectIndex(_ id: Int?) -> Int? {
        guard let id else { return nil }
        return insects.firstIndex { $0.id == id }
    }

    func consume(insectAt idx: Int) {
        let ins = insects[idx]
        insects.remove(at: idx)
        if ins.stored { takeFromLarder(ins.species) }
        hangTrophy(for: ins.species)
        var s = save.spider
        s.hunger = max(0, s.hunger - ins.species.nutrition)
        s.insectsEaten += 1
        save.spider = s
        var e = save.entry(for: ins.species)
        let first = e.captures == 0
        e.captures += 1
        if e.firstCapture == nil { e.firstCapture = perception.date }
        save.bestiary[ins.species] = e
        emit(.insectEaten(ins.species))
        save.appendHistory(HistoryEvent(date: perception.date, kind: first ? .newSpecies : .capture,
                                        detail: (first ? tr("Prima cattura", "First catch") : tr("Catturato", "Caught")) + ": " + ins.species.displayName),
                           cap: config.maxHistoryEvents)
        if first { emit(.newSpecies(ins.species)) }
        addXP(ins.species.experience)
        gameScoredMeal(ins.species)
    }

    // MARK: Web upkeep

    private func updateWeb(dt: Double) {
        guard let w = web else { activeSilk = nil; return }
        let wind = Vec2(sin(simTime * 0.3) * 4, 0) * (rng.chance(dt * 0.05) ? 1 : 0)
        if wind.lengthSquared > 0 { w.wake() }
        // The spider's weight shakes the silk while it walks on it.
        if body.speed > 5, body.position.distance(to: w.hub) < w.radius, rng.chance(dt * 4) {
            w.pluck(at: body.position, strength: 0.35, radius: 25)
        }
        w.step(dt: dt, wind: wind)
        webCheckTimer -= dt
        if webCheckTimer <= 0 {
            webCheckTimer = 2
            save.web = w.blueprint
            w.setDew(World.dewAmount(hour: perception.hour, season: Season.of(perception.date)))
            // A web reduced to tatters is abandoned.
            if w.isComplete && w.integrity < 0.3 && state != .buildingWeb {
                abandonWeb()
            } else if shouldRecycleWeb(w) {
                // Orb weavers eat their old web and spin a fresh one, often somewhere else.
                abandonWeb(detail: tr("Ha mangiato la vecchia ragnatela per riciclarne la seta", "Ate its old web to recycle the silk"))
            }
        }
    }

    /// A web lasts a few hours (2–6, fixed per web), then is recycled when the spider is calm.
    func shouldRecycleWeb(_ w: SpiderWeb) -> Bool {
        guard w.isComplete, game == nil, carriedInsect == nil, !insects.contains(where: { $0.isStuck }),
              [.idle, .resting, .grooming, .walking, .exploring].contains(state) else { return false }
        let lifespan = 3600 * (2 + Double(w.blueprint0.seed % 1000) / 1000 * 4)
        return perception.date.timeIntervalSince(w.createdAt) > lifespan
    }

    /// Dew forms before dawn and evaporates mid-morning; little in summer, none on winter frost days.
    static func dewAmount(hour h: Double, season: Season) -> Double {
        let base: Double
        switch h {
        case 4.5..<6.5: base = (h - 4.5) / 2
        case 6.5..<8.5: base = 1
        case 8.5..<10.5: base = 1 - (h - 8.5) / 2
        default: base = 0
        }
        let k: Double = season == .summer ? 0.6 : season == .winter ? 0.4 : 1
        return base * k
    }

    func abandonWeb(detail: String? = nil) {
        previousWebHub = web?.hub
        web = nil
        save.web = nil
        webCooldown = 90
        activeSilk = nil
        emit(.webAbandoned)
        save.appendHistory(HistoryEvent(date: perception.date, kind: .webDestroyed, detail: detail ?? tr("Ragnatela abbandonata", "Web abandoned")), cap: config.maxHistoryEvents)
        insects.removeAll { $0.stored }
        save.larder = nil
        save.trophies = nil
        for i in insects.indices where insects[i].isStuck { insects[i].phase = .leaving }
    }

    // MARK: Animation channels

    private func updateAnimationChannels(dt: Double) {
        let palpRate: Double
        switch state {
        case .watchingCursor, .hunting, .chasingCursor: palpRate = 7
        case .sleeping, .molting: palpRate = 0.3
        case .eating: palpRate = 4
        default: palpRate = 2 + save.settings.randomAnimationFrequency * 2
        }
        palpPhase += dt * palpRate
        let chelTarget = yawn > 0 ? 1 : state == .eating ? 0.5 + 0.5 * sin(simTime * 6) : (state == .attacking ? 1 : 0)
        chelicerae = damp(chelicerae, chelTarget, rate: 10, dt: dt)
        teneral = max(0, teneral - dt / 150)
        petGlow = max(0, petGlow - dt / 3)
        updateEmotions(dt: dt)
        if state != .molting { premolt = damp(premolt, save.spider.pendingMolt ? 0.35 : 0, rate: 0.2, dt: dt) }
    }

    private func updateExuviae(dt: Double) {
        guard !exuviae.isEmpty else { return }
        for i in exuviae.indices { exuviae[i].age += dt }
        exuviae.removeAll { $0.age > Exuvia.lifetime }
    }

    // MARK: Session bookkeeping

    public func markSessionEnd(at date: Date = Date()) {
        save.lastSessionEnd = date
        save.lastSavedAt = date
        save.web = web?.blueprint
        save.lastPosition = body.position
    }

    /// Applies the effect of time spent with the app closed. No XP, no age, no growth:
    /// hunger drifts up a little (capped) and the spider rests.
    public static func applyOfflineTime(to save: inout SaveData, now: Date, config: SimulationConfig = .standard) {
        let end = save.lastSessionEnd ?? save.lastSavedAt
        let hours = max(0, now.timeIntervalSince(end) / 3600)
        guard hours > 0.01 else { return }
        let hungerRise = min(config.offlineHungerCap, hours * config.offlineHungerPerHour)
        save.spider.hunger = min(1, save.spider.hunger + hungerRise)
        save.spider.energy = min(1, save.spider.energy + hours * config.offlineEnergyRestorePerHour)
    }
}
