import Foundation
import SpiderCore

/// Dependency container: every service is created once here and injected where needed,
/// which keeps components replaceable in tests.
struct AppEnvironment {
    let dataDirectory: URL
    let store: SaveStore
    let media: MediaLibrary
    let sound: SoundEngine
    let notifier: Notifier
    let config: SimulationConfig

    static func live() -> AppEnvironment {
        let dir: URL
        if let override = ProcessInfo.processInfo.environment["ARACNE_DATA_DIR"], !override.isEmpty {
            dir = URL(fileURLWithPath: override, isDirectory: true)
        } else {
            dir = SaveStore.defaultDirectory()
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return AppEnvironment(dataDirectory: dir, store: SaveStore(directory: dir), media: MediaLibrary(root: dir),
                              sound: SoundEngine(), notifier: Notifier(), config: .standard)
    }
}
