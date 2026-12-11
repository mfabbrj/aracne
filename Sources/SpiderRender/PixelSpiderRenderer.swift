import CoreGraphics
import Foundation
import SpiderCore

/// Pixel style: the stylised spider rasterised without antialiasing on a coarse grid
/// anchored to desktop coordinates, with a 1-pixel silhouette outline, then scaled up
/// with nearest-neighbour sampling.
enum PixelSpiderRenderer {
    static func draw(_ pose: SpiderPose, in ctx: CGContext, shadow: Bool) {
        let px = max(0.5, pose.look.pixelSize)
        let box = bounds(pose, shadow: shadow)
        // Snap to the world grid so pixels don't shimmer while the spider moves.
        let x0 = (box.minX / px).rounded(.down), y0 = (box.minY / px).rounded(.down)
        let w = Int((box.maxX / px).rounded(.up) - x0) + 2
        let h = Int((box.maxY / px).rounded(.up) - y0) + 2
        guard w > 2, h > 2, w < 2048, h < 2048,
              let bmp = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        bmp.setShouldAntialias(false)
        bmp.setAllowsAntialiasing(false)
        bmp.scaleBy(x: 1 / px, y: 1 / px)
        bmp.translateBy(x: -(x0 - 1) * px, y: -(y0 - 1) * px)

        CuteSpiderRenderer.draw(pose, in: bmp, shadow: shadow)
        if pose.look.outline {
            let pal = CuteSpiderRenderer.Palette.make(seed: pose.appearanceSeed, look: pose.look, teneral: pose.teneral,
                                                       premolt: pose.premolt, exuvia: pose.isExuvia)
            outlineSilhouette(bmp, width: w, height: h, color: pal.outline)
        }
        guard let image = bmp.makeImage() else { return }
        ctx.saveGState()
        ctx.interpolationQuality = .none
        ctx.draw(image, in: CGRect(x: (x0 - 1) * px, y: (y0 - 1) * px, width: Double(w) * px, height: Double(h) * px))
        ctx.restoreGState()
    }

    /// World-space box containing body, legs and shadow.
    static func bounds(_ pose: SpiderPose, shadow: Bool) -> CGRect {
        let s = pose.scale
        let lift = 1 + pose.elevation * 0.1
        let r = 34 * s * CuteSpiderRenderer.bodyK(pose.look) * lift
        let off = SpiderRenderer.shadowDir * ((pose.hipHeight + pose.elevation * 40 * s) * 0.6)
        var minP = pose.position - Vec2(r, r), maxP = pose.position + Vec2(r, r)
        func add(_ p: Vec2, _ pad: Double) {
            minP = Vec2(min(minP.x, p.x - pad), min(minP.y, p.y - pad))
            maxP = Vec2(max(maxP.x, p.x + pad), max(maxP.y, p.y + pad))
        }
        if shadow { add(pose.position + off, r) }
        for leg in pose.legs {
            for j in [leg.hip, leg.knee, leg.foot] {
                // Lift scales around the body centre.
                let p = pose.position + (j.p - pose.position) * lift
                add(p, 5 * s)
                if shadow { add(p + SpiderRenderer.shadowDir * (j.h * 0.6 + pose.elevation * 30 * s), 5 * s) }
            }
        }
        return CGRect(x: minP.x, y: minP.y, width: maxP.x - minP.x, height: maxP.y - minP.y)
    }

    /// Paints `color` on every see-through pixel touching a solid one (4-neighbourhood).
    static func outlineSilhouette(_ bmp: CGContext, width w: Int, height h: Int, color: RGBA) {
        guard let data = bmp.data else { return }
        let buf = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
        let solid = 100
        var mask = [Bool](repeating: false, count: w * h)
        for i in 0..<(w * h) where Int(buf[i * 4 + 3]) > solid { mask[i] = true }
        let a = color.a
        let c = (UInt8(color.r * a * 255), UInt8(color.g * a * 255), UInt8(color.b * a * 255), UInt8(a * 255))
        for y in 0..<h {
            for x in 0..<w where !mask[y * w + x] {
                let edge = (x > 0 && mask[y * w + x - 1]) || (x < w - 1 && mask[y * w + x + 1]) ||
                    (y > 0 && mask[(y - 1) * w + x]) || (y < h - 1 && mask[(y + 1) * w + x])
                guard edge else { continue }
                let i = (y * w + x) * 4
                buf[i] = c.0; buf[i + 1] = c.1; buf[i + 2] = c.2; buf[i + 3] = c.3
            }
        }
    }

    /// Draws `content` (world coordinates) on a coarse grid of `px` points inside `box`.
    static func rasterize(box: CGRect, px: Double, into ctx: CGContext, content: (CGContext) -> Void) {
        let x0 = (box.minX / px).rounded(.down), y0 = (box.minY / px).rounded(.down)
        let w = Int((box.maxX / px).rounded(.up) - x0) + 2
        let h = Int((box.maxY / px).rounded(.up) - y0) + 2
        guard w > 2, h > 2, w < 2048, h < 2048,
              let bmp = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        bmp.setShouldAntialias(false)
        bmp.setAllowsAntialiasing(false)
        bmp.scaleBy(x: 1 / px, y: 1 / px)
        bmp.translateBy(x: -(x0 - 1) * px, y: -(y0 - 1) * px)
        content(bmp)
        guard let image = bmp.makeImage() else { return }
        ctx.saveGState()
        ctx.interpolationQuality = .none
        ctx.draw(image, in: CGRect(x: (x0 - 1) * px, y: (y0 - 1) * px, width: Double(w) * px, height: Double(h) * px))
        ctx.restoreGState()
    }
}
