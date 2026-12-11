# Test

```bash
./Scripts/test.sh
ARACNE_RENDER_DIR=/tmp/aracne-render ./Scripts/test.sh   # salva anche le immagini renderizzate
```

Framework: Swift Testing. Lo script aggiunge i percorsi del plugin di macro necessari quando sono installati solo i Command Line Tools; con Xcode basta `swift test`.

## Copertura

| Suite | Cosa verifica |
|---|---|
| Math & terrain | Angoli, intersezioni, clamp e campionamento su più monitor (anche con buchi tra display di altezze diverse) |
| Locomotion & IK | Lunghezze delle ossa conservate dall'IK, ginocchia sopra i piedi, ≥5 zampe sempre a terra, zampe controlaterali mai sollevate insieme, tutte le zampe camminano, arrivo e arresto, salto, caduta e assestamento sul filo |
| Behavior selection | Fame + preda → caccia; senza preda niente caccia; stanchezza → riposo/sonno; muta prioritaria solo se calmo; cursore come preda; impostazioni rispettate; ritmo circadiano |
| World state transitions | Trascinamento → caduta → appeso → a terra; trascinamento disattivato; spavento da cursore veloce; tocco; coccole; ciclo completo di muta (esuvia, record, crescita); caccia e pasto (bestiario, XP); costruzione completa della tela; finestre percepite solo fuori dalla modalità privacy; calendario; cambio di monitor |
| Web | Tutti i tipi di filo; taglio e riparazione; ricostruzione esatta da blueprint; fisica stabile sotto stress e sospensione a riposo; cattura degli insetti |
| Insects | Frequenza di comparsa (Poisson) entro ±25%, tetto rispettato, lucciole solo di notte, nessun insetto se disattivati |
| Persistence | Andata e ritorno; primo avvio; file corrotto → backup e quarantena; schema futuro rifiutato; migrazioni; rotazione dei backup; impostazioni con chiavi mancanti; stato del mondo dopo il riavvio |
| Long-run stability & performance | 2 ore simulate con utente irrequieto (cursore, trascinamenti, tocchi, finestre, tagli, giorno e notte): nessun NaN, il ragno resta nello schermo, insetti ≤ tetto, bisogni in [0,1], cronologia limitata, repertorio vario (≥8 stati); costo per step |
| Rendering | Ritratto opaco con angoli trasparenti; hit test aderente alla sagoma (gli spazi tra le zampe non catturano); tempo per frame; foto; tutti gli insetti e le sagome; esuvia distinta dal ragno vivo |
| Desktop integration (AppKit) | Finestra overlay trasparente, senza bordi, non attivante, click-through, Spaces, livelli; riconfigurazione; una finestra per display; click-through dinamico sopra e fuori dal ragno; conversione delle coordinate Quartz/AppKit; icona template |

| Thread fishing and web defence | Il ragno pende dall'alto, segue rotella e mouse e cattura gli insetti che lo toccano; la difesa richiede una tela finita, gli insetti restano impigliati e le vespe si scacciano con un clic |
| Second spider | Il coinquilino ha identità propria e niente insetti; nella disputa per il territorio chi perde si spaventa e si ritira |
| Eggs, visitors, breaks, diary, webs, displays | Un ragno adulto depone un sacco di uova, i ragnetti nascono e volano via, traguardo; un visitatore si posa e se ne va senza mai essere catturato; il promemoria pausa fa scendere il ragno davanti alla finestra attiva e finisce quando l'utente si allontana; il diario raccoglie gli eventi, scrive la pagina e tiene 45 giorni; lo stile della tela si salva e le tele vecchie restano identiche; il ragno passa da un monitor all'altro |
| Behaviour details and web shapes | Dispensa e ripresa dalla dispensa; trofei; pulizia dei detriti e abbandono della tela sporca; fili di seta; vibrazioni; corteggiamento; affetto e giornata storta; abitudini; sogni e risveglio; batteria scarica; ogni forma di tela ancorata ai bordi senza seta sospesa e ricostruita identica dal blueprint; tele ovali entro il raggio; tavola di render |
| Redraw skipping | Un ragno fermo che respira mantiene la stessa chiave di disegno (nessun ridisegno); spostarsi o sbattere le palpebre la cambia |
| Hunger and company | La fame viene annunciata, mostrata e rallenta il ragno, e passa quando mangia; si appisola quando l'utente è via e lo saluta al ritorno; va a sedersi sul bordo superiore della finestra in uso |
| Hide and seek, focus mode, achievements | Il ragno si nasconde su un bordo e resta fermo, cliccarlo lo trova, i round scadono e il record viene salvato; la concentrazione lo fa dormire, ferma gli insetti, si interrompe con un gioco e finisce all'ora stabilita; i traguardi già raggiunti si sbloccano in silenzio, i nuovi con un evento, e sbloccano i colori; vecchie statistiche dei giochi ancora leggibili; zanzare facili da afferrare |
| Play, prey handling and moods | Imboccare a mano fa mangiare il ragno; rilascio lontano = l'insetto vola via; opzione disattivabile; gioco dell'esca e pioggia di insetti (avvio, punteggio, fine, pulizia, record); rabbia quando si rompe la tela e poi sbollisce; cuori o fastidio con le coccole; scollegare un monitor sposta ragnatela, ragno e mute nello stesso angolo; cambio lingua |
| Web anchoring | Ogni filo di ancoraggio arriva al bordo dello schermo per i siti scelti; ragnatela d'angolo ancorata a due bordi; ripiego su ancoraggi liberi lontano dai bordi |
| Insect sheet | Tavola di tutte le 13 specie (in volo, posate, sagome) e delle fasi del pasto; tutte le emozioni, lisce e in pixel, ed espressione arrabbiata |
| Stylised spider | Tavola pixel con tutte le palette × espressioni; tavola delle opzioni di personalizzazione; output pixel allineato alla griglia anche in posizioni frazionarie; hit test negli stili pixel e morbido; stile, aspetto ed espressione propagati dal mondo alla posa; lunghezza delle zampe applicata al rig; decodifica tollerante e limitata di `SpiderLook`; immagini del README |

**Risultato attuale: 104 test in 20 suite, tutti superati.**

## Verifiche manuali eseguite sull'app

Su macOS 27.2, Apple Silicon, due monitor (1470×956 Retina + 1440×900):

- Una finestra overlay per monitor al livello floating, verificata con `CGWindowListCopyWindowInfo`.
- Consumo della build release su due monitor: **8–10% di una CPU** con il ragno in movimento e 60 fps, meno a riposo; **RAM stabile intorno a 71 MB** in un minuto di osservazione, senza crescita.
- Un problema trovato e risolto: la prima versione dell'ombra usava una sfocatura Gaussiana tramite `setShadow` con offset fuori dal canvas. Costava il 212% di CPU e circa 1 GB di RAM, perché Core Graphics allocava e convolveva buffer enormi a ogni frame. È stata sostituita con un'ombra a tre passate traslucide: CPU al ~10%.
- `SIGTERM` e Esci passano dalla stessa chiusura pulita: salvataggio verificato (`lastSessionEnd` aggiornato, età accumulata tra un avvio e l'altro) e nessun processo residuo.
- Universal Binary verificato con `lipo -info` (x86_64 + arm64), firma con `codesign --verify --deep --strict`, DMG con `hdiutil verify`.

## Limiti della verifica automatica

- Le schermate reali del desktop non si possono catturare senza il permesso di Registrazione schermo, quindi la resa visiva è controllata con rendering offscreen (`ARACNE_RENDER_DIR`).
- L'esecuzione su Intel è verificata solo come compilazione (slice x86_64 presente). Non c'era un Mac Intel per avviarla.
- Notarizzazione e firma Developer ID richiedono le credenziali del proprietario dell'account.
