import AppKit
import SpiderCore

/// Conversions between AppKit global coordinates (y-up, origin at the primary display's
/// bottom-left) and Quartz window-server coordinates (y-down, origin at its top-left).
enum ScreenGeometry {
    /// Height of the primary display (the one whose frame origin is 0,0).
    static var primaryHeight: CGFloat {
        NSScreen.screens.first { $0.frame.origin == .zero }?.frame.height ?? NSScreen.screens.first?.frame.height ?? 0
    }

    static func appKitRect(fromQuartz r: CGRect) -> CGRect {
        CGRect(x: r.minX, y: primaryHeight - r.maxY, width: r.width, height: r.height)
    }

    static func rect(_ r: CGRect) -> Rect {
        Rect(x: Double(r.minX), y: Double(r.minY), width: Double(r.width), height: Double(r.height))
    }

    /// Walkable terrain: the visible frame of every display (excludes menu bar and Dock).
    static func currentTerrain() -> Terrain {
        Terrain(regions: NSScreen.screens.map { rect($0.visibleFrame) })
    }

    static func screen(containing p: Vec2) -> NSScreen? {
        NSScreen.screens.first { $0.frame.contains(p.cg) }
    }
}

extension NSScreen {
    /// Stable identifier of the physical display.
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
}
