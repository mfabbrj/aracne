import Foundation

/// Raw behavioral evidence accumulated over the spider's life. Personality is a pure function
/// of this record, so it always reflects what actually happened.
public struct BehaviorStats: Codable, Equatable, Sendable {
    public var secondsInState: [String: Double] = [:]
    public var activeSecondsDay: Double = 0
    public var activeSecondsNight: Double = 0
    public var cursorApproaches = 0
    public var cursorPounces = 0
    public var cursorFlees = 0
    public var cursorIgnored = 0
    public var huntsStarted = 0
    public var huntsSucceeded = 0
    public var insectsIgnored = 0
    public var timesPetted = 0
    public var timesPoked = 0
    public var timesDragged = 0
    public var timesStartled = 0
    public var windowStartles = 0
    public var windowInvestigations = 0
    public var explorations = 0
    public var websBuilt = 0
    public var webRepairs = 0

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func i(_ k: CodingKeys) -> Int { (try? c.decodeIfPresent(Int.self, forKey: k)) ?? 0 }
        func d(_ k: CodingKeys) -> Double { (try? c.decodeIfPresent(Double.self, forKey: k)) ?? 0 }
        secondsInState = (try? c.decodeIfPresent([String: Double].self, forKey: .secondsInState)) ?? [:]
        activeSecondsDay = d(.activeSecondsDay); activeSecondsNight = d(.activeSecondsNight)
        cursorApproaches = i(.cursorApproaches); cursorPounces = i(.cursorPounces)
        cursorFlees = i(.cursorFlees); cursorIgnored = i(.cursorIgnored)
        huntsStarted = i(.huntsStarted); huntsSucceeded = i(.huntsSucceeded)
        insectsIgnored = i(.insectsIgnored); timesPetted = i(.timesPetted)
        timesPoked = i(.timesPoked); timesDragged = i(.timesDragged)
        timesStartled = i(.timesStartled); windowStartles = i(.windowStartles)
        windowInvestigations = i(.windowInvestigations); explorations = i(.explorations)
        websBuilt = i(.websBuilt); webRepairs = i(.webRepairs)
    }

    public func seconds(_ s: BehaviorState) -> Double { secondsInState[s.rawValue] ?? 0 }

    public var totalSeconds: Double { secondsInState.values.reduce(0, +) }

    public mutating func addTime(_ s: BehaviorState, _ dt: Double, isNight: Bool) {
        secondsInState[s.rawValue, default: 0] += dt
        if s.isActive {
            if isNight { activeSecondsNight += dt } else { activeSecondsDay += dt }
        }
    }
}

/// Derived personality traits, each in 0...1 where 0.5 is neutral.
public struct Personality: Equatable, Sendable, Codable {
    public var curiosity: Double
    public var aggression: Double
    public var shyness: Double
    public var activity: Double
    public var huntingDrive: Double
    public var cursorInterest: Double
    public var nocturnality: Double

    public static let neutral = Personality(curiosity: 0.5, aggression: 0.5, shyness: 0.5, activity: 0.5,
                                            huntingDrive: 0.5, cursorInterest: 0.5, nocturnality: 0.5)

    public init(curiosity: Double, aggression: Double, shyness: Double, activity: Double,
                huntingDrive: Double, cursorInterest: Double, nocturnality: Double) {
        self.curiosity = curiosity; self.aggression = aggression; self.shyness = shyness
        self.activity = activity; self.huntingDrive = huntingDrive
        self.cursorInterest = cursorInterest; self.nocturnality = nocturnality
    }

    /// Bayesian-style ratio: blends observed ratio with a neutral prior so that a handful
    /// of events cannot swing a trait to an extreme.
    static func ratio(_ positive: Double, _ negative: Double, prior: Double = 6) -> Double {
        (positive + prior * 0.5) / (positive + negative + prior)
    }

    /// Deterministic derivation from recorded behavior.
    public static func derive(from s: BehaviorStats) -> Personality {
        let explore = s.seconds(.exploring) + s.seconds(.walking)
        let still = s.seconds(.idle) + s.seconds(.resting)
        let exploreRatio = ratio(explore / 60, still / 60, prior: 30)
        let investigate = ratio(Double(s.windowInvestigations + s.cursorApproaches + s.explorations),
                                Double(s.windowStartles + s.cursorIgnored), prior: 10)
        let curiosity = (exploreRatio * 0.4 + investigate * 0.6).clamped01

        let huntCommit = ratio(Double(s.huntsStarted), Double(s.insectsIgnored), prior: 8)
        let pounce = ratio(Double(s.cursorPounces + s.huntsSucceeded), Double(s.cursorFlees + max(0, s.huntsStarted - s.huntsSucceeded)), prior: 10)
        let aggression = (huntCommit * 0.5 + pounce * 0.5).clamped01

        let fearful = Double(s.cursorFlees + s.windowStartles + s.timesStartled)
        let bold = Double(s.cursorApproaches + s.timesPetted + s.windowInvestigations)
        let shyness = ratio(fearful, bold, prior: 10).clamped01

        let active = s.activeSecondsDay + s.activeSecondsNight
        let passive = s.seconds(.resting) + s.seconds(.sleeping) + s.seconds(.idle)
        let activity = ratio(active / 60, passive / 60, prior: 60).clamped01

        let huntingDrive = ratio(Double(s.huntsStarted * 2 + s.huntsSucceeded), Double(s.insectsIgnored * 2), prior: 8).clamped01

        let cursorPos = Double(s.cursorApproaches + s.cursorPounces * 2) + s.seconds(.watchingCursor) / 30 + s.seconds(.chasingCursor) / 15
        let cursorNeg = Double(s.cursorIgnored)
        let cursorInterest = ratio(cursorPos, cursorNeg, prior: 12).clamped01

        let nocturnality = ratio(s.activeSecondsNight / 60, s.activeSecondsDay / 60, prior: 60).clamped01

        return Personality(curiosity: curiosity, aggression: aggression, shyness: shyness, activity: activity,
                           huntingDrive: huntingDrive, cursorInterest: cursorInterest, nocturnality: nocturnality)
    }

    /// Human-readable dominant traits (only clearly expressed ones).
    public var dominantTraits: [String] {
        var t: [(String, Double)] = []
        if shyness > 0.62 { t.append((tr("Timido", "Shy"), shyness)) }
        if curiosity > 0.62 { t.append((tr("Curioso", "Curious"), curiosity)) }
        if aggression > 0.62 { t.append((tr("Aggressivo a caccia", "Fierce hunter"), aggression)) }
        if activity < 0.38 { t.append((tr("Pigro", "Lazy"), 1 - activity)) }
        if activity > 0.65 { t.append((tr("Esploratore", "Explorer"), activity)) }
        if nocturnality > 0.62 { t.append((tr("Notturno", "Nocturnal"), nocturnality)) }
        if cursorInterest > 0.65 { t.append((tr("Attratto dal cursore", "Drawn to the cursor"), cursorInterest)) }
        if huntingDrive > 0.65 { t.append((tr("Cacciatore nato", "Born hunter"), huntingDrive)) }
        return t.sorted { $0.1 > $1.1 }.map(\.0)
    }
}

extension Int {
    var clampedNonNeg: Int { Swift.max(0, self) }
}
