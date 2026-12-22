# macMiner — Workbook di progetto

> Diario del progetto: decisioni, appunti, domande aperte. Le nuove decisioni si aggiungono in fondo al **Log decisioni** (§10).

**Stato:** 🟡 Concept, in attesa di conferma prima di scrivere codice.
**Anteprima UI interattiva:** [`docs/mockups/ui-preview.html`](docs/mockups/ui-preview.html) (aprire nel browser)
**Nome:** _macMiner_ (provvisorio)

---

## 1. Visione

Un idle game per macOS che vive **solo nella menu bar**. Un'icona a forma di piccone mostra i **pixel minati al secondo**; al clic si apre un popover con la **miniera in stile HD-2D** e il negozio dei **potenziamenti**, pagati in **gemme** trovate a caso scavando. Il gioco avanza anche a popover chiuso e ad app spenta (progresso offline).

**Ispirazione:** _Pixel Miner_ (Pebble, WearGa, 2015). La pagina dello store riporta solo il pitch: _"Become the greatest miner in the Pixelverse. How deep can you go?"_. Non elenca le meccaniche, quindi quelle descritte qui sono una nostra interpretazione. Dal riferimento prendiamo l'idea centrale: **la profondità come progressione**.

Principi:

- **Peso zero:** a popover chiuso l'app non deve consumare CPU (niente render, titolo aggiornato 1 volta al secondo).
- **Colpo d'occhio:** la menu bar dice subito quanto stai producendo.
- **Sessioni da 30 secondi:** apri, compri un potenziamento, chiudi.

## 2. Core loop

1. Una **squadra di nani** scava da sola **uno strato alla volta** (uno strato è largo 3 blocchi, sotto i piedi della capo scavo).
2. Ogni strato ha **HP** che crescono con la profondità e rende **pixel**, che crescono anch'essi. A ogni colpo i blocchi si **crepano**; quando gli HP finiscono si **frantumano** in schegge.
3. Ogni blocco rotto può contenere una **gemma**. Le gemme si **vedono in anticipo**, incastonate nei blocchi sotto il minatore: creano attesa.
4. Gemme → **potenziamenti** → si scava più veloce → si va più in profondità → **nuovi strati (biomi)** e nuovi potenziamenti.
5. Un clic sulla scena dà un **colpo manuale** extra, per chi vuole giocare attivamente.

## 3. Valute

| Valuta         | Come si ottiene          | A cosa serve                                                                                 |
| -------------- | ------------------------ | -------------------------------------------------------------------------------------------- |
| **Pixel** (px) | Ogni strato rotto        | Punteggio principale, mostrato come px/s in menu bar; traguardi; base del prestigio (fase 2) |
| **Gemme** 💎   | Drop casuale dai blocchi | **Unica valuta per i potenziamenti** (come da richiesta)                                     |

Tipi di gemma (bozza): il valore indica quante gemme vale un ritrovamento.

| Gemma    | Valore | Rarità | Da    |
| -------- | ------ | ------ | ----- |
| Quarzo   | 1      | 50%    | 0 m   |
| Rubino   | 2      | 25%    | 0 m   |
| Zaffiro  | 3      | 13%    | 50 m  |
| Smeraldo | 5      | 8%     | 200 m |
| Ametista | 8      | 3%     | 200 m |
| Diamante | 25     | 1%     | 500 m |

## 4. Funzionalità da integrare

### MVP (v0.1)

- [ ] App solo menu bar (`LSUIElement`, nessuna icona nel Dock)
- [ ] Status item: piccone pixel-art (template image, si adatta a tema chiaro/scuro) + px/s, aggiornato 1 volta al secondo
- [ ] Visualizzazione configurabile: solo icona / icona + px/s / icona + px/s + gemme
- [ ] Animazione dell'icona quando si trova una gemma (flash di circa 1 s)
- [ ] Clic sinistro: popover di gioco. Clic destro: menu (Apri, Pausa, Avvia al login, Impostazioni…, Esci)
- [ ] Popover: HUD (pixel, px/s, gemme, profondità), scena HD-2D, schede Potenziamenti / Statistiche / Opzioni
- [ ] Scena: squadra di nani animata, strati a gradoni, gemme visibili nei blocchi, particelle, testi fluttuanti, barra HP dello strato
- [ ] Rottura dei blocchi in più fasi: vibrazione al colpo, crepe che si allargano col danno, crepe incandescenti e polvere quando il blocco sta per cedere, frantumazione in 9 schegge
- [ ] Nani con nome, ruolo, colori e battute proprie (fumetti quando trovano una gemma), elencati in Statistiche
- [ ] Simulazione idle: colpi/s, danno, HP strato, resa in pixel, probabilità di gemma
- [ ] Negozio: 8 potenziamenti a **costo esponenziale**, acquisto ×1 / ×10 / MAX, sblocco in base alla profondità
- [ ] Salvataggio automatico e **progresso offline** (limite base 8 h) con schermata "Bentornato"
- [ ] **Esporta / Importa salvataggio** (file `.json`): controlli su formato, versione e checksum; confronto "attuale / dal file" e conferma prima di sostituire; backup automatico della partita corrente
- [ ] Statistiche: pixel totali, blocchi, gemme per tipo, profondità massima, tempo di gioco
- [ ] Opzioni: qualità grafica (Alta / Bilanciata / Risparmio), contenuto della menu bar, avvio al login, notifiche, reset

### v0.2

- [ ] 5 biomi completi con palette, luci e gemme proprie
- [ ] Eventi: _Vena di gemme_ (probabilità ×3 per un tempo limitato), _Forziere_ da cliccare, _Dinamite_
- [ ] Notifiche di sistema per le gemme rare (attivabili)
- [ ] Achievement
- [ ] Suoni opzionali (colpo, gemma, acquisto)

### v0.3+

- [ ] **Prestigio, "Rinascita dal Nucleo":** a 1000 m si azzera la run in cambio di _Frammenti di Nucleo_, che danno un moltiplicatore permanente
- [ ] Skin del piccone e del minatore
- [ ] Widget (WidgetKit) per il Centro Notifiche / la scrivania
- [ ] Sincronizzazione del salvataggio via iCloud

## 5. Potenziamenti (bozza di bilanciamento)

Costo del livello _n_: `costo(n) = ceil(base × rⁿ)`. Comprare _k_ livelli insieme: `base · rⁿ · (rᵏ − 1) / (r − 1)`.

| Potenziamento   | Effetto                                                                                                   | Costo base 💎 | Crescita r | Sblocco |
| --------------- | --------------------------------------------------------------------------------------------------------- | ------------- | ---------- | ------- |
| Piccone         | +1,5 danno a colpo; nuovo materiale ogni 10 livelli (legno → pietra → ferro → oro → diamante → ossidiana) | 5             | ×1,15      | —       |
| Squadra di nani | +0,15 colpi/s; nuovi nani nella scena a Lv 1, 4 e 10                                                      | 8             | ×1,17      | —       |
| Carrello        | +10% pixel per strato                                                                                     | 20            | ×1,20      | —       |
| Lanterna        | +1,2% probabilità di gemma; **raggio di luce più ampio nella scena**                                      | 30            | ×1,22      | —       |
| Trivella        | +25 danno/s continuo                                                                                      | 120           | ×1,18      | 100 m   |
| Dinamite        | Ogni 30 s fa saltare (Lv + 2) strati                                                                      | 250           | ×1,25      | 200 m   |
| Geologo         | Gemme rare +15% a livello                                                                                 | 400           | ×1,30      | 350 m   |
| Ascensore       | +2 h di progresso offline                                                                                 | 600           | ×1,35      | 500 m   |

Formule di simulazione (prima bozza, usate nell'anteprima con ritmo accelerato):

- `HP(d) = 25 × 1,006^d`
- `pixel(d) = 400 × 1,01^d × (1 + 0,1 · Carrello)`
- `px/s = (colpi/s × danno + DPS trivella) / HP(d) × pixel(d)`
- `P(gemma per blocco) = 5% + 1,2% · Lanterna`. È alta per la demo; nel gioco vero va tarata, probabilmente tra 2% e 5%.

## 6. Biomi

| Bioma                | Profondità | Atmosfera (luci HD-2D)                   |
| -------------------- | ---------- | ---------------------------------------- |
| Terriccio            | 0–50 m     | Radici, argilla, torce calde             |
| Roccia               | 50–200 m   | Travi di legno, lanterne appese          |
| Caverne di cristallo | 200–500 m  | Cristalli viola luminescenti, bokeh      |
| Falde di magma       | 500–1000 m | Crepe di lava, bagliore arancio, foschia |
| Nucleo antico        | 1000 m+    | Rovine dorate, accesso al prestigio      |

## 6b. La squadra di nani

I minatori sono **nani in stile fantasy**: elmo con corna e lampada, barba folta, corporatura tozza. Ognuno ha nome, ruolo, colori (barba, tunica, elmo) e battute proprie. Nomi originali, non presi da opere esistenti.

| Nano                | Ruolo                               | Arriva con    | Aspetto                                   |
| ------------------- | ----------------------------------- | ------------- | ----------------------------------------- |
| Brunilda Barbaferro | Capo scavo (personaggio principale) | inizio        | Barba rossa, tunica verde                 |
| Durgo Martelloscuro | Spaccaroccia                        | Squadra Lv 1  | Barba nera, tunica blu, elmo scuro        |
| Ilsa Occhiodoro     | Cercagemme                          | Squadra Lv 4  | Barba bionda, tunica viola                |
| Bofrik Pietrabianca | Veterano                            | Squadra Lv 10 | Barba bianca, tunica rossa, elmo d'ottone |

Idee per dopo: abilità passive per nano (per esempio Ilsa +gemme), skin, nuovi nani a livelli più alti.

## 7. Direzione artistica HD-2D

Pixel art nitida (tile da 12–16 px, sprite da 10×12) dentro una scena con profondità e luce "da diorama". Strati di rendering, dal fondo:

1. **Sfondo** in parallasse (0,55×), sfocato e scurito
2. **Blocchi e personaggi** in pixel art nitida, filtro _nearest_; crepe procedurali e schegge in pixel art
3. **Illuminazione dinamica:** oscurità ambientale, scavata dalle luci (lampada del casco, torce, gemme)
4. **Bloom e bagliori** additivi
5. **Pulviscolo** che brilla vicino alle luci
6. **Primo piano** in parallasse (1,35×) molto sfocato, per la profondità di campo
7. **Tilt-shift:** bande alta e bassa sfocate (effetto miniatura)
8. **Vignettatura e color grading** (ombre fredde, luci calde)

UI: pannelli scuri con filetto dorato (ispirazione JRPG), font pixel per numeri e titoli, SF Pro per i testi lunghi.
Qualità: **Alta** (tutti gli strati), **Bilanciata** (senza tilt-shift e pulviscolo), **Risparmio** (pixel piatti, 15 fps).

## 8. Architettura tecnica

- ✅ **App nativa macOS in Swift** (decisione dell'utente, 2026-12-22). Niente web view né artifacts: l'anteprima HTML in `docs/mockups/` serve solo a valutare il look.
- **Linguaggio e UI:** Swift 6 + SwiftUI per i contenuti del popover. AppKit (`NSStatusItem` + `NSPopover`) per la menu bar, perché dà più controllo di `MenuBarExtra`: clic destro, titolo con cifre a larghezza fissa, icona animata.
- **Rendering della scena:** **SpriteKit** in un `SKView` dentro il popover. Luci con `SKLightNode` e normal map; post-processing (bloom, tilt-shift, vignetta, grading) con `SKEffectNode`/Core Image o shader Metal (`SKShader`).
  - _Scartato:_ SceneKit, che Apple ha deprecato (WWDC25).
  - _Alternativa:_ RealityKit con sprite su piani 3D (HD-2D "vero"). Più fedele, ma più pesante e complesso per un'app da menu bar. Da rivalutare se SpriteKit non basta.
- **Motore separato dal rendering:** `GameEngine` in Swift puro, testabile, con tick logico a 10 Hz; le formule stanno tutte in `Balance.swift`.
- **Persistenza:** JSON `Codable` in `~/Library/Application Support/macMiner/save.json`, con versione dello schema. Salvataggio ogni 30 s, alla chiusura e prima dello stop.
- **Export / import:** `NSSavePanel` / `NSOpenPanel` su file `.json` con `app`, `version`, `savedAt`, `state`, `checksum`. L'import rifiuta file non validi, alterati o di una versione più recente; mostra il confronto e chiede conferma; salva un backup della partita corrente in `Application Support/macMiner/backups/`. I salvataggi di versioni vecchie passano per le migrazioni dello schema.
- **Offline:** al rientro si calcola il tempo trascorso e si simula in forma analitica (non tick per tick), entro il limite in ore.
- **Avvio al login:** `SMAppService.mainApp`.
- **Numeri grandi:** `Double`, formattati come K / M / B / T / aa / ab…
- **Risparmio energetico:** `SKView.isPaused = true` a popover chiuso; titolo della menu bar aggiornato a 1 Hz.
- **Target:** macOS 14 Sonoma o successivo (da confermare).
- **Struttura del progetto (bozza):** `App/` (AppDelegate, StatusItem), `Engine/` (stato, simulazione, bilanciamento, salvataggi), `Scene/` (SpriteKit, effetti), `UI/` (SwiftUI), `Assets/` (sprite, palette), `Tests/`.

## 9. Domande aperte

1. **Pixel spendibili?** no, solo punteggio, traguardi e prestigio; i potenziamenti si pagano solo in gemme. Alternativa: piccoli acquisti in pixel (per esempio cosmetici).
2. **Versione minima di macOS:** 15
3. **Asset grafici:** pixel art generata dal codice, come nell'anteprima.
4. **Nome definitivo** MacMiner.
5. **Distribuzione:** solo uso personale o app notarizzata scaricabile
6. **Suoni:** no, per ora deve essere muta.
7. **Tasso di drop reale delle gemme** è un idle game endless, parti lentamente per garantire poi progressione infinita
8. **Rendering in Swift:** SpriteKit

## 10. Log decisioni

| Data       | Decisione                                                                          | Stato               |
| ---------- | ---------------------------------------------------------------------------------- | ------------------- |
| 2026-12-22 | Inizializzati il repo git e questo workbook                                        | ✅                  |
| 2026-12-22 | Gioco solo in menu bar: icona piccone + px/s, popover al clic                      | ✅ richiesta utente |
| 2026-12-22 | Potenziamenti pagati in gemme (drop casuale), costi esponenziali                   | ✅ richiesta utente |
| 2026-12-22 | Stile grafico HD-2D                                                                | ✅ richiesta utente |
| 2026-12-22 | Anteprima UI come pagina HTML interattiva in `docs/mockups/`                       | ✅                  |
| 2026-12-22 | App nativa macOS in Swift; anteprime come file locali nel repo, non come artifacts | ✅ richiesta utente |
| 2026-12-22 | Dettaglio dello stack: SwiftUI + AppKit + SpriteKit                                | 🟡 proposta         |
| 2026-12-22 | Pixel come punteggio, non spendibili                                               | 🟡 proposta         |
| 2026-12-22 | Minatori = squadra di nani fantasy con nomi e personalità                          | ✅ richiesta utente |
| 2026-12-22 | Import del salvataggio, oltre all'export                                           | ✅ richiesta utente |
| 2026-12-22 | Rottura dei blocchi in più fasi (crepe, poi frantumazione)                         | ✅ richiesta utente |

## 11. Appunti

- Un'app da menu bar resta sempre in esecuzione: ogni timer va giustificato. Niente render a popover chiuso.
- Le gemme visibili in anticipo nei blocchi sotto il minatore sono la principale fonte di "ancora un minuto". Da tenere.
- La Lanterna collega bilanciamento e grafica (più livelli, più luce): cercare altri potenziamenti con un effetto visivo (Piccone → materiale, Minatori → aiutanti).
- Nell'anteprima i numeri sono accelerati per mostrare in pochi secondi gemme, sblocchi e cambio di bioma.
