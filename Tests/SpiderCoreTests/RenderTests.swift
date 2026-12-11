import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import SpiderCore
@testable import SpiderRender

@Suite("Rendering")
struct RenderTests {
    static func alphaAt(_ img: CGImage, _ x: Int, _ y: Int) -> UInt8 {
        guard let data = img.dataProvider?.data, let ptr = CFDataGetBytePtr(data) else { return 0 }
        let bpr = img.bytesPerRow
        return ptr[y * bpr + x * 4 + 3]
    }

    static func writePNG(_ img: CGImage, _ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["ARACNE_RENDER_DIR"] else { return }
        let url = URL(fileURLWithPath: dir).appendingPathComponent(name)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, img, nil)
        CGImageDestinationFinalize(dest)
    }

    @Test func portraitHasOpaqueBodyAndTransparentCorners() throws {
        let pose = SceneRenderer.standingPose(seed: 42, moltCount: 3, scale: 1.4)
        let img = try #require(SceneRenderer.image(of: pose, pixelSize: 512))
        Self.writePNG(img, "portrait.png")
        #expect(Self.alphaAt(img, 0, 0) == 0)
        #expect(Self.alphaAt(img, 511, 511) == 0)
        var opaque = 0
        for y in stride(from: 0, to: 512, by: 4) { for x in stride(from: 0, to: 512, by: 4) where Self.alphaAt(img, x, y) > 200 { opaque += 1 } }
        #expect(opaque > 300)
    }
}
