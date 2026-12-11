import Foundation

/// What the behavior layer asks the body to do this frame.
public struct MotorCommand: Sendable, Equatable {
    public var moveTarget: Vec2?
    public var speed: Double              // desired cruise speed (pt/s, at scale 1)
    public var faceTarget: Vec2?          // look at this point (overrides travel heading when stopped)
    public var posture: Posture
    public var arriveRadius: Double

    public init(moveTarget: Vec2? = nil, speed: Double = 0, faceTarget: Vec2? = nil,
                posture: Posture = .standing, arriveRadius: Double = 4) {
        self.moveTarget = moveTarget; self.speed = speed; self.faceTarget = faceTarget
        self.posture = posture; self.arriveRadius = arriveRadius
    }

    public static let stop = MotorCommand()
}

/// Physical mode of the body.
public enum LocomotionMode: Sendable, Equatable {
    case ground
    case held(target: Vec2)
    case jump(from: Vec2, to: Vec2, t: Double, duration: Double, apex: Double)
    /// Hanging on a dragline from `anchor` (pendulum), `length` of silk paid out.
    case pendulum(anchor: Vec2, length: Double)
}

/// Body kinematics + leg rig. Pure simulation, no rendering.
public final class Locomotion {
    public private(set) var position: Vec2
    public private(set) var heading: Double
    public private(set) var velocity = Vec2.zero
    public private(set) var angularVelocity = 0.0
    public private(set) var hipHeight: Double
    public private(set) var elevation = 0.0       // extra lift toward the viewer (held)
    public private(set) var mode: LocomotionMode = .ground
    public private(set) var posture = Posture.standing
    public private(set) var abdomenSwing = 0.0
    public private(set) var bodyRoll = Vec2.zero
    public var scale: Double
    public let rig: LegRig
    let config: SimulationConfig
    private var pendulumVel = Vec2.zero
    private var heldVelocity = Vec2.zero
    private var time = 0.0
    private let breath: SmoothNoise

    public init(position: Vec2, heading: Double, scale: Double, config: SimulationConfig = .standard, seed: UInt64 = 1) {
        self.position = position
        self.heading = heading
        self.scale = scale
        self.config = config
        hipHeight = config.bodyHeight * scale
        rig = LegRig(position: position, heading: heading, scale: scale, seed: seed)
        breath = SmoothNoise(seed: Double(seed % 1000) * 0.37)
    }

    public var speed: Double { velocity.length }
    public var forward: Vec2 { Vec2.fromAngle(heading) }
    public var isGrounded: Bool { if case .ground = mode { return true } else { return false } }
    public var isJumping: Bool { if case .jump = mode { return true } else { return false } }

    public var draglineAnchor: Vec2? {
        if case .pendulum(let a, _) = mode { return a }
        return nil
    }

    // MARK: Mode changes

    public func teleport(to p: Vec2, heading h: Double? = nil) {
        position = p
        velocity = .zero
        if let h { heading = h }
        rig.reset(position: p, heading: heading, scale: scale)
    }

    public func beginHeld(at p: Vec2) {
        mode = .held(target: p)
        heldVelocity = .zero
    }

    public func updateHeld(target p: Vec2) {
        if case .held = mode { mode = .held(target: p) }
    }

    /// Starts a ballistic jump. Returns false if already airborne.
    @discardableResult
    public func beginJump(to target: Vec2, terrain: Terrain) -> Bool {
        guard isGrounded else { return false }
        let to = terrain.clamp(target)
        let dist = position.distance(to: to)
        let duration = (0.18 + dist / (900 * max(scale, 0.5))).clamped(0.18, 0.55)
        mode = .jump(from: position, to: to, t: 0, duration: duration, apex: min(28, 8 + dist * 0.12) * scale)
        heading = (to - position).angle
        return true
    }

    /// Releases the spider into a fall on a dragline attached at the current point.
    public func beginFall(initialVelocity: Vec2) {
        mode = .pendulum(anchor: position + Vec2(0, 1), length: 1)
        pendulumVel = initialVelocity.clampedLength(900)
    }

    /// Hangs from an anchor straight away (descending on silk from a perch).
    public func beginHanging(anchor: Vec2) {
        mode = .pendulum(anchor: anchor, length: max(4, anchor.distance(to: position)))
        pendulumVel = .zero
    }

    /// Changes the paid-out silk length while hanging (negative = climb).
    public func adjustDragline(by delta: Double, maxLength: Double) {
        if case .pendulum(let a, let l) = mode {
            mode = .pendulum(anchor: a, length: (l + delta).clamped(2, maxLength))
        }
    }

    /// Slides the top of the dragline (fishing game).
    public func moveDraglineAnchor(to a: Vec2) {
        if case .pendulum(_, let l) = mode { mode = .pendulum(anchor: a, length: l) }
    }

    /// Grabs the surface at the current position: legs re-plant, silk is released.
    public func land() {
        mode = .ground
        velocity = .zero
        pendulumVel = .zero
        elevation = 0
        rig.reset(position: position, heading: heading, scale: scale)
    }

    // MARK: Update

    /// - Returns: true when a jump has just landed (for sound and behavior).
    @discardableResult
    public func update(dt: Double, command: MotorCommand, terrain: Terrain, speedMultiplier: Double) -> Bool {
        time += dt
        var landed = false
        let prevHeading = heading
        let prevPos = position
        posture = blend(posture, command.posture, dt: dt)
        var airborne = 0.0

        switch mode {
        case .ground:
            updateGround(dt: dt, command: command, terrain: terrain, speedMultiplier: speedMultiplier)
            elevation = damp(elevation, 0, rate: 10, dt: dt)

        case .held(let target):
            airborne = 1
            let toTarget = target - position
            heldVelocity = toTarget * 18
            position = position + heldVelocity * dt
            if toTarget.length < 0.5 { position = target }
            // Dangle: head points away from the grip with a little sway.
            let sway = breath.value(time * 1.3) * 0.35
            let desiredHeading = -Double.pi / 2 + sway + (heldVelocity.x * 0.002).clamped(-0.8, 0.8)
            heading = heading + wrapAngle(desiredHeading - heading) * min(1, dt * 6)
            elevation = damp(elevation, 1, rate: 8, dt: dt)
            velocity = heldVelocity

        case .jump(let from, let to, var t, let duration, let apex):
            airborne = 1
            t += dt / duration
            if t >= 1 {
                position = to
                mode = .ground
                velocity = (to - from).normalized * 30
                rig.reset(position: position, heading: heading, scale: scale)
                landed = true
            } else {
                position = from.lerp(to: to, t)
                elevation = 4 * t * (1 - t) * (apex / (20 * scale)).clamped01
                mode = .jump(from: from, to: to, t: t, duration: duration, apex: apex)
                velocity = (to - from) / duration
            }

        case .pendulum(let anchor, let length):
            airborne = 1
            // Point mass on an inextensible line with gravity (screen-down) and drag.
            let g = Vec2(0, -980)
            pendulumVel += g * dt
            pendulumVel *= exp(-1.4 * dt)
            var next = position + pendulumVel * dt
            var rel = next - anchor
            var curLength = length
            if rel.length > length {
                // Paying out silk while falling fast, up to a natural limit; then the line catches.
                let freeFallLimit = 150 * scale
                if length < freeFallLimit {
                    curLength = min(rel.length, freeFallLimit)
                    mode = .pendulum(anchor: anchor, length: curLength)
                }
                if rel.length > curLength {
                    rel = rel.normalized * curLength
                    next = anchor + rel
                    let radial = rel.normalized
                    pendulumVel -= radial * pendulumVel.dot(radial)
                }
            }
            position = terrain.clamp(next)
            velocity = pendulumVel
            // Hangs head-down along the line.
            let desired = (position - anchor).length > 1 ? (position - anchor).angle : -Double.pi / 2
            heading = heading + wrapAngle(desired - heading) * min(1, dt * 8)
            elevation = damp(elevation, 0.25, rate: 4, dt: dt)
        }

        angularVelocity = dt > 0 ? wrapAngle(heading - prevHeading) / dt : 0
        // Abdomen lags behind turns and sways with lateral acceleration.
        abdomenSwing = damp(abdomenSwing, (-angularVelocity * 0.08).clamped(-0.35, 0.35), rate: 6, dt: dt)
        let lateral = (position - prevPos).dot(forward.perpendicular)
        bodyRoll = bodyRoll.lerp(to: forward.perpendicular * (lateral * 0.2).clamped(-1.5, 1.5), min(1, dt * 8))

        // Hip height: crouch lowers, alert raises, fewer planted feet lowers slightly; breathing bob.
        let base = config.bodyHeight * scale
        let planted = Double(rig.plantedCount)
        var targetH = base * (1 - 0.6 * posture.crouch + 0.25 * posture.alert - 0.35 * posture.tuck)
        targetH -= (8 - planted) * 0.25 * scale
        targetH += breath.value(time * 0.6) * 0.3 * scale
        hipHeight = damp(hipHeight, max(2 * scale, targetH), rate: 12, dt: dt)

        var rigPosture = posture
        rigPosture.airborne = max(airborne, posture.airborne)
        rig.update(dt: dt, position: position + bodyRoll, heading: heading, velocity: velocity,
                   angularVelocity: angularVelocity, scale: scale, hipHeight: hipHeight, posture: rigPosture)
        return landed
    }

    private func updateGround(dt: Double, command: MotorCommand, terrain: Terrain, speedMultiplier: Double) {
        let maxSpeed = command.speed * scale * speedMultiplier
        var desiredVel = Vec2.zero
        var desiredHeading = heading

        if let target = command.moveTarget {
            let to = target - position
            let dist = to.length
            if dist > command.arriveRadius {
                let dir = to / dist
                // Arrival slowdown.
                let arrive = min(1, dist / (40 * scale))
                var s = maxSpeed * max(arrive, 0.25)
                // Turn before moving when the target is behind.
                let angleErr = abs(wrapAngle(dir.angle - heading))
                if angleErr > 1.3 { s *= 0.15 } else if angleErr > 0.6 { s *= 0.6 }
                desiredVel = forward.lerp(to: dir, 0.35).normalized * s
                desiredHeading = dir.angle
            }
        }
        if desiredVel.lengthSquared < 1, let face = command.faceTarget {
            let d = face - position
            if d.length > 2 { desiredHeading = d.angle }
        }

        // Acceleration-limited velocity.
        let dv = desiredVel - velocity
        let accel = desiredVel.lengthSquared > velocity.lengthSquared ? config.acceleration : config.deceleration
        velocity += dv.clampedLength(accel * scale * dt * max(speedMultiplier, 0.6))

        // Turn-rate-limited heading.
        let maxTurn = config.turnRate * (1 + velocity.length / (150 * scale)) * dt
        heading = wrapAngle(heading + wrapAngle(desiredHeading - heading).clamped(-maxTurn, maxTurn))

        var next = position + velocity * dt
        if !terrain.contains(next) {
            next = terrain.clamp(next)
            velocity = (next - position) / max(dt, 1e-6)
        }
        position = next
    }

    private func blend(_ a: Posture, _ b: Posture, dt: Double) -> Posture {
        let r = 9.0
        var p = Posture()
        p.crouch = damp(a.crouch, b.crouch, rate: r, dt: dt)
        p.frontRaise = damp(a.frontRaise, b.frontRaise, rate: r, dt: dt)
        p.airborne = damp(a.airborne, b.airborne, rate: r * 1.5, dt: dt)
        p.tuck = damp(a.tuck, b.tuck, rate: r * 0.6, dt: dt)
        p.alert = damp(a.alert, b.alert, rate: r, dt: dt)
        p.groom = b.groom
        return p
    }
}
