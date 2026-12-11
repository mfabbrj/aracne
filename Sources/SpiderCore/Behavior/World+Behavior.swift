import Foundation

/// State machine execution: entry actions, per-frame behavior and exit conditions.
extension World {

    // MARK: Selection

    func makeBrainInput() -> BrainInput {
        var i = BrainInput()
        let s = save.spider
        i.hunger = s.hunger
        i.energy = s.energy
        i.fear = fear
        i.boredom = boredom
        i.personality = personality
        i.isNight = perception.isNight
        i.circadianSleepiness = BehaviorSelector.circadianSleepiness(hour: perception.hour, nocturnality: personality.nocturnality)
        i.userIdleSeconds = perception.userIdleSeconds
        i.scale = body.scale
        i.randomAnimationFrequency = save.settings.smoothAnimations ? save.settings.randomAnimationFrequency : save.settings.randomAnimationFrequency * 0.4
        i.secondsSinceGroom = secondsSinceGroom
        i.secondsSinceHang = secondsSinceHang
        i.pendingMolt = s.pendingMolt
        i.affection = affection
        i.wary = isWary
        if batteryIsLow { i.energy = min(i.energy, 0.12) }

        if let c = cursorPerceived {
            i.cursorEnabled = true
            i.cursorDistance = c.distance(to: body.position)
            i.cursorSpeed = cursorVel.length
            i.cursorPreyLikeness = cursorPrey
            i.cursorRecentlyMoved = simTime - lastCursorMoveTime < 4
        } else {
            i.cursorEnabled = false
        }

        let catchable = insects.filter { $0.isCatchable && wantsPrey($0) }
        i.insectsVisible = catchable.count
        i.playBoost = game == nil ? 0 : 0.9
        i.insectStuckInWeb = catchable.contains { $0.isStuck }
        i.nearestInsectDistance = catchable.map { $0.position.distance(to: body.position) }.min() ?? .infinity

        i.webAllowed = save.settings.webBuildingEnabled
        i.hasWeb = web != nil
        i.webComplete = web?.isComplete ?? false
        i.webDamage = web?.damage ?? 0
        i.webRebuildCooldownOver = webCooldown <= 0
        i.distanceToHub = web.map { $0.hub.distance(to: body.position) } ?? .infinity
        return i
    }

    func cooldownExcluded() -> Set<BehaviorState> {
        var out = Set<BehaviorState>()
        let cooldowns: [BehaviorState: Double] = [.chasingCursor: 25, .watchingCursor: 6, .walking: 3, .exploring: 6,
                                                  .grooming: 20, .climbingWeb: 20, .hunting: 2]
        for (s, cd) in cooldowns {
            if let t = lastExit[s], simTime - t < cd { out.insert(s) }
        }
        out.insert(state)   // current state is compared separately
        return out
    }

    func minDuration(_ s: BehaviorState) -> Double {
        switch s {
        case .idle: return 1.5
        case .walking, .exploring: return 3
        case .watchingCursor, .chasingCursor: return 2
        case .resting: return 12
        case .sleeping: return 45
        case .grooming: return 2.5
        case .buildingWeb: return 4
        default: return 0.5
        }
    }

    func considerSwitch() {
        guard !state.isCommitted, state != .escaping, layingSpot == nil, breakPhase != 1, cleaningId == nil,
              courtTimer <= 0, stretchTimer <= 0 else { return }
        let input = makeBrainInput()
        let (best, bestScore) = BehaviorSelector.best(input, excluding: cooldownExcluded())
        let current = BehaviorSelector.score(state, input) ?? -1
        let urgent = best == .molting || (best == .hunting && input.insectStuckInWeb && state != .buildingWeb)
        if stateTime < minDuration(state) && !urgent { return }
        if best != state && bestScore > current + config.switchHysteresis {
            enter(best)
        }
    }

    /// Ends the current state and immediately picks the next one.
    func finish() {
        let input = makeBrainInput()
        var excluded = cooldownExcluded()
        excluded.insert(state)
        lastExit[state] = simTime
        let (best, _) = BehaviorSelector.best(input, excluding: excluded)
        enter(best)
    }

    // MARK: Entry

    func enter(_ next: BehaviorState) {
        let prev = state
        if prev != next { lastExit[prev] = simTime }
        exit(prev, to: next)
        if next != .resting { companionSpot = nil }
        if prev == .sleeping && next != .sleeping && ![.startled, .held, .falling, .escaping].contains(next) { beginStretch() }
        state = next
        stateTime = 0
        seqPhase = 0
        seqTimer = 0
        target = nil
        progressCheck = (body.position, simTime)
        if prev != next { emit(.stateChanged(from: prev, to: next)) }

        switch next {
        case .idle:
            seqDuration = rng.range(2.5, 7)
        case .walking:
            target = randomNearby(minDist: 80, maxDist: 260)
        case .exploring:
            save.stats.explorations += 1
            if let t = investigateTarget { target = t; investigateTarget = nil }
            else { target = randomNearby(minDist: 250, maxDist: 700 + personality.curiosity * 500) }
        case .watchingCursor:
            seqDuration = rng.range(6, 16)
        case .chasingCursor:
            save.stats.cursorApproaches += 1
            seqDuration = rng.range(8, 14)
        case .hunting:
            targetInsect = pickPrey()
            if targetInsect != nil { save.stats.huntsStarted += 1 }
        case .resting, .sleeping:
            if next == .resting, let c = companionSpot { target = c }
            else if let w = web, w.isComplete, w.hub.distance(to: body.position) < 900 { target = w.hub }
            else { target = quietSpot() }
            seqDuration = next == .sleeping ? rng.range(90, 300) : rng.range(25, 90)
        case .buildingWeb:
            prepareBuilding()
        case .climbingWeb:
            target = web?.hub
        case .hanging:
            if body.isGrounded { body.beginHanging(anchor: body.position + Vec2(0, 1)) }
            hangLength = rng.range(45, 130) * body.scale
            seqDuration = rng.range(5, 14)
            secondsSinceHang = 0
            seqPhase = body.draglineAnchor.map { $0.distance(to: body.position) > 20 } == true ? 1 : 0
        case .grooming:
            let modes: [Posture.GroomMode] = [.frontLegs, .frontLegs, .palps, .rearLegs]
            groomMode = modes[Int(rng.unit() * Double(modes.count)) % modes.count]
            seqDuration = rng.range(2.5, 6)
            secondsSinceGroom = 0
        case .startled:
            seqDuration = rng.range(0.45, 0.8)
        case .escaping:
            target = hideSpot(from: threat ?? body.position)
        case .molting:
            moltProgress = 0
            emit(.moltStarted)
        case .attacking, .eating, .held, .falling:
            break
        }
    }

    private func exit(_ s: BehaviorState, to next: BehaviorState) {
        switch s {
        case .buildingWeb:
            activeSilk = nil
        case .hanging where next != .held && next != .falling:
            if !body.isGrounded { body.land() }
        case .hunting where next != .attacking:
            targetInsect = nil
        case .attacking where next != .eating:
            if let idx = insectIndex(targetInsect), insects[idx].phase == .grabbed || insects[idx].phase == .wrapped {
                if insects[idx].stored, let node = wrapNode, web?.nodes.indices.contains(node) == true {
                    insects[idx].phase = .stuck(node: node)   // larder prey stays in the web
                } else {
                    insects[idx].phase = .leaving   // dropped the prey
                }
            }
            targetInsect = nil
        case .eating where next != .eating:
            if let idx = insectIndex(targetInsect) { insects.remove(at: idx) }
            targetInsect = nil
        default:
            break
        }
    }

    // MARK: Per-frame execution

    func runState(dt: Double) -> MotorCommand {
        let walk = config.walkSpeed
        let run = config.runSpeed
        seqTimer += dt
        if let cmd = broodCommand(dt: dt) { return cmd }
        if let cmd = cleanCommand(dt: dt) { return cmd }
        if let cmd = courtCommand(dt: dt) { return cmd }
        if let cmd = pluckCommand(dt: dt) { return cmd }
        if let cmd = stretchCommand(dt: dt) { return cmd }
        if let cmd = breakCommand(dt: dt) { return cmd }
        if let g = game, g.kind == .hide, g.hidden, let spot = g.hideSpot, state != .held, state != .falling {
            return hidingCommand(g, spot: spot)
        }
        if let g = game, g.kind == .fishing, state == .hanging, g.fishAnchor != nil {
            var cmd = MotorCommand.stop
            cmd.posture.airborne = 1
            cmd.posture.frontRaise = 0.6                 // front legs out, ready to grab
            return cmd
        }

        switch state {
        case .idle:
            var cmd = MotorCommand.stop
            // Occasional small reorientation, more frequent with the "random animations" setting.
            if idleLook == nil || rng.chance(dt * (0.08 + save.settings.randomAnimationFrequency * 0.3)) {
                idleLook = body.position + Vec2.fromAngle(body.heading + rng.range(-0.9, 0.9), length: 50)
            }
            cmd.faceTarget = idleLook
            cmd.posture.alert = fear * 0.8
            cmd.posture.crouch = petGlow * 0.35
            if seqTimer > seqDuration { finish() }
            return cmd

        case .walking, .exploring:
            guard let t = target else { finish(); return .stop }
            if body.position.distance(to: t) < 8 * body.scale || stalled(dt) {
                if state == .exploring { boredom = max(0, boredom - 0.45) }
                finish()
                return .stop
            }
            return MotorCommand(moveTarget: t, speed: state == .exploring ? walk * (0.9 + personality.activity * 0.4) : walk * 0.75)

        case .watchingCursor:
            guard let c = cursorPerceived else { finish(); return .stop }
            var cmd = MotorCommand(faceTarget: c)
            cmd.posture.alert = 0.6
            cmd.posture.frontRaise = 0.25 + personality.curiosity * 0.4
            let d = c.distance(to: body.position)
            if cursorVel.length < 140 && d > 95 * body.scale && personality.cursorInterest + personality.curiosity > 0.95 {
                cmd.moveTarget = c - (c - body.position).normalized * 75 * body.scale
                cmd.speed = walk * 0.45
                cmd.posture.frontRaise *= 0.5
            }
            if seqTimer > seqDuration || (cursorStill > 7) || d > 520 * max(body.scale, 0.7) { finish() }
            return cmd

        case .chasingCursor:
            guard let c = cursorPerceived else { finish(); return .stop }
            let d = c.distance(to: body.position)
            switch seqPhase {
            case 0:
                if cursorVel.length > 1000 || seqTimer > seqDuration { finish(); return .stop }
                if d < 105 * body.scale && cursorVel.length < 260 { seqPhase = 1; seqTimer = 0 }
                let speed = walk * (1.2 + personality.aggression * 1.3)
                return MotorCommand(moveTarget: c, speed: speed, faceTarget: c, arriveRadius: 60 * body.scale)
            case 1:
                // Crouch, wiggle, then pounce.
                var cmd = MotorCommand(faceTarget: c)
                cmd.posture.crouch = 1
                if seqTimer > 0.4 + (1 - personality.aggression) * 0.4 {
                    let landing = c - (c - body.position).normalized * 8 * body.scale
                    body.beginJump(to: landing, terrain: terrain)
                    save.stats.cursorPounces += 1
                    seqPhase = 2; seqTimer = 0
                    if save.stats.cursorPounces == 1 || rng.chance(0.08) { rare(tr("Balzo sul cursore", "Pounce on the cursor")) }
                }
                return cmd
            default:
                if body.isGrounded && seqTimer > 0.6 {
                    boredom = max(0, boredom - 0.3)
                    finish()
                }
                var cmd = MotorCommand(faceTarget: c)
                cmd.posture.frontRaise = 0.6
                return cmd
            }

        case .hunting:
            return runHunting(dt: dt)

        case .attacking:
            return runAttacking(dt: dt)

        case .eating:
            guard let idx = insectIndex(targetInsect) else { finish(); return .stop }
            insects[idx].phase = .wrapped
            insects[idx].position = mouthPosition()
            insects[idx].heading = body.heading + .pi
            insects[idx].wrap = max(insects[idx].wrap, 0.35)
            insects[idx].eaten = min(1, seqTimer / max(seqDuration, 0.1))
            var cmd = MotorCommand.stop
            cmd.posture.crouch = 0.3
            cmd.posture.groom = .palps
            if seqTimer > seqDuration {
                consume(insectAt: idx)
                targetInsect = nil
                finish()
            }
            return cmd

        case .resting, .sleeping:
            var cmd = MotorCommand.stop
            if let t = target, body.position.distance(to: t) > 6 * body.scale, seqPhase == 0 {
                if stalled(dt) { seqPhase = 1; return .stop }
                return MotorCommand(moveTarget: t, speed: walk * 0.7)
            }
            seqPhase = 1
            if let w = web, w.hub.distance(to: body.position) < 15 * body.scale {
                cmd.faceTarget = body.position + Vec2(0, -50)   // head down at the hub
            }
            if companionSpot != nil { cmd.faceTarget = body.position + Vec2(0, -50) }   // looking down at the window
            cmd.posture.tuck = state == .sleeping ? 0.6 : 0.25
            cmd.posture.crouch = state == .sleeping ? 0.4 : 0.15
            let rested = save.spider.energy > 0.97
            if state == .resting && ((rested && companionSpot == nil) || seqTimer > seqDuration) { finish() }
            if state == .sleeping && rested && seqTimer > seqDuration { finish() }
            return cmd

        case .buildingWeb:
            return runBuilding(dt: dt)

        case .climbingWeb:
            guard let w = web, w.isComplete else { finish(); return .stop }
            if body.position.distance(to: w.hub) < 6 * body.scale || stalled(dt) {
                enter(.resting)
                return .stop
            }
            return MotorCommand(moveTarget: w.hub, speed: walk * 0.85)

        case .hanging:
            return runHanging(dt: dt)

        case .grooming:
            var cmd = MotorCommand.stop
            cmd.posture.groom = groomMode
            cmd.posture.crouch = 0.2
            if seqTimer > seqDuration { finish() }
            return cmd

        case .startled:
            let away = (body.position - (threat ?? body.position + body.forward)).normalized
            var cmd = MotorCommand(moveTarget: body.position + away * 30 * body.scale, speed: run * 1.2,
                                   faceTarget: threat)
            cmd.posture.frontRaise = 1
            cmd.posture.alert = 1
            if seqTimer > seqDuration {
                if fear > 0.4 { enter(.escaping) } else { finish() }
            }
            return cmd

        case .escaping:
            guard let t = target else { finish(); return .stop }
            if seqPhase == 0 {
                if body.position.distance(to: t) < 10 * body.scale || stalled(dt) { seqPhase = 1; seqTimer = 0 }
                return MotorCommand(moveTarget: t, speed: run * (1 + fear * 0.5))
            }
            // Hiding: pressed flat and motionless until the fear passes.
            var cmd = MotorCommand.stop
            cmd.posture.crouch = 0.85
            cmd.posture.tuck = 0.3
            if fear < 0.12 && seqTimer > 3 { finish() }
            return cmd

        case .molting:
            return runMolting(dt: dt)

        case .held:
            var cmd = MotorCommand.stop
            cmd.posture.airborne = 1
            return cmd

        case .falling:
            var cmd = MotorCommand.stop
            cmd.posture.airborne = 1
            if body.speed < 30 { seqTimer += 0 } else { seqDuration = seqTimer }
            if (body.speed < 30 && seqTimer - seqDuration > 0.5) || seqTimer > 5 {
                enter(.hanging)
            }
            return cmd
        }
    }

    // MARK: Hunting sequence

    private func pickPrey() -> Int? {
        if let g = game, g.kind == .lure, let id = g.lureId, insectIndex(id) != nil { return id }
        let candidates = insects.filter { $0.isCatchable && wantsPrey($0) }
        if let stuck = candidates.filter({ $0.isStuck }).min(by: { $0.position.distance(to: body.position) < $1.position.distance(to: body.position) }) {
            return stuck.id
        }
        return candidates.min { $0.position.distance(to: body.position) < $1.position.distance(to: body.position) }?.id
    }

    private func runHunting(dt: Double) -> MotorCommand {
        guard let idx = insectIndex(targetInsect), insects[idx].isCatchable else {
            targetInsect = pickPrey()
            if targetInsect == nil || seqTimer > 2 { finish() }
            return .stop
        }
        if stateTime > 45 { finish(); return .stop }
        let prey = insects[idx]
        let d = prey.position.distance(to: body.position)
        if prey.isStuck {
            if d < 12 * body.scale { enter(.attacking); return .stop }
            return MotorCommand(moveTarget: prey.position, speed: config.runSpeed * 0.8, faceTarget: prey.position, arriveRadius: 8 * body.scale)
        }
        // Stalk a free insect: approach to striking distance, slower as it gets closer.
        let strike = 85 * body.scale
        let slowEnough = prey.velocity.length < 70 || { if case .landed = prey.phase { return true }; return false }()
        if d < strike && slowEnough && body.isGrounded {
            enter(.attacking)
            return .stop
        }
        let stalkSpeed = d < strike * 2 ? config.walkSpeed * 0.5 : config.walkSpeed * (1.1 + personality.aggression * 0.6)
        var cmd = MotorCommand(moveTarget: prey.position, speed: stalkSpeed, faceTarget: prey.position, arriveRadius: strike * 0.7)
        cmd.posture.alert = 0.5
        cmd.posture.crouch = d < strike * 2 ? 0.5 : 0
        return cmd
    }

    private func runAttacking(dt: Double) -> MotorCommand {
        guard let idx = insectIndex(targetInsect) else { finish(); return .stop }
        let prey = insects[idx]
        switch seqPhase {
        case 0:
            if case .stuck(let node) = prey.phase {
                // Bite and wrap the prey in the web.
                wrapNode = node
                insects[idx].phase = .wrapped
                seqPhase = 10; seqTimer = 0
                save.stats.huntsSucceeded += 1
                emit(.insectCaught(prey.species, aerial: false))
                return .stop
            }
            var cmd = MotorCommand(faceTarget: prey.position)
            cmd.posture.crouch = 1
            if seqTimer > 0.3 {
                let lead = prey.position + prey.velocity * 0.12
                body.beginJump(to: lead, terrain: terrain)
                seqPhase = 1; seqTimer = 0
            }
            return cmd
        case 1:
            var cmd = MotorCommand.stop
            cmd.posture.frontRaise = 1
            guard body.isGrounded else { return cmd }
            // Landed: did we get it?
            let reach = 20 * body.scale + prey.species.size * 0.6
            if prey.phase == .lure {
                lurePounce(index: idx, hit: prey.position.distance(to: body.position + body.forward * 10 * body.scale) < reach * 1.2)
                targetInsect = nil
                finish()
                return cmd
            }
            let dodge: Double = prey.species.flightStyle == .dart ? 0.45 : (prey.phase == .flying ? 0.2 : 0.05)
            if prey.isCatchable && prey.position.distance(to: body.position + body.forward * 10 * body.scale) < reach && !rng.chance(dodge) {
                insects[idx].phase = .grabbed
                save.stats.huntsSucceeded += 1
                let aerial = prey.phase == .flying
                emit(.insectCaught(prey.species, aerial: aerial))
                if aerial && (prey.species == .housefly || prey.species.rarity >= .rare) { rare(tr("Cattura al volo", "Mid-air catch")) }
                seqPhase = 2; seqTimer = 0
            } else {
                insects[idx].phase = .flying
                insects[idx].velocity = (prey.position - body.position).normalized * prey.species.speed * 2
                emit(.insectEscaped(prey.species))
                targetInsect = nil
                finish()
            }
            return cmd
        case 2:
            // Subdue the prey briefly, then eat.
            insects[idx].position = mouthPosition()
            insects[idx].heading = body.heading + .pi
            insects[idx].wrap = min(0.35, seqTimer / 0.8 * 0.35)
            var cmd = MotorCommand.stop
            cmd.posture.crouch = 0.4
            if seqTimer > 0.8 { beginEating() }
            return cmd
        default:
            // Wrapping in the web.
            if let w = web, case .stuck(let node) = prey.phase { insects[idx].position = w.nodes[node].p }
            insects[idx].wrap = max(insects[idx].wrap, min(1, seqTimer / 2.4))
            var cmd = MotorCommand(faceTarget: prey.position)
            cmd.posture.groom = .frontLegs
            if seqTimer.truncatingRemainder(dividingBy: 0.4) < dt { emit(.silkLaid) }
            if seqTimer > 2.4 {
                if let node = wrapNode, shouldStore(insects[idx]) {
                    insects[idx].phase = .stuck(node: node)
                    storePrey(at: idx)
                    finish()
                } else { beginEating() }
            }
            return cmd
        }
    }

    private func beginEating() {
        let size = insectIndex(targetInsect).map { insects[$0].species.size } ?? 8
        enter(.eating)
        seqDuration = 4 + size * 0.45
    }

    func mouthPosition() -> Vec2 { body.position + body.forward * 13 * body.scale }

    // MARK: Web building

    private func prepareBuilding() {
        if let w = web, w.isComplete, w.damage > 0.45 {
            abandonWeb()
        }
        if web == nil {
            guard let site = webSite() else { return }
            web = SpiderWeb(hub: site, radius: webRadius(), terrain: terrain, seed: rng.next(), style: makeWebStyle(), config: config)
            save.web = web?.blueprint
            emit(.webStarted)
        }
        buildPathIndex = 0
        buildApproaching = true
        repairThread = nil
    }

    private func runBuilding(dt: Double) -> MotorCommand {
        guard let w = web else { finish(); return .stop }
        let speed = config.walkSpeed * 0.75
        if w.isComplete {
            // Repair mode: re-lay broken threads one by one.
            if repairThread == nil { repairThread = w.brokenThreadIndices.min { a, b in
                w.nodes[w.threads[a].a].p.distance(to: body.position) < w.nodes[w.threads[b].a].p.distance(to: body.position)
            } }
            guard let t = repairThread else {
                activeSilk = nil
                if w.damage == 0 && stateTime > 1 {
                    save.stats.webRepairs += 1
                    emit(.webRepaired)
                }
                finish()
                return .stop
            }
            let a = w.nodes[w.threads[t].a].p, b = w.nodes[w.threads[t].b].p
            if buildApproaching {
                activeSilk = nil
                if body.position.distance(to: a) < 5 * body.scale || stalled(dt) { buildApproaching = false }
                return MotorCommand(moveTarget: a, speed: speed * 1.2)
            }
            activeSilk = (a, spinnerets())
            if body.position.distance(to: b) < 5 * body.scale || stalled(dt) {
                w.repair(thread: t)
                emit(.silkLaid)
                repairThread = nil
                buildApproaching = true
            }
            return MotorCommand(moveTarget: b, speed: speed)
        }

        guard let step = w.nextStep else { finish(); return .stop }
        if buildApproaching {
            activeSilk = nil
            let start = w.nodes[step.from].p
            if body.position.distance(to: start) < 5 * body.scale || stalled(dt) {
                buildApproaching = false
                buildPathIndex = 1
            }
            return MotorCommand(moveTarget: start, speed: speed * 1.3)
        }
        let nodeIdx = step.path[min(buildPathIndex, step.path.count - 1)]
        let goal = w.nodes[nodeIdx].p
        activeSilk = (w.nodes[step.path[buildPathIndex - 1]].p, spinnerets())
        // Pass through intermediate nodes without braking; only the step's last node needs precision.
        let passing = buildPathIndex < step.path.count - 1
        if body.position.distance(to: goal) < (passing ? 9 : 4) * body.scale || stalled(dt) {
            w.layProgress(step: step, upTo: buildPathIndex)
            if buildPathIndex % 3 == 0 { emit(.silkLaid) }
            buildPathIndex += 1
            if buildPathIndex >= step.path.count {
                w.completeCurrentStep()
                buildApproaching = w.nextStep.map { $0.from != nodeIdx } ?? true
                buildPathIndex = 1
                if w.isComplete {
                    activeSilk = nil
                    save.stats.websBuilt += 1
                    save.web = w.blueprint
                    emit(.webCompleted)
                    save.appendHistory(HistoryEvent(date: perception.date, kind: .webBuilt, detail: tr("Nuova ragnatela completata", "New web completed")), cap: config.maxHistoryEvents)
                    addXP(Progression.xpPerWebBuilt)
                    enter(.climbingWeb)
                    return .stop
                }
            }
        }
        let fine = step.threads.count > 0 && w.threads[step.threads[0]].kind == .spiral
        return MotorCommand(moveTarget: goal, speed: fine ? speed * 0.8 : speed, arriveRadius: 2)
    }

    func spinnerets() -> Vec2 { body.position - body.forward * 26 * body.scale }

    // MARK: Hanging

    private func runHanging(dt: Double) -> MotorCommand {
        var cmd = MotorCommand.stop
        cmd.posture.airborne = 1
        cmd.posture.tuck = 0.3
        guard let anchor = body.draglineAnchor else { finish(); return cmd }
        let len = anchor.distance(to: body.position)
        switch seqPhase {
        case 0:   // descend
            body.adjustDragline(by: max(40 * body.scale, hangLength / 5) * dt, maxLength: hangLength)
            if len >= hangLength * 0.95 || seqTimer > 7 { seqPhase = 1; seqTimer = 0 }
        case 1:   // dangle
            if seqTimer > seqDuration { seqPhase = 2; seqTimer = 0 }
            if seqTimer > 2 && rng.chance(dt * 0.05) { rare(tr("Appeso a un filo", "Hanging from a thread")) }
        default:  // climb back up the silk
            body.adjustDragline(by: -max(55 * body.scale, hangLength / 6) * dt, maxLength: hangLength + 300)
            if len < 6 * body.scale || seqTimer > 9 {
                body.land()
                finish()
            }
        }
        return cmd
    }

    // MARK: Molting

    private func runMolting(dt: Double) -> MotorCommand {
        let total = 32.0
        moltProgress = (seqTimer / total).clamped01
        var cmd = MotorCommand.stop
        switch moltProgress {
        case ..<0.2:
            premolt = damp(premolt, 1, rate: 1.5, dt: dt)
            cmd.posture.tuck = 0.5
        case ..<0.78:
            if seqPhase == 0 {
                // The old skin splits; the exoskeleton stays where it is.
                seqPhase = 1
                var shell = pose
                shell.isExuvia = true
                shell.premolt = 0
                shell.teneral = 0
                exuviae.append(Exuvia(id: UUID(), pose: shell, age: 0))
                premolt = 0
                teneral = 1
            }
            // Slowly pulls itself forward out of the shell, legs folded.
            let emergeT = (moltProgress - 0.2) / 0.58
            cmd.moveTarget = body.position + body.forward * 30
            cmd.speed = 1.6 / max(body.scale, 0.5)
            cmd.posture.tuck = 0.9 - emergeT * 0.6
            cmd.posture.crouch = 0.6
        default:
            cmd.posture.tuck = 0.2
            if seqPhase == 1 {
                seqPhase = 2
                completeMolt()
            }
            if moltProgress >= 1 { finish() }
        }
        return cmd
    }

    private func completeMolt() {
        var s = save.spider
        let shellScale = body.scale
        s.moltCount += 1
        s.pendingMolt = Progression.isMoltDue(level: s.level, moltCount: s.moltCount)
        save.spider = s
        targetScale = save.settings.spiderScale * s.growth
        let record = MoltRecord(date: perception.date, moltNumber: s.moltCount, level: s.level,
                                sizeFactor: shellScale / max(save.settings.spiderScale, 0.01),
                                appearanceSeed: s.appearanceSeed,
                                materialName: Progression.moltMaterial(moltNumber: s.moltCount, seed: s.appearanceSeed),
                                imageFile: nil, ageSecondsAtMolt: s.activeSeconds)
        save.molts.append(record)
        save.appendHistory(HistoryEvent(date: perception.date, kind: .molt, detail: tr("Muta n° \(s.moltCount) al livello \(s.level)", "Molt #\(s.moltCount) at level \(s.level)")), cap: config.maxHistoryEvents)
        emit(.moltCompleted(record))
        addXP(Progression.xpPerMolt)
    }

    public func setMoltImage(id: UUID, file: String) {
        if let i = save.molts.firstIndex(where: { $0.id == id }) { save.molts[i].imageFile = file }
    }

    // MARK: Spatial helpers

    func stalled(_ dt: Double) -> Bool {
        if simTime - progressCheck.time > 3 {
            let moved = body.position.distance(to: progressCheck.pos)
            progressCheck = (body.position, simTime)
            return moved < 6 * body.scale
        }
        return false
    }

    func randomNearby(minDist: Double, maxDist: Double) -> Vec2 {
        for _ in 0..<12 {
            let p = body.position + Vec2.fromAngle(rng.range(-.pi, .pi), length: rng.range(minDist, maxDist) * max(body.scale, 0.7))
            if terrain.contains(p) && terrain.edgeDistance(p) > 30 { return p }
        }
        return terrain.randomPoint(margin: 60, using: &rng)
    }

    /// Quiet spot: near display edges, away from windows (in above-windows mode) and the cursor.
    func quietSpot() -> Vec2 {
        var best = body.position
        var bestScore = -Double.infinity
        let windows = save.settings.sensesWindows ? perception.windows : []
        var candidates: [Vec2] = (0..<20).map { _ in terrain.randomPoint(margin: 50, using: &rng) }
        for r in terrain.regions {
            let m = 60.0
            candidates += [Vec2(r.minX + m, r.minY + m), Vec2(r.maxX - m, r.minY + m), Vec2(r.minX + m, r.maxY - m), Vec2(r.maxX - m, r.maxY - m)]
        }
        for c in candidates {
            var s = 1 - min(terrain.edgeDistance(c) / 250, 1)
            if save.settings.layerMode == .aboveWindows && windows.contains(where: { $0.contains(c) }) { s -= 0.8 }
            if let cur = perception.cursor { s += min(cur.distance(to: c) / 800, 0.5) }
            s -= c.distance(to: body.position) / 2500
            s += rng.range(0, 0.15)
            if s > bestScore { bestScore = s; best = c }
        }
        return best
    }

    /// Hiding spot away from a threat: behind a window in desktop mode, else a display corner/edge.
    func hideSpot(from threat: Vec2) -> Vec2 {
        if save.settings.layerMode == .desktop, save.settings.sensesWindows {
            let covers = perception.windows.filter { $0.width > 120 && $0.height > 120 }
            if let w = covers.min(by: { $0.distance(to: body.position) < $1.distance(to: body.position) }),
               w.distance(to: body.position) < 500 {
                let inside = w.insetBy(40).clamp(body.position + (body.position - threat).normalized * 80)
                if terrain.contains(inside) { return inside }
            }
        }
        var best = body.position, bestScore = -Double.infinity
        for _ in 0..<24 {
            let c = randomNearby(minDist: 150, maxDist: 500)
            let s = c.distance(to: threat) / 400 + (1 - min(terrain.edgeDistance(c) / 200, 1)) * 0.6 - c.distance(to: body.position) / 1500
            if s > bestScore { bestScore = s; best = c }
        }
        return best
    }

    /// Web site: a calm area near display edges, not overlapping windows, away from the cursor.
    /// Picks a hub in a corner or along an edge of a display, so every anchor line reaches the screen edge.
    func webRadius() -> Double { min(config.webMaxRadius, config.webMinRadius + Double(level) * 3.5) * max(body.scale, 0.8) * webSizeFactor }

    /// Shy spiders spin smaller webs, bold ones bigger.
    var webSizeFactor: Double {
        let p = personality
        if p.shyness > 0.62 { return 0.86 }
        if p.aggression > 0.62 || p.shyness < 0.38 { return 1.12 }
        return 1
    }

    func makeWebStyle() -> WebStyle {
        let p = personality
        var s = WebStyle()
        if p.shyness > 0.62 { s.ringDelta = 2; s.radialDelta = 1 }
        else if p.aggression > 0.62 || p.shyness < 0.38 { s.ringDelta = -1; s.radialDelta = -1 }
        var wobble = p.activity > 0.7 ? 0.15 : 0
        let days = perception.date.timeIntervalSince(save.spider.birthDate) / 86400
        if days > 45, rng.chance(0.5) { wobble = max(wobble, rng.range(0.3, 0.7)) }
        if hungerLevel == 2 { wobble = max(wobble, 0.35) }
        s.wobble = wobble
        if save.settings.webDecorations {
            let r = rng.unit()
            if r < 0.04 { s.decoration = .word; s.word = webWord() }
            else if r < 0.12 { s.decoration = .cross }
            else if r < 0.32 { s.decoration = .zigzag }
        }
        // Shape in a corner: triangle, round or a tangled cobweb; orbs are sometimes oval.
        let shape = rng.unit()
        s.shape = shape < 0.45 ? .triangle : shape < 0.8 ? .orb : .tangle
        if s.shape == .tangle {
            s.decoration = .none
            s.word = nil
        } else if rng.chance(0.45) {
            s.aspect = rng.range(1.08, 1.2)
            s.tilt = (rng.chance(0.5) ? 0 : .pi / 2) + rng.range(-0.25, 0.25)
        }
        return s
    }

    /// A short word to write in silk: a greeting, the user's first name or its own name.
    func webWord() -> String {
        var words = [tr("ciao", "hello")]
        if let n = userFirstName, (1...9).contains(n.count) { words += [n, n] }
        if (1...9).contains(save.spider.name.count) { words.append(save.spider.name) }
        return words[Int(rng.unit() * Double(words.count)) % words.count]
    }

    func webSite() -> Vec2? {
        let r = webRadius()
        let windows = save.settings.sensesWindows ? perception.windows : []
        var candidates: [(c: Vec2, s: Double)] = []
        for _ in 0..<40 {
            let region = terrain.regions[Int(rng.unit() * Double(terrain.regions.count)) % terrain.regions.count]
            guard region.width > r * 4, region.height > r * 4 else { continue }
            let ox = r * rng.range(1.2, 1.7), oy = r * rng.range(1.2, 1.7)
            let left = rng.chance(0.5), bottom = rng.chance(0.35)
            var c = Vec2(left ? region.minX + ox : region.maxX - ox, bottom ? region.minY + oy : region.maxY - oy)
            if rng.chance(0.3) {
                // Along the top or a side edge instead of a corner.
                if rng.chance(0.6) { c.x = rng.range(region.minX + r * 2, region.maxX - r * 2) }
                else { c.y = rng.range(region.minY + r * 2, region.maxY - r * 2) }
            }
            guard terrain.contains(c), terrain.edgeDistance(c) > r * 1.1 else { continue }
            var probe = SeededRandom(seed: 1)
            guard SpiderWeb.edgeAnchors(hub: c, radius: r, terrain: terrain, rng: &probe).count >= 3 else { continue }
            let footprint = Rect(x: c.x - r * 1.5, y: c.y - r * 1.5, width: 3 * r, height: 3 * r)
            var s = c.y > region.center.y ? 0.15 : 0                         // a slight preference for the top
            if save.settings.layerMode == .aboveWindows { s -= Double(windows.filter { $0.intersects(footprint) }.count) * 0.5 }
            if let cur = perception.cursor { s += min(cur.distance(to: c) / 1000, 0.2) }
            s -= c.distance(to: body.position) / 5000
            // Move on: avoid the spot of the previous web.
            if let prev = previousWebHub, prev.distance(to: c) < r * 5 { s -= 1 }
            candidates.append((c, s))
        }
        // Weighted draw instead of the best score, so the spider does not always pick the same corner.
        let weights: [Double] = candidates.map { exp($0.s * 3) }
        var pick = rng.unit() * weights.reduce(0, +)
        for (k, wgt) in weights.enumerated() {
            pick -= wgt
            if pick <= 0 { return candidates[k].c }
        }
        return candidates.last?.c
    }

    func rare(_ what: String) {
        guard simTime - lastRareTime > 600 else { return }
        lastRareTime = simTime
        emit(.rareBehavior(what))
        save.appendHistory(HistoryEvent(date: perception.date, kind: .rare, detail: what), cap: config.maxHistoryEvents)
    }
}
