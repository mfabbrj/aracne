import AppKit
import Combine
import SpiderCore
import SpiderRender

/// View model for the Nest window: a periodically refreshed snapshot of the saved state.
final class NestModel: ObservableObject {
    @Published private(set) var save: SaveData
    @Published private(set) var state: BehaviorState
    @Published private(set) var isRunning: Bool
    @Published private(set) var displayName: String
    @Published private(set) var portrait: NSImage?
    @Published private(set) var mood: Mood = .calm
    @Published private(set) var emote: EmoteKind?
    @Published private(set) var fear = 0.0
    @Published private(set) var anger = 0.0
    @Published private(set) var game: GameSession?

    let controller: GameController
    private var listener: UUID?
    private var portraitKey = ""
    private var lastRefresh = Date.distantPast

    init(controller: GameController) {
        self.controller = controller
        save = controller.world.save
        state = controller.world.state
        isRunning = controller.isRunning
        displayName = controller.displayName
        refresh(force: true)
    }

    func activate() {
        guard listener == nil else { return }
        listener = controller.addListener { [weak self] in self?.refresh(force: false) }
        refresh(force: true)
    }

    func deactivate() {
        if let l = listener { controller.removeListener(l) }
        listener = nil
    }

    func refresh(force: Bool) {
        guard force || Date().timeIntervalSince(lastRefresh) > 0.9 else { return }
        lastRefresh = Date()
        let w = controller.world
        save = w.save
        state = w.state
        isRunning = controller.isRunning
        displayName = controller.displayName
        mood = w.mood
        emote = w.emote?.kind
        fear = w.fear
        anger = w.anger
        game = w.game
        let style = save.settings.spiderStyle, look = save.settings.look
        let key = "\(save.spider.appearanceSeed)-\(save.spider.moltCount)-\(style.rawValue)-\(look)"
        if key != portraitKey {
            portraitKey = key
            let pose = SceneRenderer.standingPose(seed: save.spider.appearanceSeed, moltCount: save.spider.moltCount, scale: 1.6, style: style, look: look)
            portrait = SceneRenderer.image(of: pose, pixelSize: 560).map { NSImage(cgImage: $0, size: NSSize(width: 280, height: 280)) }
        }
    }

    var personality: Personality { save.personality }
    var media: MediaLibrary { controller.env.media }

    func rename(_ n: String) { controller.rename(n); refresh(force: true) }
    func takePhoto() { controller.takePhoto(); refresh(force: true) }
    func delete(_ p: PhotoRecord) { controller.deletePhoto(p); refresh(force: true) }
    func reveal(_ url: URL) { NSWorkspace.shared.activateFileViewerSelecting([url]) }

    private var insectImages: [String: NSImage] = [:]
    func insectImage(_ s: InsectSpecies, silhouette: Bool) -> NSImage? {
        let key = "\(s.rawValue)-\(silhouette)"
        if let i = insectImages[key] { return i }
        guard let cg = SceneRenderer.insectImage(s, pixelSize: 240, silhouette: silhouette) else { return nil }
        let img = NSImage(cgImage: cg, size: NSSize(width: 120, height: 120))
        insectImages[key] = img
        return img
    }
}

enum Format {
    static func duration(_ seconds: Double) -> String {
        let s = Int(seconds)
        let d = s / 86_400, h = (s % 86_400) / 3600, m = (s % 3600) / 60
        if d > 0 { return "\(d) \(tr("g", "d")) \(h) h" }
        if h > 0 { return "\(h) h \(m) min" }
        if m > 0 { return "\(m) min" }
        return tr("meno di un minuto", "less than a minute")
    }

    static func date(_ d: Date) -> String {
        d.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(L10n.locale))
    }

    static func dateTime(_ d: Date) -> String {
        d.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(L10n.locale))
    }
}
