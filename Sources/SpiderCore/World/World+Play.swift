import Foundation

/// Games and direct handling of prey by the user.
extension World {

    // MARK: Games

    public func startGame(_ kind: GameKind) {
        if kind == .defense && !(web?.isComplete ?? false) { return }   // needs a finished web
        if game != nil { endGame() }
        if isFocusing { endFocus() }
        let length: Double
        switch kind {
        case .lure, .fishing, .defense: length = 60
        case .rush: length = 45
        case .hide: length = GameSession.hideRoundTime
        }
        var g = GameSession(kind: kind, duration: length, remaining: length)
        var stats = save.games
        switch kind {
        case .lure:
            stats.lureGames += 1
            let start = terrain.clamp(perception.cursor ?? body.position + body.forward * 140 * body.scale)
            var lure = spawner.make(.housefly, at: start, exit: start, rng: &rng)
            lure.phase = .lure
            insects.append(lure)
            g.lureId = lure.id
        case .rush:
            stats.rushGames += 1
        case .hide:
            stats.hideGames += 1
            g.pause = 0.8
        case .fishing:
            stats.fishingGames += 1
            setUpFishing(&g)
        case .defense:
            stats.defenseGames += 1
            g.spawnTimer = 1
        }
        save.games = stats
        game = g
        if kind != .fishing && [.sleeping, .resting, .grooming, .hanging].contains(state) { enter(.idle) }
        boredom = 0
        emit(.gameStarted(kind))
    }

    /// Ends the running game, records the result and clears the lure.
    public func endGame() {
        guard let g = game else { return }
        game = nil
        if let id = g.lureId {
            insects.removeAll { $0.id == id }
            if targetInsect == id { targetInsect = nil; if state == .hunting || state == .attacking { finish() } }
        }
        var stats = save.games
        let record: Bool
        switch g.kind {
        case .lure:
            record = g.score > stats.lureBest
            stats.lureBest = max(stats.lureBest, g.score)
        case .rush:
            record = g.score > stats.rushBest
            stats.rushBest = max(stats.rushBest, g.score)
        case .hide:
            record = g.score > stats.hideBest
            stats.hideBest = max(stats.hideBest, g.score)
            if g.hidden, let spot = g.hideSpot { walkOutOfHiding(from: spot, inward: g.hideInward) }
        case .fishing:
            record = g.score > stats.fishingBest
            stats.fishingBest = max(stats.fishingBest, g.score)
            if state == .hanging { seqPhase = 2; seqTimer = 0 }        // climbs back up its thread
        case .defense:
            record = g.score > stats.defenseBest
            stats.defenseBest = max(stats.defenseBest, g.score)
        }
        // Game-driven insects that are still flying leave the screen.
        insects.removeAll { g.scriptedIds.contains($0.id) && $0.phase == .scripted }
        save.games = stats
        if g.score > 0 {
            let detail: String
            switch g.kind {
            case .lure: detail = tr("Gioco dell'esca: \(g.score) prese", "Lure game: \(g.score) catches")
            case .rush: detail = tr("Pioggia di insetti: \(g.score) catture", "Insect rain: \(g.score) catches")
            case .fishing: detail = tr("Pesca al filo: \(g.score) punti", "Thread fishing: \(g.score) points")
            case .defense: detail = tr("Difendi la tela: \(g.score) punti, \(g.shooed) vespe scacciate", "Defend the web: \(g.score) points, \(g.shooed) wasps shooed")
            case .hide: detail = tr("Nascondino: trovato \(g.found) volte su \(GameSession.hideRounds), \(g.score) punti",
                                    "Hide and seek: found \(g.found) of \(GameSession.hideRounds) times, \(g.score) points")
            }
            save.appendHistory(HistoryEvent(date: perception.date, kind: .rare, detail: detail), cap: config.maxHistoryEvents)
        }
        emit(.gameEnded(g.kind, score: g.score, record: record && g.score > 0))
    }

    func updateGame(dt: Double) {
        guard var g = game else { return }
        g.remaining -= dt
        switch g.kind {
        case .lure:
            if let idx = insectIndex(g.lureId) {
                // The toy dangles just below the cursor and lags behind it like a fly on a string.
                let anchor = perception.cursor ?? insects[idx].position
                let target = terrain.clamp(anchor + Vec2(0, -38))
                let prev = insects[idx].position
                let next = prev.lerp(to: target, min(1, dt * 5)) + Vec2(sin(simTime * 9) * 0.6, cos(simTime * 7) * 0.6)
                insects[idx].position = next
                insects[idx].velocity = (next - prev) / max(dt, 1e-3)
                if insects[idx].velocity.length > 8 { insects[idx].heading = insects[idx].velocity.angle }
            }
        case .rush:
            g.spawnTimer -= dt
            if g.spawnTimer <= 0 && insects.count < 14 {
                g.spawnTimer = rng.range(0.6, 1.3)
                let dir = Vec2.fromAngle(rng.range(0, 2 * .pi), length: rng.range(150, 280) * max(body.scale, 0.8))
                let p = terrain.clamp(body.position + dir)
                let species = InsectSpawner.pickSpecies(isNight: perception.isNight, rng: &rng)
                var ins = spawner.make(species, at: p, exit: terrain.randomEdgePoint(using: &rng), rng: &rng)
                ins.velocity = Vec2.fromAngle(rng.range(0, 2 * .pi), length: species.speed * 0.5)
                registerAppearance(of: ins)
                insects.append(ins)
            }
        case .hide:
            if g.hidden {
                g.hideTime += dt
                g.remaining = max(0, GameSession.hideRoundTime - g.hideTime)
                if g.hideTime - dt < 12 && g.hideTime >= 12 { show(.curious, duration: 2, force: true) }   // a hint
                if g.hideTime >= GameSession.hideRoundTime {
                    // Not found: it comes out by itself, pleased with its hiding place.
                    if let spot = g.hideSpot { walkOutOfHiding(from: spot, inward: g.hideInward) }
                    g.hidden = false
                    g.hideSpot = nil
                    g.round += 1
                    g.pause = 2.5
                    show(.proud, duration: 2.2, force: true)
                }
            } else {
                g.pause -= dt
                g.remaining = GameSession.hideRoundTime
                if g.pause <= 0 {
                    if g.round >= GameSession.hideRounds { game = g; endGame(); return }
                    hide(&g)
                }
            }
            game = g
            return
        case .fishing:
            updateFishing(&g, dt: dt)
        case .defense:
            if web == nil { game = g; endGame(); return }
            updateDefense(&g, dt: dt)
        }
        game = g
        if g.remaining <= 0 { endGame() }
    }

    // MARK: Hide and seek

    /// Moves the spider to a screen edge, facing inward, so only its head and front legs peek out.
    private func hide(_ g: inout GameSession) {
        var best: (spot: Vec2, inward: Vec2)?
        var bestScore = -Double.infinity
        let s = max(body.scale, 0.7)
        for _ in 0..<12 {
            let r = terrain.regions[Int(rng.unit() * Double(terrain.regions.count)) % terrain.regions.count]
            let f = rng.range(0.12, 0.88)
            let side: (Vec2, Vec2)
            switch Int(rng.unit() * 4) {
            case 0: side = (Vec2(r.minX, r.minY + f * r.height), Vec2(1, 0))
            case 1: side = (Vec2(r.maxX, r.minY + f * r.height), Vec2(-1, 0))
            case 2: side = (Vec2(r.minX + f * r.width, r.minY), Vec2(0, 1))
            default: side = (Vec2(r.minX + f * r.width, r.maxY), Vec2(0, -1))
            }
            let spot = side.0 + side.1 * (4 * s)
            var score = rng.range(0, 300)
            if let c = perception.cursor { score += min(spot.distance(to: c), 900) }
            score += min(spot.distance(to: body.position), 600) * 0.3
            if score > bestScore { bestScore = score; best = (spot, side.1) }
        }
        guard let b = best else { return }
        if state == .held || state == .falling || state == .hanging { body.land() }
        enter(.idle)
        body.teleport(to: b.spot, heading: b.inward.angle)
        g.hideSpot = b.spot
        g.hideInward = b.inward
        g.hidden = true
        g.hideTime = 0
        g.remaining = GameSession.hideRoundTime
    }

    /// Clicking the peeking spider finds it.
    func hideSeekFound(at p: Vec2) -> Bool {
        guard var g = game, g.kind == .hide, g.hidden, bodyContains(p, tolerance: 12) else { return false }
        let points = 10 + Int(max(0, GameSession.hideRoundTime - g.hideTime).rounded())
        g.score += points
        g.found += 1
        g.round += 1
        g.hidden = false
        g.pause = 2.2
        if let spot = g.hideSpot { walkOutOfHiding(from: spot, inward: g.hideInward) }
        g.hideSpot = nil
        game = g
        var stats = save.games
        stats.hideFound += 1
        save.games = stats
        addXP(3)
        show(.alert, duration: 1.6, force: true)
        emit(.gameScored(.hide, score: g.score))
        return true
    }

    private func walkOutOfHiding(from spot: Vec2, inward: Vec2) {
        enter(.walking)
        target = terrain.clamp(spot + inward * 90 * max(body.scale, 0.8))
    }

    /// Motor command while hidden: still, crouched, peeking a little more after a while.
    func hidingCommand(_ g: GameSession, spot: Vec2) -> MotorCommand {
        let peek = g.hideTime > 12 ? (3 + 5 * max(0, sin(simTime * 2.5))) * body.scale : 0
        let goal = spot + g.hideInward * peek
        var cmd = MotorCommand(moveTarget: body.position.distance(to: goal) > 1 ? goal : nil, speed: 30,
                               faceTarget: spot + g.hideInward * 300, arriveRadius: 0.5)
        cmd.posture.crouch = 0.55
        return cmd
    }

    /// Called when a pounce on the lure lands.
    func lurePounce(index idx: Int, hit: Bool) {
        guard var g = game, g.kind == .lure else { return }
        if hit {
            g.score += 1
            game = g
            var stats = save.games
            stats.lureCatches += 1
            save.games = stats
            save.stats.cursorPounces += 1
            petGlow = 1
            addXP(2)
            emit(.gameScored(.lure, score: g.score))
        }
        // The toy jumps away either way.
        let away = Vec2.fromAngle(rng.range(0, 2 * .pi), length: rng.range(40, 90))
        insects[idx].position = terrain.clamp(insects[idx].position + away)
    }

    func gameScoredMeal(_ species: InsectSpecies) {
        guard var g = game, [.rush, .fishing, .defense].contains(g.kind) else { return }
        g.score += g.kind == .fishing ? [1, 2, 3, 5, 8][species.rarity.rawValue] : 1
        game = g
        emit(.gameScored(g.kind, score: g.score))
    }

    func registerAppearance(of ins: Insect) {
        var e = save.entry(for: ins.species)
        e.encounters += 1
        if e.firstSeen == nil { e.firstSeen = perception.date }
        save.bestiary[ins.species] = e
        emit(.insectAppeared(ins.species))
    }

    /// Cursor and the toy, for drawing the string.
    public var lureString: (from: Vec2, to: Vec2)? {
        guard let g = game, g.kind == .lure, let idx = insectIndex(g.lureId), let c = perception.cursor else { return nil }
        return (c, insects[idx].position)
    }

    /// Lets a random insect loose near the spider (menu "Libera un insetto").
    public func releaseInsectNearSpider() {
        let dir = Vec2.fromAngle(rng.range(0, 2 * .pi), length: rng.range(160, 260) * max(body.scale, 0.8))
        let p = terrain.clamp(body.position + dir)
        let species = InsectSpawner.pickSpecies(isNight: perception.isNight, rng: &rng)
        var ins = spawner.make(species, at: p, exit: terrain.randomEdgePoint(using: &rng), rng: &rng)
        ins.velocity = Vec2.fromAngle(rng.range(0, 2 * .pi), length: species.speed * 0.5)
        registerAppearance(of: ins)
        insects.append(ins)
    }

    // MARK: Prey handling

    /// The insect under the cursor that the user may pick up.
    public func insectAt(_ p: Vec2) -> Int? {
        guard save.settings.preyHandlingEnabled else { return nil }
        return insects.filter { ins in
            switch ins.phase {
            // Small, fast fliers (mosquitoes, gnats) get a generous target; leaving insects can still be caught.
            case .flying, .landed, .stuck, .leaving:
                let reach = max(ins.species.size * 0.7 + 7, 15) + min(ins.velocity.length * 0.05, 12)
                return ins.position.distance(to: p) < reach
            default: return false
            }
        }.min { $0.position.distance(to: p) < $1.position.distance(to: p) }?.id
    }

    @discardableResult
    public func beginCarry(insect id: Int, at p: Vec2) -> Bool {
        guard save.settings.preyHandlingEnabled, let idx = insectIndex(id) else { return false }
        if targetInsect == id {
            targetInsect = nil
            if state == .hunting || state == .attacking { finish() }
        }
        insects[idx].phase = .carried
        insects[idx].stored = false
        insects[idx].velocity = .zero
        insects[idx].position = terrain.clamp(p)
        carriedInsect = id
        return true
    }

    public func carry(to p: Vec2) {
        guard let idx = insectIndex(carriedInsect) else { return }
        let prev = insects[idx].position
        insects[idx].position = terrain.clamp(p)
        let d = insects[idx].position - prev
        if d.length > 1 { insects[idx].heading = d.angle }
    }

    public var isCarryingInsect: Bool { insectIndex(carriedInsect) != nil }

    public enum ReleaseOutcome: Equatable, Sendable { case fed, web, freed, none }

    /// Drops the carried insect: near the spider it is eaten, on the web it sticks, elsewhere it flies off.
    @discardableResult
    public func releaseCarried(at p: Vec2, velocity: Vec2) -> ReleaseOutcome {
        guard let idx = insectIndex(carriedInsect) else { carriedInsect = nil; return .none }
        carriedInsect = nil
        let ins = insects[idx]
        let canEat = ![.held, .falling, .molting, .eating].contains(state) && body.isGrounded
        if canEat && p.distance(to: body.position) < 55 * max(body.scale, 0.8) {
            if let old = insectIndex(targetInsect), old != idx, insects[old].phase == .grabbed { insects[old].phase = .leaving }
            targetInsect = ins.id
            insects[idx].phase = .grabbed
            insects[idx].position = mouthPosition()
            enter(.attacking)
            seqPhase = 2
            seqTimer = 0
            var stats = save.games
            stats.handFed += 1
            save.games = stats
            fear = max(0, fear - 0.2)
            petGlow = 1
            emit(.handFed(ins.species))
            emit(.insectCaught(ins.species, aerial: false))
            return .fed
        }
        if let w = web, w.distanceToSilk(p) < 12, let node = w.nearestNode(to: p) {
            insects[idx].phase = .stuck(node: node)
            w.pluck(at: p, strength: 2, radius: w.radius * 0.6)
            emit(.insectStuckInWeb(ins.species))
            return .web
        }
        insects[idx].phase = .flying
        let v = velocity.length > 30 ? velocity.normalized * min(velocity.length, ins.species.speed * 1.5)
                                     : Vec2.fromAngle(rng.range(0, 2 * .pi), length: ins.species.speed)
        insects[idx].velocity = v
        return .freed
    }
}
