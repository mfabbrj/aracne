import CoreGraphics
import Foundation
import SpiderCore
import SpiderRender

/// Generates the app icon (an .iconset folder for `iconutil`) from the same procedural
/// renderer used on the desktop.
enum IconRenderer {
    static func renderIconset(to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let sizes: [(Int, String)] = [
            (16, "icon_16x16"), (32, "icon_16x16@2x"), (32, "icon_32x32"), (64, "icon_32x32@2x"),
            (128, "icon_128x128"), (256, "icon_128x128@2x"), (256, "icon_256x256"), (512, "icon_256x256@2x"),
            (512, "icon_512x512"), (1024, "icon_512x512@2x"),
        ]
        let media = MediaLibrary(root: FileManager.default.temporaryDirectory.appendingPathComponent("aracne-icon"))
        for (px, name) in sizes {
            guard let img = icon(pixels: px) else { continue }
            media.writePNG(img, to: dir.appendingPathComponent("\(name).png"))
        }
    }

    static func icon(pixels: Int) -> CGImage? {
        guard let ctx = SceneRenderer.makeContext(width: pixels, height: pixels) else { return nil }
        let s = Double(pixels)
        // macOS icon grid: rounded square inset ~10%.
        let inset = (s * 0.098).rounded()
        let rect = CGRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
        let path = CGPath(roundedRect: rect, cornerWidth: rect.width * 0.225, cornerHeight: rect.width * 0.225, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.01), blur: s * 0.025, color: CGColor(gray: 0, alpha: 0.3))
        ctx.addPath(path)
        ctx.setFillColor(CGColor(srgbRed: 0.95, green: 0.88, blue: 0.74, alpha: 1))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                           colors: [CGColor(srgbRed: 0.99, green: 0.94, blue: 0.82, alpha: 1),
                                    CGColor(srgbRed: 0.93, green: 0.76, blue: 0.58, alpha: 1)] as CFArray,
                           locations: [0, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: rect.maxY), end: CGPoint(x: 0, y: rect.minY), options: [])
        // Artwork on a coarse grid, scaled up without smoothing.
        let n = min(pixels, 92)
        if let art = artwork(grid: n) {
            ctx.interpolationQuality = .none
            ctx.draw(art, in: rect)
        }
        ctx.restoreGState()
        // Thin rim so the tile reads on light backgrounds too.
        ctx.addPath(path)
        ctx.setStrokeColor(CGColor(srgbRed: 0.45, green: 0.30, blue: 0.18, alpha: 0.35))
        ctx.setLineWidth(max(0.5, s * 0.004))
        ctx.strokePath()
        return ctx.makeImage()
    }

    /// Web and spider drawn at `grid` × `grid` pixels, without antialiasing.
    static func artwork(grid n: Int) -> CGImage? {
        guard let ctx = SceneRenderer.makeContext(width: n, height: n) else { return nil }
        ctx.setShouldAntialias(false)
        ctx.setAllowsAntialiasing(false)
        let s = Double(n)
        // Orb web anchored in the top-right corner, with straight sticky segments between spokes.
        let hx: Double = s * 0.86, hy: Double = s * 0.86
        let hub = CGPoint(x: hx, y: hy)
        let step: Double = Double.pi / 12
        let spokes: [Double] = (0..<7).map { (i: Int) -> Double in Double.pi - 0.12 + Double(i) * step }
        ctx.setStrokeColor(CGColor(srgbRed: 0.55, green: 0.40, blue: 0.28, alpha: 0.4))
        ctx.setLineWidth(1)
        for a in spokes {
            ctx.move(to: hub)
            let ex: Double = hx + cos(a) * s, ey: Double = hy + sin(a) * s
            ctx.addLine(to: CGPoint(x: ex, y: ey))
        }
        for r in stride(from: 0.12, through: 0.6, by: 0.096) {
            for (i, a) in spokes.enumerated() {
                let px: Double = hx + cos(a) * s * r, py: Double = hy + sin(a) * s * r
                let p = CGPoint(x: px, y: py)
                if i == 0 { ctx.move(to: p) } else { ctx.addLine(to: p) }
            }
        }
        ctx.strokePath()
        // Dragline from the web down to the spider.
        let body = CGPoint(x: (s * 0.47).rounded(), y: (s * 0.40).rounded())
        ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.9))
        ctx.move(to: CGPoint(x: body.x + 1, y: s))
        ctx.addLine(to: CGPoint(x: body.x + 1, y: body.y))
        ctx.strokePath()

        var look = SpiderLook()
        look.paletteIndex = 0
        look.eyeSize = .medium
        look.pixelSize = 1
        look.legLength = 1.0
        var pose = SceneRenderer.standingPose(seed: 42, moltCount: 2, scale: s / 150, heading: .pi / 2, style: .pixel, look: look)
        pose.lookAmount = 0
        ctx.translateBy(x: body.x, y: body.y)
        SpiderRenderer.draw(pose, in: ctx, shadow: true)
        return ctx.makeImage()
    }
}
