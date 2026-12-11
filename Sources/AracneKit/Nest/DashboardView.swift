import SwiftUI
import SpiderCore

struct DashboardView: View {
    @ObservedObject var model: NestModel
    // Explicit State (not the @State macro) so the code builds with any SwiftUI toolchain.
    private let _nameDraft = State<String>(initialValue: "")
    private var nameDraft: String { get { _nameDraft.wrappedValue } nonmutating set { _nameDraft.wrappedValue = newValue } }
    private let _editingName = FocusState<Bool>()
    private var editingName: Bool { _editingName.wrappedValue }

    var body: some View {
        let s = model.save.spider
        let p = model.personality
        SectionPage(title: "Dashboard", subtitle: nil) {
            HStack(alignment: .top, spacing: 24) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(LinearGradient(colors: [Color(white: 0.93), Color(white: 0.78)], startPoint: .top, endPoint: .bottom))
                    if let img = model.portrait {
                        Image(nsImage: img).resizable().interpolation(.high).scaledToFit().padding(8)
                    }
                }
                .frame(width: 240, height: 240)
                .accessibilityLabel(tr("Ritratto del ragno", "Portrait of the spider"))

                VStack(alignment: .leading, spacing: 14) {
                    TextField(tr("Dai un nome al tuo ragno", "Name your spider"), text: _nameDraft.projectedValue)
                        .textFieldStyle(.plain)
                        .font(.system(size: 30, weight: .semibold))
                        .focused(_editingName.projectedValue)
                        .onSubmit { model.rename(nameDraft) }
                        .onChange(of: editingName) { _, editing in if !editing { model.rename(nameDraft) } }

                    HStack(spacing: 10) {
                        Badge(text: tr("Livello", "Level") + " \(s.level)", symbol: "chart.line.uptrend.xyaxis")
                        Badge(text: model.isRunning ? model.state.localizedName : tr("In pausa", "Paused"), symbol: "waveform.path.ecg")
                        Badge(text: tr("Mute", "Molts") + ": \(s.moltCount)", symbol: "seal")
                        Badge(text: Season.of(Date()).localizedName + (Moon.isFull(Date()) ? tr(" · luna piena", " · full moon") : ""),
                              symbol: Moon.isFull(Date()) ? "moon.fill" : Season.of(Date()).symbol)
                    }
                    ProgressCard(xp: s.totalXP, level: s.level)
                }
            }

            if let c = model.controller.companion {
                Card {
                    HStack(spacing: 12) {
                        Image(systemName: "person.2.fill").font(.title2).foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("Coinquilino: ", "Lodger: ") + (c.spider.name.isEmpty ? "?" : c.spider.name)).font(.headline)
                            Text("\(tr("Livello", "Level")) \(c.level) · \(c.mood.localizedName) · \(c.state.localizedName)")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(tr("Congeda", "Say goodbye")) { model.controller.update { $0.companionEnabled = false } }
                            .help(tr("Lo puoi riaccogliere dalle Impostazioni: tornerà lo stesso ragno.", "You can take it back from Settings: the same spider will return."))
                    }
                }
            }

            if let sac = model.save.eggSac {
                EggBanner(sac: sac)
            }

            if World.hungerLevel(s.hunger) > 0 {
                HungerBanner(starving: World.hungerLevel(s.hunger) == 2) { model.controller.releaseInsect() }
            }

            HStack(alignment: .top, spacing: 12) {
                MoodCard(model: model)
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(tr("Bisogni", "Needs")).font(.headline)
                        Meter(label: tr("Sazietà", "Fullness"), value: 1 - s.hunger, tint: .orange)
                        Meter(label: tr("Energia", "Energy"), value: s.energy, tint: .green)
                        Meter(label: tr("Serenità", "Calmness"), value: 1 - model.fear, tint: .blue)
                        Meter(label: tr("Pazienza", "Patience"), value: 1 - model.anger, tint: .red)
                        Meter(label: tr("Affetto per te", "Affection for you"), value: model.save.affection ?? 0.5, tint: .pink,
                              caption: affectionWord(model.save.affection ?? 0.5))
                        if let until = model.save.waryUntil, until > Date() {
                            Label(tr("Giornataccia: troppi spaventi. Ti tiene d'occhio e rifiuta le coccole finché non gli dai da mangiare con la tua mano.",
                                     "Rough day: too many frights. It keeps an eye on you and refuses cuddles until you feed it by hand."), systemImage: "cloud.bolt")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                        if s.pendingMolt {
                            Label(tr("Pronto per la muta: la affronterà appena sarà tranquillo e riposato.",
                                     "Ready to molt: it will do it as soon as it is calm and rested."), systemImage: "sparkles")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                    }
                }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], spacing: 12) {
                Stat(title: tr("Età", "Age"), value: Format.duration(s.activeSeconds), symbol: "hourglass")
                Stat(title: tr("Insieme oggi", "Together today"), value: Format.duration(model.save.calendar[DayKey.key(for: Date())] ?? 0), symbol: "sun.max")
                Stat(title: tr("Insetti mangiati", "Insects eaten"), value: "\(s.insectsEaten)", symbol: "fork.knife")
                Stat(title: tr("Specie scoperte", "Species found"), value: "\(model.save.bestiary.values.filter(\.isDiscovered).count) / \(InsectSpecies.prey.count)", symbol: "book.closed")
                Stat(title: tr("Ragnatele tessute", "Webs woven"), value: "\(model.save.stats.websBuilt)", symbol: "circle.hexagongrid")
                Stat(title: tr("Nato il", "Born on"), value: Format.date(s.birthDate), symbol: "calendar.badge.plus")
                Stat(title: tr("In dispensa", "In the larder"), value: "\(model.save.larder?.count ?? 0)", symbol: "shippingbox")
                if let u = World.usualHours(model.save) {
                    Stat(title: tr("Le tue abitudini", "Your habits"), value: String(format: "%02d:00 – %02d:00", u.start, u.end % 24), symbol: "clock")
                        .help(tr("Ti aspetta sveglio all'ora in cui arrivi di solito e va a dormire verso l'ora in cui smetti.",
                                 "It waits for you awake when you usually arrive and goes to bed around when you usually stop."))
                }
            }

            GamesCard(model: model)

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text(tr("Personalità", "Personality")).font(.headline)
                    let traits = p.dominantTraits
                    if traits.isEmpty {
                        Text(tr("Il carattere si sta ancora formando: emergerà dalle esperienze che vivrà con te.",
                                "Its character is still forming: it will emerge from the experiences you share."))
                            .foregroundStyle(.secondary)
                    } else {
                        HStack { ForEach(traits, id: \.self) { Badge(text: $0, symbol: "leaf") } }
                    }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("Diario", "Diary")).font(.headline)
                    ForEach(Array(model.save.history.suffix(8).reversed().enumerated()), id: \.offset) { _, e in
                        HStack(alignment: .firstTextBaseline) {
                            Text(e.detail)
                            Spacer()
                            Text(Format.dateTime(e.date)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .onAppear { nameDraft = model.save.spider.name }
    }
}

/// Level progress: points in the current level and how many are missing to the next one.
struct ProgressCard: View {
    let xp: Double
    let level: Int

    var body: some View {
        let floor = Progression.xpRequired(forLevel: level)
        let next = Progression.xpRequired(forLevel: level + 1)
        let have = Int((xp - floor).rounded(.down))
        let need = Int((next - floor).rounded(.up))
        let missing = max(0, need - have)
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(tr("Progressione", "Progress")).font(.headline)
                    Spacer()
                    Text(tr("Livello \(level) → \(level + 1)", "Level \(level) → \(level + 1)"))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.purple)
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.quaternary)
                        Capsule().fill(Color.purple.gradient)
                            .frame(width: max(8, g.size.width * Progression.progressToNext(xp: xp).clamped01))
                    }
                }
                .frame(height: 12)
                HStack {
                    Text(tr("\(have) / \(need) punti", "\(have) / \(need) points")).monospacedDigit()
                    Spacer()
                    Text(tr("ne mancano \(missing) al livello \(level + 1)", "\(missing) more to level \(level + 1)"))
                        .foregroundStyle(.secondary).monospacedDigit()
                }
                .font(.callout)
                Text(tr("Totale: \(Int(xp)) punti. Si guadagnano cacciando, con le coccole, giocando, tessendo ragnatele, con le mute e passando tempo insieme.",
                        "Total: \(Int(xp)) points. Earned by hunting, cuddles, games, weaving webs, molting and spending time together."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// How the spider feels right now.
struct MoodCard: View {
    @ObservedObject var model: NestModel

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("Come sta", "How it feels")).font(.headline)
                HStack(spacing: 14) {
                    Image(systemName: model.mood.symbol)
                        .font(.system(size: 30))
                        .foregroundStyle(color(model.mood))
                        .frame(width: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.mood.localizedName).font(.title2.weight(.semibold))
                        Text(description(model.mood)).font(.callout).foregroundStyle(.secondary)
                    }
                }
                Divider()
                HStack {
                    Text(tr("Emozione adesso", "Feeling right now")).foregroundStyle(.secondary)
                    Spacer()
                    Text(model.emote?.localizedName ?? (model.isRunning ? model.state.localizedName : tr("In pausa", "Paused")))
                        .fontWeight(.medium)
                }
                .font(.callout)
                if let g = model.game {
                    Label(g.kind == .hide ? tr("Gioca a nascondino: \(g.score) punti", "Playing hide and seek: \(g.score) points")
                                          : tr("Sta giocando: \(Int(g.remaining.rounded(.up))) s, \(g.score) prese", "Playing: \(Int(g.remaining.rounded(.up))) s, \(g.score) catches"),
                          systemImage: "gamecontroller")
                        .font(.callout)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func color(_ m: Mood) -> Color {
        switch m {
        case .happy: return .pink
        case .playful: return .purple
        case .calm: return .green
        case .curious: return .teal
        case .angry: return .red
        case .scared: return .orange
        case .sleepy: return .indigo
        case .hungry: return .brown
        case .bored: return .gray
        }
    }

    private func description(_ m: Mood) -> String {
        switch m {
        case .happy: return tr("Ha mangiato da poco o si è goduto le coccole.", "It ate recently or enjoyed some cuddles.")
        case .playful: return tr("È nel pieno di un gioco con te.", "It's in the middle of a game with you.")
        case .calm: return tr("Tutto tranquillo sul desktop.", "All quiet on the desktop.")
        case .curious: return tr("Sta esplorando o tiene d'occhio il cursore.", "Exploring or keeping an eye on the cursor.")
        case .angry: return tr("Qualcuno gli ha rovinato la tela o lo ha stuzzicato troppo. Lascialo sbollire.", "Someone wrecked its web or teased it too much. Let it cool down.")
        case .scared: return tr("Si è spaventato: muovi il cursore con calma.", "It got scared: move the cursor gently.")
        case .sleepy: return tr("È stanco o sta dormendo.", "It's tired or asleep.")
        case .hungry: return tr("Ha fame: dagli un insetto o lancia la pioggia di insetti.", "It's hungry: hand it an insect or start an insect rain.")
        case .bored: return tr("Si annoia: prova a giocare con l'esca.", "It's bored: try playing with the lure.")
        }
    }
}

/// Results of games and hand-feeding.
struct GamesCard: View {
    @ObservedObject var model: NestModel

    var body: some View {
        let g = model.save.games
        let webReady = model.controller.world.web?.isComplete == true
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(tr("Giochi", "Games")).font(.headline)
                    Spacer()
                    if model.game != nil {
                        Button(tr("Termina il gioco", "End game")) { model.controller.endGame() }
                    }
                }
                if model.game == nil {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], alignment: .leading, spacing: 8) {
                        ForEach([GameKind.lure, .rush, .hide, .fishing, .defense], id: \.self) { k in
                            Button { model.controller.startGame(k) } label: {
                                Text(k.localizedName).frame(maxWidth: .infinity)
                            }
                            .disabled(k == .defense && !webReady)
                            .help(k == .defense && !webReady ? tr("Serve una ragnatela finita", "Needs a finished web") : "")
                        }
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 16)], alignment: .leading, spacing: 10) {
                    LabeledValue(title: tr("Imboccato", "Hand-fed"), value: "\(g.handFed)")
                    LabeledValue(title: tr("Record esca", "Lure record"), value: "\(g.lureBest)")
                    LabeledValue(title: tr("Record pioggia", "Rain record"), value: "\(g.rushBest)")
                    LabeledValue(title: tr("Record nascondino", "Hide-and-seek record"), value: "\(g.hideBest)")
                    LabeledValue(title: tr("Record pesca", "Fishing record"), value: "\(g.fishingBest)")
                    LabeledValue(title: tr("Record difesa", "Defence record"), value: "\(g.defenseBest)")
                }
                Text(tr("Trascina un insetto vicino al ragno per imboccarlo. Nascondino: il ragno spunta da un bordo, cliccalo. Pesca al filo: rotella per farlo salire e scendere, mouse per spostarlo. Difendi la tela: clicca le vespe prima che la strappino.",
                        "Drag an insect next to the spider to feed it. Hide and seek: it peeks from an edge, click it. Thread fishing: scroll to raise and lower it, move the mouse to steer. Defend the web: click the wasps before they tear it."))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct LabeledValue: View {
    let title: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold)).monospacedDigit()
        }
    }
}

struct Badge: View {
    let text: String
    let symbol: String
    var body: some View {
        Label(text, systemImage: symbol)
            .font(.callout.weight(.medium))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(.quaternary, in: Capsule())
    }
}

struct Stat: View {
    let title: String
    let value: String
    let symbol: String
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Label(title, systemImage: symbol).font(.caption).foregroundStyle(.secondary)
                Text(value).font(.title3.weight(.semibold)).monospacedDigit()
            }
        }
    }
}

/// Shown while the spider is hungry: what it means and how to feed it.
private func affectionWord(_ v: Double) -> String {
    v > 0.8 ? tr("Inseparabili", "Inseparable") : v > 0.6 ? tr("Affezionato", "Fond of you") : v > 0.4 ? tr("Amici", "Friends")
        : v > 0.25 ? tr("Diffidente", "Wary") : tr("Distante", "Distant")
}

struct EggBanner: View {
    let sac: EggSac
    var body: some View {
        let left = max(0, sac.hatchAt.timeIntervalSinceNow)
        let h = Int((left / 3600).rounded(.up))
        HStack(spacing: 12) {
            Image(systemName: "circle.hexagongrid.circle.fill").font(.system(size: 28)).foregroundStyle(.brown)
            VStack(alignment: .leading, spacing: 3) {
                Text(tr("Sacco di uova", "Egg sac")).font(.headline)
                Text(left > 0 ? tr("Deposto vicino alla tela. I ragnetti nasceranno fra circa \(h) \(h == 1 ? "ora" : "ore"), mentre Aracne è aperta, e voleranno via col vento.",
                                   "Laid next to the web. The spiderlings will hatch in about \(h) \(h == 1 ? "hour" : "hours"), while Aracne is open, and fly away on the wind.")
                              : tr("Sta per schiudersi!", "About to hatch!"))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(Color.brown.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct HungerBanner: View {
    let starving: Bool
    let feed: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "fork.knife.circle.fill").font(.system(size: 28)).foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 3) {
                Text(starving ? tr("Ha molta fame", "It is very hungry") : tr("Ha fame", "It is hungry")).font(.headline)
                Text(starving ? tr("Non mangia da molto: è lento e giù di morale. Dagli da mangiare: trascina un insetto vicino a lui, oppure liberane uno.",
                                   "It hasn't eaten for a long time: it is slow and low-spirited. Feed it: drag an insect next to it, or release one.")
                              : tr("Caccerà da solo, ma puoi aiutarlo: trascina un insetto vicino a lui, oppure liberane uno.",
                                   "It will hunt on its own, but you can help: drag an insect next to it, or release one."))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Button(tr("Libera un insetto", "Release an insect"), action: feed)
        }
        .padding(14)
        .background(Color.orange.opacity(starving ? 0.18 : 0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
