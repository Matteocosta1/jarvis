# CIELO, negli Occhi (29 dic 2026)

Stelle, costellazioni, pianeti, eventi e astrosofia. Per ora è **solo nel mockup** «JARVIS Avvio» (`cielo/cielo.js` e i punti di `index.html`); nell'app si porta col suo sì.
JARVIS non riconosce le stelle dalla foto: sa dove sono (ora e posizione) e dove punta il telefono (bussola e inclinazione, le stesse di AEREO). Per questo va con le nuvole, in città e di giorno, senza rete e gratis.

| Cartella | Cosa c'è |
|---|---|
| `sorgenti/testi.js` | le parole: 88 costellazioni (soprannome, frase, mito, senso), zodiaco e pianeti dell'astrosofia, 35 stelle |
| `sorgenti/dati.js` | 2.327 stelle, le figure, i centri (lo scrive `dati/dati.py` dai cataloghi) |
| `sorgenti/iss.js` | i passaggi visibili della Stazione da Milano, 29 dic–19 gen, dall'orbita del 22 dic (lo scrive `dati/passaggi.js`). Nell'app l'orbita si scarica ogni giorno |
| `sorgenti/motore.js` | i conti e le frasi, senza schermo: si prova da solo (`prove/prova_motore.js`) |
| `sorgenti/vista.js` | il disegno: la fotocamera finta, le figure, i nomi, la freccia, gli ologrammi della scheda, il foglio |
| `costruisci/` | `monta.py` mette tutto nel mockup partendo dall'`index.html` della versione `1798426920-ba6b`; `occhi-cielo.js` ha il tasto, i comandi a voce e **l'elenco delle frasi da portare nell'app** (`cieloComando`) |
| `prove/` | `prova_cielo.py` (ogni comando su cinque schermi, 215 prove), `frasi.js` (54 frasi, anche quelle che NON sono del cielo), `tremolio.py` (i nomi non saltano con la mano che trema), `confronto.py` (contro PyEphem), `solo.py` (una parte sola di `prova_mockup.py`) |

I percorsi negli script sono `/home/claude/cielo` e `/home/claude/avvio`: si copiano lì. Serve `npm i astronomy-engine@2.1.19 satellite.js@7`.

**Per l'app:** Astronomy Engine ha la stessa libreria in C (`astronomy.c`, `astronomy.h`, un file): stessi numeri. Il resto è quello di AEREO (`CieloOcchi` ha già posizione, bussola, assetto e `punto()`).

**Fonti da scrivere nell'app:** Astronomy Engine © Don Cross (MIT) · stelle: HYG 4.1 © David Nash (CC BY-SA 4.0) · figure: d3-celestial © Olaf Frohn (BSD 3) · Stazione spaziale: CelesTrak.
**Astrosofia:** la «sapienza delle stelle» di Steiner e Sucher, che usa le costellazioni vere e non i segni. È una tradizione, non un dato: nel foglio ha sempre la sua etichetta (ASTROSOFIA per le dodici e i pianeti, SENSO per le altre, scritto da noi).

**Precisione controllata:** posizioni contro PyEphem, scarto massimo 0,02°; figure contro il catalogo, 0,009°; tramonto delle 88 figure, centro a meno di 0,8° dall'orizzonte all'ora segnata; stelle cadenti giorno per giorno su due anni.
