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
    public var windowChanges: [WindowChange] = []
    public var userIdleSeconds: Double = 0
    public var date: Date = Date()
    public var hour: Double = 12

    public init(cursor: Vec2? = nil, windows: [Rect] = [], windowChanges: [WindowChange] = [],
                userIdleSeconds: Double = 0, date: Date = Date(), hour: Double = 12) {
        self.cursor = cursor; self.windows = windows; self.windowChanges = windowChanges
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
}

/// Facial expression (used by the cute style).
public enum SpiderExpression: Sendable, Equatable {
    case neutral, happy, scared, sleepy, focused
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
