import Foundation

/// Change in the desktop window layout near which the spider may react.
public enum WindowChange: Sendable, Equatable {
    case appeared(Rect)
    case closed(Rect)
    case moved(from: Rect, to: Rect)

    public var rect: Rect {
        switch self {
        case .appeared(let r), .closed(let r): return r
        case .moved(_, let r): return r
        }
    }
}

/// Everything the platform layer feeds the simulation each frame.
public struct Perception: Sendable {
    public var cursor: Vec2?
    public var windows: [Rect] = []
    /// Frontmost application window (the one being worked in), if known.
    public var activeWindow: Rect?
    public var windowChanges: [WindowChange] = []
    public var userIdleSeconds: Double = 0
    public var date: Date = Date()
    public var hour: Double = 12

    /// Battery charge 0…1 (nil on desktops) and whether it is plugged in.
    public var battery: Double? = nil
    public var charging = true

    public init(cursor: Vec2? = nil, windows: [Rect] = [], activeWindow: Rect? = nil, windowChanges: [WindowChange] = [],
                userIdleSeconds: Double = 0, date: Date = Date(), hour: Double = 12) {
        self.cursor = cursor; self.windows = windows; self.activeWindow = activeWindow; self.windowChanges = windowChanges
        self.userIdleSeconds = userIdleSeconds; self.date = date; self.hour = hour
    }

    public var isNight: Bool { hour < 6.5 || hour >= 20.5 }
}

/// Notable things that happened during a simulation step.
public enum WorldEvent: Sendable, Equatable {
    case stateChanged(from: BehaviorState, to: BehaviorState)
    case insectAppeared(InsectSpecies)
    case insectStuckInWeb(InsectSpecies)
    case insectCaught(InsectSpecies, aerial: Bool)
    case insectEscaped(InsectSpecies)
    case insectEaten(InsectSpecies)
    case newSpecies(InsectSpecies)
    case levelUp(Int)
    case moltStarted
    case moltCompleted(MoltRecord)
    case webStarted
    case webCompleted
    case webDamaged(threads: Int)
    case webRepaired
    case webAbandoned
    case startled
    case petted
    case poked
    case pickedUp
    case dropped
    case landedJump
    case footstep
    case silkLaid
    case rareBehavior(String)
    case handFed(InsectSpecies)
    case gameStarted(GameKind)
    case gameScored(GameKind, score: Int)
    case gameEnded(GameKind, score: Int, record: Bool)
    case achievementUnlocked(String)
    case hungerChanged(Int)          // 0 fed, 1 hungry, 2 starving
    case userReturned
    case focusChanged(Bool)
    case eggSacLaid
    case eggsHatched(Int)
    case friendVisited(InsectSpecies)
    case breakReminder
    case preyStored(InsectSpecies)
    case webCleaned
    case courtship(String)
    case badDay
    case batteryLow
    case batteryCharged
    case trophyHung(InsectSpecies)
    case waitedForYou
}

public enum GameKind: String, Codable, Sendable {
    case lure   // a toy fly on a string follows the cursor; the spider pounces on it
    case rush   // a short shower of insects around the spider: catch as many as possible
    case hide   // hide and seek: the spider peeks from a screen edge, click it to find it
    case fishing  // the spider dangles on a thread: scroll to raise/lower it, move the mouse to steer, catch passing insects
    case defense  // insects fly at the web: wasps tear it (click them away), the others get stuck and are eaten

    public var localizedName: String {
        switch self {
        case .lure: return tr("Esca", "Lure")
        case .rush: return tr("Pioggia di insetti", "Insect rain")
        case .hide: return tr("Nascondino", "Hide and seek")
        case .fishing: return tr("Pesca al filo", "Thread fishing")
        case .defense: return tr("Difendi la tela", "Defend the web")
        }
    }
}

/// A running play session.
public struct GameSession: Sendable, Equatable {
    public let kind: GameKind
    public let duration: Double
    public internal(set) var remaining: Double
    public internal(set) var score = 0
    var spawnTimer = 0.0
    var lureId: Int?
    // Hide and seek.
    public static let hideRounds = 3
    public static let hideRoundTime = 25.0
    public internal(set) var round = 0
    public internal(set) var found = 0
    public internal(set) var hidden = false
    var hideSpot: Vec2?
    var hideInward = Vec2(1, 0)
    var hideTime = 0.0
    var pause = 0.0
    // Fishing and web defence.
    var scriptedIds: [Int] = []
    var fishDepth = 140.0
    var fishAnchor: Vec2?
    var targets: [Int: Vec2] = [:]
    public internal(set) var shooed = 0
    public internal(set) var waspHits = 0
}

/// Lifetime results of play sessions (stored in the save).
public struct GameStats: Codable, Equatable, Sendable {
    public var handFed = 0
    public var lureGames = 0
    public var lureCatches = 0
    public var lureBest = 0
    public var rushGames = 0
    public var rushBest = 0
    public var hideGames = 0
    public var hideFound = 0
    public var hideBest = 0
    public var fishingGames = 0
    public var fishingBest = 0
    public var defenseGames = 0
    public var defenseBest = 0
    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func i(_ k: CodingKeys) -> Int { (try? c.decodeIfPresent(Int.self, forKey: k)) ?? 0 }
        handFed = i(.handFed); lureGames = i(.lureGames); lureCatches = i(.lureCatches); lureBest = i(.lureBest)
        rushGames = i(.rushGames); rushBest = i(.rushBest)
        hideGames = i(.hideGames); hideFound = i(.hideFound); hideBest = i(.hideBest)
        fishingGames = i(.fishingGames); fishingBest = i(.fishingBest)
        defenseGames = i(.defenseGames); defenseBest = i(.defenseBest)
    }
}

/// Facial expression (used by the cute style).
public enum SpiderExpression: Sendable, Equatable {
    case neutral, happy, scared, sleepy, focused, angry
}

/// A short reaction shown above the spider.
public enum EmoteKind: String, Sendable, Equatable, CaseIterable {
    case love, annoyed, angry, scared, alert, curious, sleepy, yum, proud, dizzy, hungry, coffee, dream, nightmare
}

extension EmoteKind {
    public var localizedName: String {
        switch self {
        case .love: return tr("Gli piace: lo stai coccolando", "Loves it: you're cuddling it")
        case .annoyed: return tr("Infastidito", "Annoyed")
        case .angry: return tr("Arrabbiato", "Angry")
        case .scared: return tr("Spaventato", "Scared")
        case .alert: return tr("Ha visto una preda", "Spotted prey")
        case .curious: return tr("Incuriosito", "Curious")
        case .hungry: return tr("Ha fame", "Hungry")
        case .coffee: return tr("Ti ricorda di fare una pausa", "Reminds you to take a break")
        case .dream: return tr("Sogna", "Dreaming")
        case .nightmare: return tr("Ha un incubo", "Having a nightmare")
        case .sleepy: return tr("Dorme", "Asleep")
        case .yum: return tr("Soddisfatto: ha mangiato", "Satisfied: just ate")
        case .proud: return tr("Orgoglioso", "Proud")
        case .dizzy: return tr("Stordito", "Dizzy")
        }
    }
}

public struct Emote: Sendable, Equatable {
    public let kind: EmoteKind
    public internal(set) var age: Double = 0
    public let duration: Double
    /// What a dream bubble shows (nil = the cursor).
    public internal(set) var dream: InsectSpecies? = nil
    /// 0...1 fade in/out envelope.
    public var visibility: Double {
        min(1, age / 0.15) * min(1, max(0, duration - age) / 0.35)
    }
}

/// Overall mood, derived from drives and recent events.
public enum Mood: String, Sendable, CaseIterable {
    case happy, playful, calm, curious, angry, scared, sleepy, hungry, bored

    public var localizedName: String {
        switch self {
        case .happy: return tr("Felice", "Happy")
        case .playful: return tr("Giocherellone", "Playful")
        case .calm: return tr("Tranquillo", "Calm")
        case .curious: return tr("Curioso", "Curious")
        case .angry: return tr("Arrabbiato", "Angry")
        case .scared: return tr("Spaventato", "Scared")
        case .sleepy: return tr("Assonnato", "Sleepy")
        case .hungry: return tr("Affamato", "Hungry")
        case .bored: return tr("Annoiato", "Bored")
        }
    }

    /// SF Symbol name for the UI.
    public var symbol: String {
        switch self {
        case .happy: return "heart.fill"
        case .playful: return "gamecontroller.fill"
        case .calm: return "leaf.fill"
        case .curious: return "eyes"
        case .angry: return "flame.fill"
        case .scared: return "exclamationmark.triangle.fill"
        case .sleepy: return "moon.zzz.fill"
        case .hungry: return "fork.knife"
        case .bored: return "hourglass"
        }
    }
}

/// Full pose of the spider for rendering (all in global desktop coordinates).
public struct SpiderPose: Sendable {
    public var position: Vec2
    public var heading: Double
    public var hipHeight: Double
    public var elevation: Double
    public var scale: Double
    public var abdomenSwing: Double
    public var legs: [LegPose]
    public var palpPhase: Double
    public var palpRaise: Double
    public var chelicerae: Double
    public var breathing: Double
    public var teneral: Double            // 0 normal … 1 freshly molted (pale, soft)
    public var premolt: Double            // 0 … 1 darkening before molt
    public var appearanceSeed: UInt64
    public var moltCount: Int
    public var isExuvia: Bool
    public var eyesShine: Double
    public var style: SpiderStyle = .realistic
    public var look = SpiderLook()
    public var expression: SpiderExpression = .neutral
    /// Gaze relative to the heading (radians), and how far the pupils travel (0...1).
    public var lookAngle: Double = 0
    public var lookAmount: Double = 0
    public var blink: Double = 0          // 0 open … 1 closed
    public var bounce: Double = 0         // -1...1 squash & stretch phase × walking speed

    public init(position: Vec2, heading: Double, hipHeight: Double, elevation: Double, scale: Double,
                abdomenSwing: Double, legs: [LegPose], palpPhase: Double, palpRaise: Double, chelicerae: Double,
                breathing: Double, teneral: Double, premolt: Double, appearanceSeed: UInt64, moltCount: Int,
                isExuvia: Bool, eyesShine: Double) {
        self.position = position; self.heading = heading; self.hipHeight = hipHeight; self.elevation = elevation
        self.scale = scale; self.abdomenSwing = abdomenSwing; self.legs = legs; self.palpPhase = palpPhase
        self.palpRaise = palpRaise; self.chelicerae = chelicerae; self.breathing = breathing
        self.teneral = teneral; self.premolt = premolt; self.appearanceSeed = appearanceSeed
        self.moltCount = moltCount; self.isExuvia = isExuvia; self.eyesShine = eyesShine
    }

    /// Conservative radius enclosing legs and body.
    public var extent: Double { 60 * scale * (1 + elevation * 0.15) }
}

/// A shed exoskeleton lying on the desktop.
public struct Exuvia: Sendable {
    public let id: UUID
    public var pose: SpiderPose
    public var age: Double
    public static let lifetime = 300.0
    public var opacity: Double { age < Exuvia.lifetime - 20 ? 1 : max(0, (Exuvia.lifetime - age) / 20) }
}

/// How much animation is happening, used to choose the frame rate.
public enum ActivityLevel: Int, Comparable, Sendable {
    case dormant = 0, calm, normal, high
    public static func < (a: ActivityLevel, b: ActivityLevel) -> Bool { a.rawValue < b.rawValue }
}

extension SpiderPose {
    /// The same pose moved by `d`.
    public func translated(by d: Vec2) -> SpiderPose {
        var p = self
        p.position = p.position + d
        p.legs = p.legs.map { l in
            var l = l
            l.hip.p = l.hip.p + d; l.knee.p = l.knee.p + d; l.ankle.p = l.ankle.p + d; l.foot.p = l.foot.p + d
            return l
        }
        return p
    }
}
