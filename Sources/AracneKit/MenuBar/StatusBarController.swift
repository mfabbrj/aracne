import AppKit
import SpiderCore

/// Menu bar item: the primary way to control the app. Every toggle reflects and changes
/// the persisted settings directly.
final class StatusBarController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let controller: GameController
    var openNest: (() -> Void)?
    var openSettings: (() -> Void)?

    init(controller: GameController) {
        self.controller = controller
        super.init()
        if let button = item.button {
            button.image = StatusBarController.makeIcon()
            button.toolTip = "Aracne"
            button.setAccessibilityLabel("Aracne")
        }
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
    }

    func remove() { NSStatusBar.system.removeStatusItem(item) }

    // Rebuilt every time it opens so state is always current.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let c = controller
        let s = c.settings
        let w = c.world

        let header = NSMenuItem(title: "\(c.displayName) · Livello \(w.level)", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        let status: String
        if !s.spiderVisible { status = "Nascosto" }
        else if let until = c.hiddenUntil { status = "Torna alle \(DateFormatter.localizedString(from: until, dateStyle: .none, timeStyle: .short))" }
        else if s.paused { status = "In pausa" }
        else if !c.isRunning { status = "Non disponibile (schermo intero)" }
        else { status = w.state.localizedName }
        let sub = NSMenuItem(title: status, action: nil, keyEquivalent: "")
        sub.isEnabled = false
        menu.addItem(sub)
        menu.addItem(.separator())

        menu.addItem(ClosureMenuItem(title: "Apri il Nest…", keyEquivalent: "n") { [weak self] in self?.openNest?() })
        menu.addItem(ClosureMenuItem(title: "Scatta una foto") { [weak self] in self?.controller.takePhoto() })
        menu.addItem(ClosureMenuItem(title: "Richiama vicino al cursore") { [weak self] in self?.controller.summon() })
        menu.addItem(.separator())

        menu.addItem(toggle("Mostra ragno", s.spiderVisible) { $0.spiderVisible.toggle() })
        if c.hiddenUntil != nil {
            menu.addItem(ClosureMenuItem(title: "Mostra subito") { [weak self] in self?.controller.cancelTemporaryHide() })
        } else {
            let hide = NSMenuItem(title: "Nascondi temporaneamente", action: nil, keyEquivalent: "")
            let subMenu = NSMenu()
            for (label, minutes) in [("15 minuti", 15.0), ("1 ora", 60.0), ("3 ore", 180.0)] {
                subMenu.addItem(ClosureMenuItem(title: label) { [weak self] in self?.controller.hideTemporarily(minutes: minutes) })
            }
            hide.submenu = subMenu
            hide.isEnabled = s.spiderVisible
            menu.addItem(hide)
        }
        menu.addItem(toggle("Pausa", s.paused, key: "p") { $0.paused.toggle() })
        menu.addItem(.separator())
        menu.addItem(toggle("Interazione con il cursore", s.cursorInteractionEnabled) { $0.cursorInteractionEnabled.toggle() })
        menu.addItem(toggle("Costruzione della ragnatela", s.webBuildingEnabled) { $0.webBuildingEnabled.toggle() })
        menu.addItem(toggle("Comparsa degli insetti", s.insectsEnabled) { $0.insectsEnabled.toggle() })
        menu.addItem(toggle("Suoni", s.soundEnabled) { $0.soundEnabled.toggle() })
        menu.addItem(toggle("Modalità privacy", s.privacyMode) { $0.privacyMode.toggle() })
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "Impostazioni…", keyEquivalent: ",") { [weak self] in self?.openSettings?() })
        menu.addItem(ClosureMenuItem(title: "Esci da Aracne", keyEquivalent: "q") { NSApp.terminate(nil) })
    }

    private func toggle(_ title: String, _ on: Bool, key: String = "", _ change: @escaping (inout AppSettings) -> Void) -> NSMenuItem {
        let i = ClosureMenuItem(title: title, keyEquivalent: key) { [weak self] in self?.controller.update(change) }
        i.state = on ? .on : .off
        return i
    }

    /// Template image: a small spider glyph drawn in code (adapts to light/dark menu bars).
    static func makeIcon() -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.setLineWidth(1.25)
            let c = CGPoint(x: 9, y: 9.5)
            // Four legs per side, each a bent polyline.
            let legs: [(CGFloat, CGFloat, CGFloat)] = [(0.55, 6.5, 0.35), (0.25, 7, 0.15), (-0.2, 7, -0.15), (-0.55, 6.5, -0.4)]
            for side: CGFloat in [-1, 1] {
                for (a, len, bend) in legs {
                    let knee = CGPoint(x: c.x + side * cos(a) * len * 0.55, y: c.y + sin(a) * len * 0.55 + 1.6)
                    let foot = CGPoint(x: c.x + side * cos(a - bend) * len, y: c.y + sin(a - bend) * len - 1.2)
                    ctx.move(to: CGPoint(x: c.x + side * 1.2, y: c.y))
                    ctx.addLine(to: knee)
                    ctx.addLine(to: foot)
                }
            }
            ctx.strokePath()
            ctx.fillEllipse(in: CGRect(x: c.x - 2.3, y: c.y - 0.2, width: 4.6, height: 4.4))   // cephalothorax
            ctx.fillEllipse(in: CGRect(x: c.x - 3.2, y: c.y - 6.6, width: 6.4, height: 6.8))   // abdomen
            return true
        }
        img.isTemplate = true
        return img
    }
}
