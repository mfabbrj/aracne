import CoreGraphics
import Foundation
import Testing
@testable import SpiderCore
@testable import SpiderRender

@Suite("Stylised spider")
struct StyleTests {
    static let expressions: [SpiderExpression] = [.neutral, .happy, .scared, .sleepy, .focused]

    static func sheet(_ name: String, rows: Int, pose: (Int, SpiderExpression) -> SpiderPose) throws -> CGImage {
        let cell = 220
        let ctx = try #require(SceneRenderer.makeContext(width: cell * expressions.count, height: cell * rows))
        ctx.setFillColor(CGColor(gray: 0.93, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cell * expressions.count, height: cell * rows))
        for r in 0..<rows {
            for (c, e) in expressions.enumerated() {
                var p = pose(r, e)
                p.expression = e
                p.lookAngle = 0.6
                p.lookAmount = 1
                ctx.saveGState()
                ctx.translateBy(x: CGFloat(c * cell + cell / 2) - p.position.x, y: CGFloat(r * cell + cell / 2 - 10) - p.position.y)
                SpiderRenderer.draw(p, in: ctx, shadow: true)
                ctx.restoreGState()
            }
        }
        let img = try #require(ctx.makeImage())
        RenderTests.writePNG(img, name)
        return img
    }

    /// Every palette (rows) × every expression (columns), in the default pixel style.
    @Test func pixelSheetRendersAllPalettesAndExpressions() throws {
        let rows = SpiderPalettes.count
        let img = try Self.sheet("pixel-sheet.png", rows: rows) { r, _ in
            SceneRenderer.standingPose(seed: UInt64(r), moltCount: r, scale: 1.6, heading: .pi / 2)
        }
        #expect(img.width == 220 * Self.expressions.count)
    }

    /// Customisation options in the smooth style: one row per pattern, varying eyes and shape.
    @Test func lookOptionsSheet() throws {
        let patterns = SpiderPattern.allCases
        _ = try Self.sheet("look-sheet.png", rows: patterns.count) { r, e in
            var look = SpiderLook()
            look.paletteIndex = r
            look.pattern = patterns[r]
            look.eyeSize = EyeSize.allCases[r % 3]
            look.blush = r % 2 == 1
            look.outline = r != 0
            look.chubbiness = 0.9 + Double(r) * 0.075
            return SceneRenderer.standingPose(seed: 0, moltCount: 2, scale: 1.6, heading: .pi / 2, style: .cute, look: look)
        }
    }

    @Test func pixelOutputIsGridAligned() throws {
        var look = SpiderLook()
        look.pixelSize = 4
        var pose = SceneRenderer.standingPose(seed: 3, moltCount: 1, scale: 1.4, heading: 0.7, style: .pixel, look: look)
        pose.position = Vec2(129.3, 121.7)   // off-grid on purpose
        let size = 256
        let ctx = try #require(SceneRenderer.makeContext(width: size, height: size))
        SpiderRenderer.draw(pose, in: ctx, shadow: true)
        let data = try #require(ctx.data).bindMemory(to: UInt32.self, capacity: size * ctx.bytesPerRow / 4)
        let row = ctx.bytesPerRow / 4
        var opaque = 0, mismatched = 0
        for by in stride(from: 0, to: size, by: 4) {
            for bx in stride(from: 0, to: size, by: 4) {
                let ref = data[by * row + bx]
                if ref >> 24 == 0xFF { opaque += 1 }
                for y in by..<(by + 4) { for x in bx..<(bx + 4) where data[y * row + x] != ref { mismatched += 1 } }
            }
        }
        #expect(opaque > 100)
        #expect(mismatched == 0)
    }

    @Test func stylisedHitTestCoversBodyNotGaps() {
        for style in [SpiderStyle.pixel, .cute] {
            let pose = SceneRenderer.standingPose(seed: 1, moltCount: 0, scale: 1.2, heading: 0, style: style)
            #expect(SpiderRenderer.hitTest(pose, point: pose.position))
            #expect(SpiderRenderer.hitTest(pose, point: pose.position + Vec2(-18, 0) * 1.2))
            #expect(!SpiderRenderer.hitTest(pose, point: pose.position + Vec2(80, 80)))
        }
    }

    @Test func worldPoseCarriesStyleLookAndExpression() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 1)
        #expect(w.pose.style == .pixel)
        #expect(w.pose.look == SpiderLook())
        w.enter(.sleeping)
        #expect(w.pose.expression == .sleepy)
        var s = w.settings
        s.spiderStyle = .realistic
        s.look.pattern = .heart
        w.apply(settings: s)
        #expect(w.pose.style == .realistic)
        #expect(w.pose.look.pattern == .heart)
    }

    @Test func legLengthScalesTheRig() {
        let w = TestSupport.world()
        TestSupport.run(w, seconds: 0.5)
        func reach() -> Double { w.pose.legs.map { $0.foot.p.distance(to: w.pose.position) }.max() ?? 0 }
        var s = w.settings
        s.look.legLength = 0.75
        w.apply(settings: s)
        TestSupport.run(w, seconds: 0.1)
        let short = reach()
        s.look.legLength = 1.1
        w.apply(settings: s)
        TestSupport.run(w, seconds: 0.1)
        #expect(reach() > short * 1.2)
        #expect(w.pose.legs.allSatisfy { TestSupport.isFinite($0.foot.p) })
    }

    @Test func lookDecodingIsTolerantAndClamped() throws {
        let json = #"{"pattern":"zigzag","eyeSize":"large","legLength":9,"chubbiness":0.1,"pixelSize":12,"blush":true}"#
        let look = try JSONDecoder().decode(SpiderLook.self, from: Data(json.utf8))
        #expect(look.pattern == SpiderLook().pattern)
        #expect(look.eyeSize == .large)
        #expect(look.legLength == 1.1)
        #expect(look.chubbiness == 0.9)
        #expect(look.pixelSize == SpiderLook().pixelSize)   // pre-v2 save: new smaller default
        let v2 = try JSONDecoder().decode(SpiderLook.self, from: Data(#"{"v":2,"pixelSize":12}"#.utf8))
        #expect(v2.pixelSize == 3)
        #expect(look.blush)
        // Older saves without these keys get the defaults.
        let s = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        #expect(s.spiderStyle == .pixel)
        #expect(s.look == SpiderLook())
        #expect(s.launchAtLogin && !s.loginItemOffered)
        // Saves from before the login-item default turn it on once; a later choice is kept.
        let old = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"launchAtLogin":false}"#.utf8))
        #expect(old.launchAtLogin)
        let chosen = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"launchAtLogin":false,"loginItemOffered":true}"#.utf8))
        #expect(!chosen.launchAtLogin)
    }

    @Test func closeUpPortraits() throws {
        for style in [SpiderStyle.pixel, .cute] {
            var pose = SceneRenderer.standingPose(seed: 0, moltCount: 3, scale: 1.6, style: style)
            pose.lookAngle = 0.5; pose.lookAmount = 1
            let img = try #require(SceneRenderer.image(of: pose, pixelSize: 512))
            RenderTests.writePNG(img, "\(style.rawValue)-portrait.png")
        }
    }
}

extension StyleTests {
    /// Showcase strips used in the README.
    @Test func showcaseStrips() throws {
        func strip(_ name: String, _ poses: [SpiderPose]) throws {
            let cell = 300
            let ctx = try #require(SceneRenderer.makeContext(width: cell * poses.count, height: cell))
            ctx.setFillColor(CGColor(srgbRed: 0.97, green: 0.93, blue: 0.85, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: cell * poses.count, height: cell))
            for (i, p) in poses.enumerated() {
                ctx.saveGState()
                ctx.translateBy(x: CGFloat(i * cell + cell / 2) - p.position.x, y: CGFloat(cell / 2 - 8) - p.position.y)
                SpiderRenderer.draw(p, in: ctx, shadow: true)
                ctx.restoreGState()
            }
            let img = try #require(ctx.makeImage())
            RenderTests.writePNG(img, name)
            #expect(img.width == cell * poses.count)
        }
        try strip("styles.png", [SpiderStyle.pixel, .cute, .realistic].map {
            SceneRenderer.standingPose(seed: 0, moltCount: 3, scale: 2.0, style: $0)
        })
        // All catchable species in one row.
        let species = InsectSpecies.allCases
        let ic = 76
        let ictx = try #require(SceneRenderer.makeContext(width: ic * species.count, height: ic))
        ictx.setFillColor(CGColor(srgbRed: 0.97, green: 0.93, blue: 0.85, alpha: 1))
        ictx.fill(CGRect(x: 0, y: 0, width: ic * species.count, height: ic))
        for (i, sp) in species.enumerated() {
            InsectRenderer.draw(species: sp, at: Vec2(Double(i * ic + ic / 2), Double(ic / 2)), heading: .pi / 2, wingPhase: 0.8,
                                glow: sp == .firefly ? 0.6 : 0, struggle: 0, phase: .landed(remaining: 1),
                                in: ictx, silhouette: false, scale: 52 / (sp.size * 2.2))
        }
        RenderTests.writePNG(try #require(ictx.makeImage()), "insects-strip.png")
        // Emotions above a spider.
        let kinds: [EmoteKind] = [.love, .angry, .scared, .alert, .curious, .yum, .sleepy]
        let ec = 130
        let ectx = try #require(SceneRenderer.makeContext(width: ec * kinds.count, height: 160))
        ectx.setFillColor(CGColor(srgbRed: 0.97, green: 0.93, blue: 0.85, alpha: 1))
        ectx.fill(CGRect(x: 0, y: 0, width: ec * kinds.count, height: 160))
        for (i, k) in kinds.enumerated() {
            var pose = SceneRenderer.standingPose(seed: 0, moltCount: 2, scale: 1.2, style: .pixel)
            pose.expression = k == .angry ? .angry : (k == .scared ? .scared : (k == .love || k == .yum ? .happy : (k == .sleepy ? .sleepy : .neutral)))
            let c = Vec2(Double(i * ec + ec / 2), 62)
            ectx.saveGState()
            ectx.translateBy(x: c.x - pose.position.x, y: c.y - pose.position.y)
            SpiderRenderer.draw(pose, in: ectx, shadow: true)
            ectx.restoreGState()
            EmoteRenderer.draw(Emote(kind: k, age: 0.7, duration: 2), at: c + Vec2(0, 38 * 1.2 + 22), size: 17, pixel: 1, in: ectx)
        }
        RenderTests.writePNG(try #require(ectx.makeImage()), "emotions.png")
        let variants: [(Int, SpiderPattern, EyeSize, Bool)] = [(1, .spots, .small, false), (3, .stripes, .medium, false),
                                                                (4, .heart, .large, true), (5, .chevrons, .medium, false),
                                                                (8, .none, .small, false)]
        try strip("looks.png", variants.map { v in
            var look = SpiderLook()
            look.paletteIndex = v.0; look.pattern = v.1; look.eyeSize = v.2; look.blush = v.3
            return SceneRenderer.standingPose(seed: 0, moltCount: 2, scale: 2.0, style: .pixel, look: look)
        })
    }
}

import AppKit
@testable import AracneKit

extension StyleTests {
    @Test func menuBarGlyph() throws {
        let k = 8
        let ctx = try #require(SceneRenderer.makeContext(width: 18 * k * 2, height: 18 * k))
        ctx.setFillColor(CGColor(gray: 0.92, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 18 * k, height: 18 * k))
        ctx.setFillColor(CGColor(gray: 0.15, alpha: 1)); ctx.fill(CGRect(x: 18 * k, y: 0, width: 18 * k, height: 18 * k))
        ctx.scaleBy(x: CGFloat(k), y: CGFloat(k))
        StatusBarController.drawGlyph(ctx)
        // Dark menu bar: the template is tinted white by the system.
        ctx.translateBy(x: 18, y: 0)
        ctx.setBlendMode(.normal)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        StatusBarController.drawGlyph(ctx)
        ctx.setBlendMode(.sourceIn)
        ctx.setFillColor(CGColor(gray: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: 18, height: 18))
        ctx.endTransparencyLayer()
        RenderTests.writePNG(try #require(ctx.makeImage()), "menubar.png")
        let small = try #require(SceneRenderer.makeContext(width: 36, height: 36))
        small.scaleBy(x: 2, y: 2)
        StatusBarController.drawGlyph(small)
        RenderTests.writePNG(try #require(small.makeImage()), "menubar-2x.png")
    }
}
