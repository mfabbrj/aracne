import Foundation

/// XP curve, levels, growth and molt schedule. No level cap: the curve is a power law so
/// each level takes a little longer than the previous one, keeping progression meaningful
/// over months without ever stopping.
public enum Progression {
    static let base = 100.0
    static let exponent = 1.55

    /// Total XP required to reach `level` (level 1 = 0 XP).
    public static func xpRequired(forLevel level: Int) -> Double {
        guard level > 1 else { return 0 }
        return base * pow(Double(level - 1), exponent)
    }

    public static func level(forXP xp: Double) -> Int {
        guard xp > 0 else { return 1 }
        // Invert the curve, then correct for floating point at the boundary.
        var l = Int(floor(pow(xp / base, 1 / exponent))) + 1
        while xpRequired(forLevel: l + 1) <= xp { l += 1 }
        while l > 1 && xpRequired(forLevel: l) > xp { l -= 1 }
        return l
    }

    /// Progress (0...1) from the current level to the next.
    public static func progressToNext(xp: Double) -> Double {
        let l = level(forXP: xp)
        let lo = xpRequired(forLevel: l), hi = xpRequired(forLevel: l + 1)
        return ((xp - lo) / (hi - lo)).clamped01
    }

    /// Level at which the k-th molt (1-based) becomes due: 4, 7, 11, 16, 22, 29, ...
    public static func moltLevel(forMolt k: Int) -> Int {
        2 + k * (k + 3) / 2
    }

    /// Whether a molt is due given the current level and molts already completed.
    public static func isMoltDue(level: Int, moltCount: Int) -> Bool {
        level >= moltLevel(forMolt: moltCount + 1)
    }

    /// Body growth factor: young spiders start small and approach adult size asymptotically.
    public static func growthFactor(moltCount: Int) -> Double {
        0.72 + 0.62 * (1 - exp(-Double(moltCount) / 4.5))
    }

    /// Passive XP for time spent together (small; captures dominate).
    public static let xpPerActiveMinute = 0.35
    public static let xpPerPet = 1.5
    public static let xpPerWebBuilt = 12.0
    public static let xpPerMolt = 20.0

    /// Material descriptor for a shed exoskeleton, evolving with maturity.
    public static func moltMaterial(moltNumber: Int, seed: UInt64) -> String {
        let materials = L10n.isEnglish
            ? ["Translucent amber", "Matte silk", "Pale bronze", "Crystal honey", "Smoky obsidian", "Antique copper", "Burnished pearl", "Smoky quartz"]
            : ["Ambra traslucida", "Seta opaca", "Bronzo pallido", "Miele cristallino", "Ossidiana fumé", "Rame antico", "Perla brunita", "Quarzo affumicato"]
        let finishes = L10n.isEnglish ? ["", ", veined", ", mottled", ", glossy", ", velvety"] : ["", " venata", " screziata", " lucida", " vellutata"]
        let m = materials[min(moltNumber - 1, materials.count - 1).clamped0]
        let f = finishes[Int((seed >> UInt64(moltNumber % 32)) % UInt64(finishes.count))]
        return m + f
    }
}

extension Int {
    var clamped0: Int { Swift.max(0, self) }
}
