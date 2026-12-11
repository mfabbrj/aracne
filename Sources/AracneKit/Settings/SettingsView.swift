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

    enum Pane: String, CaseIterable, Identifiable {
        case general, appearance, behavior, interaction, animation, audio, privacy, performance, notifications, about
        var id: String { rawValue }
        var title: String {
            switch self {
            case .general: return tr("Generale", "General")
            case .appearance: return tr("Aspetto", "Appearance")
            case .behavior: return tr("Comportamento", "Behaviour")
            case .interaction: return tr("Interazione", "Interaction")
            case .animation: return tr("Animazioni", "Animation")
            case .audio: return "Audio"
            case .privacy: return "Privacy"
            case .performance: return tr("Prestazioni", "Performance")
            case .notifications: return tr("Notifiche", "Notifications")
            case .about: return tr("Informazioni", "About")
            }
        }
        var symbol: String {
            switch self {
            case .general: return "gearshape"
            case .appearance: return "paintpalette"
            case .behavior: return "figure.walk"
            case .interaction: return "cursorarrow.motionlines"
            case .animation: return "wand.and.stars"
            case .audio: return "speaker.wave.2"
            case .privacy: return "hand.raised"
            case .performance: return "bolt"
            case .notifications: return "bell"
            case .about: return "info.circle"
            }
        }
    }

    private let _pane = State<Pane?>(initialValue: .general)

    var body: some View {
        HStack(spacing: 0) {
            // Plain buttons rather than List(selection:), which ignored clicks in this window.
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Pane.allCases) { p in
                    let on = (_pane.wrappedValue ?? .general) == p
                    Button { _pane.wrappedValue = p } label: {
                        HStack(spacing: 8) {
                            Image(systemName: p.symbol).frame(width: 18)
                            Text(p.title)
                        }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .foregroundStyle(on ? Color.white : Color.primary)
                            .background(RoundedRectangle(cornerRadius: 6).fill(on ? Color.accentColor : Color.clear))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(10)
            .frame(width: 190)
            .background(Color(nsColor: .underPageBackgroundColor))
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                Text((_pane.wrappedValue ?? .general).title)
                    .font(.title2.weight(.semibold))
                    .padding(.horizontal, 20).padding(.top, 14)
                content(_pane.wrappedValue ?? .general)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(width: 760, height: 500)
        .onAppear { model.reload() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in model.reload() }
    }

    @ViewBuilder private func content(_ p: Pane) -> some View {
        switch p {
        case .general: general
        case .appearance: appearance
        case .behavior: behavior
        case .interaction: interaction
        case .animation: animation
        case .audio: audio
        case .privacy: privacy
        case .performance: performance
        case .notifications: notifications
        case .about: about
        }
    }

    private func page<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        Form { c() }.formStyle(.grouped).padding(.vertical, 4)
    }

    private var general: some View {
        page {
            Section {
                Toggle(tr("Mostra il ragno sul desktop", "Show the spider on the desktop"), isOn: model.binding(\.spiderVisible))
                Toggle(tr("Metti in pausa la simulazione", "Pause the simulation"), isOn: model.binding(\.paused))
                Toggle(tr("Avvia Aracne all'accesso", "Open Aracne at login"), isOn: model.binding(\.launchAtLogin))
                    .disabled(!LoginItem.isAvailable)
                    .help(LoginItem.isAvailable ? "" : tr("Disponibile solo quando Aracne è installata come app.", "Only available when Aracne is installed as an app."))
                Picker(tr("Lingua", "Language"), selection: model.binding(\.language)) {
                    Text(tr("Come il sistema", "Same as the system")).tag(AppLanguage.system)
                    Text("Italiano").tag(AppLanguage.italian)
                    Text("English").tag(AppLanguage.english)
                }
            }
            Section(tr("Dati", "Data")) {
                LabeledContent(tr("Cartella dati", "Data folder")) {
                    Button(tr("Mostra nel Finder", "Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([model.controller.env.dataDirectory]) }
                }
                Button(tr("Elimina tutti i dati e ricomincia…", "Delete all data and start over…"), role: .destructive) { confirmErase = true }
                    .confirmationDialog(tr("Eliminare il ragno, la collezione, le foto e la cronologia?", "Delete the spider, the collection, the photos and the history?"), isPresented: _confirmErase.projectedValue) {
                        Button(tr("Elimina tutto", "Delete everything"), role: .destructive) { model.controller.eraseAllDataAndRestart(); model.reload() }
                    } message: {
                        Text(tr("L'operazione non si può annullare. Le impostazioni vengono mantenute.", "This cannot be undone. Settings are kept."))
                    }
            }
        }
    }

    private var appearance: some View {
        page {
            Section {
                Picker(tr("Stile del ragno", "Spider style"), selection: model.binding(\.spiderStyle)) {
                    ForEach(SpiderStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Text(tr("Colori, motivo, occhi e zampe si scelgono nella Tana, sezione Personalizza.",
                        "Colours, pattern, eyes and legs are chosen in the Den, Customize section."))
                    .font(.caption).foregroundStyle(.secondary)
                LabeledSlider(title: tr("Dimensione del ragno", "Spider size"), value: model.binding(\.spiderScale), range: 0.6...1.8, format: { "×\(String(format: "%.1f", $0))" })
                LabeledSlider(title: tr("Visibilità della ragnatela", "Web visibility"), value: model.binding(\.webOpacity), range: 0...1, format: { "\(Int($0 * 100)) %" })
                Toggle(tr("Ombra realistica", "Realistic shadow"), isOn: model.binding(\.showShadow))
            }
            Section(tr("Posizione", "Position")) {
                Picker(tr("Il ragno vive", "The spider lives"), selection: model.binding(\.layerMode)) {
                    Text(tr("Sopra le finestre", "Above windows")).tag(WindowLayerMode.aboveWindows)
                    Text(tr("Sul desktop, dietro le finestre", "On the desktop, behind windows")).tag(WindowLayerMode.desktop)
                }
                .pickerStyle(.radioGroup)
            }
            Section(tr("Monitor", "Displays")) {
                Picker(tr("Il ragno, la ragnatela e gli insetti stanno", "The spider, its web and the insects stay on"), selection: displaySelection) {
                    Text(tr("Su tutti i monitor", "All displays")).tag("all")
                    Text(tr("Solo sul monitor principale", "The main display only")).tag("main")
                    ForEach(NSScreen.screens, id: \.displayID) { screen in
                        Text(tr("Solo su: ", "Only on: ") + screen.localizedName).tag("id:\(screen.displayID)")
                    }
                    if model.settings.displayMode == .specific && !NSScreen.screens.contains(where: { $0.displayID == model.settings.displayID }) {
                        Text(tr("Monitor scelto (ora non collegato)", "Chosen display (not connected now)")).tag("id:\(model.settings.displayID)")
                    }
                }
                Text(tr("Se un monitor viene scollegato, ragno, ragnatela e mute si spostano sul monitor rimasto, nello stesso angolo. Quando lo ricolleghi tornano a usare il monitor scelto.",
                        "If a display is disconnected, the spider, its web and its molts move to the remaining display, in the same corner. When you reconnect it they go back to the chosen display."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var displaySelection: Binding<String> {
        Binding(get: {
            let s = model.settings
            switch s.displayMode {
            case .all: return "all"
            case .main: return "main"
            case .specific: return "id:\(s.displayID)"
            }
        }, set: { v in
            if v == "all" { model.settings.displayMode = .all }
            else if v == "main" { model.settings.displayMode = .main }
            else if let id = UInt32(v.dropFirst(3)) { model.settings.displayID = id; model.settings.displayMode = .specific }
        })
    }

    private var behavior: some View {
        page {
            Section {
                LabeledSlider(title: tr("Velocità di movimento", "Movement speed"), value: model.binding(\.movementSpeed), range: 0.5...1.6, format: { "×\(String(format: "%.1f", $0))" })
                Toggle(tr("Costruisce la ragnatela", "Builds webs"), isOn: model.binding(\.webBuildingEnabled))
                Toggle(tr("Decora la tela (zig-zag, a volte una parola)", "Decorates its web (zigzags, sometimes a word)"), isOn: model.binding(\.webDecorations))
                    .disabled(!model.settings.webBuildingEnabled)
                Toggle(tr("Lascia sottili fili di seta dove cammina", "Leaves faint silk lines where it walks"), isOn: model.binding(\.showTrails))
            }
            Section(tr("Pause", "Breaks")) {
                Toggle(tr("Ricordami di fare una pausa", "Remind me to take a break"), isOn: model.binding(\.breakReminder))
                    .disabled(!model.settings.sensesIdle)
                Stepper(value: model.binding(\.breakMinutes), in: 20...120, step: 5) {
                    Text(tr("Dopo \(model.settings.breakMinutes) minuti di lavoro continuo", "After \(model.settings.breakMinutes) minutes of continuous work"))
                }
                .disabled(!model.settings.breakReminder || !model.settings.sensesIdle)
                Text(tr("Il ragno scende appeso a un filo davanti alla finestra che stai usando. Se ti allontani dal computer risale da solo. Serve il rilevamento dell'inattività.",
                        "The spider lowers itself on a thread in front of the window you are using. If you step away from the computer it climbs back up. Needs idle detection."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section(tr("Coinquilino", "Lodger")) {
                Toggle(tr("Un secondo ragno vive sul desktop", "A second spider lives on the desktop"), isOn: model.binding(\.companionEnabled))
                Text(tr("Ha nome, colori e carattere propri e tesse la sua tela. Vive degli avanzi, quindi non caccia. Quando incontra il tuo ragno difendono il territorio: uno tiene la posizione, l'altro si ritira.",
                        "It has its own name, colours and character and spins its own web. It lives on leftovers, so it does not hunt. When it meets your spider they defend their territory: one stands its ground, the other backs off."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section(tr("Insetti", "Insects")) {
                Toggle(tr("Fai comparire insetti", "Let insects appear"), isOn: model.binding(\.insectsEnabled))
                LabeledSlider(title: tr("Frequenza di comparsa", "Spawn frequency"), value: model.binding(\.insectFrequency), range: 0.25...3, format: { "×\(String(format: "%.2g", $0))" })
                    .disabled(!model.settings.insectsEnabled)
            }
        }
    }

    private var interaction: some View {
        page {
            Section {
                Toggle(tr("Reagisce al cursore", "Reacts to the cursor"), isOn: model.binding(\.cursorInteractionEnabled))
                LabeledSlider(title: tr("Reattività al cursore", "Cursor sensitivity"), value: model.binding(\.cursorSensitivity), range: 0...1, format: percent)
                    .disabled(!model.settings.cursorInteractionEnabled)
                LabeledSlider(title: tr("Intensità delle reazioni", "Reaction intensity"), value: model.binding(\.interactionIntensity), range: 0...1, format: percent)
            }
            Section {
                Toggle(tr("Permetti di trascinarlo e sollevarlo", "Allow picking it up and dragging it"), isOn: model.binding(\.draggingEnabled))
                Toggle(tr("I fili si rompono trascinando il mouse sulla tela", "Dragging the mouse across the web breaks threads"), isOn: model.binding(\.webBreakingEnabled))
                Toggle(tr("Prendi gli insetti con il mouse per imboccarlo", "Pick up insects with the mouse to feed it"), isOn: model.binding(\.preyHandlingEnabled))
            }
        }
    }

    private var animation: some View {
        page {
            Section {
                LabeledSlider(title: tr("Frequenza delle animazioni spontanee", "Spontaneous animation frequency"), value: model.binding(\.randomAnimationFrequency), range: 0...1, format: percent)
                Toggle(tr("Micro-movimenti ricchi (pulizia, palpi, sguardi)", "Rich micro-movements (grooming, palps, glances)"), isOn: model.binding(\.smoothAnimations))
            }
        }
    }

    private var audio: some View {
        page {
            Section {
                Toggle(tr("Suoni", "Sounds"), isOn: model.binding(\.soundEnabled))
                LabeledSlider(title: tr("Volume", "Volume"), value: model.binding(\.soundVolume), range: 0...1, format: percent)
                    .disabled(!model.settings.soundEnabled)
            }
            Section {
                Text(tr("Effetti discreti generati in tempo reale: passi, seta, catture, muta. Disattivati, il motore audio resta spento.", "Subtle effects generated in real time: steps, silk, catches, molting. When off, the audio engine stays off."))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var privacy: some View {
        page {
            Section {
                Toggle(tr("Modalità privacy", "Privacy mode"), isOn: model.binding(\.privacyMode))
                Text(tr("Disattiva qualsiasi percezione del desktop. Il ragno vede solo il cursore.", "Turns off all desktop sensing. The spider only sees the cursor."))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section(tr("Percezione", "Sensing")) {
                Toggle(tr("Percepisce la posizione delle finestre", "Senses where windows are"), isOn: model.binding(\.windowAwareness))
                    .disabled(model.settings.privacyMode)
                Toggle(tr("Percepisce quando sei inattivo", "Senses when you are idle"), isOn: model.binding(\.idleDetection))
                    .disabled(model.settings.privacyMode)
            }
            Section {
                Text(tr("Aracne legge solo la geometria delle finestre (posizione e dimensione), mai titoli né contenuti, e non cattura mai lo schermo. Non registra i tasti. Tutti i dati restano su questo Mac: nessun account, nessun server, nessuna telemetria.", "Aracne only reads window geometry (position and size), never titles or contents, and never captures the screen. It does not record keystrokes. All data stays on this Mac: no account, no server, no telemetry."))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var performance: some View {
        page {
            Section {
                Picker(tr("Consumo energetico", "Energy use"), selection: model.binding(\.energyMode)) {
                    Text(tr("Risparmio (max 30 fps)", "Saver (up to 30 fps)")).tag(EnergyMode.saver)
                    Text(tr("Bilanciato (max 60 fps)", "Balanced (up to 60 fps)")).tag(EnergyMode.balanced)
                    Text(tr("Qualità (fino a 120 fps)", "Quality (up to 120 fps)")).tag(EnergyMode.quality)
                }
                .pickerStyle(.radioGroup)
                Text(tr("Il frame rate scende da solo quando il ragno riposa, e il rendering si ferma quando non è visibile.", "The frame rate drops by itself while the spider rests, and rendering stops when it is not visible."))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section(tr("Schermo intero", "Full screen")) {
                Toggle(tr("Nascondi il ragno quando un'app è a schermo intero", "Hide the spider when an app is full screen"), isOn: model.binding(\.autoHideInFullscreen))
                Text(tr("Vale per app, presentazioni, video e giochi a schermo intero. Ricompare quando torna il desktop.", "Applies to full-screen apps, presentations, videos and games. It comes back with the desktop."))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var notifications: some View {
        page {
            Section {
                Toggle(tr("Notifiche", "Notifications"), isOn: model.binding(\.notificationsEnabled))
                Toggle(tr("Nuovo livello", "New level"), isOn: model.binding(\.notifyLevelUp)).disabled(!model.settings.notificationsEnabled)
                Toggle(tr("Muta completata", "Molt completed"), isOn: model.binding(\.notifyMolt)).disabled(!model.settings.notificationsEnabled)
                Toggle(tr("Nuova specie catturata", "New species caught"), isOn: model.binding(\.notifyNewSpecies)).disabled(!model.settings.notificationsEnabled)
                Toggle(tr("Ha molta fame", "Very hungry"), isOn: model.binding(\.notifyHunger)).disabled(!model.settings.notificationsEnabled)
            }
        }
    }

    private var about: some View {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "dev"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return page {
            Section {
                HStack(spacing: 16) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Aracne").font(.title.weight(.semibold))
                        Text(tr("Versione \(version) (build \(build))", "Version \(version) (build \(build))"))
                            .foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }
                .padding(.vertical, 6)
            }
            Section(tr("Autore", "Author")) {
                LabeledContent(tr("Creato da", "Made by"), value: "Manuel Fabbri")
                LabeledContent(tr("Sito", "Website")) {
                    Link("www.manuelfabbri.it", destination: URL(string: "https://www.manuelfabbri.it")!)
                }
            }
            Section {
                Text(tr("© 2026 Manuel Fabbri. Software libero distribuito con licenza GNU GPL v3.", "© 2026 Manuel Fabbri. Free software released under the GNU GPL v3."))
                    .font(.callout).foregroundStyle(.secondary)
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
