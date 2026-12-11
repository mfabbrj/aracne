import SwiftUI
import SpiderCore

struct BestiaryView: View {
    @ObservedObject var model: NestModel

    var body: some View {
        let found = model.save.bestiary.values.filter(\.isDiscovered).count
        SectionPage(title: "Bestiario", subtitle: "\(found) specie scoperte su \(InsectSpecies.allCases.count). Le specie non ancora catturate appaiono come sagome.") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 14)], spacing: 14) {
                ForEach(InsectSpecies.allCases, id: \.self) { s in
                    let e = model.save.entry(for: s)
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                if let img = model.insectImage(s, silhouette: !e.isDiscovered) {
                                    Image(nsImage: img).resizable().scaledToFit().frame(width: 72, height: 72)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(e.isDiscovered ? s.displayName : "???").font(.headline)
                                    Text(e.isDiscovered ? s.scientificName : "Specie sconosciuta").font(.caption).italic().foregroundStyle(.secondary)
                                    Text(s.rarity.localizedName).font(.caption.weight(.semibold))
                                        .foregroundStyle(rarityColor(s.rarity))
                                }
                            }
                            if e.isDiscovered {
                                Text(s.speciesDescription).font(.callout).fixedSize(horizontal: false, vertical: true)
                                Divider()
                                HStack {
                                    Label("\(e.captures)", systemImage: "scope").help("Catture")
                                    Spacer()
                                    if let d = e.firstCapture { Text("Prima: \(Format.date(d))").font(.caption).foregroundStyle(.secondary) }
                                }
                            } else {
                                Text(e.encounters > 0 ? "Avvistato \(e.encounters) volte, mai catturato." : "Non ancora incontrato.")
                                    .font(.callout).foregroundStyle(.secondary)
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
        }
    }
}

struct AlbumView: View {
    @ObservedObject var model: NestModel
    // Explicit State (not the @State macro) so the code builds with any SwiftUI toolchain.
    private let _selected = State<PhotoRecord?>(initialValue: nil)
    private var selected: PhotoRecord? { get { _selected.wrappedValue } nonmutating set { _selected.wrappedValue = newValue } }

    var body: some View {
        SectionPage(title: "Album fotografico", subtitle: "Le foto ritraggono solo il ragno, la sua tela e le sue prede: mai il contenuto del desktop.") {
            HStack {
                Button { model.takePhoto() } label: { Label("Scatta una foto", systemImage: "camera") }
                    .buttonStyle(.borderedProminent)
                Button { model.reveal(model.media.photosURL) } label: { Label("Mostra cartella", systemImage: "folder") }
                Spacer()
                Text("\(model.save.photos.count) foto").foregroundStyle(.secondary)
            }
            if model.save.photos.isEmpty {
                Card {
                    Text("L'album si riempirà da solo nei momenti speciali — prima cattura di una specie, muta, nuovo livello, nuova ragnatela — oppure con i tuoi scatti.")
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
                Text("\(p.reason.localizedName) · Livello \(p.level) · \(Format.dateTime(p.date))").foregroundStyle(.secondary)
                HStack {
                    Button("Mostra nel Finder") { model.reveal(model.media.photoURL(p)) }
                    Button("Elimina", role: .destructive) { model.delete(p); selected = nil }
                    Spacer()
                    Button("Chiudi") { selected = nil }.keyboardShortcut(.defaultAction)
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
        SectionPage(title: "Collezione delle mute", subtitle: "Ogni esoscheletro abbandonato racconta una tappa della crescita.") {
            Card {
                HStack {
                    Image(systemName: "arrow.up.forward.circle")
                    Text(s.pendingMolt ? "Prossima muta: imminente." : "Prossima muta al livello \(next) (ora livello \(s.level)).")
                    Spacer()
                    Text("Dimensione attuale ×\(String(format: "%.2f", s.growth))").foregroundStyle(.secondary)
                }
            }
            if model.save.molts.isEmpty {
                Card { Text("Nessuna muta ancora: la prima avverrà al livello \(Progression.moltLevel(forMolt: 1)).").foregroundStyle(.secondary) }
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
                                    Text("Muta n° \(m.moltNumber)").font(.headline)
                                    Text(m.materialName).font(.callout)
                                    Text("Livello \(m.level) · taglia ×\(String(format: "%.2f", m.sizeFactor))").font(.caption).foregroundStyle(.secondary)
                                    Text("\(Format.date(m.date)) · età \(Format.duration(m.ageSecondsAtMolt))").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
