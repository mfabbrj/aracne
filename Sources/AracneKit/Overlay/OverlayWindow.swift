import AppKit
import SpiderCore

/// Borderless, transparent, non-activating panel covering one display. Mouse events pass
/// through it except while the cursor is over the spider (see `OverlayManager`).
final class OverlayWindow: NSPanel {
    let displayID: CGDirectDisplayID

    init(screen: NSScreen, layerMode: WindowLayerMode, joinFullscreenSpaces: Bool) {
        displayID = screen.displayID
        super.init(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        acceptsMouseMovedEvents = true
        becomesKeyOnlyIfNeeded = true
        animationBehavior = .none
        titleVisibility = .hidden
        configure(layerMode: layerMode, joinFullscreenSpaces: joinFullscreenSpaces)
        setFrame(screen.frame, display: false)
    }

    func configure(layerMode: WindowLayerMode, joinFullscreenSpaces: Bool) {
        level = OverlayWindow.level(for: layerMode)
        var behavior: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        if joinFullscreenSpaces { behavior.insert(.fullScreenAuxiliary) }
        collectionBehavior = behavior
    }

    static func level(for mode: WindowLayerMode) -> NSWindow.Level {
        switch mode {
        case .aboveWindows: return .floating
        case .desktop: return NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        }
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
