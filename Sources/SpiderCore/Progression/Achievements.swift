import Foundation

/// A milestone shown in the Den; some unlock a colour palette.
public struct Achievement: Identifiable, Sendable {
    public let id: String
    public let titleIT, titleEN, detailIT, detailEN: String
    public let target: Int
    /// Palette index unlocked by this achievement.
    public let rewardPalette: Int?
    let value: @Sendable (SaveData) -> Int

    public var title: String { tr(titleIT, titleEN) }
    public var detail: String { tr(detailIT, detailEN) }
    public func progress(_ s: SaveData) -> Int { min(value(s), target) }
}

public enum Achievements {
    /// Palettes 0..<basePalettes are always available; the others are rewards.
    public static let basePalettes = 9

    public static let all: [Achievement] = [
        a("firstMeal", "Primo pasto", "First meal", "Mangia il primo insetto.", "Eat the first insect.", 1) { $0.spider.insectsEaten },
        a("hunter", "Cacciatore", "Hunter", "Mangia 50 insetti.", "Eat 50 insects.", 50) { $0.spider.insectsEaten },
        a("gourmet", "Buongustaio", "Gourmet", "Mangia 200 insetti.", "Eat 200 insects.", 200, reward: 9) { $0.spider.insectsEaten },
        a("firstWeb", "Prima tela", "First web", "Completa la prima ragnatela.", "Finish the first web.", 1) { $0.stats.websBuilt },
        a("weaver", "Tessitore", "Weaver", "Completa 15 ragnatele.", "Finish 15 webs.", 15, reward: 10) { $0.stats.websBuilt },
        a("cuddly", "Coccolone", "Cuddly", "Ricevi 50 coccole.", "Get petted 50 times.", 50, reward: 11) { $0.stats.timesPetted },
        a("handFeeder", "Dalla tua mano", "From your hand", "Imbocca il ragno 10 volte.", "Hand-feed the spider 10 times.", 10) { $0.games.handFed },
        a("grownUp", "Cresciuto", "Grown up", "Completa 3 mute.", "Complete 3 molts.", 3, reward: 12) { $0.spider.moltCount },
        a("level10", "Veterano", "Veteran", "Raggiungi il livello 10.", "Reach level 10.", 10) { $0.spider.level },
        a("naturalist", "Naturalista", "Naturalist", "Cattura 7 specie diverse.", "Catch 7 different species.", 7) { s in s.bestiary.values.filter { $0.captures > 0 }.count },
        a("collector", "Collezionista", "Collector", "Cattura tutte le specie comuni e rare.", "Catch every common and rare species.",
          InsectSpecies.prey.filter { !$0.isEvent }.count, reward: 13) { s in s.bestiary.values.filter { $0.captures > 0 && !$0.species.isEvent }.count },
        a("eventHunter", "Notti speciali", "Special nights", "Cattura una specie che appare solo in occasioni speciali.", "Catch a species that only appears on special occasions.", 1) { s in s.bestiary.values.filter { $0.captures > 0 && $0.species.isEvent }.count },
        a("seeker", "Segugio", "Sleuth", "Trova il ragno 10 volte a nascondino.", "Find the spider 10 times at hide and seek.", 10, reward: 14) { $0.games.hideFound },
        a("playful", "Giocherellone", "Playful", "Gioca 10 partite.", "Play 10 games.", 10) { s in s.games.lureGames + s.games.rushGames + s.games.hideGames },
        a("loyal", "Fedele", "Loyal", "Passa 7 giorni insieme.", "Spend 7 days together.", 7) { $0.calendar.count },
        a("brood", "Nidiata", "Brood", "Guarda i ragnetti nascere e volare via.", "Watch the spiderlings hatch and fly away.", 1) { $0.broodsHatched ?? 0 },
        a("friends", "Amici in visita", "Friendly visits", "Ricevi la visita di un bombo e di un macaone.", "Get a visit from a bumblebee and a swallowtail.",
          InsectSpecies.friends.count) { s in (s.visits ?? [:]).filter { $0.value > 0 }.count },
    ]

    private static func a(_ id: String, _ tIT: String, _ tEN: String, _ dIT: String, _ dEN: String, _ target: Int,
                          reward: Int? = nil, _ value: @escaping @Sendable (SaveData) -> Int) -> Achievement {
        Achievement(id: id, titleIT: tIT, titleEN: tEN, detailIT: dIT, detailEN: dEN, target: target, rewardPalette: reward, value: value)
    }

    public static func achievement(id: String) -> Achievement? { all.first { $0.id == id } }

    /// The achievement that unlocks palette `i`, if it is a reward.
    public static func unlocking(palette i: Int) -> Achievement? { all.first { $0.rewardPalette == i } }

    public static func isPaletteUnlocked(_ i: Int, in s: SaveData) -> Bool {
        guard let a = unlocking(palette: i) else { return true }
        return s.achievements?[a.id] != nil
    }
}

extension World {
    /// Checks milestones every few seconds. The first check on an old save unlocks past milestones silently.
    func updateAchievements(dt: Double) {
        achievementTimer -= dt
        guard achievementTimer <= 0 else { return }
        achievementTimer = 3
        let silent = save.achievements == nil
        var unlocked = save.achievements ?? [:]
        for a in Achievements.all where unlocked[a.id] == nil && a.value(save) >= a.target {
            unlocked[a.id] = perception.date
            guard !silent else { continue }
            save.appendHistory(HistoryEvent(date: perception.date, kind: .rare, detail: tr("Traguardo: ", "Achievement: ") + a.title),
                               cap: config.maxHistoryEvents)
            show(.proud, duration: 2.4, force: true)
            emit(.achievementUnlocked(a.id))
        }
        save.achievements = unlocked
    }
}
