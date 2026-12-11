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
        let inset = s * 0.1
        let rect = CGRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
        let path = CGPath(roundedRect: rect, cornerWidth: rect.width * 0.225, cornerHeight: rect.width * 0.225, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.012), blur: s * 0.03, color: CGColor(gray: 0, alpha: 0.35))
        ctx.addPath(path)
        ctx.setFillColor(CGColor(srgbRed: 0.13, green: 0.14, blue: 0.13, alpha: 1))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                           colors: [CGColor(srgbRed: 0.30, green: 0.31, blue: 0.28, alpha: 1), CGColor(srgbRed: 0.09, green: 0.10, blue: 0.09, alpha: 1)] as CFArray,
                           locations: [0, 1])!
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: s * 0.42, y: s * 0.62), startRadius: 0,
                               endCenter: CGPoint(x: s * 0.5, y: s * 0.5), endRadius: s * 0.62, options: [.drawsAfterEndLocation])
        // A few web threads in the corner.
        ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.28))
        ctx.setLineWidth(max(0.5, s * 0.004))
        let hub = CGPoint(x: rect.maxX, y: rect.maxY)
        for k in 0..<6 {
            let a = Double.pi + Double(k) * (.pi / 2) / 5
            ctx.move(to: hub)
            ctx.addLine(to: CGPoint(x: hub.x + cos(a) * s * 0.55, y: hub.y + sin(a) * s * 0.55))
        }
        for r in stride(from: 0.12, through: 0.5, by: 0.08) {
            ctx.addArc(center: hub, radius: s * r, startAngle: .pi, endAngle: .pi * 1.5, clockwise: false)
            ctx.move(to: CGPoint(x: hub.x - s * (r + 0.08), y: hub.y))
        }
        ctx.strokePath()
        // The spider itself.
        let pose = SceneRenderer.standingPose(seed: 42, moltCount: 4, scale: s / 125, heading: .pi / 2 + 0.35)
        ctx.translateBy(x: s * 0.5, y: s * 0.47)
        SpiderRenderer.draw(pose, in: ctx, shadow: true)
        ctx.restoreGState()
        return ctx.makeImage()
    }
}
