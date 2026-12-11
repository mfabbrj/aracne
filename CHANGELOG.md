# Changelog

## [1.8.3] — 2026-12-11

### Fixed
- The larder saved on disk could list insects that were no longer in the web (picked up with the mouse, dropped when the spider was interrupted). It now always matches the wrapped prey actually hanging there, and prey the spider was going for stays in the web if it is interrupted.

### Changed
- The spider goes back to its larder a little sooner (from 40% hunger instead of 50%).

### Corretto
- La dispensa salvata poteva elencare insetti non più nella tela (presi col mouse, lasciati cadere quando il ragno veniva interrotto). Ora corrisponde sempre alle prede impacchettate davvero appese, e se il ragno viene interrotto mentre va a prenderne una, la preda resta nella tela.

### Modificato
- Il ragno torna alla dispensa un po' prima (dal 40% di fame invece che dal 50%).

## [1.8.2] — 2026-12-11

### Fixed
- Insects stopped appearing once the spider had stored prey in its larder: wrapped insects took up the places on screen. Now only insects that are flying or crawling count.
- A new spawn frequency now applies at once, instead of after the pending wait.
- The Settings window reloads its values whenever it comes to the front, so changes made from the menu bar show up straight away.

### Changed
- Insects appear a little more often (on average one every 110 seconds at ×1, instead of 140), and winter is less quiet.

### Corretto
- Gli insetti smettevano di comparire quando il ragno aveva prede in dispensa: gli insetti impacchettati occupavano i posti sullo schermo. Ora contano solo gli insetti che volano o camminano.
- Una nuova frequenza di comparsa vale subito, invece che dopo l'attesa in corso.
- La finestra delle Impostazioni ricarica i valori ogni volta che torna in primo piano, così le modifiche fatte dalla barra dei menu si vedono subito.

### Modificato
- Gli insetti compaiono un po' più spesso (in media uno ogni 110 secondi a ×1, invece di 140), e l'inverno è meno vuoto.

## [1.8.1] — 2026-12-11

### Added
- Settings → About: app version and build, author, link to www.manuelfabbri.it and licence.

### Changed
- Silk trails last a little over a minute instead of four, and fade out gradually once the spider is back on its web or in its den.

### Aggiunto
- Impostazioni → Informazioni: versione e build dell'app, autore, link a www.manuelfabbri.it e licenza.

### Modificato
- I fili di seta durano poco più di un minuto invece di quattro, e svaniscono gradualmente quando il ragno torna sulla sua tela o nella tana.

## [1.8.0] — 2026-12-11

### Added
- Web shapes: each new web gets a random shape. It may be a triangular corner web, a round orb tucked into a corner or set along an edge, slightly oval or tilted, or a tangled cobweb packed into a corner with sticky gumfoot threads down to the edges. Every shape is anchored to the screen edges, never to empty space.
- Larder: when the spider is not hungry it wraps a stuck insect and leaves it hanging in the web for later (at most four). Once it is hungry again it eats them first.
- Web cleaning: leaves, petals and fluff drift into the web now and then; the spider walks over and picks them off. If a web gets too dirty it leaves it and spins a new one.
- Trophies: a rare insect leaves a souvenir hanging on the web (a wing, a mandible, a glowing firefly), at most three per web.
- Silk trails: faint threads stay where the spider has walked and fade over a few minutes. They can be turned off in Settings → Behaviour.
- Feeling the web: the spider turns towards anything that lands in its web, and plucks a thread when the cursor moves over it.
- Courtship: the spider and its lodger may dance for each other instead of quarrelling. How they get on changes over time.
- Affection: cuddles, games and hand feeding make the spider fonder of you. It then follows the cursor more and likes being petted more. Affection fades slowly if you ignore it for a long time. A meter in the Den shows it.
- Bad days: if you scare, drag or cut its web several times in a few minutes, the spider stays wary for an hour. It refuses cuddles, keeps its distance and may have nightmares. Hand feeding makes it forgive you.
- Your habits: after a few days the spider learns when you usually work. It waits for you in the morning and goes to sleep in the evening.
- Dreams: while asleep the spider dreams of its best catch of the day, or has a nightmare after a bad day.
- Waking up: the spider stretches its front legs, yawns and shakes itself; after a fall it checks its legs.
- Battery: when your Mac's battery is low and not charging, the spider slows down, rests more and the frame rate is capped. Only the battery level and the power source are read.

### Aggiunto
- Forme della tela: ogni nuova tela ha una forma casuale. Può essere una tela triangolare d'angolo, una tela rotonda infilata in un angolo o lungo un bordo, anche un po' ovale o inclinata, oppure una tela a groviglio nell'angolo con fili appiccicosi che scendono fino ai bordi. Ogni forma è ancorata ai bordi dello schermo, mai al vuoto.
- Dispensa: quando non ha fame il ragno impacchetta un insetto impigliato e lo lascia appeso nella tela per dopo (al massimo quattro). Quando torna ad avere fame, mangia prima quelli.
- Pulizia della tela: ogni tanto foglie, petali e lanugine finiscono nella tela e il ragno va a toglierli. Se la tela diventa troppo sporca la abbandona e ne tesse una nuova.
- Trofei: un insetto raro lascia un ricordo appeso alla tela (un'ala, una mandibola, una lucciola che brilla), al massimo tre per tela.
- Fili di seta: dove il ragno cammina restano fili sottili che svaniscono in pochi minuti. Si possono disattivare in Impostazioni → Comportamento.
- Sentire la tela: il ragno si gira verso qualunque cosa tocchi la sua tela, e pizzica un filo quando ci passi sopra col cursore.
- Corteggiamento: il ragno e il coinquilino a volte ballano l'uno per l'altro invece di litigare. Come vanno d'accordo cambia col tempo.
- Affetto: coccole, giochi e imboccate rendono il ragno più affezionato. Allora segue di più il cursore e si fa coccolare più volentieri. Se lo trascuri a lungo l'affetto cala piano piano. Nella Tana un indicatore lo mostra.
- Giornate storte: se in pochi minuti lo spaventi, lo trascini o gli tagli la tela più volte, il ragno resta diffidente per un'ora. Rifiuta le coccole, sta alla larga e può fare incubi. Imboccarlo lo fa perdonare.
- Le tue abitudini: dopo qualche giorno il ragno impara quando lavori di solito. La mattina ti aspetta e la sera va a dormire.
- Sogni: mentre dorme il ragno sogna la preda migliore della giornata, o fa un incubo dopo una giornata storta.
- Risveglio: il ragno stira le zampe anteriori, sbadiglia e si scrolla; dopo una caduta controlla le zampe.
- Batteria: quando la batteria del Mac è scarica e non in carica, il ragno rallenta, riposa di più e il frame rate viene limitato. Si leggono solo il livello della batteria e la fonte di alimentazione.

## [1.7.0] — 2026-12-11

### Added
- Egg sacs: an adult spider (level 5, at least ten days old) with a finished web now and then lays an egg sac next to it, at most once every three weeks. Two days later, while Aracne is open, the spiderlings hatch and float away on the wind, each on its own thread. The Den shows when they will hatch; a new achievement rewards the first brood.
- Webs with character: shy spiders spin smaller, denser webs and bold ones larger, more open webs; old or starving spiders spin less neatly. Some webs carry a white zigzag or X decoration, and now and then a word written in silk (a greeting, the spider's name or your first name). Can be turned off in Settings → Behaviour.
- Diary: a new page in the Den where each day is told by the spider: catches, new species, webs and where they were spun, cuddles, games, visits, eggs. The last 45 days are kept.
- Friendly visitors: on rare occasions, by day and outside winter, a bumblebee or a swallowtail comes to see the spider, rests next to it and leaves. They are never eaten. They have their own section in the bestiary and an achievement.
- Break reminder (Settings → Behaviour, off by default): after 50 minutes of continuous work (adjustable) the spider lowers itself on a thread in front of the window you are using, with a steaming cup. If you step away it climbs back up.
- Desktop widget (small and medium): portrait, level, mood, hunger, latest catch and a line from the diary or the egg countdown.
- Several displays: the spider walks from one display to the next through the border they share, hopping over the menu bar or the bezel, and after a while it moves over to the display you are working on.

### Aggiunto
- Sacchi di uova: un ragno adulto (livello 5, almeno dieci giorni) con la tela finita ogni tanto depone un sacco di uova lì accanto, al massimo una volta ogni tre settimane. Due giorni dopo, mentre Aracne è aperta, nascono i ragnetti, che volano via col vento appesi ognuno al suo filo. La Tana mostra quando si schiuderanno; un nuovo traguardo premia la prima nidiata.
- Tele con carattere: i ragni timidi tessono tele più piccole e fitte, quelli audaci più grandi e larghe; da anziani o affamati sono meno precisi. Alcune tele hanno una decorazione bianca a zig-zag o a X, e ogni tanto una parola scritta nella seta (un saluto, il nome del ragno o il tuo). Si può disattivare in Impostazioni → Comportamento.
- Diario: una nuova pagina nella Tana dove ogni giornata è raccontata dal ragno: prede, nuove specie, tele e dove le ha tessute, coccole, giochi, visite, uova. Si conservano gli ultimi 45 giorni.
- Amici in visita: di rado, di giorno e fuori dall'inverno, un bombo o un macaone vengono a trovare il ragno, si posano accanto a lui e ripartono. Non vengono mai mangiati. Hanno una sezione nel bestiario e un traguardo.
- Promemoria pausa (Impostazioni → Comportamento, spento di default): dopo 50 minuti di lavoro continuo (regolabili) il ragno scende appeso a un filo davanti alla finestra che stai usando, con una tazza fumante. Se ti allontani risale.
- Widget sulla scrivania (piccolo e medio): ritratto, livello, umore, fame, ultima preda e una riga del diario o il conto alla rovescia delle uova.
- Più monitor: il ragno passa da un monitor all'altro attraverso il bordo in comune, saltando la barra dei menu o la cornice, e dopo un po' si sposta sul monitor dove stai lavorando.

## [1.6.1] — 2026-12-11

### Changed
- Lower CPU use: the spider is redrawn only when its picture actually changes (a still, breathing spider costs almost nothing), insect sprites are redrawn at most 30 times a second while still moving smoothly, flying insects and trembling silk no longer force 60 fps (only the spider's own movement does), and drawing layers use an 8-bit backing store.

### Modificato
- Meno CPU: il ragno viene ridisegnato solo quando la sua immagine cambia davvero (un ragno fermo che respira non costa quasi nulla), gli insetti vengono ridisegnati al massimo 30 volte al secondo pur muovendosi in modo fluido, insetti in volo e tela che vibra non forzano più i 60 fps (solo i movimenti del ragno lo fanno), e i layer di disegno usano un buffer a 8 bit.

## [1.6.0] — 2026-12-11

### Added
- *Thread fishing*: the spider dangles from the top of the screen; scroll to raise and lower it, move the mouse to steer it, and catch the insects flying past. Rarer insects are worth more.
- *Defend the web* (needs a finished web): insects fly at the web in faster and faster waves. Most get stuck and the spider eats them; wasps tear the silk unless you click them away.
- Seasons: insect numbers and species follow the time of year (fireflies in summer, mayflies in spring, crane flies in autumn, few insects in winter). Dew beads the web in the early morning. The Den shows the season and the full moon.
- Two special-event species: the stag beetle (June–July evenings) and the great peacock moth (full-moon nights). The bestiary tells you when to look for them; a new achievement rewards catching one.
- A lodger (Settings → Behaviour): a second spider with its own name, colours and character, saved separately. It spins its own web and does not hunt; when the two meet, one stands its ground and the other backs off. It sleeps in focus mode too.

### Aggiunto
- *Pesca al filo*: il ragno pende dall'alto dello schermo; con la rotella lo fai salire e scendere, col mouse lo sposti, e cattura gli insetti che passano. Gli insetti più rari valgono di più.
- *Difendi la tela* (serve una ragnatela finita): gli insetti volano verso la tela a ondate sempre più rapide. Quasi tutti restano impigliati e il ragno li mangia; le vespe strappano la seta se non le scacci con un clic.
- Stagioni: numero e specie degli insetti seguono il periodo dell'anno (lucciole d'estate, efemere in primavera, tipule in autunno, pochi insetti d'inverno). Al mattino presto la tela si copre di rugiada. La Tana mostra la stagione e la luna piena.
- Due specie a evento: il cervo volante (sere di giugno e luglio) e la pavonia maggiore (notti di luna piena). Il bestiario dice quando cercarle; un nuovo traguardo premia chi ne cattura una.
- Un coinquilino (Impostazioni → Comportamento): un secondo ragno con nome, colori e carattere propri, salvato a parte. Tesse la sua tela e non caccia; quando i due si incontrano, uno tiene la posizione e l'altro si ritira. Anche lui dorme in modalità concentrazione.

## [1.5.0] — 2026-12-11

### Added
- Visible hunger: a hungry spider shows a thought bubble with a fly; when very hungry it slows down and droops. The Den shows a banner with a "Release an insect" button, the menu bar offers the same, and an optional notification arrives when it is very hungry (Settings → Notifications).
- Company while you work: now and then the spider goes to sit on the top edge of the window you are using, looking down at it. When you are away for 5 minutes it dozes off; when you come back it wakes up, shows a heart and comes towards the cursor. Only window positions and idle time are used.

### Aggiunto
- Fame visibile: quando ha fame il ragno mostra una nuvoletta con una mosca; quando ha molta fame rallenta e si abbatte. La Tana mostra un avviso con il pulsante «Libera un insetto», la barra dei menu offre lo stesso, e una notifica facoltativa avvisa quando ha molta fame (Impostazioni → Notifiche).
- Compagnia mentre lavori: ogni tanto il ragno va a sedersi sul bordo superiore della finestra che stai usando, guardandola. Quando sei via da 5 minuti si appisola; quando torni si sveglia, mostra un cuore e viene verso il cursore. Usa solo la posizione delle finestre e il tempo di inattività.

## [1.4.0] — 2026-12-11

### Added
- *Hide and seek*: the spider hides at a screen edge with only its eyes and front legs peeking out; click it to find it. Three rounds, faster finds score more; after 12 seconds it gives itself away a little.
- Achievements: 14 milestones in the new Den section, with progress bars. Six of them unlock new colour palettes (Gold, Ice, Coral, Obsidian, Aurora, Emerald). Milestones already reached by an existing spider are unlocked quietly.
- Focus mode (menu, or ⌃⌥⌘F from anywhere): the spider sleeps in its den and stays still, with no insects, sounds or notifications, for 30 minutes, 1 hour, 2 hours or until turned off.

### Fixed
- Mosquitoes and other small, fast insects are much easier to pick up, also while they are flying away.

### Aggiunto
- *Nascondino*: il ragno si nasconde su un bordo dello schermo e spuntano solo gli occhi e le zampe anteriori; cliccalo per trovarlo. Tre round, più sei veloce più punti fai; dopo 12 secondi si tradisce un po'.
- Traguardi: 14 obiettivi nella nuova sezione della Tana, con barre di avanzamento. Sei sbloccano nuovi colori (Oro, Ghiaccio, Corallo, Ossidiana, Aurora, Smeraldo). Quelli già raggiunti da un ragno esistente vengono sbloccati senza avvisi.
- Modalità concentrazione (dal menu, o ⌃⌥⌘F da qualsiasi app): il ragno dorme nella sua tana e non si muove, senza insetti, suoni né notifiche, per 30 minuti, 1 ora, 2 ore o finché non la disattivi.

### Corretto
- Zanzare e altri insetti piccoli e veloci si afferrano molto più facilmente, anche mentre volano via.

## [1.3.7] — 2026-12-11

### Changed
- Webs no longer last forever: after 2–6 hours, when the spider is calm, it eats its old web (as real orb weavers do, to recycle the silk) and spins a new one.
- The web site is drawn at random among good spots (all corners and edges of every allowed display) and avoids the spot of the previous web.

### Modificato
- Le ragnatele non durano più per sempre: dopo 2–6 ore, quando è tranquillo, il ragno mangia la vecchia tela (come fanno i veri ragni tessitori, per riciclare la seta) e ne tesse una nuova.
- Il posto della tela viene estratto a caso tra quelli adatti (tutti gli angoli e i bordi dei monitor consentiti) ed evita il punto della tela precedente.

## [1.3.6] — 2026-12-11

### Fixed
- Settings: clicking a section in the sidebar did nothing, so only General was reachable. The sidebar now uses plain buttons and every section opens.

### Corretto
- Impostazioni: cliccando una sezione nella barra laterale non succedeva nulla, quindi si vedeva solo Generale. Ora la barra usa semplici pulsanti e ogni sezione si apre.

## [1.3.5] — 2026-12-11

### Changed
- A resting spider dozes: once it has settled down, a Zzz appears now and then (less often than when it is asleep).

### Modificato
- Il ragno che riposa sonnecchia: una volta fermo, ogni tanto compare uno Zzz (meno spesso di quando dorme).

## [1.3.4] — 2026-12-11

### Fixed
- Petting works reliably: rub the cursor back and forth over the spider (no click needed). Strokes are read from the cursor position every frame instead of from window events, quick rubbing no longer startles the spider, fewer strokes are needed, and it can be petted while sitting on its web too.

### Corretto
- Le coccole funzionano davvero: strofina il cursore avanti e indietro sopra il ragno (senza cliccare). I passaggi vengono letti dalla posizione del cursore a ogni fotogramma invece che dagli eventi della finestra, lo strofinamento veloce non lo spaventa più, servono meno passaggi e lo si può coccolare anche quando è sulla tela.

## [1.3.3] — 2026-12-11

### Changed
- Corner webs are now triangular and fill the corner: radials are glued to both screen edges, a free bridge line closes the diagonal and the capture spiral follows the triangle. A round web left in a corner by 1.3.x is replaced automatically.
- The spider spins faster, passing through intermediate points of a thread without braking.

### Modificato
- Le ragnatele negli angoli ora sono triangolari e riempiono l'angolo: i raggi sono incollati a entrambi i bordi dello schermo, un filo libero chiude la diagonale e la spirale segue il triangolo. Una tela rotonda lasciata in un angolo dalla 1.3.x viene sostituita automaticamente.
- Il ragno tesse più in fretta, senza frenare nei punti intermedi di un filo.

## [1.3.2] — 2026-12-11

### Fixed
- Settings: the nine sections are now listed in a sidebar, so their names are no longer truncated; the window is larger.

### Corretto
- Impostazioni: le nove sezioni sono in una barra laterale, quindi i nomi non vengono più troncati; la finestra è più grande.

## [1.3.1] — 2026-12-11

### Fixed
- A web spun before 1.3.0 (hanging in the void) is discarded at launch, so the spider spins a new one attached to the screen edges without having to break the old one.

### Corretto
- Una ragnatela tessuta prima della 1.3.0 (appesa nel vuoto) viene eliminata all'avvio, così il ragno ne tesse una nuova attaccata ai bordi dello schermo senza doverla rompere.

## [1.3.0] — 2026-12-11

### Added
- Visible emotions above the spider (hearts, anger mark, sweat drop, "!", "?", Zzz, sparkles) and an angry face. Anger builds up when its web is wrecked and cools down; petting is only welcome when it is calm.
- Mood ("How it feels") in the Den dashboard and in the menu bar, with needs meters.
- Level progress card: points in the level and how many are missing to the next one.
- Prey handling: pick up insects with the mouse; drop them next to the spider to feed it, on the web to leave them there.
- Games: *Lure* (a toy fly on a string follows the cursor) and *Insect rain* (45 seconds); results and records in the Den.
- Seven new insects: crane fly, ladybird, lacewing, mayfly, cabbage white, wasp, dragonfly (13 in total).
- Display settings: all displays, main display only, or a chosen display.
- English language (System / Italiano / English in Settings → General).
- New, more recognisable menu bar icon.

### Changed
- Webs are built in a corner or along an edge of a display, with every anchor line attached to the screen border.
- Unplugging a display moves the spider, its web, its molts and the insects to the remaining display (same corner) instead of deleting them.
- Eating shows the real prey held in the fangs, shrinking while the spider chews, wrapped in a few silk threads (no more white blob).
- Smaller default pixels (1 pt, range 0.5–3); existing saves switch to the new default once.
- Opens at login by default (registered once for the copy in Applications; can be turned off).
- "Nest" is now called **Den** (Italian: **Tana**), and the menu says what it contains.

### Aggiunto
- Emozioni visibili sopra il ragno (cuori, segno di rabbia, goccia di sudore, "!", "?", Zzz, scintille) ed espressione arrabbiata. La rabbia sale quando gli rovini la tela e poi sbollisce; le coccole piacciono solo quando è tranquillo.
- Umore ("Come sta") nella dashboard della Tana e nella barra dei menu, con gli indicatori dei bisogni.
- Scheda della progressione: punti del livello e quanti ne mancano al successivo.
- Prede con il mouse: prendi un insetto e lascialo vicino al ragno per imboccarlo, oppure sulla tela.
- Giochi: *Esca* (una mosca finta su un filo segue il cursore) e *Pioggia di insetti* (45 secondi); risultati e record nella Tana.
- Sette nuovi insetti: tipula, coccinella, crisopa, efemera, cavolaia, vespa, libellula (13 in tutto).
- Impostazioni dei monitor: tutti, solo il principale o uno a scelta.
- Lingua inglese (Come il sistema / Italiano / English in Impostazioni → Generale).
- Nuova icona nella barra dei menu, più riconoscibile.

### Modificato
- Le ragnatele nascono in un angolo o lungo un bordo del monitor, con ogni filo di ancoraggio attaccato al bordo dello schermo.
- Scollegando un monitor, ragno, ragnatela, mute e insetti si spostano su quello rimasto (stesso angolo) invece di essere eliminati.
- Il pasto mostra la preda vera tra i cheliceri, che si rimpicciolisce mentre il ragno mastica, avvolta da pochi fili di seta (niente più ellisse bianca).
- Pixel predefiniti più piccoli (1 pt, da 0,5 a 3); i salvataggi esistenti passano una volta al nuovo valore.
- Si apre all'accesso per impostazione predefinita (registrato una volta per la copia in Applicazioni; si può disattivare).
- "Nest" ora si chiama **Tana**, e la voce di menu dice cosa contiene.

## [1.2.1] — 2026-12-11

### Added
- New pixel-art app icon: a brown spider hanging from its web on a warm cream tile, drawn by the same renderer used on the desktop.
- Bilingual README (English and Italian) with images of the styles and the customization options.
- GitHub Actions workflow that builds the Universal app and DMG and publishes a release when a `v*` tag is pushed.

### Aggiunto
- Nuova icona dell'app in pixel art: un ragno marrone appeso alla sua tela su una piastrella color crema, disegnato dallo stesso renderer del desktop.
- README bilingue (inglese e italiano) con le immagini degli stili e delle opzioni di personalizzazione.
- Workflow GitHub Actions che compila l'app Universal e il DMG e pubblica una release al push di un tag `v*`.

## [1.2.0] — 2026-12-11

### Aggiunto
- Stile **Pixel**, ora predefinito: il ragno è disegnato su una griglia di pixel ancorata al desktop (niente sfarfallio mentre cammina), senza antialiasing, con contorno di un pixel attorno alla sagoma e ingrandimento senza interpolazione. La grandezza dei pixel va da 1 a 4 pt.
- Nido → **Personalizza**, con anteprima dal vivo: stile (Pixel, Morbido, Realistico), nove palette con nome più la scelta automatica, motivo dell'addome (nessuno, puntini, strisce, frecce, cuore), occhi piccoli/medi/grandi, lunghezza delle zampe, corporatura, contorno, guance colorate, grandezza dei pixel, ripristino.
- Le impostazioni dell'aspetto (`SpiderLook`) si salvano con le altre, con decodifica tollerante e valori limitati agli intervalli validi.

### Modificato
- Il disegno stilizzato è meno "arcade": occhi piccoli e lucidi con il secondo paio visibile, zampe dritte a due segmenti con bande chiare, niente guance per default, motivo a frecce, palette più naturali (Bosco, Notte, Cenere, Ruggine, Muschio…). Lo stile carino diventa "Morbido".
- Impostazioni → Aspetto offre i tre stili.

## [1.1.0] — 2026-12-11

### Aggiunto
- Stile **Carino (arcade)**, ora predefinito: corpo tondo e paffuto, occhi grandi con pupille che seguono cursore e prede, battito di ciglia, espressioni (felice quando lo accarezzi o mangia, spaventato, assonnato, concentrato a caccia), guance rosate, zampe corte e cicciotte con piedini colorati, contorno e cel shading, squash & stretch camminando. Sei palette; il disegno sull'addome si arricchisce a ogni muta.
- Impostazioni → Aspetto → "Stile del ragno" per tornare allo stile realistico.
- Il rig IK accetta un fattore di lunghezza delle zampe, così le zampe più corte restano piantate senza scivolare.

## [1.0.0] — 2026-12-11

Prima versione.

### Aggiunto
- Ragno procedurale con otto zampe in IK, andatura a tetrapodi, posture, salti, caduta e oscillazione sul filo di seta.
- Motore comportamentale con 19 stati e personalità derivata dai comportamenti registrati.
- Ragnatela orbicolare tessuta filo per filo, con fisica Verlet, rottura e riparazione.
- Sei specie di insetti con caccia completa: individuazione, avvicinamento, agguato, balzo, cattura, avvolgimento nella seta, pasto.
- XP e livelli senza tetto, mute con esuvia, crescita.
- Overlay trasparente multi-monitor con click-through preciso, Spaces, nascondimento automatico a schermo intero, reazione alle finestre.
- Nest: dashboard, calendario, profilo comportamentale, bestiario, album fotografico, collezione delle mute.
- Menu bar, Impostazioni in 9 categorie, modalità privacy, suoni sintetizzati, notifiche opzionali, avvio al login.
- Persistenza JSON atomica con backup giornalieri, quarantena dei file corrotti e migrazioni.
- Script per app Universal, DMG, notarizzazione e disinstallazione. 59 test automatici.
