import Foundation

public enum WindowLayerMode: String, Codable, CaseIterable, Sendable {
    case aboveWindows   // floats above application windows
    case desktop        // lives on the desktop, behind application windows
}

public enum SpiderStyle: String, Codable, CaseIterable, Sendable {
    case pixel       // the stylised design rendered on a coarse pixel grid
    case cute        // smooth stylised design: round body, expressive eyes
    case realistic   // naturalistic: hairs, folium pattern, eight small eyes
}

public enum SpiderPattern: String, Codable, CaseIterable, Sendable {
    case none, spots, stripes, chevrons, heart
}

public enum EyeSize: String, Codable, CaseIterable, Sendable {
    case small, medium, large
}

/// User customisation of the stylised (pixel / cute) spider.
public struct SpiderLook: Codable, Equatable, Sendable {
    public var paletteIndex = -1          // -1 = derived from the spider's seed
    public var pattern: SpiderPattern = .chevrons
    public var eyeSize: EyeSize = .small
    public var legLength = 0.95           // 0.75 ... 1.1
    public var chubbiness = 1.0           // 0.9 ... 1.2
    public var outline = true
    public var blush = false
    public var pixelSize = 1.0            // points per pixel, 0.5 ... 3
    var v = 2                             // look format; v1 used 2 pt pixels by default

    public init() {}

    public init(from decoder: Decoder) throws {
        let d = SpiderLook()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        paletteIndex = v(.paletteIndex, d.paletteIndex)
        pattern = v(.pattern, d.pattern)
        eyeSize = v(.eyeSize, d.eyeSize)
        legLength = v(.legLength, d.legLength).clamped(0.75, 1.1)
        chubbiness = v(.chubbiness, d.chubbiness).clamped(0.9, 1.2)
        outline = v(.outline, d.outline)
        blush = v(.blush, d.blush)
        pixelSize = v(.pixelSize, d.pixelSize).clamped(0.5, 3)
        // Pixels were made smaller in v2: older saves start from the new default.
        if !c.contains(.v) { pixelSize = d.pixelSize }
    }
}

/// Which displays the spider, its webs and the insects may use.
public enum DisplayMode: String, Codable, CaseIterable, Sendable {
    case all        // every connected display
    case main       // only the main display (the one with the menu bar)
    case specific   // only `AppSettings.displayID`, or the main display when it is not connected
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
    public var launchAtLogin = true
    public var loginItemOffered = false      // launch at login has been registered once
    public var language: AppLanguage = .system
    public var displayMode: DisplayMode = .all
    public var displayID: UInt32 = 0

    // Appearance
    public var spiderScale = 1.0             // 0.6 ... 1.8
    public var webOpacity = 0.85             // 0 ... 1
    public var layerMode: WindowLayerMode = .aboveWindows
    public var showShadow = true
    public var spiderStyle: SpiderStyle = .pixel
    public var look = SpiderLook()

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
    public var preyHandlingEnabled = true    // pick up insects with the mouse and feed them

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
    public var notifyHunger = true
    /// A second spider shares the desktop.
    public var companionEnabled = false
    /// After long stretches of work the spider comes down on a thread to suggest a pause.
    public var breakReminder = false
    public var breakMinutes = 50
    /// Webs sometimes carry a zigzag decoration or a word.
    public var webDecorations = true
    /// Faint draglines left behind while walking.
    public var showTrails = true

    public init() {}

    public init(from decoder: Decoder) throws {
        let d = AppSettings()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        spiderVisible = v(.spiderVisible, d.spiderVisible)
        paused = v(.paused, d.paused)
        launchAtLogin = v(.launchAtLogin, d.launchAtLogin)
        loginItemOffered = v(.loginItemOffered, d.loginItemOffered)
        // Launch at login became the default: saves from before turn it on once.
        if !c.contains(.loginItemOffered) { launchAtLogin = true }
        language = v(.language, d.language)
        displayMode = v(.displayMode, d.displayMode)
        displayID = v(.displayID, d.displayID)
        spiderScale = v(.spiderScale, d.spiderScale)
        webOpacity = v(.webOpacity, d.webOpacity)
        layerMode = v(.layerMode, d.layerMode)
        showShadow = v(.showShadow, d.showShadow)
        spiderStyle = v(.spiderStyle, d.spiderStyle)
        look = v(.look, d.look)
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
        preyHandlingEnabled = v(.preyHandlingEnabled, d.preyHandlingEnabled)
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
        notifyHunger = v(.notifyHunger, d.notifyHunger)
        companionEnabled = v(.companionEnabled, d.companionEnabled)
        breakReminder = v(.breakReminder, d.breakReminder)
        breakMinutes = v(.breakMinutes, d.breakMinutes)
        webDecorations = v(.webDecorations, d.webDecorations)
        showTrails = v(.showTrails, d.showTrails)
    }

    /// Effective desktop sensing switches after privacy mode is applied.
    public var sensesWindows: Bool { !privacyMode && windowAwareness }
    public var sensesIdle: Bool { !privacyMode && idleDetection }
}
