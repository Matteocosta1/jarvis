# Proposte per il telefono (28 dicembre 2026)

`voce.patch` si applica pulita al ramo `claude/build-23` (l'ultima build, 25 dicembre). **Non è compilata e non è in nessuna build**: qui c'è solo la proposta, la mette il signore quando vuole, in una build vera. Controllata: sintassi (tree-sitter, zero errori) e la misura del tono con un port in Python su voci sintetiche.

I guadagni sono calcolati sul percorso vero di 279 turni a voce (7–19 dicembre), uno per uno (`laboratorio/voce/strada.py`): dalla fine della sua voce alla voce di JARVIS 4,9 s in media.

| Pezzo | Che cosa cambia | Guadagno stimato | Da verificare |
|---|---|---|---|
| Prove in anticipo | la risposta si prepara a pause crescenti (0,35 · 0,45 · 0,6 · 0,8 s), quattro prove invece di tre: oggi nei discorsi lunghi le tre si spendono subito e alla fine non ce n'è più | circa 0,2 s in media, 0,7–0,8 s nei discorsi lunghi (un turno su quattro o cinque) | stesse chiamate a Claude: da −8 a +2 % (simulazione) |
| Sveglia | dopo più di 15 secondi di silenzio (prima 60: corretto il 29 dicembre sui 1.338 turni veri) la prima parola sveglia il cervello mentre lui parla | 0,34 s in una frase su due, 0,18 s in media su tutte | dal vivo; zero dollari. Vale così solo se la porta `sveglia` del cervello fa quello che fa l'allerta del clone (organo 19: linee aperte e ripasso): sul server del clone la prima frase dopo una pausa passa da 0,85–0,99 a 0,29–0,33 s |
| Tono | altezza ed escursione della voce contro il suo solito, dalle misure che l'app fa già | nessuno: serve a capire come sta | prima solo registrato (`tono_alt`, `tono_esc` nei tempi), poi soglie sulla sua voce vera, poi l'interruttore `tonoDellaVoce` |

Provate e scartate: accorciare la pausa prima di «ha finito» (ritmo sotto 1) e chiudere prima le frasi finite molto basse. In 157 turni su 179 con la risposta in anticipo, quando JARVIS capisce che lui ha finito la risposta non è ancora pronta: accorciare la pausa guadagna 0,06 s in media e rischia di tagliarlo.
