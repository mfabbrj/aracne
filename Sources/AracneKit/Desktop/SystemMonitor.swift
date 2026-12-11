import AppKit
import IOKit.ps
import CoreGraphics
import SpiderCore

/// Observes system-level state that should suspend or resume the spider: sleep/wake,
/// screen lock, fast user switching, Space changes and display reconfiguration.
final class SystemMonitor {
    var onSuspend: ((String) -> Void)?
    var onResume: ((String) -> Void)?
    var onSpaceChange: (() -> Void)?
    var onScreensChanged: (() -> Void)?

    private var tokens: [(NotificationCenter, NSObjectProtocol)] = []

    func start() {
        let ws = NSWorkspace.shared.notificationCenter
        let dc = DistributedNotificationCenter.default()
        let nc = NotificationCenter.default
        observe(ws, NSWorkspace.willSleepNotification) { [weak self] in self?.onSuspend?("sleep") }
        observe(ws, NSWorkspace.didWakeNotification) { [weak self] in self?.onResume?("sleep") }
        observe(ws, NSWorkspace.sessionDidResignActiveNotification) { [weak self] in self?.onSuspend?("session") }
        observe(ws, NSWorkspace.sessionDidBecomeActiveNotification) { [weak self] in self?.onResume?("session") }
        observe(ws, NSWorkspace.screensDidSleepNotification) { [weak self] in self?.onSuspend?("display") }
        observe(ws, NSWorkspace.screensDidWakeNotification) { [weak self] in self?.onResume?("display") }
        observe(ws, NSWorkspace.activeSpaceDidChangeNotification) { [weak self] in self?.onSpaceChange?() }
        observe(dc, Notification.Name("com.apple.screenIsLocked")) { [weak self] in self?.onSuspend?("lock") }
        observe(dc, Notification.Name("com.apple.screenIsUnlocked")) { [weak self] in self?.onResume?("lock") }
        observe(nc, NSApplication.didChangeScreenParametersNotification) { [weak self] in self?.onScreensChanged?() }
    }

    func stop() {
        for (center, t) in tokens { center.removeObserver(t) }
        tokens.removeAll()
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name, _ block: @escaping () -> Void) {
        let t = center.addObserver(forName: name, object: nil, queue: .main) { _ in block() }
        tokens.append((center, t))
    }

    /// Seconds since the last user input of any kind. Only the elapsed time is read:
    /// which keys or buttons were used is never observed.
    static func userIdleSeconds() -> Double {
        guard let any = CGEventType(rawValue: UInt32.max) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: any)
    }

    /// Internal battery charge 0…1 and whether it is on power; nil on Macs without a battery.
    /// Only the charge level and the power source are read.
    static func battery() -> (level: Double?, charging: Bool) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return (nil, true) }
        for ps in list {
            guard let d = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any],
                  (d[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }
            let cur = d[kIOPSCurrentCapacityKey] as? Int ?? 0, cap = d[kIOPSMaxCapacityKey] as? Int ?? 100
            return (Double(cur) / Double(max(cap, 1)), (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue)
        }
        return (nil, true)
    }
}
