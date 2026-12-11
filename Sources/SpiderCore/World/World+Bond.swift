import Foundation

/// The bond with the user (affection), bad days, daily habits and the Mac's battery.
extension World {

    // MARK: Affection

    public var affection: Double { save.affection ?? 0.5 }

    func bond(_ delta: Double) {
        save.affection = (affection + delta).clamped(0, 1)
        if delta > 0 { sinceInteraction = 0 }
    }

    // MARK: Bad day

    public var isWary: Bool { save.waryUntil.map { $0 > perception.date } ?? false }

    /// Frights and rough handling pile up; too many in a few minutes make it wary for an hour.
    func noteUpset() {
        upsetTimes.append(simTime)
        upsetTimes.removeAll { simTime - $0 > 600 }
        guard upsetTimes.count >= 4, !isWary else { return }
        upsetTimes.removeAll()
        save.waryUntil = perception.date.addingTimeInterval(3600)
        bond(-0.05)
        show(.annoyed, duration: 2.4, force: true)
        emit(.badDay)
    }

    /// Food from your hand makes up for it.
    func forgive() {
        guard isWary else { return }
        save.waryUntil = nil
        show(.love, duration: 2.2, force: true)
    }

    func bondReact(_ e: WorldEvent) {
        switch e {
        case .petted: bond(0.006)
        case .handFed: bond(0.03); forgive()
        case .gameEnded: bond(0.03)
        case .userReturned: bond(0.01)
        case .poked: bond(-0.008); noteUpset()
        case .dropped: bond(-0.02); noteUpset()
        case .startled: noteUpset()
        case .webDamaged: if simTime - lastUserCut < 1 { bond(-0.01); noteUpset() }
        default: break
        }
    }

    func updateBond(dt: Double) {
        sinceInteraction += dt
        // Left alone for hours of shared time, it slowly drifts away (never below 0.25).
        if sinceInteraction > 3 * 3600, affection > 0.25 { save.affection = max(0.25, affection - dt * 0.01 / 3600) }
    }

    // MARK: Habits

    /// Usual arrival and leaving hour, once there are a few days of data.
    public var usualHours: (start: Int, end: Int)? { World.usualHours(save) }

    public static func usualHours(_ save: SaveData) -> (start: Int, end: Int)? {
        guard let h = save.hourly, h.count == 24, save.calendar.count >= 3, h.reduce(0, +) > 5 * 3600 else { return nil }
        let peak = h.max() ?? 0
        let busy = (0..<24).filter { h[$0] >= peak * 0.3 }
        guard let first = busy.first, let last = busy.last, last > first else { return nil }
        return (first, last + 1)
    }

    func updateHabits(dt: Double) {
        habitTimer -= dt
        guard habitTimer <= 0 else { return }
        habitTimer = 60
        let today = DayKey.key(for: perception.date)
        var h = save.hourly ?? Array(repeating: 0, count: 24)
        if h.count != 24 { h = Array(repeating: 0, count: 24) }
        if lastHabitDay != today {
            // A new day: older habits weigh a little less.
            if lastHabitDay != nil { h = h.map { $0 * 0.9 } }
            lastHabitDay = today
        }
        if perception.userIdleSeconds < 120 { h[min(23, max(0, Int(perception.hour)))] += 60 }
        save.hourly = h
        guard let u = usualHours, game == nil, !isFocusing, !state.isCommitted else { return }
        let hour = perception.hour
        // Morning: it waits for you awake and comes to say hello.
        if save.habitGreetDay != today, hour >= Double(u.start) - 0.5, hour < Double(u.start) + 1.5, perception.userIdleSeconds < 10 {
            save.habitGreetDay = today
            if state == .sleeping { enter(.idle) }
            show(.love, duration: 2.2, force: true)
            emit(.waitedForYou)
            if save.settings.cursorInteractionEnabled, let c = perception.cursor, affection > 0.3 {
                enter(.walking)
                target = terrain.clamp(c + Vec2(0, -70))
            }
        }
        // Evening: around your usual leaving time it gets ready for bed on its own.
        if save.habitSleepDay != today, hour >= Double(u.end) - 0.5, hour < Double(u.end) + 1,
           [.idle, .resting, .walking, .exploring, .grooming].contains(state) {
            save.habitSleepDay = today
            show(.sleepy, duration: 2.4, force: true)
            enter(.sleeping)
        }
    }

    // MARK: Battery

    var batteryIsLow: Bool { (perception.battery ?? 1) < 0.15 && !perception.charging }

    func updateBattery() {
        let low = batteryIsLow
        if low && !batteryLowState {
            batteryLowState = true
            emit(.batteryLow)
            if !state.isCommitted, game == nil, state != .sleeping {
                show(.sleepy, duration: 2.4, force: true)
                enter(.sleeping)
            }
        } else if !low && batteryLowState {
            batteryLowState = false
            guard perception.charging else { return }
            emit(.batteryCharged)
            if state == .sleeping, !isFocusing { enter(.idle) }
            show(.proud, duration: 2, force: true)
        }
    }
}
