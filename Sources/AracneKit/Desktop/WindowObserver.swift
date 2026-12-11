import AppKit
import SpiderCore

/// Reads the geometry of on-screen application windows via the window server.
///
/// Privacy: only bounds, layer and owner PID are read. These fields are available without
/// the Screen Recording permission; window titles and pixels are never requested.
final class WindowObserver {
    struct Snapshot {
        var windows: [Rect] = []
        /// Topmost normal window (the window server lists windows front to back).
        var front: Rect?
        /// Displays (by frame, AppKit coords) covered by a window of another app that fills
        /// the whole display: fullscreen apps, presentations, games, fullscreen video.
        var fullscreenDisplays: [CGRect] = []
    }

    private let queue = DispatchQueue(label: "app.aracne.windowobserver", qos: .utility)
    private var timer: DispatchSourceTimer?
    private var previous: [CGWindowID: CGRect] = [:]
    private var pendingChanges: [WindowChange] = []
    private let lock = NSLock()
    private var latest = Snapshot()
    private let ownPID = ProcessInfo.processInfo.processIdentifier
    private(set) var isRunning = false

    /// Called on the main queue after each poll.
    var onUpdate: ((Snapshot) -> Void)?

    func start(interval: TimeInterval = 1.0) {
        guard !isRunning else { return }
        isRunning = true
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: interval, leeway: .milliseconds(250))
        t.setEventHandler { [weak self] in self?.poll() }
        t.resume()
        timer = t
        Log.desktop.info("Window observer started")
    }

    func stop() {
        timer?.cancel()
        timer = nil
        isRunning = false
        lock.lock()
        previous.removeAll()
        pendingChanges.removeAll()
        latest = Snapshot()
        lock.unlock()
        Log.desktop.info("Window observer stopped")
    }

    /// Changes accumulated since the last call (consumed).
    func takeChanges() -> [WindowChange] {
        lock.lock(); defer { lock.unlock() }
        let c = pendingChanges
        pendingChanges.removeAll()
        return c
    }

    var snapshot: Snapshot {
        lock.lock(); defer { lock.unlock() }
        return latest
    }

    /// Forces an immediate poll (e.g. after a Space change).
    func pollNow() { queue.async { [weak self] in self?.poll() } }

    private func poll() {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return }
        let screens: [CGRect] = DispatchQueue.main.sync { NSScreen.screens.map(\.frame) }
        let primaryH: CGFloat = DispatchQueue.main.sync { ScreenGeometry.primaryHeight }

        var current: [CGWindowID: CGRect] = [:]
        var fullscreen: [CGRect] = []
        var front: CGRect?
        for info in list {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != ownPID,
                  let num = info[kCGWindowNumber as String] as? CGWindowID,
                  let bd = info[kCGWindowBounds as String] as? NSDictionary,
                  let qr = CGRect(dictionaryRepresentation: bd) else { continue }
            let alpha = info[kCGWindowAlpha as String] as? Double ?? 1
            guard alpha > 0.05, qr.width > 60, qr.height > 60 else { continue }
            let r = CGRect(x: qr.minX, y: primaryH - qr.maxY, width: qr.width, height: qr.height)
            current[num] = r
            if front == nil { front = r }
            for s in screens where abs(r.minX - s.minX) < 1 && abs(r.minY - s.minY) < 1 && abs(r.width - s.width) < 1 && abs(r.height - s.height) < 1 {
                fullscreen.append(s)
            }
        }

        var changes: [WindowChange] = []
        for (id, r) in current {
            if let old = previous[id] {
                if abs(old.minX - r.minX) > 2 || abs(old.minY - r.minY) > 2 || abs(old.width - r.width) > 2 || abs(old.height - r.height) > 2 {
                    changes.append(.moved(from: ScreenGeometry.rect(old), to: ScreenGeometry.rect(r)))
                }
            } else if !previous.isEmpty {
                changes.append(.appeared(ScreenGeometry.rect(r)))
            }
        }
        for (id, r) in previous where current[id] == nil {
            changes.append(.closed(ScreenGeometry.rect(r)))
        }

        let snap = Snapshot(windows: current.values.map(ScreenGeometry.rect), front: front.map(ScreenGeometry.rect), fullscreenDisplays: fullscreen)
        lock.lock()
        previous = current
        pendingChanges.append(contentsOf: changes)
        if pendingChanges.count > 64 { pendingChanges.removeFirst(pendingChanges.count - 64) }
        latest = snap
        lock.unlock()
        DispatchQueue.main.async { [weak self] in self?.onUpdate?(snap) }
    }
}
