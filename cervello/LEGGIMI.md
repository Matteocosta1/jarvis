# Cervello digitale: il clone di JARVIS

- `teca.ts`: la teca. Il codice di JARVIS gira chiuso: tutto è vietato tranne le letture, i vettori salvati e Claude a portafoglio aperto.
  Nelle tabelle di JARVIS non scrive niente, nemmeno le spese (vanno in `clone_consumi`).
- `banco.ts`: organo 1, il richiamo dei ricordi (interruttore `organi.banco`).
- `costruisci.py`: prende il `jarvis` di oggi, identico, e lo mette nella teca. Se JARVIS è cambiato in un punto agganciato, si ferma.
- `database/macchina_del_tempo.sql`: la memoria com'era a una certa ora (`al_passato`), solo sulla copia. Quello che è stato cancellato non torna.
- `laboratorio/`: gli stessi pezzi su un computer staccato da JARVIS (database, accesso alle tabelle, motore). Nessun dato personale qui:
  le domande dell'esame (`domande.py`) e la copia della memoria stanno solo nel laboratorio e nel database privato.

Controlli a ogni costruzione: `uguali.py` (stessi ricordi del clone di prima), `identico.py` (con il banco spento la richiesta a Claude è
identica a quella di JARVIS senza modifiche), `prova_teca` (le porte vietate), `assalto` (tutti gli strumenti insieme),
`esame/verifica.py` (ogni domanda ha la sua prova, già presente a quell'ora), `esame/misura.py` (l'esame gratuito: cosa arriva davanti a Claude).
