import AppKit
import Carbon.HIToolbox
import SpiderCore
import SpiderRender

/// Coordinates simulation, rendering, desktop sensing, persistence and side effects
/// (sounds, photos, notifications). Lives on the main thread.
final class GameController {
    let env: AppEnvironment
    private(set) var world: World
    private(set) var overlay: OverlayManager
    private let scheduler = FrameScheduler()
    private lazy var widgetBridge = WidgetBridge(dataDirectory: env.dataDirectory)
    private let windowObserver = WindowObserver()
    private let system = SystemMonitor()

    private var suspendReasons: Set<String> = []
    private(set) var hiddenUntil: Date?
    private var spiderDisplayBlocked = false
    private var autosaveTimer: Timer?
    private var housekeepingTimer: Timer?
    private var saveDebounce: Timer?
    private var lastBackupDay = ""
    private var cachedIdle = 0.0
    private var cachedHour = 12.0
    private var cachedBattery: (level: Double?, charging: Bool) = (nil, true)
    private var cursorPrev: Vec2?
    private var focusHotKey: GlobalHotKey?
    private var scrollMonitors: [Any] = []
    private(set) var companion: World?
    private var lastDispute = Date.distantPast
    private lazy var companionStore = SaveStore(directory: env.dataDirectory.appendingPathComponent("Companion", isDirectory: true))
    private var listeners: [UUID: () -> Void] = [:]
    private var lastRunning = false

    init(env: AppEnvironment) {
        self.env = env
        var save: SaveData
        do {
            save = try env.store.load() ?? SaveData()
        } catch {
            Log.persistence.fault("Save unreadable and no usable backup: \(error.localizedDescription, privacy: .public)")
            // Never overwrite data we could not read: park it and start fresh.
            let parked = env.dataDirectory.appendingPathComponent("save.unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: env.store.saveURL, to: parked)
            save = SaveData()
        }
        World.applyOfflineTime(to: &save, now: Date(), config: env.config)
        L10n.apply(save.settings.language)
        world = World(save: save, terrain: ScreenGeometry.currentTerrain(save.settings), config: env.config)
        world.userFirstName = GameController.userFirstName
        overlay = OverlayManager(world: world, layerMode: save.settings.layerMode,
                                 joinFullscreen: !save.settings.autoHideInFullscreen)
    }

    var settings: AppSettings { world.settings }

    // MARK: Lifecycle

    func start() {
        // ⌃⌥⌘F toggles focus mode from anywhere.
        focusHotKey = GlobalHotKey(keyCode: kVK_ANSI_F, modifiers: controlKey | optionKey | cmdKey, id: 1) { [weak self] in self?.toggleFocus() }
        env.sound.enabled = settings.soundEnabled && !world.isFocusing
        env.sound.volume = Float(settings.soundVolume)
        if settings.notificationsEnabled { env.notifier.refreshAuthorization() }
        // Launch at login is on by default: register it once, then respect the user's choice.
        if !settings.loginItemOffered && LoginItem.isInstalled {
            let on = settings.launchAtLogin && LoginItem.setEnabled(true)
            world.mutateSave { $0.settings.loginItemOffered = true; $0.settings.launchAtLogin = on || LoginItem.isEnabled }
        }

        if settings.companionEnabled { setCompanion(true) }
        overlay.contextMenuProvider = { [weak self] in self?.makeContextMenu() ?? NSMenu() }
        overlay.rebuildWindows()

        scheduler.onFrame = { [weak self] dt in self?.frame(dt: dt) }
        windowObserver.onUpdate = { [weak self] snap in self?.applyWindowSnapshot(snap) }

        system.onSuspend = { [weak self] reason in
            self?.suspendReasons.insert(reason)
            self?.saveNow()
            self?.updateRunState()
        }
        system.onResume = { [weak self] reason in
            self?.suspendReasons.remove(reason)
            self?.updateRunState()
        }
        system.onSpaceChange = { [weak self] in self?.windowObserver.pollNow() }
        system.onScreensChanged = { [weak self] in self?.screensChanged() }
        system.start()

        autosaveTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.saveNow() }
        housekeepingTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.housekeeping() }
        housekeepingTimer?.tolerance = 0.3

        if world.save.history.count == 1 && world.save.spider.activeSeconds == 0 {
            Log.app.info("First launch: a new spider is born")
        }
        saveNow()
        dailyBackup()
        housekeeping()
        updateRunState()
    }

    func shutdown() {
        scheduler.invalidate()
        windowObserver.stop()
        system.stop()
        autosaveTimer?.invalidate()
        housekeepingTimer?.invalidate()
        saveDebounce?.invalidate()
        env.sound.shutdown()
        world.markSessionEnd()
        saveNow()
        overlay.tearDown()
        Log.app.info("Shut down cleanly")
    }

    // MARK: Observers (UI refresh)

    @discardableResult
    func addListener(_ f: @escaping () -> Void) -> UUID {
        let id = UUID()
        listeners[id] = f
        return id
    }

    func removeListener(_ id: UUID) { listeners[id] = nil }

    private func notifyListeners() { listeners.values.forEach { $0() } }

    // MARK: Run state

    /// The spider is visible on screen.
    var isShown: Bool { settings.spiderVisible && hiddenUntil == nil && suspendReasons.isEmpty }
    /// The simulation advances.
    var isRunning: Bool { isShown && !settings.paused && !spiderDisplayBlocked }

    private func updateRunState() {
        if isShown { overlay.show() } else { overlay.hide() }
        let sensing = settings.sensesWindows || (settings.autoHideInFullscreen && !settings.privacyMode)
        if isShown && sensing { windowObserver.start() } else { windowObserver.stop(); overlay.setHiddenDisplays([]); spiderDisplayBlocked = false }

        if isRunning {
            scheduler.start()
        } else {
            scheduler.stop()
            if isShown {
                // Paused: keep the last frame on screen, but let clicks through.
                overlay.render(webOpacity: settings.webOpacity, showShadow: settings.showShadow)
                overlay.windows.values.forEach { $0.ignoresMouseEvents = true }
            }
        }
        if isRunning != lastRunning {
            lastRunning = isRunning
            if !isRunning { saveNow() }
            Log.app.info("Simulation \(self.isRunning ? "running" : "stopped", privacy: .public)")
        }
        notifyListeners()
    }

    private func screensChanged() {
        world.setTerrain(ScreenGeometry.currentTerrain(settings))
        companion?.setTerrain(world.terrain)
        overlay.rebuildWindows()
        scheduler.rebind()
        updateRunState()
    }

    private func applyWindowSnapshot(_ snap: WindowObserver.Snapshot) {
        guard settings.autoHideInFullscreen, !settings.privacyMode else {
            overlay.setHiddenDisplays([])
            if spiderDisplayBlocked { spiderDisplayBlocked = false; updateRunState() }
            return
        }
        let ids = Set(NSScreen.screens.filter { s in snap.fullscreenDisplays.contains { $0 == s.frame } }.map(\.displayID))
        overlay.setHiddenDisplays(ids)
        let blocked = overlay.isDisplayHidden(containing: world.body.position)
        if blocked != spiderDisplayBlocked {
            spiderDisplayBlocked = blocked
            Log.desktop.info("Fullscreen on spider's display: \(blocked)")
            updateRunState()
        }
    }

    private func housekeeping() {
        if let until = hiddenUntil, Date() >= until {
            hiddenUntil = nil
            updateRunState()
        }
        cachedIdle = settings.sensesIdle ? SystemMonitor.userIdleSeconds() : 0
        let comps = Calendar.current.dateComponents([.hour, .minute], from: Date())
        cachedHour = Double(comps.hour ?? 12) + Double(comps.minute ?? 0) / 60
        cachedBattery = SystemMonitor.battery()
        dailyBackup()
        notifyListeners()
    }

    // MARK: Frame

    private func frame(dt: Double) {
        let m = NSEvent.mouseLocation
        let cursor = Vec2(Double(m.x), Double(m.y))
        var p = Perception(cursor: cursor, userIdleSeconds: cachedIdle, date: Date(), hour: cachedHour)
        p.battery = cachedBattery.level
        p.charging = cachedBattery.charging
        if settings.sensesWindows {
            p.windows = windowObserver.snapshot.windows
            p.activeWindow = windowObserver.snapshot.front
            p.windowChanges = windowObserver.takeChanges()
        }
        let events = world.update(dt: dt, perception: p)
        if !events.isEmpty { handle(events) }
        updateCompanion(dt: dt, perception: p)
        widgetBridge.tick(dt: dt, world: world)

        // Fast cursor sweeps make the silk tremble.
        if let prev = cursorPrev, dt > 0 {
            let speed = cursor.distance(to: prev) / dt
            if speed > 500 { world.brushWeb(at: cursor, speed: speed) }
        }
        cursorPrev = cursor

        overlay.updateClickThrough(cursor: cursor)
        overlay.render(webOpacity: settings.webOpacity, showShadow: settings.showShadow)
        scheduler.setTargetFPS(targetFPS())
    }

    private func targetFPS() -> Int {
        var maxFPS = settings.energyMode.maxFPS
        // Nearly flat battery: the spider is sleepy and the app saves power too.
        if (cachedBattery.level ?? 1) < 0.15 && !cachedBattery.charging { maxFPS = min(maxFPS, 30) }
        switch world.activity {
        case .high: return maxFPS
        case .normal: return min(maxFPS, 30)
        case .calm: return min(maxFPS, settings.energyMode == .saver ? 12 : 20)
        case .dormant: return 6
        }
    }

    // MARK: Events → side effects

    private func handle(_ events: [WorldEvent]) {
        var important = false
        let name = displayName
        for e in events {
            switch e {
            case .footstep:
                if world.body.speed > 60 { env.sound.play(.footstep, gain: 0.25) }
            case .silkLaid:
                env.sound.play(.silk, gain: 0.35)
            case .insectCaught:
                env.sound.play(.capture, gain: 0.6)
            case .insectEaten:
                env.sound.play(.crunch, gain: 0.5)
                important = true
            case .startled:
                env.sound.play(.startle, gain: 0.5)
            case .poked:
                env.sound.play(.poke, gain: 0.6)
            case .dropped:
                env.sound.play(.drop, gain: 0.5)
            case .landedJump:
                env.sound.play(.footstep, gain: 0.6)
            case .levelUp(let l):
                env.sound.play(.chime, gain: 0.6)
                autoPhoto(.levelUp, caption: tr("\(name) raggiunge il livello \(l)", "\(name) reaches level \(l)"))
                if settings.notifyLevelUp { notify(tr("Nuovo livello", "New level"), tr("\(name) è salito al livello \(l).", "\(name) reached level \(l).")) }
                important = true
            case .moltStarted:
                env.sound.play(.molt, gain: 0.7)
            case .moltCompleted(let record):
                if let shell = world.exuviae.last, let file = env.media.saveMoltImage(record, pose: shell.pose) {
                    world.setMoltImage(id: record.id, file: file)
                }
                autoPhoto(.molt, caption: tr("Muta n° \(record.moltNumber)", "Molt #\(record.moltNumber)"))
                if settings.notifyMolt { notify(tr("Muta completata", "Molt completed"), tr("\(name) ha completato la muta n° \(record.moltNumber).", "\(name) completed molt #\(record.moltNumber).")) }
                important = true
            case .newSpecies(let s):
                autoPhoto(.newSpecies, caption: tr("Prima cattura: ", "First catch: ") + s.displayName)
                if settings.notifyNewSpecies { notify(tr("Nuova specie", "New species"), tr("\(name) ha catturato per la prima volta: ", "\(name) caught a new species: ") + s.displayName) }
                important = true
            case .webCompleted:
                env.sound.play(.silk, gain: 0.5)
                autoPhoto(.newWeb, caption: tr("Nuova ragnatela", "New web"))
                important = true
            case .rareBehavior(let what):
                autoPhoto(.rareBehavior, caption: what)
            case .webAbandoned, .webStarted:
                important = true
            case .handFed:
                env.sound.play(.capture, gain: 0.6)
                important = true
            case .gameScored:
                env.sound.play(.chime, gain: 0.25)
            case .gameStarted(let kind):
                if kind == .fishing { installScrollMonitors() }
            case .gameEnded(let kind, let score, let record):
                removeScrollMonitors()
                env.sound.play(.chime, gain: 0.5)
                if record {
                    let what: String
                    switch kind {
                    case .lure: what = tr("Record all'esca: \(score) prese", "Lure record: \(score) catches")
                    case .rush: what = tr("Record nella pioggia di insetti: \(score) catture", "Insect rain record: \(score) catches")
                    case .hide: what = tr("Record a nascondino: \(score) punti", "Hide-and-seek record: \(score) points")
                    case .fishing: what = tr("Record di pesca al filo: \(score) punti", "Thread fishing record: \(score) points")
                    case .defense: what = tr("Record nella difesa della tela: \(score) punti", "Web defence record: \(score) points")
                    }
                    autoPhoto(.rareBehavior, caption: what)
                }
                important = true
            case .achievementUnlocked(let id):
                env.sound.play(.chime, gain: 0.6)
                if let a = Achievements.achievement(id: id) {
                    var body = a.detail
                    if let p = a.rewardPalette { body += " " + tr("Nuovi colori sbloccati: ", "New colours unlocked: ") + SpiderPalettes.name(p) + "." }
                    notify(tr("Traguardo raggiunto: ", "Achievement: ") + a.title, body)
                }
                important = true
            case .hungerChanged(let level):
                if level == 2 && settings.notifyHunger {
                    notify(tr("\(name) ha fame", "\(name) is hungry"),
                           tr("Non mangia da un po' ed è diventato lento. Trascina un insetto vicino a lui o usa «Libera un insetto».",
                              "It hasn't eaten for a while and has slowed down. Drag an insect next to it or use “Release an insect”."))
                }
                important = true
            case .userReturned:
                env.sound.play(.chime, gain: 0.2)
            case .eggSacLaid:
                env.sound.play(.silk, gain: 0.5)
                autoPhoto(.rareBehavior, caption: tr("Un sacco di uova", "An egg sac"))
                notify(tr("Un sacco di uova!", "An egg sac!"), tr("\(name) ha deposto le uova vicino alla tela. Fra due giorni nasceranno i ragnetti.", "\(name) laid eggs next to the web. The spiderlings will hatch in two days."))
                important = true
            case .eggsHatched(let n):
                env.sound.play(.chime, gain: 0.6)
                autoPhoto(.rareBehavior, caption: tr("Sono nati \(n) ragnetti", "\(n) spiderlings hatched"))
                notify(tr("Sono nati i ragnetti!", "The spiderlings have hatched!"), tr("\(n) ragnetti stanno volando via col vento: guarda lo schermo!", "\(n) spiderlings are flying away on the wind: look at your screen!"))
                important = true
            case .friendVisited(let s):
                env.sound.play(.chime, gain: 0.3)
                autoPhoto(.rareBehavior, caption: tr("Visita di un \(s.displayName.lowercased())", "A \(s.displayName.lowercased()) came to visit"))
                important = true
            case .breakReminder:
                env.sound.play(.chime, gain: 0.3)
            case .preyStored, .webCleaned, .badDay, .waitedForYou, .batteryLow, .batteryCharged:
                important = true
            case .courtship:
                env.sound.play(.chime, gain: 0.25)
                autoPhoto(.rareBehavior, caption: tr("Danza sui fili", "Dancing on the threads"))
                important = true
            case .trophyHung(let s):
                autoPhoto(.rareBehavior, caption: tr("Un ricordo: ", "A souvenir: ") + s.displayName)
                important = true
            case .focusChanged:
                env.sound.enabled = settings.soundEnabled && !world.isFocusing
                important = true
            default:
                break
            }
        }
        if important { scheduleSave() }
    }

    var displayName: String { world.spider.name.isEmpty ? tr("Il tuo ragno", "Your spider") : world.spider.name }

    /// First word of the account's full name, used only to write it in silk on screen.
    static var userFirstName: String? {
        NSFullUserName().split(separator: " ").first.map(String.init).flatMap { $0.count <= 9 ? $0 : nil }
    }

    private func notify(_ title: String, _ body: String) {
        guard settings.notificationsEnabled, !world.isFocusing else { return }
        env.notifier.post(title: title, body: body)
    }

    private func autoPhoto(_ reason: PhotoReason, caption: String) {
        // Defer one frame so the moment is fully drawn in the simulation state.
        DispatchQueue.main.async { [weak self] in self?.takePhoto(reason: reason, caption: caption) }
    }

    // MARK: Commands (menu bar, Nest, context menu)

    @discardableResult
    func takePhoto(reason: PhotoReason = .manual, caption: String = tr("Scatto manuale", "Manual shot")) -> PhotoRecord? {
        guard let rec = env.media.takePhoto(world: world, reason: reason, caption: caption) else { return nil }
        world.mutateSave { s in
            s.photos.append(rec)
            // Keep the album bounded: drop the oldest automatic photos first.
            while s.photos.count > env.config.maxPhotos {
                if let i = s.photos.firstIndex(where: { $0.reason != .manual }) { s.photos.remove(at: i) }
                else { s.photos.removeFirst() }
            }
        }
        cleanOrphanPhotos()
        scheduleSave()
        notifyListeners()
        return rec
    }

    func deletePhoto(_ p: PhotoRecord) {
        env.media.deletePhoto(p)
        world.mutateSave { $0.photos.removeAll { $0.id == p.id } }
        scheduleSave()
        notifyListeners()
    }

    private func cleanOrphanPhotos() {
        let keep = Set(world.save.photos.map(\.fileName))
        let files = (try? FileManager.default.contentsOfDirectory(atPath: env.media.photosURL.path)) ?? []
        for f in files where f.hasSuffix(".png") && !keep.contains(f) {
            try? FileManager.default.removeItem(at: env.media.photosURL.appendingPathComponent(f))
        }
    }

    func rename(_ name: String) {
        world.rename(name)
        scheduleSave()
        notifyListeners()
    }

    func update(_ mutate: (inout AppSettings) -> Void) {
        var s = settings
        mutate(&s)
        apply(settings: s)
    }

    func apply(settings new: AppSettings) {
        let old = settings
        world.apply(settings: new)
        if new.language != old.language { L10n.apply(new.language) }
        if new.displayMode != old.displayMode || new.displayID != old.displayID {
            world.setTerrain(ScreenGeometry.currentTerrain(new))
            companion?.setTerrain(world.terrain)
        }
        if new.companionEnabled != old.companionEnabled { setCompanion(new.companionEnabled) }
        if let c = companion { c.apply(settings: World.companionSettings(from: new, look: c.settings.look)) }
        env.sound.enabled = new.soundEnabled && !world.isFocusing
        env.sound.volume = Float(new.soundVolume)
        overlay.configure(layerMode: new.layerMode, joinFullscreen: !new.autoHideInFullscreen)
        if new.launchAtLogin != old.launchAtLogin {
            if !LoginItem.setEnabled(new.launchAtLogin) {
                world.mutateSave { $0.settings.launchAtLogin = LoginItem.isEnabled }
            }
        }
        if new.notificationsEnabled && !old.notificationsEnabled {
            env.notifier.requestAuthorization { [weak self] ok in
                if !ok { self?.update { $0.notificationsEnabled = false } }
            }
        }
        updateRunState()
        scheduleSave()
    }

    func hideTemporarily(minutes: Double) {
        hiddenUntil = Date().addingTimeInterval(minutes * 60)
        updateRunState()
    }

    func cancelTemporaryHide() {
        hiddenUntil = nil
        updateRunState()
    }

    func summon() {
        let m = NSEvent.mouseLocation
        let target = Vec2(Double(m.x), Double(m.y)) + Vec2(0, -60)
        if !settings.spiderVisible { update { $0.spiderVisible = true } }
        hiddenUntil = nil
        world.summon(to: target)
        updateRunState()
    }

    /// Deletes every stored file and starts over with a new spider.
    func eraseAllDataAndRestart() {
        scheduler.stop()
        do { try env.store.eraseEverything() } catch {
            Log.persistence.error("Erase failed: \(error.localizedDescription, privacy: .public)")
        }
        try? FileManager.default.createDirectory(at: env.media.photosURL, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: env.media.moltsURL, withIntermediateDirectories: true)
        let settingsKept = settings
        let fresh = World(save: SaveData(settings: settingsKept), terrain: ScreenGeometry.currentTerrain(settingsKept), config: env.config)
        fresh.userFirstName = GameController.userFirstName
        replaceWorld(fresh)
    }

    private func replaceWorld(_ w: World) {
        overlay.tearDown()
        world = w
        let o = OverlayManager(world: w, layerMode: w.settings.layerMode, joinFullscreen: !w.settings.autoHideInFullscreen)
        overlay = o
        o.contextMenuProvider = { [weak self] in self?.makeContextMenu() ?? NSMenu() }
        o.rebuildWindows()
        saveNow()
        updateRunState()
    }

    // MARK: Persistence

    func scheduleSave() {
        saveDebounce?.invalidate()
        saveDebounce = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) { [weak self] _ in self?.saveNow() }
    }

    func saveNow() {
        widgetBridge.publish(world)
        world.markSessionEnd()
        do { try env.store.write(world.save) } catch {
            Log.persistence.error("Save failed: \(error.localizedDescription, privacy: .public)")
        }
        if let c = companion {
            c.markSessionEnd()
            try? FileManager.default.createDirectory(at: companionStore.saveURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? companionStore.write(c.save)
        }
    }

    // MARK: Second spider

    /// Adds or removes the lodger. Its save is kept, so turning it back on brings the same spider.
    func setCompanion(_ on: Bool) {
        if on, companion == nil {
            var save = (try? companionStore.load()) ?? nil ?? World.companionSave(from: world.save)
            save.settings = World.companionSettings(from: settings, look: save.settings.look)
            var cfg = env.config
            cfg.hungerPerSecond = 0                       // it lives on the main spider's leftovers
            let c = World(save: save, terrain: world.terrain, config: cfg)
            companion = c
            overlay.companion = c
        } else if !on, let c = companion {
            try? FileManager.default.createDirectory(at: companionStore.saveURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? companionStore.write(c.save)
            companion = nil
            overlay.companion = nil
        }
        notifyListeners()
    }

    private func updateCompanion(dt: Double, perception p: Perception) {
        guard let c = companion else { return }
        if world.isFocusing != c.isFocusing {
            if let end = world.focusUntil, world.isFocusing { c.startFocus(until: end) } else { c.endFocus() }
        }
        _ = c.update(dt: dt, perception: p)
        // Territory: when they meet, one stands its ground and the other backs off.
        let reach = 55 * max(world.body.scale, c.body.scale, 0.8)
        guard Date().timeIntervalSince(lastDispute) > 45, world.canDispute, c.canDispute,
              world.body.position.distance(to: c.body.position) < reach else { return }
        lastDispute = Date()
        // Sometimes they court instead of fighting; the more they get on, the more often.
        if Double.random(in: 0...1) < 0.3 + world.companionAffinity * 0.5 {
            world.courtship(partner: c.body.position, partnerName: c.spider.name)
            c.courtship(partner: world.body.position, partnerName: displayName)
            world.adjustAffinity(0.08)
            notifyListeners()
            return
        }
        world.adjustAffinity(-0.03)
        let mainWins = world.disputeStrength + Double.random(in: 0...0.35) >= c.disputeStrength + Double.random(in: 0...0.35)
        world.territoryDispute(rival: c.body.position, rivalName: c.spider.name, won: mainWins)
        c.territoryDispute(rival: world.body.position, rivalName: displayName, won: !mainWins)
        notifyListeners()
    }

    private func dailyBackup() {
        let day = DayKey.key(for: Date())
        guard day != lastBackupDay else { return }
        lastBackupDay = day
        env.store.backup()
    }

    // MARK: Context menu on the spider

    var openNest: (() -> Void)?

    // MARK: Play

    func startGame(_ kind: GameKind) { world.startGame(kind); notifyListeners() }

    // Scroll wheel drives the fishing thread (global monitor: mouse events need no permission).
    private func installScrollMonitors() {
        guard scrollMonitors.isEmpty else { return }
        let handler: (NSEvent) -> Void = { [weak self] e in
            let k = e.hasPreciseScrollingDeltas ? 0.5 : 4.0
            self?.world.fishingScroll(Double(e.scrollingDeltaY) * k)
        }
        if let g = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel, handler: handler) { scrollMonitors.append(g) }
        if let l = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel, handler: { e in handler(e); return e }) { scrollMonitors.append(l) }
    }

    private func removeScrollMonitors() {
        scrollMonitors.forEach { NSEvent.removeMonitor($0) }
        scrollMonitors.removeAll()
    }

    // MARK: Focus mode

    func startFocus(minutes: Double?) {
        world.startFocus(until: minutes.map { Date().addingTimeInterval($0 * 60) } ?? .distantFuture)
        scheduleSave()
        notifyListeners()
    }

    func endFocus() { world.endFocus(); scheduleSave(); notifyListeners() }

    func toggleFocus() {
        guard settings.spiderVisible, !settings.paused else { return }
        if world.isFocusing { endFocus() } else { startFocus(minutes: 60) }
    }

    /// "Concentrazione" submenu: the spider sleeps and stays still.
    func makeFocusMenuItem() -> NSMenuItem {
        let item = NSMenuItem(title: tr("Modalità concentrazione", "Focus mode"), action: nil, keyEquivalent: "")
        let m = NSMenu()
        if world.isFocusing, let until = world.focusUntil {
            let info = NSMenuItem(title: until == .distantFuture ? tr("Attiva finché non la disattivi", "On until you turn it off")
                                  : tr("Attiva fino alle ", "On until ") + DateFormatter.localizedString(from: until, dateStyle: .none, timeStyle: .short),
                                  action: nil, keyEquivalent: "")
            info.isEnabled = false
            m.addItem(info)
            let end = ClosureMenuItem(title: tr("Termina concentrazione", "End focus"), keyEquivalent: "f") { [weak self] in self?.endFocus() }
            end.keyEquivalentModifierMask = [.control, .option, .command]
            m.addItem(end)
        } else {
            let one = ClosureMenuItem(title: tr("Per 1 ora", "For 1 hour"), keyEquivalent: "f") { [weak self] in self?.startFocus(minutes: 60) }
            one.keyEquivalentModifierMask = [.control, .option, .command]
            m.addItem(ClosureMenuItem(title: tr("Per 30 minuti", "For 30 minutes")) { [weak self] in self?.startFocus(minutes: 30) })
            m.addItem(one)
            m.addItem(ClosureMenuItem(title: tr("Per 2 ore", "For 2 hours")) { [weak self] in self?.startFocus(minutes: 120) })
            m.addItem(ClosureMenuItem(title: tr("Finché non la disattivo", "Until I turn it off")) { [weak self] in self?.startFocus(minutes: nil) })
        }
        m.addItem(.separator())
        let hint = NSMenuItem(title: tr("Il ragno dorme nella sua tana e non si muove: niente insetti, suoni o notifiche",
                                        "The spider sleeps in its den and stays still: no insects, sounds or notifications"), action: nil, keyEquivalent: "")
        hint.isEnabled = false
        m.addItem(hint)
        item.submenu = m
        item.state = world.isFocusing ? .on : .off
        item.isEnabled = settings.spiderVisible && !settings.paused
        return item
    }
    func endGame() { world.endGame(); notifyListeners() }
    func releaseInsect() { world.releaseInsectNearSpider() }

    /// "Gioca" submenu, shared by the menu bar and the spider's context menu.
    func makePlayMenuItem() -> NSMenuItem {
        let item = NSMenuItem(title: tr("Gioca", "Play"), action: nil, keyEquivalent: "")
        let m = NSMenu()
        if let g = world.game {
            let left = Int(g.remaining.rounded(.up))
            let detail = g.kind == .hide ? " · \(tr("round", "round")) \(min(g.round + 1, GameSession.hideRounds))/\(GameSession.hideRounds) · \(g.score) \(tr("punti", "points"))"
                                         : " · \(left) s · \(g.score) \(tr("punti", "points"))"
            let info = NSMenuItem(title: g.kind.localizedName + detail, action: nil, keyEquivalent: "")
            info.isEnabled = false
            m.addItem(info)
            m.addItem(ClosureMenuItem(title: tr("Termina il gioco", "End game")) { [weak self] in self?.endGame() })
        } else {
            m.addItem(ClosureMenuItem(title: tr("Esca sul cursore (1 minuto)", "Lure on the cursor (1 minute)")) { [weak self] in self?.startGame(.lure) })
            m.addItem(ClosureMenuItem(title: tr("Pioggia di insetti (45 secondi)", "Insect rain (45 seconds)")) { [weak self] in self?.startGame(.rush) })
            m.addItem(ClosureMenuItem(title: tr("Nascondino (3 round)", "Hide and seek (3 rounds)")) { [weak self] in self?.startGame(.hide) })
            m.addItem(ClosureMenuItem(title: tr("Pesca al filo (1 minuto): rotella per salire e scendere", "Thread fishing (1 minute): scroll to go up and down")) { [weak self] in self?.startGame(.fishing) })
            let defense = ClosureMenuItem(title: world.web?.isComplete == true ? tr("Difendi la tela (1 minuto): clicca le vespe", "Defend the web (1 minute): click the wasps")
                                                                               : tr("Difendi la tela (serve una ragnatela finita)", "Defend the web (needs a finished web)")) { [weak self] in self?.startGame(.defense) }
            defense.isEnabled = world.web?.isComplete == true
            m.addItem(defense)
        }
        m.addItem(.separator())
        m.addItem(ClosureMenuItem(title: tr("Libera un insetto vicino al ragno", "Release an insect near the spider")) { [weak self] in self?.releaseInsect() })
        let hint = NSMenuItem(title: tr("Suggerimento: trascina un insetto vicino al ragno per imboccarlo",
                                        "Tip: drag an insect next to the spider to feed it"), action: nil, keyEquivalent: "")
        hint.isEnabled = false
        m.addItem(hint)
        item.submenu = m
        item.isEnabled = settings.spiderVisible && !settings.paused
        return item
    }

    private func makeContextMenu() -> NSMenu {
        let menu = NSMenu()
        let title = NSMenuItem(title: "\(displayName) · \(tr("Livello", "Level")) \(world.level)", action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        menu.addItem(.separator())
        menu.addItem(makePlayMenuItem())
        menu.addItem(makeFocusMenuItem())
        menu.addItem(ClosureMenuItem(title: tr("Scatta una foto", "Take a photo")) { [weak self] in self?.takePhoto() })
        menu.addItem(ClosureMenuItem(title: tr("Apri la Tana (stato, giochi, collezioni)…", "Open the Den (status, games, collections)…")) { [weak self] in self?.openNest?() })
        menu.addItem(ClosureMenuItem(title: tr("Nascondi per 15 minuti", "Hide for 15 minutes")) { [weak self] in self?.hideTemporarily(minutes: 15) })
        return menu
    }
}

/// NSMenuItem that runs a closure.
final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, keyEquivalent: String = "", handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: keyEquivalent)
        target = self
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func run() { handler() }
}
