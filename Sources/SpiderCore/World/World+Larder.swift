import Foundation

/// Larder (wrapped prey kept for later) and trophies of rare prey hung by the web.
extension World {

    static let larderSize = 4

    /// A full spider keeps prey caught in its web for later instead of eating it.
    func shouldStore(_ ins: Insect) -> Bool {
        !ins.stored && game == nil && save.spider.hunger < 0.3
            && insects.filter(\.stored).count < World.larderSize
    }

    func storePrey(at idx: Int) {
        insects[idx].stored = true
        insects[idx].wrap = 1
        var l = save.larder ?? []
        l.append(insects[idx].species)
        save.larder = l
        emit(.preyStored(insects[idx].species))
        targetInsect = nil
    }

    /// Stored prey only counts as food once the spider is hungry again.
    func wantsPrey(_ ins: Insect) -> Bool { !ins.stored || save.spider.hunger > World.larderHunger }

    static let larderHunger = 0.4

    /// The saved larder always matches the wrapped prey actually hanging in the web.
    func syncLarder() {
        let l = insects.filter(\.stored).map(\.species)
        if l != (save.larder ?? []) { save.larder = l.isEmpty ? nil : l }
    }

    func takeFromLarder(_ species: InsectSpecies) {
        guard var l = save.larder, let k = l.firstIndex(of: species) else { return }
        l.remove(at: k)
        save.larder = l.isEmpty ? nil : l
    }

    /// Puts the saved larder back into the restored web.
    func restoreLarder() {
        guard let l = save.larder, !l.isEmpty, let w = web, w.isComplete else { save.larder = nil; return }
        let spots = w.threads.filter { $0.built && $0.intact && ($0.kind == .spiral || $0.kind == .radial) }.map(\.a)
        guard !spots.isEmpty else { save.larder = nil; return }
        for (k, s) in l.enumerated() {
            let node = spots[(k * 7 + 3) % spots.count]
            var ins = spawner.make(s, at: w.nodes[node].p, exit: w.nodes[node].p, rng: &rng)
            ins.phase = .stuck(node: node)
            ins.stored = true
            ins.wrap = 1
            insects.append(ins)
        }
    }

    // MARK: Trophies

    public var trophies: [Trophy] {
        guard let w = web else { return [] }
        return (save.trophies ?? []).filter { $0.webSeed == w.blueprint0.seed }
    }

    func hangTrophy(for species: InsectSpecies) {
        guard species.rarity >= .rare, !species.isFriend, let w = web, w.isComplete,
              body.position.distance(to: w.hub) < w.radius * 1.6, trophies.count < 3, !w.radialEnds.isEmpty else { return }
        let used = Set(trophies.map(\.anchor))
        let free = w.radialEnds.map { w.nodes[$0].home }.filter { p in !used.contains(p) && used.allSatisfy { $0.distance(to: p) > 30 } }
        guard !free.isEmpty else { return }
        let anchor = free[Int(rng.unit() * Double(free.count)) % free.count]
        var list = trophies
        list.append(Trophy(species: species, anchor: anchor, webSeed: w.blueprint0.seed))
        save.trophies = list
        emit(.trophyHung(species))
    }
}
