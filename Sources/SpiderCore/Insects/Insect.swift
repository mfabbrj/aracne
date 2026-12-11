import Foundation

public enum InsectPhase: Sendable, Equatable {
    case flying
    case landed(remaining: Double)     // resting on the surface (flies)
    case stuck(node: Int)              // caught in the web, struggling
    case grabbed                       // held by the spider
    case wrapped                       // wrapped in silk, being eaten
    case carried                       // held by the user's cursor
    case lure                          // toy fly on a string that follows the cursor
    case scripted                      // moved by a game (fishing, web defence)
    case leaving
}

/// An autonomous flying insect.
public struct Insect: Sendable, Identifiable {
    public let id: Int
    public let species: InsectSpecies
    public var position: Vec2
    public var velocity: Vec2
    public var heading: Double
    public var phase: InsectPhase = .flying
    public var age: Double = 0
    public let lifetime: Double
    public var wingPhase: Double = 0
    public var glow: Double = 0              // firefly light 0...1
    public var struggle: Double = 0          // 0...1 visual shaking when stuck
    public var wrap: Double = 0              // 0...1 silk wrapped around the prey
    public var eaten: Double = 0             // 0...1 progress of the meal
    public var exitPoint: Vec2
    var wanderTarget: Vec2
    var retargetTimer: Double = 0
    var dartPause: Double = 0
    let noise: SmoothNoise
    var noticedBySpider = false
    /// Wrapped and kept in the web for later (larder).
    public var stored = false

    /// A still insect for icons and dream bubbles.
    public static func portrait(_ species: InsectSpecies, at p: Vec2, heading: Double = .pi / 2) -> Insect {
        var r = SeededRandom(seed: 1)
        var i = Insect(id: 0, species: species, position: p, exit: p, rng: &r)
        i.heading = heading
        i.wingPhase = .pi / 3
        return i
    }

    public var isCatchable: Bool {
        switch phase {
        case .flying, .landed, .stuck, .lure: return true
        default: return false
        }
    }

    public var isStuck: Bool { if case .stuck = phase { return true } else { return false } }

    init(id: Int, species: InsectSpecies, position: Vec2, exit: Vec2, rng: inout SeededRandom) {
        self.id = id
        self.species = species
        self.position = position
        velocity = .zero
        heading = 0
        lifetime = rng.range(species.lifetime.lowerBound, species.lifetime.upperBound)
        exitPoint = exit
        wanderTarget = position
        noise = SmoothNoise(seed: rng.range(0, 1000))
    }

    /// Advances flight. `lightSource` (the cursor) attracts moths.
    mutating func update(dt: Double, terrain: Terrain, lightSource: Vec2?, spider: Vec2, rng: inout SeededRandom) {
        age += dt
        wingPhase += dt * species.wingBeatHz * 2 * .pi
        if species == .firefly {
            // Courtship-like blink: ~0.4 s flashes every 2–3 s.
            let cycle = (age * 0.42).truncatingRemainder(dividingBy: 1)
            glow = cycle < 0.18 ? sin(cycle / 0.18 * .pi) : 0
        }

        switch phase {
        case .carried, .lure, .scripted:
            struggle = phase == .carried ? 0.7 : 0
            return
        case .stuck:
            struggle = stored ? 0 : 0.5 + 0.5 * abs(noise.value(age * 6))
            return
        case .grabbed, .wrapped:
            struggle = phase == .grabbed ? 0.6 : 0.15 * abs(noise.value(age * 3))
            return
        case .landed(let remaining):
            let r = remaining - dt
            velocity = .zero
            if r <= 0 || spider.distance(to: position) < 60 { phase = .flying; dartPause = 0 } else { phase = .landed(remaining: r) }
            return
        case .leaving, .flying:
            break
        }

        if age > lifetime, phase == .flying { phase = .leaving }

        let speed = species.speed
        var desired: Vec2
        if phase == .leaving {
            desired = (exitPoint - position).normalized * speed * 1.2
        } else {
            retargetTimer -= dt
            if retargetTimer <= 0 || position.distance(to: wanderTarget) < 20 {
                wanderTarget = terrain.randomPoint(margin: 40, using: &rng)
                retargetTimer = rng.range(2, 6)
            }
            if let light = lightSource, species.flightStyle == .flutter, light.distance(to: position) < 500 {
                // Moths spiral around the light.
                let toLight = light - position
                let orbit = toLight.perpendicular.normalized * 0.8
                wanderTarget = light + orbit * 50
            }
            desired = (wanderTarget - position).normalized * speed
        }

        // Style-specific modulation.
        let n = noise.value(age * 2.2)
        switch species.flightStyle {
        case .hover:
            desired = desired * 0.5 + Vec2(noise.value(age * 9), noise.value(age * 9 + 50)) * speed * 1.2
        case .zigzag:
            desired = desired.rotated(by: n * 1.4) + desired.perpendicular.normalized * sin(age * 7) * speed * 0.7
        case .dart:
            dartPause -= dt
            if dartPause > 0 { desired = .zero }
            else if rng.chance(dt * 0.6) { dartPause = rng.range(0.3, 1.1) }
            if phase == .flying && rng.chance(dt * 0.04) { phase = .landed(remaining: rng.range(1.5, 5)) }
        case .flutter:
            desired = desired.rotated(by: n * 0.9) + Vec2(0, sin(age * 5) * speed * 0.4)
        case .sail:
            desired = desired.rotated(by: n * 0.7) + Vec2(0, sin(age * 3.2) * speed * 0.7)
        case .glide:
            desired = desired.rotated(by: n * 0.5) * 0.8
        }

        let responsiveness = species.flightStyle == .dart ? 7.0 : 3.0
        velocity = velocity.lerp(to: desired, min(1, dt * responsiveness))
        position = position + velocity * dt
        if phase != .leaving { position = terrain.clamp(position) }
        if velocity.length > 3 { heading = velocity.angle }
    }

    var hasLeft: Bool {
        phase == .leaving && position.distance(to: exitPoint) < 12
    }
}
