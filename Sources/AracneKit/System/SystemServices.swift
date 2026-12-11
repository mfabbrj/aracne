import AppKit
import ServiceManagement
import SpiderCore
import UserNotifications

/// Optional start at login via the modern Service Management API (no helper app needed).
enum LoginItem {
    static var isAvailable: Bool { Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension == "app" }

    static var isEnabled: Bool { isAvailable && SMAppService.mainApp.status == .enabled }

    /// The one-time automatic registration only happens for an installed copy, never for a
    /// build folder or a mounted disk image.
    static var isInstalled: Bool {
        let path = Bundle.main.bundleURL.path
        return isAvailable && (path.hasPrefix("/Applications/") || path.hasPrefix(NSHomeDirectory() + "/Applications/"))
    }

    @discardableResult
    static func setEnabled(_ on: Bool) -> Bool {
        guard isAvailable else { return false }
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            return true
        } catch {
            Log.app.error("Login item change failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}

/// Local notifications for milestones. Permission is requested only when the user turns
/// notifications on in Settings.
final class Notifier {
    private var authorized = false
    private var available: Bool { Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension == "app" }

    func requestAuthorization(completion: @escaping (Bool) -> Void) {
        guard available else { completion(false); return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] ok, _ in
            DispatchQueue.main.async {
                self?.authorized = ok
                completion(ok)
            }
        }
    }

    func refreshAuthorization() {
        guard available else { return }
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] s in
            DispatchQueue.main.async { self?.authorized = s.authorizationStatus == .authorized }
        }
    }

    func post(title: String, body: String) {
        guard available, authorized else { return }
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        let req = UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }
}
