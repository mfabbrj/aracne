import Foundation

public enum WindowLayerMode: String, Codable, CaseIterable, Sendable {
    case aboveWindows   // floats above application windows
    case desktop        // lives on the desktop, behind application windows
}

public enum SpiderStyle: String, Codable, CaseIterable, Sendable {
    case cute        // arcade: round, big expressive eyes, chubby legs
    case realistic   // naturalistic: hairs, folium pattern, eight small eyes
}

public enum EnergyMode: String, Codable, CaseIterable, Sendable {
    case saver, balanced, quality

    /// Maximum frames per second while active.
    public var maxFPS: Int {
        switch self {
        case .saver: return 30
        case .balanced: return 60
        case .quality: return 120
        }
    }
}

/// User preferences. Every field has a default so decoding older saves never fails.
public struct AppSettings: Codable, Equatable, Sendable {
    // General
    public var spiderVisible = true
    public var paused = false
    public var launchAtLogin = false

    // Appearance
    public var spiderScale = 1.0             // 0.6 ... 1.8
    public var webOpacity = 0.85             // 0 ... 1
    public var layerMode: WindowLayerMode = .aboveWindows
    public var showShadow = true
    public var spiderStyle: SpiderStyle = .cute

    // Behavior
    public var movementSpeed = 1.0           // 0.5 ... 1.6
    public var randomAnimationFrequency = 0.5 // 0 ... 1
    public var webBuildingEnabled = true
    public var insectsEnabled = true
    public var insectFrequency = 1.0         // 0.25 ... 3

    // Interaction
    public var cursorInteractionEnabled = true
    public var cursorSensitivity = 0.5       // 0 ... 1
    public var interactionIntensity = 0.5    // 0 ... 1
    public var draggingEnabled = true
    public var webBreakingEnabled = true

    // Animation
    public var smoothAnimations = true       // false = fewer idle micro-animations

    // Audio
    public var soundEnabled = false
    public var soundVolume = 0.35

    // Privacy
    public var privacyMode = false           // disables all desktop sensing
    public var windowAwareness = true        // reads window geometry only (never content)
    public var idleDetection = true          // reads time since last input (never which input)

    // Performance / visibility
    public var energyMode: EnergyMode = .balanced
    public var autoHideInFullscreen = true

    // Notifications
    public var notificationsEnabled = false
    public var notifyLevelUp = true
    public var notifyMolt = true
    public var notifyNewSpecies = true

    public init() {}

    public init(from decoder: Decoder) throws {
        let d = AppSettings()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        spiderVisible = v(.spiderVisible, d.spiderVisible)
        paused = v(.paused, d.paused)
        launchAtLogin = v(.launchAtLogin, d.launchAtLogin)
        spiderScale = v(.spiderScale, d.spiderScale)
        webOpacity = v(.webOpacity, d.webOpacity)
        layerMode = v(.layerMode, d.layerMode)
        showShadow = v(.showShadow, d.showShadow)
        spiderStyle = v(.spiderStyle, d.spiderStyle)
        movementSpeed = v(.movementSpeed, d.movementSpeed)
        randomAnimationFrequency = v(.randomAnimationFrequency, d.randomAnimationFrequency)
        webBuildingEnabled = v(.webBuildingEnabled, d.webBuildingEnabled)
        insectsEnabled = v(.insectsEnabled, d.insectsEnabled)
        insectFrequency = v(.insectFrequency, d.insectFrequency)
        cursorInteractionEnabled = v(.cursorInteractionEnabled, d.cursorInteractionEnabled)
        cursorSensitivity = v(.cursorSensitivity, d.cursorSensitivity)
        interactionIntensity = v(.interactionIntensity, d.interactionIntensity)
        draggingEnabled = v(.draggingEnabled, d.draggingEnabled)
        webBreakingEnabled = v(.webBreakingEnabled, d.webBreakingEnabled)
        smoothAnimations = v(.smoothAnimations, d.smoothAnimations)
        soundEnabled = v(.soundEnabled, d.soundEnabled)
        soundVolume = v(.soundVolume, d.soundVolume)
        privacyMode = v(.privacyMode, d.privacyMode)
        windowAwareness = v(.windowAwareness, d.windowAwareness)
        idleDetection = v(.idleDetection, d.idleDetection)
        energyMode = v(.energyMode, d.energyMode)
        autoHideInFullscreen = v(.autoHideInFullscreen, d.autoHideInFullscreen)
        notificationsEnabled = v(.notificationsEnabled, d.notificationsEnabled)
        notifyLevelUp = v(.notifyLevelUp, d.notifyLevelUp)
        notifyMolt = v(.notifyMolt, d.notifyMolt)
        notifyNewSpecies = v(.notifyNewSpecies, d.notifyNewSpecies)
    }

    /// Effective desktop sensing switches after privacy mode is applied.
    public var sensesWindows: Bool { !privacyMode && windowAwareness }
    public var sensesIdle: Bool { !privacyMode && idleDetection }
}
