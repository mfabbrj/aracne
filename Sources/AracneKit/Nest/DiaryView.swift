import SwiftUI
import SpiderCore

/// The spider's diary: one page per day, written from what happened.
struct DiaryView: View {
    @ObservedObject var model: NestModel

    var body: some View {
        let days = (model.save.diary ?? [:]).sorted { $0.key > $1.key }
        let name = model.save.spider.name.isEmpty ? tr("il ragno", "the spider") : model.save.spider.name
        SectionPage(title: tr("Diario", "Diary"), subtitle: tr("Le giornate raccontate da \(name). Si conservano le ultime \(Diary.keptDays).",
                                                            "Days told by \(name). The last \(Diary.keptDays) are kept.")) {
            if days.isEmpty {
                Card { Text(tr("Il diario è ancora vuoto: la prima pagina si scrive oggi.", "The diary is still empty: the first page is being written today.")).foregroundStyle(.secondary) }
            }
            ForEach(days, id: \.key) { key, day in
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(title(key), systemImage: "book.pages").font(.headline)
                        ForEach(Array(Diary.page(day, seed: key.unicodeScalars.reduce(0) { $0 &* 31 &+ Int($1.value) }).enumerated()), id: \.offset) { _, line in
                            Text(line).font(.body).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }

    private func title(_ key: String) -> String {
        guard let d = DayKey.date(from: key) else { return key }
        if Calendar.current.isDateInToday(d) { return tr("Oggi", "Today") }
        if Calendar.current.isDateInYesterday(d) { return tr("Ieri", "Yesterday") }
        let f = DateFormatter()
        f.locale = L10n.locale
        f.dateFormat = L10n.isEnglish ? "EEEE, MMMM d" : "EEEE d MMMM"
        return f.string(from: d).capitalized
    }
}
