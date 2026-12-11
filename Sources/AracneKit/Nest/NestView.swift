import SwiftUI
import SpiderCore

enum NestSection: String, CaseIterable, Identifiable {
    case dashboard, diary, achievements, customize, calendar, personality, bestiary, album, molts
    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Dashboard"
        case .diary: return tr("Diario", "Diary")
        case .achievements: return tr("Traguardi", "Achievements")
        case .customize: return tr("Personalizza", "Customize")
        case .calendar: return tr("Calendario", "Calendar")
        case .personality: return tr("Personalità", "Personality")
        case .bestiary: return tr("Bestiario", "Bestiary")
        case .album: return tr("Album", "Album")
        case .molts: return tr("Mute", "Molts")
        }
    }

    var symbol: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .diary: return "book"
        case .achievements: return "trophy"
        case .customize: return "paintbrush"
        case .calendar: return "calendar"
        case .personality: return "brain.head.profile"
        case .bestiary: return "ladybug"
        case .album: return "photo.on.rectangle"
        case .molts: return "seal"
        }
    }
}

struct NestView: View {
    @ObservedObject var model: NestModel
    let settings: SettingsModel
    // Explicit State (not the @State macro) so the code builds with any SwiftUI toolchain.
    private let _section = State<NestSection?>(initialValue: .dashboard)
    private var section: NestSection? { get { _section.wrappedValue } nonmutating set { _section.wrappedValue = newValue } }

    var body: some View {
        NavigationSplitView {
            List(NestSection.allCases, selection: _section.projectedValue) { s in
                Label(s.title, systemImage: s.symbol).tag(s)
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 190)
        } detail: {
            Group {
                switch section ?? .dashboard {
                case .dashboard: DashboardView(model: model)
                case .diary: DiaryView(model: model)
                case .achievements: AchievementsView(model: model)
                case .customize: CustomizeView(nest: model, model: settings)
                case .calendar: PresenceCalendarView(model: model)
                case .personality: PersonalityView(model: model)
                case .bestiary: BestiaryView(model: model)
                case .album: AlbumView(model: model)
                case .molts: MoltsView(model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(minWidth: 820, minHeight: 560)
    }
}

/// Section scaffold with a large title.
struct SectionPage<Content: View>: View {
    let title: String
    let subtitle: String?
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.largeTitle.weight(.semibold))
                    if let subtitle { Text(subtitle).foregroundStyle(.secondary) }
                }
                content
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct Meter: View {
    let label: String
    let value: Double
    let tint: Color
    var caption: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label).font(.subheadline.weight(.medium))
                Spacer()
                Text(caption ?? "\(Int((value * 100).rounded())) %").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule().fill(tint.gradient).frame(width: max(4, g.size.width * value.clamped01))
                }
            }
            .frame(height: 7)
        }
        .accessibilityElement(children: .combine)
    }
}
