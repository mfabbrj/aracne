import Foundation

/// Bits that land in the web (leaf, petal, fluff) and that the spider cuts out and drops.
public struct WebLitter: Sendable, Identifiable {
    public let id: Int
    /// 0 leaf, 1 petal, 2 fluff.
    public let kind: Int
    public var position: Vec2
    var node: Int
    public var falling = false
    var velocity = Vec2.zero
    public var angle: Double
    var age = 0.0
    public let seed: Double
}

extension World {

    func updateLitter(dt: Double) {
        if let w = web {
            for i in litter.indices {
                if litter[i].falling {
                    litter[i].age += dt
                    litter[i].velocity = Vec2(litter[i].velocity.x * (1 - dt * 0.8) + sin(litter[i].age * 2.5 + litter[i].seed) * 30 * dt,
                                              max(litter[i].velocity.y - 90 * dt, -70))
                    litter[i].position = litter[i].position + litter[i].velocity * dt
                    litter[i].angle += dt * (1.5 + litter[i].seed)
                } else if litter[i].node < w.nodes.count {
                    litter[i].position = w.nodes[litter[i].node].p
                }
            }
        } else {
            for i in litter.indices where !litter[i].falling { litter[i].falling = true; litter[i].velocity = Vec2(0, -10) }
        }
        let bottom = terrain.bounds.minY - 30
        litter.removeAll { $0.falling && ($0.age > 7 || $0.position.y < bottom) }

        litterTimer -= dt
        if litterTimer <= 0 {
            litterTimer = rng.range(1500, 4200)
            dropLitter()
        }
        cleanCheck -= dt
        if cleanCheck <= 0 {
            cleanCheck = 15
            considerCleaning()
        }
    }

    /// Something blows into the finished web.
    @discardableResult
    func dropLitter() -> Bool {
        guard let w = web, w.isComplete, !isFocusing else { return false }
        let nodes = w.threads.filter { $0.built && $0.intact && ($0.kind == .spiral || $0.kind == .radial) }.map(\.b)
        guard !nodes.isEmpty else { return false }
        let node = nodes[Int(rng.unit() * Double(nodes.count)) % nodes.count]
        let season = Season.of(perception.date)
        let kind = season == .autumn ? (rng.chance(0.75) ? 0 : 2) : season == .spring ? (rng.chance(0.5) ? 1 : 2) : Int(rng.unit() * 3) % 3
        litterSerial += 1
        litter.append(WebLitter(id: litterSerial, kind: kind, position: w.nodes[node].p, node: node, angle: rng.range(0, 2 * .pi), seed: rng.range(0, 3)))
        w.pluck(at: w.nodes[node].p, strength: 1.2, radius: 40)
        // A web full of debris is not worth cleaning: it spins a new one.
        if litter.filter({ !$0.falling }).count >= 4 {
            abandonWeb(detail: tr("Tela troppo sporca: la rifà", "Web too dirty: spinning a new one"))
        }
        return true
    }

    func considerCleaning() {
        guard cleaningId == nil, game == nil, !isFocusing, layingSpot == nil, breakPhase == 0,
              [.idle, .resting, .walking, .exploring, .grooming].contains(state),
              let item = litter.first(where: { !$0.falling }) else { return }
        cleaningId = item.id
        cleanTimer = 0
        cleanWalk = 0
        enter(.walking)
    }

    func cleanCommand(dt: Double) -> MotorCommand? {
        guard let id = cleaningId else { return nil }
        guard let idx = litter.firstIndex(where: { $0.id == id && !$0.falling }), [.walking, .idle].contains(state) else {
            cleaningId = nil
            return nil
        }
        let p = litter[idx].position
        if cleanTimer > 0 {
            cleanTimer -= dt
            var cmd = MotorCommand(faceTarget: p)
            cmd.posture.frontRaise = 0.5 + 0.4 * abs(sin(simTime * 10))
            if cleanTimer <= 0 {
                litter[idx].falling = true
                litter[idx].velocity = Vec2(rng.range(-25, 25), 15)
                web?.pluck(at: p, strength: 1, radius: 35)
                emit(.webCleaned)
                cleaningId = nil
                finish()
            }
            return cmd
        }
        cleanWalk += dt
        if body.position.distance(to: p) < 16 * max(body.scale, 0.8) { cleanTimer = 1.6; return .stop }
        if cleanWalk > 40 { cleaningId = nil; finish(); return .stop }
        return MotorCommand(moveTarget: p, speed: config.walkSpeed * 0.8, arriveRadius: 6)
    }
}
