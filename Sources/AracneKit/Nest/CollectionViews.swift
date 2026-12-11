import SwiftUI
import SpiderCore

struct BestiaryView: View {
    @ObservedObject var model: NestModel

    var body: some View {
        let found = model.save.bestiary.values.filter(\.isDiscovered).count
        SectionPage(title: tr("Bestiario", "Bestiary"), subtitle: tr("\(found) specie scoperte su \(InsectSpecies.prey.count). Le specie non ancora catturate appaiono come sagome.", "\(found) of \(InsectSpecies.prey.count) species found. Species not caught yet appear as silhouettes.")) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 14)], spacing: 14) {
                ForEach(InsectSpecies.prey, id: \.self) { s in
                    let e = model.save.entry(for: s)
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                if let img = model.insectImage(s, silhouette: !e.isDiscovered) {
                                    Image(nsImage: img).resizable().scaledToFit().frame(width: 72, height: 72)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(e.isDiscovered ? s.displayName : "???").font(.headline)
                                    Text(e.isDiscovered ? s.scientificName : tr("Specie sconosciuta", "Unknown species")).font(.caption).italic().foregroundStyle(.secondary)
                                    Text(s.rarity.localizedName).font(.caption.weight(.semibold))
                                        .foregroundStyle(rarityColor(s.rarity))
                                }
                            }
                            if e.isDiscovered {
                                Text(s.speciesDescription).font(.callout).fixedSize(horizontal: false, vertical: true)
                                Divider()
                                HStack {
                                    Label("\(e.captures)", systemImage: "scope").help(tr("Catture", "Catches"))
                                    Spacer()
                                    if let d = e.firstCapture { Text(tr("Prima: ", "First: ") + Format.date(d)).font(.caption).foregroundStyle(.secondary) }
                                }
                            } else {
                                Text(e.encounters > 0 ? tr("Avvistato \(e.encounters) volte, mai catturato.", "Seen \(e.encounters) times, never caught.") : tr("Non ancora incontrato.", "Not met yet."))
                                    .font(.callout).foregroundStyle(.secondary)
                                if let hint = s.appearanceHint {
                                    Label(hint, systemImage: "moon.stars").font(.caption).foregroundStyle(.purple)
                                }
                            }
                        }
                    }
                }
            }
            Text(tr("Amici in visita", "Friendly visitors")).font(.title2.weight(.semibold)).padding(.top, 8)
            Text(tr("Non si mangiano: passano di rado a trovare il ragno, di giorno e fuori dall'inverno.",
                    "Not food: now and then they drop by to see the spider, by day and outside winter."))
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 14)], spacing: 14) {
                ForEach(InsectSpecies.friends, id: \.self) { s in
                    let n = model.save.visits?[s] ?? 0
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                if let img = model.insectImage(s, silhouette: n == 0) {
                                    Image(nsImage: img).resizable().scaledToFit().frame(width: 72, height: 72)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(n > 0 ? s.displayName : "???").font(.headline)
                                    Text(n > 0 ? s.scientificName : tr("Visitatore sconosciuto", "Unknown visitor")).font(.caption).italic().foregroundStyle(.secondary)
                                    Label(tr("Amico", "Friend"), systemImage: "heart").font(.caption.weight(.semibold)).foregroundStyle(.pink)
                                }
                            }
                            if n > 0 {
                                Text(s.speciesDescription).font(.callout).fixedSize(horizontal: false, vertical: true)
                                Divider()
                                Label(tr("\(n) \(n == 1 ? "visita" : "visite")", "\(n) \(n == 1 ? "visit" : "visits")"), systemImage: "heart.circle")
                            } else {
                                Text(tr("Non è ancora passato.", "Has not visited yet.")).font(.callout).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func rarityColor(_ r: Rarity) -> Color {
        switch r {
        case .common: return .secondary
        case .uncommon: return .green
        case .rare: return .blue
        case .veryRare: return .orange
        case .event: return .purple
        }
    }
}

struct AlbumView: View {
    @ObservedObject var model: NestModel
    // Explicit State (not the @State macro) so the code builds with any SwiftUI toolchain.
    private let _selected = State<PhotoRecord?>(initialValue: nil)
    private var selected: PhotoRecord? { get { _selected.wrappedValue } nonmutating set { _selected.wrappedValue = newValue } }

    var body: some View {
        SectionPage(title: tr("Album fotografico", "Photo album"), subtitle: tr("Le foto ritraggono solo il ragno, la sua tela e le sue prede: mai il contenuto del desktop.", "Photos only show the spider, its web and its prey: never what is on your desktop.")) {
            HStack {
                Button { model.takePhoto() } label: { Label(tr("Scatta una foto", "Take a photo"), systemImage: "camera") }
                    .buttonStyle(.borderedProminent)
                Button { model.reveal(model.media.photosURL) } label: { Label(tr("Mostra cartella", "Show folder"), systemImage: "folder") }
                Spacer()
                Text(tr("\(model.save.photos.count) foto", "\(model.save.photos.count) photos")).foregroundStyle(.secondary)
            }
            if model.save.photos.isEmpty {
                Card {
                    Text(tr("L'album si riempirà da solo nei momenti speciali — prima cattura di una specie, muta, nuovo livello, nuova ragnatela — oppure con i tuoi scatti.", "The album fills up by itself at special moments (first catch of a species, molt, new level, new web) or with your own shots."))
                        .foregroundStyle(.secondary)
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 12)], spacing: 12) {
                    ForEach(model.save.photos.reversed()) { p in
                        Button { selected = p } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                PhotoThumb(url: model.media.photoURL(p), library: model.media)
                                    .frame(height: 150)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                Text(p.caption).font(.callout.weight(.medium)).lineLimit(1)
                                Text("\(p.reason.localizedName) · \(Format.dateTime(p.date))").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .sheet(item: _selected.projectedValue) { p in
            VStack(alignment: .leading, spacing: 12) {
                PhotoThumb(url: model.media.photoURL(p), library: model.media)
                    .frame(width: 640, height: 480)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                Text(p.caption).font(.title3.weight(.semibold))
                Text("\(p.reason.localizedName) · \(tr("Livello", "Level")) \(p.level) · \(Format.dateTime(p.date))").foregroundStyle(.secondary)
                HStack {
                    Button(tr("Mostra nel Finder", "Show in Finder")) { model.reveal(model.media.photoURL(p)) }
                    Button(tr("Elimina", "Delete"), role: .destructive) { model.delete(p); selected = nil }
                    Spacer()
                    Button(tr("Chiudi", "Close")) { selected = nil }.keyboardShortcut(.defaultAction)
                }
            }
            .padding(20)
        }
    }
}

struct PhotoThumb: View {
    let url: URL
    let library: MediaLibrary
    var body: some View {
        if let img = library.image(at: url) {
            Image(nsImage: img).resizable().scaledToFill()
        } else {
            Rectangle().fill(.quaternary).overlay(Image(systemName: "photo").foregroundStyle(.secondary))
        }
    }
}

struct MoltsView: View {
    @ObservedObject var model: NestModel

    var body: some View {
        let s = model.save.spider
        let next = Progression.moltLevel(forMolt: s.moltCount + 1)
        SectionPage(title: tr("Collezione delle mute", "Molt collection"), subtitle: tr("Ogni esoscheletro abbandonato racconta una tappa della crescita.", "Every shed exoskeleton tells a stage of growth.")) {
            Card {
                HStack {
                    Image(systemName: "arrow.up.forward.circle")
                    Text(s.pendingMolt ? tr("Prossima muta: imminente.", "Next molt: any moment now.") : tr("Prossima muta al livello \(next) (ora livello \(s.level)).", "Next molt at level \(next) (now level \(s.level))."))
                    Spacer()
                    Text(tr("Dimensione attuale", "Current size") + " ×\(String(format: "%.2f", s.growth))").foregroundStyle(.secondary)
                }
            }
            if model.save.molts.isEmpty {
                Card { Text(tr("Nessuna muta ancora: la prima avverrà al livello \(Progression.moltLevel(forMolt: 1)).", "No molts yet: the first one comes at level \(Progression.moltLevel(forMolt: 1)).")).foregroundStyle(.secondary) }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12)], spacing: 12) {
                    ForEach(model.save.molts.reversed()) { m in
                        Card {
                            HStack(spacing: 14) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.2))
                                    if let f = m.imageFile, let img = model.media.image(at: model.media.moltURL(f)) {
                                        Image(nsImage: img).resizable().scaledToFit().padding(4)
                                    }
                                }
                                .frame(width: 96, height: 96)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(tr("Muta n° \(m.moltNumber)", "Molt #\(m.moltNumber)")).font(.headline)
                                    Text(m.materialName).font(.callout)
                                    Text(tr("Livello", "Level") + " \(m.level) · " + tr("taglia", "size") + " ×\(String(format: "%.2f", m.sizeFactor))").font(.caption).foregroundStyle(.secondary)
                                    Text("\(Format.date(m.date)) · " + tr("età", "age") + " \(Format.duration(m.ageSecondsAtMolt))").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
