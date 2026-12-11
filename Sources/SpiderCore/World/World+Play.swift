import Foundation

/// Games and direct handling of prey by the user.
extension World {

    // MARK: Games

    public func startGame(_ kind: GameKind) {
        if game != nil { endGame() }
        var g = GameSession(kind: kind, duration: kind == .lure ? 60 : 45, remaining: kind == .lure ? 60 : 45)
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
        }
        save.games = stats
        game = g
        if [.sleeping, .resting, .grooming, .hanging].contains(state) { enter(.idle) }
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
        }
        save.games = stats
        if g.score > 0 {
            save.appendHistory(HistoryEvent(date: perception.date, kind: .rare,
                                            detail: g.kind == .lure ? tr("Gioco dell'esca: \(g.score) prese", "Lure game: \(g.score) catches")
                                                                    : tr("Pioggia di insetti: \(g.score) catture", "Insect rain: \(g.score) catches")),
                               cap: config.maxHistoryEvents)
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
        }
        game = g
        if g.remaining <= 0 { endGame() }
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

    func gameScoredMeal() {
        guard var g = game, g.kind == .rush else { return }
        g.score += 1
        game = g
        emit(.gameScored(.rush, score: g.score))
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
            case .flying, .landed, .stuck: return ins.position.distance(to: p) < ins.species.size * 0.7 + 7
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
