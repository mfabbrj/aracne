import Foundation

/// Central tuning constants. Everything balance- or physics-related lives here so it can be
/// reviewed and tested in one place.
public struct SimulationConfig: Sendable {
    // Locomotion (points, seconds) at body scale 1.0.
    public var walkSpeed: Double = 55
    public var runSpeed: Double = 190
    public var turnRate: Double = 5.5          // rad/s at walk
    public var acceleration: Double = 420
    public var deceleration: Double = 650
    public var bodyHeight: Double = 7          // hip height above the surface
    public var legReachScale: Double = 1.0

    // Needs (per active second).
    public var hungerPerSecond: Double = 1.0 / (6 * 3600)
    public var energyDrainWalking: Double = 1.0 / (2.2 * 3600)
    public var energyDrainRunning: Double = 1.0 / (0.35 * 3600)
    public var energyDrainIdle: Double = 1.0 / (9 * 3600)
    public var energyRegenResting: Double = 1.0 / (1.0 * 3600)
    public var energyRegenSleeping: Double = 1.0 / (0.45 * 3600)
    public var fearDecayPerSecond: Double = 0.08

    // Offline handling: never grant XP, cap need drift.
    public var offlineHungerCap: Double = 0.25
    public var offlineHungerPerHour: Double = 0.02
    public var offlineEnergyRestorePerHour: Double = 0.15

    // Insects.
    public var insectBaseInterval: Double = 110   // mean seconds between spawns at frequency 1.0
    public var maxConcurrentInsects: Int = 4

    // Cursor perception.
    public var cursorNoticeRadius: Double = 420
    public var cursorThreatSpeed: Double = 1400   // pt/s approach speed that scares (sensitivity 0.5)
    public var cursorThreatRadius: Double = 140

    // Web.
    public var webRadialCount: ClosedRange<Int> = 11...15
    public var webRingCount: ClosedRange<Int> = 11...16
    public var webMinRadius: Double = 70
    public var webMaxRadius: Double = 150

    // Behavior.
    public var reevaluateInterval: Double = 0.4
    public var switchHysteresis: Double = 0.12

    // History caps (bounded memory for long sessions).
    public var maxHistoryEvents: Int = 600
    public var maxPhotos: Int = 500

    public init() {}

    public static let standard = SimulationConfig()
}
