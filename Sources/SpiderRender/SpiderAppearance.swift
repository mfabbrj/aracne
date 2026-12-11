import CoreGraphics
import SpiderCore

/// RGBA color with simple blending helpers (kept independent of AppKit).
public struct RGBA: Sendable, Equatable {
    public var r: Double, g: Double, b: Double, a: Double
    public init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) { self.r = r; self.g = g; self.b = b; self.a = a }

    public func mix(_ o: RGBA, _ t: Double) -> RGBA {
        RGBA(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t, a + (o.a - a) * t)
    }
    public func scaled(_ k: Double) -> RGBA { RGBA((r * k).clamped01, (g * k).clamped01, (b * k).clamped01, a) }
    public func alpha(_ x: Double) -> RGBA { RGBA(r, g, b, x) }
    public var cg: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
}

/// Natural coloration derived from the spider's seed; pattern contrast and hair density
/// mature with each molt.
public struct SpiderAppearance: Sendable {
    public var base: RGBA          // overall cuticle color
    public var dark: RGBA          // pattern / joint bands
    public var light: RGBA         // marginal bands, folium
    public var hair: RGBA
    public var patternContrast: Double
    public var hairDensity: Int
    public var bandedLegs: Bool
    public var patternSeed: UInt64

    static let palettes: [(RGBA, RGBA, RGBA, RGBA)] = [
        // House-spider brown
        (RGBA(0.42, 0.31, 0.22), RGBA(0.16, 0.11, 0.08), RGBA(0.70, 0.58, 0.44), RGBA(0.55, 0.45, 0.35)),
        // Grey wolf-spider
        (RGBA(0.40, 0.37, 0.33), RGBA(0.14, 0.13, 0.12), RGBA(0.68, 0.64, 0.57), RGBA(0.60, 0.57, 0.52)),
        // Rust orb-weaver
        (RGBA(0.52, 0.30, 0.17), RGBA(0.20, 0.10, 0.06), RGBA(0.83, 0.62, 0.40), RGBA(0.66, 0.46, 0.30)),
        // Charcoal jumping spider
        (RGBA(0.20, 0.19, 0.19), RGBA(0.06, 0.06, 0.06), RGBA(0.62, 0.60, 0.56), RGBA(0.45, 0.43, 0.40)),
        // Sand / tan
        (RGBA(0.60, 0.50, 0.36), RGBA(0.27, 0.20, 0.13), RGBA(0.86, 0.78, 0.62), RGBA(0.74, 0.66, 0.52)),
    ]

    public init(seed: UInt64, moltCount: Int) {
        var rng = SeededRandom(seed: seed)
        let p = SpiderAppearance.palettes[Int(seed % UInt64(SpiderAppearance.palettes.count))]
        let jitter = rng.range(0.9, 1.1)
        base = p.0.scaled(jitter)
        dark = p.1
        light = p.2
        hair = p.3
        let maturity = 1 - exp(-Double(moltCount) / 3)
        patternContrast = 0.35 + 0.55 * maturity
        hairDensity = 3 + Int(maturity * 4)
        bandedLegs = rng.chance(0.7)
        patternSeed = seed
    }

    /// Applies molt-cycle tints: pale & soft right after a molt, darker just before one.
    public func tinted(teneral: Double, premolt: Double) -> SpiderAppearance {
        var a = self
        let pale = RGBA(0.93, 0.87, 0.74)
        a.base = base.mix(pale, teneral * 0.75).scaled(1 - premolt * 0.35)
        a.dark = dark.mix(pale, teneral * 0.5).scaled(1 - premolt * 0.2)
        a.light = light.mix(pale, teneral * 0.6)
        a.hair = hair.mix(pale, teneral * 0.6)
        a.patternContrast = patternContrast * (1 - teneral * 0.7)
        return a
    }

    /// Translucent amber shell look for exuviae.
    public static func exuvia(seed: UInt64) -> SpiderAppearance {
        var a = SpiderAppearance(seed: seed, moltCount: 0)
        a.base = RGBA(0.86, 0.72, 0.50, 0.55)
        a.dark = RGBA(0.55, 0.42, 0.28, 0.55)
        a.light = RGBA(0.96, 0.90, 0.76, 0.5)
        a.hair = RGBA(0.80, 0.70, 0.55, 0.45)
        a.patternContrast = 0.25
        return a
    }
}
