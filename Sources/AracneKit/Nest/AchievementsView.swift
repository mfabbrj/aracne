import SwiftUI
import SpiderCore
import SpiderRender

/// Milestones and the colour palettes they unlock.
struct AchievementsView: View {
    @ObservedObject var model: NestModel

    var body: some View {
        let save = model.save
        let unlocked = save.achievements ?? [:]
        SectionPage(title: tr("Traguardi", "Achievements"),
                    subtitle: tr("\(unlocked.count) su \(Achievements.all.count) raggiunti. Alcuni sbloccano nuovi colori in Personalizza.",
                                 "\(unlocked.count) of \(Achievements.all.count) reached. Some unlock new colours in Customize.")) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12)], spacing: 12) {
                ForEach(Achievements.all) { a in
                    AchievementCard(achievement: a, progress: a.progress(save), date: unlocked[a.id])
                }
            }
        }
    }
}

private struct AchievementCard: View {
    let achievement: Achievement
    let progress: Int
    let date: Date?

    var body: some View {
        let done = date != nil
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: done ? "trophy.fill" : "trophy")
                        .font(.title2)
                        .foregroundStyle(done ? Color.orange : Color.secondary)
                        .frame(width: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(achievement.title).font(.headline)
                        Text(achievement.detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
                ProgressView(value: Double(progress), total: Double(achievement.target))
                HStack {
                    Text("\(progress) / \(achievement.target)").font(.caption).monospacedDigit().foregroundStyle(.secondary)
                    Spacer()
                    if let date {
                        Text(Format.date(date)).font(.caption).foregroundStyle(.secondary)
                    }
                }
                if let p = achievement.rewardPalette {
                    HStack(spacing: 6) {
                        let c = SpiderPalettes.colors(p)
                        Circle().fill(Color(.sRGB, red: c.body.r, green: c.body.g, blue: c.body.b, opacity: 1))
                            .overlay(Circle().fill(Color(.sRGB, red: c.accent.r, green: c.accent.g, blue: c.accent.b, opacity: 1)).frame(width: 6, height: 6).offset(x: 4, y: 4))
                            .frame(width: 16, height: 16)
                        Text((done ? tr("Colori sbloccati: ", "Colours unlocked: ") : tr("Premio: colori ", "Reward: colours ")) + SpiderPalettes.name(p))
                            .font(.caption.weight(.medium))
                    }
                }
            }
            .opacity(done ? 1 : 0.85)
        }
    }
}
