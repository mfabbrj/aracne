import Foundation

/// Persistent identity and vital state of the spider.
public struct SpiderRecord: Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var birthDate: Date
    public var appearanceSeed: UInt64
    public var totalXP: Double
    public var activeSeconds: Double        // age = time actually lived with the user
    public var moltCount: Int
    public var pendingMolt: Bool
    public var hunger: Double               // 0 = full, 1 = starving
    public var energy: Double               // 0 = exhausted, 1 = rested
    public var insectsEaten: Int

    public init(id: UUID = UUID(), name: String = "", birthDate: Date = Date(), appearanceSeed: UInt64 = UInt64.random(in: 1...UInt64.max)) {
        self.id = id
        self.name = name
        self.birthDate = birthDate
        self.appearanceSeed = appearanceSeed
        totalXP = 0
        activeSeconds = 0
        moltCount = 0
        pendingMolt = false
        hunger = 0.35
        energy = 0.9
        insectsEaten = 0
    }

    public var level: Int { Progression.level(forXP: totalXP) }
    public var growth: Double { Progression.growthFactor(moltCount: moltCount) }
}

public struct BestiaryEntry: Codable, Equatable, Sendable {
    public var species: InsectSpecies
    public var encounters: Int
    public var captures: Int
    public var firstSeen: Date?
    public var firstCapture: Date?

    public init(species: InsectSpecies) {
        self.species = species; encounters = 0; captures = 0
    }

    public var isDiscovered: Bool { captures > 0 }
}

public struct MoltRecord: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var moltNumber: Int
    public var level: Int
    public var sizeFactor: Double           // body scale of the shed exuvia
    public var appearanceSeed: UInt64
    public var materialName: String
    public var imageFile: String?           // relative to the Molts folder
    public var ageSecondsAtMolt: Double

    public init(id: UUID = UUID(), date: Date, moltNumber: Int, level: Int, sizeFactor: Double,
                appearanceSeed: UInt64, materialName: String, imageFile: String?, ageSecondsAtMolt: Double) {
        self.id = id; self.date = date; self.moltNumber = moltNumber; self.level = level
        self.sizeFactor = sizeFactor; self.appearanceSeed = appearanceSeed
        self.materialName = materialName; self.imageFile = imageFile; self.ageSecondsAtMolt = ageSecondsAtMolt
    }
}

public enum PhotoReason: String, Codable, Sendable, CaseIterable {
    case manual, newSpecies, molt, levelUp, rareBehavior, newWeb

    public var localizedName: String {
        switch self {
        case .manual: return tr("Scatto manuale", "Manual shot")
        case .newSpecies: return tr("Nuova specie catturata", "New species caught")
        case .molt: return tr("Muta", "Molting")
        case .levelUp: return tr("Nuovo livello", "New level")
        case .rareBehavior: return tr("Comportamento raro", "Rare behaviour")
        case .newWeb: return tr("Nuova ragnatela", "New web")
        }
    }
}

public struct PhotoRecord: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var reason: PhotoReason
    public var caption: String
    public var fileName: String
    public var level: Int

    public init(id: UUID = UUID(), date: Date, reason: PhotoReason, caption: String, fileName: String, level: Int) {
        self.id = id; self.date = date; self.reason = reason; self.caption = caption
        self.fileName = fileName; self.level = level
    }
}

public enum HistoryKind: String, Codable, Sendable {
    case born, levelUp, molt, capture, newSpecies, webBuilt, webDestroyed, renamed, petted, dropped, rare
    case eggs, visit
}

public struct Trophy: Codable, Equatable, Sendable {
    public var species: InsectSpecies
    public var anchor: Vec2
    public var webSeed: UInt64

    public init(species: InsectSpecies, anchor: Vec2, webSeed: UInt64) {
        self.species = species; self.anchor = anchor; self.webSeed = webSeed
    }
}

public struct EggSac: Codable, Equatable, Sendable {
    public var laidAt: Date
    public var hatchAt: Date
    public var position: Vec2
    /// Where its silk strands are tied (a screen edge or the web frame).
    public var attach: Vec2

    public init(laidAt: Date, hatchAt: Date, position: Vec2, attach: Vec2) {
        self.laidAt = laidAt; self.hatchAt = hatchAt; self.position = position; self.attach = attach
    }
}

public struct HistoryEvent: Codable, Equatable, Sendable {
    public var date: Date
    public var kind: HistoryKind
    public var detail: String

    public init(date: Date, kind: HistoryKind, detail: String) {
        self.date = date; self.kind = kind; self.detail = detail
    }
}

/// Root of everything persisted to disk.
public struct SaveData: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var spider: SpiderRecord
    public var stats: BehaviorStats
    public var bestiary: [InsectSpecies: BestiaryEntry]
    public var molts: [MoltRecord]
    public var photos: [PhotoRecord]
    /// Seconds of presence per local day, keyed "yyyy-MM-dd".
    public var calendar: [String: Double]
    public var history: [HistoryEvent]
    public var settings: AppSettings
    public var lastSavedAt: Date
    public var lastSessionEnd: Date?
    public var web: WebBlueprint?
    public var lastPosition: Vec2?
    /// Optional so saves from before games existed still decode.
    public var gameStats: GameStats?
    public var games: GameStats {
        get { gameStats ?? GameStats() }
        set { gameStats = newValue }
    }
    /// Achievement id → unlock date.
    public var achievements: [String: Date]?
    /// Focus mode end (the spider sleeps and stays still until then).
    public var focusUntil: Date?
    /// Egg sac waiting to hatch, when the last one was laid and how many broods hatched.
    public var eggSac: EggSac?
    public var lastEggSac: Date?
    public var broodsHatched: Int?
    /// Diary: one page per local day ("yyyy-MM-dd").
    public var diary: [String: DiaryDay]?
    /// Friendly visitors seen, by species.
    public var visits: [InsectSpecies: Int]?
    /// Wrapped prey kept in the web for later.
    public var larder: [InsectSpecies]?
    /// Bond with the user, 0…1 (nil = 0.5).
    public var affection: Double?
    /// Bond with the lodger, 0…1.
    public var companionAffinity: Double?
    /// Seconds of presence per hour of the day, slowly fading (habits).
    public var hourly: [Double]?
    /// Days on which the morning greeting and the evening bedtime already happened.
    public var habitGreetDay: String?
    public var habitSleepDay: String?
    /// After a bad day the spider stays wary until then (or until you feed it).
    public var waryUntil: Date?
    /// Souvenirs of rare prey hanging by the current web.
    public var trophies: [Trophy]?

    public init(spider: SpiderRecord = SpiderRecord(), settings: AppSettings = AppSettings()) {
        schemaVersion = SaveData.currentSchemaVersion
        self.spider = spider
        stats = BehaviorStats()
        bestiary = [:]
        molts = []
        photos = []
        calendar = [:]
        history = [HistoryEvent(date: spider.birthDate, kind: .born, detail: tr("Un nuovo ragno è arrivato sul desktop.", "A new spider has arrived on the desktop."))]
        self.settings = settings
        lastSavedAt = Date()
        lastSessionEnd = nil
    }

    public var personality: Personality { Personality.derive(from: stats) }

    public mutating func appendHistory(_ e: HistoryEvent, cap: Int) {
        history.append(e)
        if history.count > cap { history.removeFirst(history.count - cap) }
    }

    public func entry(for s: InsectSpecies) -> BestiaryEntry { bestiary[s] ?? BestiaryEntry(species: s) }
}

public enum DayKey {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    public static func key(for date: Date, timeZone: TimeZone = .current) -> String {
        formatter.timeZone = timeZone
        return formatter.string(from: date)
    }

    public static func date(from key: String, timeZone: TimeZone = .current) -> Date? {
        formatter.timeZone = timeZone
        return formatter.date(from: key)
    }
}
