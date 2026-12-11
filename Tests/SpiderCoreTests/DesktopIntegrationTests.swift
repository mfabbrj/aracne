import AppKit
import Foundation
import Testing
@testable import AracneKit
@testable import SpiderCore

@MainActor
@Suite("Desktop integration (AppKit)")
struct DesktopIntegrationTests {
    init() { _ = NSApplication.shared }

    @Test func overlayWindowIsTransparentBorderlessAndClickThrough() throws {
        let screen = try #require(NSScreen.main ?? NSScreen.screens.first)
        let w = OverlayWindow(screen: screen, layerMode: .aboveWindows, joinFullscreenSpaces: false)
        #expect(!w.isOpaque)
        #expect(w.backgroundColor == .clear)
        #expect(!w.hasShadow)
        #expect(w.styleMask.contains(.borderless))
        #expect(w.styleMask.contains(.nonactivatingPanel))
        #expect(w.ignoresMouseEvents)
        #expect(!w.canBecomeKey && !w.canBecomeMain)
        #expect(w.collectionBehavior.contains(.canJoinAllSpaces))
        #expect(w.collectionBehavior.contains(.stationary))
        #expect(!w.collectionBehavior.contains(.fullScreenAuxiliary))
        #expect(w.level == .floating)
        #expect(w.frame == screen.frame)
    }

    @Test func layerModeAndFullscreenOptionsReconfigure() throws {
        let screen = try #require(NSScreen.main ?? NSScreen.screens.first)
        let w = OverlayWindow(screen: screen, layerMode: .aboveWindows, joinFullscreenSpaces: false)
        w.configure(layerMode: .desktop, joinFullscreenSpaces: true)
        #expect(w.level.rawValue < NSWindow.Level.normal.rawValue)
        #expect(w.collectionBehavior.contains(.fullScreenAuxiliary))
    }

    @Test func oneOverlayPerDisplayAndDynamicClickThrough() throws {
        let world = TestSupport.world()
        world.setTerrain(ScreenGeometry.currentTerrain(AppSettings()))
        let overlay = OverlayManager(world: world, layerMode: .aboveWindows, joinFullscreen: false)
        overlay.rebuildWindows()
        #expect(overlay.windows.count == NSScreen.screens.count)
        TestSupport.run(world, seconds: 0.5)
        overlay.updateClickThrough(cursor: world.body.position)
        let host = try #require(overlay.windows.values.first { $0.frame.contains(world.body.position.cg) })
        #expect(!host.ignoresMouseEvents, "captures clicks over the spider")
        overlay.updateClickThrough(cursor: world.body.position + Vec2(400, 0))
        #expect(overlay.windows.values.allSatisfy { $0.ignoresMouseEvents }, "passes clicks elsewhere")
        overlay.tearDown()
        #expect(overlay.windows.isEmpty)
    }

    @Test func quartzToAppKitConversion() {
        let h = ScreenGeometry.primaryHeight
        let r = ScreenGeometry.appKitRect(fromQuartz: CGRect(x: 10, y: 0, width: 100, height: 50))
        #expect(r.minY == h - 50)
        #expect(r.minX == 10)
    }

    @Test func statusIconIsTemplate() {
        let img = StatusBarController.makeIcon()
        #expect(img.isTemplate)
        #expect(img.size == NSSize(width: 18, height: 18))
    }
}

extension DesktopIntegrationTests {
    @Test func displayModeRestrictsTerrain() {
        var s = AppSettings()
        #expect(ScreenGeometry.currentTerrain(s).regions.count == NSScreen.screens.count)
        s.displayMode = .main
        #expect(ScreenGeometry.currentTerrain(s).regions.count == 1)
        s.displayMode = .specific
        s.displayID = 0xDEAD   // not connected: falls back to the main display
        #expect(ScreenGeometry.allowedScreens(s).first?.displayID == NSScreen.screens.first?.displayID)
    }
}
