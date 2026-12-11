# Aracne

Un ragno virtuale che vive sul desktop del Mac. Cammina, osserva il cursore, tesse ragnatele vere, caccia insetti, cresce, fa la muta e sviluppa una personalità che deriva da ciò che vive con te.

App nativa per macOS (Swift, AppKit, SwiftUI, Core Animation, Core Graphics). Nessun account, nessun server, nessuna telemetria.

## Funzionalità

- **Tre stili**: *Pixel* (predefinito), una pixel art nitida ancorata alla griglia del desktop; *Morbido*, lo stesso disegno con contorni lisci; *Realistico*. Gli occhi seguono il cursore e le prede, sbattono le palpebre e cambiano con l'umore.
- **Personalizzazione**: nel Nido, sezione *Personalizza*, si scelgono palette, motivo dell'addome, grandezza degli occhi, lunghezza delle zampe, corporatura, contorno, guance e grandezza dei pixel, con anteprima dal vivo.
- **Ragno procedurale credibile**: otto zampe articolate (coxa, femore, tibia, metatarso) con cinematica inversa a due ossa, andatura a tetrapodi alternati, ombre che rivelano l'arco delle zampe, peluria, pattern del folium, otto occhi, cheliceri e pedipalpi animati.
- **Motore comportamentale**: macchina a stati con selezione a utilità e 19 stati (idle, cammina, esplora, osserva/insegue il cursore, caccia, attacco, mangia, riposa, dorme, tesse, si arrampica, appeso al filo, pulizia, spavento, fuga, muta, in mano, caduta). Le scelte dipendono da fame, energia, paura, noia, ora del giorno e personalità.
- **Personalità emergente**: curiosità, aggressività, timidezza, attività, propensione alla caccia, interesse per il cursore e attività notturna vengono calcolate da contatori di eventi reali, non da valori casuali.
- **Ragnatela dinamica**: fili di ancoraggio, cornice, raggi, collegamento al mozzo, spirale di cattura e filo di sicurezza, tessuti filo per filo. La tensione è simulata con Verlet; i fili si rompono trascinando il mouse e il ragno li ripara.
- **Insetti**: moscerino, zanzara, mosca, falena, farfalla notturna e lucciola, ognuno con stile di volo, rarità e valore nutritivo propri. Compaiono solo durante il tempo attivo e possono restare impigliati nella tela.
- **Crescita**: XP e livelli senza tetto massimo, mute con esoscheletro abbandonato sul desktop, ragno pallido e morbido subito dopo la muta.
- **Integrazione con macOS**: una finestra overlay trasparente per ogni monitor, click-through dinamico (cattura il mouse solo sopra la sagoma del ragno), Spaces, Retina, si nasconde da solo con le app a schermo intero, reagisce alle finestre che compaiono vicino a lui.
- **Nest**: dashboard, personalizzazione dell'aspetto, calendario delle presenze, profilo comportamentale, bestiario con sagome, album fotografico (automatico e manuale), collezione delle mute, nome personalizzato.
- **Menu bar** per controllare tutto senza aprire finestre; **Impostazioni** in 9 categorie.
- **Privacy**: legge solo la geometria delle finestre, mai titoli o contenuti. Nessuna cattura dello schermo, nessun keylogging. La modalità privacy spegne ogni percezione del desktop.

## Requisiti

- macOS 14 Sonoma o successivo
- Apple Silicon o Intel (Universal Binary)

## Avvio rapido

```bash
./Scripts/test.sh          # test
./Scripts/build_app.sh     # dist/Aracne.app (Universal, firma ad-hoc)
./Scripts/make_dmg.sh      # dist/Aracne-<versione>.dmg
open dist/Aracne.app
```

Per lo sviluppo: `swift build && .build/debug/Aracne`. Con `ARACNE_DATA_DIR=/tmp/aracne` i dati vanno in una cartella separata.

## Documentazione

- [ARCHITECTURE.md](ARCHITECTURE.md): architettura, scelte tecniche, diagrammi, modello dati
- [BUILD.md](BUILD.md): compilazione, firma, notarizzazione, distribuzione, disinstallazione
- [TESTING.md](TESTING.md): strategia di test e risultati
- [docs/API.md](docs/API.md): API interne dei moduli
- [CHANGELOG.md](CHANGELOG.md)

## Licenza

Tutti i diritti riservati.
