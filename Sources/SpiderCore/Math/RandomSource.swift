import Foundation

/// Deterministic, seedable PRNG (SplitMix64) so simulations are reproducible in tests.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    public mutating func unit() -> Double { Double.random(in: 0..<1, using: &self) }
    public mutating func range(_ lo: Double, _ hi: Double) -> Double { lo + (hi - lo) * unit() }
    public mutating func chance(_ p: Double) -> Bool { unit() < p }

    /// Approximately normal sample (Irwin–Hall, 4 terms).
    public mutating func gaussian(mean: Double = 0, sd: Double = 1) -> Double {
        let s = unit() + unit() + unit() + unit() - 2
        return mean + s * sd * 1.732
    }
}

/// Smooth 1D value noise for organic idle micro-motion.
public struct SmoothNoise: Sendable {
    private let seed: Double
    public init(seed: Double) { self.seed = seed }

    private func hash(_ i: Int) -> Double {
        let v = sin(Double(i) * 127.1 + seed * 311.7) * 43758.5453
        return v - floor(v)
    }

    /// Returns value in [-1, 1].
    public func value(_ t: Double) -> Double {
        let i = Int(floor(t))
        let f = t - floor(t)
        let u = f * f * (3 - 2 * f)
        return lerp(hash(i), hash(i + 1), u) * 2 - 1
    }
}
