# AGENTS.md — Convenzioni di MacMiner

Istruzioni per chi lavora sul codice, persone o agenti AI. Il diario delle decisioni, con il perché di ogni scelta, è in [`workbook.md`](workbook.md).

## Il progetto in breve

MacMiner è un idle game che vive nella menu bar di macOS. Una squadra di nani scava una miniera in pixel art HD-2D e il popover ospita la scena, la bottega dei potenziamenti, i contratti della gilda e le opzioni.

- **Solo app nativa macOS in Swift.** Niente web view, Electron, pagine HTML di anteprima o artifacts. Le anteprime si fanno con lo strumento `--snapshot` dell'app.
- **Lingua:** testi dell'interfaccia, commenti, documentazione, nomi dei test e messaggi di commit sono in **italiano**. Gli identificatori Swift sono in inglese.
- **Target:** macOS 15 o successivo, Swift 6 (concorrenza stretta), pacchetto SwiftPM senza progetto Xcode.

## Struttura

| Percorso                       | Contenuto                                                                    |
| ------------------------------ | ---------------------------------------------------------------------------- |
| `Sources/MacMinerCore/`        | Motore puro: stato, bilanciamento, potenziamenti, contratti, salvataggi, `Big` |
| `Sources/MacMiner/App/`        | `main.swift`, menu bar (`StatusBarController`), `AppModel`, icona, strumenti dev |
| `Sources/MacMiner/UI/`         | SwiftUI del popover: `PopoverView`, `Panels` (schede), `Theme`               |
| `Sources/MacMiner/Scene/`      | Scena SpriteKit HD-2D ed effetti                                             |
| `Sources/MacMiner/Pixel/`      | Pixel art disegnata via codice e font pixel                                  |
| `Tests/MacMinerCoreTests/`     | Test con Swift Testing (suite: Big, Formattazione, Bilanciamento, Motore, Salvataggi) |
| `scripts/build-app.sh`         | Compila e assembla `build/MacMiner.app`                                      |
| `config/app.env`               | Identità e packaging dell'app: nome, versione, bundle id, firma              |
| `docs/screenshots/`            | Immagini del README, generate con `--snapshot`                               |

`MacMinerCore` non importa AppKit, SwiftUI né SpriteKit: tutta la logica di gioco sta lì ed è testabile senza interfaccia.

## Comandi

Se `xcode-select` punta ai Command Line Tools, prima esporta:

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
```

```bash
swift build                 # debug
swift test                  # tutti i test devono passare prima di ogni commit
scripts/build-app.sh        # build/MacMiner.app, firma ad-hoc
open build/MacMiner.app
```

Strumenti di sviluppo dell'eseguibile (`.build/debug/MacMiner …`):

| Flag                                   | Effetto                                                                  |
| -------------------------------------- | ------------------------------------------------------------------------ |
| `--snapshot out.png`                   | Rende la scena in un PNG ed esce                                         |
| `--popover`                            | …rende invece l'intero popover                                           |
| `--with-scene`                         | …con un fotogramma vero della scena (senza, lo sfondo è neutro)          |
| `--tab shop\|contracts\|stats\|options` | Scheda del popover da mostrare                                          |
| `--depth N --squad N --pickaxe N`      | Stato di partenza dello snapshot                                         |
| `--gems X --pixels X --purchases N`    | Monete e acquisti dello snapshot                                         |
| `--quality high\|balanced\|saver`      | Qualità grafica della scena                                              |
| `--render-icon cartella.iconset`       | Genera l'icona dell'app (usato dallo script di build)                    |
| `--open`                               | Apre il popover all'avvio                                                |

Per controllare l'interfaccia usa `--snapshot`, **mai catture dell'intero schermo**: possono includere contenuti privati di altre app.

## Configurazione

- **Packaging** (nome, versione, bundle id, macOS minimo, copyright, identità di firma): `config/app.env`. Ogni valore si può sovrascrivere con la variabile d'ambiente omonima (`VERSION=1.0.1 scripts/build-app.sh`).
- **Bilanciamento** (costi, effetti, HP, probabilità, contratti): resta in `Balance.swift` e `Upgrades.swift`. È codice tipizzato, verificato dal test `pacing`, e non va spostato in file di testo.
- **Preferenze dell'utente** (barra dei menu, qualità grafica, notifiche): `UserDefaults`, gestite da `AppModel`.

## Regole di gioco e bilanciamento

- Ogni formula del gioco sta in `Balance.swift`, `Upgrades.swift` o `Contracts.swift`, non nelle viste.
- Dopo una modifica al bilanciamento lancia `swift test`. Il test `pacing` simula un giocatore senza clic e controlla il ritmo (primo acquisto, acquisti a 5 min e a 1 h, profondità a 1 h, 1 giorno, 7 giorni).
  - Se i limiti del test vanno cambiati, è una decisione di design: aggiorna la tabella del ritmo in `workbook.md` §5 e scrivila nel log §10.
- I numeri che possono crescere senza limite usano `Big` (mantissa × 10^esponente), non `Double`. Per mostrarli usa `NumberFormat` (`short`, `rate`, `multiplier`, `percent`, `duration`), con la virgola decimale italiana.
- Nel motore il caso è deterministico: usa `WorldHash` con il seed della partita, non `random()`. Gli effetti puramente visivi della scena possono essere casuali.

## Salvataggi

Si trovano in `~/Library/Application Support/MacMiner/save.json`, con i backup in `backups/`. Il file contiene la versione dello schema e un checksum FNV-1a dello stato ricodificato.

Quando aggiungi un campo a `GameState`:

1. Decodificalo con `decodeIfPresent` e un valore iniziale.
2. **Scrivilo solo se è diverso dal valore iniziale.** Altrimenti i file vecchi, ricodificati, non tornano col loro checksum e vengono scartati come manomessi.
3. Se cambia il significato dei dati, incrementa `SaveFile.currentVersion` e aggiungi una migrazione: le migrazioni girano dopo il controllo del checksum.
4. Aggiungi un test nella suite `Salvataggi` che carichi un file della versione precedente.

Prima di provare una build che tocca i salvataggi, copia `save.json` in `backups/`.

## Interfaccia

- Il popover ha **larghezza e altezza fisse** e **nessuna scheda scorre**. Se un contenuto non ci sta, compattalo o spostalo in un'altra scheda; non aggiungere `ScrollView`.
- Schede: Bottega, Contratti, Squadra, Opzioni. Le righe della Bottega si dividono l'altezza disponibile: con 6 potenziamenti o meno sono alte e su due righe, con 7–8 su una riga sola.
- Ogni potenziamento deve far capire il suo effetto: valore prima → dopo, guadagno in % e conseguenza concreta (`UpgradePreview`).
- Colori solo da `Theme`: nero tenue e grigio canna di fucile, metalli nanici (ottone, bronzo, rame), accenti arancio brace. **Niente viola nell'interfaccia** (i cristalli della scena sono un'altra cosa).
- Font: SF Pro nel popover, font pixel (`PixelFont`) nella scena. La pixel art si disegna via codice in `Pixel/` e si scala sempre con filtro *nearest*.
- A popover chiuso l'app non deve consumare CPU: la scena è in pausa e il titolo della menu bar si aggiorna una volta al secondo.

## Documentazione e decisioni

- Ogni scelta di design o di prodotto va nel **Log decisioni** di `workbook.md` (§10), con data e origine (per esempio "richiesta utente").
- Le domande aperte vanno in `workbook.md` §9. L'autore risponde modificando il documento.
- Se cambi l'interfaccia, rigenera le immagini in `docs/screenshots/` con gli stessi comandi del README.

## Git

- Messaggi di commit in italiano: una riga di sintesi e, sotto, il perché.
- Fai commit e push solo quando l'autore lo chiede. Non riscrivere la storia già pubblicata.
- Non si versionano `build/`, `.build/` e i salvataggi.
