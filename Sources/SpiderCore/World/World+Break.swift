import Foundation

/// Break reminder: after a long stretch of work the spider lowers itself on a thread in front
/// of the window in use. It climbs back up once the user takes the pause (or after a while).
extension World {

    func updateBreak(dt: Double) {
        guard save.settings.breakReminder, save.settings.sensesIdle else { workStreak = 0; return }
        let idle = perception.userIdleSeconds
        if idle > 300 { workStreak = 0; breakSnooze = 0 } else if idle < 60 { workStreak += dt }
        breakSnooze = max(0, breakSnooze - dt)

        switch breakPhase {
        case 0:
            let due = Double(max(save.settings.breakMinutes, 10)) * 60
            guard workStreak >= due, breakSnooze <= 0, game == nil, !isFocusing, layingSpot == nil,
                  !state.isCommitted, state != .buildingWeb else { return }
            startBreakReminder()
        case 1:
            breakTimer += dt
            if [.held, .falling, .startled].contains(state) { breakPhase = 0; breakSnooze = 600 }
        default:
            // Dangling: the user stepping away ends it early, and so does a click.
            if state != .hanging {
                breakPhase = 0
                breakSnooze = 600
            } else if idle > 15 && seqPhase < 2 {
                seqPhase = 2
                seqTimer = 0
                show(.love, duration: 1.6, force: true)
            }
            breakTimer += dt
            if emote == nil && seqPhase == 1 && Int(breakTimer) % 9 == 0 { show(.coffee, duration: 2.4) }
        }
    }

    func startBreakReminder() {
        let w = save.settings.sensesWindows ? perception.activeWindow : nil
        let r = w.flatMap { terrain.region(containing: Vec2($0.center.x, min($0.maxY, terrain.bounds.maxY) - 5)) }
            ?? terrain.region(containing: body.position) ?? terrain.regions[0]
        let x = (w?.center.x ?? body.position.x).clamped(r.minX + 60, r.maxX - 60)
        breakTarget = Vec2(x, r.maxY - 24)
        breakPhase = 1
        breakTimer = 0
        enter(.walking)
        emit(.breakReminder)
    }

    /// Walks to the top edge above the window, then lets itself down.
    func breakCommand(dt: Double) -> MotorCommand? {
        guard breakPhase == 1, let t = breakTarget else { return nil }
        if body.position.distance(to: t) < 14 * max(body.scale, 0.8) || breakTimer > 35 {
            if breakTimer > 35 { body.teleport(to: t, heading: -.pi / 2) }
            let r = terrain.region(containing: t) ?? terrain.regions[0]
            let anchor = Vec2(t.x, r.maxY - 1)
            enter(.hanging)
            body.beginHanging(anchor: anchor)
            let w = perception.activeWindow
            let bottom = w.map { max($0.center.y, r.minY + 120) } ?? r.center.y
            hangLength = (anchor.y - bottom).clamped(120, r.height - 100)
            seqDuration = 30
            seqPhase = 0
            seqTimer = 0
            breakPhase = 2
            breakTimer = 0
            workStreak = 0
            show(.coffee, duration: 2.6, force: true)
            return .stop
        }
        return MotorCommand(moveTarget: t, speed: config.runSpeed * 0.8)
    }
}
