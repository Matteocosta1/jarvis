# Leggere un giro del robot
Il registro è `spia.log.gz` nei rami `tocco-esiti/<giro>-cielo27` (`esiti/telefono/`) e `-cielo18` (`esiti/`). Servono python3 e, per i nomi delle funzioni, `swift-demangle` (`/opt/sw`).
- `incoerenti.py spia.log`: la sezione accesa che non è quella davanti, le dita del palco sotto una sezione, le ronde di `seCambia`. **Da guardare a ogni giro.**
- `pile.py spia.log 300 [da a] [righe]`: su cosa era fermo il filo principale, le righe nostre e la cima.
- `aperture.py spia.log 300`: le aperture di ogni sezione, prima volta e seconda, coi fermi e di chi sono.
Le righe della spia: `S` stato, `F` fotogramma lungo (millesimi), `B` su cosa era fermo, `E` esito, `I` prova, `G` ronda.
