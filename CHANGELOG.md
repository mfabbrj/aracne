# Changelog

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
