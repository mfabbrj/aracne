import Foundation

/// A newly hatched spiderling: it scuttles about, then floats away on a silk thread.
public struct Spiderling: Sendable {
    public var position: Vec2
    public var velocity: Vec2
    public var age = 0.0
    /// Seconds spent crawling before it lets the wind take it.
    let crawl: Double
    /// Length of the silk streamer trailing below it while ballooning.
    public var thread = 0.0
    let sway: Double

    public var isBallooning: Bool { age >= crawl }
}

/// Egg sacs: an adult spider with a finished web now and then lays one next to it;
/// two days later the spiderlings hatch and balloon away.
extension World {
    static let incubation: TimeInterval = 2 * 86400
    static let eggInterval: TimeInterval = 21 * 86400

    func updateBrood(dt: Double) {
        if let sac = save.eggSac, perception.date >= sac.hatchAt, simTime > 15, !isFocusing, game == nil {
            hatch(sac)
        }
        updateSpiderlings(dt: dt)
        if layingSpot != nil, ![.walking, .idle].contains(state) { cancelLaying() }
        broodTimer -= dt
        guard broodTimer <= 0 else { return }
        broodTimer = 90
        if canLayEggs, rng.chance(0.2) { startLaying() }
    }

    var canLayEggs: Bool {
        guard layingSpot == nil, save.eggSac == nil, spiderlings.isEmpty, game == nil, !isFocusing,
              hungerLevel == 0, level >= 5, let w = web, w.isComplete,
              perception.date.timeIntervalSince(save.spider.birthDate) > 10 * 86400,
              [.idle, .resting, .grooming, .exploring, .walking].contains(state) else { return false }
        return save.lastEggSac.map { perception.date.timeIntervalSince($0) > World.eggInterval } ?? true
    }

    /// Next to the web, tied to the screen edge it hangs from.
    func eggSpot() -> (spot: Vec2, attach: Vec2)? {
        guard let w = web else { return nil }
        let bp = w.blueprint
        let edge: Vec2
        if bp.layout == 3 || bp.layout == 5, let c = bp.anchors.first { edge = c }
        else if let top = bp.anchors.max(by: { $0.y < $1.y }) { edge = top }
        else { return nil }
        let spot = edge + (w.hub - edge).normalized * 34 * max(body.scale, 0.8)
        return terrain.contains(spot) ? (spot, edge) : nil
    }

    @discardableResult
    func startLaying() -> Bool {
        guard let (spot, attach) = eggSpot() else { return false }
        enter(.walking)
        layingSpot = spot
        layingAttach = attach
        layingWalk = 0
        layingTimer = 0
        return true
    }

    func cancelLaying() {
        layingSpot = nil
        layingTimer = 0
    }

    /// Overrides the behaviour while the spider goes to lay and lays its eggs.
    func broodCommand(dt: Double) -> MotorCommand? {
        guard let spot = layingSpot else { return nil }
        if layingTimer > 0 {
            layingTimer -= dt
            var cmd = MotorCommand(faceTarget: layingAttach)
            cmd.posture.crouch = 0.45 + 0.1 * sin(simTime * 3)
            if layingTimer <= 0 { finishLaying(at: spot) }
            return cmd
        }
        layingWalk += dt
        if body.position.distance(to: spot) < 10 * max(body.scale, 0.8) || layingWalk > 45 {
            if body.position.distance(to: spot) > 80 { cancelLaying(); finish(); return .stop }
            layingTimer = 7
            return .stop
        }
        return MotorCommand(moveTarget: spot, speed: config.walkSpeed * 0.7)
    }

    private func finishLaying(at spot: Vec2) {
        let now = perception.date
        save.eggSac = EggSac(laidAt: now, hatchAt: now.addingTimeInterval(World.incubation),
                             position: body.position - body.forward * 14 * body.scale, attach: layingAttach ?? spot)
        save.lastEggSac = now
        layingSpot = nil
        emit(.eggSacLaid)
        save.appendHistory(HistoryEvent(date: now, kind: .eggs, detail: tr("Ha deposto un sacco di uova.", "Laid an egg sac.")), cap: config.maxHistoryEvents)
        show(.love, duration: 2, force: true)
        finish()
    }

    func hatch(_ sac: EggSac) {
        save.eggSac = nil
        let n = 10 + Int(rng.unit() * 9)
        broodWind = rng.chance(0.5) ? 1 : -1
        for _ in 0..<n {
            let dir = Vec2.fromAngle(rng.range(0, 2 * .pi), length: 1)
            spiderlings.append(Spiderling(position: sac.position + dir * rng.range(0, 4), velocity: dir * rng.range(10, 22),
                                          crawl: rng.range(1.5, 6), sway: rng.range(0, 2 * .pi)))
        }
        save.broodsHatched = (save.broodsHatched ?? 0) + 1
        emit(.eggsHatched(n))
        save.appendHistory(HistoryEvent(date: perception.date, kind: .eggs,
                                        detail: tr("Sono nati \(n) ragnetti.", "\(n) spiderlings hatched.")), cap: config.maxHistoryEvents)
        if !state.isCommitted { show(.love, duration: 2.4, force: true) }
    }

    func updateSpiderlings(dt: Double) {
        guard !spiderlings.isEmpty else { return }
        let top = terrain.bounds.maxY + 40
        for i in spiderlings.indices {
            var s = spiderlings[i]
            s.age += dt
            if !s.isBallooning {
                s.velocity = s.velocity.rotated(by: rng.range(-3, 3) * dt)
                s.position = terrain.clamp(s.position + s.velocity * dt)
            } else {
                // Silk streamer out, then the breeze lifts it.
                let t = s.age - s.crawl
                s.thread = min(30, s.thread + dt * 22)
                let lift = t < 1 ? 4 : 22 + min(t * 4, 34)
                s.velocity = Vec2(broodWind * (12 + min(t * 3, 30)) + sin(t * 0.9 + s.sway) * 18, lift)
                s.position = s.position + s.velocity * dt
            }
            spiderlings[i] = s
        }
        spiderlings.removeAll { $0.position.y > top || $0.age > 70 }
    }
}
