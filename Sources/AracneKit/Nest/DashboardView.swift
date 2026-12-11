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
                .accessibilityLabel("Ritratto del ragno")

                VStack(alignment: .leading, spacing: 14) {
                    TextField("Dai un nome al tuo ragno", text: _nameDraft.projectedValue)
                        .textFieldStyle(.plain)
                        .font(.system(size: 30, weight: .semibold))
                        .focused(_editingName.projectedValue)
                        .onSubmit { model.rename(nameDraft) }
                        .onChange(of: editingName) { _, editing in if !editing { model.rename(nameDraft) } }

                    HStack(spacing: 10) {
                        Badge(text: "Livello \(s.level)", symbol: "chart.line.uptrend.xyaxis")
                        Badge(text: model.isRunning ? model.state.localizedName : "In pausa", symbol: "waveform.path.ecg")
                        Badge(text: "Mute: \(s.moltCount)", symbol: "seal")
                    }

                    Meter(label: "Esperienza", value: Progression.progressToNext(xp: s.totalXP), tint: .purple,
                          caption: "\(Int(s.totalXP - Progression.xpRequired(forLevel: s.level))) / \(Int(Progression.xpRequired(forLevel: s.level + 1) - Progression.xpRequired(forLevel: s.level))) XP")
                    Meter(label: "Sazietà", value: 1 - s.hunger, tint: .orange)
                    Meter(label: "Energia", value: s.energy, tint: .green)
                    if s.pendingMolt {
                        Label("Pronto per la muta: la affronterà appena sarà tranquillo e riposato.", systemImage: "sparkles")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], spacing: 12) {
                Stat(title: "Età", value: Format.duration(s.activeSeconds), symbol: "hourglass")
                Stat(title: "Insieme oggi", value: Format.duration(model.save.calendar[DayKey.key(for: Date())] ?? 0), symbol: "sun.max")
                Stat(title: "Insetti mangiati", value: "\(s.insectsEaten)", symbol: "fork.knife")
                Stat(title: "Specie scoperte", value: "\(model.save.bestiary.values.filter(\.isDiscovered).count) / \(InsectSpecies.allCases.count)", symbol: "book.closed")
                Stat(title: "Ragnatele tessute", value: "\(model.save.stats.websBuilt)", symbol: "circle.hexagongrid")
                Stat(title: "Nato il", value: Format.date(s.birthDate), symbol: "calendar.badge.plus")
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Personalità").font(.headline)
                    let traits = p.dominantTraits
                    if traits.isEmpty {
                        Text("Il carattere si sta ancora formando: emergerà dalle esperienze che vivrà con te.")
                            .foregroundStyle(.secondary)
                    } else {
                        HStack { ForEach(traits, id: \.self) { Badge(text: $0, symbol: "leaf") } }
                    }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Diario").font(.headline)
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
