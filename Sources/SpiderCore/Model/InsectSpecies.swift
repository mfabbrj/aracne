import Foundation

public enum Rarity: Int, Codable, Comparable, CaseIterable, Sendable {
    case common = 0, uncommon, rare, veryRare

    public static func < (a: Rarity, b: Rarity) -> Bool { a.rawValue < b.rawValue }

    public var localizedName: String {
        switch self {
        case .common: return "Comune"
        case .uncommon: return "Non comune"
        case .rare: return "Raro"
        case .veryRare: return "Rarissimo"
        }
    }
}

public enum FlightStyle: String, Codable, Sendable {
    case hover      // jittery hovering (gnat)
    case zigzag     // erratic zigzag (mosquito)
    case dart       // fast darts with pauses (fly)
    case flutter    // slow fluttering, drawn to light (moths)
    case glide      // slow glide with blinking (firefly)
}

public enum InsectSpecies: String, Codable, CaseIterable, Sendable, CodingKeyRepresentable {
    case gnat, mosquito, housefly, moth, hawkMoth, firefly

    public var displayName: String {
        switch self {
        case .gnat: return "Moscerino"
        case .mosquito: return "Zanzara"
        case .housefly: return "Mosca"
        case .moth: return "Falena"
        case .hawkMoth: return "Farfalla notturna"
        case .firefly: return "Lucciola"
        }
    }

    public var scientificName: String {
        switch self {
        case .gnat: return "Drosophila melanogaster"
        case .mosquito: return "Culex pipiens"
        case .housefly: return "Musca domestica"
        case .moth: return "Tineola bisselliella"
        case .hawkMoth: return "Macroglossum stellatarum"
        case .firefly: return "Luciola italica"
        }
    }

    public var speciesDescription: String {
        switch self {
        case .gnat:
            return "Minuscolo e instancabile, si muove a scatti in piccoli voli stazionari. Uno spuntino leggero ma frequente."
        case .mosquito:
            return "Volo nervoso a zig-zag e zampe lunghissime. Difficile da prevedere, ma resta facilmente impigliato nei fili."
        case .housefly:
            return "Rapida e diffidente: alterna scatti velocissimi a brevi soste. Una preda sostanziosa per chi ha pazienza."
        case .moth:
            return "Ali vellutate e volo incerto. Attratta dalla luce, tende a girare attorno al cursore."
        case .hawkMoth:
            return "Grande e potente, compare soprattutto di sera. Le sue scaglie lasciano polvere dorata sulla tela."
        case .firefly:
            return "Rarissima apparizione notturna. Il suo addome si accende a intermittenza mentre plana lentamente."
        }
    }

    public var rarity: Rarity {
        switch self {
        case .gnat, .mosquito: return .common
        case .housefly: return .uncommon
        case .moth: return .uncommon
        case .hawkMoth: return .rare
        case .firefly: return .veryRare
        }
    }

    public var flightStyle: FlightStyle {
        switch self {
        case .gnat: return .hover
        case .mosquito: return .zigzag
        case .housefly: return .dart
        case .moth, .hawkMoth: return .flutter
        case .firefly: return .glide
        }
    }

    /// Body length in points.
    public var size: Double {
        switch self {
        case .gnat: return 5
        case .mosquito: return 9
        case .housefly: return 10
        case .moth: return 13
        case .hawkMoth: return 20
        case .firefly: return 11
        }
    }

    /// Cruise speed in pt/s.
    public var speed: Double {
        switch self {
        case .gnat: return 45
        case .mosquito: return 70
        case .housefly: return 160
        case .moth: return 55
        case .hawkMoth: return 95
        case .firefly: return 35
        }
    }

    /// Wing beat frequency (Hz) for rendering.
    public var wingBeatHz: Double {
        switch self {
        case .gnat: return 40
        case .mosquito: return 45
        case .housefly: return 35
        case .moth: return 9
        case .hawkMoth: return 22
        case .firefly: return 14
        }
    }

    /// Amount of hunger removed when eaten (0...1).
    public var nutrition: Double {
        switch self {
        case .gnat: return 0.05
        case .mosquito: return 0.08
        case .housefly: return 0.16
        case .moth: return 0.22
        case .hawkMoth: return 0.38
        case .firefly: return 0.3
        }
    }

    public var experience: Double {
        switch self {
        case .gnat: return 4
        case .mosquito: return 6
        case .housefly: return 11
        case .moth: return 15
        case .hawkMoth: return 30
        case .firefly: return 45
        }
    }

    /// Relative spawn weight during the day / at night.
    public func spawnWeight(isNight: Bool) -> Double {
        switch self {
        case .gnat: return isNight ? 2.0 : 4.0
        case .mosquito: return isNight ? 3.5 : 2.0
        case .housefly: return isNight ? 0.6 : 2.5
        case .moth: return isNight ? 2.4 : 0.7
        case .hawkMoth: return isNight ? 0.8 : 0.12
        case .firefly: return isNight ? 0.35 : 0.0
        }
    }

    /// Seconds an insect stays before leaving.
    public var lifetime: ClosedRange<Double> {
        switch self {
        case .gnat: return 40...80
        case .mosquito: return 35...70
        case .housefly: return 25...55
        case .moth: return 45...90
        case .hawkMoth: return 30...60
        case .firefly: return 50...100
        }
    }

    /// Probability per web crossing of getting stuck.
    public var webStickiness: Double {
        switch self {
        case .gnat: return 0.75
        case .mosquito: return 0.8
        case .housefly: return 0.5
        case .moth: return 0.55
        case .hawkMoth: return 0.3
        case .firefly: return 0.6
        }
    }
}
