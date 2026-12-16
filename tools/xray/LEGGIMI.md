# X-RAY · il modello 3D (proposta del 15 dic 2026)

`costruisci.py` prepara il modello della testa e della mano per gli X-RAY (mockup: `xray/testa.txt`, base64 di un gzip).
Strati: cranio con mandibola, denti e vertebre del collo; cervello; occhi; muscoli del viso; pelle, capelli, sopracciglia,
labbra, sclere e iridi (il soggetto); le ossa della mano destra. Ogni vertice ha il suo peso della mandibola (la bocca si apre).
`corpo.py` prepara il corpo sotto il collo (`xray/corpo.txt`): pelle, scheletro, organi, muscoli, vasi, col peso delle braccia
(oscillano). `stl.py` porta i pezzi del 3.0 (STL) nel sistema del 4.0, con la registrazione di OMF Atlas (verificata: 0,3 mm).
`app.py` (15.0 (23)) scrive i modelli per l'app, `Untitled Project/xray-testa.bin` e `xray-corpo.bin` (DEFLATE grezzo, letti con
`NSData.decompressed(using: .zlib)` in `RaggiX.swift`): 'XRA1', la lunghezza e l'intestazione JSON, poi i blocchi allineati a 4
(posizioni int16 nel riquadro, il peso della mandibola uint8, gli indici uint16). Nella testa la mano ha un pezzo per osso coi
capi (`base`, `punta`) e le giunture di Vision da seguire (`catena`); nel corpo i triangoli sono ordinati per segmento (busto,
braccia, avambracci, cosce, gambe) con le giunture a riposo, così ogni segmento segue lo scheletro di ARKit.
`semplifica.c` riduce i triangoli (quadriche, collasso degli spigoli): `gcc -O3 -o semplifica semplifica.c -lm`.

Fonti (da clonare a parte, in `/home/claude/xray/fonti/`):
- OMF Atlas (github.com/zuxine/OMFAtlas): `public/models/omf.bin` e `atlas.json` (BodyParts3D 4.0, CC BY 4.0) e
  `public/models/facial/` (47 muscoli del viso, BodyParts3D 3.0, CC BY-SA 2.1 JP, registrati sul 4.0).
- Human Atlas (github.com/ashemag/human-atlas): `public/models/atlas.json` e `body-N.bin.gz` (BodyParts3D 4.0, CC BY 4.0), il corpo.
- BodyParts3D 3.0 in STL (github.com/Kevin-Mattheus-Moerman/BodyParts3D, `assets/BodyParts3D_data/stl/`, CC BY-SA 2.1 JP): polmoni,
  fegato, digiuno e ileo, retto dell'addome e gran dorsale (il 4.0 non li ha).
- OrganUI skeleton-3d (github.com/organui/skeleton-3d): `public/models/skeleton.glb` (BodyParts3D 3.0, CC BY-SA 2.1 JP), la mano.

Attribuzione obbligatoria (mockup e app): «BodyParts3D, © The Database Center for Life Science» con le due licenze.

## 16 dic 2026 · 15.0 (26): la mano completa e le altre persone
`mano.py` prepara la mano completa dalla mano destra di Human Atlas (BodyParts3D 4.0), nel sistema del corpo: ossa (carpo,
metacarpi, falangi), muscoli (lombricali, interossei, tenar, ipotenar), vasi (arcate palmari, arterie e vene digitali) e pelle (la
pelle oltre il polso, piena). Ogni vertice ha fino a 4 delle 17 ossa (palmo, 3 del pollice, 3 per dito, avambraccio) col suo peso:
vicino alle giunture sfuma verso l'osso accanto; il bordo del polso è tutto sull'avambraccio (resta attaccato al braccio). La
sinistra è la destra allo specchio più lo spostamento `sx`. `corpo.py` toglie dal corpo le ossa e la pelle delle mani (stesso piano
del polso). `app.py` le scrive in `xray-corpo.bin` (strati `mano_*`, blocco `o`: 4 ossa e 4 pesi per vertice; intestazione `mano`),
più i modelli leggeri per le altre persone (`xray-testa-leggera.bin`, `xray-corpo-leggero.bin`, circa un quarto dei triangoli) e
`xray/mano.txt` per il mockup. La testa non ha più la vecchia mano (solo ossa, dal 3.0).
`prova_mani.py` (gratis, numpy) rifà i conti dell'app: dalle dita di Vision alle ossa e alla pelle (destra e sinistra, palmo e dorso,
dita dritte, piegate, pugno), il gomito tra spalla e polso, un'altra persona vista da Vision (di fronte, di spalle, in un video, col
selfie a specchio): `python3 tools/xray/prova_mani.py`.
