# Compilazione e distribuzione

## Requisiti

- macOS 14 o successivo
- Swift 6 (Xcode 16+ oppure i soli Command Line Tools)
- Per distribuire: un account Apple Developer con un certificato *Developer ID Application*

Versione minima supportata: **macOS 14.0 Sonoma** (`LSMinimumSystemVersion`). Serve per `NSScreen.displayLink`, `SMAppService` e le API SwiftUI usate.

## Sviluppo

```bash
swift build
ARACNE_DATA_DIR=/tmp/aracne-dev .build/debug/Aracne    # dati separati da quelli reali
```

Con Xcode: `open Package.swift`, scegli lo schema `Aracne` ed esegui.

## Build dell'app

```bash
./Scripts/build_app.sh
```

1. Compila in release per `arm64` e `x86_64` (`swift build --triple …`) e unisce i due binari con `lipo` (Universal Binary).
2. Assembla `dist/Aracne.app`: Info.plist con versione, build e bundle id presi da `Resources/version.env`; `LSUIElement` attivo, quindi niente icona nel Dock.
3. Genera l'icona dal renderer stesso (`Aracne --render-iconset`) e la converte con `iconutil`.
4. Firma: ad-hoc se `SIGN_IDENTITY` non è impostato, altrimenti Developer ID con hardened runtime e timestamp.

Varianti:

```bash
ARCHS=arm64 ./Scripts/build_app.sh                                    # solo Apple Silicon
SIGN_IDENTITY="Developer ID Application: Nome (TEAMID)" ./Scripts/build_app.sh
```

## Versionamento

In `Resources/version.env`: `VERSION` (versione semantica, `CFBundleShortVersionString`), `BUILD_NUMBER` (intero crescente, `CFBundleVersion`) e `BUNDLE_ID`. Aggiorna anche `CHANGELOG.md`.

## DMG

```bash
./Scripts/make_dmg.sh                    # dist/Aracne-<versione>.dmg
SIGN_IDENTITY="Developer ID Application: …" ./Scripts/make_dmg.sh
```

Il DMG (UDZO, compresso) contiene `Aracne.app` e un collegamento ad `Applicazioni` per l'installazione con trascinamento. Viene verificato con `hdiutil verify`.

## Release su GitHub

Il workflow `.github/workflows/release.yml` parte a ogni push di un tag `v*`. Compila l'app Universal e il DMG su un runner macOS, prende le note dalla sezione del CHANGELOG che corrisponde a `VERSION` e pubblica la release con il DMG allegato.

```bash
# aggiorna Resources/version.env e CHANGELOG.md, poi:
git tag v1.2.1 && git push origin v1.2.1
```

Il workflow si può avviare anche a mano dalla scheda Actions. Senza `SIGN_IDENTITY` l'app è firmata ad-hoc e non è notarizzata.

## Notarizzazione

Una sola volta, per salvare le credenziali nel portachiavi:

```bash
xcrun notarytool store-credentials aracne-notary \
  --apple-id <apple-id> --team-id <TEAMID> --password <password-specifica-per-app>
```

A ogni release:

```bash
SIGN_IDENTITY="Developer ID Application: …" ./Scripts/build_app.sh
SIGN_IDENTITY="Developer ID Application: …" ./Scripts/make_dmg.sh
NOTARY_PROFILE=aracne-notary ./Scripts/notarize.sh    # submit --wait, staple, validate, spctl
```

Entitlements: hardened runtime senza eccezioni (`Resources/Aracne.entitlements`). L'app non usa la rete e non serve App Sandbox per la distribuzione Developer ID.

## Permessi macOS

| Funzione | Permesso | Quando |
|---|---|---|
| Posizione del cursore, trascinamento globale | nessuno | sempre |
| Geometria delle finestre | nessuno (non legge titoli né pixel) | se "percepisce le finestre" è attivo |
| Notifiche | Notifiche | solo quando l'utente le attiva nelle Impostazioni |
| Avvio al login | elemento di login (Impostazioni di Sistema) | solo se attivato |

Registrazione schermo, Accessibilità e Monitoraggio input **non** vengono mai richiesti.

## Installazione

Apri il DMG e trascina Aracne in Applicazioni. Al primo avvio compare l'icona del ragno nella barra dei menu.

## Disinstallazione

Da Impostazioni → Generale → "Elimina tutti i dati" si azzera il ragno. Per rimuovere tutto:

```bash
./Scripts/uninstall.sh
```

Lo script rimuove l'app, `~/Library/Application Support/Aracne`, le preferenze, la cache e lo stato salvato. L'elemento di login decade da solo quando l'app viene eliminata.
