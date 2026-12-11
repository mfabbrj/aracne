import Foundation

/// Fills today's diary page from the world events.
extension World {

    public var diaryToday: DiaryDay { save.diary?[DayKey.key(for: perception.date)] ?? DiaryDay() }

    func editDiary(_ f: (inout DiaryDay) -> Void) {
        let key = DayKey.key(for: perception.date)
        var days = save.diary ?? [:]
        var d = days[key] ?? DiaryDay()
        d.activeSeconds += diaryActive
        diaryActive = 0
        f(&d)
        days[key] = d
        if days.count > Diary.keptDays {
            for k in days.keys.sorted().prefix(days.count - Diary.keptDays) { days[k] = nil }
        }
        save.diary = days
    }

    func updateDiary(dt: Double) {
        diaryActive += dt
        diaryTimer -= dt
        if diaryTimer <= 0 {
            diaryTimer = 60
            editDiary { _ in }
        }
    }

    func recordDiary(_ e: WorldEvent) {
        switch e {
        case .insectEaten(let s): editDiary { $0.caught[s, default: 0] += 1 }
        case .newSpecies(let s): editDiary { if !$0.newSpecies.contains(s) { $0.newSpecies.append(s) } }
        case .petted: editDiary { $0.petted += 1 }
        case .poked: editDiary { $0.poked += 1 }
        case .dropped: editDiary { $0.dropped += 1 }
        case .webCompleted:
            let spot = web.flatMap { w in terrain.region(containing: w.hub).map { Diary.spot(w.hub, in: $0) } }
            editDiary { $0.websBuilt += 1; if let spot { $0.webSpot = spot } }
        case .webDamaged:
            guard simTime - lastTornDiary > 20 else { return }
            lastTornDiary = simTime
            editDiary { $0.websTorn += 1 }
        case .gameEnded(_, let score, _): editDiary { $0.games += 1; $0.bestGame = max($0.bestGame, score) }
        case .moltCompleted: editDiary { $0.molts += 1 }
        case .levelUp(let n): editDiary { $0.levels.append(n) }
        case .friendVisited(let s): editDiary { $0.visitors.append(s) }
        case .eggSacLaid: editDiary { $0.eggsLaid = true }
        case .eggsHatched(let n): editDiary { $0.hatched += n }
        case .breakReminder: editDiary { $0.breaks += 1 }
        case .hungerChanged(let l) where l == 2: editDiary { $0.hungry = true }
        case .userReturned: editDiary { $0.greetings += 1 }
        case .preyStored: editDiary { $0.stored += 1 }
        case .webCleaned: editDiary { $0.cleaned += 1 }
        case .courtship(let n): editDiary { $0.dances.append(n) }
        case .badDay: editDiary { $0.badDay = true }
        case .batteryLow: editDiary { $0.batteryNap = true }
        case .trophyHung(let s): editDiary { $0.trophies.append(s) }
        case .waitedForYou: editDiary { $0.waited = true }
        default: break
        }
    }
}
