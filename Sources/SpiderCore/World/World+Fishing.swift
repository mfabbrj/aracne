import Foundation

/// Thread fishing and web defence: games whose insects are moved by the game (`.scripted`).
extension World {

    // MARK: Thread fishing

    func setUpFishing(_ g: inout GameSession) {
        let r = terrain.region(containing: body.position) ?? terrain.regions[0]
        let anchor = Vec2(body.position.x.clamped(r.minX + 80, r.maxX - 80), r.maxY - 2)
        if state == .held || state == .falling || state == .hanging { body.land() }
        body.teleport(to: anchor - Vec2(0, 30))
        enter(.hanging)
        body.beginHanging(anchor: anchor)
        g.fishAnchor = anchor
        g.fishDepth = 160
        g.spawnTimer = 0.8
    }

    /// Scroll wheel: positive `delta` reels the spider up.
    public func fishingScroll(_ delta: Double) {
        guard var g = game, g.kind == .fishing, let a = g.fishAnchor, let r = terrain.region(containing: a - Vec2(0, 5)) else { return }
        g.fishDepth = (g.fishDepth - delta * 6).clamped(40, r.height - 50)
        game = g
    }

    func updateFishing(_ g: inout GameSession, dt: Double) {
        guard let a0 = g.fishAnchor, let r = terrain.region(containing: a0 - Vec2(0, 5)) else { return }
        if state != .hanging { enter(.hanging); body.beginHanging(anchor: a0) }
        // The top of the thread follows the mouse horizontally.
        var a = a0
        if let c = perception.cursor {
            let tx = c.x.clamped(r.minX + 40, r.maxX - 40)
            a = Vec2(a0.x + (tx - a0.x).clamped(-280 * dt, 280 * dt), a0.y)
            body.moveDraglineAnchor(to: a)
            g.fishAnchor = a
        }
        let len = body.draglineAnchor.map { $0.distance(to: body.position) } ?? g.fishDepth
        body.adjustDragline(by: (g.fishDepth - len).clamped(-240 * dt, 240 * dt), maxLength: r.height - 40)

        // Insects cross the screen at different heights.
        g.spawnTimer -= dt
        if g.spawnTimer <= 0 {
            g.spawnTimer = rng.range(0.8, 1.5)
            let fromLeft = rng.chance(0.5)
            let y = rng.range(max(r.minY + 30, a.y - min(r.height - 60, 760)), a.y - 50)
            let start = Vec2(fromLeft ? r.minX - 10 : r.maxX + 10, y)
            let species = InsectSpawner.pickSpecies(isNight: perception.isNight, date: perception.date, hour: perception.hour, rng: &rng)
            var ins = spawner.make(species, at: start, exit: start, rng: &rng)
            ins.phase = .scripted
            ins.velocity = Vec2((fromLeft ? 1 : -1) * max(50, species.speed * 0.55), 0)
            ins.heading = ins.velocity.angle
            registerAppearance(of: ins)
            insects.append(ins)
            g.scriptedIds.append(ins.id)
        }
        moveScripted(&g, dt: dt, bounds: r)

        // Anything that touches the dangling spider is caught.
        let reach = 15 * max(body.scale, 0.7)
        for id in g.scriptedIds {
            guard let idx = insectIndex(id), insects[idx].position.distance(to: body.position) < reach + insects[idx].species.size * 0.4 else { continue }
            g.scriptedIds.removeAll { $0 == id }
            game = g
            emit(.insectCaught(insects[idx].species, aerial: true))
            consume(insectAt: idx)
            if let updated = game { g.score = updated.score }
        }
    }

    // MARK: Web defence

    func updateDefense(_ g: inout GameSession, dt: Double) {
        guard let w = web else { return }
        let elapsed = g.duration - g.remaining
        g.spawnTimer -= dt
        if g.spawnTimer <= 0 {
            g.spawnTimer = max(0.55, 1.7 - elapsed * 0.02)
            let species: InsectSpecies = rng.chance(0.3) ? .wasp
                : InsectSpawner.pickSpecies(isNight: perception.isNight, date: perception.date, hour: perception.hour, rng: &rng)
            let start = terrain.clamp(w.hub + Vec2.fromAngle(rng.range(0, 2 * .pi), length: max(w.radius * 3, 320)))
            let goal = w.hub + Vec2.fromAngle(rng.range(0, 2 * .pi), length: rng.range(0, w.radius * 0.65))
            var ins = spawner.make(species, at: start, exit: goal, rng: &rng)
            ins.phase = .scripted
            ins.velocity = (goal - start).normalized * max(45, species.speed * 0.45)
            ins.heading = ins.velocity.angle
            registerAppearance(of: ins)
            insects.append(ins)
            g.scriptedIds.append(ins.id)
            g.targets[ins.id] = goal
        }
        for id in g.scriptedIds {
            guard let idx = insectIndex(id), let goal = g.targets[id] else { continue }
            let p = insects[idx].position
            let speed = insects[idx].velocity.length
            let dir = (goal - p).normalized
            let side = Vec2(-dir.y, dir.x) * sin(simTime * 4 + Double(id)) * 18
            insects[idx].velocity = dir * speed
            insects[idx].heading = dir.angle
            insects[idx].position = p + (dir * speed + side) * dt
            guard p.distance(to: goal) < 6 else { continue }
            g.scriptedIds.removeAll { $0 == id }
            g.targets[id] = nil
            if insects[idx].species == .wasp {
                // A wasp tears through the silk and flies off.
                let perp = Vec2(-dir.y, dir.x) * w.radius * 0.35
                let n = w.cut(from: goal - perp, to: goal + perp)
                if n > 0 { emit(.webDamaged(threads: n)) }
                g.score = max(0, g.score - 3)
                g.waspHits += 1
                insects.remove(at: idx)
                show(.angry, duration: 1.8, force: true)
            } else if let node = w.nearestNode(to: goal) {
                insects[idx].phase = .stuck(node: node)
                insects[idx].position = goal
                w.pluck(at: goal, strength: 1.5, radius: w.radius * 0.5)
                emit(.insectStuckInWeb(insects[idx].species))
            } else {
                insects[idx].phase = .leaving
            }
        }
    }

    /// A wasp of the web-defence game under the cursor.
    public func waspAt(_ p: Vec2) -> Int? {
        guard let g = game, g.kind == .defense else { return nil }
        return insects.first { g.scriptedIds.contains($0.id) && $0.species == .wasp && $0.position.distance(to: p) < 24 }?.id
    }

    /// Clicking a wasp shoos it away from the web.
    @discardableResult
    public func shooWasp(at p: Vec2) -> Bool {
        guard var g = game, let id = waspAt(p), let idx = insectIndex(id) else { return false }
        g.scriptedIds.removeAll { $0 == id }
        g.targets[id] = nil
        g.score += 2
        g.shooed += 1
        game = g
        let away = (insects[idx].position - (web?.hub ?? body.position)).normalized
        insects[idx].phase = .leaving
        insects[idx].velocity = away * 260
        emit(.gameScored(.defense, score: g.score))
        return true
    }

    private func moveScripted(_ g: inout GameSession, dt: Double, bounds r: Rect) {
        for id in g.scriptedIds {
            guard let idx = insectIndex(id) else { g.scriptedIds.removeAll { $0 == id }; continue }
            let v = insects[idx].velocity
            insects[idx].position = insects[idx].position + v * dt + Vec2(0, sin(simTime * 3 + Double(id)) * 0.6)
            let x = insects[idx].position.x
            if x < r.minX - 40 || x > r.maxX + 40 {
                insects.remove(at: idx)
                g.scriptedIds.removeAll { $0 == id }
            }
        }
    }
}
