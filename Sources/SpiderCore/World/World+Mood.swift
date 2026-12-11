import Foundation

/// Visible emotions: short emotes above the spider, anger that builds up and cools down, mood.
extension World {

    func show(_ kind: EmoteKind, duration: Double = 1.8, force: Bool = false) {
        // A stronger feeling is not replaced by a milder one while it is still fresh.
        if !force, let cur = emote, cur.age < cur.duration * 0.6, World.priority(cur.kind) > World.priority(kind) { return }
        emote = Emote(kind: kind, duration: duration)
    }

    static func priority(_ k: EmoteKind) -> Int {
        switch k {
        case .angry, .scared: return 3
        case .love, .yum, .proud, .dizzy: return 2
        case .annoyed, .alert, .hungry, .coffee, .nightmare: return 1
        case .curious, .sleepy, .dream: return 0
        }
    }

    func react(to e: WorldEvent) {
        switch e {
        case .webDamaged(let n):
            anger = min(1, anger + 0.1 + Double(n) * 0.06)
            show(anger > 0.35 ? .angry : .annoyed, duration: anger > 0.35 ? 2.4 : 1.6)
        case .poked:
            anger = min(1, anger + 0.05)
            show(fear > anger ? .scared : .annoyed)
        case .startled:
            show(.scared)
        case .pickedUp:
            show(.scared, duration: 1.4)
        case .dropped:
            show(.dizzy, duration: 2.2)
        case .insectEaten, .handFed:
            lastMealTime = simTime
            anger = max(0, anger - 0.2)
            show(.yum, duration: 2)
        case .levelUp, .moltCompleted, .webCompleted:
            show(.proud, duration: 2.4)
        case .gameScored:
            show(.yum, duration: 1.2, force: true)
        case .stateChanged(_, let to):
            switch to {
            case .hunting: show(.alert, duration: 1.2)
            case .watchingCursor: show(.curious, duration: 1.6)
            case .sleeping: show(.sleepy, duration: 3)
            default: break
            }
        default:
            break
        }
    }

    func updateEmotions(dt: Double) {
        anger = max(0, anger - dt / 45)
        if var em = emote {
            em.age += dt
            emote = em.age < em.duration ? em : nil
        }
        // Gentle Zzz while asleep.
        if state == .sleeping && emote == nil && rng.chance(dt * 0.25) { show(.sleepy, duration: 3) }
        // Dozing while resting: rarer Zzz, once it has settled down.
        stillTime = body.speed < 3 ? stillTime + dt : 0
        if state == .resting && stillTime > 5 && emote == nil && rng.chance(dt * 0.1) { show(.sleepy, duration: 2.5) }
    }

    /// How much the spider enjoys being stroked right now (0...1).
    var pettingLiking: Double {
        if isWary { return 0 }
        let familiarity = min(Double(save.stats.timesPetted), 40) / 40 * 0.3
        return (0.7 - personality.shyness * 0.35 - fear * 0.8 - anger * 0.7 + familiarity + (affection - 0.5) * 0.4).clamped(0, 1)
    }

    public var mood: Mood {
        if game != nil { return .playful }
        if anger > 0.45 { return .angry }
        if fear > 0.45 || [.startled, .escaping, .held, .falling].contains(state) { return .scared }
        if state == .sleeping || save.spider.energy < 0.2 { return .sleepy }
        if save.spider.hunger > 0.7 { return .hungry }
        if petGlow > 0.1 || simTime - lastMealTime < 90 { return .happy }
        if boredom > 0.7 { return .bored }
        if [.watchingCursor, .exploring, .chasingCursor, .hunting].contains(state) { return .curious }
        return .calm
    }
}
