import Foundation

/// A 3D point projected on the desktop plane plus its height above the surface.
public struct Joint: Sendable, Equatable {
    public var p: Vec2
    public var h: Double
    public init(_ p: Vec2, _ h: Double) { self.p = p; self.h = h }
}

/// Rendered state of one leg: hip → knee (femur) → ankle (tibia) → foot (metatarsus+tarsus).
public struct LegPose: Sendable, Equatable {
    public var hip: Joint
    public var knee: Joint
    public var ankle: Joint
    public var foot: Joint
    public var planted: Bool
}

/// Static anatomy of one leg in the body frame (x = forward, y = left), at scale 1.
struct LegAnatomy {
    let index: Int            // 0..3 left front→back, 4..7 right front→back
    let hipLocal: Vec2
    let restLocal: Vec2
    let femur: Double
    let tibia: Double
    let metatarsus: Double
    /// +1 knees bend toward the head (legs I, II), -1 toward the abdomen (III, IV).
    let kneeBias: Double

    var side: Double { index < 4 ? 1 : -1 }
    var pair: Int { index % 4 }

    static func make(index: Int) -> LegAnatomy {
        let pair = index % 4
        let side: Double = index < 4 ? 1 : -1
        // Hip angles around the cephalothorax and rest angles of the feet (radians from forward).
        let hipAngles = [0.62, 1.18, 1.75, 2.30]
        let restAngles = [0.48, 1.18, 1.98, 2.62]
        let reaches = [43.0, 37.0, 33.0, 41.0]
        let hipRadius = [5.4, 6.0, 6.0, 5.2]
        let hip = Vec2.fromAngle(hipAngles[pair] * side, length: hipRadius[pair]) + Vec2(1.0, 0)
        let rest = Vec2.fromAngle(restAngles[pair] * side, length: reaches[pair])
        let total = reaches[pair] * 1.22
        return LegAnatomy(index: index, hipLocal: hip, restLocal: rest,
                          femur: total * 0.40, tibia: total * 0.33, metatarsus: total * 0.27,
                          kneeBias: pair < 2 ? 1 : -1)
    }
}

/// Mutable state of one leg.
struct LegState {
    var foot: Vec2
    var footH: Double = 0
    var stepping = false
    var stepT = 0.0
    var stepDuration = 0.15
    var stepFrom = Vec2.zero
    var stepTo = Vec2.zero
    var stepLift = 5.0
    var offRestTime = 0.0
}

/// Posture modifiers requested by the behavior layer.
public struct Posture: Sendable, Equatable {
    public var crouch: Double = 0        // 0 standing … 1 pressed flat (pre-pounce / hiding)
    public var frontRaise: Double = 0    // raises leg pair I (threat / curiosity)
    public var groom: GroomMode = .none
    public var airborne: Double = 0      // 0 grounded … 1 legs free (held, jumping, hanging)
    public var tuck: Double = 0          // pulls legs in (sleep, molt, fear)
    public var alert: Double = 0         // raises body slightly, palps still

    public enum GroomMode: Sendable, Equatable { case none, frontLegs, palps, rearLegs }

    public init(crouch: Double = 0, frontRaise: Double = 0, groom: GroomMode = .none,
                airborne: Double = 0, tuck: Double = 0, alert: Double = 0) {
        self.crouch = crouch; self.frontRaise = frontRaise; self.groom = groom
        self.airborne = airborne; self.tuck = tuck; self.alert = alert
    }

    public static let standing = Posture()
}

/// Eight-legged procedural rig: two-bone IK per leg, alternating-tetrapod gait, posture blending.
public final class LegRig {
    static let groupA: Set<Int> = [0, 5, 2, 7]   // L1 R2 L3 R4
    let anatomy: [LegAnatomy]
    var legs: [LegState]
    private let noise: [SmoothNoise]
    private var time = 0.0

    public private(set) var poses: [LegPose] = []
    /// Leg length multiplier (shorter, chubbier legs for the cute style).
    public var legScale: Double = 1

    public init(position: Vec2, heading: Double, scale: Double, seed: UInt64 = 1) {
        anatomy = (0..<8).map(LegAnatomy.make)
        noise = (0..<8).map { SmoothNoise(seed: Double(seed % 997) + Double($0) * 13.7) }
        legs = anatomy.map { a in
            LegState(foot: position + (a.restLocal * scale).rotated(by: heading))
        }
        poses = []
    }

    /// Re-plants every foot at its rest position (after teleport, landing, etc.).
    public func reset(position: Vec2, heading: Double, scale: Double) {
        for i in 0..<8 {
            let a = anatomy[i]
            legs[i] = LegState(foot: position + (a.hipLocal * scale + (a.restLocal - a.hipLocal) * (scale * legScale)).rotated(by: heading))
        }
    }

    public var plantedCount: Int { legs.filter { !$0.stepping && $0.footH < 0.5 }.count }
    public var anyStepping: Bool { legs.contains { $0.stepping } }

    /// Number of steps started since creation (used for footstep audio).
    public private(set) var stepCounter = 0

    /// Advances the rig.
    /// - Parameters:
    ///   - velocity: body velocity (pt/s), used to lead foot placement.
    ///   - angularVelocity: rad/s.
    ///   - hipHeight: current height of the hips above the surface.
    public func update(dt: Double, position: Vec2, heading: Double, velocity: Vec2, angularVelocity: Double,
                       scale: Double, hipHeight: Double, posture: Posture) {
        time += dt
        let speed = velocity.length
        let stepDuration = (0.10 + 0.14 * exp(-speed / (85 * scale)))
        let threshold = (10 + min(speed, 220 * scale) * 0.05) * scale
        let lift = (4.0 + min(speed, 200 * scale) * 0.025) * scale
        let airborne = posture.airborne

        // 1. Advance steps in progress.
        for i in 0..<8 where legs[i].stepping {
            legs[i].stepT += dt / legs[i].stepDuration
            if legs[i].stepT >= 1 {
                legs[i].stepping = false
                legs[i].foot = legs[i].stepTo
                legs[i].footH = 0
                legs[i].offRestTime = 0
            } else {
                let t = legs[i].stepT
                let e = t * t * (3 - 2 * t)
                legs[i].foot = legs[i].stepFrom.lerp(to: legs[i].stepTo, e)
                legs[i].footH = sin(.pi * t) * legs[i].stepLift
            }
        }

        // 2. Desired targets & step triggering (only when grounded).
        if airborne < 0.5 {
            var desired = [Vec2](repeating: .zero, count: 8)
            for i in 0..<8 {
                desired[i] = restTarget(i, position: position, heading: heading, scale: scale, posture: posture)
                    + velocity * (stepDuration * 0.55)
                if abs(angularVelocity) > 0.01 {
                    let rel = desired[i] - position
                    desired[i] = position + rel.rotated(by: angularVelocity * stepDuration * 0.5)
                }
            }
            // Candidate legs sorted by how far they are from where they should be.
            let order = (0..<8).sorted { legs[$0].foot.distance(to: desired[$0]) > legs[$1].foot.distance(to: desired[$1]) }
            let moving = speed > 4 * scale || abs(angularVelocity) > 0.15
            for i in order where !legs[i].stepping && !isPostureControlled(i, posture) {
                let err = legs[i].foot.distance(to: desired[i])
                var shouldStep = false
                if moving {
                    shouldStep = err > threshold
                } else if err > 2.5 * scale {
                    legs[i].offRestTime += dt
                    shouldStep = legs[i].offRestTime > 0.45 || err > threshold
                }
                guard shouldStep, canStep(i, emergency: err > threshold * 2.4) else { continue }
                legs[i].stepping = true
                legs[i].stepT = 0
                legs[i].stepDuration = moving ? stepDuration : 0.16
                legs[i].stepFrom = legs[i].foot
                // Overshoot slightly in the travel direction so the next step is not immediate.
                let lead = moving ? velocity * (stepDuration * 0.35) : .zero
                legs[i].stepTo = desired[i] + lead
                legs[i].stepLift = moving ? lift : 3 * scale
                stepCounter += 1
            }
        }

        // 3. Solve every leg.
        let h = time
        var out: [LegPose] = []
        out.reserveCapacity(8)
        for i in 0..<8 {
            let a = anatomy[i]
            let hip = position + (a.hipLocal * scale).rotated(by: heading)
            var foot = legs[i].foot
            var footH = legs[i].footH

            // Free-leg pose (held / jumping / hanging) blended over the planted pose.
            if airborne > 0 {
                let n = noise[i].value(h * 2.3 + Double(i))
                let curl = 0.55 + 0.25 * posture.tuck
                let free = position + (a.restLocal * (scale * legScale * (1 - curl * 0.5))).rotated(by: heading + n * 0.25 * (1 - posture.tuck))
                let freeH = hipHeight * 0.4 + (6 + 4 * n) * scale * (1 - posture.tuck * 0.6)
                foot = foot.lerp(to: free, airborne)
                footH = lerp(footH, freeH, airborne)
                if airborne > 0.98 { legs[i].foot = foot; legs[i].footH = 0; legs[i].stepping = false }
            }

            // Posture-controlled legs.
            if posture.frontRaise > 0 && a.pair == 0 {
                let wave = noise[i].value(h * 1.7) * 0.15
                let raised = position + (Vec2(a.restLocal.x * 0.85, a.restLocal.y * 0.6) * (scale * legScale)).rotated(by: heading + wave)
                foot = foot.lerp(to: raised, posture.frontRaise)
                footH = lerp(footH, 16 * scale, posture.frontRaise)
            }
            if posture.groom != .none {
                let g = groomTarget(i, posture.groom, position: position, heading: heading, scale: scale, t: h)
                if let g {
                    foot = foot.lerp(to: g.0, 0.9)
                    footH = lerp(footH, g.1, 0.9)
                }
            }
            if posture.tuck > 0 && airborne < 0.5 {
                let tucked = position + (a.restLocal * (scale * legScale * 0.62)).rotated(by: heading)
                foot = foot.lerp(to: tucked, posture.tuck * 0.6)
            }

            out.append(solve(a, hip: hip, hipH: hipHeight, foot: foot, footH: footH, heading: heading, scale: scale,
                             planted: !legs[i].stepping && airborne < 0.5))
        }
        poses = out
    }

    private func isPostureControlled(_ i: Int, _ p: Posture) -> Bool {
        let pair = anatomy[i].pair
        if p.frontRaise > 0.3 && pair == 0 { return true }
        switch p.groom {
        case .frontLegs, .palps: return pair == 0
        case .rearLegs: return pair == 3
        case .none: return false
        }
    }

    private func restTarget(_ i: Int, position: Vec2, heading: Double, scale: Double, posture: Posture) -> Vec2 {
        let a = anatomy[i]
        // Crouching spreads the legs slightly; tucking pulls them in.
        let spread = (1 + posture.crouch * 0.12 - posture.tuck * 0.25) * legScale
        return position + (a.hipLocal * scale + (a.restLocal - a.hipLocal) * (scale * spread)).rotated(by: heading)
    }

    /// Gait coordination: a leg may lift only if its neighbours and its partner group are down.
    private func canStep(_ i: Int, emergency: Bool) -> Bool {
        let side = i < 4 ? 0 : 4
        let pair = i % 4
        let contralateral = (i + 4) % 8
        var neighbours = [contralateral]
        if pair > 0 { neighbours.append(side + pair - 1) }
        if pair < 3 { neighbours.append(side + pair + 1) }
        if neighbours.contains(where: { legs[$0].stepping }) { return false }
        let inA = LegRig.groupA.contains(i)
        let otherGroupStepping = (0..<8).contains { j in legs[j].stepping && LegRig.groupA.contains(j) != inA }
        if otherGroupStepping && !emergency { return false }
        // Never fewer than five feet on the ground.
        return legs.filter({ $0.stepping }).count < 3
    }

    private func groomTarget(_ i: Int, _ mode: Posture.GroomMode, position: Vec2, heading: Double, scale: Double, t: Double) -> (Vec2, Double)? {
        let a = anatomy[i]
        let fwd = Vec2.fromAngle(heading)
        let left = fwd.perpendicular
        switch mode {
        case .frontLegs, .palps:
            guard a.pair == 0 else { return nil }
            // Legs I pulled to the chelicerae and rubbed alternately.
            let phase = sin(t * 9 + (a.side > 0 ? 0 : .pi))
            let p = position + fwd * ((mode == .palps ? 9 : 12) + 3 * phase) * scale + left * (a.side * (3 + 1.5 * phase)) * scale
            return (p, (6 + 2 * phase) * scale)
        case .rearLegs:
            guard a.pair == 3 else { return nil }
            let phase = sin(t * 7 + (a.side > 0 ? 0 : .pi))
            let p = position - fwd * (20 + 4 * phase) * scale + left * (a.side * 7) * scale
            return (p, (7 + 2 * phase) * scale)
        case .none:
            return nil
        }
    }

    /// Two-bone IK in the vertical plane through hip and foot; the distal bone is split into
    /// tibia + metatarsus with a slight bend so the leg reads as articulated.
    private func solve(_ a: LegAnatomy, hip: Vec2, hipH: Double, foot: Vec2, footH: Double, heading: Double, scale: Double, planted: Bool) -> LegPose {
        let f1 = a.femur * scale * legScale
        let f2 = (a.tibia + a.metatarsus) * scale * legScale
        var flat = foot - hip
        var d = flat.length
        let dirH = d > 1e-6 ? flat / d : Vec2.fromAngle(heading + a.side * 1.5)
        let dh = hipH - footH
        var c = (d * d + dh * dh).squareRoot()
        let maxC = (f1 + f2) * 0.995
        var footP = foot
        var fh = footH
        if c > maxC {
            // Out of reach: pull the effective foot toward the hip along the chord.
            let k = maxC / c
            d *= k
            flat = dirH * d
            footP = hip + flat
            fh = hipH - dh * k
            c = maxC
        }
        let minC = abs(f1 - f2) + 0.5
        c = max(c, minC)
        let alpha = acos(((f1 * f1 + c * c - f2 * f2) / (2 * f1 * c)).clamped(-1, 1))
        let beta = atan2(hipH - fh, max(d, 1e-6))
        let elev = alpha - beta
        let kneeHoriz = f1 * cos(elev)
        let kneeH = hipH + f1 * sin(elev)

        // Lateral knee bias: front legs bow forward, rear legs backward (seen from above).
        let fwd = Vec2.fromAngle(heading)
        var perp = dirH.perpendicular
        if perp.dot(fwd) * a.kneeBias < 0 { perp = -perp }
        let knee = hip + dirH * kneeHoriz + perp * (f1 * 0.10)

        // Ankle (tibia/metatarsus joint), slightly below the straight line.
        let ratio = a.tibia / (a.tibia + a.metatarsus)
        let anklePos = knee.lerp(to: footP, ratio) + perp * (f2 * 0.04)
        _ = ratio
        let ankleH = max(lerp(kneeH, fh, ratio) - f2 * 0.06, fh + 0.6 * scale)

        return LegPose(hip: Joint(hip, hipH), knee: Joint(knee, kneeH), ankle: Joint(anklePos, ankleH),
                       foot: Joint(footP, fh), planted: planted)
    }
}
