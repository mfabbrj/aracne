import Foundation
import Testing
@testable import SpiderCore
@testable import SpiderRender

@Suite("Redraw skipping")
struct RedrawKeyTests {

    @Test func stillSpiderKeepsItsKeyAndMovingOneChangesIt() {
        let w = TestSupport.world(seed: 4) { s in s.settings.insectsEnabled = false }
        var p = w.pose
        let k = p.drawKey()
        p.breathing += 0.01
        #expect(p.drawKey() == k)
        p.position.x += 3
        #expect(p.drawKey() != k)
        var q = w.pose
        q.blink = 1
        #expect(q.drawKey() != k)
    }
}
