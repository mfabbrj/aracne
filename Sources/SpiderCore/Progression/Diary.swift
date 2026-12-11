import Foundation

/// What happened on one day, written up as the spider's diary page.
public struct DiaryDay: Codable, Equatable, Sendable {
    public var activeSeconds = 0.0
    public var caught: [InsectSpecies: Int] = [:]
    public var newSpecies: [InsectSpecies] = []
    public var petted = 0
    public var poked = 0
    public var dropped = 0
    public var websBuilt = 0
    /// Where the last web was spun: "t"/"b" + "l"/"r", or "t"/"b"/"l"/"r"/"c".
    public var webSpot: String?
    public var websTorn = 0
    public var games = 0
    public var bestGame = 0
    public var molts = 0
    public var levels: [Int] = []
    public var visitors: [InsectSpecies] = []
    public var eggsLaid = false
    public var hatched = 0
    public var breaks = 0
    public var hungry = false
    public var greetings = 0
    public var stored = 0
    public var cleaned = 0
    public var dances: [String] = []
    public var badDay = false
    public var batteryNap = false
    public var trophies: [InsectSpecies] = []
    public var waited = false
    public var dreams: [InsectSpecies] = []
    public var nightmares = 0

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ k: CodingKeys, _ d: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? d }
        activeSeconds = v(.activeSeconds, 0); caught = v(.caught, [:]); newSpecies = v(.newSpecies, [])
        petted = v(.petted, 0); poked = v(.poked, 0); dropped = v(.dropped, 0)
        websBuilt = v(.websBuilt, 0); webSpot = v(.webSpot, nil); websTorn = v(.websTorn, 0)
        games = v(.games, 0); bestGame = v(.bestGame, 0); molts = v(.molts, 0); levels = v(.levels, [])
        visitors = v(.visitors, []); eggsLaid = v(.eggsLaid, false); hatched = v(.hatched, 0)
        breaks = v(.breaks, 0); hungry = v(.hungry, false); greetings = v(.greetings, 0)
        stored = v(.stored, 0); cleaned = v(.cleaned, 0); dances = v(.dances, []); badDay = v(.badDay, false)
        batteryNap = v(.batteryNap, false); trophies = v(.trophies, []); waited = v(.waited, false)
        dreams = v(.dreams, []); nightmares = v(.nightmares, 0)
    }

    public var totalCaught: Int { caught.values.reduce(0, +) }
}

public enum Diary {
    /// Pages kept on disk.
    public static let keptDays = 45

    /// Position of a point inside its display, as stored in `DiaryDay.webSpot`.
    public static func spot(_ p: Vec2, in r: Rect) -> String {
        let fx = (p.x - r.minX) / max(r.width, 1), fy = (p.y - r.minY) / max(r.height, 1)
        let h = fx < 0.33 ? "l" : fx > 0.67 ? "r" : "", v = fy > 0.67 ? "t" : fy < 0.33 ? "b" : ""
        let s = v + h
        return s.isEmpty ? "c" : s
    }

    static func spotName(_ s: String) -> String {
        switch s {
        case "tl": return tr("in alto a sinistra", "in the top left corner")
        case "tr": return tr("in alto a destra", "in the top right corner")
        case "bl": return tr("in basso a sinistra", "in the bottom left corner")
        case "br": return tr("in basso a destra", "in the bottom right corner")
        case "t": return tr("lungo il bordo in alto", "along the top edge")
        case "b": return tr("lungo il bordo in basso", "along the bottom edge")
        case "l": return tr("sul lato sinistro", "on the left side")
        case "r": return tr("sul lato destro", "on the right side")
        default: return tr("in mezzo allo schermo", "in the middle of the screen")
        }
    }

    /// The day's page in the spider's own words. Wording avoids gendered forms.
    public static func page(_ d: DiaryDay, seed: Int = 0) -> [String] {
        var out: [String] = []
        func pick(_ options: [String]) -> String { options[abs(seed &+ out.count) % options.count] }

        let hours = d.activeSeconds / 3600
        if hours >= 1 {
            let h = Int(hours.rounded())
            out.append(tr("Oggi abbiamo passato insieme circa \(h) \(h == 1 ? "ora" : "ore").",
                          "We spent about \(h) \(h == 1 ? "hour" : "hours") together today."))
        } else if d.activeSeconds >= 60 {
            out.append(tr("Oggi ci siamo visti per poco: \(Int(d.activeSeconds / 60)) minuti.",
                          "We only saw each other briefly today: \(Int(d.activeSeconds / 60)) minutes."))
        }
        if d.levels.count > 0 { out.append(tr("Ho raggiunto il livello \(d.levels.max()!).", "I reached level \(d.levels.max()!).")) }
        if d.molts > 0 { out.append(pick([tr("Ho fatto la muta: la pelle vecchia stava stretta!", "I molted: the old skin was getting tight!"),
                                          tr("Muta fatta. Adesso mi sento più grande.", "Molt done. I feel bigger now.")])) }

        let n = d.totalCaught
        if n == 0 {
            out.append(d.hungry ? tr("Niente prede oggi, e la pancia brontolava.", "No prey today, and my tummy was rumbling.")
                                : pick([tr("Nessuna preda oggi: giornata di dieta.", "No prey today: a diet day."),
                                        tr("Oggi niente caccia.", "No hunting today.")]))
        } else {
            let list = d.caught.sorted { $0.value > $1.value || ($0.value == $1.value && $0.key.rawValue < $1.key.rawValue) }
                .prefix(4).map { "\($0.key.displayName) ×\($0.value)" }.joined(separator: ", ")
            out.append(tr("Prede di oggi: \(list).", "Today's catch: \(list)."))
            if n >= 8 { out.append(tr("Che scorpacciata!", "What a feast!")) }
            else if d.hungry { out.append(tr("A un certo punto avevo proprio fame.", "At one point I was really hungry.")) }
        }
        if !d.newSpecies.isEmpty {
            let names = d.newSpecies.map(\.displayName).joined(separator: ", ")
            out.append(tr("Assaggiato per la prima volta: \(names)!", "Tasted for the first time: \(names)!"))
        }
        if d.websBuilt > 0 {
            let place = d.webSpot.map(spotName) ?? ""
            out.append(d.websBuilt == 1 ? tr("Ho tessuto una tela nuova \(place).", "I spun a new web \(place).")
                                        : tr("Ho tessuto \(d.websBuilt) tele, l'ultima \(place).", "I spun \(d.websBuilt) webs, the last one \(place)."))
        }
        if d.websTorn > 0 {
            out.append(d.websTorn == 1 ? tr("La mia tela si è strappata. Pazienza, la rifaccio.", "My web got torn. Never mind, I'll spin it again.")
                                       : tr("La mia tela si è strappata \(d.websTorn) volte. Uffa.", "My web got torn \(d.websTorn) times. Ugh."))
        }
        if d.petted > 0 { out.append(d.petted == 1 ? tr("Ho ricevuto una coccola.", "I got a cuddle.") : tr("Ho ricevuto \(d.petted) coccole.", "I got \(d.petted) cuddles.")) }
        if d.poked > 2 { out.append(tr("Mi hai dato \(d.poked) colpetti. Lo so che vuoi giocare.", "You poked me \(d.poked) times. I know you want to play.")) }
        if d.dropped > 0 { out.append(tr("Mi hai fatto fare \(d.dropped == 1 ? "un volo" : "\(d.dropped) voli") col filo.", "You made me fly on my thread \(d.dropped == 1 ? "once" : "\(d.dropped) times").")) }
        if d.games > 0 {
            out.append(d.games == 1 ? tr("Abbiamo giocato una partita (\(d.bestGame) punti).", "We played one game (\(d.bestGame) points).")
                                    : tr("Abbiamo giocato \(d.games) partite, la migliore da \(d.bestGame) punti.", "We played \(d.games) games, the best one worth \(d.bestGame) points."))
        }
        for v in Array(Set(d.visitors)).sorted(by: { $0.rawValue < $1.rawValue }) {
            out.append(tr("È passato a trovarmi un \(v.displayName.lowercased()). Che bella visita!", "A \(v.displayName.lowercased()) came to visit me. How lovely!"))
        }
        if d.eggsLaid { out.append(tr("Ho deposto un sacco di uova vicino alla tela. Lo tengo d'occhio.", "I laid an egg sac near my web. I'm keeping an eye on it.")) }
        if d.hatched > 0 { out.append(tr("Sono nati \(d.hatched) ragnetti e sono volati via col vento, ognuno appeso al suo filo.", "\(d.hatched) spiderlings hatched and flew away on the wind, each on its own thread.")) }
        if d.breaks > 0 { out.append(d.breaks == 1 ? tr("Ti ho ricordato di fare una pausa.", "I reminded you to take a break.")
                                                   : tr("Ti ho ricordato \(d.breaks) volte di fare una pausa.", "I reminded you to take a break \(d.breaks) times.")) }
        if d.greetings > 0 { out.append(tr("Al tuo ritorno ti ho salutato.", "I said hello when you came back.")) }
        if d.waited { out.append(tr("Stamattina ti aspettavo: ormai so a che ora arrivi.", "This morning I was waiting for you: I know when you usually arrive.")) }
        if d.stored > 0 { out.append(d.stored == 1 ? tr("Avevo la pancia piena, così ho messo una preda in dispensa.", "I was full, so I put one catch in the larder.")
                                                   : tr("Avevo la pancia piena: \(d.stored) prede sono finite in dispensa.", "I was full: \(d.stored) catches went into the larder.")) }
        if d.cleaned > 0 { out.append(tr("Ho fatto le pulizie: via foglie e polvere dalla tela.", "I did some cleaning: leaves and dust out of the web.")) }
        for t in d.trophies { out.append(tr("Ho appeso un ricordo vicino alla tela: \(t.displayName.lowercased()).", "I hung a souvenir by my web: \(t.displayName.lowercased()).")) }
        for n in Array(Set(d.dances)).sorted() { out.append(tr("Ho fatto una danza sui fili con \(n).", "I danced on the threads with \(n).")) }
        if d.batteryNap { out.append(tr("La batteria del Mac era quasi scarica e mi è venuto un gran sonno.", "The Mac's battery was nearly flat and I got very sleepy.")) }
        if d.badDay { out.append(tr("Giornataccia: troppi spaventi. Ci ho messo un po' a fidarmi di nuovo.", "A rough day: too many frights. It took me a while to trust you again.")) }
        if let s = d.dreams.last { out.append(tr("Ho sognato: \(s.displayName.lowercased()).", "I dreamt of a \(s.displayName.lowercased()).")) }
        if d.nightmares > 0 { out.append(tr("Ho avuto un incubo.", "I had a nightmare.")) }
        if out.count <= 2 && n == 0 && d.websBuilt == 0 {
            out.append(pick([tr("Giornata tranquilla: ho riposato e osservato il desktop.", "A quiet day: I rested and watched the desktop."),
                             tr("Ho passato il tempo a pulirmi le zampe e a guardarmi intorno.", "I spent the time cleaning my legs and looking around.")]))
        }
        return out
    }
}
