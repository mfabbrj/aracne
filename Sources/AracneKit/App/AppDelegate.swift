import AppKit
import SpiderCore
import SpiderRender

/// Application entry point (called from the executable's main.swift).
public enum AracneMain {
    public static func run() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--render-iconset"), i + 1 < args.count {
            IconRenderer.renderIconset(to: URL(fileURLWithPath: args[i + 1]))
            return
        }
        if args.contains("--unregister-login-item") {
            LoginItem.setEnabled(false)
            return
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)   // menu bar app, no Dock icon
        // SIGTERM (e.g. `kill`, system shutdown helpers) goes through the normal quit path so data is saved.
        signal(SIGTERM, SIG_IGN)
        let term = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        term.setEventHandler { NSApp.terminate(nil) }
        term.resume()
        withExtendedLifetime((delegate, term)) { app.run() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: GameController?
    private var statusBar: StatusBarController?
    private var nest: HostedWindowController<NestView>?
    private var settingsWindow: HostedWindowController<SettingsView>?
    private var nestModel: NestModel?
    private var settingsModel: SettingsModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Log.app.info("Aracne \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev", privacy: .public) starting")
        let env = AppEnvironment.live()
        let c = GameController(env: env)
        controller = c

        let sm = SettingsModel(controller: c)
        settingsModel = sm

        let nm = NestModel(controller: c)
        nestModel = nm
        let nestWC = HostedWindowController(id: "Nest", title: tr("Tana", "Den"), size: NSSize(width: 960, height: 680), resizable: true) { NestView(model: nm, settings: sm) }
        nestWC.onShow = { nm.activate(); sm.reload() }
        nestWC.onClose = { nm.deactivate() }
        nest = nestWC

        let settingsWC = HostedWindowController(id: "Impostazioni", title: tr("Impostazioni", "Settings"), size: NSSize(width: 760, height: 500), resizable: false) { SettingsView(model: sm) }
        settingsWC.onShow = { sm.reload() }
        settingsWindow = settingsWC

        let sb = StatusBarController(controller: c)
        sb.openNest = { [weak self] in self?.nest?.show() }
        sb.openSettings = { [weak self] in self?.settingsWindow?.show() }
        statusBar = sb
        c.openNest = { [weak self] in self?.nest?.show() }

        c.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller?.shutdown()
        statusBar?.remove()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Re-opening the app from Finder/Spotlight shows the Nest.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        nest?.show()
        return true
    }
}
