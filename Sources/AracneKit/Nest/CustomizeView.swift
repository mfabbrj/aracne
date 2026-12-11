import SwiftUI
import SpiderCore
import SpiderRender

extension SpiderStyle {
    var title: String {
        switch self {
        case .pixel: return tr("Pixel", "Pixel")
        case .cute: return tr("Morbido", "Smooth")
        case .realistic: return tr("Realistico", "Realistic")
        }
    }
}

extension SpiderPattern {
    var title: String {
        switch self {
        case .none: return tr("Nessuno", "None")
        case .spots: return tr("Puntini", "Spots")
        case .stripes: return tr("Strisce", "Stripes")
        case .chevrons: return tr("Frecce", "Chevrons")
        case .heart: return tr("Cuore", "Heart")
        }
    }
}

extension EyeSize {
    var title: String {
        switch self {
        case .small: return tr("Piccoli", "Small")
        case .medium: return tr("Medi", "Medium")
        case .large: return tr("Grandi", "Large")
        }
    }
}

struct CustomizeView: View {
    @ObservedObject var nest: NestModel
    @ObservedObject var model: SettingsModel

    private var stylised: Bool { model.settings.spiderStyle != .realistic }

    var body: some View {
        SectionPage(title: tr("Personalizza", "Customize"), subtitle: tr("Scegli l'aspetto del ragno: le modifiche si vedono subito sul desktop.", "Choose how your spider looks: changes show up on the desktop right away.")) {
            HStack(alignment: .top, spacing: 24) {
                preview
                VStack(alignment: .leading, spacing: 16) {
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(tr("Stile", "Style")).font(.headline)
                            Picker(tr("Stile", "Style"), selection: model.binding(\.spiderStyle)) {
                                ForEach(SpiderStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            if model.settings.spiderStyle == .pixel {
                                LabeledSlider(title: tr("Grandezza dei pixel", "Pixel size"), value: model.binding(\.look.pixelSize), range: 0.5...3,
                                              format: { "\(String(format: "%.1f", $0)) pt" })
                            }
                            if !stylised {
                                Text(tr("Lo stile realistico ha colori e disegni naturali che cambiano con le mute.", "The realistic style has natural colours and markings that change with each molt."))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Card { colors }.disabled(!stylised).opacity(stylised ? 1 : 0.5)
                    Card { shape }.disabled(!stylised).opacity(stylised ? 1 : 0.5)
                    HStack {
                        Spacer()
                        Button(tr("Ripristina aspetto predefinito", "Restore default look")) { model.settings.look = SpiderLook() }
                    }
                }
                .frame(maxWidth: 420)
            }
        }
        .onAppear { model.reload() }
    }

    private var preview: some View {
        let s = model.settings
        let pose = SceneRenderer.standingPose(seed: nest.save.spider.appearanceSeed, moltCount: nest.save.spider.moltCount,
                                              scale: 1.6, style: s.spiderStyle, look: s.look)
        let img = SceneRenderer.image(of: pose, pixelSize: 520).map { NSImage(cgImage: $0, size: NSSize(width: 260, height: 260)) }
        return VStack(spacing: 8) {
            Group {
                if let img { Image(nsImage: img).interpolation(.none) } else { Color.clear }
            }
            .frame(width: 260, height: 260)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            Text(nest.displayName).font(.headline)
        }
    }

    private var colors: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("Colori", "Colours")).font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(64), spacing: 8), count: 5), alignment: .leading, spacing: 8) {
                swatch(index: -1)
                ForEach(0..<SpiderPalettes.count, id: \.self) { swatch(index: $0) }
            }
            Picker(tr("Motivo", "Pattern"), selection: model.binding(\.look.pattern)) {
                ForEach(SpiderPattern.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            Toggle(tr("Contorno scuro", "Dark outline"), isOn: model.binding(\.look.outline))
            Toggle(tr("Guance colorate", "Rosy cheeks"), isOn: model.binding(\.look.blush))
        }
    }

    private var shape: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("Forma", "Shape")).font(.headline)
            Picker(tr("Occhi", "Eyes"), selection: model.binding(\.look.eyeSize)) {
                ForEach(EyeSize.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            LabeledSlider(title: tr("Lunghezza delle zampe", "Leg length"), value: model.binding(\.look.legLength), range: 0.75...1.1,
                          format: { "\(Int(($0 * 100).rounded())) %" })
            LabeledSlider(title: tr("Corporatura", "Build"), value: model.binding(\.look.chubbiness), range: 0.9...1.2,
                          format: { "\(Int(($0 * 100).rounded())) %" })
        }
    }

    private func swatch(index: Int) -> some View {
        let auto = index < 0
        let i = auto ? SpiderPalettes.automaticIndex(seed: nest.save.spider.appearanceSeed) : index
        let c = SpiderPalettes.colors(i)
        let selected = model.settings.look.paletteIndex == index
        let locked = !auto && !Achievements.isPaletteUnlocked(index, in: nest.save)
        let unlockHint = Achievements.unlocking(palette: index).map { tr("Si sblocca con il traguardo «\($0.title)»: ", "Unlocked by the achievement “\($0.title)”: ") + $0.detail } ?? ""
        return Button {
            if !locked { model.settings.look.paletteIndex = index }
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    Circle().fill(color(c.body))
                    Circle().fill(color(c.accent)).frame(width: 12, height: 12).offset(x: 8, y: 8)
                    if auto { Image(systemName: "dice").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white) }
                    if locked {
                        Circle().fill(Color.black.opacity(0.45))
                        Image(systemName: "lock.fill").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                    }
                }
                .frame(width: 32, height: 32)
                .overlay(Circle().stroke(selected ? Color.accentColor : color(c.outline), lineWidth: selected ? 3 : 1.5))
                Text(auto ? tr("Automatico", "Automatic") : SpiderPalettes.name(index)).font(.caption2).lineLimit(1)
            }
            .frame(width: 64)
        }
        .buttonStyle(.plain)
        .help(locked ? unlockHint : "")
        .accessibilityLabel(auto ? tr("Colori automatici", "Automatic colours") : tr("Colori ", "Colours ") + SpiderPalettes.name(index) + (locked ? tr(", bloccato", ", locked") : ""))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func color(_ c: RGBA) -> Color { Color(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: c.a) }
}
