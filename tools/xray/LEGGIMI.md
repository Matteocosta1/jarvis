# X-RAY · il modello 3D (proposta del 15 dic 2026)

`costruisci.py` prepara il modello della testa e della mano per gli X-RAY (mockup: `xray/testa.txt`, base64 di un gzip).
Strati: cranio con mandibola, denti e vertebre del collo; cervello; occhi; muscoli del viso; pelle, capelli, sopracciglia,
labbra, sclere e iridi (il soggetto); le ossa della mano destra. Ogni vertice ha il suo peso della mandibola (la bocca si apre).
`semplifica.c` riduce i triangoli (quadriche, collasso degli spigoli): `gcc -O3 -o semplifica semplifica.c -lm`.

Fonti (da clonare a parte, in `/home/claude/xray/fonti/`):
- OMF Atlas (github.com/zuxine/OMFAtlas): `public/models/omf.bin` e `atlas.json` (BodyParts3D 4.0, CC BY 4.0) e
  `public/models/facial/` (47 muscoli del viso, BodyParts3D 3.0, CC BY-SA 2.1 JP, registrati sul 4.0).
- OrganUI skeleton-3d (github.com/organui/skeleton-3d): `public/models/skeleton.glb` (BodyParts3D 3.0, CC BY-SA 2.1 JP), la mano.

Attribuzione obbligatoria (mockup e app): «BodyParts3D, © The Database Center for Life Science» con le due licenze.
