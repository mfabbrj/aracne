import AppKit
import SpiderCore
import SpiderRender

/// Owns one overlay window per display, keeps them in sync with the screen configuration,
/// performs dynamic click-through and turns mouse input into world interactions.
final class OverlayManager: OverlayInteractionDelegate {
    private(set) var windows: [CGDirectDisplayID: OverlayWindow] = [:]
    private var companionViews: [CGDirectDisplayID: OverlayView] = [:]
    /// Second spider (drawn only; it reacts to the cursor through its own world).
    var companion: World? {
        didSet { if companion == nil { companionViews.values.forEach { $0.clear() } } }
    }
    private let world: World
    private var layerMode: WindowLayerMode
    private var joinFullscreen: Bool
    private var hiddenDisplays: Set<CGDirectDisplayID> = []
    private(set) var isShown = false

    // Interaction state.
    private var mouseDownPoint: Vec2?
    private var carrying = false
    private var dragging = false
    private var dragSamples: [(Vec2, TimeInterval)] = []
    private var globalDragMonitor: Any?
    private var localDragMonitor: Any?
    private var lastCutPoint: Vec2?

    var contextMenuProvider: (() -> NSMenu)?
    var onInteraction: (() -> Void)?

    init(world: World, layerMode: WindowLayerMode, joinFullscreen: Bool) {
        self.world = world
        self.layerMode = layerMode
        self.joinFullscreen = joinFullscreen
    }

    // MARK: Windows

    func rebuildWindows() {
        let screens = NSScreen.screens
        let ids = Set(screens.map(\.displayID))
        for (id, w) in windows where !ids.contains(id) {
            w.orderOut(nil)
            windows[id] = nil
            companionViews[id] = nil
        }
        for screen in screens {
            let w = windows[screen.displayID] ?? {
                let w = OverlayWindow(screen: screen, layerMode: layerMode, joinFullscreenSpaces: joinFullscreen)
                let v = OverlayView(frame: NSRect(origin: .zero, size: screen.frame.size))
                v.interaction = self
                w.contentView = v
                windows[screen.displayID] = w
                return w
            }()
            w.setFrame(screen.frame, display: false)
            if let v = w.contentView as? OverlayView {
                v.frame = NSRect(origin: .zero, size: screen.frame.size)
                v.screenOrigin = screen.frame.origin
                v.updateContentsScale(screen.backingScaleFactor)
                let cv = companionViews[screen.displayID] ?? {
                    let cv = OverlayView(frame: v.bounds)
                    cv.passive = true
                    v.addSubview(cv)
                    companionViews[screen.displayID] = cv
                    return cv
                }()
                cv.frame = v.bounds
                cv.screenOrigin = screen.frame.origin
                cv.updateContentsScale(screen.backingScaleFactor)
            }
        }
        applyVisibility()
        Log.desktop.info("Overlay windows: \(self.windows.count) display(s)")
    }

    func configure(layerMode: WindowLayerMode, joinFullscreen: Bool) {
        guard layerMode != self.layerMode || joinFullscreen != self.joinFullscreen else { return }
        self.layerMode = layerMode
        self.joinFullscreen = joinFullscreen
        windows.values.forEach { $0.configure(layerMode: layerMode, joinFullscreenSpaces: joinFullscreen) }
    }

    func show() {
        isShown = true
        applyVisibility()
        installDragMonitors()
    }

    func hide() {
        isShown = false
        applyVisibility()
        removeDragMonitors()
        endInteraction()
    }

    /// Displays currently showing a fullscreen app (overlay hidden there).
    func setHiddenDisplays(_ ids: Set<CGDirectDisplayID>) {
        guard ids != hiddenDisplays else { return }
        hiddenDisplays = ids
        applyVisibility()
    }

    func isDisplayHidden(containing p: Vec2) -> Bool {
        guard let s = ScreenGeometry.screen(containing: p) else { return false }
        return hiddenDisplays.contains(s.displayID)
    }

    private func applyVisibility() {
        for (id, w) in windows {
            let visible = isShown && !hiddenDisplays.contains(id)
            if visible {
                if !w.isVisible { w.orderFrontRegardless() }
            } else {
                (w.contentView as? OverlayView)?.clear()
                w.orderOut(nil)
            }
        }
    }

    func tearDown() {
        removeDragMonitors()
        for w in windows.values { w.orderOut(nil); w.close() }
        windows.removeAll()
    }

    // MARK: Per-frame

    func render(webOpacity: Double, showShadow: Bool) {
        for (id, w) in windows where isShown && !hiddenDisplays.contains(id) {
            (w.contentView as? OverlayView)?.render(world: world, webOpacity: webOpacity, showShadow: showShadow)
            if let c = companion { companionViews[id]?.render(world: c, webOpacity: webOpacity, showShadow: showShadow) }
        }
    }

    /// Click-through: the window under the cursor accepts mouse events only while the cursor
    /// is over the spider's drawn silhouette (or a drag is in progress).
    func updateClickThrough(cursor: Vec2) {
        let pose = world.pose
        let overSpider = dragging || carrying || mouseDownPoint != nil || SpiderRenderer.hitTest(pose, point: cursor, tolerance: 4)
            || world.insectAt(cursor) != nil || world.waspAt(cursor) != nil
        for w in windows.values {
            let capture = overSpider && w.frame.contains(cursor.cg)
            if w.ignoresMouseEvents == capture { w.ignoresMouseEvents = !capture }
        }
    }

    // MARK: Web cutting by dragging anywhere (global monitor, mouse only)

    private func installDragMonitors() {
        guard globalDragMonitor == nil else { return }
        let handler: (NSEvent) -> Void = { [weak self] e in self?.handleGlobalDrag(e) }
        globalDragMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp], handler: handler)
        localDragMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) { e in handler(e); return e }
    }

    private func removeDragMonitors() {
        if let m = globalDragMonitor { NSEvent.removeMonitor(m) }
        if let m = localDragMonitor { NSEvent.removeMonitor(m) }
        globalDragMonitor = nil
        localDragMonitor = nil
    }

    private func handleGlobalDrag(_ e: NSEvent) {
        if e.type == .leftMouseUp { lastCutPoint = nil; return }
        guard !dragging && !carrying else { return }
        let m = NSEvent.mouseLocation
        let p = Vec2(Double(m.x), Double(m.y))
        if let last = lastCutPoint, world.cutWeb(from: last, to: p) > 0 { onInteraction?() }
        lastCutPoint = p
    }

    // MARK: OverlayInteractionDelegate

    func overlayMouseDown(at p: Vec2) {
        mouseDownPoint = p
        dragging = false
        dragSamples = [(p, ProcessInfo.processInfo.systemUptime)]
        if world.shooWasp(at: p) { mouseDownPoint = nil; onInteraction?(); return }
        // Prey takes precedence when the click is on an insect rather than on the spider.
        if !world.bodyContains(p, tolerance: 2), let id = world.insectAt(p), world.beginCarry(insect: id, at: p) {
            carrying = true
            NSCursor.closedHand.push()
            onInteraction?()
        }
    }

    func overlayMouseDragged(to p: Vec2) {
        guard let down = mouseDownPoint else { return }
        let now = ProcessInfo.processInfo.systemUptime
        dragSamples.append((p, now))
        dragSamples.removeAll { now - $0.1 > 0.12 }
        if carrying { world.carry(to: p); return }
        if !dragging && p.distance(to: down) > 4 {
            dragging = world.beginDrag(at: p)
            if dragging { NSCursor.closedHand.push(); onInteraction?() }
        }
        if dragging { world.drag(to: p) }
    }

    func overlayMouseUp(at p: Vec2) {
        defer { endInteraction() }
        guard mouseDownPoint != nil else { return }
        if carrying {
            world.releaseCarried(at: p, velocity: dragVelocity())
            onInteraction?()
            return
        }
        if dragging {
            var v = Vec2.zero
            if let first = dragSamples.first, let last = dragSamples.last, last.1 - first.1 > 0.01 {
                v = (last.0 - first.0) / (last.1 - first.1)
            }
            world.endDrag(velocity: v)
        } else {
            world.poke(at: p)
        }
        onInteraction?()
    }

    func overlayMouseMoved(at p: Vec2) {
        // Petting is detected by the world from the per-frame cursor position.
    }

    func overlayRightMouseDown(at p: Vec2, event: NSEvent, view: NSView) {
        guard let menu = contextMenuProvider?() else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: view)
    }

    private func dragVelocity() -> Vec2 {
        guard let first = dragSamples.first, let last = dragSamples.last, last.1 - first.1 > 0.01 else { return .zero }
        return (last.0 - first.0) / (last.1 - first.1)
    }

    private func endInteraction() {
        if dragging || carrying { NSCursor.pop() }
        dragging = false
        carrying = false
        mouseDownPoint = nil
        dragSamples.removeAll()
    }
}
