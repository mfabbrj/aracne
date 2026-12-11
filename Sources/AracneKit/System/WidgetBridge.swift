import AppKit
import ImageIO
import UniformTypeIdentifiers
import WidgetKit
import SpiderCore
import SpiderRender

/// Publishes a small status file and a portrait for the WidgetKit extension, which can only read
/// Application Support/Aracne/Widget. Written only when something shown by the widget changes.
final class WidgetBridge {
    private let folder: URL
    private var lastKey = ""
    private var portraitKey = ""
    private var timer = 5.0

    init(dataDirectory: URL) {
        folder = dataDirectory.appendingPathComponent("Widget", isDirectory: true)
    }

    func tick(dt: Double, world: World) {
        timer -= dt
        guard timer <= 0 else { return }
        timer = 30
        publish(world)
    }

    func publish(_ w: World) {
        let s = w.save
        let hunger = s.spider.hunger
        let level = World.hungerLevel(hunger)
        let hungerText = level == 2 ? tr("Ha molta fame", "Very hungry") : level == 1 ? tr("Ha fame", "Hungry") : tr("Sazio", "Well fed")
        let lastCatch = s.history.last { $0.kind == .capture || $0.kind == .newSpecies }?.detail
        var note: String?
        if let sac = s.eggSac {
            let h = Int((max(0, sac.hatchAt.timeIntervalSinceNow) / 3600).rounded(.up))
            note = tr("Uova: si schiudono fra \(h) h", "Eggs: hatching in \(h) h")
        } else {
            note = Diary.page(w.diaryToday).first
        }
        var status: [String: Any] = [
            "name": s.spider.name.isEmpty ? tr("Il tuo ragno", "Your spider") : s.spider.name,
            "level": s.spider.level, "mood": w.mood.localizedName, "hunger": (hunger * 20).rounded() / 20,
            "hungerText": hungerText, "eaten": s.spider.insectsEaten, "season": Season.of(Date()).localizedName,
            "english": L10n.isEnglish,
        ]
        if let lastCatch { status["lastCatch"] = lastCatch }
        if let note { status["note"] = note }
        let key = status.keys.sorted().map { "\($0)=\(status[$0]!)" }.joined(separator: "|")
        let look = s.settings.look, style = s.settings.spiderStyle
        let pKey = "\(s.spider.appearanceSeed)-\(s.spider.moltCount)-\(style.rawValue)-\(look)"
        guard key != lastKey || pKey != portraitKey else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if pKey != portraitKey {
            portraitKey = pKey
            let pose = SceneRenderer.standingPose(seed: s.spider.appearanceSeed, moltCount: s.spider.moltCount, scale: 1.6, style: style, look: look)
            if let img = SceneRenderer.image(of: pose, pixelSize: 256),
               let dest = CGImageDestinationCreateWithURL(folder.appendingPathComponent("spider.png") as CFURL, UTType.png.identifier as CFString, 1, nil) {
                CGImageDestinationAddImage(dest, img, nil)
                CGImageDestinationFinalize(dest)
            }
        }
        lastKey = key
        var out = status
        out["updated"] = ISO8601DateFormatter().string(from: Date())
        if let data = try? JSONSerialization.data(withJSONObject: out, options: [.sortedKeys]) {
            try? data.write(to: folder.appendingPathComponent("status.json"), options: .atomic)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
