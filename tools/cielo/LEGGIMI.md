# CIELO, negli Occhi (29 dic 2026)

Stelle, costellazioni, pianeti, satelliti, eventi, mito e astrosofia. È **nell'app** (`Untitled Project/Cielo/`) e nel mockup **«JARVIS Avvio»**, con le stesse parole e gli stessi numeri.
JARVIS non riconosce le stelle dalla foto: sa dove sono (ora e posizione) e dove punta il telefono (bussola e inclinazione). Per questo va con le nuvole, in città e di giorno, senza rete e gratis.
Con la rete ci sono in più i satelliti (CelesTrak, una richiesta al giorno) e le nuvole della notte (Apple Meteo).

## Nell'app: `Untitled Project/Cielo/`

| File | Cosa fa |
|---|---|
| `CieloConti` | dove sta ogni astro (Astronomy Engine in C) e le orbite dei satelliti (SGP4). Un attore: i conti non stanno mai sul filo dello schermo |
| `CieloParole` | le frasi, gli elenchi, STANOTTE, PROSSIMI, i passaggi della Stazione |
| `CieloScena` | tutto quello che si decide a ogni fotogramma: il dito, l'aggancio, i nomi che non si coprono, la freccia, SEGUI. Senza schermo: si prova da solo |
| `CieloLuce`, `CieloGrafica` | il programma della scheda grafica e l'ordine del disegno |
| `CieloOlogramma` | l'ologramma nella scheda |
| `CieloVista` | lo schermo (Metal, 120 Hz quando il cielo si muove, 60 da fermo), i sensori, i gesti |
| `CieloRegia` | accendere, spegnere, pannello, voce, misure |
| `CieloPannello` | i sette tasti, quello che si apre sotto, la scheda |
| `CieloVoce` | la frase → il comando |
| `Cielo.json` | 2.327 stelle, 88 figure, i testi: lo scrive `dati/dati_app.js` dagli stessi file del mockup |
| `astronomy.c`, `astronomy.h`, `Cielo-Ponte.h` | Astronomy Engine 2.1.19 e il ponte |

Gli agganci stanno in `Occhi.swift` (cercare «29 dic · CIELO»), `OcchiStark.swift` (icona e frasi), `Jarvis 2.swift` (il seguito senza «Jarvis»), `ContentView 2.swift`.

## Come si prova (gratis, senza Xcode)

| Cosa | Dove |
|---|---|
| I conti, le frasi, la mano finta, i nomi, il lavoro per fotogramma | `.github/prove/cielo/`, dentro `tools/controlli/tutto.sh` (riga «cielo») |
| Il programma della scheda grafica, fotografato e misurato | `ProvaLuce.swift`: gira solo dove c'è Metal, cioè a ogni `[compila]` |
| Le frasi, e che le altre sezioni non le prendano | `.github/prove/ProvaVoce.swift` |
| I tipi, l'isolamento, i refusi di questi file prima di spendere un controllo | `finte/` (si copia in `/home/claude/cielo/finte`): `bash prepara.sh`, poi `controlla.py` (il cielo), `controlla-occhi.py` (con gli Occhi), `controlla-luce.py` (le prove), `controlla-banco.py` (il robot) |
| Il dito vero, su iPhone virtuale | ramo `claude/tocco-dopo`, `ProveCielo.swift`; si lancia dal ramo `claude/tocco` con «[tocco-cielo] 27: cielo 18: cielo altri: sì» nel commit (iOS 27, iOS 18.6, iPhone 16 Pro Max e iPad). **Si paga**: circa 26 minuti di Mac; solo sul suo iOS 18.6, «[tocco-cielo] 18: cielo», circa 14. Sull'iPhone virtuale fotocamera, bussola e X-RAY non ci sono: la prova finge il telefono che punta (`SensiCielo.finto`) e l'ottavo cerchio (`RegistaTocco.otto`). Un pezzo solo: `cielo-dito`, `cielo-tocca`, `cielo-pizzico`, `cielo-tasti`, `cielo-elenchi`, `cielo-scheda`, `cielo-voce`, `cielo-scimmia`, `cielo-dietro`, `cielo-telefono` |

Le finte sono i pochi pezzi di iOS che servono a controllare i tipi su Linux (Swift 6.1 in `/opt/sw`): non disegnano niente. Se un file usa un pezzo di iOS nuovo, si aggiunge la firma lì.
**Cambiare una parola o una frase vuol dire cambiarla in due posti:** `CieloParole`/`CieloVoce` nell'app e `sorgenti/`, `costruisci/occhi-cielo.js` nel mockup.

## Il mockup

| Cartella | Cosa c'è |
|---|---|
| `sorgenti/testi.js` | le parole: 88 costellazioni (soprannome, frase, mito, senso), zodiaco e pianeti dell'astrosofia, 35 stelle |
| `sorgenti/dati.js` | 2.327 stelle, le figure, i centri (lo scrive `dati/dati.py` dai cataloghi) |
| `sorgenti/orbite.js`, `satelliti.js` | le orbite di prova (`dati/orbite.py`) e il conto SGP4 |
| `sorgenti/motore.js` | i conti e le frasi, senza schermo |
| `sorgenti/vista.js` | il disegno, il dito, l'aggancio, la freccia, gli ologrammi della scheda |
| `sorgenti/pannello.js` | i sette tasti e quello che si apre |
| `costruisci/` | `monta.py` mette tutto nel mockup partendo dall'`index.html` della versione `1798426920-ba6b`; `occhi-cielo.js` ha il tasto e i comandi a voce |
| `prove/` | `prova_cielo.py` (telefono, telefono piccolo, iPad, computer, pannello), `frasi.js`, `prova_motore.js`, `prova_sat.js` e `prova_passaggi.js` (contro satellite.js), `confronto.py` (contro PyEphem), `tremolio.py` (i nomi non saltano) |

I percorsi negli script sono `/home/claude/cielo` e `/home/claude/avvio`: si copiano lì. Serve `npm i astronomy-engine@2.1.19 satellite.js@7`.

## Fonti e licenze

In `Licenze/Cielo.txt`: Astronomy Engine © Don Cross (MIT) · satellite.js © Shashwat Kandadai (MIT) · stelle HYG 4.1 © David Nash (CC BY-SA 4.0) · figure d3-celestial © Olaf Frohn (BSD 3) · orbite: CelesTrak.
**Se un giorno l'app si pubblica sull'App Store, la riga delle stelle va mostrata dentro l'app** (la licenza la chiede; per l'uso suo no).
**Astrosofia:** la «sapienza delle stelle» di Steiner e Sucher, che usa le costellazioni vere e non i segni. È una tradizione, non un dato: ha sempre la sua etichetta (ASTROSOFIA per le dodici e i pianeti, SENSO per le altre, scritto da noi).

**Da sapere prima di toccarlo:** la prima volta le orbite arrivano da CelesTrak (una richiesta al giorno, tenute sul telefono due settimane): senza rete SATELLITI lo dice. Lo schermo resta acceso finché il cielo è aperto. Dopo una risposta, per qualche secondo il seguito vale senza «Jarvis».

**Precisione controllata:** posizioni contro PyEphem, scarto massimo 0,02°; satelliti contro satellite.js, al massimo 4 metri; figure contro il catalogo, 0,009°; tramonto delle 88 figure, centro a meno di 0,8° dall'orizzonte all'ora segnata.
