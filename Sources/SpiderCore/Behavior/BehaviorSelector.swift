import Foundation

/// Snapshot of everything the decision layer looks at. Built by `World` every evaluation.
public struct BrainInput: Sendable {
    public var hunger = 0.3
    public var energy = 0.8
    public var fear = 0.0
    public var boredom = 0.3                 // grows while nothing happens, drives exploration
    public var personality = Personality.neutral
    public var isNight = false
    public var circadianSleepiness = 0.0     // 0...1 from time of day and nocturnality
    public var userIdleSeconds = 0.0

    public var cursorEnabled = true
    public var cursorDistance = Double.infinity
    public var cursorSpeed = 0.0
    public var playBoost = 0.0               // > 0 while a game is running
    public var cursorPreyLikeness = 0.0      // 0...1, slow erratic motion looks like prey
    public var cursorRecentlyMoved = false

    public var nearestInsectDistance = Double.infinity
    public var insectStuckInWeb = false
    public var insectsVisible = 0

    public var webAllowed = true
    public var hasWeb = false
    public var webComplete = false
    public var webDamage = 0.0
    public var webRebuildCooldownOver = true
    public var distanceToHub = Double.infinity

    public var pendingMolt = false
    public var randomAnimationFrequency = 0.5
    public var secondsSinceGroom = 0.0
    public var secondsSinceHang = 0.0
    public var scale = 1.0
    public var affection = 0.5
    public var wary = false

    public init() {}
}

/// Pure utility scoring for every voluntary state. Reflex states (startled, escaping, held,
/// falling) and sequence states (attacking, eating) are entered by events, not by scores, and
/// therefore return nil here.
public enum BehaviorSelector {
    public static let voluntaryStates: [BehaviorState] = [
        .idle, .walking, .exploring, .watchingCursor, .chasingCursor, .hunting, .resting, .sleeping,
        .buildingWeb, .climbingWeb, .hanging, .grooming, .molting,
    ]

    public static func score(_ s: BehaviorState, _ i: BrainInput) -> Double? {
        let p = i.personality
        let tired = 1 - i.energy
        switch s {
        case .idle:
            return 0.22 + (1 - p.activity) * 0.1

        case .walking:
            return 0.12 + p.activity * 0.12 + i.boredom * 0.1

        case .exploring:
            guard i.energy > 0.25 else { return nil }
            return i.boredom * (0.35 + p.curiosity * 0.45) * (0.5 + i.energy * 0.5) + (i.userIdleSeconds > 300 ? 0.05 : 0)

        case .watchingCursor:
            guard i.cursorEnabled, i.cursorDistance < 420 * max(i.scale, 0.7), i.cursorRecentlyMoved else { return nil }
            let closeness = 1 - min(i.cursorDistance / (420 * max(i.scale, 0.7)), 1)
            return 0.18 + p.cursorInterest * 0.35 + closeness * 0.2 + p.curiosity * 0.1 - p.shyness * 0.12 + (i.affection - 0.5) * 0.3 + (i.wary ? 0.15 : 0)

        case .chasingCursor:
            guard i.cursorEnabled, i.energy > 0.3, i.cursorPreyLikeness > 0.35, i.cursorDistance < 380 * max(i.scale, 0.7) else { return nil }
            return 0.2 + i.cursorPreyLikeness * 0.25 + p.cursorInterest * 0.3 + p.aggression * 0.1 + i.hunger * 0.1 - p.shyness * 0.25
                + (i.affection - 0.5) * 0.3 - (i.wary ? 0.6 : 0)

        case .hunting:
            guard i.insectsVisible > 0 else { return nil }
            let near = i.insectStuckInWeb ? 1.0 : 1 - min(i.nearestInsectDistance / 600, 1)
            guard i.insectStuckInWeb || i.nearestInsectDistance < (i.playBoost > 0 ? 2000 : 600) else { return nil }
            return i.playBoost + 0.3 + i.hunger * 0.55 + p.huntingDrive * 0.25 + near * 0.2 + (i.insectStuckInWeb ? 0.35 : 0) - tired * 0.15

        case .resting:
            return tired * 0.75 + (1 - p.activity) * 0.12 + (i.hasWeb && i.webComplete ? 0.04 : 0)

        case .sleeping:
            guard i.energy < 0.6 || i.circadianSleepiness > 0.6 else { return nil }
            return tired * 0.6 + i.circadianSleepiness * 0.45 + (i.userIdleSeconds > 600 ? 0.1 : 0) - 0.1

        case .buildingWeb:
            guard i.webAllowed, i.energy > 0.3 else { return nil }
            if !i.hasWeb {
                guard i.webRebuildCooldownOver else { return nil }
                return 0.32 + i.energy * 0.15 + (i.isNight ? 0.12 : 0)
            }
            if !i.webComplete { return 0.5 + i.energy * 0.1 }
            if i.webDamage > 0.02 { return 0.3 + i.webDamage * 0.6 }
            return nil

        case .climbingWeb:
            guard i.hasWeb, i.webComplete, i.distanceToHub > 10 * i.scale else { return nil }
            return 0.2 + (1 - p.activity) * 0.12 + tired * 0.15 + p.shyness * 0.08

        case .hanging:
            guard i.secondsSinceHang > 240, i.energy > 0.35 else { return nil }
            return 0.06 + i.randomAnimationFrequency * 0.18 + p.curiosity * 0.05

        case .grooming:
            guard i.secondsSinceGroom > 50 else { return nil }
            return 0.12 + i.randomAnimationFrequency * 0.22 + min(i.secondsSinceGroom / 900, 0.15)

        case .molting:
            guard i.pendingMolt, i.energy > 0.2, i.fear < 0.3 else { return nil }
            return 1.6

        default:
            return nil
        }
    }

    /// Best voluntary state and its score.
    public static func best(_ i: BrainInput, excluding: Set<BehaviorState> = []) -> (BehaviorState, Double) {
        var best: (BehaviorState, Double) = (.idle, 0)
        for s in voluntaryStates where !excluding.contains(s) {
            if let v = score(s, i), v > best.1 { best = (s, v) }
        }
        return best
    }

    /// Time-of-day sleepiness: diurnal spiders sleep at night, nocturnal ones in the afternoon.
    public static func circadianSleepiness(hour: Double, nocturnality: Double) -> Double {
        // Diurnal curve peaks at 3am, nocturnal peaks at 2pm.
        let diurnal = 0.5 + 0.5 * cos((hour - 3) / 24 * 2 * .pi)
        let nocturnal = 0.5 + 0.5 * cos((hour - 14) / 24 * 2 * .pi)
        let w = smoothstep(0.35, 0.75, nocturnality)
        return (diurnal * (1 - w) + nocturnal * w) * 0.85
    }
}
