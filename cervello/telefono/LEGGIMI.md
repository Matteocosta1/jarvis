# Proposte per il telefono (28 dicembre 2026)

`voce.patch` si applica pulita al ramo `claude/build-23` (l'ultima build, 25 dicembre). **Non è compilata e non è in nessuna build**: qui c'è solo la proposta, la mette il signore quando vuole, in una build vera. Controllata: sintassi (tree-sitter, zero errori prima e dopo) e la misura del tono con un port in Python su voci sintetiche.

Cinque pezzi, indipendenti:

| Pezzo | Che cosa cambia | Guadagno stimato | Da verificare |
|---|---|---|---|
| Ritmo | la pausa prima di «ha finito» può scendere fino a 0,75 (oggi mai sotto 1), piano; se lo taglia una volta risale subito | circa 0,3 s sulle frasi chiuse dal silenzio | in 359 turni veri non l'ha mai tagliato; con le pause corte restano meno di 2 tagli ogni 100 frasi (simulazione) |
| Prove in anticipo | la risposta si prepara a pause crescenti (0,35 · 0,45 · 0,6 · 0,8 s), quattro prove invece di tre: oggi nei discorsi lunghi le tre si spendono subito e alla fine non ce n'è più | fino a mezzo secondo nei discorsi lunghi, uno su quattro (78 turni su 303) | stesse chiamate a Claude (da −8 a +2 %, simulazione) |
| Finale basso | una voce finita molto bassa ma piatta vale «ho finito» (42 frasi «incerte» su 119) | circa 0,4 s su una frase su otto | dal vivo |
| Sveglia | dopo più di un minuto di silenzio la prima parola sveglia il cervello mentre lui parla | 0,3–0,6 s in una frase su cinque, di più a freddo | dal vivo; zero dollari, un vettore Google a sveglia |
| Tono | altezza ed escursione della voce contro il suo solito, dalle misure che l'app fa già | nessuno: serve a capire come sta | prima solo registrato (`tono_alt`, `tono_esc` nei tempi), poi soglie sulla sua voce vera, poi l'interruttore `tonoDellaVoce` |
