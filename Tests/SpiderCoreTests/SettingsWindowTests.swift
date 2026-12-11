import AppKit
import SwiftUI
import Testing
@testable import AracneKit
import SpiderCore

@MainActor @Test func settingsSidebarClick() throws {
    // Opt-in (needs a window server, run alone): ARACNE_UI_TESTS=1 ARACNE_RENDER_DIR=… test.sh --filter settingsSidebarClick
    guard ProcessInfo.processInfo.environment["ARACNE_UI_TESTS"] != nil,
          let dir = ProcessInfo.processInfo.environment["ARACNE_RENDER_DIR"] else { return }
    setenv("ARACNE_DATA_DIR", dir + "/data", 1)
    _ = NSApplication.shared
    L10n.apply(.italian)
    let m = SettingsModel(controller: GameController(env: .live()))
    let v = NSHostingView(rootView: SettingsView(model: m))
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 500), styleMask: [.titled], backing: .buffered, defer: false)
    w.appearance = NSAppearance(named: .darkAqua)
    w.contentView = v
    w.orderFrontRegardless()
    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    // Click "Aspetto" (second row) and later "Notifiche".
    for (row, name) in [(1, "click-aspetto"), (8, "click-notifiche"), (9, "click-info")] {
        let p = NSPoint(x: 60, y: 500 - (10 + 6 + Double(row) * 30.5 + 10))
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let e = NSEvent.mouseEvent(with: type, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                       windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            w.sendEvent(e)
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        v.wantsLayer = true
        let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
        v.cacheDisplay(in: v.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
    }
    w.close()
}
