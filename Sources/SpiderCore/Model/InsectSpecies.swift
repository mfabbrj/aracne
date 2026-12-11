import Foundation

public enum Rarity: Int, Codable, Comparable, CaseIterable, Sendable {
    case common = 0, uncommon, rare, veryRare, event

    public static func < (a: Rarity, b: Rarity) -> Bool { a.rawValue < b.rawValue }

    public var localizedName: String {
        switch self {
        case .common: return tr("Comune", "Common")
        case .uncommon: return tr("Non comune", "Uncommon")
        case .rare: return tr("Raro", "Rare")
        case .veryRare: return tr("Rarissimo", "Very rare")
        case .event: return tr("Evento speciale", "Special event")
        }
    }
}

public enum FlightStyle: String, Codable, Sendable {
    case hover      // jittery hovering (gnat)
    case zigzag     // erratic zigzag (mosquito)
    case dart       // fast darts with pauses (fly)
    case flutter    // slow fluttering, drawn to light (moths)
    case glide      // slow glide (firefly)
    case sail       // bouncy, wandering flight, not drawn to light (butterfly)
}

public enum InsectSpecies: String, Codable, CaseIterable, Sendable, CodingKeyRepresentable {
    case gnat, mosquito, housefly, moth, hawkMoth, firefly
    case cranefly, ladybug, lacewing, mayfly, butterfly, wasp, dragonfly
    case stagBeetle, peacockMoth      // event species: only at certain times
    case bumblebee, swallowtail       // friendly visitors: never caught or eaten

    struct Traits {
        var it: String, en: String, scientific: String
        var descIT: String, descEN: String
        var rarity: Rarity, flight: FlightStyle
        var size: Double, speed: Double, wingHz: Double
        var nutrition: Double, xp: Double
        var day: Double, night: Double
        var lifetime: ClosedRange<Double>, sticky: Double
    }

    var traits: Traits {
        switch self {
        case .gnat:
            return Traits(it: "Moscerino", en: "Fruit fly", scientific: "Drosophila melanogaster",
                          descIT: "Minuscolo e instancabile, si muove a scatti in piccoli voli stazionari. Uno spuntino leggero ma frequente.",
                          descEN: "Tiny and tireless, it hovers in short jerky bursts. A light but frequent snack.",
                          rarity: .common, flight: .hover, size: 5, speed: 45, wingHz: 40, nutrition: 0.05, xp: 4,
                          day: 4.0, night: 2.0, lifetime: 40...80, sticky: 0.75)
        case .mosquito:
            return Traits(it: "Zanzara", en: "Mosquito", scientific: "Culex pipiens",
                          descIT: "Volo nervoso a zig-zag e zampe lunghissime. Difficile da prevedere, ma resta facilmente impigliata nei fili.",
                          descEN: "Nervous zigzag flight and very long legs. Hard to predict, but easily tangled in silk.",
                          rarity: .common, flight: .zigzag, size: 9, speed: 70, wingHz: 45, nutrition: 0.08, xp: 6,
                          day: 2.0, night: 3.5, lifetime: 35...70, sticky: 0.8)
        case .housefly:
            return Traits(it: "Mosca", en: "Housefly", scientific: "Musca domestica",
                          descIT: "Rapida e diffidente: alterna scatti velocissimi a brevi soste. Una preda sostanziosa per chi ha pazienza.",
                          descEN: "Quick and wary: lightning darts and short rests. A hearty meal for a patient hunter.",
                          rarity: .uncommon, flight: .dart, size: 10, speed: 160, wingHz: 35, nutrition: 0.16, xp: 11,
                          day: 2.5, night: 0.6, lifetime: 25...55, sticky: 0.5)
        case .moth:
            return Traits(it: "Falena", en: "Moth", scientific: "Tineola bisselliella",
                          descIT: "Ali vellutate e volo incerto. Attratta dalla luce, tende a girare attorno al cursore.",
                          descEN: "Velvety wings and wobbly flight. Drawn to light, it likes to circle the cursor.",
                          rarity: .uncommon, flight: .flutter, size: 13, speed: 55, wingHz: 9, nutrition: 0.22, xp: 15,
                          day: 0.7, night: 2.4, lifetime: 45...90, sticky: 0.55)
        case .hawkMoth:
            return Traits(it: "Sfinge", en: "Hawk moth", scientific: "Macroglossum stellatarum",
                          descIT: "Grande e potente, vola veloce come un colibrì. Le sue scaglie lasciano polvere dorata sulla tela.",
                          descEN: "Big and powerful, it flies like a hummingbird. Its scales leave golden dust on the web.",
                          rarity: .rare, flight: .flutter, size: 20, speed: 95, wingHz: 22, nutrition: 0.38, xp: 30,
                          day: 0.12, night: 0.8, lifetime: 30...60, sticky: 0.3)
        case .firefly:
            return Traits(it: "Lucciola", en: "Firefly", scientific: "Luciola italica",
                          descIT: "Rarissima apparizione notturna. Il suo addome si accende a intermittenza mentre plana lentamente.",
                          descEN: "A very rare night visitor. Its abdomen blinks on and off as it slowly glides.",
                          rarity: .veryRare, flight: .glide, size: 11, speed: 35, wingHz: 14, nutrition: 0.3, xp: 45,
                          day: 0, night: 0.35, lifetime: 50...100, sticky: 0.6)
        case .cranefly:
            return Traits(it: "Tipula", en: "Crane fly", scientific: "Tipula oleracea",
                          descIT: "Sembra una zanzara gigante, ma è innocua. Zampe lunghissime e fragili che si impigliano ovunque.",
                          descEN: "Looks like a giant mosquito but is harmless. Its long, fragile legs get caught on everything.",
                          rarity: .common, flight: .hover, size: 15, speed: 30, wingHz: 45, nutrition: 0.14, xp: 9,
                          day: 1.0, night: 1.3, lifetime: 40...80, sticky: 0.85)
        case .ladybug:
            return Traits(it: "Coccinella", en: "Ladybird", scientific: "Coccinella septempunctata",
                          descIT: "Rossa a puntini neri, apre le elitre per volare. Il suo colore avverte: non è un boccone dolce.",
                          descEN: "Red with black spots, it opens its wing cases to fly. Its colours warn that it is not a sweet bite.",
                          rarity: .uncommon, flight: .glide, size: 7, speed: 40, wingHz: 80, nutrition: 0.1, xp: 9,
                          day: 1.4, night: 0.15, lifetime: 40...80, sticky: 0.6)
        case .lacewing:
            return Traits(it: "Crisopa", en: "Green lacewing", scientific: "Chrysoperla carnea",
                          descIT: "Verde tenue, con ali trasparenti e venate come un merletto. Di notte cerca la luce.",
                          descEN: "Pale green, with clear wings veined like lace. At night it looks for light.",
                          rarity: .uncommon, flight: .flutter, size: 12, speed: 35, wingHz: 12, nutrition: 0.12, xp: 12,
                          day: 0.5, night: 1.4, lifetime: 45...90, sticky: 0.8)
        case .mayfly:
            return Traits(it: "Efemera", en: "Mayfly", scientific: "Ephemera danica",
                          descIT: "Vive un giorno solo. Ali erette e tre lunghi filamenti in coda la rendono inconfondibile.",
                          descEN: "Lives for a single day. Upright wings and three long tail filaments make it unmistakable.",
                          rarity: .rare, flight: .glide, size: 14, speed: 40, wingHz: 18, nutrition: 0.14, xp: 18,
                          day: 0.7, night: 0.25, lifetime: 20...40, sticky: 0.7)
        case .butterfly:
            return Traits(it: "Cavolaia", en: "Cabbage white", scientific: "Pieris brassicae",
                          descIT: "Farfalla bianca dalle punte nere, vola a saltelli di giorno. Ali grandi: si impiglia a fatica.",
                          descEN: "A white butterfly with black wingtips, bobbing along by day. Big wings make it hard to catch.",
                          rarity: .rare, flight: .sail, size: 17, speed: 60, wingHz: 8, nutrition: 0.25, xp: 24,
                          day: 0.5, night: 0, lifetime: 30...60, sticky: 0.45)
        case .wasp:
            return Traits(it: "Vespa", en: "Wasp", scientific: "Vespula vulgaris",
                          descIT: "Gialla e nera, veloce e combattiva. Catturarla richiede coraggio e un balzo preciso.",
                          descEN: "Yellow and black, fast and feisty. Catching one takes courage and a precise leap.",
                          rarity: .rare, flight: .dart, size: 13, speed: 140, wingHz: 110, nutrition: 0.3, xp: 35,
                          day: 0.35, night: 0.02, lifetime: 20...45, sticky: 0.35)
        case .dragonfly:
            return Traits(it: "Libellula", en: "Dragonfly", scientific: "Anax imperator",
                          descIT: "La regina dell'aria: quattro ali, occhi enormi e un volo da cacciatrice. Una preda leggendaria.",
                          descEN: "Queen of the air: four wings, huge eyes and a hunter's flight. A legendary catch.",
                          rarity: .veryRare, flight: .dart, size: 26, speed: 180, wingHz: 30, nutrition: 0.5, xp: 60,
                          day: 0.1, night: 0, lifetime: 20...40, sticky: 0.2)
        case .stagBeetle:
            return Traits(it: "Cervo volante", en: "Stag beetle", scientific: "Lucanus cervus",
                          descIT: "Il coleottero più grande d'Europa, con mandibole enormi a forma di corna. Vola goffo e rumoroso nelle sere d'inizio estate.",
                          descEN: "Europe's largest beetle, with huge antler-like jaws. It flies clumsily and noisily on early-summer evenings.",
                          rarity: .event, flight: .glide, size: 24, speed: 45, wingHz: 40, nutrition: 0.6, xp: 90,
                          day: 0, night: 0, lifetime: 40...70, sticky: 0.3)
        case .peacockMoth:
            return Traits(it: "Pavonia maggiore", en: "Great peacock moth", scientific: "Saturnia pyri",
                          descIT: "La falena più grande d'Europa, con un grande occhio su ogni ala. Si fa vedere solo nelle notti di luna piena.",
                          descEN: "Europe's largest moth, with a big eyespot on each wing. It only shows up on full-moon nights.",
                          rarity: .event, flight: .flutter, size: 28, speed: 50, wingHz: 7, nutrition: 0.55, xp: 90,
                          day: 0, night: 0, lifetime: 50...90, sticky: 0.45)
        case .bumblebee:
            return Traits(it: "Bombo", en: "Bumblebee", scientific: "Bombus terrestris",
                          descIT: "Peloso, rotondo e ronzante. Passa a salutare, si posa un momento vicino al ragno e riparte verso i fiori.",
                          descEN: "Furry, round and buzzing. It drops by to say hello, rests a moment near the spider and heads off to the flowers.",
                          rarity: .rare, flight: .hover, size: 14, speed: 55, wingHz: 120, nutrition: 0, xp: 0,
                          day: 0, night: 0, lifetime: 60...90, sticky: 0)
        case .swallowtail:
            return Traits(it: "Macaone", en: "Swallowtail", scientific: "Papilio machaon",
                          descIT: "Grande farfalla gialla e nera con due code sulle ali posteriori. Una visita rara e gentile.",
                          descEN: "A large yellow and black butterfly with two tails on its hind wings. A rare, gentle visitor.",
                          rarity: .rare, flight: .sail, size: 22, speed: 50, wingHz: 6, nutrition: 0, xp: 0,
                          day: 0, night: 0, lifetime: 60...90, sticky: 0)
        }
    }

    /// Friendly visitors: they come to see the spider and are never hunted.
    public var isFriend: Bool { self == .bumblebee || self == .swallowtail }
    /// Species that can be caught (bestiary, achievements, spawns).
    public static var prey: [InsectSpecies] { allCases.filter { !$0.isFriend } }
    public static var friends: [InsectSpecies] { allCases.filter(\.isFriend) }

    public var displayName: String { tr(traits.it, traits.en) }
    public var scientificName: String { traits.scientific }
    public var speciesDescription: String { tr(traits.descIT, traits.descEN) }
    public var rarity: Rarity { traits.rarity }
    public var flightStyle: FlightStyle { traits.flight }
    /// Body length in points.
    public var size: Double { traits.size }
    /// Cruise speed in pt/s.
    public var speed: Double { traits.speed }
    /// Wing beat frequency (Hz) for rendering.
    public var wingBeatHz: Double { traits.wingHz }
    /// Amount of hunger removed when eaten (0...1).
    public var nutrition: Double { traits.nutrition }
    public var experience: Double { traits.xp }
    /// Relative spawn weight during the day / at night.
    public func spawnWeight(isNight: Bool) -> Double { isNight ? traits.night : traits.day }

    /// Spawn weight at a given moment: day/night, season, and the windows of event species.
    public func spawnWeight(at date: Date, hour: Double, isNight: Bool) -> Double {
        let season = Season.of(date)
        switch self {
        case .stagBeetle:
            let m = Calendar.current.component(.month, from: date)
            return (m == 6 || m == 7) && hour >= 19 && hour < 23.5 ? 0.22 : 0
        case .peacockMoth:
            return isNight && season != .winter && Moon.isFull(date) ? 0.3 : 0
        case .bumblebee, .swallowtail:
            return 0
        default:
            return spawnWeight(isNight: isNight) * seasonalFactor(season)
        }
    }

    func seasonalFactor(_ s: Season) -> Double {
        let f: [InsectSpecies: [Double]] = [          // spring, summer, autumn, winter
            .firefly: [0.6, 2.2, 0.1, 0], .butterfly: [1.3, 1.5, 0.5, 0.05], .mayfly: [2.0, 0.8, 0.2, 0],
            .cranefly: [1.0, 1.0, 2.0, 0.3], .ladybug: [1.5, 1.0, 1.2, 0.3], .mosquito: [0.9, 1.8, 1.0, 0.3],
            .wasp: [0.6, 1.5, 1.3, 0.05], .dragonfly: [0.8, 1.6, 0.6, 0], .moth: [1.0, 1.0, 1.4, 0.6],
            .hawkMoth: [0.8, 1.4, 0.8, 0.1], .lacewing: [1.2, 1.2, 0.8, 0.4],
        ]
        guard let row = f[self] else { return 1 }
        return row[[Season.spring, .summer, .autumn, .winter].firstIndex(of: s)!]
    }

    public var isEvent: Bool { rarity == .event }

    /// When an event species can be met (shown in the bestiary before it is found).
    public var appearanceHint: String? {
        switch self {
        case .stagBeetle: return tr("Appare solo a giugno e luglio, la sera tra le 19 e le 23.", "Only appears in June and July, in the evening between 7 and 11 pm.")
        case .peacockMoth: return tr("Appare solo nelle notti di luna piena, tranne d'inverno.", "Only appears on full-moon nights, except in winter.")
        default: return nil
        }
    }
    /// Seconds an insect stays before leaving.
    public var lifetime: ClosedRange<Double> { traits.lifetime }
    /// Probability per web crossing of getting stuck.
    public var webStickiness: Double { traits.sticky }
}
