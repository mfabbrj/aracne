import Foundation

struct VisitorState {
    var id: Int
    var perch: Vec2
    var phase = 0          // 0 arriving, 1 perched, 2 leaving
    var t = 0.0
    var stay: Double
    var greeted = false
}

/// Rare friendly visitors (bumblebee, swallowtail): they fly in, rest next to the spider
/// for a few seconds and leave. They are never caught or eaten.
extension World {

    func updateVisitor(dt: Double) {
        guard var v = visitor else {
            visitTimer -= dt
            if visitTimer <= 0 {
                visitTimer = rng.range(3600, 12_000)
                startVisit()
            }
            return
        }
        guard let idx = insects.firstIndex(where: { $0.id == v.id }) else { visitor = nil; return }
        var ins = insects[idx]
        v.t += dt
        switch v.phase {
        case 0:
            let to = v.perch - ins.position
            if to.length < 5 || v.t > 40 {
                v.phase = 1; v.t = 0
                ins.position = v.perch
                ins.velocity = .zero
            } else {
                var desired = to.normalized * min(ins.species.speed, max(to.length * 1.5, 18))
                desired = desired + Vec2(0, sin(ins.age * 3.4) * ins.species.speed * (ins.species == .swallowtail ? 0.6 : 0.25))
                ins.velocity = ins.velocity.lerp(to: desired, min(1, dt * 3))
                ins.position = ins.position + ins.velocity * dt
                if ins.velocity.length > 3 { ins.heading = ins.velocity.angle }
            }
        case 1:
            ins.velocity = .zero
            // Resting: a butterfly slowly opens and closes its wings, a bee folds them.
            ins.wingPhase = ins.species == .swallowtail ? v.t * 1.6 : .pi / 2
            if !v.greeted && v.t > 0.7 { greet(&v, species: ins.species) }
            let disturbed = (cursorPerceived.map { $0.distance(to: ins.position) < 45 } ?? false)
                || state == .startled || state == .held || body.position.distance(to: ins.position) < 18 * body.scale
            if v.t > v.stay || disturbed {
                v.phase = 2; v.t = 0
                ins.exitPoint = terrain.randomEdgePoint(using: &rng)
            }
        default:
            let to = ins.exitPoint - ins.position
            let desired = to.normalized * ins.species.speed + Vec2(0, sin(ins.age * 3) * ins.species.speed * 0.4)
            ins.velocity = ins.velocity.lerp(to: desired, min(1, dt * 3))
            ins.position = ins.position + ins.velocity * dt
            if ins.velocity.length > 3 { ins.heading = ins.velocity.angle }
            if to.length < 15 || v.t > 30 || !terrain.bounds.insetBy(-30).contains(ins.position) {
                insects.remove(at: idx)
                visitor = nil
                return
            }
        }
        insects[idx] = ins
        visitor = v
    }

    /// Starts a visit if the moment is right. Returns false when it is not.
    @discardableResult
    func startVisit(force: Bool = false) -> Bool {
        let season = Season.of(perception.date)
        guard visitor == nil, save.settings.insectsEnabled, game == nil, !isFocusing,
              !state.isCommitted, state != .buildingWeb else { return false }
        if !force {
            guard perception.hour >= 8, perception.hour < 20, season != .winter else { return false }
        }
        let species: InsectSpecies = (season == .spring || season == .summer) && rng.chance(0.4) ? .swallowtail : .bumblebee
        let side = rng.chance(0.5) ? 1.0 : -1.0
        var perch: Vec2?
        for s in [side, -side] {
            let p = body.position + Vec2(s * 62 * max(body.scale, 0.8), 18)
            if terrain.contains(p) && terrain.edgeDistance(p) > 14 { perch = p; break }
        }
        guard let perch else { return false }
        let entry = terrain.randomEdgePoint(using: &rng)
        var ins = spawner.make(species, at: entry, exit: entry, rng: &rng)
        ins.phase = .scripted
        insects.append(ins)
        visitor = VisitorState(id: ins.id, perch: perch, stay: rng.range(9, 15))
        return true
    }

    private func greet(_ v: inout VisitorState, species: InsectSpecies) {
        v.greeted = true
        var visits = save.visits ?? [:]
        visits[species, default: 0] += 1
        save.visits = visits
        emit(.friendVisited(species))
        save.appendHistory(HistoryEvent(date: perception.date, kind: .visit,
                                        detail: tr("Visita di un \(species.displayName.lowercased()).", "A \(species.displayName.lowercased()) came to visit.")),
                           cap: config.maxHistoryEvents)
        if [.idle, .resting, .walking, .exploring, .grooming, .watchingCursor].contains(state), layingSpot == nil, breakPhase == 0 {
            enter(.idle)
            seqDuration = v.stay
            idleLook = v.perch
        }
        show(.love, duration: 2.2, force: true)
    }
}
