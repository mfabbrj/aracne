import Foundation

/// Spawns insects over *active* time only (a Poisson process), so nothing accumulates while
/// the app is closed, paused or hidden.
public struct InsectSpawner: Sendable {
    public var timeUntilNext: Double
    private var nextId = 1
    private var lastFrequency: Double?

    public init(rng: inout SeededRandom, config: SimulationConfig) {
        timeUntilNext = InsectSpawner.sampleInterval(rng: &rng, mean: config.insectBaseInterval * 0.5)
    }

    static func sampleInterval(rng: inout SeededRandom, mean: Double) -> Double {
        // Exponential distribution, truncated so gaps are never absurdly short or long.
        let u = max(rng.unit(), 1e-6)
        return (-log(u) * mean).clamped(mean * 0.15, mean * 4)
    }

    public static func pickSpecies(isNight: Bool, date: Date = Date(), hour: Double? = nil, rng: inout SeededRandom) -> InsectSpecies {
        let h = hour ?? Double(Calendar.current.component(.hour, from: date))
        let weights = InsectSpecies.prey.map { $0.spawnWeight(at: date, hour: h, isNight: isNight) }
        var r = rng.unit() * weights.reduce(0, +)
        for (s, w) in zip(InsectSpecies.prey, weights) {
            r -= w
            if r <= 0 { return s }
        }
        return .gnat
    }

    /// A new insect with a fresh id (games, feeding).
    mutating func make(_ species: InsectSpecies, at p: Vec2, exit: Vec2, rng: inout SeededRandom) -> Insect {
        defer { nextId += 1 }
        return Insect(id: nextId, species: species, position: p, exit: exit, rng: &rng)
    }

    /// Returns a new insect when one is due.
    mutating func update(dt: Double, frequency: Double, currentCount: Int, isNight: Bool, date: Date = Date(), hour: Double = 12,
                         terrain: Terrain, config: SimulationConfig, rng: inout SeededRandom) -> Insect? {
        guard frequency > 0 else { return nil }
        // A new frequency takes effect at once instead of after the pending gap.
        if let last = lastFrequency, abs(last - frequency) > 0.01 { timeUntilNext *= last / frequency }
        lastFrequency = frequency
        timeUntilNext -= dt
        guard timeUntilNext <= 0 else { return nil }
        // Full screen: try again shortly rather than waiting a whole gap.
        guard currentCount < config.maxConcurrentInsects else { timeUntilNext = 8; return nil }
        timeUntilNext = InsectSpawner.sampleInterval(rng: &rng, mean: config.insectBaseInterval / frequency)
        let species = InsectSpawner.pickSpecies(isNight: isNight, date: date, hour: hour, rng: &rng)
        let entry = terrain.randomEdgePoint(using: &rng)
        let exit = terrain.randomEdgePoint(using: &rng)
        defer { nextId += 1 }
        return Insect(id: nextId, species: species, position: entry, exit: exit, rng: &rng)
    }
}
