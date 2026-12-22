<p align="center">
  <img src="docs/screenshots/icona.png" width="160" alt="Icona di MacMiner: un nano col piccone alzato davanti a una gemma">
</p>

<h1 align="center">MacMiner</h1>

<p align="center">
  <b>Una miniera di nani nella menu bar del tuo Mac.</b><br>
  Idle game nativo per macOS, in pixel art HD-2D.
</p>

<p align="center">
  <img alt="macOS 15+" src="https://img.shields.io/badge/macOS-15%2B-1f1f1f?logo=apple">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI + SpriteKit" src="https://img.shields.io/badge/SwiftUI-SpriteKit-0A84FF">
</p>

---

Accanto all'orologio compare un piccone con i **pixel al secondo** che la tua squadra sta producendo. Un clic apre la miniera: quattro nani scavano strato dopo strato, sempre più in profondità, anche quando non guardi e anche ad app chiusa.

Apri, compri un potenziamento, riscuoti un contratto, chiudi. Una partita si gioca a sessioni di trenta secondi.

<p align="center">
  <img src="docs/screenshots/popover-bottega.png" width="368" alt="Il popover di MacMiner: la scena della miniera nelle Caverne di cristallo e la bottega dei potenziamenti">
</p>

## Come si gioca

- **Scava.** La squadra rompe uno strato alla volta. Ogni strato rende **pixel**; più scendi, più gli strati sono duri e più rendono. Un clic sulla scena dà un colpo extra.
- **Trova gemme.** Ogni blocco può nascondere una gemma, dal Quarzo al Diamante. Le gemme si vedono incastonate nella roccia prima che la squadra ci arrivi. Ogni tanto si apre una **vena**, che per qualche secondo triplica le probabilità.
- **Potenzia.** I pixel pagano gli attrezzi di scavo (Piccone, Squadra, Carrello, Trivella). Le gemme pagano gli speciali (Lanterna, Dinamite, Geologo, Ascensore). Ogni riga della bottega mostra cosa cambia, prima → dopo, e quanto rende in più. L'etichetta **Conviene!** indica l'acquisto migliore.
- **Supera i traguardi.** Ogni 25 livelli l'effetto di un potenziamento raddoppia e il piccone passa a un materiale nuovo: Legno, Pietra, Ferro, Oro, Diamante, Ossidiana.
- **Completa i contratti.** La gilda propone sempre tre obiettivi da pochi minuti, come "Raggiungi 150 m", "Trova 6 gemme" o "Dai 20 colpi di piccone". Il premio è in gemme e pixel.
- **Torna quando vuoi.** Il progresso offline viene calcolato al rientro, fino a 8 ore più 2 per ogni livello dell'Ascensore.

<p align="center">
  <img src="docs/screenshots/popover-contratti.png" width="300" alt="Scheda Contratti: tre obiettivi della gilda con barra di avanzamento e premio">
  &nbsp;
  <img src="docs/screenshots/popover-squadra.png" width="300" alt="Scheda Squadra: statistiche della partita, i quattro nani e le gemme trovate">
</p>

## La miniera

La scena è pixel art disegnata via codice e illuminata in stile HD-2D. Ci sono luci dinamiche, torce, profondità di campo, pulviscolo e color grading. Scendendo si attraversano biomi diversi: Terriccio, Roccia, Caverne di cristallo, Falde di magma e Nucleo antico. Oltre i 2000 metri i biomi tornano in cicli sempre più profondi: la miniera non finisce mai.

<p align="center">
  <img src="docs/screenshots/scena-superficie.png" width="32%" alt="Terriccio, a 13 metri">
  <img src="docs/screenshots/scena-caverne.png" width="32%" alt="Caverne di cristallo, a 230 metri">
  <img src="docs/screenshots/scena-magma.png" width="32%" alt="Falde di magma, a 520 metri">
</p>

La squadra:

| Nano                | Ruolo        | Si unisce     |
| ------------------- | ------------ | ------------- |
| Brunilda Barbaferro | Capo scavo   | subito        |
| Durgo Martelloscuro | Spaccaroccia | Squadra Lv 1  |
| Ilsa Occhiodoro     | Cercagemme   | Squadra Lv 4  |
| Bofrik Pietrabianca | Veterano     | Squadra Lv 10 |

## Caratteristiche

- **Nativa e leggera.** Swift 6, AppKit, SwiftUI e SpriteKit. A popover chiuso la scena è ferma e la menu bar si aggiorna una volta al secondo.
- **Barra dei menu a scelta:** solo l'icona, i pixel al secondo, oppure pixel e gemme al secondo.
- **Tre livelli di qualità grafica:** Alta, Bilanciata e Risparmio, per la batteria.
- **Salvataggi portabili.** Puoi esportare e importare la partita come file `.json`, per esempio per passarla a un altro Mac. Ogni file ha un checksum e l'import crea prima un backup della partita in corso.
- **Notifiche facoltative** per le gemme rare, senza suoni.
- **Avvio al login** facoltativo.
- **Numeri senza limite.** Un tipo numerico dedicato regge valori ben oltre i limiti di `Double`, per una partita che può durare all'infinito.

## Installazione

Serve macOS 15 o successivo e Xcode 16 o successivo, per Swift 6.

```bash
git clone <url-del-repository> MacMiner
cd MacMiner
scripts/build-app.sh
open build/MacMiner.app
```

Per tenerla, copia `build/MacMiner.app` in `/Applicazioni`. La build è firmata ad-hoc: se macOS la blocca al primo avvio, fai clic destro sull'app e scegli **Apri**.

Il salvataggio si trova in `~/Library/Application Support/MacMiner/`.

## Sviluppo

```bash
swift build      # build di debug
swift test       # test del motore: bilanciamento, ritmo di gioco, salvataggi
```

- `Sources/MacMinerCore` contiene il motore di gioco, in Swift puro e testato.
- `Sources/MacMiner` contiene l'app: menu bar, popover e scena.
- Versione, bundle id e firma si impostano in [`config/app.env`](config/app.env).
- Le convenzioni del progetto sono in [`AGENTS.md`](AGENTS.md). Le decisioni di design, con il loro perché, sono in [`workbook.md`](workbook.md).

Gli screenshot di questa pagina li genera l'app stessa:

```bash
.build/debug/MacMiner --snapshot docs/screenshots/popover-bottega.png --popover --with-scene --tab shop --depth 230 --pickaxe 12 --squad 10 --gems 9 --pixels 40000
```

## Ispirazione

MacMiner prende l'idea della profondità come progressione da *Pixel Miner* (Pebble, 2015). Grafica, personaggi, meccaniche e codice sono originali.
