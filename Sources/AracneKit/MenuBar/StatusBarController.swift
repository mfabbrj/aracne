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

        let header = NSMenuItem(title: "\(c.displayName) · \(tr("Livello", "Level")) \(w.level) · \(w.mood.localizedName)", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        let status: String
        if !s.spiderVisible { status = tr("Nascosto", "Hidden") }
        else if let until = c.hiddenUntil { status = tr("Torna alle ", "Back at ") + DateFormatter.localizedString(from: until, dateStyle: .none, timeStyle: .short) }
        else if w.isFocusing { status = tr("Concentrazione: dorme e non si muove", "Focus: asleep and still") }
        else if s.paused { status = tr("In pausa", "Paused") }
        else if !c.isRunning { status = tr("Non disponibile (schermo intero)", "Unavailable (full screen)") }
        else { status = w.state.localizedName }
        let sub = NSMenuItem(title: status, action: nil, keyEquivalent: "")
        sub.isEnabled = false
        menu.addItem(sub)
        if w.hungerLevel > 0 && s.spiderVisible && !s.paused {
            let feed = ClosureMenuItem(title: w.hungerLevel == 2 ? tr("Ha molta fame: libera un insetto vicino a lui", "Very hungry: release an insect next to it")
                                                                 : tr("Ha fame: libera un insetto vicino a lui", "Hungry: release an insect next to it")) { [weak self] in self?.controller.releaseInsect() }
            feed.image = NSImage(systemSymbolName: "fork.knife", accessibilityDescription: nil)
            menu.addItem(feed)
        }
        menu.addItem(.separator())

        menu.addItem(ClosureMenuItem(title: tr("Apri la Tana (stato, giochi, collezioni)…", "Open the Den (status, games, collections)…"), keyEquivalent: "n") { [weak self] in self?.openNest?() })
        menu.addItem(c.makePlayMenuItem())
        menu.addItem(c.makeFocusMenuItem())
        menu.addItem(ClosureMenuItem(title: tr("Scatta una foto", "Take a photo")) { [weak self] in self?.controller.takePhoto() })
        menu.addItem(ClosureMenuItem(title: tr("Richiama vicino al cursore", "Call it to the cursor")) { [weak self] in self?.controller.summon() })
        menu.addItem(.separator())

        menu.addItem(toggle(tr("Mostra ragno", "Show spider"), s.spiderVisible) { $0.spiderVisible.toggle() })
        if c.hiddenUntil != nil {
            menu.addItem(ClosureMenuItem(title: tr("Mostra subito", "Show now")) { [weak self] in self?.controller.cancelTemporaryHide() })
        } else {
            let hide = NSMenuItem(title: tr("Nascondi temporaneamente", "Hide for a while"), action: nil, keyEquivalent: "")
            let subMenu = NSMenu()
            for (label, minutes) in [(tr("15 minuti", "15 minutes"), 15.0), (tr("1 ora", "1 hour"), 60.0), (tr("3 ore", "3 hours"), 180.0)] {
                subMenu.addItem(ClosureMenuItem(title: label) { [weak self] in self?.controller.hideTemporarily(minutes: minutes) })
            }
            hide.submenu = subMenu
            hide.isEnabled = s.spiderVisible
            menu.addItem(hide)
        }
        menu.addItem(toggle(tr("Pausa", "Pause"), s.paused, key: "p") { $0.paused.toggle() })
        menu.addItem(.separator())
        menu.addItem(toggle(tr("Interazione con il cursore", "Cursor interaction"), s.cursorInteractionEnabled) { $0.cursorInteractionEnabled.toggle() })
        menu.addItem(toggle(tr("Costruzione della ragnatela", "Web building"), s.webBuildingEnabled) { $0.webBuildingEnabled.toggle() })
        menu.addItem(toggle(tr("Comparsa degli insetti", "Insects appear"), s.insectsEnabled) { $0.insectsEnabled.toggle() })
        menu.addItem(toggle(tr("Suoni", "Sounds"), s.soundEnabled) { $0.soundEnabled.toggle() })
        menu.addItem(toggle(tr("Modalità privacy", "Privacy mode"), s.privacyMode) { $0.privacyMode.toggle() })
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: tr("Impostazioni…", "Settings…"), keyEquivalent: ",") { [weak self] in self?.openSettings?() })
        menu.addItem(ClosureMenuItem(title: tr("Esci da Aracne", "Quit Aracne"), keyEquivalent: "q") { NSApp.terminate(nil) })
    }

    private func toggle(_ title: String, _ on: Bool, key: String = "", _ change: @escaping (inout AppSettings) -> Void) -> NSMenuItem {
        let i = ClosureMenuItem(title: title, keyEquivalent: key) { [weak self] in self?.controller.update(change) }
        i.state = on ? .on : .off
        return i
    }

    /// Template image: a spider hanging from its thread (adapts to light/dark menu bars).
    static func makeIcon() -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            drawGlyph(ctx)
            return true
        }
        img.isTemplate = true
        img.accessibilityDescription = "Aracne"
        return img
    }

    /// 18 × 18 pt glyph, y-up.
    static func drawGlyph(_ ctx: CGContext) {
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.setStrokeColor(NSColor.black.cgColor)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        // Dragline.
        ctx.setLineWidth(1)
        ctx.move(to: CGPoint(x: 9, y: 18)); ctx.addLine(to: CGPoint(x: 9, y: 12))
        ctx.strokePath()
        // Legs: knees raised above the body, feet spread out and down.
        ctx.setLineWidth(1.4)
        let hip = CGPoint(x: 9, y: 8.6)
        let legs: [(knee: CGPoint, foot: CGPoint)] = [
            (CGPoint(x: 4.6, y: 13.2), CGPoint(x: 1.2, y: 10.6)),
            (CGPoint(x: 3.8, y: 10.6), CGPoint(x: 0.8, y: 7.0)),
            (CGPoint(x: 4.0, y: 7.4), CGPoint(x: 1.4, y: 3.0)),
            (CGPoint(x: 5.2, y: 4.6), CGPoint(x: 3.8, y: 0.6)),
        ]
        for side: CGFloat in [-1, 1] {
            for l in legs {
                ctx.move(to: hip)
                ctx.addLine(to: CGPoint(x: 9 + side * (l.knee.x - 9), y: l.knee.y))
                ctx.addLine(to: CGPoint(x: 9 + side * (l.foot.x - 9), y: l.foot.y))
            }
        }
        ctx.strokePath()
        ctx.fillEllipse(in: CGRect(x: 6.6, y: 9.0, width: 4.8, height: 4.2))    // cephalothorax
        ctx.fillEllipse(in: CGRect(x: 5.6, y: 2.4, width: 6.8, height: 7.4))    // abdomen
    }
}
