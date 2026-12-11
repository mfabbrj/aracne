import Foundation
@testable import SpiderCore

enum TestSupport {
    static let terrain = Terrain(regions: [Rect(x: 0, y: 0, width: 1440, height: 875)])
    static let dualTerrain = Terrain(regions: [Rect(x: 0, y: 0, width: 1440, height: 875),
                                               Rect(x: 1440, y: 100, width: 1920, height: 1055)])

    static func world(seed: UInt64 = 7, configure: (inout SaveData) -> Void = { _ in }) -> World {
        var save = SaveData(spider: SpiderRecord(appearanceSeed: 99))
        save.lastPosition = Vec2(700, 430)
        configure(&save)
        return World(save: save, terrain: terrain, seed: seed)
    }

    /// Steps a world at 30 Hz.
    @discardableResult
    static func run(_ w: World, seconds: Double, cursor: Vec2? = nil, hour: Double = 14,
                    perFrame: ((Double) -> Perception?)? = nil) -> [WorldEvent] {
        var events: [WorldEvent] = []
        let dt = 1.0 / 30
        var t = 0.0
        while t < seconds {
            let p = perFrame?(t) ?? Perception(cursor: cursor, hour: hour)
            events += w.update(dt: dt, perception: p)
            t += dt
        }
        return events
    }

    static func tempDir() -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("aracne-tests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    static func isFinite(_ v: Vec2) -> Bool { v.x.isFinite && v.y.isFinite }
}
