# API interne

## SpiderCore

### `World`
Simulazione completa. Usarla solo dal main thread.

| Membro | Descrizione |
|---|---|
| `init(save:terrain:config:seed:)` | Crea il mondo dallo stato salvato. Con un seme fisso è deterministico. |
| `update(dt:perception:) -> [WorldEvent]` | Avanza di `dt` secondi (limitato a 1/15). Chiamarlo solo con il ragno visibile e non in pausa. |
| `pose: SpiderPose` | Posa completa per il renderer (coordinate globali). |
| `save: SaveData` | Stato persistente (sola lettura dall'esterno; `mutateSave` per modifiche controllate). |
| `apply(settings:)`, `setTerrain(_:)`, `rename(_:)` | Configurazione. |
| `beginDrag(at:)`, `drag(to:)`, `endDrag(velocity:)`, `poke(at:)`, `pet(amount:)` | Interazioni sul ragno. |
| `cutWeb(from:to:)`, `brushWeb(at:speed:)`, `summon(to:)` | Interazioni con la tela; richiamo. |
| `bodyContains(_:tolerance:)` | Hit test approssimato del corpo. |
| `activity: ActivityLevel` | Indicazione per il frame rate. |
| `markSessionEnd(at:)`, `World.applyOfflineTime(to:now:)` | Contabilità delle sessioni (il tempo offline non dà progressione). |

### `Perception`
Input dalla piattaforma: `cursor`, `windows`, `windowChanges`, `userIdleSeconds`, `date`, `hour`.

### `WorldEvent`
`stateChanged`, `insectAppeared`, `insectStuckInWeb`, `insectCaught`, `insectEscaped`, `insectEaten`, `newSpecies`, `levelUp`, `moltStarted`, `moltCompleted`, `webStarted`, `webCompleted`, `webDamaged`, `webRepaired`, `webAbandoned`, `startled`, `petted`, `poked`, `pickedUp`, `dropped`, `landedJump`, `footstep`, `silkLaid`, `rareBehavior`.

### `BehaviorSelector`
`score(_:_:) -> Double?` è l'utilità pura di uno stato volontario per un `BrainInput`. `best(_:excluding:)` sceglie lo stato migliore. `circadianSleepiness(hour:nocturnality:)` calcola la sonnolenza circadiana.

### `Locomotion` / `LegRig`
`update(dt:command:terrain:speedMultiplier:)` con un `MotorCommand` (bersaglio, velocità, sguardo, `Posture`). Modalità: `beginJump`, `beginHeld`/`updateHeld`, `beginFall`, `beginHanging`, `adjustDragline`, `land`, `teleport`. `rig.poses` contiene le `LegPose` (anca, ginocchio, caviglia, piede con altezze).

### `SpiderWeb`
`init(hub:radius:terrain:seed:)` oppure `init(blueprint:)`. Costruzione: `nextStep`, `layProgress(step:upTo:)`, `completeCurrentStep()`. Danni: `cut(from:to:)`, `repair(thread:)`, `integrity`, `damage`. Fisica: `step(dt:wind:)`, `pluck(at:strength:radius:)`. Query: `captureCheck`, `distanceToSilk`, `nearestNode`, `bounds`, `revision` (si incrementa a ogni modifica visibile).

### `SaveStore`
`load() throws -> SaveData?` (migra, recupera dai backup), `write(_:)` (atomica), `backup(tag:)`, `backupFiles()`, `eraseEverything()`. Per una nuova versione dello schema: incrementare `SaveData.currentSchemaVersion` e aggiungere una `SaveMigration(from: n)` a `SaveStore.defaultMigrations`.

### `Progression`, `Personality`
`xpRequired(forLevel:)`, `level(forXP:)`, `progressToNext(xp:)`, `moltLevel(forMolt:)`, `isMoltDue`, `growthFactor`, `moltMaterial`. `Personality.derive(from:)` e `dominantTraits`.

## SpiderRender

| API | Descrizione |
|---|---|
| `SpiderRenderer.draw(_:in:shadow:)` | Disegna una `SpiderPose` (viva o esuvia) in un contesto in coordinate globali. |
| `SpiderRenderer.hitTest(_:point:tolerance:)` | Hit test sulla sagoma, per il click-through. |
| `InsectRenderer.draw(_:in:silhouette:)` | Insetto (anche avvolto nella seta o come sagoma). |
| `WebRenderer.draw(_:opacity:in:)`, `drawStrand` | Seta. |
| `SceneRenderer.photo(of:)`, `image(of:pixelSize:)`, `standingPose(...)`, `insectImage(...)` | Immagini offscreen; non toccano mai il desktop. |

## AracneKit

`GameController` è la facciata dei comandi usata da menu bar, Nest e Impostazioni: `takePhoto`, `deletePhoto`, `rename`, `update(_:)` e `apply(settings:)`, `hideTemporarily(minutes:)`, `cancelTemporaryHide`, `summon`, `eraseAllDataAndRestart`, `saveNow`, `addListener`/`removeListener` (aggiornamento della UI).
