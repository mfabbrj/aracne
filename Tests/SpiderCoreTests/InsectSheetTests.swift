import CoreGraphics
import Foundation
import Testing
@testable import SpiderCore
@testable import SpiderRender

@Suite("Insect sheet")
struct InsectSheetTests {
    /// Every species flying, landed, as a bestiary silhouette and at four stages of a meal.
    @Test func allSpeciesAndMealStages() throws {
        let species = InsectSpecies.allCases
        let cell = 90, cols = 7
        let ctx = try #require(SceneRenderer.makeContext(width: cell * cols, height: cell * species.count))
        ctx.setFillColor(CGColor(gray: 0.93, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cell * cols, height: cell * species.count))
        for (r, s) in species.enumerated() {
            let y = Double((species.count - 1 - r) * cell + cell / 2)
            let scale = 60 / (s.size * 2.2)
            func at(_ c: Int) -> Vec2 { Vec2(Double(c * cell + cell / 2), y) }
            InsectRenderer.draw(species: s, at: at(0), heading: .pi / 2, wingPhase: 0.8, glow: 1, struggle: 0, phase: .flying,
                                in: ctx, silhouette: false, scale: scale)
            InsectRenderer.draw(species: s, at: at(1), heading: .pi / 2, wingPhase: 0.8, glow: 0, struggle: 0, phase: .landed(remaining: 1),
                                in: ctx, silhouette: false, scale: scale)
            InsectRenderer.draw(species: s, at: at(2), heading: .pi / 2, wingPhase: 0.8, glow: 0, struggle: 0, phase: .landed(remaining: 1),
                                in: ctx, silhouette: true, scale: scale)
            for (k, e) in [0.0, 0.3, 0.6, 0.9].enumerated() {
                InsectRenderer.draw(species: s, at: at(3 + k), heading: .pi / 2, wingPhase: 0, glow: 0, struggle: 0, phase: .wrapped,
                                    wrap: k == 0 ? 0.35 : 1, eaten: e, in: ctx, silhouette: false, scale: scale)
            }
        }
        let img = try #require(ctx.makeImage())
        RenderTests.writePNG(img, "insects.png")
        #expect(img.height == cell * species.count)
    }
}

extension InsectSheetTests {
    /// Every emote, smooth and pixelated, plus the angry face.
    @Test func emotesAndAngryFace() throws {
        let kinds = EmoteKind.allCases
        let cell = 80
        let ctx = try #require(SceneRenderer.makeContext(width: cell * kinds.count, height: cell * 3))
        ctx.setFillColor(CGColor(gray: 0.85, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cell * kinds.count, height: cell * 3))
        for (i, k) in kinds.enumerated() {
            let e = Emote(kind: k, age: 0.6, duration: 2)
            EmoteRenderer.draw(e, at: Vec2(Double(i * cell + cell / 2), Double(cell * 2 + cell / 2)), size: 22, pixel: 0, in: ctx)
            EmoteRenderer.draw(e, at: Vec2(Double(i * cell + cell / 2), Double(cell + cell / 2)), size: 22, pixel: 2, in: ctx)
        }
        for (i, style) in [SpiderStyle.pixel, .cute].enumerated() {
            var pose = SceneRenderer.standingPose(seed: 0, moltCount: 1, scale: 1.3, heading: .pi / 2, style: style)
            pose.expression = .angry
            ctx.saveGState()
            ctx.translateBy(x: CGFloat(i * cell * 2 + cell), y: CGFloat(cell / 2) - 4)
            SpiderRenderer.draw(pose, in: ctx, shadow: false)
            ctx.restoreGState()
        }
        RenderTests.writePNG(try #require(ctx.makeImage()), "emotes.png")
    }
}
