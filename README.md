<p align="center">
  <img src="docs/images/icon.png" width="160" alt="Aracne icon">
</p>

<h1 align="center">Aracne</h1>

<p align="center">
  <b>A tiny pixel-art spider that lives on your Mac desktop.</b><br>
  <i>Un piccolo ragno in pixel art che vive sul desktop del tuo Mac.</i>
</p>

<p align="center">
  <a href="../../releases/latest">Download</a> ·
  <a href="#english">English</a> ·
  <a href="#italiano">Italiano</a>
</p>

<p align="center">
  <img src="docs/images/styles.png" alt="Pixel, Smooth and Realistic styles">
</p>

---

## English

Aracne is a desktop companion for macOS. A small spider walks around your screen on eight jointed legs. It watches your cursor, spins real webs, hunts insects, grows, molts and develops a personality shaped by how you spend time together.

It is a native app built with Swift, AppKit, SwiftUI and Core Graphics. There is no Electron, no account, no server and no telemetry.

### Features

- **Three styles**:
  - *Pixel* (default) is crisp pixel art locked to the desktop's grid, so it never shimmers while moving.
  - *Smooth* is the same design with clean vector outlines.
  - *Realistic* adds hairs, a folium pattern and eight tiny eyes.
- **Make it yours**: in the Den, open *Customize* to change the palette, abdomen pattern, eye size, leg length, build, outline, blush and pixel size, all with a live preview.
  <br><img src="docs/images/looks.png" alt="Customisation examples">
- **Believable motion**:
  - Each leg uses two-bone inverse kinematics.
  - The spider walks with an alternating-tetrapod gait.
  - It jumps, drops on a silk dragline and swings like a pendulum.
- **Behaviour engine**: 19 states, including exploring, chasing the cursor, hunting, ambushing, eating, sleeping, weaving, grooming, fleeing and molting. Hunger, energy, fear, boredom and the time of day all affect what it does next.
- **Emergent personality**: curiosity, boldness, shyness, activity, hunting drive, interest in the cursor and night activity come from what actually happened, not from dice rolls.
- **Visible emotions**: hearts when it enjoys your cuddles (rub the cursor over it, no click), an anger mark and a frown when you wreck its web, a sweat drop when scared, "!" when it spots prey, Zzz when asleep. Anger builds up and cools down, and not every spider likes being stroked.
  <br><img src="docs/images/emotions.png" alt="Emotions">
- **Play with it**:
  - grab an insect with the mouse and drop it next to the spider to feed it, or on the web to leave it there;
  - *Lure*: a toy fly on a string follows your cursor and the spider stalks and pounces on it;
  - *Insect rain*: 45 seconds of insects around the spider: how many can it catch?
  - *Hide and seek*: it hides at a screen edge with only its eyes and front legs peeking out. Find it with a click.
  - *Thread fishing*: it dangles from the top of the screen; scroll to raise and lower it, move the mouse to steer, and catch the insects flying past.
  - *Defend the web*: insects fly at the web; the others get stuck and eaten, but click the wasps away before they tear it.
- **A lodger** (optional): a second spider with its own name, colours and character. When the two meet they defend their territory.
- **Needs you**: when it is hungry a thought bubble with a fly appears; when very hungry it slows down, and the Den and the menu bar remind you to feed it.
- **Keeps you company**: it sometimes sits on top of the window you are working in, dozes off when you are away and greets you when you come back.
- **Achievements**: 17 milestones in the Den; six of them unlock new colours for the spider.
- **A family**: an adult spider with a finished web now and then lays an egg sac next to it. Two days later the spiderlings hatch and float away on the wind, each on its own silk thread.
- **Webs with character**: shy spiders spin small, dense webs and bold ones large, open webs; old or starving spiders get sloppy. Some webs carry a white zigzag decoration, and once in a while the spider writes a word in silk: a greeting, its name or yours.
- **Diary**: in the Den, each day is told by the spider: what it caught, where it spun its web, the cuddles, the games, the visits.
- **Friendly visitors**: on rare occasions a bumblebee or a swallowtail drops by, rests next to the spider for a few seconds and leaves. They are never eaten.
- **Break reminder** (optional): after a long stretch of work the spider lowers itself on a thread in front of the window you are using, with a steaming cup. Step away and it climbs back up.
- **Desktop widget**: small and medium widgets with the spider's portrait, mood, hunger and latest catch.
- **Daily life**: it keeps a larder of wrapped insects for later, picks leaves and fluff out of its web, hangs trophies from rare catches, leaves faint silk trails where it walks (they fade once it is back home), feels anything that touches its web, and may court its lodger.
- **A bond with you**: affection grows with cuddles, games and hand feeding and fades if you ignore it. After a bad day it stays wary for an hour. It learns your working hours, dreams of its best catch, and stretches when it wakes up.
- **Focus mode** (⌃⌥⌘F): the spider sleeps in its den and stays still, with no insects, sounds or notifications.
- **Living webs**: the spider spins webs thread by thread: each web has a random shape: a triangular corner web, a round or oval orb in a corner or along an edge, or a tangled cobweb. Every anchor line is attached to the screen border, never to empty space. Verlet physics. Drag the mouse through a web to break it, and the spider will repair it. Every few hours it eats its old web and spins a new one somewhere else.
- **13 insects + 2 rare ones**: fruit flies, mosquitoes, houseflies, moths, hawk moths, fireflies, crane flies, ladybirds, lacewings, mayflies, cabbage whites, wasps and dragonflies. Each one flies differently, has its own rarity and can get stuck in the web. Plus two special-event species: the stag beetle (June–July evenings) and the great peacock moth (full-moon nights).
- **Seasons**: more insects in summer, fewer in winter; fireflies in summer, mayflies in spring, crane flies in autumn. On early mornings the web is beaded with dew.
  <br><img src="docs/images/insects-strip.png" alt="Insects">
- **Growth**: XP and levels with no cap. When it molts, the spider leaves its old skin on the desktop.
- **The Den**: dashboard with level progress, mood and needs, games, customization, attendance calendar, personality profile, bestiary, photo album and molt collection.
- **Multiple displays**: use all displays, only the main one, or a specific one. The spider walks from one display to the next, hopping over the seam, and moves over to the display you are working on. Unplug a display and the spider, its web and its molts move to the remaining one, in the same corner: nothing is lost.
- **Menu bar** controls, **Settings** in nine categories, **Italian and English**, opens at login.
- **Good macOS citizen**:
  - one transparent overlay per display, which only takes clicks on the spider itself;
  - works with Spaces and Retina displays;
  - hides when an app goes fullscreen;
  - lowers its frame rate when idle.
- **Private by design**:
  - reads window positions and sizes only, never titles or contents;
  - no screen capture and no keylogging;
  - reads only the battery level and the power source, to save energy when the battery is low;
  - privacy mode turns off all desktop sensing;
  - all data stays on your Mac.

### Install

1. Download `Aracne-<version>.dmg` from the [latest release](../../releases/latest).
2. Open it and drag **Aracne** to **Applications**.
3. The app is not notarized, so macOS blocks the first launch. Open it once, then go to **System Settings → Privacy & Security** and click **Open Anyway**. In Terminal you can instead run `xattr -dr com.apple.quarantine /Applications/Aracne.app`.

Aracne lives in the menu bar and has no Dock icon. Look for the spider icon at the top of the screen.

**Requirements**: macOS 14 Sonoma or later, on Apple Silicon or Intel (Universal binary).

### Build from source

To build, you only need the Xcode Command Line Tools.

```bash
./Scripts/test.sh          # run the tests
./Scripts/build_app.sh     # dist/Aracne.app (Universal, ad-hoc signed)
./Scripts/make_dmg.sh      # dist/Aracne-<version>.dmg
open dist/Aracne.app
```

For development, run `swift build && .build/debug/Aracne`. If you also set `ARACNE_DATA_DIR=/tmp/aracne`, the app keeps its data in a separate folder.

When you push a `v*` tag, the GitHub Action builds the app and DMG and publishes a release. See [BUILD.md](BUILD.md).

---

## Italiano

Aracne è un compagno da scrivania per macOS: un piccolo ragno che cammina sullo schermo con otto zampe articolate. Osserva il cursore, tesse ragnatele vere, caccia insetti, cresce, fa la muta e sviluppa una personalità che dipende da come passate il tempo insieme.

È un'app nativa (Swift, AppKit, SwiftUI, Core Graphics). Niente Electron, niente account, niente server, niente telemetria.

### Funzionalità

- **Tre stili**:
  - *Pixel* (predefinito) è una pixel art nitida ancorata alla griglia del desktop, quindi non sfarfalla mentre si muove.
  - *Morbido* è lo stesso disegno con contorni lisci.
  - *Realistico* ha peluria, folium e otto occhietti.
- **Personalizzazione**: nella Tana, sezione *Personalizza*, scegli palette, motivo dell'addome, grandezza degli occhi, lunghezza delle zampe, corporatura, contorno, guance e grandezza dei pixel, con anteprima dal vivo.
- **Movimento credibile**:
  - ogni zampa usa la cinematica inversa a due ossa;
  - il ragno cammina con un'andatura a tetrapodi alternati;
  - salta, si cala sul filo di seta e oscilla come un pendolo.
- **Motore comportamentale**: 19 stati, tra cui esplora, insegue il cursore, caccia, agguato, mangia, dorme, tesse, si pulisce, fugge e fa la muta. Le scelte dipendono da fame, energia, paura, noia e ora del giorno.
- **Personalità emergente**: curiosità, audacia, timidezza, attività, propensione alla caccia, interesse per il cursore e attività notturna nascono da ciò che succede davvero, non dal caso.
- **Emozioni visibili**: cuori quando gradisce le coccole (strofina il cursore sopra di lui, senza cliccare), segno di rabbia e sopracciglia aggrottate se gli rovini la tela, goccia di sudore quando si spaventa, "!" quando vede una preda, Zzz quando dorme. La rabbia sale e sbollisce, e non tutti i ragni amano le carezze.
- **Gioca con lui**:
  - prendi un insetto con il mouse e lascialo vicino al ragno per imboccarlo, oppure sulla tela per lasciarcelo;
  - *Esca*: una mosca finta appesa a un filo segue il cursore e il ragno la bracca e ci salta sopra;
  - *Pioggia di insetti*: 45 secondi di insetti attorno al ragno, quanti ne cattura?
  - *Nascondino*: si nasconde su un bordo dello schermo e spuntano solo occhi e zampe anteriori. Trovalo con un clic.
  - *Pesca al filo*: pende dall'alto dello schermo; con la rotella lo fai salire e scendere, col mouse lo sposti, e cattura gli insetti che passano.
  - *Difendi la tela*: gli insetti volano verso la tela e restano impigliati, ma le vespe vanno scacciate con un clic prima che la strappino.
- **Un coinquilino** (facoltativo): un secondo ragno con nome, colori e carattere propri. Quando si incontrano difendono il territorio.
- **Ha bisogno di te**: quando ha fame compare una nuvoletta con una mosca; quando ha molta fame rallenta, e la Tana e la barra dei menu ti ricordano di dargli da mangiare.
- **Ti fa compagnia**: ogni tanto si siede sopra la finestra in cui lavori, si appisola quando sei via e ti saluta quando torni.
- **Traguardi**: 17 obiettivi nella Tana; sei sbloccano nuovi colori per il ragno.
- **Una famiglia**: un ragno adulto con la tela finita ogni tanto depone un sacco di uova lì accanto. Due giorni dopo nascono i ragnetti, che volano via col vento appesi ognuno al suo filo.
- **Tele con carattere**: i ragni timidi tessono tele piccole e fitte, quelli audaci tele grandi e larghe; da anziani o affamati diventano meno precisi. Alcune tele hanno una decorazione bianca a zig-zag, e ogni tanto il ragno scrive una parola nella seta: un saluto, il suo nome o il tuo.
- **Diario**: nella Tana ogni giornata è raccontata dal ragno: cosa ha preso, dove ha tessuto, le coccole, i giochi, le visite.
- **Amici in visita**: di rado passa un bombo o un macaone, si posa qualche secondo accanto al ragno e riparte. Non vengono mai mangiati.
- **Promemoria pausa** (facoltativo): dopo tanto lavoro di fila il ragno scende appeso a un filo davanti alla finestra che stai usando, con una tazza fumante. Se ti allontani risale.
- **Widget sulla scrivania**: widget piccolo e medio con ritratto, umore, fame e ultima preda.
- **Vita quotidiana**: tiene una dispensa di insetti impacchettati per dopo, toglie foglie e lanugine dalla tela, appende i trofei delle prede rare, lascia sottili fili di seta dove cammina (svaniscono quando torna a casa), sente tutto ciò che tocca la tela e può corteggiare il coinquilino.
- **Un legame con te**: l'affetto cresce con coccole, giochi e imboccate e cala se lo trascuri. Dopo una giornata storta resta diffidente per un'ora. Impara i tuoi orari di lavoro, sogna la preda migliore e si stira al risveglio.
- **Modalità concentrazione** (⌃⌥⌘F): il ragno dorme nella sua tana e non si muove, senza insetti, suoni né notifiche.
- **Ragnatele vive**: il ragno le tesse filo per filo: ogni tela ha una forma casuale: triangolare d'angolo, rotonda o ovale in un angolo o lungo un bordo, oppure a groviglio. Ogni filo di ancoraggio è attaccato al bordo dello schermo, mai al vuoto. Fisica Verlet. Se ci passi sopra trascinando il mouse si rompono, e il ragno le ripara. Ogni qualche ora mangia la vecchia tela e ne tesse una nuova altrove.
- **13 insetti + 2 rari**: moscerini, zanzare, mosche, falene, sfingi, lucciole, tipule, coccinelle, crisope, efemere, cavolaie, vespe e libellule. Ognuno vola in modo diverso, ha una sua rarità e può restare impigliato nella tela. In più due specie a evento: il cervo volante (sere di giugno e luglio) e la pavonia maggiore (notti di luna piena).
- **Stagioni**: più insetti d'estate, meno d'inverno; lucciole d'estate, efemere in primavera, tipule in autunno. Al mattino presto la tela si copre di rugiada.
- **Crescita**: XP e livelli senza tetto. Con la muta il ragno lascia sul desktop la vecchia pelle.
- **Tana**: dashboard con progressione del livello, umore e bisogni, giochi, personalizzazione, calendario delle presenze, profilo della personalità, bestiario, album fotografico e collezione delle mute.
- **Più monitor**: tutti, solo il principale o uno a scelta. Il ragno passa da un monitor all'altro saltando la giuntura e si sposta sul monitor dove stai lavorando. Se scolleghi un monitor, ragno, ragnatela e mute si spostano su quello rimasto, nello stesso angolo: non si perde nulla.
- **Menu bar** per i controlli, **Impostazioni** in nove categorie, **italiano e inglese**, si apre all'accesso.
- **Integrazione con macOS**:
  - un overlay trasparente per ogni monitor, che cattura i clic solo sopra il ragno;
  - funziona con Spaces e Retina;
  - si nasconde quando un'app va a schermo intero;
  - riduce il frame rate quando è fermo.
- **Privacy**:
  - legge solo posizione e dimensione delle finestre, mai titoli o contenuti;
  - niente cattura dello schermo e niente keylogging;
  - legge solo il livello della batteria e la fonte di alimentazione, per risparmiare quando è scarica;
  - la modalità privacy spegne ogni percezione del desktop;
  - tutti i dati restano sul Mac.

### Installazione

1. Scarica `Aracne-<versione>.dmg` dall'[ultima release](../../releases/latest).
2. Aprilo e trascina **Aracne** in **Applicazioni**.
3. L'app non è notarizzata, quindi macOS blocca il primo avvio. Aprila una volta, poi vai in **Impostazioni di Sistema → Privacy e sicurezza** e clicca **Apri comunque**. In alternativa, dal Terminale: `xattr -dr com.apple.quarantine /Applications/Aracne.app`.

Aracne vive nella barra dei menu e non ha un'icona nel Dock: cerca l'icona del ragno in alto sullo schermo.

**Requisiti**: macOS 14 Sonoma o successivo, Apple Silicon o Intel (Universal binary).

### Compilare dai sorgenti

Per compilare bastano i Command Line Tools di Xcode. I comandi sono quelli della sezione inglese, [Build from source](#build-from-source).

---

## Inspiration · Ispirazione

**English.** Aracne was inspired by *Desk Spider*, the desktop spider app: the idea of a small pet that lives on the desktop, spins webs, hunts insects and reacts to the cursor comes from there. Aracne is an independent project, not affiliated with it: code, graphics, animations, behaviour engine and interface were all written from scratch, and no assets or code from the original app are used.

Other sources of inspiration:
- **The myth of Arachne** (Ovid, *Metamorphoses*): the weaver who challenged Athena and was turned into a spider. Hence the name.
- **Real spiders**, orb weavers above all: the order in which a web is built (anchor lines, frame, radials, sticky spiral), the safety line, molting and the shed skin, the zigzag *stabilimentum* some species weave into their webs, egg sacs and *ballooning*, the way spiderlings fly away on a silk thread.
- **Classic desktop pets and virtual pets**: a companion that keeps you company while you work, has needs, grows and remembers what happened.

**Italiano.** Aracne è ispirata a *Desk Spider*, l'app con il ragno sul desktop: da lì viene l'idea di un piccolo animale che vive sulla scrivania, tesse ragnatele, caccia insetti e reagisce al cursore. Aracne è un progetto indipendente, senza legami con quell'app: codice, grafica, animazioni, motore comportamentale e interfaccia sono stati scritti da zero, e non usa risorse o codice dell'app originale.

Altre fonti di ispirazione:
- **Il mito di Aracne** (Ovidio, *Metamorfosi*): la tessitrice che sfidò Atena e fu trasformata in ragno. Da qui il nome.
- **I ragni veri**, soprattutto quelli che tessono tele circolari: l'ordine di costruzione della tela (fili di ancoraggio, cornice, raggi, spirale adesiva), il filo di sicurezza, la muta con la vecchia pelle lasciata a terra, lo *stabilimentum* a zig-zag che alcune specie intrecciano nella tela, i sacchi di uova e il *ballooning*, il volo dei ragnetti appesi a un filo di seta.
- **I classici animaletti da desktop e i pet virtuali**: un compagno che ti fa compagnia mentre lavori, ha dei bisogni, cresce e si ricorda di quello che è successo.

## Documentation · Documentazione

- [ARCHITECTURE.md](ARCHITECTURE.md): architecture, data model, rendering
- [BUILD.md](BUILD.md): building, signing, notarization, releases
- [TESTING.md](TESTING.md): test strategy and results
- [docs/API.md](docs/API.md): internal module APIs
- [CHANGELOG.md](CHANGELOG.md)

## License · Licenza

Copyright © 2026 Manuel Fabbri.

**English.** Aracne is free software, released under the [GNU General Public License v3.0](LICENSE). You may use, study, share and modify it. If you distribute a modified version you must release its source code under the same licence. It comes with no warranty.

**Italiano.** Aracne è software libero, distribuito con la [GNU General Public License v3.0](LICENSE). Puoi usarlo, studiarlo, condividerlo e modificarlo. Se distribuisci una versione modificata devi pubblicarne il codice sorgente con la stessa licenza. È fornito senza alcuna garanzia.
