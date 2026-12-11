import AppKit
import SwiftUI

/// Hosts a SwiftUI view in a standard window, created lazily and reused.
final class HostedWindowController<Content: View>: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let id: String
    private let title: () -> String
    private let size: NSSize
    private let resizable: Bool
    private let makeView: () -> Content
    var onShow: (() -> Void)?
    var onClose: (() -> Void)?

    /// `id` keeps the saved window position stable; `title` follows the UI language.
    init(id: String, title: @escaping @autoclosure () -> String, size: NSSize, resizable: Bool, makeView: @escaping () -> Content) {
        self.id = id
        self.title = title
        self.size = size
        self.resizable = resizable
        self.makeView = makeView
    }

    func show() {
        if window == nil {
            var style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable]
            if resizable { style.insert(.resizable); style.insert(.fullSizeContentView) }
            let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: style, backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.contentViewController = NSHostingController(rootView: makeView())
            w.setContentSize(size)
            w.center()
            w.delegate = self
            w.setFrameAutosaveName("Aracne.\(id)")
            w.setContentSize(size)
            window = w
        }
        window?.title = title()
        onShow?()
        // A menu-bar app must activate to bring its window forward.
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        onClose?()
    }

    var isVisible: Bool { window?.isVisible ?? false }
}
