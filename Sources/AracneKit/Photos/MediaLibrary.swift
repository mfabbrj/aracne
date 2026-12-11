import AppKit
import ImageIO
import SpiderCore
import SpiderRender
import UniformTypeIdentifiers

/// Stores photos and molt thumbnails as PNG files under Application Support.
final class MediaLibrary {
    let photosURL: URL
    let moltsURL: URL
    private let fm = FileManager.default
    private var cache = NSCache<NSString, NSImage>()

    init(root: URL) {
        photosURL = root.appendingPathComponent("Photos", isDirectory: true)
        moltsURL = root.appendingPathComponent("Molts", isDirectory: true)
        try? fm.createDirectory(at: photosURL, withIntermediateDirectories: true)
        try? fm.createDirectory(at: moltsURL, withIntermediateDirectories: true)
        cache.countLimit = 120
    }

    @discardableResult
    func writePNG(_ image: CGImage, to url: URL) -> Bool {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(dest, image, nil)
        return CGImageDestinationFinalize(dest)
    }

    /// Renders and stores a photo of the current scene. Returns the record, or nil on failure.
    func takePhoto(world: World, reason: PhotoReason, caption: String) -> PhotoRecord? {
        guard let img = SceneRenderer.photo(of: world) else { return nil }
        let id = UUID()
        let name = "\(id.uuidString).png"
        guard writePNG(img, to: photosURL.appendingPathComponent(name)) else {
            Log.app.error("Could not write photo")
            return nil
        }
        return PhotoRecord(id: id, date: Date(), reason: reason, caption: caption, fileName: name, level: world.level)
    }

    func saveMoltImage(_ record: MoltRecord, pose: SpiderPose) -> String? {
        guard let img = SceneRenderer.image(of: pose, pixelSize: 512, shadow: false) else { return nil }
        let name = "molt-\(record.moltNumber)-\(record.id.uuidString.prefix(8)).png"
        return writePNG(img, to: moltsURL.appendingPathComponent(name)) ? name : nil
    }

    func photoURL(_ p: PhotoRecord) -> URL { photosURL.appendingPathComponent(p.fileName) }
    func moltURL(_ file: String) -> URL { moltsURL.appendingPathComponent(file) }

    func image(at url: URL) -> NSImage? {
        if let c = cache.object(forKey: url.path as NSString) { return c }
        guard let img = NSImage(contentsOf: url) else { return nil }
        cache.setObject(img, forKey: url.path as NSString)
        return img
    }

    func deletePhoto(_ p: PhotoRecord) {
        let url = photoURL(p)
        cache.removeObject(forKey: url.path as NSString)
        try? fm.removeItem(at: url)
    }
}
