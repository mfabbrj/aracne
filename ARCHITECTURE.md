# Architettura

## Obiettivi che guidano le scelte

1. Il ragno deve sembrare vivo: anatomia credibile, locomozione procedurale, comportamenti coerenti.
2. Non deve mai disturbare: click-through preciso, consumo minimo quando è fermo, zero lavoro quando è nascosto.
3. Prestazioni e privacy fanno parte del prodotto: tutto locale, percezione del desktop minima e disattivabile.

## Moduli

```mermaid
graph TD
    App[AracneApp<br/>main.swift] --> Kit
    subgraph Kit[AracneKit · AppKit/SwiftUI]
        AD[AppDelegate] --> GC[GameController]
        AD --> SB[StatusBarController]
        AD --> Nest[Nest · SwiftUI]
        AD --> Set[Settings · SwiftUI]
        GC --> OM[OverlayManager]
        OM --> OW[OverlayWindow × display]
        OW --> OV[OverlayView · CALayer]
        GC --> FS[FrameScheduler · CADisplayLink]
        GC --> WO[WindowObserver]
        GC --> SM[SystemMonitor]
        GC --> SE[SoundEngine]
        GC --> ML[MediaLibrary]
        GC --> NT[Notifier]
    end
    Kit --> Render
    Kit --> Core
    subgraph Render[SpiderRender · Core Graphics]
        SR[SpiderRenderer] ; IR[InsectRenderer] ; WR[WebRenderer] ; ScR[SceneRenderer]
    end
    Render --> Core
    subgraph Core[SpiderCore · Swift puro]
        W[World] --> BS[BehaviorSelector]
        W --> LO[Locomotion] --> LR[LegRig · IK]
        W --> WEB[SpiderWeb · Verlet]
        W --> INS[Insect / InsectSpawner]
        W --> SD[SaveData]
        ST[SaveStore] --> SD
        PR[Progression] ; PE[Personality]
    end
```

| Modulo | Responsabilità | Dipendenze |
|---|---|---|
| `SpiderCore` | Simulazione, IA, IK, ragnatela, insetti, progressione, persistenza. Niente AppKit: testabile da solo e deterministico (PRNG con seme). | Foundation |
| `SpiderRender` | Disegno procedurale in Core Graphics di ragno, esuvia, insetti e seta; hit testing; immagini offscreen (foto, ritratti, icona). | SpiderCore |
| `AracneKit` | Integrazione con macOS: finestre overlay, click-through, menu bar, Nest, impostazioni, audio, sensori del desktop, ciclo di vita. | SpiderCore, SpiderRender |
| `AracneApp` | Solo `main.swift`. | AracneKit |

**Stato centralizzato.** `World` possiede l'unica copia dello stato persistente (`SaveData`) e lo modifica solo lui. L'interfaccia lo legge tramite `GameController`. **Architettura a eventi:** ogni `World.update` restituisce `[WorldEvent]` (livello, muta, cattura, ragnatela…), che `GameController` traduce in effetti collaterali come suoni, foto, notifiche e salvataggi. **Dependency injection:** `AppEnvironment` costruisce i servizi (store, media, audio, notifiche, configurazione) e li passa ai componenti. **Thread:** simulazione e UI girano sul main thread (l'aggiornamento costa circa 0,1 ms in release). Il polling delle finestre gira su una coda `utility` e consegna i risultati al main thread sotto lock.

## Scelte tecnologiche motivate

| Esigenza | Scelta | Perché |
|---|---|---|
| Rendering | **CALayer per elemento + Core Graphics** | L'overlay copre l'intero schermo. SpriteKit, RealityKit e Metal ridisegnerebbero tutta la superficie a ogni frame. Qui ogni elemento (ragno, ragnatela, ogni insetto, ogni esuvia) ha un layer piccolo, ridisegnato solo se cambia; la ragnatela solo quando la fisica si muove. Core Animation compone tutto sulla GPU. Il ragno costa circa 1–2 ms di CPU per frame. |
| 3D del ragno | **Scheletro 3D, proiezione ortografica dall'alto, ombra come indizio di profondità** | Il ragno sta su una superficie verticale (lo schermo), quindi la vista naturale è dall'alto. Le altezze di ginocchia e piedi esistono nel modello e si vedono attraverso l'ombra spostata (l'ombra del ginocchio cade lontano dal ginocchio), la luminosità dei segmenti e la scala quando viene sollevato. Un motore 3D vero aggiungerebbe costo e rischi senza un vantaggio visibile da questa angolazione. |
| Persistenza | **JSON versionato + scritture atomiche + backup a rotazione + migrazioni** | Core Data richiede `momc` (incluso solo in Xcode) e un modello compilato. SwiftData è una dipendenza pesante per pochi KB di dati. Il JSON resta leggibile, si migra con funzioni esplicite sul dizionario grezzo e si scrive atomicamente con `Data.write(.atomic)`. |
| Ciclo di frame | **`NSScreen.displayLink` (CADisplayLink, macOS 14)** | Sincronizzato al display, con `preferredFrameRateRange` regolato sull'attività: 60/120 fps in movimento, 30 a gesti lenti, 12–20 a riposo, 6 nel sonno. In pausa o nascosto è fermo. |
| Audio | **AVAudioEngine con buffer sintetizzati** | Nessun asset di terze parti; il motore si avvia solo se i suoni sono attivi e si ferma dopo 8 s di silenzio. |
| Avvio al login | **SMAppService** | API moderna, nessun helper. |
| UI | **SwiftUI** per Nest e Impostazioni, **AppKit** per overlay e menu bar | SwiftUI per le schermate dense di dati; AppKit dove serve il controllo fine di finestre, livelli e eventi. |

Nessuna dipendenza esterna.

## Finestre overlay e click-through

- `OverlayWindow` è una `NSPanel` con stile `.borderless + .nonactivatingPanel`, `isOpaque = false`, `backgroundColor = .clear`, senza ombra, `canBecomeKey = false` (non ruba mai il focus). Ne viene creata una per display, ricreata quando cambia la configurazione degli schermi.
- `collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]`: visibile in tutti gli Spaces, esclusa da Exposé e da ⌘\`. `.fullScreenAuxiliary` viene aggiunto solo se l'utente disattiva "nascondi a schermo intero".
- Livello: `.floating` (sopra le finestre) oppure `desktopIconWindow + 1` (sul desktop, dietro le finestre).
- **Click-through dinamico**: di base `ignoresMouseEvents = true`. A ogni frame si legge `NSEvent.mouseLocation` (non richiede permessi) e si fa un hit test sulla sagoma del ragno (ellissi di corpo e cheliceri più segmenti delle zampe, con tolleranza di 4 pt). Solo la finestra sotto il cursore, e solo sopra il ragno, smette di ignorare il mouse. Gli spazi trasparenti tra le zampe lasciano passare i clic.
- La ragnatela non cattura mai i clic. Il taglio dei fili usa un monitor globale di `leftMouseDragged`, che non richiede il permesso di Accessibilità e funziona anche trascinando dentro altre app.

## Schermo intero e percezione del desktop

`WindowObserver` interroga `CGWindowListCopyWindowInfo` una volta al secondo e legge solo `bounds`, `layer`, `ownerPID` e `alpha`, campi disponibili senza il permesso di Registrazione schermo. Ne ricava:
- le **variazioni** (finestra apparsa, chiusa, spostata) vicino al ragno, che possono spaventarlo o incuriosirlo;
- lo **schermo intero**: una finestra di un'altra app che coincide con il frame di un display. Funziona per app native a schermo intero, Keynote, video e giochi borderless. L'overlay di quel display viene nascosto, e se il ragno era lì la simulazione si ferma finché il desktop non torna libero.

Gli Spaces a schermo intero nativi sono gestiti anche da macOS stesso (manca `.fullScreenAuxiliary`). In modalità privacy il polling è spento del tutto.

Non c'è alcuna analisi visiva dello schermo: la geometria basta a ottenere tutti i comportamenti richiesti. Così il permesso di Registrazione schermo non serve mai.

`SystemMonitor` sospende la simulazione e salva su sospensione del Mac, display spento, blocco schermo e cambio utente.

## Locomozione e cinematica inversa

Ogni zampa ha un'anatomia nel sistema del corpo (anca, posizione di riposo del piede, femore, tibia, metatarso) e uno stato (piede piantato oppure passo in corso con origine, destinazione e sollevamento).

- **IK a due ossa** nel piano verticale anca–piede: il femore è il primo osso, tibia e metatarso insieme formano il secondo. Il ginocchio sta in alto (teorema del coseno). Il secondo osso viene poi diviso con una leggera flessione alla caviglia, e il ginocchio riceve un offset laterale (zampe I–II verso la testa, III–IV verso l'addome).
- **Andatura a tetrapodi alternati**: gruppo A = L1 R2 L3 R4, gruppo B = R1 L2 R3 L4. Una zampa parte quando il piede si allontana dal bersaglio desiderato oltre una soglia che cresce con la velocità, purché i vicini e la zampa controlaterale siano a terra e l'altro gruppo non stia camminando. A terra restano sempre almeno 5 zampe (verificato nei test).
- Il bersaglio anticipa velocità e rotazione. Durata, lunghezza e altezza del passo si adattano alla velocità. Da fermo, le zampe fuori posto si sistemano una alla volta.
- **Corpo**: velocità e rotazione hanno accelerazione e velocità angolare limitate; se il bersaglio è alle spalle, il ragno prima si gira. L'altezza delle anche dipende da accovacciamento, allerta e numero di piedi a terra, con un leggero respiro. L'addome ritarda nelle curve.
- **Modalità fisiche**: a terra, in mano (le zampe si agitano), salto balistico, pendolo sul filo di seta (caduta, poi oscillazione e risalita).
- **Posture** sovrapponibili: accovacciato prima del balzo, zampe anteriori sollevate, pulizia (zampe I sui cheliceri, zampe IV sull'addome), zampe raccolte nel sonno e nella muta.

## Stili grafici

`SpiderPose.style` sceglie il renderer: `PixelSpiderRenderer` (predefinito), `CuteSpiderRenderer` ("Morbido") oppure il renderer realistico. Il renderer pixel riusa il disegno stilizzato: lo rasterizza senza antialiasing in una bitmap a bassa risoluzione la cui griglia è ancorata alle coordinate del desktop (multipli di `look.pixelSize`), aggiunge un contorno di un pixel attorno alla sagoma e la disegna con `interpolationQuality = .none`. `SpiderPose.look` (`SpiderLook` nelle impostazioni) porta palette, motivo, occhi, corporatura, contorno, guance e grandezza dei pixel; `look.legLength` diventa `LegRig.legScale`. Lo stile arriva dalle impostazioni attraverso `World.pose`, quindi overlay, foto, ritratti, esuvie e icona restano coerenti. Lo stile carino usa anche `expression`, `lookAngle`/`lookAmount` (sguardo verso la preda o il cursore), `blink` e `bounce` (squash & stretch), calcolati nel `World`. Le zampe più corte non sono un trucco grafico: `LegRig.legScale` accorcia ossa e posizioni di riposo, così IK e andatura restano corrette.

## Emozioni, giochi e prede

- `World+Mood`: ogni `WorldEvent` passa da `react(to:)`, che sceglie un `Emote` (durata e priorità: rabbia e paura non vengono coperte da emozioni più lievi) e aggiorna `anger`, che decade in circa 45 s. `mood` riassume pulsioni e stato per menu e Tana. Le coccole valgono solo se `pettingLiking` (timidezza, paura, rabbia, familiarità) è sufficiente. `EmoteRenderer` disegna i simboli in un layer separato sopra il ragno, in pixel quando lo stile è Pixel.
- `World+Play`: `GameSession` per *Esca* (un `Insect` in fase `.lure` che segue il cursore con ritardo; il ragno lo caccia con il normale ciclo caccia/attacco, `lurePounce` conta le prese) e *Pioggia di insetti* (spawn vicino al ragno per 45 s, punteggio in `consume`). `playBoost` nel selettore rende la caccia prioritaria durante il gioco. Le prede si prendono con `beginCarry`/`carry`/`releaseCarried`: vicino al ragno si entra in `attacking` alla fase di presa, sulla tela l'insetto resta `stuck`.
- Monitor: `ScreenGeometry.currentTerrain(settings)` filtra i display. `World.setTerrain` non elimina nulla: `transfer` sposta ogni oggetto sul primo display rimasto mantenendo la distanza dall'angolo più vicino; la ragnatela viene ricostruita dal blueprint traslato, con lo stesso avanzamento.
- Lingua: `tr(it, en)` sceglie la stringa secondo `L10n`, impostato da `AppSettings.language` (Sistema/Italiano/English).

## Pesca, difesa, stagioni, coinquilino

- Pesca al filo e difesa della tela (`World+Fishing`): gli insetti del gioco sono in fase `.scripted`, mossi dal gioco e ignorati dalla caccia normale. Nella pesca il ragno resta in `.hanging`; `fishingScroll` cambia la lunghezza del filo e l'aggancio in alto segue il mouse. Nella difesa l'insetto arriva su un punto della tela e resta `.stuck`, oppure, se è una vespa, taglia la seta (`SpiderWeb.cut`). `waspAt` e `shooWasp` gestiscono il clic.
- Stagioni (`Model/Season.swift`): `Season.of(date)`, attività degli insetti e fattori per specie; `Moon.phase` calcolata da una luna nuova di riferimento. Le specie a evento hanno peso zero fuori dalla loro finestra. Rugiada: `World.dewAmount` imposta `SpiderWeb.dew`, che `WebRenderer` disegna.
- Coinquilino: un secondo `World` gestito da `GameController`, con salvataggio in `Companion/save.json`, consumo di fame a zero e insetti disattivati. Viene disegnato da `OverlayView` passive, sottoviste che non ricevono clic. `updateCompanion` sincronizza la concentrazione e risolve le dispute (`territoryDispute`).

## Fame e compagnia

`World+Care`: `hungerLevel` (0/1/2) emette `hungerChanged`, mostra l'emozione `.hungry` a intervalli e riduce la velocità (`hungerSpeedFactor`), con postura abbattuta a livello 2. `updateCompany` usa `userIdleSeconds` (appisolarsi dopo 5 minuti, `userReturned` e saluto al ritorno) e `Perception.activeWindow`, la prima finestra normale nell'ordine del window server: imposta `companionSpot` sul bordo superiore ed entra in `.resting`, che lo usa come destinazione.

## Nascondino, traguardi, concentrazione

- Nascondino (`GameKind.hide`, in `World+Play`): `hide` teletrasporta il ragno su un bordo, rivolto verso l'interno, così il corpo resta in gran parte fuori dallo schermo; `runState` restituisce `hidingCommand` finché è nascosto. `poke` e `beginDrag` passano prima da `hideSeekFound`. L'HUD resta nascosto mentre il ragno è nascosto.
- Traguardi (`Progression/Achievements.swift`): tabella di obiettivi calcolati da `SaveData`, controllati ogni 3 s in `updateAchievements`; date in `SaveData.achievements`. Al primo controllo su un salvataggio vecchio si sbloccano in silenzio. Le tavolozze da 9 in poi sono premi; i colori automatici usano solo le prime 9.
- Concentrazione (`World+Focus`): `SaveData.focusUntil`; `updateFocus` tiene il ragno in `.sleeping` senza scadenza, niente spawn, niente reazioni al cursore; `GameController` spegne suoni e notifiche. Scorciatoia globale con `GlobalHotKey` (Carbon, nessun permesso di accessibilità).

## Famiglia, visitatori, pause, diario, più monitor, widget

- Uova (`World+Brood`): `canLayEggs` (livello ≥ 5, almeno 10 giorni, tela finita, sazio, un sacco ogni 21 giorni); `broodCommand` sovrascrive `runState` mentre il ragno va a deporre e depone. `SaveData.eggSac` conserva posizione e `hatchAt` (2 giorni, tempo reale). Alla schiusa i `Spiderling` strisciano qualche secondo, poi salgono e derivano col vento finché escono dallo schermo. `BroodRenderer` disegna il sacco in un layer ridisegnato solo se cambia, i ragnetti come `CAShapeLayer` vettoriali.
- Tele con carattere: `WebStyle` nel `WebBlueprint` (anelli e raggi in più o in meno, `wobble`, decorazione, parola). `makeWebStyle` lo deriva da personalità, età e fame; il raggio usa `webSizeFactor`. Il `wobble` usa un generatore separato, così le tele senza stile restano identiche. `WebRenderer.drawDecoration` disegna zig-zag, croce o la parola (contorni dei glifi CoreText) quando la tela è finita.
- Visitatori (`World+Visitors`): `bumblebee` e `swallowtail` hanno `isFriend`, peso di comparsa zero e sono esclusi da `InsectSpecies.prey`. Il visitatore è un `Insect` in fase `.scripted`, quindi la caccia, la tela e il mouse lo ignorano; arriva, si posa accanto al ragno, poi se ne va. Visite in `SaveData.visits`.
- Pause (`World+Break`): `workStreak` conta il tempo con `userIdleSeconds` < 60 e si azzera dopo 5 minuti di pausa. Alla scadenza il ragno va sul bordo superiore sopra la finestra attiva (`breakCommand`) e scende in `.hanging` fino a metà finestra; se l'utente si allontana risale prima.
- Diario (`Progression/Diary.swift`, `World+Diary`): `emit` passa ogni evento a `recordDiary`, che aggiorna il `DiaryDay` di oggi in `SaveData.diary` (ultimi 45 giorni). `Diary.page` compone il testo in prima persona, con forme italiane neutre rispetto al genere.
- Più monitor (`World+Screens`): `routed` sostituisce la destinazione su un altro display con il punto d'uscita sul bordo in comune (`Terrain.crossing`) e da lì fa saltare il ragno oltre la giuntura (barra dei menu, Dock, cornici fino a 60 pt). `updateScreens` lo porta sul display della finestra attiva dopo 2,5 minuti.
- Widget: target `AracneWidget` (WidgetKit, sandbox), impacchettato in `Contents/PlugIns/AracneWidget.appex` da `build_app.sh` e firmato prima dell'app. Può leggere solo `Application Support/Aracne/Widget/`, dove `WidgetBridge` scrive `status.json` e `spider.png` quando cambia qualcosa di visibile, poi chiama `WidgetCenter.reloadAllTimelines()`.

## Vita quotidiana e legame

- Comandi prioritari: `runState` prova in ordine `broodCommand`, `cleanCommand`, `courtCommand`, `pluckCommand`, `stretchCommand`, `breakCommand`; `considerSwitch` non interrompe queste sequenze.
- Dispensa (`World+Larder`): finito l'impacchettamento, se `shouldStore` (sazio, meno di 4 in dispensa) l'insetto torna `.stuck` con `stored = true` e resta nella tela; `wantsPrey` lo ignora finché la fame non supera 0,5. `SaveData.larder` lo ricrea al riavvio. Trofei: `hangTrophy` su un raggio della tela, legati al seme della tela (`SaveData.trophies`).
- Pulizia (`World+Litter`): `WebLitter` si attacca a un nodo; `cleanCommand` porta il ragno lì, poi il detrito cade. Con 4 detriti la tela viene abbandonata. `OverlayView` disegna ogni detrito una volta e poi lo sposta con la trasformazione del layer.
- Fili e vibrazioni (`World+Trail`): un punto ogni 18 px, 75 s di vita, tetto 600; quando il ragno torna sulla sua tela (o nella tana in concentrazione) `trailFade` scende a 0 in 4 s, l'overlay lo applica come opacità dei layer, poi i fili vengono cancellati; tre `StrandLayer` per fasce d'età, ricostruiti solo quando cambia `trailRevision`. `feelVibration` gira il ragno verso la cattura; `updateWebFeel` e `pluckCommand` reagiscono al cursore sopra la tela.
- Legame (`World+Bond`): `affection` in [0,1] sale con coccole, giochi e imboccate e scende dopo 3 ore senza interazioni (minimo 0,25); entra in `BrainInput` e in `pettingLiking`. Quattro spaventi, trascinamenti o tagli in 10 minuti impostano `waryUntil` a un'ora. `hourly` (24 valori, ×0,9 ogni giorno) dà `usualHours` dopo 3 giorni: saluto al mattino, sonno la sera. Batteria (`SystemMonitor.battery`, IOKit.ps) sotto il 15% e non in carica: energia limitata e 30 fps.
- Sonno (`World+Sleep`): sogni e incubi come `Emote` con il ritratto dell'insetto; stiramento al risveglio e controllo delle zampe dopo un atterraggio.
- Corteggiamento (`World+Rival`): `companionAffinity` decide tra danza e disputa.

## Motore comportamentale

Macchina a stati con selezione per utilità:

```mermaid
stateDiagram-v2
    [*] --> Idle
    state "Comportamenti volontari (punteggio)" as V {
        Idle --> Walking
        Idle --> Exploring
        Idle --> WatchingCursor
        WatchingCursor --> ChasingCursor
        Idle --> Hunting
        Idle --> Resting
        Resting --> Sleeping
        Idle --> BuildingWeb
        BuildingWeb --> ClimbingWeb : tela completata
        ClimbingWeb --> Resting : al mozzo
        Idle --> Grooming
        Idle --> Hanging
        Idle --> Molting : muta in sospeso
    }
    Hunting --> Attacking : a tiro / preda nella tela
    Attacking --> Eating : catturata
    Attacking --> Idle : mancata
    Eating --> Idle
    V --> Startled : cursore veloce, tocco, finestra vicina
    Startled --> Escaping : paura > 0.4
    Escaping --> Idle : paura passata
    V --> Held : trascinato
    Held --> Falling : rilasciato
    Falling --> Hanging : il filo si tende
    Hanging --> Idle : risale e si aggrappa
```

- `BehaviorSelector.score(state, input)` è una funzione pura, quindi testabile, che restituisce l'utilità di ogni stato volontario oppure `nil` se le condizioni d'ingresso non valgono. Gli input sono fame, energia, paura, noia, personalità, sonnolenza circadiana (dipende dalla notturnità), inattività dell'utente, cursore (distanza, velocità, "somiglianza a una preda"), insetti, stato della tela e muta in sospeso.
- **Priorità** a livelli (`tier`): riflessi fisici (in mano, caduta) > reazioni (spavento, fuga) > sequenze impegnate (muta, attacco, pasto, appeso) > comportamenti volontari. Gli stati impegnati arrivano sempre fino alla fine.
- **Uscita e transizioni**: rivalutazione ogni 0,4 s con isteresi di 0,12, durata minima per stato, cooldown dopo l'uscita (ad esempio non insegue il cursore più di una volta ogni 25 s). Ogni stato ha anche condizioni di uscita proprie (arrivo, timeout, preda persa, energia recuperata…).
- **Personalità**: `Personality.derive(from: BehaviorStats)` è un rapporto bayesiano tra prove a favore e contro, con un prior neutro, quindi pochi eventi non bastano a portare un tratto all'estremo. Le prove sono vere: fughe dal cursore, avvicinamenti, prede ignorate, tempo attivo di notte e di giorno, coccole, finestre indagate.

## Ragnatela

Forme (`WebShape` in `WebStyle`): triangolo d'angolo (45%, layout 3), tela rotonda (35%, layout 2, anche in un angolo), groviglio (20%, layout 5). Le tele rotonde possono essere ovali (`aspect`, `tilt`); la scala ellittica riduce soltanto il raggio, così ogni filo resta dentro la tela ancorata ai bordi. `buildTangle` fissa dei punti sui due bordi dell'angolo, lega ogni nodo interno al punto più vicino e cala i fili appiccicosi fino al bordo.

`webSite()` sceglie il centro in un angolo o lungo un bordo di un display e scarta i siti con meno di tre ancoraggi possibili. `SpiderWeb.edgeAnchors` lancia 72 raggi dal centro e tiene i punti in cui il bordo del display è raggiungibile, ben distanziati: ogni filo di ancoraggio finisce sul bordo dello schermo. Lontano dai bordi resta il vecchio ripiego con ancoraggi liberi.


`SpiderWeb` genera un piano a partire da un seme: 11–15 raggi, 11–16 giri di spirale e 5 ancoraggi. La sequenza di costruzione (`BuildStep`) è quella reale: ancoraggi, cornice, raggi, collegamento al mozzo, spirale di cattura dall'esterno verso l'interno, filo di sicurezza. Il ragno percorre ogni passo nodo per nodo e il filo appare dietro le filiere. La fisica usa Verlet con vincoli solo di trazione (la seta non spinge), una lieve memoria della forma per i nodi ben collegati e la gravità per i frammenti. La simulazione va **in sospensione** quando la tela è ferma, così non costa CPU. Il seme più il progresso più i fili rotti (`WebBlueprint`) bastano a ricostruirla dopo il riavvio.

## Persistenza

`~/Library/Application Support/Aracne/`:

```
save.json            stato completo (schemaVersion)
Backups/             un backup al giorno, ultimi 10
Photos/*.png         album
Molts/*.png          esuvie
```

- Scrittura atomica: file temporaneo e rename. Salvataggio ogni 60 s, 2 s dopo gli eventi importanti, alla sospensione e all'uscita.
- Un file corrotto viene messo in quarantena (`save.corrupted-*.json`) e si riparte dall'ultimo backup leggibile. Uno schema più nuovo dell'app viene rifiutato senza sovrascriverlo.
- Le migrazioni (`SaveMigration`) sono funzioni sul dizionario JSON grezzo, eseguite in sequenza fino a `currentSchemaVersion`.
- **Tempo offline**: nessun XP, nessuna età, nessuna crescita. La fame sale al massimo del 25% e il ragno recupera energia.

## Modello dati

```mermaid
classDiagram
    SaveData *-- SpiderRecord
    SaveData *-- BehaviorStats
    SaveData *-- AppSettings
    SaveData *-- "0..*" MoltRecord
    SaveData *-- "0..*" PhotoRecord
    SaveData *-- "0..6" BestiaryEntry
    SaveData *-- "0..*" HistoryEvent
    SaveData *-- "0..1" WebBlueprint
    class SaveData { schemaVersion; calendar: [giorno: secondi]; lastSessionEnd; lastPosition }
    class SpiderRecord { id; name; birthDate; appearanceSeed; totalXP; activeSeconds; moltCount; pendingMolt; hunger; energy }
    class BehaviorStats { secondsInState; contatori di eventi }
    class MoltRecord { moltNumber; level; sizeFactor; materialName; imageFile }
    class BestiaryEntry { species; encounters; captures; firstCapture }
```

## Struttura delle cartelle

```
Package.swift
Sources/
  SpiderCore/   Math · Config · Logging · Model · Persistence · Progression · Behavior · Locomotion · Web · Insects · World
  SpiderRender/ SpiderAppearance · SpiderRenderer · InsectRenderer · WebRenderer · SceneRenderer
  AracneKit/    App · Engine · Overlay · Desktop · MenuBar · Nest · Settings · Audio · Photos · System
  AracneApp/    main.swift
Tests/SpiderCoreTests/
Resources/      Info.plist · Aracne.entitlements · version.env
Scripts/        test.sh · build_app.sh · make_dmg.sh · notarize.sh · uninstall.sh
```

## Logging ed errori

`os.Logger` con subsystem `app.aracne.Aracne` e categorie app, simulation, behavior, persistence, desktop, render, audio (visibili in Console.app). Gli errori di I/O vengono registrati e non bloccano mai la simulazione. Una muta, un salvataggio o una foto non riusciti non perdono stato.

## Limiti noti e alternative scelte

| Limite | Conseguenza | Soluzione adottata |
|---|---|---|
| Il fotorealismo vero richiede asset scolpiti e texture da un 3D artist | Il disegno procedurale non può arrivarci | Anatomia corretta, peluria, pattern, ombre di profondità e variazioni per seme e muta: credibile e non cartoon. Il renderer è isolato e si può sostituire. |
| macOS non espone la "superficie" delle altre finestre senza Registrazione schermo | Il ragno non può arrampicarsi sul contenuto delle finestre | Usa solo la geometria; in modalità desktop si nasconde dietro le finestre. |
| Rilevare lo schermo intero è un'euristica | Una finestra non nativa grande quanto il display viene trattata come schermo intero | Comportamento voluto (presentazioni, giochi); disattivabile nelle Impostazioni. |
| Nella macchina di sviluppo c'erano solo i Command Line Tools | Niente `.xcodeproj` generato | Il progetto è un pacchetto Swift, che Xcode apre direttamente (`open Package.swift`). La build dell'app passa da `Scripts/build_app.sh`. |
