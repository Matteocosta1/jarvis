# tools/workshop — controllare le viste e gli ologrammi del Workshop senza Xcode

Nati il 30 dicembre 2026 col laboratorio del Workshop. Gratis, su Linux; prima serve `bash tools/controlli/prepara.sh` (Swift 6.1 e la cartella `banco-jarvis`).

- `controlla.py app | polso | isola | NomeFile` — **i tipi**. I file veri dell'app contro finte di SwiftUI, UIKit, WebKit, ActivityKit, WidgetKit, WatchKit (`finte/`: solo le firme di Apple). Quello che
  usano del resto dell'app si tira da solo dal codice: `tira.py` trova la dichiarazione, `guscio.py` ne tiene le firme e svuota i corpi. Un file per volta come principale, se no il compilatore si ferma al
  primo che ha errori. Provato mettendo tre errori apposta: trovati tutti e tre.
  - Se manca qualcosa di Apple (`cannot find 'X'` che nell'app non c'è) si aggiunge la firma vera in `finte/`.
  - Per un file mai controllato, i buchi delle finte si distinguono dagli errori veri confrontando con la build consegnata: `git worktree add /tmp/base COMMIT`, poi `REPO=/tmp/base python3 … NomeFile`.
  - `ContentView 2.swift` è troppo lungo per le finte: non si controlla così.
- `disegno/monta.py` — **gli ologrammi disegnati davvero**: ORBITA, FUCINA ed ESPLOSO dal codice dell'app, con un piccolo SwiftUI che scrive SVG, poi le foto in `banco-jarvis/disegno/`. Le scene sono in
  `disegno/main.swift` (codice, prova, correzione, pronta, non finita, da provare, stanotte, modifica, il polso): una scena nuova è una riga.

- `contratto/prova.py` — **il server e l'app dicono la stessa cosa**: `racconta.mjs` fa vivere una giornata di Workshop al server vero (jarvis-app su un Supabase finto: nasce con una correzione, non ci
  riesce, GitHub fermo, PROVA, CORREGGI, una MODIFICA che va e una che rompe, STANOTTE, una pagina di prima del laboratorio) e `Contratto.swift` legge ogni risposta col codice vero dell'app, scrivendo quello
  che comparirebbe a schermo. Se un campo cambia nome da una parte sola si vede qui. Sta anche in `tutto.sh`.

Quello che qui NON si vede: la compilazione vera (`[compila]`), i 120 Hz, le dita, i suoni.
