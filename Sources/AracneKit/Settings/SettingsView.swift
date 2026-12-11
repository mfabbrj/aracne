import SwiftUI
import SpiderCore

final class SettingsModel: ObservableObject {
    let controller: GameController
    @Published var settings: AppSettings {
        didSet { if settings != oldValue { controller.apply(settings: settings) } }
    }

    init(controller: GameController) {
        self.controller = controller
        settings = controller.settings
    }

    /// Re-reads settings (they may change from the menu bar or be corrected by the system).
    func reload() {
        let s = controller.settings
        if s != settings { settings = s }
    }

    func binding<T>(_ kp: WritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(get: { self.settings[keyPath: kp] }, set: { self.settings[keyPath: kp] = $0 })
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    // Explicit State (not the @State macro) so the code builds with any SwiftUI toolchain.
    private let _confirmErase = State<Bool>(initialValue: false)
    private var confirmErase: Bool { get { _confirmErase.wrappedValue } nonmutating set { _confirmErase.wrappedValue = newValue } }

    var body: some View {
        TabView {
            general.tabItem { Label("Generale", systemImage: "gearshape") }
            appearance.tabItem { Label("Aspetto", systemImage: "paintpalette") }
            behavior.tabItem { Label("Comportamento", systemImage: "figure.walk") }
            interaction.tabItem { Label("Interazione", systemImage: "cursorarrow.motionlines") }
            animation.tabItem { Label("Animazioni", systemImage: "wand.and.stars") }
            audio.tabItem { Label("Audio", systemImage: "speaker.wave.2") }
            privacy.tabItem { Label("Privacy", systemImage: "hand.raised") }
            performance.tabItem { Label("Prestazioni", systemImage: "bolt") }
            notifications.tabItem { Label("Notifiche", systemImage: "bell") }
        }
        .frame(width: 600, height: 430)
        .onAppear { model.reload() }
    }

    private func page<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        Form { c() }.formStyle(.grouped).padding(.vertical, 4)
    }

    private var general: some View {
        page {
            Section {
                Toggle("Mostra il ragno sul desktop", isOn: model.binding(\.spiderVisible))
                Toggle("Metti in pausa la simulazione", isOn: model.binding(\.paused))
                Toggle("Avvia Aracne all'accesso", isOn: model.binding(\.launchAtLogin))
                    .disabled(!LoginItem.isAvailable)
                    .help(LoginItem.isAvailable ? "" : "Disponibile solo quando Aracne è installata come app.")
            }
            Section("Dati") {
                LabeledContent("Cartella dati") {
                    Button("Mostra nel Finder") { NSWorkspace.shared.activateFileViewerSelecting([model.controller.env.dataDirectory]) }
                }
                Button("Elimina tutti i dati e ricomincia…", role: .destructive) { confirmErase = true }
                    .confirmationDialog("Eliminare il ragno, la collezione, le foto e la cronologia?", isPresented: _confirmErase.projectedValue) {
                        Button("Elimina tutto", role: .destructive) { model.controller.eraseAllDataAndRestart(); model.reload() }
                    } message: {
                        Text("L'operazione non si può annullare. Le impostazioni vengono mantenute.")
                    }
            }
        }
    }

    private var appearance: some View {
        page {
            Section {
                Picker("Stile del ragno", selection: model.binding(\.spiderStyle)) {
                    ForEach(SpiderStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Text("Colori, motivo, occhi e zampe si scelgono nel Nido, sezione Personalizza.")
                    .font(.caption).foregroundStyle(.secondary)
                LabeledSlider(title: "Dimensione del ragno", value: model.binding(\.spiderScale), range: 0.6...1.8, format: { "×\(String(format: "%.1f", $0))" })
                LabeledSlider(title: "Visibilità della ragnatela", value: model.binding(\.webOpacity), range: 0...1, format: { "\(Int($0 * 100)) %" })
                Toggle("Ombra realistica", isOn: model.binding(\.showShadow))
            }
            Section("Posizione") {
                Picker("Il ragno vive", selection: model.binding(\.layerMode)) {
                    Text("Sopra le finestre").tag(WindowLayerMode.aboveWindows)
                    Text("Sul desktop, dietro le finestre").tag(WindowLayerMode.desktop)
                }
                .pickerStyle(.radioGroup)
            }
        }
    }

    private var behavior: some View {
        page {
            Section {
                LabeledSlider(title: "Velocità di movimento", value: model.binding(\.movementSpeed), range: 0.5...1.6, format: { "×\(String(format: "%.1f", $0))" })
                Toggle("Costruisce la ragnatela", isOn: model.binding(\.webBuildingEnabled))
            }
            Section("Insetti") {
                Toggle("Fai comparire insetti", isOn: model.binding(\.insectsEnabled))
                LabeledSlider(title: "Frequenza di comparsa", value: model.binding(\.insectFrequency), range: 0.25...3, format: { "×\(String(format: "%.2g", $0))" })
                    .disabled(!model.settings.insectsEnabled)
            }
        }
    }

    private var interaction: some View {
        page {
            Section {
                Toggle("Reagisce al cursore", isOn: model.binding(\.cursorInteractionEnabled))
                LabeledSlider(title: "Reattività al cursore", value: model.binding(\.cursorSensitivity), range: 0...1, format: percent)
                    .disabled(!model.settings.cursorInteractionEnabled)
                LabeledSlider(title: "Intensità delle reazioni", value: model.binding(\.interactionIntensity), range: 0...1, format: percent)
            }
            Section {
                Toggle("Permetti di trascinarlo e sollevarlo", isOn: model.binding(\.draggingEnabled))
                Toggle("I fili si rompono trascinando il mouse sulla tela", isOn: model.binding(\.webBreakingEnabled))
            }
        }
    }

    private var animation: some View {
        page {
            Section {
                LabeledSlider(title: "Frequenza delle animazioni spontanee", value: model.binding(\.randomAnimationFrequency), range: 0...1, format: percent)
                Toggle("Micro-movimenti ricchi (pulizia, palpi, sguardi)", isOn: model.binding(\.smoothAnimations))
            }
        }
    }

    private var audio: some View {
        page {
            Section {
                Toggle("Suoni", isOn: model.binding(\.soundEnabled))
                LabeledSlider(title: "Volume", value: model.binding(\.soundVolume), range: 0...1, format: percent)
                    .disabled(!model.settings.soundEnabled)
            }
            Section {
                Text("Effetti discreti generati in tempo reale: passi, seta, catture, muta. Disattivati, il motore audio resta spento.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var privacy: some View {
        page {
            Section {
                Toggle("Modalità privacy", isOn: model.binding(\.privacyMode))
                Text("Disattiva qualsiasi percezione del desktop. Il ragno vede solo il cursore.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("Percezione") {
                Toggle("Percepisce la posizione delle finestre", isOn: model.binding(\.windowAwareness))
                    .disabled(model.settings.privacyMode)
                Toggle("Percepisce quando sei inattivo", isOn: model.binding(\.idleDetection))
                    .disabled(model.settings.privacyMode)
            }
            Section {
                Text("Aracne legge solo la geometria delle finestre (posizione e dimensione), mai titoli né contenuti, e non cattura mai lo schermo. Non registra i tasti. Tutti i dati restano su questo Mac: nessun account, nessun server, nessuna telemetria.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var performance: some View {
        page {
            Section {
                Picker("Consumo energetico", selection: model.binding(\.energyMode)) {
                    Text("Risparmio (max 30 fps)").tag(EnergyMode.saver)
                    Text("Bilanciato (max 60 fps)").tag(EnergyMode.balanced)
                    Text("Qualità (fino a 120 fps)").tag(EnergyMode.quality)
                }
                .pickerStyle(.radioGroup)
                Text("Il frame rate scende da solo quando il ragno riposa, e il rendering si ferma quando non è visibile.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("Schermo intero") {
                Toggle("Nascondi il ragno quando un'app è a schermo intero", isOn: model.binding(\.autoHideInFullscreen))
                Text("Vale per app, presentazioni, video e giochi a schermo intero. Ricompare quando torna il desktop.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var notifications: some View {
        page {
            Section {
                Toggle("Notifiche", isOn: model.binding(\.notificationsEnabled))
                Toggle("Nuovo livello", isOn: model.binding(\.notifyLevelUp)).disabled(!model.settings.notificationsEnabled)
                Toggle("Muta completata", isOn: model.binding(\.notifyMolt)).disabled(!model.settings.notificationsEnabled)
                Toggle("Nuova specie catturata", isOn: model.binding(\.notifyNewSpecies)).disabled(!model.settings.notificationsEnabled)
            }
        }
    }

    private func percent(_ v: Double) -> String { "\(Int((v * 100).rounded())) %" }
}

struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let format: (Double) -> String

    var body: some View {
        LabeledContent(title) {
            HStack {
                Slider(value: $value, in: range).frame(minWidth: 180)
                Text(format(value)).monospacedDigit().foregroundStyle(.secondary).frame(width: 52, alignment: .trailing)
            }
        }
    }
}
