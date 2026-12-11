import SwiftUI
import SpiderCore

struct PresenceCalendarView: View {
    @ObservedObject var model: NestModel
    // Explicit State (not the @State macro) so the code builds with any SwiftUI toolchain.
    private let _monthOffset = State<Int>(initialValue: 0)
    private var monthOffset: Int { get { _monthOffset.wrappedValue } nonmutating set { _monthOffset.wrappedValue = newValue } }

    private var calendar: Calendar {
        var c = Calendar.current
        c.firstWeekday = 2
        return c
    }

    var body: some View {
        let month = calendar.date(byAdding: .month, value: monthOffset, to: Date()) ?? Date()
        let comps = calendar.dateComponents([.year, .month], from: month)
        let first = calendar.date(from: comps) ?? Date()
        let days = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        let leading = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let seconds: [Double] = (0..<days).map { d in
            let date = calendar.date(byAdding: .day, value: d, to: first)!
            return model.save.calendar[DayKey.key(for: date)] ?? 0
        }
        let total = seconds.reduce(0, +)
        let activeDays = seconds.filter { $0 > 60 }.count

        SectionPage(title: "Calendario", subtitle: "Ogni giorno mostra quanto tempo avete trascorso insieme.") {
            HStack {
                Button { monthOffset -= 1 } label: { Image(systemName: "chevron.left") }
                Text(first.formatted(.dateTime.month(.wide).year())).font(.title2.weight(.semibold)).frame(minWidth: 200)
                Button { monthOffset += 1 } label: { Image(systemName: "chevron.right") }.disabled(monthOffset >= 0)
                Spacer()
                if monthOffset != 0 { Button("Oggi") { monthOffset = 0 } }
            }
            Card {
                let cols = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
                LazyVGrid(columns: cols, spacing: 6) {
                    ForEach(Array(weekdaySymbols().enumerated()), id: \.offset) { _, s in
                        Text(s).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    ForEach(0..<leading, id: \.self) { _ in Color.clear.frame(height: 54) }
                    ForEach(0..<days, id: \.self) { d in
                        DayCell(day: d + 1, seconds: seconds[d], isToday: monthOffset == 0 && calendar.component(.day, from: Date()) == d + 1)
                    }
                }
            }
            HStack(spacing: 12) {
                Stat(title: "Tempo nel mese", value: Format.duration(total), symbol: "clock")
                Stat(title: "Giorni insieme", value: "\(activeDays)", symbol: "calendar")
                Stat(title: "Totale", value: Format.duration(model.save.calendar.values.reduce(0, +)), symbol: "infinity")
            }
        }
    }

    private func weekdaySymbols() -> [String] {
        let s = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return Array(s[start...] + s[..<start])
    }
}

private struct DayCell: View {
    let day: Int
    let seconds: Double
    let isToday: Bool

    var body: some View {
        // Dot area proportional to time together, saturating at 8 hours.
        let f = min(seconds / (8 * 3600), 1)
        VStack(spacing: 4) {
            Text("\(day)").font(.caption.monospacedDigit()).foregroundStyle(isToday ? Color.accentColor : .secondary)
            ZStack {
                Circle().stroke(.quaternary, lineWidth: 1).frame(width: 30, height: 30)
                if seconds > 30 {
                    Circle().fill(Color.accentColor.opacity(0.35 + 0.65 * f))
                        .frame(width: 8 + 22 * f.squareRoot(), height: 8 + 22 * f.squareRoot())
                }
            }
        }
        .frame(height: 54)
        .help(seconds > 30 ? Format.duration(seconds) : "Nessuna presenza")
        .accessibilityLabel("Giorno \(day): \(seconds > 30 ? Format.duration(seconds) : "nessuna presenza")")
    }
}

struct PersonalityView: View {
    @ObservedObject var model: NestModel

    var body: some View {
        let p = model.personality
        let st = model.save.stats
        let hours = st.totalSeconds / 3600
        SectionPage(title: "Profilo comportamentale",
                    subtitle: "Calcolato da \(String(format: "%.1f", hours)) ore di comportamento osservato. Ogni tratto parte neutro (50%) e si sposta solo con le esperienze reali.") {
            Card {
                VStack(spacing: 16) {
                    TraitRow(name: "Curiosità", value: p.curiosity, detail: "Esplorazioni \(st.explorations) · finestre indagate \(st.windowInvestigations)")
                    TraitRow(name: "Aggressività", value: p.aggression, detail: "Balzi sul cursore \(st.cursorPounces) · catture \(st.huntsSucceeded)")
                    TraitRow(name: "Timidezza", value: p.shyness, detail: "Spaventi \(st.timesStartled) · fughe dal cursore \(st.cursorFlees)")
                    TraitRow(name: "Attività", value: p.activity, detail: "Tempo attivo \(Format.duration(st.activeSecondsDay + st.activeSecondsNight))")
                    TraitRow(name: "Propensione alla caccia", value: p.huntingDrive, detail: "Cacce iniziate \(st.huntsStarted) · prede ignorate \(st.insectsIgnored)")
                    TraitRow(name: "Interesse per il cursore", value: p.cursorInterest, detail: "Avvicinamenti \(st.cursorApproaches) · ignorato \(st.cursorIgnored) volte")
                    TraitRow(name: "Attività notturna", value: p.nocturnality, detail: "Notte \(Format.duration(st.activeSecondsNight)) · giorno \(Format.duration(st.activeSecondsDay))")
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Interazioni con te").font(.headline)
                    HStack(spacing: 24) {
                        Label("\(st.timesPetted) coccole", systemImage: "hand.raised")
                        Label("\(st.timesPoked) tocchi", systemImage: "hand.point.up.left")
                        Label("\(st.timesDragged) volte sollevato", systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                    }
                    .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct TraitRow: View {
    let name: String
    let value: Double
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Meter(label: name, value: value, tint: .accentColor)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
    }
}
