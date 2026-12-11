import Foundation

/// Dreams and nightmares while asleep, stretching on waking, checking its legs after a fall.
extension World {

    func updateSleep(dt: Double) {
        twitchTimer = max(0, twitchTimer - dt)
        guard state == .sleeping, !isFocusing || stateTime > 60 else { dreamTimer = rng.range(25, 60); return }
        dreamTimer -= dt
        guard dreamTimer <= 0, emote == nil || emote?.kind == .sleepy else { return }
        dreamTimer = rng.range(40, 90)
        let today = diaryToday
        if isWary || (today.badDay && rng.chance(0.5)) {
            emote = Emote(kind: .nightmare, duration: 3)
            twitchTimer = 0.8
            editDiary { $0.nightmares += 1 }
            return
        }
        // It dreams of the best catch of the day, or of something it caught before, or of the cursor.
        let caughtToday = today.caught.keys.sorted { $0.rarity > $1.rarity || ($0.rarity == $1.rarity && $0.rawValue < $1.rawValue) }
        let known = save.bestiary.values.filter { $0.captures > 0 }.map(\.species).sorted { $0.rawValue < $1.rawValue }
        var species: InsectSpecies? = caughtToday.first
        if species == nil || rng.chance(0.3) { species = known.isEmpty || rng.chance(0.25) ? nil : known[Int(rng.unit() * Double(known.count)) % known.count] }
        var e = Emote(kind: .dream, duration: 3.4)
        e.dream = species
        emote = e
        if let s = species { editDiary { if !$0.dreams.contains(s) { $0.dreams.append(s) } } }
    }

    /// Starts after waking up (called from `enter`).
    func beginStretch() {
        stretchTimer = 2.4
    }

    /// Front legs out, a yawn, a shake; then a quick leg wipe if the web was wet with dew.
    func stretchCommand(dt: Double) -> MotorCommand? {
        guard stretchTimer > 0 else { return nil }
        guard [.idle, .walking, .exploring, .resting, .grooming, .watchingCursor].contains(state) else { stretchTimer = 0; return nil }
        stretchTimer -= dt
        let t = 2.4 - stretchTimer
        var cmd = MotorCommand.stop
        if t < 1 {
            cmd.posture.frontRaise = 1
            cmd.posture.alert = 0.6
        } else if t < 1.7 {
            cmd.posture.crouch = 0.45
            yawn = 1
        } else {
            cmd.posture.alert = 0.3 + 0.3 * sin(simTime * 40)
        }
        if stretchTimer <= 0 {
            yawn = 0
            if (web?.dew ?? 0) > 0.3 { enter(.grooming); groomMode = .frontLegs }
        }
        return cmd
    }

    /// After being dropped it checks its legs one pair after the other.
    func afterLanding() {
        guard simTime - lastDropTime < 12, [.idle, .walking, .exploring].contains(state) else { return }
        lastDropTime = -100
        enter(.grooming)
        groomMode = .rearLegs
        seqDuration = 3
    }
}
