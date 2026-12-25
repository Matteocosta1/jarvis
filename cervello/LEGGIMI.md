# Cervello digitale: il clone di JARVIS

- `teca.ts`: la teca. Il codice di JARVIS gira chiuso: tutto è vietato tranne le letture, i vettori salvati e Claude a portafoglio aperto.
  Nelle tabelle di JARVIS non scrive niente, nemmeno le spese (vanno in `clone_consumi`).
- `banco.ts`: organo 1, il richiamo dei ricordi (interruttore `organi.banco`).
- `costruisci.py`: prende il `jarvis` di oggi, identico, e lo mette nella teca. Se JARVIS è cambiato in un punto agganciato, si ferma.
- `database/macchina_del_tempo.sql`: la memoria com'era a una certa ora (`al_passato`), solo sulla copia. Quello che è stato cancellato non torna.
- `laboratorio/`: gli stessi pezzi su un computer staccato da JARVIS (database, accesso alle tabelle, motore). Nessun dato personale qui:
  le domande dell'esame (`domande.py`) e la copia della memoria stanno solo nel laboratorio e nel database privato.

Vettori: il clone usa una chiave Google sua (`GEMINI_API_KEY_CLONE`), in un progetto separato da quello di JARVIS (quota separata), e salva
ogni vettore una volta sola. Quella chiave serve solo alle prove: non fa mai da riserva a JARVIS, né JARVIS a lei.

Esame, misura gratuita (25 dic, vettori veri): il ricordo giusto è già davanti a Claude quando deve rispondere?

| | metà aperta (40) | metà chiusa (40) |
|---|---|---|
| JARVIS 345 | 36 | 35 |
| banco 9.4 | 31 | 37 |
| banco 10 | 38 | 39 (+4, −0) |

Il banco 10 è stato aggiustato solo sulla metà aperta; la chiusa l'ha vista una volta, da congelato. Le risposte vere non sono ancora misurate.

Prova di crescita (`laboratorio/crescita/`): la memoria del laboratorio cresce con ricordi finti tarati su metà di quelli veri tenuta nascosta
(argomento di un ricordo vero, dettagli di un altro; parole rare che tornano quanto tornano davvero). Ricordi giusti pronti su 80:

| fatti in memoria | JARVIS 345 | banco 10 | banco 11 |
|---|---|---|---|
| 432 (oggi) | 71 | 77 | 77 |
| 1.170 | 67–68 | 72–73 | 74 |
| 1.908 | 61 | 65 | 72 |
| 3.753 | 54–56 | 58–62 | 71–73 |

Sulla metà chiusa, a 3.753 fatti: banco 11 contro JARVIS +9, −0 in tutte e tre le estrazioni.

Il punto debole che resta sono le conversazioni. Stima solo sui ricordi veri (`stima_vera.py`), con dieci volte tanti: il fatto giusto è fra i
primi 12 nel 77 %, la conversazione giusta fra le prime 3 (stesso spazio) nel 39 %. Provato a spezzarle in pezzi di due frasi, ognuno col suo
vettore: da 12 a 16 domande su 39, poco. Attenzione: i ricordi finti facevano sembrare quell'idea molto migliore (24–26), perché nei finti il
voto dell'intera e quello del pezzo erano meno legati che nei veri (0,35 contro 0,78). La strada è il sonno: portare nei fatti quello che conta.

Controlli a ogni costruzione: `uguali.py` (stessi ricordi del clone di prima), `identico.py` (con il banco spento la richiesta a Claude è
identica a quella di JARVIS senza modifiche), `prova_teca` (le porte vietate), `assalto` (tutti gli strumenti insieme),
`esame/verifica.py` (ogni domanda ha la sua prova, già presente a quell'ora), `esame/misura.py` (l'esame gratuito: cosa arriva davanti a Claude),
`esame/confronta.py` (due versioni del banco e JARVIS; i dettagli solo sulla metà aperta), `esame/diagnosi.py` (perché un ricordo resta fuori).
