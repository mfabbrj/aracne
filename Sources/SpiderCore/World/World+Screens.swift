import Foundation

extension Terrain {
    /// Where to leave display `a` and land on display `b` when they touch (or nearly: menu bar, Dock,
    /// bezel gaps up to `gap`). nil when they share no usable border.
    public static func crossing(from a: Rect, to b: Rect, near p: Vec2, gap: Double = 60) -> (exit: Vec2, entry: Vec2)? {
        let m = 24.0, inset = 6.0
        func span(_ lo: Double, _ hi: Double, _ v: Double) -> Double? { hi - lo > 2 * m ? v.clamped(lo + m, hi - m) : nil }
        if abs(b.minX - a.maxX) < gap, let y = span(max(a.minY, b.minY), min(a.maxY, b.maxY), p.y) {
            return (Vec2(a.maxX - inset, y), Vec2(b.minX + inset, y))
        }
        if abs(a.minX - b.maxX) < gap, let y = span(max(a.minY, b.minY), min(a.maxY, b.maxY), p.y) {
            return (Vec2(a.minX + inset, y), Vec2(b.maxX - inset, y))
        }
        if abs(b.minY - a.maxY) < gap, let x = span(max(a.minX, b.minX), min(a.maxX, b.maxX), p.x) {
            return (Vec2(x, a.maxY - inset), Vec2(x, b.minY + inset))
        }
        if abs(a.minY - b.maxY) < gap, let x = span(max(a.minX, b.minX), min(a.maxX, b.maxX), p.x) {
            return (Vec2(x, a.minY + inset), Vec2(x, b.maxY - inset))
        }
        return nil
    }
}

/// Several displays: walking from one to another goes through the border they share and hops
/// over the seam; the spider drifts over to the display the user is working on.
extension World {

    func routed(_ cmd: MotorCommand) -> MotorCommand {
        guard terrain.regions.count > 1, let t = cmd.moveTarget, body.isGrounded,
              let a = terrain.region(containing: body.position), let b = terrain.region(containing: t), a != b,
              let (exit, entry) = Terrain.crossing(from: a, to: b, near: t) else { return cmd }
        if body.position.distance(to: exit) < 16 * max(body.scale, 0.8) {
            body.beginJump(to: entry, terrain: terrain)
            return cmd
        }
        var c = cmd
        c.moveTarget = exit
        c.arriveRadius = 2
        return c
    }

    func updateScreens(dt: Double) {
        guard terrain.regions.count > 1, save.settings.sensesWindows, let w = perception.activeWindow,
              game == nil, !isFocusing, layingSpot == nil, breakPhase == 0, visitor == nil,
              let there = terrain.region(containing: w.center) ?? terrain.region(containing: Vec2(w.center.x, w.maxY - 10)) else {
            screenAway = 0
            return
        }
        let here = terrain.region(containing: body.position)
        screenAway = here != there && perception.userIdleSeconds < 30 ? screenAway + dt : 0
        guard screenAway > 150, [.idle, .resting, .walking, .exploring, .grooming].contains(state) else { return }
        screenAway = -300
        var dest = there.insetBy(80).clamp(Vec2(w.center.x, w.maxY + 40))
        if !terrain.contains(dest) { dest = terrain.clamp(there.center) }
        enter(.exploring)
        target = dest
    }
}
