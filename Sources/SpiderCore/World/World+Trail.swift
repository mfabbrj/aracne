import Foundation

public struct TrailPoint: Sendable {
    public let p: Vec2
    public let t: Double
    /// Joined to the previous point by silk (false after a jump, a fall or a teleport).
    public let joined: Bool
}

/// Draglines left behind while walking, and feeling the web for vibrations.
extension World {
    static let trailLife = 75.0
    static let trailHomeFade = 4.0

    func updateTrail(dt: Double) {
        guard save.settings.showTrails else {
            if !trail.isEmpty { trail.removeAll(); trailRevision += 1 }
            trailFade = 1
            return
        }
        var changed = false
        if isHome, !trail.isEmpty {
            trailFade = max(0, trailFade - dt / World.trailHomeFade)
            if trailFade == 0 { trail.removeAll(); changed = true }
        } else if trailFade < 1 {
            trailFade = min(1, trailFade + dt * 2)
        }
        if trail.isEmpty { trailFade = 1 }
        while let f = trail.first, simTime - f.t > World.trailLife { trail.removeFirst(); changed = true }
        if body.isGrounded, body.speed > 3, state != .buildingWeb, game?.hidden != true {
            let p = spinnerets()
            let last = trail.last
            if last.map({ $0.p.distance(to: p) > 18 * max(body.scale, 0.7) }) ?? true {
                let joined = last.map { $0.p.distance(to: p) < 60 * max(body.scale, 0.7) && simTime - $0.t < 6 } ?? false
                trail.append(TrailPoint(p: p, t: simTime, joined: joined))
                if trail.count > 600 { trail.removeFirst(trail.count - 600) }
                changed = true
            }
        }
        if changed { trailRevision &+= 1 }
    }

    /// Back on its own web, or curled up in the den during focus mode.
    var isHome: Bool {
        if isFocusing { return true }
        guard let w = web, w.isComplete else { return false }
        return body.position.distance(to: w.hub) < max(w.radius * 0.6, 40)
    }

    /// Something touched the web: it turns and plucks a thread to locate it before moving.
    func feelVibration(at p: Vec2) {
        guard let w = web, body.position.distance(to: w.hub) < w.radius * 1.3,
              [.idle, .resting, .hunting, .watchingCursor, .grooming, .climbingWeb].contains(state) else { return }
        pluckTimer = 0.9
        pluckAt = p
    }

    func updateWebFeel() {
        guard let c = perception.cursor, let w = web, w.isComplete, simTime - lastWebFeel > 10,
              c.distance(to: w.hub) < w.radius, body.position.distance(to: w.hub) < w.radius * 0.6,
              (20...500).contains(cursorVel.length), !isFocusing, game == nil else { return }
        lastWebFeel = simTime
        feelVibration(at: c)
        if pluckTimer > 0 { show(.curious, duration: 1.4) }
    }

    func pluckCommand(dt: Double) -> MotorCommand? {
        guard pluckTimer > 0, let p = pluckAt else { return nil }
        guard [.idle, .resting, .hunting, .watchingCursor, .grooming, .climbingWeb].contains(state) else { pluckTimer = 0; return nil }
        pluckTimer -= dt
        var cmd = MotorCommand(faceTarget: p)
        cmd.posture.frontRaise = 0.25 + 0.5 * abs(sin(simTime * 16))
        if let w = web, Int(pluckTimer * 4) != Int((pluckTimer + dt) * 4) { w.pluck(at: body.position, strength: 0.5, radius: 30) }
        return cmd
    }
}
