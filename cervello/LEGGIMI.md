# Cervello digitale: il clone di JARVIS

- `teca.ts`: la teca. Il codice di JARVIS gira chiuso: tutto è vietato tranne le letture, i vettori salvati e Claude a portafoglio aperto.
- `banco.ts`: organo 1, il richiamo dei ricordi (interruttore `organi.banco`).
- `costruisci.py`: prende il `jarvis` di oggi, identico, e lo mette nella teca. Se JARVIS è cambiato in un punto agganciato, si ferma.
- `laboratorio/`: gli stessi pezzi su un computer staccato da JARVIS (database, accesso alle tabelle, motore). Nessun dato personale qui.

Controlli a ogni costruzione: `uguali.py` (stessi ricordi del clone di prima), `identico.py` (con il banco spento la richiesta a Claude è
identica a quella di JARVIS senza modifiche), `prova_teca` (le porte vietate), `assalto` (tutti gli strumenti insieme).
