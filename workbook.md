# MacMiner — Workbook di progetto

> Diario del progetto: decisioni, appunti, domande aperte. Le nuove decisioni si aggiungono in fondo al **Log decisioni** (§10).

**Stato:** 🟢 v1.0.0, prima versione giocabile. Presentazione in `README.md`, convenzioni in `AGENTS.md`.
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

Due monete (decisione dell'utente del 2026-12-22, rivede la scelta iniziale "pixel non spendibili"):

| Valuta         | Come si ottiene                                    | A cosa serve                                                    |
| -------------- | -------------------------------------------------- | --------------------------------------------------------------- |
| **Pixel** (px) | Ogni strato rotto (HP dello strato × Carrello)     | Potenziamenti di scavo: Piccone, Squadra, Carrello, Trivella    |
| **Gemme** 💎   | Ritrovamenti casuali nei blocchi, Contratti        | Potenziamenti speciali: Lanterna, Dinamite, Geologo, Ascensore  |

Una gemma vale sempre un numero intero: `valore del tipo × (1 + 1% per metro) × Geologo`, arrotondato.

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

## 5. Potenziamenti e bilanciamento endless

Modello rifatto il 2026-12-22 perché il gioco era lentissimo: la simulazione dava **3 acquisti nella prima ora** e una gemma ogni ~3 minuti. Inoltre ogni livello valeva +5%, impercettibile. Numeri in `Sources/MacMinerCore/Balance.swift` e `Upgrades.swift`; il test `pacing` controlla il ritmo a ogni modifica.

**Regole**
- **Effetti a scalini:** `effetto = (1 + passo × livello) × 2^traguardi`. I traguardi cadono ogni 25 livelli (25, 50, 75…): lì l'effetto raddoppia e il piccone cambia materiale (Legno → Pietra → Ferro → Oro → Diamante → Ossidiana).
- **Costi per singolo potenziamento**, senza inflazione globale: `costo = base × g^min(liv, 20) × g_tardo^max(0, liv − 20)`. La crescita è ripida nei primi 20 livelli (~×1,75), così gli acquisti arrivano subito e poi si diradano, e più dolce dopo (~×1,25), così nel lungo periodo non c'è un muro.
- `HP(d) = 10 × 1,045^d`; il piccone di legno fa 5 danni (2 colpi per strato).
- Pixel per strato = HP × Carrello, quindi px/s = DPS × Carrello e il reddito non dipende dalla profondità.
- `P(gemma per blocco) = 2% + 18% × (1 − 0,9^Lanterna)`, ×3 durante una vena di gemme.
- Dinamite: ogni 30 s un'esplosione che vale `6 s × (1 + liv − 1) × 2^traguardi` di scavo.

| Potenziamento   | Moneta | Effetto (passo per livello)             | Base   | g / g tardo | Sblocco |
| --------------- | ------ | --------------------------------------- | ------ | ----------- | ------- |
| Piccone         | px     | danno a colpo, +0,75 (×5 danni)         | 50     | 1,75 / 1,25 | —       |
| Squadra di nani | px     | colpi/s, +0,3; nani a Lv 1, 4, 10       | 140    | 1,77 / 1,26 | —       |
| Carrello        | px     | pixel per strato, +0,5                  | 350    | 1,79 / 1,27 | —       |
| Lanterna        | 💎     | probabilità di gemma (tetto 20%)        | 3      | 1,6 / 1,35  | —       |
| Trivella        | px     | danno, +0,1                             | 15.000 | 1,81 / 1,28 | 100 m   |
| Dinamite        | 💎     | secondi di scavo per esplosione         | 8      | 1,6 / 1,35  | 200 m   |
| Geologo         | 💎     | valore delle gemme, +0,25; più rare    | 15     | 1,7 / 1,4   | 350 m   |
| Ascensore       | 💎     | limite offline: 8 h + 2 h a livello     | 20     | 2 / 2       | 500 m   |

**Chiarezza degli effetti.** Ogni riga della Bottega mostra prima → dopo e il guadagno in % di pixel/s o gemme/s. Sotto c'è una barra di dettaglio con la conseguenza concreta: "Colpi per strato: 3 → 2", "Si unisce Ilsa!", "Una gemma ogni ~40 blocchi → ~30". Mostra anche il prossimo traguardo. Il consiglio **Conviene!** indica il miglior aumento di reddito per costo, separatamente per pixel e per gemme.

**Contratti della gilda.** Ce ne sono sempre 3 attivi, di tipo diverso: rompi N strati, raggiungi X m, trova N gemme, compra N livelli, dai N colpi col mouse. I bersagli sono calcolati sulla velocità attuale, per circa 2–4 minuti di gioco (la profondità tiene conto degli strati che si induriscono). Il premio è di `2 + contratti/3` gemme e `30 + 6 × contratti` secondi di produzione in pixel (cresce fino a 40 contratti). Hanno una scheda tutta loro, con un pallino quando ce n'è uno da riscuotere.

**Ritmo simulato** (giocatore che compra sempre "Conviene!" e riscuote i contratti, senza mai cliccare):

| Tempo  | Profondità | Acquisti | Attesa tra acquisti |
| ------ | ---------- | -------- | ------------------- |
| 11 s   | —          | primo    | —                   |
| 5 min  | 120 m      | 43       | ~16 s               |
| 1 h    | 229 m      | 89       | ~2,5 min            |
| 4 h    | 335 m      | 165      | ~6,5 min            |
| 1 g    | 474 m      | 294      | ~30 min             |
| 7 g    | 615 m      | 422      | ~2 h                |

Prima del rifacimento, dopo 1 h si era a 87 m con 3 acquisti. Nel lungo periodo il ritmo rallenta molto: il prestigio (fase 2) servirà a ripartire.

Salvataggi **v3**: i livelli, le gemme e i record restano. I pixel spendibili partono da zero. Se con i nuovi HP lo strato attuale fosse troppo duro, si risale fino a uno strato che si rompe in ~10 s. I campi nuovi si scrivono solo se diversi dal valore iniziale, così il checksum dei file v1/v2 resta valido.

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

UI "nanica": fondi in nero tenue e grigio canna di fucile, bordi in ferro, bottoni in ottone battuto, livelli in rame, accenti arancio brace. Niente viola (richiesta dell'utente). Font pixel nella scena, SF Pro nel popover.
Icona dell'app: nano col piccone alzato davanti a una gemma sospesa, in pixel art 48×48 composta a 1024 px con luci, sfondo sfocato, raggi e bokeh (`App/AppIcon.swift`, anteprima in `docs/mockups/app-icon.png`).
Qualità: **Alta** (tutti gli strati), **Bilanciata** (senza tilt-shift e pulviscolo), **Risparmio** (pixel piatti, 15 fps).

## 8. Architettura tecnica

- ✅ **App nativa macOS in Swift** (decisione dell'utente, 2026-12-22). Niente web view né artifacts: l'anteprima HTML in `docs/mockups/` serve solo a valutare il look.
- **Linguaggio e UI:** Swift 6 + SwiftUI per i contenuti del popover. AppKit (`NSStatusItem` + `NSPopover`) per la menu bar, perché dà più controllo di `MenuBarExtra`: clic destro, titolo con cifre a larghezza fissa, icona animata.
- **Rendering della scena:** **SpriteKit** in un `SKView` dentro il popover. I tre piani (sfondo, scena, primo piano) sono pixel art 184×122 disegnata in software e caricata in `SKMutableTexture` con filtro _nearest_. Le luci sono due mappe a metà risoluzione con filtro lineare: buio in `.multiply`, bagliori in `.add`. Sfocature con `CIGaussianBlur`, tilt-shift con un `CIFilter` personalizzato (`CIMaskedVariableBlur`).
  - _Scartato:_ SceneKit, che Apple ha deprecato (WWDC25).
  - _Alternativa:_ RealityKit con sprite su piani 3D (HD-2D "vero"). Più fedele, ma più pesante e complesso per un'app da menu bar. Da rivalutare se SpriteKit non basta.
- **Motore separato dal rendering:** `GameEngine` in Swift puro, testabile, con tick logico a 10 Hz; le formule stanno tutte in `Balance.swift`.
- **Persistenza:** JSON `Codable` in `~/Library/Application Support/MacMiner/save.json`, con versione dello schema e checksum FNV-1a. Salvataggio ogni 30 s, alla chiusura del popover, all'uscita e prima dello stop.
- **Export / import:** `NSSavePanel` / `NSOpenPanel` su file `.json` con `app`, `version`, `savedAt`, `state`, `checksum`. L'import rifiuta file non validi, alterati o di una versione più recente; mostra il confronto e chiede conferma; salva un backup della partita corrente in `Application Support/MacMiner/backups/`. I salvataggi di versioni vecchie passano per le migrazioni dello schema.
- **Offline:** al rientro, e dopo lo stop del Mac, si calcola il tempo trascorso e si simula in forma analitica (non tick per tick), entro il limite dell'Ascensore. Il riepilogo "Bentornato" compare se si è stati via più di 60 s.
- **Notifiche:** solo per gemme rare (Smeraldo o superiore), opzionali, senza suono, al massimo una ogni 10 minuti.
- **Avvio al login:** `SMAppService.mainApp`.
- **Numeri grandi:** tipo `Big` (mantissa × 10^esponente), formattato come K / M / B / T / aa…zz, poi in notazione scientifica. I valori al secondo (`NumberFormat.rate`) mostrano sempre almeno tre cifre significative (es. gemme/s "0,0123"), così ogni acquisto si nota.
- **Risparmio energetico:** `SKView.isPaused = true` a popover chiuso; titolo della menu bar aggiornato a 1 Hz.
- **Target:** macOS 15 o successivo.
- **Progetto:** pacchetto SwiftPM, senza progetto Xcode.
  - `Sources/MacMinerCore`: motore, bilanciamento, numeri, salvataggi; testabile.
  - `Sources/MacMiner`: `App/`, `UI/`, `Scene/`, `Pixel/`.
  - `Tests/MacMinerCoreTests`: Swift Testing.
- **Build:** `scripts/build-app.sh` crea `build/MacMiner.app` con `Info.plist` (LSUIElement), icona generata dall'app (`--render-icon` + `iconutil`) e firma ad-hoc. Con `SIGN_IDENTITY="Developer ID Application: …"` firma con hardened runtime. Per distribuirla poi: `ditto -c -k --keepParent build/MacMiner.app MacMiner.zip`, `xcrun notarytool submit MacMiner.zip --keychain-profile <profilo> --wait`, `xcrun stapler staple build/MacMiner.app`.
- **Configurazione:** versione, bundle id, macOS minimo, copyright e identità di firma stanno in `config/app.env`, letto da `scripts/build-app.sh` (le variabili d'ambiente omonime hanno la precedenza). Il bilanciamento resta in Swift (`Balance.swift`, `Upgrades.swift`), perché è tipizzato e verificato dal test `pacing`. Le preferenze dell'utente stanno in `UserDefaults`.
- **Toolchain:** se `xcode-select` punta ai Command Line Tools, esportare `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (lo script lo fa da solo). Test: `swift test`.
- **Strumenti di sviluppo:** `MacMiner --snapshot out.png [--popover [--with-scene] [--tab shop|contracts|stats|options]] [--depth N] …` rende la scena o il popover in un PNG (elenco completo dei flag in `AGENTS.md`); `--open` apre il popover all'avvio.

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
| 2026-12-22 | Dettaglio dello stack: SwiftUI + AppKit + SpriteKit                                | ✅ risposta utente  |
| 2026-12-22 | Pixel come punteggio, non spendibili                                               | ✅ risposta utente  |
| 2026-12-22 | Minatori = squadra di nani fantasy con nomi e personalità                          | ✅ richiesta utente |
| 2026-12-22 | Import del salvataggio, oltre all'export                                           | ✅ richiesta utente |
| 2026-12-22 | Rottura dei blocchi in più fasi (crepe, poi frantumazione)                         | ✅ richiesta utente |
| 2026-12-22 | macOS 15 minimo; nome MacMiner; pixel art generata dal codice; app muta            | ✅ risposta utente  |
| 2026-12-22 | Distribuzione: uso personale (firma ad-hoc) o Developer ID + notarizzazione        | ✅ risposta utente  |
| 2026-12-22 | Bilanciamento endless con inflazione globale ρ = 1,05 e numeri `Big`               | ✅                  |
| 2026-12-22 | Progetto SwiftPM + script di build al posto di un progetto Xcode                   | ✅                  |
| 2026-12-22 | Conferme di import e reset con `NSAlert` nativi invece di un modale nel popover    | ✅                  |
| 2026-12-22 | Icona dell'app HD-2D "epica": nano, piccone alzato, gemma sospesa                  | ✅ richiesta utente |
| 2026-12-22 | UI in nero tenue / canna di fucile con metalli nanici (ottone, bronzo, rame)       | ✅ richiesta utente |
| 2026-12-22 | Ogni acquisto visibile: danno/HP ×100 (px/s interi da 100), valori/s a 3 cifre     | ✅ richiesta utente |
| 2026-12-22 | Economia a due monete: pixel per lo scavo, gemme per gli speciali                  | ✅ richiesta utente |
| 2026-12-22 | Effetti a scalini con raddoppio ogni 25 livelli; costi per singolo potenziamento   | ✅ richiesta utente |
| 2026-12-22 | Bottega con prima → dopo, conseguenza concreta, traguardo e consiglio "Conviene!"  | ✅ richiesta utente |
| 2026-12-22 | Contratti della gilda (3 obiettivi brevi) in una scheda propria                     | ✅ richiesta utente |
| 2026-12-22 | Popover senza scroll: pannello fisso, una riga per potenziamento, dettaglio in basso | ✅ richiesta utente |
| 2026-12-22 | Fix: i salvataggi v1/v2 risultavano "manomessi" dopo l'aggiunta di campi nuovi     | ✅                  |
| 2026-12-22 | Versione 1.0.0: prima versione giocabile                                             | ✅ richiesta utente |
| 2026-12-22 | `README.md` con screenshot generati da `--snapshot`, `AGENTS.md` con le convenzioni   | ✅ richiesta utente |
| 2026-12-22 | `config/app.env` per i dati di packaging; il bilanciamento resta in Swift             | ✅                  |

## 11. Appunti

- Un'app da menu bar resta sempre in esecuzione: ogni timer va giustificato. Niente render a popover chiuso.
- Le gemme visibili in anticipo nei blocchi sotto il minatore sono la principale fonte di "ancora un minuto". Da tenere.
- La Lanterna collega bilanciamento e grafica (più livelli, più luce): cercare altri potenziamenti con un effetto visivo (Piccone → materiale, Minatori → aiutanti).
- Nell'anteprima i numeri sono accelerati per mostrare in pochi secondi gemme, sblocchi e cambio di bioma. Nell'app vera il primo strato richiede ~10 s: l'inizio è lento per scelta.
- L'animazione dei colpi è separata dal danno, che è continuo, e va al massimo a 3 colpi/s, anche con DPS altissimi.
- Le gemme nei blocchi sono deterministiche (hash del seme), quindi la scena le mostra prima che il blocco si rompa.
- Prossimi passi possibili: prestigio "Rinascita dal Nucleo" a 1000 m, traguardi, notarizzazione.
