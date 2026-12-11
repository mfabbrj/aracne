import Foundation

/// Visible hunger, and keeping the user company: sitting by the window in use,
/// dozing off when the user is away and greeting them on return.
extension World {

    // MARK: Hunger

    /// 0 fed, 1 hungry, 2 starving.
    public var hungerLevel: Int { World.hungerLevel(save.spider.hunger) }

    public static func hungerLevel(_ h: Double) -> Int { h >= 0.85 ? 2 : h >= 0.6 ? 1 : 0 }

    /// Movement slows down when it has not eaten for a long time.
    var hungerSpeedFactor: Double { [1, 0.88, 0.7][hungerLevel] }

    func updateCare(dt: Double) {
        let level = hungerLevel
        if level != lastHungerLevel {
            // Report rises immediately, recovery only once it is properly fed.
            if level > lastHungerLevel || level == 0 {
                lastHungerLevel = level
                emit(.hungerChanged(level))
                if level > 0 { show(.hungry, duration: 2.6) }
            }
        }
        if level > 0, game == nil, !isFocusing, emote == nil,
           [.idle, .resting, .walking, .exploring, .watchingCursor, .grooming].contains(state) {
            hungerEmoteTimer -= dt
            if hungerEmoteTimer <= 0 {
                hungerEmoteTimer = level == 2 ? rng.range(12, 20) : rng.range(28, 45)
                show(.hungry, duration: 2.6)
            }
        }
        updateCompany(dt: dt)
    }

    // MARK: Company

    private func updateCompany(dt: Double) {
        let idle = perception.userIdleSeconds
        // Away for a while: it dozes off where it is.
        if idle > 300, !dozedForAway, game == nil, !isFocusing,
           !state.isCommitted, ![.held, .falling, .sleeping, .buildingWeb].contains(state) {
            dozedForAway = true
            companionSpot = nil
            enter(.sleeping)
        }
        // Back at the computer: it wakes up and comes to say hello.
        if dozedForAway && idle < 3 {
            dozedForAway = false
            guard !isFocusing else { return }
            if state == .sleeping { enter(.idle) }
            show(.alert, duration: 1.2, force: true)
            greetPending = 1.3
            emit(.userReturned)
        }
        if greetPending > 0 {
            greetPending -= dt
            if greetPending <= 0 {
                show(.love, duration: 2, force: true)
                if save.settings.cursorInteractionEnabled, let c = perception.cursor, !state.isCommitted {
                    enter(.walking)
                    target = terrain.clamp(c + Vec2(0, -70))
                }
            }
        }

        // While the user works, now and then it goes to sit on the top edge of their window.
        companionTimer -= dt
        guard companionTimer <= 0 else { return }
        companionTimer = rng.range(120, 300)
        guard save.settings.sensesWindows, idle < 30, game == nil, !isFocusing, hungerLevel < 2,
              let w = perception.activeWindow, w.width > 200,
              [.idle, .resting, .walking, .exploring, .grooming].contains(state), rng.chance(0.6) else { return }
        let spot = Vec2(rng.range(w.minX + 60, w.maxX - 60), w.maxY + 3)
        guard terrain.contains(spot), terrain.edgeDistance(spot) > 20 else { return }
        companionSpot = spot
        enter(.resting)
    }
}
