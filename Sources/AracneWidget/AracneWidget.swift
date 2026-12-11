import SwiftUI
import WidgetKit

/// What the app publishes for the widget (Application Support/Aracne/Widget/status.json).
struct Status: Codable {
    var name: String
    var level: Int
    var mood: String
    var hunger: Double
    var hungerText: String
    var lastCatch: String?
    var eaten: Int
    var season: String
    var note: String?
    var english: Bool
    var updated: Date
}

struct Entry: TimelineEntry {
    let date: Date
    let status: Status?
    let image: CGImage?
}

/// Reads the files written by the app. The extension is sandboxed: it may only read that folder.
enum Store {
    static var folder: URL {
        let home = getpwuid(getuid()).flatMap { $0.pointee.pw_dir.map { String(cString: $0) } } ?? NSHomeDirectory()
        return URL(fileURLWithPath: home).appendingPathComponent("Library/Application Support/Aracne/Widget", isDirectory: true)
    }

    static func load() -> Entry {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        let status = (try? Data(contentsOf: folder.appendingPathComponent("status.json"))).flatMap { try? dec.decode(Status.self, from: $0) }
        var image: CGImage?
        if let src = CGImageSourceCreateWithURL(folder.appendingPathComponent("spider.png") as CFURL, nil) {
            image = CGImageSourceCreateImageAtIndex(src, 0, nil)
        }
        return Entry(date: Date(), status: status, image: image)
    }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date(), status: nil, image: nil) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Store.load()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [Store.load()], policy: .after(Date().addingTimeInterval(15 * 60))))
    }
}

struct SpiderWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry

    var body: some View {
        content.containerBackground(for: .widget) {
            LinearGradient(colors: [Color(red: 0.16, green: 0.20, blue: 0.27), Color(red: 0.09, green: 0.11, blue: 0.15)],
                           startPoint: .top, endPoint: .bottom)
        }
    }

    @ViewBuilder private var content: some View {
        if let s = entry.status {
            if family == .systemSmall {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top) {
                        portrait.frame(width: 58, height: 58)
                        Spacer(minLength: 0)
                        Text("Lv \(s.level)").font(.caption.weight(.bold)).foregroundStyle(.yellow)
                    }
                    Text(s.name).font(.headline).foregroundStyle(.white).lineLimit(1)
                    Text(s.mood).font(.caption).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                    Spacer(minLength: 0)
                    HungerBar(value: s.hunger, label: s.hungerText)
                }
            } else {
                HStack(spacing: 14) {
                    VStack(spacing: 6) {
                        portrait.frame(width: 92, height: 92)
                        Text("Lv \(s.level)").font(.caption.weight(.bold)).foregroundStyle(.yellow)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Text(s.name).font(.headline).foregroundStyle(.white).lineLimit(1)
                        Text(s.mood).font(.subheadline).foregroundStyle(.white.opacity(0.8)).lineLimit(1)
                        if let c = s.lastCatch {
                            Label(c, systemImage: "scope").font(.caption).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                        }
                        if let n = s.note {
                            Text(n).font(.caption).foregroundStyle(.white.opacity(0.75)).lineLimit(2)
                        }
                        Spacer(minLength: 0)
                        HungerBar(value: s.hunger, label: s.hungerText)
                    }
                    Spacer(minLength: 0)
                }
            }
        } else {
            VStack(spacing: 6) {
                Image(systemName: "ant").font(.largeTitle).foregroundStyle(.white.opacity(0.6))
                Text("Aracne").font(.headline).foregroundStyle(.white)
                Text("Apri Aracne · Open Aracne").font(.caption).foregroundStyle(.white.opacity(0.7))
            }
        }
    }

    @ViewBuilder private var portrait: some View {
        if let img = entry.image {
            Image(decorative: img, scale: 1).resizable().interpolation(.none).scaledToFit()
        } else {
            Image(systemName: "ant").resizable().scaledToFit().foregroundStyle(.white.opacity(0.5))
        }
    }
}

struct HungerBar: View {
    let value: Double
    let label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption2).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.15))
                    Capsule().fill(value > 0.6 ? Color.orange : Color.green).frame(width: max(4, g.size.width * (1 - value)))
                }
            }
            .frame(height: 6)
        }
    }
}

@main
struct AracneWidgets: WidgetBundle {
    var body: some Widget { SpiderWidget() }
}

struct SpiderWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AracneSpider", provider: Provider()) { SpiderWidgetView(entry: $0) }
            .configurationDisplayName("Aracne")
            .description("Il tuo ragno: umore, fame e ultima preda. · Your spider: mood, hunger and latest catch.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}
