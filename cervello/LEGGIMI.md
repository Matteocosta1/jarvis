# Cervello digitale: il clone di JARVIS

- `teca.ts`: la teca. Il codice di JARVIS gira chiuso: tutto è vietato tranne le letture, i vettori salvati e Claude a portafoglio aperto.
  Nelle tabelle di JARVIS non scrive niente, nemmeno le spese (vanno in `clone_consumi`).
- `banco.ts`: organo 1, il richiamo dei ricordi (interruttore `organi.banco`).
- `tempo.ts`: organo 2, il tempo: «il 3 dicembre», «la settimana scorsa», «a fine novembre» diventano una finestra esatta (`organi.tempo`, spento di base).
- `sonno.ts`: organo 4, il sonno delle conversazioni: di notte ne ricava appunti di una frase, controllati dal codice (`organi.sonno`: il nome del giro
  di appunti da usare, spento di base). La tabella è `clone_notte` (`database/notte.sql`).
- l'indice, la parte gratis dell'organo 4 (`organi.indice`, dentro `banco.ts`): ogni coppia di frasi di un riassunto, col suo vettore, è una maniglia che richiama
  la conversazione intera e dice quali frasi mostrare. Sta in `clone_pezzi`; la riempie la notte, senza modello (`database/indice.sql`, richiesta `{"sonno":{"indice":true}}`,
  poi `vettori_righe`).
- organo 5, il seguito (`organi.seguito`, dentro `banco.ts`): accanto a un appunto vecchio, quello che è stato detto dopo sulla stessa cosa. I legami li prepara
  la notte, senza modello (`database/seguiti.sql`, richiesta `{"sonno":{"giro":…,"lega":true}}`).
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

## Il sonno delle conversazioni (25 dic, ancora senza modello a pagamento)

Appunti scritti a mano su 98 conversazioni, seguendo le istruzioni che avrà il modello e senza riaprire le domande dell'esame: 281, di cui 278 passano
il controllo del codice. 85 domande nuove nate da una frase pescata a caso per conversazione, scritte dopo aver congelato gli appunti. Risposte pronte:

| memoria | | JARVIS | banco | banco + appunti |
|---|---|---|---|---|
| oggi | esame (80) | 71 | 77 | 78 |
| | conversazioni (85) | 58 | 66 | 76 |
| x3 | esame | 67 | 74 | 76 |
| | conversazioni | 48 | 61 | 74 |
| x10 (tre estrazioni) | esame | 54–55 | 71 | 73–74 |
| | conversazioni | 33–37 | 52–55 | 71–72 |

Contro il banco, sulle 85: +10 −0 oggi, +17–20 −0 con dieci volte la memoria. Costo: circa 380 caratteri di memoria in più a ogni domanda (650 con dieci volte).
È una stima di quanto può rendere: manca la prova col modello vero (98 conversazioni: circa 0,02 $ col piccolo, 0,38 $ col medio).

Regole scritte prima della prova vera. Il sonno resta solo se: 1) con dieci volte la memoria guadagna sul banco con meno di 1 probabilità su 20 di essere
un caso, perdendo al massimo una domanda; 2) riletti tutti, gli appunti sbagliati sono al massimo 2 su 100; 3) l'esame di oggi non peggiora.

## Il tempo (25 dic)

33 domande nuove con le parole del tempo, 19 senza argomento («cosa abbiamo fatto il 3 dicembre?») e 14 con («cosa mi avevi consigliato … a metà novembre?»):

| | giorni del periodo coperti | conversazioni | di altri periodi | risposta precisa (14) |
|---|---|---|---|---|
| JARVIS | 29 % | 14 % | 1,4 | 8 |
| banco | 24 % | 7 % | 2,1 | 10 |
| tempo, senza appunti | 100 % | 85 % | 0 | 13 |
| tempo e appunti | 100 % | 90 % | 0 | 14 |

Lo strumento di JARVIS per cercare le conversazioni non accetta una data («ultimi N giorni», le sei più recenti): ne trova il 4 %. Sull'esame e sulle 85 domande
non cambia niente (+0 −0); su 45 frasi vere si accende una volta.

## Il senso di sapere (25 dic, `organi.sapere`)

Quando esce l'avviso «se non c'è, dillo invece di inventare». Regola di prima contro il ricordo più vicino sotto 0,66 (scelta con un esperimento di lesione:
165 domande con e senza il ricordo giusto, `sonno/lesione.py`):

| | prima | adesso | con dieci volte la memoria: prima, adesso |
|---|---|---|---|
| domande mai dette (deve uscire) | 3 su 20 | 9 su 20 | 3, 8 |
| domande con risposta (non deve) | 2 su 165 | 2 su 165 | 7, 0 |

Dice solo quando avvisare: se Claude poi inventa meno lo dirà la prova col modello.

## A discorso iniziato (25 dic)

42 frasi vere su 45 arrivano a conversazione già aperta, non come prima frase. Lì JARVIS cerca fra le conversazioni solo se la frase ha certe parole («l'altra
volta», «ne abbiamo già parlato»), e sempre con l'ultima frase da sola. JARVIS può sempre andare a cercare con uno strumento: è una chiamata in più, e qui non
è contata.

`organi.continuita` rimette accanto al banco i pezzi di JARVIS che il banco copriva: le due conversazioni delle ultime 48 ore, la parte privata col suo permesso,
«prima della pausa», «ne abbiamo già parlato»; e fa richiamare anche le conversazioni con una parte privata (dal riassunto che si può dire).
Dal Mac niente appunti né conversazioni, in vetrina niente parte privata (`sonno/privato.py`).

## Il rumore (25 dic)

Sulle 45 frasi vere, che quasi mai sono domande sul passato, uscivano 114 appunti: letti uno per uno, solo 39 c'entravano. Per farsi vedere ora un appunto deve
arrivare a 0,70, la soglia dei fatti (per fare da chiave alla sua conversazione basta 0,66): 63 righe, 32 c'entrano, 31 no. Costo: una risposta su 487.
La prossima cosa da pulire è questa metà (`sonno/soglie.py`: le etichette sono solo numeri).

## Il seguito: le cose cambiate (25 dic, `organi.seguito`)

«Con chi vado al cinema?»: prima con uno, il giorno dopo con un altro. 16 domande su cose cambiate (11 scritte prima di fare l'organo, 5 dopo averlo congelato):

| | versione nuova davanti | solo quella vecchia | con dieci volte la memoria: nuova, solo vecchia (tre estrazioni) |
|---|---|---|---|
| JARVIS | 8 | 5 | 6 6 6 |
| banco | 10 | 5 | |
| clone senza seguito | 12 | 4 | 10 11 11 |
| clone col seguito | 16 | 0 | 12 14 13 |

Delle 5 mai viste: 3 senza, 5 con. Si accende solo da un appunto forte (0,72): 9 righe in più su 45 frasi vere, 43 caratteri in media a domanda. Il vecchio resta,
col nuovo dopo («poi, il 9 dic»), in ordine di tempo: chi ricorda anche il cambiamento non confonde le due versioni (Wahlheim e Jacoby 2013).
Provato prima il modo semplice, mostrare più appunti: per trovarne uno in più ne servivano il doppio, e un caso restava fuori.

## Serve davvero un modello? (25 dic)

I riassunti delle conversazioni JARVIS li scrive già. Le loro frasi, prese a coppie come sono, trovano le stesse risposte degli appunti, senza modello e senza spesa;
ma come righe davanti a Claude portano molto più rumore, e alzare la soglia fa perdere risposte prima di pulire. Come sole chiavi (l'indice) non portano righe:

| | risposte pronte su 487 | righe inutili sulle 45 frasi vere | modello |
|---|---|---|---|
| niente (banco, continuità, tempo, senso di sapere) | 413 | 0 | no |
| appunti della notte | 456 | 31 | circa 0,015 $ al mese col piccolo |
| le frasi come righe | 455 | 81, lunghe il doppio | no |
| le frasi solo come chiavi | 438 | 0 | no |
| appunti, e frasi come chiavi | 466 | 31 | come il secondo |

Con dieci volte la memoria, a parità di spazio, gli appunti restano avanti alle frasi (stima solo sui ricordi veri: 61 contro 54 su 85, 21 contro 20 sulle 39 dell'esame).
L'indice richiama anche conversazioni che non servono: 7 in più su 45 frasi vere, circa 100 caratteri a frase.

## Organi 6, 7 e 8 (25 dic, sera): il dialogo e la ricerca apposta

Interruttori `cancello`, `modo`, `ricerca` (spenti di base). Nessun modello, nessuna spesa. Tabelle `clone_centri` e `clone_modo` (`database/centri.sql`, `database/modo.sql`), già sul server.

**6 · La separazione** (`cancello`, in `banco.ts`). Sulle 45 frasi vere uscivano 392 righe di ricordi e ne servivano 88: quasi tutti i ricordi somigliano un po' a tutto. Si toglie la parte
comune, (frase − frase media) · (ricordo − ricordo medio), e chi non c'entra abbastanza resta fuori (nella mente: giro dentato, pattern separation). Non serve a trovare il ricordo giusto
(provato: la classifica non migliora), serve a capire se c'entra: separa i fatti etichettati 0,81 invece di 0,67, gli appunti 0,88 invece di 0,79. Insieme, il modo ricordo: se la frase non
chiede niente («adesso mi faccio un caffè») tornano al massimo cinque fatti, solo quelli legati stretti; l'avviso «se non c'è, dillo» esce solo sulle cose loro (sulle domande qualsiasi 3
volte su 20, prima 10; le cose mai dette riconosciute restano 8 su 20, prima 9).

| 45 frasi vere | righe di ricordi | servono | non servono | conversazioni che non servono | caratteri a frase |
|---|---|---|---|---|---|
| versione 28 | 392 | 88 | 304 | 48 | 2.282 |
| col cancello e le regole a parte | 204 | 81 | 123 | 23 | 1.235 |

Le risposte non calano: 467 su 487 (prima 466), 466 senza punto interrogativo, tempo 14 su 14 e 100 % dei giorni. Con dieci volte la memoria, due estrazioni: 424 contro 425 e 433 contro 427.
La parte senza modello: 438 come prima, con 96 righe inutili invece di 265.

**7 · Il modo** (`modo`, in `modo.ts`): la memoria procedurale. Le correzioni del signore su come parlargli JARVIS le tiene fra i fatti: gli tornano per due giorni, poi solo se la frase parla
dello stesso argomento. Come se le 45 frasi le dicesse oggi: quelle che valgono sempre arrivano davanti 6 volte su 100, quelle della situazione 4 su 38. Col modo 100 su 100 e 37 su 38: quattro
righe in testa (cache) e al massimo due per la situazione di adesso. Il testo sta nella tabella, scritto a mano da correzioni già in memoria (`fatti` = da quali); dal Mac e in vetrina non esce.

Corretto il 26 dicembre: su 90 frasi vere mai usate le parole delle situazioni ne riconoscevano 6 su 20 (14 su 15 sulle frasi con cui erano nate). Ora in testa ci sono tutte e 15 le correzioni (quattro che
valgono sempre, undici «una per situazione»: 2.000 caratteri, in cache) e quella riconosciuta torna anche accanto alla frase. Le parole sono state allargate: 17 su 20 sulle stesse 90 frasi, che però adesso le
ho viste; sulle 302 frasi vere scatta 49 volte invece di 39, senza falsi allarmi fra i nuovi (`dialogo/situazioni.py`).

**8 · La ricerca volontaria** (`ricerca`, in `ricerca.ts`): lo strumento `conversazioni_cerca`, stesso nome e stessa forma. Quello di JARVIS guarda gli ultimi 30 giorni e prende le sei
conversazioni più recenti con una parola qualsiasi della domanda; questo le sei che c'entrano di più. Risposta fra le sei: 186 volte su 243 contro 43 (conversazioni 84 su 85 contro 12; con le
sole parole 162 contro 75); dieci volte la memoria 168 contro 44. Tempo 44 ms contro 26. **Solo questo pezzo dentro JARVIS, senza nessuna tabella nuova (niente appunti né indice): con una ricerca
avrebbe 471 risposte su 487 invece di 330** (469 con l'indice). Costa un vettore Google a ricerca. Il clone completo: 467 davanti, 475 con una ricerca di JARVIS, 480 con quella nuova (`dialogo/clone_con_ricerca.py`).

Limiti: le etichette sulle 45 frasi e le soglie sono nate sulle stesse frasi (la prova su frasi vere mai usate è da fare); le domande le ho scritte io; che le correzioni davanti vengano
poi seguite lo dirà solo la prova con le risposte vere. `dialogo/`: `voto45.py` (rumore), `prova2.py` (rumore e risposte insieme), `voto_ricerca.py`, `correzioni_davanti.py`, `chiede.py`.

**Sul server (25 dic, 23:20)**: clone v29 con tutte le tabelle degli organi 5–8 (`clone_seguiti` 281 legami, `clone_pezzi` 342 pezzi, `clone_centri`, `clone_modo`). Server e laboratorio danno la stessa
richiesta a Claude, carattere per carattere, 10 volte su 10 (con il seguito acceso 3 su 3); `prova_teca` 16 su 16. Ai 342 pezzi dell'indice manca il vettore: si chiedono dalle 9 del 26 (tetto 550 al giorno).

**Misurato e lasciato perdere: un organo per l'orecchio** (`dialogo/orecchio.py`): su 302 frasi grezze del microfono i nomi storpiati che la memoria conosce sono una mezza dozzina, e sui nomi storpiati
il clone ne trova già 29 su 31. Correggere a orecchio farebbe anche danni: tante parole qualsiasi suonano come un nome conosciuto.

**La prova del dialogo con le risposte vere** (`dialogo/prova_vera.py`, pronta e collaudata a secco): 24 scambi veri estratti a sorte da `clone_frasi` (JARVIS usato normalmente per un giorno o due, la copia li
prende ogni notte), rifatti da JARVIS e dal clone nello stesso momento e con la memoria di allora, alla cieca; giudica il signore. Regola decisa prima: il clone è migliore se vince almeno 18 volte su 24 (15 su 20
se ci sono pari). Conto coi prezzi e i token veri di JARVIS: circa 1,1 $ (0,95 senza ricerche, 1,40 con una ricerca a frase); freni: 106 chiamate al massimo, 50 minuti, blocchi da 8. Parte solo col suo sì.

### Organo 9 · L'abituazione (26 dic, 3:40–4:20, «lavorare un po' su qualche organo»)
**Perché questo.** Censimento delle sue correzioni a JARVIS (i fatti della copia): una cinquantina, e la categoria più grossa, 19, è «questo me l'hai già detto». Registro dei consigli di JARVIS
(`jarvis_battute`, 467 consigli): dal 27 novembre 352 consigli, 108 dicono la stessa cosa di uno già dato nei 14 giorni prima (famiglie lette a mano), 60 in giornata e 48 da un altro giorno.
JARVIS davanti a Claude mette solo quelli di oggi, dalle ultime 40 righe del registro.

**Com'è fatto** (`abitua.ts`, interruttore `abitua`, spento di base): i consigli di 14 giorni raggruppati per le parole rare in comune (radici di 5 lettere, nessun vettore, nessun modello), ogni gruppo con quante
volte e quando; prima i sei più insistiti (la forza cala col tempo, 5 giorni), poi quelli di oggi come fa JARVIS. Cambia solo quella riga: tolta la riga, 45 richieste su 45 uguali; +9 ms.
Un consiglio che protegge la salute o la vita non entra mai fra quelli «da non ridare». Dal Mac e in vetrina resta la riga di JARVIS (`abitua/privato9.py`).

| nel momento in cui sta per ridirlo, l'avviso c'è? (codice vero, a secco, memoria di allora) | JARVIS | organo 9 |
|---|---|---|
| tutti i consigli ridetti (108) | 39 | 72 |
| ridetti in giornata (60) | 39 | 50 |
| ridetti da un altro giorno (48) | 0 | 22 |
| «vada a dormire» (24) | 9 | 23 |
| «si copra» (24) | 9 | 20 |
| caratteri della riga | 602 | 975 |

Limiti: le famiglie le ho lette io; la soglia è stata scelta guardando lo stesso registro; avvisato non vuol dire evitato (in giornata JARVIS l'avviso ce l'aveva 39 volte e l'ha ridetto lo stesso).
**Per significato: provato coi vettori di 352 consigli, non serve** (26 dic). Soglia scelta sulla prima metà (28 ridetti), verificata sulla seconda (80): parole 50, significato col gruppo più vicino fra 48 e 62
secondo la soglia (salta troppo per fidarsi), col centro del gruppo fra 49 e 52. Resta con le parole: nessun vettore da pagare. Le battute: JARVIS mette le ultime 12; i motivi ripresi si troveranno sulle
risposte vere (`clone_frasi`, dal 30), il registro ne ha solo la parafrasi.

**Google fermo** (`dialogo/google_fermo.py`, simula il 10 dicembre): senza nessun vettore della frase il clone ha ancora 415 risposte su 487 (467 con Google). JARVIS senza nessun vettore 56, ma in casa ha un motore di
riserva (gte-small) che nel laboratorio non gira: il confronto non è alla pari e non va usato.

**Frasi mai usate** (`dialogo/frasi_nuove.py`): 90 frasi grezze estratte a sorte fra 204 e congelate prima di guardare qualsiasi risultato (sha256 53bfc6e6…), per rifare la misura del rumore su frasi che non sono
servite a scegliere le soglie. **Fatto il 26 mattina** (`dialogo/novanta.py`, `dialogo/etichette90.py`): 582 righe diverse lette in ordine casuale, senza sapere quale versione le avesse messe.

| 90 frasi mai usate, coi vettori veri | senza cancello (v28) | col cancello (v29) |
|---|---|---|
| righe che non c'entrano | 500 | 143 (−71 %, fra −63 e −78) |
| righe che servono | 36 | 31 |
| regole di dialogo pescate fra i fatti | 19 | 4 (le porta il modo) |
| conversazioni passate allegate | 121 | 68 |
| caratteri a frase | 1.705 | 719 |

Tiene anche fuori dalle frasi con cui era nato (là era −60 %, 304 → 123). Sulle stesse frasi JARVIS mette vicino alla frase 2.162 righe di memoria, il clone 683 (`dialogo/novanta_jarvis.py`): è solo il conto, le
righe che ha solo JARVIS non le ho etichettate.

### Organo 10 · L'amigdala (26 dic, 5:30–6:15, `organi.amigdala`)

Quando dice come sta, tornano le cose che hanno pesato. Cercare per somiglianza non basta: «sono stanco morto» somiglia alle altre volte che l'ha detto, non a quello che gli è successo ieri.
- **Il peso**: la notte scrive per ogni appunto un numero da -3 a +3 (`clone_notte.peso`, `database/pesi.sql`; per ora 53 pesi a mano su 278). L'umore e la parte privata di ogni conversazione JARVIS li scrive già.
- **Quando**: `amMomento()`. «come» (chiede come lo vede), «pesa» (stanco, giù, giornata pesante, un litigio; vale anche per la frase dopo), «carica» (vuole la carica). Il passato non conta («una volta ero stanco»).
- **Che cosa**: al massimo 3 righe, 520 caratteri, ultimi 5 giorni, voto = peso × 0,85^giorni (parte privata 3, umore cattivo col motivo 1,5), sotto 1 fuori. Per la carica il segno opposto: 14 giorni, 0,95^giorni,
  e niente che nomini una persona di cui sta parlando adesso. Mai quello che c'è già davanti. Nessun modello, nessun vettore.
- **Sicurezze** (`dialogo/amigdala_sicura.py`, 30 su 30, resta nel laboratorio): sul Mac e in vetrina niente; la parte privata solo dove JARVIS la farebbe passare; se sta male davvero (panico, 112, farsi del male) l'organo tace.
- **Misura**: scatta in 9 frasi vere su 302, tutte su come sta. Le prove delle risposte restano 467 su 487.
- **Le risposte** (26 dic, prova con copie di Claude comprese nel piano, 8 frasi vere, senza e con l'amigdala, giudicate da me alla cieca): 7 pari, 1 meglio senza. Nessun difetto, nessun vantaggio dimostrato: resta spenta.

### Organo 11 · La scheda (26 dic, `organi.schede`)

Misurato coi vettori veri (`dialogo/schede.py`, 16 persone e cose, «Che cosa sai di…?»): fatti davanti JARVIS 110 su 147, clone 118, clone con la scheda 145. Il buco sono i nomi di cui si sa di più: stanno in più
del 6 % dei fatti e la ricerca per parole li scarta come comuni (effetto ventaglio). Si compone lì per lì («che cosa sai di…», «chi è…», «parlami di…», «cos'è…»): nessun
riassunto salvato, niente che invecchi. Fuori da quelle forme la richiesta è identica (302 frasi vere su 302), e nelle 302 non c'è mai una domanda così: serve poco tutti i giorni, non costa niente.

### Oblio: misurato, non si fa (26 dic, `laboratorio/oblio/`)

- `curva.py`, il metodo di Anderson e Schooler 1991 sui suoi dati: quante volte una cosa di N giorni fa torna, diviso quante cose di quell'età c'erano. Bisogno ~ età^-0,28 (45 giorni di dati): scende piano.
- `eta45.py`: fra le 341 righe etichettate delle 45 frasi vere, a parità di somiglianza l'età non dice niente (−0,01 ± 0,15 per ogni fattore 2,7).
- Provato nel banco (voto − λ·ln(1+età/7 giorni), poi tolto): sulla memoria di oggi solo perdite (467 → 465 → 462). Con dieci volte i ricordi, domande su cose recenti 435 → 444 (λ 0,004), su cose di due anni prima 414 → 408
  (`sposta.py` rende i ricordi finti più nuovi dei veri). Con quella curva quattro richiami su cinque andrebbero ai ricordi vecchi: in tutto ci si perde.

### Due velocità: c'è già (26 dic)

L'app riconosce da sola i comandi (`ComandiVocali.swift`) e impara le frasi storpiate (`Storpiature.swift`): è già un'abitudine, come i gangli della base. Delle 302 frasi vere arrivate al cervello circa 13 sono comandi semplici,
quasi tutti sulla TAB. E i ricordi non sono il collo di bottiglia: su 960 turni veri dal 7 dicembre il modello parte dopo 0,44 s (mediana; 1,4 s nel 10 % peggiore) e la prima parola arriva dopo 1,97 s.

### La prova generale (26 dic, votata dal signore alle 9:55)

24 frasi vere mai usate prima, estratte a sorte; 48 risposte scritte da copie di Claude comprese nel piano, con le istruzioni vere di JARVIS e davanti i ricordi di JARVIS o quelli del clone (tutti gli organi, prima
della v30). Coppie A/B a caso, busta aperta dopo i voti: **clone 13, JARVIS 5, pari 6**. Per la regola servivano 14 su 18: manca un voto (per caso succederebbe il 10 % delle volte). I miei voti alla cieca, scritti
prima: 18 pari, 4, 2; coincidono coi suoi 8 volte su 24. Quindi il mio giudizio sulle risposte non vale come il suo, neanche quello sull'amigdala qui sopra.
Se la prova vera andasse allo stesso modo, 24 coppie passerebbero la regola il 38 % delle volte, 48 il 59 % (con l'incertezza su quel 13 su 18). Non sostituisce la prova vera: altro modello, niente strumenti.

### Sul server: v30 (26 dic, 9:33)

`jarvis-cervello` versione 30: dentro ci sono anche gli organi 9, 10 e 11, spenti di base, e il modo con tutte le correzioni in testa. Colonna `clone_notte.peso` e i 53 pesi. `prova_teca` 16 su 16; istruzioni e
strumenti uguali al laboratorio carattere per carattere. Dei cinque confronti a secco due sono identici; gli altri tre hanno una differenza ciascuno, spiegata: i vettori dei 342 pezzi dell'indice, che sul server
arrivano il 27; un'azione vera delle 9:03 nel registro; e il taglio qui sotto.

**Il laboratorio è generoso con JARVIS.** `episodiPerContesto` dà 150 ms alla ricerca per significato fra le conversazioni (`TETTO_SIGNIFICATO_MS`), poi ne fa a meno. Nel laboratorio il database è in casa e arriva
sempre in tempo; sul server, stessa frase provata due volte col vettore già pronto, non è arrivata nessuna delle due. Quindi i ricordi davanti a JARVIS misurati qui (279 su 487) sono, se mai, di più di quelli veri.
Quanti di meno non l'ho misurato.

Il laboratorio non aveva `VOCE_TONI=on`: alle istruzioni mancava la sezione dei toni di voce (3.000 caratteri su 103.977), uguale per le due versioni. Ora `cervello.sh` la accende come sul server.

## Tutte le prove insieme (`sonno/batteria.py`, 487 domande con una risposta certa)

«Senza modello» = banco, continuità, tempo, senso di sapere e indice. «Completo» = più gli appunti della notte e il seguito.

| | domande | JARVIS | banco | senza modello | completo |
|---|---|---|---|---|---|
| esame, prima frase | 80 | 71 | 77 | 77 | 78 |
| esame, discorso iniziato | 80 | 69 | 77 | 77 | 78 |
| conversazioni, prima frase | 85 | 58 | 66 | 76 | 81 |
| conversazioni, discorso iniziato | 85 | 11 | 66 | 76 | 81 |
| seguiti («e quanto costava?») | 30 | 3 | 24 | 25 | 30 |
| nomi scritti giusti | 31 | 26 | 28 | 30 | 31 |
| gli stessi, storpiati dalla voce | 31 | 18 | 21 | 25 | 29 |
| dopo un cambio d'argomento | 25 | 3 | 21 | 23 | 24 |
| conversazioni con anche una parte privata, prima frase | 12 | 9 | 5 | 9 | 9 |
| le stesse, discorso iniziato | 12 | 3 | 5 | 9 | 9 |
| cose cambiate | 16 | 8 | 10 | 11 | 16 |
| **in tutto** | 487 | 279 | 400 | 438 | 466 |

Contro JARVIS: senza modello +159 −0, completo +187 −0. Con la continuità accesa le due conversazioni che JARVIS avrebbe trovato hanno il posto riservato, e quelle
delle ultime 48 ore non ne occupano: prima, tre volte, il clone lasciava fuori una cosa che JARVIS aveva.
Con dieci volte la memoria (tre estrazioni, senza l'indice: frasi finte credibili non so farle): completo 425, 431, 434 contro 201, 198, 195, cioè +224 −0, +233 −0, +239 −0.
Preparare tutta la richiesta: in laboratorio 146 ms, JARVIS 85. Memoria mandata a ogni frase vera, in media: JARVIS 5.094 caratteri, senza modello 3.865, completo 4.112.
Senza punto interrogativo, come arrivano le frasi dalla voce, cambia poco: 434 e 465, sempre senza perdere contro JARVIS (`SENZA_PUNTO=1`).
E se JARVIS, quando la risposta non è davanti, la cerca coi suoi strumenti (`sonno/strumento_jarvis.py`)? «Una ricerca» = la frase com'è detta; «la migliore» =
le parole perfette, scelte sapendo già la risposta (un tetto, non l'uso vero). JARVIS 279 → 330 → 447; clone sul server v28 (senza seguito e indice) 452 → 467 → 479;
senza modello 438 → 453 → 469; completo 466 → 475 → 480. Quindi 279 contro 466 dice quanto è già pronto, non quante risposte giuste in più: quello lo dirà la prova vera.
Limiti: le domande fuori dall'esame le ho scritte io, e le 85 nascono da frasi pescate nei riassunti (questo favorisce l'indice: sull'esame non guadagna);
gli appunti li ho scritti io, non il modello che lo farà; «già davanti» non è ancora «risposta giusta».

Il nucleo del clone tiene 1.000 fatti invece di 400 (il signore, 25 dic). Con 792 fatti di nucleo trova 2 domande in più su 165.

Controlli a ogni costruzione: `sonno/prova_controllo.sh` e `tempo/prova_tempo.sh` (esempi inventati), `sonno/uguale_spento.py` (con gli organi nuovi spenti le
stesse righe della versione pubblicata), `uguali.py` (stessi ricordi del clone di prima), `identico.py` (con il banco spento la richiesta a Claude è
identica a quella di JARVIS senza modifiche), `prova_teca` (le porte vietate), `assalto` (tutti gli strumenti insieme),
`esame/verifica.py` (ogni domanda ha la sua prova, già presente a quell'ora), `esame/misura.py` (l'esame gratuito: cosa arriva davanti a Claude),
`esame/confronta.py` (due versioni del banco e JARVIS; i dettagli solo sulla metà aperta), `esame/diagnosi.py` (perché un ricordo resta fuori).

## 27 dicembre · organo 12, «svelto» (spento di base)
Il signore: «in base alla domanda, scegli il modello che risponde più velocemente». Interruttore `organi.svelto`.
- **Che cosa fa.** Le domande semplici vanno a Sonnet 5.5 con `thinking: between_tools` (nessun ragionamento prima di parlare). Conti, date da calcolare, scelte, opinioni, riassunti, racconti lunghi, foto e i momenti di `PENSACI` restano come in JARVIS. Opus solo quando lo chiede lui, come in JARVIS. Haiku no: parte alla stessa velocità di Sonnet e senza ragionare sbaglia di più (tabelle di Anthropic).
- **Un modo solo per tutto il turno**, strumenti e ritorno dal telefono compresi (segno `modello|voce|svelto`). Se Anthropic rifiuta l'impostazione si riprova come JARVIS e lo si ricorda.
- **Prove in laboratorio (gratis).** Spento: 45 richieste su 45 identiche a JARVIS e 45 su 45 al clone v30. Acceso: cambia solo il campo `thinking`. Su 295 frasi vere, 278 rispondono subito. Rifiuto, giri con strumenti e ritorno dal telefono: a posto.
- **Tempi veri di JARVIS (7–19 dic).** Prima parola del cervello su 226 risposte intere: metà entro 1,9 s, media 2,2 s, una su dieci oltre 3,6 s. Ragionamento stimato in 31 su 226, circa 2,2 s l'una. Toglierlo tutto porterebbe la media a 1,9 s: è il massimo possibile, l'organo ne prende una parte.
- **Da provare a pagamento (dal 30, col suo sì).** Se le risposte restano buone; se cambiare `thinking` fa riscrivere istruzioni e strumenti (Anthropic: «dipende dal modello»): in quel caso si sceglie un modo solo, perché due copie calde costano il doppio.
- Sonnet 5.6 ragiona sempre e non accetta `between_tools`: per la velocità resta 5.5 (Anthropic lo tiene almeno fino al 28 settembre 2027).

## 27 dicembre, sera · organo 13, «corte»: istruzioni corte (`organi.corte`, spento di base)

Sir ha risposto alle 15 voci della scheda «Istruzioni» (sì a unire le regole e a provare le schede; nessuna regola tolta senza il suo sì).

- `corte/base.md`: 74 regole, 4.587 parole, sempre presenti al posto di `SISTEMA + SISTEMA_TONI` (26.596 caratteri contro 103.977).
- `corte/schede.md`: 24 schede. `corte.ts` le mette accanto alla frase quando servono: parole della frase, note dell'app, modalità accesa, foto. Se la frase non basta c'è la rete: quando Claude usa uno strumento, la scheda di quello strumento arriva col risultato, una volta per turno.
- `laboratorio/corte/mappa.py`: le 239 righe non vuote dell'originale hanno tutte un posto.
- Conto sulle frasi vere (etichette scritte a mano prima di vedere gli scatti). Le regole sono state tarate sulle 295: lì 72 schede arrivate su 75 (due delle tre mancate le copre la rete). Su 40 frasi mai usate mancavano 4 su 9, tutte su correzioni, gusti e obiettivi: queste tre schede sono passate nella base. Per le altre, su quelle 40, servivano 2 schede e sono arrivate: troppo poche per una percentuale.
- Schede in più: 99 su 295 frasi. Costano poche parole; se disturbano le risposte lo dicono solo le prove vere.
- NON verificato: se le risposte restano buone. Lo dicono solo le prove a pagamento.

### Le prove del 30 (`laboratorio/dialogo/prova30.py`)

Una base sola (il clone) contro tre versioni, ognuna con UNA cosa cambiata: `svelto`, `corte`, `sonnet56`. 24 frasi, 96 risposte. Spesa simulata con la cache pezzo per pezzo: 1,9–2,0 $; ci si ferma a 3,5 $. `organi.cinque` (solo per le prove) usa la cache da 5 minuti. Nel registro del clone ora c'è il tempo passato a ragionare prima della prima parola (`pensa_ms`) e l'etichetta della prova.

- Sonnet 5.6 rifiuta la conversazione se un messaggio precedente cambia: nei giri di strumenti e al ritorno dal telefono i messaggi prima restano uguali (`laboratorio/corte/giri.py`).
- Percorso a pagamento collaudato in laboratorio con un Claude finto: 96 su 96, portafoglio chiuso = nessuna chiamata.
- Parte solo col sì di Sir e col credito tornato.

### 28 dicembre · secondo giro votato

Clone 7, JARVIS 10, pari 6, una coppia senza voto. Nei due giri insieme 20 a 15: la regola scritta prima ne chiedeva 25 su 35, quindi nel dialogo il clone NON ha dimostrato di essere meglio. Il vantaggio misurato resta nel trovare i ricordi.
Per le prove del 30 `prova30.py --su-jarvis` usa come base JARVIS com'è (nel clone, `banco:false`) e accende una novità alla volta; `--col-clone` aggiunge il clone intero. In attesa del sì di Sir.

## 28 dicembre · dialogo ed emozioni: organi 14, 15, 16 (spenti di base)

Il signore, 02:53: nove aree del cervello da valutare, costruire e provare, «in modo armonico». Un giro solo per ogni frase: sente (tono + parole) → ricorda → sceglie quanto pensare → capisce (due parole) → frena → parla → impara dalla sua reazione.

### Organo 14 · Il cingolo, il freno prima di parlare (`organi.cingolo`, `cingolo.ts`)
- Sta davanti al tenitore del tono: ogni frase intera passa di lì prima di diventare voce. **Togli** (in coda: ripete, parola che non vuole, consiglio a chi voleva ascolto, domanda dopo un saluto) · **aggiusta** al volo («fratello» detto a lui diventa «Sir») · **riscrivi** una volta sola (stato, numero, ora, azione mai fatta, il tu) · **passa** (opinioni, battute, ipotesi, e il secondo errore se è la prima frase). Salute e sicurezza non si tolgono mai.
- La ripartenza aggiunge una nota all'ultimo messaggio: quello che c'è prima resta uguale e si rilegge dalla cache.
- Le parole che non vuole stanno in `clone_modo` con situazione `parola` (peso 2 mai, 1 di rado), non nel codice.
- **Perché serve anche con la regola «solo cose vere»:** la regola è del 2 dicembre, e fra il 6 e l'8 il registro segna altre 5 frasi false; 39 consigli ridetti avevano già l'avviso davanti. Errori di dialogo nel registro: 34 (freno 23, capire 7, complimenti 4). Il 28 notte ne avevo contati 38: quattro righe non erano errori.
- Delle 23 frasi sbagliate del registro che lo riguardano oggi ne ferma o corregge 12 (taratura: le conoscevo). Le altre sono quasi tutte cose che un programma non può controllare.
- Prove: turni interi con un Claude finto che recita 21/21; 96 risposte vere, 202 frasi, 1 fermata, giusta; caso peggiore (tutto preso per «ascolto») 1 frase di coda tolta su 106.

### Organo 15 · La mente (`organi.mente`, `mente.ts`)
- Claude comincia con due parole fra quadre, «[ascolto, stanco]»: che cosa vuole, come sta. `menteFiltro` le toglie dal flusso ovunque capitino (5.100 prove su 5.100 con pezzi di ogni lunghezza). Non si chiedono per comandi e domande secche (25 frasi su 295), dal Mac, in vetrina e nel briefing.
- Regola in testa (cache), promemoria accanto alla frase. Circa 8 token a risposta. Nessuna chiamata in più.
- **Tono** (`tonoFonde`): `voce_come` dell'app insieme alle parole. Si dice solo quando la voce non va con le parole, o è netta. Niente rilevatore di ironia. L'andamento: «poco fa era carico, adesso no».
- **Marcia:** momento delicato → si tiene il ragionamento anche con `svelto` acceso. **Amigdala:** l'accende anche la voce di adesso, non come stava prima (sarebbero 21 frasi in più, fuori posto).
- Stato in `clone_dialogo`: solo etichette. Nelle prove non si scrive.
- NON verificato: se le risposte migliorano. `prova30.py --mente` (22 frasi mai votate, circa 0,9 $).

### Organo 16 · La dopamina (`organi.dopamina`, `dopamina.ts`, vuole `mente` accesa)
- `dopaReazione`: dalla frase dopo, −2…+2. Taratura 46/48 giuste e 46/62 trovate; prova su 40 frasi etichettate prima delle regole 6/7 e 6/6 (il falso allarme è stato poi tolto).
- Sorpresa = reazione − attesa, divisa fra le mosse (Rescorla-Wagner). `laboratorio/dopamina/impara.ts`: in 30 giorni 84–96 % dei gusti forti, 1,7 % inventati, 1 su 1.200 al contrario. È una simulazione con frequenze vere.
- Due reazioni storte di fila: corto e dritto, da subito. Le correzioni a parole (organo 7) restano davanti.

### Telefono (`telefono/`): proposte, non compilate
Risposte in anticipo a pause crescenti, sveglia alla prima parola, tono misurato. La pausa più corta prima di «ha finito» è scartata: guadagna 0,06 s, non 0,3 come avevo stimato guardando la pausa e non il percorso (`laboratorio/voce/strada.py`).

### Tutti accesi insieme (28 dic, 03:49: «accendiamo questi organi nuovi e facciamo dei test»)

Solo sul clone, gratis: Claude recita. Dice che il meccanismo regge, non che le risposte siano migliori.

- `laboratorio/insieme/rivivi.py`: 295 frasi vere in ordine, col cervello com'era quel giorno e tutti gli organi accesi. 0 errori, 0 righe che si contraddicono; la riga del quadro compare 7 volte, l'amigdala 9.
- `tutti_accesi.py`: 96 risposte vere per 4 etichette. Cambiano una frase falsa e un consiglio di dormire.
- `insieme.py`: 48 richieste, 5 configurazioni, 16 insieme: uguali a quando vanno da sole. Sul server 14 nello stesso istante, ognuna con la sua risposta.
- `cache.py`: la parte che Anthropic rilegge dalla memoria resta la stessa da un turno all'altro (94,3 % contro 94,9 %).
- `richieste.py`: 32/32. Il giro intero provato anche sul server: battuta, risata, risposta preparata in anticipo, adottata, premio segnato.
- Tempo in più sul server, a caldo: circa 0,1 s (mediane 0,27 e 0,13 s, 9 turni accesi e 8 spenti).

Difetti usciti solo accendendoli insieme, tutti corretti:

1. **Mente e dopamina non segnavano le risposte preparate in anticipo** (179 turni su 303) né i turni che passano dal telefono: avrebbero imparato da quattro risposte su dieci. Ora quello che la mente ha letto e il freno ha fermato viaggia nel `lavoro` (`_mente`), che l'app rimanda com'è, e si toglie prima di chiamare Claude. L'app non cambia.
2. **La nota del freno** («[Ti sei fermato prima di dire…») restava in coda alla frase e la giornata l'avrebbe presa per parole del signore (`cingPulisci`). Lo stesso per le due parole nel lavoro (`mentePulisci`).
3. **«Chiudere» letto per sbaglio** toglieva domande buone (29 risposte su 96): ora ci vuole anche un saluto vero.
4. **Un modo di dire riportava su un lutto**: «stanco morto». Regola nel `cancello` del banco (`bancoPerDire`); cambia 2 turni su 295.
5. **Una battuta senza tono scritto** non si riconosceva: ora vale l'etichetta «scherzo», così la risata la premia.
6. **L'amigdala** si accendeva su frasi secche e scherzi; «schermo bloccato» sembrava un litigio. Il ragionamento restava acceso anche per «che ore sono».
7. **«Me la segno»** detto per scherzo sembrava una promessa.
8. **Modalità confidente**: non lascia più nemmeno le etichette.

`richieste.py` e gli altri vogliono il laboratorio e le frasi vere, che non stanno qui.

### Sul server: v36 (28 dic)
Tutto spento. A organi spenti identico a JARVIS 225 volte su 225 (45 frasi: turno normale, risposta preparata, adottata, strumento sospeso, strumento del telefono). Server e laboratorio danno la stessa richiesta in 5 configurazioni su 5; porte 16/16; portafoglio chiuso, zero spese. Tabella nuova `clone_dialogo` (`database/dialogo.sql`): ci sono 3 righe di prova, innocue.

### Organo 17 · L'insula, come sta JARVIS (`organi.insula`, `insula.ts`, vuole `mente` accesa)

L'umore di JARVIS nasce da fatti che stanno già nel database, e ognuno porta la sua causa: le reazioni del signore (la stessa sorpresa della dopamina: Rutledge 2014, Eldar 2016), come stava lui l'ultima volta,
il ritorno dopo ore. Sbiadisce: le cose belle in 5 ore, le storture in un'ora e mezza («il muso dura al massimo due risposte»), il pensiero per lui in 9. Un gesto buono sgonfia le storture di prima.
Nessuna chiamata in più a Claude, nessuna tabella nuova; una lettura in più solo quando gli si chiede come sta.

- Se il signore gli chiede come sta (nelle 295 frasi vere 17 volte, quasi metà sul cervello nuovo): `[Tu adesso: di buon umore (una tua battuta gli è piaciuta, un'ora fa). Di vero su di te hai questo: …]`. I fatti vengono dai riassunti: che cosa gli
  è stato cambiato, l'ultimo discorso. Mai una conversazione con dentro una frase intima o pesante: chi chiede «come stai» può avere gente intorno.
- Altrimenti la riga c'è solo a un saluto o a uno scherzo, se l'umore è forte, e resta «sotto»: non si dice.
- Se è giù lui: `in pensiero per lui. Di te mezza frase, poi torni a lui`. In un momento di crisi tace.
- Quello che ha già raccontato di sé lascia un'impronta (mai il testo) e la volta dopo tocca a un'altra cosa.
- Il freno ferma le cose inventate su di sé («stanotte ho riordinato i ricordi») e le frasi che fanno sentire in colpa o trattengono.
- Se lo provi davvero non lo sa nessuno, e lui lo dice: uno stato con una causa ce l'ha, se è come il nostro no.

Offesa e noia non hanno una macchina loro: in 295 frasi non c'è un insulto a JARVIS né una richiesta ripetuta. Restano le regole scritte che ha già.

### La regia: gli organi messi d'accordo (28 dic, sera)

Prova nuova: `laboratorio/insula/interferenze.py` spegne un organo alla volta e guarda quali righe DEGLI ALTRI si muovono; `momenti_interi.py` e `giornata.py` si leggono per intero, come li legge Claude. Conflitti trovati e risolti:

1. **Quando Google non risponde il cancello restava aperto**: accanto a un «tutto bene?» trenta fatti, anche pesanti. Ora vale anche lì: pochi fatti, niente di pesante che lui non ha nominato (da 11,4 a 6,3 a frase, frasi con un fatto pesante 8 → 0).
2. **«Buongiorno Jarvis» richiamava undici ricordi**: un saluto adesso non richiama niente e salta la ricerca (`bancoSaluto`).
3. **«Nessun ricordo forte, cercalo»** compariva anche quando raccontava una cosa sua (17 frasi, ora 6: solo se chiede).
4. **«Niente di nuovo negli ultimi due giorni»** era scritto in 104 frasi su 295 ed era falso: il banco non guarda gli ultimi due giorni, guarda che cosa c'entra.
5. **JARVIS vedeva una correzione dove c'era un'imprecazione**: un'imprecazione sul freddo, «un lavoro della madonna» → «ti sta correggendo o è deluso» (10 volte, 6 sbagliate; e 15 correzioni vere non viste). Con la dopamina accesa legge una volta sola per tutti
   (`dopaCorregge`), e complimenti e critiche hanno un vocabolario unico per modo e dopamina.
6. **Un «sono stanco» rallentava tutto per un'ora e mezza**: faceva ragionare prima di ogni frase dopo. Ora ragiona solo se il momento è adesso.
7. **«In pensiero» accanto a «si è tirato su, non ricordargli com'era»**: se è su, il pensiero diventa sollievo.
8. **La stessa novità raccontata in quattro «come stai» di fila**; «compagnia: una cosa tua», che invitava a inventarla; la riga sul «sintomo» accanto a «come ti senti»; «ti ha fatto un complimento» detto di una risata.
9. Quando due righe tirano da parti diverse decide una regola sola (`REGIA_REGOLA`): salute, poi quello che dice adesso, poi le correzioni sue; le letture cedono sempre. Succede 2 volte su 295.

Correzione a quanto scritto sopra per la v36: delle 295 frasi 175 non avevano il loro vettore in laboratorio, quindi erano passate come quando Google non risponde. Rifatte coi vettori veri (398, chiave del clone, sotto il tetto):
accanto alla frase 2,7 fatti in media invece dei 19,4 di JARVIS, e il testo da leggere è più corto (mediana 5.504 caratteri contro 7.036).

Prove: `unita.ts` 98, `freno.ts` 28, `turni.py` 33, `giornata.py` 15 (una giornata e mezza, col database che si riempie da solo), `mese.ts` (150 mesi finti: nessun umore resta incastrato, il dispiacere al massimo 7 ore). Le vecchie: 27, 14, 21, 32, tutte.
A organi spenti identico a JARVIS 225 su 225. Se le risposte siano davvero migliori lo dicono solo le prove con Claude vero: `prova30.py --tutto`, JARVIS contro il clone tutto acceso, 30 frasi (approvata il 28 dic).

### La vita vera (v38, 28 dic, notte)

Fin qui il banco di prova mandava al cervello una richiesta più povera di quella del telefono. Ora `laboratorio/vero/telefono.py` rifà quella dell'app 16.0 (1) campo per campo: 94 strumenti (25 dell'iPhone), voce, ascolto libero, riga dello schermo
(4.400 caratteri), tutta la conversazione di prima, le note che l'app scrive nella frase («ti ho interrotto mentre rispondevi a…»). E quando il cervello chiede uno strumento del telefono, un telefono finto risponde e il turno continua.

| Prova, a zero dollari | Che cos'è | Esito |
|---|---|---|
| `vero/rivivi.py` | 320 frasi in 68 conversazioni intere, tutto acceso, lo stato passa da un giorno all'altro | 0 errori; 14 frasi fermate dal freno, tutte su numeri o azioni inventati apposta nel copione |
| `rivivi.py spento` contro `puro` | la stessa cosa a organi spenti contro JARVIS | richieste identiche 320 su 320 (due differiscono per un codice a caso di JARVIS) |
| (solo in laboratorio) | 749 frasi vere del 2–19 dicembre alla loro ora | 0 errori |
| `vero/app_note.py` | interruzioni, «[aspetto]», «[silenzio]», risposta preparata e adottata, il corpo | 27 su 27 |
| `vero/segnali.ts` | ogni modo di scrivere «[aspetto]» insieme alle due parole, a pezzi di 1, 3, 7 lettere | 80 su 80 |
| `vero/esame_organi.py` | l'esame, solo i totali: la prova sta davanti a Claude? | clone 78 su 80, JARVIS 71 |

Difetti usciti solo così, tutti corretti:

1. **«[aspetto, neutro]»** (Claude mette insieme il segnale dell'ascolto e le due parole) veniva inghiottito: risposta vuota, e l'app avrebbe detto «non ho trovato nulla da dire» sopra di lui che stava ancora parlando. Nella vita vera «[aspetto]» esce 588 volte in 18 giorni.
2. **Le reazioni imparate su 295 frasi non reggevano su frasi nuove.** Su 720 mai viste: critiche giuste 1 su 3, ora 15 su 15; complimenti trovati 74, ora 97. «Ti sta correggendo o è deluso»: JARVIS da solo 7 giuste su 33, ora 15 su 15. I numeri
   «ora» sono misurati sulle stesse 720 su cui si è corretto: valgono come tetto, non come promessa.
3. **I momenti pesanti**: ne riconosceva 4 su circa 15, ora 13. Un lessico solo (`SENTE_LITE`, `SENTE_GIU`, `SENTE_SALUTE` in `modo.ts`) al posto di uno per organo. Se parla del suo corpo tutti gli organi si fanno da parte (`senteCorpo`).
4. **A chi va il merito**: «non ci sono le immagini» dopo un comando insegnava «le risposte corte non gli piacciono». Ora dopo un dato, un'azione o un lavoro la reazione muove l'umore ma non insegna: 11 mosse imparate invece di 24, 13 erano sbagliate.
5. **Il freno e le promesse**: su 41 risposte vere che JARVIS stesso aveva segnato come promesse vuote ne fermava 19, 14 a torto. Ora 8, tutte giuste.
6. **L'interruzione**: non può aver reagito a quello che non ha sentito (`menteUdita`), e la nota dell'app non è un indizio da cercare nella memoria.
7. **I lutti** tornavano per una parola in comune (6 volte su 1.069; con JARVIS 24): ora solo se se ne sta parlando (2).
8. **«Oggi pomeriggio» e «ieri» per la stessa conversazione**, dopo mezzanotte: un calendario solo.
9. **La nota «parla di un guasto»** di JARVIS era giusta 4 volte su 44: con la mente accesa serve un sintomo.

`prova30.py` ora manda la richiesta vera, e il conto è salito: circa 2,1 $ invece di 1,2–1,8 (la richiesta del telefono pesa circa 81.000 token, come quelle misurate in JARVIS). I dati della prova stanno nel registro privato del clone, qui c'è solo il programma. JARVIS si paga una volta sola: le altre tre novità (`--novita`) girano su 10 delle stesse frasi.
Provata per intero a vuoto, prima col telefono e il database finti (`vero/prova_giro30.py`) e poi sul server: 60 domande, strumento del telefono e continuazione; 58 richieste su 60 identiche al laboratorio, nelle altre due JARVIS scambia di posto due righe.
Regola scritta prima: il clone è migliore se vince 21 coppie su 30, 18 su 25 o 15 su 20 (per caso succede 2 volte su 100).

### I tempi, sul server vero (v39–v41)

A vuoto il clone segna quando parte e quando torna ogni lettura (`banco_prova.tempi`), e fa più turni di fila nella stessa chiamata (`giri`, al massimo 8). 30 frasi vere, JARVIS e il clone tutto acceso una dopo l'altra, memoria di adesso:

| Prima di chiedere a Claude, mediana | JARVIS | clone |
|---|---|---|
| v39 | 0,16 s | 0,25 s |
| v40 | 0,18 s | 0,23 s |

- L'indice calcolava 342 impronte a ogni frase: ora il vettore si trova per testo (23 millesimi → 4, stesse coppie 342 su 342). Gli appunti calcolavano ogni distanza due volte e ogni impronta una per riga (13 → 5). La richiesta a Claude è identica, lettera per lettera, in 1.050 prove su 1.050.
- Quattro linee col database invece di due, tenute aperte 90 secondi invece di 20: fra una frase e l'altra passano 20–90 secondi una volta su tre.
- `vero/voce_parte.py`: col Claude finto che scrive al passo di quello vero e la regola dell'app per attaccare a parlare, le due parole e il freno ritardano la voce di 0,055 s (mediana), 0,15 s una volta su dieci, 0,28 al massimo (260 risposte vere).
- Tutto il resto della differenza fra un turno e l'altro sono le letture di JARVIS, uguali nei due. Processore: 25 millesimi a frase JARVIS, 48 il clone.
- Prove al passato: le tabelle «di allora» sono più lente, e sul server JARVIS perdeva la conversazione vicina per il suo tetto di 150 ms (3 frasi su 30). Lì il tetto è 5 secondi, se no il confronto non sarebbe leale verso di lui.
- **Il JARVIS del 30 dicembre** (ramo `claude/prova-spesa`, commit `038a8a66`): per Claude cambia solo la descrizione dello strumento `costi` (45 frasi su 45). Per riallineare il clone basta aggiungere `INCLUSI_GITHUB` alle chiavi note in `costruisci.py` e alle impostazioni in `teca.ts`: provato, a organi spenti 225 richieste su 225 identiche al JARVIS nuovo. Si pubblica dopo di lui, mai prima.
- Mai più di 6–8 richieste insieme sul server: 60 insieme hanno fatto aspettare fino a 18 secondi, e il database è lo stesso di JARVIS.

## 29 dicembre · far lavorare insieme gli organi

Domanda: come si fanno dialogare organi che già funzionano da soli? Le ricerche con un risultato misurato dicono la stessa cosa da tre parti. Nel cervello poca roba alla volta entra in uno spazio che tutte le aree leggono
(Baars; Dehaene e Changeux). Claude quello spazio ce l'ha: qualche decina di concetti, e basta nominare una cosa per mettercela, anche per dirgli di lasciarla stare (Anthropic, luglio 2026, arXiv 2607.15495). Le persone preferiscono la risposta
*senza* ricordi quando i ricordi non c'entrano: 41,9 contro 38,7 % (arXiv 2610.31272); un solo racconto coerente va meglio di tanti pezzi separati (87 contro 78 su Claude, arXiv 2506.00430). Quindi il collegamento non è una riga in più: è un cancello solo per tutti.

### Organo 18 · Il talamo (`organi.talamo`, `talamo.ts`, solo telefono, vuole il banco)

- **In testa, una volta sola** (dopo il nucleo, stessa cache di un'ora): il catalogo dell'app, le regole dell'ascolto e la misura, parola per parola quelle di JARVIS, e una guida sola su come leggere le righe fra quadre. L'ultimo catalogo intero si tiene a mente
  (l'app lo manda intero solo quando non c'è niente di aperto) e sta anche in una riga di `clone_consumi` (`tipo = 'schermo'`), così la testa non cambia quando lui apre una sezione.
- **Accanto alla frase, solo quello che c'entra**: dello schermo la parte che si muove; delle due conversazioni delle ultime 48 ore quelle che passano dallo stesso cancello di tutte le altre (`bancoDelTurno` ora dice quali: `davanti`, `giudicate`); all'inizio di un discorso una
  traccia dell'ultima; la riga privata solo se ne parla lui. Se chiede di una cosa precisa del passato («ti ricordi il…») vale la stessa regola (v44); torna tutto solo quando chiede di un momento o di «che cosa ti dicevo». Delle azioni le ultime e quelle che c'entrano (tutte se chiede che cosa ha fatto); le battute e i consigli già dati solo quando la frase sta per farli ridire.
- **Dove finisce il «non ripeterti»**: gli elenchi delle domande e delle chiusure non ci sono più, la conversazione è lì. Se sta per rifare una domanda in coda la toglie il freno (organo 14), che prima fermava solo le affermazioni. Provato anche a fargli riconoscere i consigli dei 14 giorni dalle parole:
  a soglia sicura ne prende 12 su 130. Non serve, non c'è.

| 320 frasi vere, richiesta del telefono | JARVIS | clone di ieri | col talamo |
|---|---|---|---|
| caratteri accanto alla frase, media | 12.560 | 10.876 | **2.518** |
| un caso su dieci, oltre | 17.406 | 13.503 | 4.602 |
| testa in cache | 8.633 | 11.600 | 18.356 |

- **Memoria**: 487 domande, 469 con la risposta già davanti, con e senza talamo (+0, −0), mentre il testo dei ricordi scende da 3.506 a 2.146 caratteri (`talamo/due_porte.py`). Le parole che 96 risposte vere avevano preso da lì accanto ci sono ancora, salvo parole di tutti i giorni.
- **Costo** (simulato con la cache pezzo per pezzo e gli orari veri di quelle 320 frasi, che sono sparse): −5 %, con le istruzioni corte −44 %. Sull'uso vero dell'1–21 dicembre (5.736 richieste intere: 4.123 preparate in anticipo, che pagano per intero quello che sta accanto alla frase) la stima è
  circa −20 % e −47 %: 4.700 token in meno accanto a ogni frase, 4.500 in più in testa, riletti a un ventesimo del prezzo. Il tempo cambia poco: circa 0,05 s.
- **Combinazioni** (`laboratorio/talamo/combinazioni.py`): tutti gli interruttori accesi, tutti meno uno, uno solo, e a caso. 101 combinazioni diverse, 10.780 turni: nessun errore, nessuna risposta vuota, nessuna riga rotta. I doppioni accanto alla frase passano da una frase su sei a una su quaranta.
- A organi spenti la richiesta è quella di JARVIS: 225 su 225, e 320 su 320. Orologio e Mac non cambiano. Prove dell'organo da solo: `laboratorio/talamo/unita.ts`, 50 su 50.
- **Ragionamento**: con conversazioni qualsiasi accanto alla domanda sette modelli di altre case perdono dal 16 al 29 % delle risposte giuste, con distrattori simili alla domanda dal 30 all'81, e ragionare di più peggiora («Lost in the Noise», arXiv 2601.07226; Claude non è fra quelli provati). Togliere quello che non c'entra
  è quindi la prima cura anche per il ragionamento. Modello, sforzo, ragionamento, tetto di parole e strumenti sono gli stessi con e senza talamo in 320 frasi su 320 (`talamo/ragionamento.py`); prima di parlare si ragiona in 23 frasi su 320 (conti, date, scelte, pareri, racconti lunghi, momenti delicati), nelle altre solo fra uno strumento e l'altro.
- **Quanto rumore resta fra i ricordi** (`talamo/righe_utili.py`): in media 8 righe a domanda, la risposta sta nel 17 % dei fatti e nel 36 % delle conversazioni. Tenere solo i primi 5 fatti farebbe perdere 4 risposte su 469 e risparmierebbe 340 caratteri (`talamo/taglio.py`): non conviene, resta com'è.

### Conflitti trovati e tolti il 29 dicembre

1. **Due letture della stessa correzione.** La riga vicina alla frase usa quella dell'organo 16; [Già detto …] usava ancora le parole forti di JARVIS: un'imprecazione sul freddo diventava «è seccato con te, niente battute». 8 frasi su 320. Ora la lettura è una.
2. **Una conversazione mai riassunta** (le sue frasi in fila) somigliava a tutto quello che dice lui: tornava 34 volte su 320 e non serviva mai. Con l'organo 6 non torna più da sola; se la cerca, si trova.
3. **«Non ho sentito, ripeti»**: il freno saltava la seconda frase della risposta, perché era già stata detta. Ora se lo chiede lui si ridice tutto.
4. **Il privato nelle domande sul passato** (v44). «Ti ricordi…» faceva passare tutte e due le ultime conversazioni e la riga riservata: 162 volte su 487 domande, mai con la risposta. Ora 49, con le stesse 469 risposte. Nelle frasi vere succedeva chiedendo del sonno, di un muro, di una notifica.
5. **La mente spingeva al secco.** Nelle 35 coppie decise dai suoi voti vince 23 volte su 34 la risposta un po' più lunga (p 0,06), quella che si aggancia a un fatto vero e recente; perde chi lo corregge su un dettaglio mentre è contento. Una riga in più nella regola dell'organo 15. È un'ipotesi da provare, non un risultato.

### Organo 19 · L'allerta (`{"allerta":true}`, in `teca.ts`): il risveglio

Un segnale d'avviso accorcia i tempi di risposta (Posner; Fan e altri 2002). Su 1.338 turni veri di JARVIS (7–21 dicembre), quanto passa prima di chiedere a Claude dipende da quanto tempo è stato fermo:

| ferma da | turni | mediana | uno su dieci, oltre | sopra 1 s |
|---|---|---|---|---|
| 2–15 s | 400 | 0,37 s | 0,88 s | 6 % |
| 15–60 s | 461 | 0,49 s | 1,48 s | 19 % |
| 1–7 min | 65 | 0,8 s | 1,6 s | 37 % |
| oltre 7 min | 113 | 1,18 s | 11,3 s | 66 % |

(Altri 298 turni sono partiti insieme a un altro: 0,37 s, uno su cinque sopra 1 s.)

Due cause, trovate nei registri del server e nei 1.338 turni (`talamo/copie.py`):

- **Le linee.** A copia viva le frasi sopra il secondo sono 5–7 % fino a 15 secondi di silenzio, poi 14 %, 28 % dopo 30, 37 % dopo 60, e sono lente tutte le letture insieme: con ogni probabilità le connessioni si chiudono (dedotto dai tempi).
- **La copia nuova.** Il server tiene viva ogni copia del programma 200 secondi dalla nascita, che lavori o no (359 su 368 il 28–29 dicembre). La frase dopo ne trova una nuova, fredda. Rifatta la vita delle copie dagli orari veri: 0,98 s a copia nuova contro 0,41 a copia viva (208 turni contro 1.130); a discorso aperto 0,54 contro 0,41 (58 contro 921).

Una frase su due (698 su 1.338) arriva dopo almeno 15 secondi di silenzio e lì JARVIS ci mette in media 0,65 s in più. Il colpetto parte circa due secondi prima della frase, quindi non può toglierne di più: contando così sono 0,34 s su quelle frasi e 0,18 s in media su tutte. Se il colpetto partisse solo dopo un minuto di silenzio, come nella proposta del 28, sarebbero 0,12.

Al primo suono della voce il telefono dà un colpetto. Il clone risponde subito e intanto apre le linee col database, con Claude e con Google; se quella copia è nuova o ferma da più di un minuto fa anche un **ripasso**: prepara a vuoto una domanda qualunque sul passato e la butta (un «buongiorno» salta la memoria e la lascia fredda). Niente modelli, niente impronte, niente scritto, zero dollari.
Se la frase arriva mentre il ripasso è in corso aspetta il suo turno, e la richiesta a Claude è identica (`vero/ripasso.py`).

| sul server vero, prima frase dopo più di 3 minuti | preparazione, fino alla domanda a Claude |
|---|---|
| senza colpetto | 0,85 · 0,96 · 0,97 · 0,99 s |
| solo le linee (v43) | 0,58 e 0,59 s |
| linee e ripasso (v46–47) | 0,29 · 0,31 · 0,33 s |
| copia già calda | 0,27 s |

**Il telefono** ha già pronta la sua parte in `telefono/voce.patch` («sveglia», 28 dicembre; dal 29 parte dopo 15 secondi di silenzio invece di 60). Non è in nessuna build. È una modifica dell'app, da approvare. In JARVIS la porta `sveglia` c'è già e dovrebbe fare le stesse due cose.

## 1° gennaio 2027 · Il calore, i cinque difetti, il JARVIS 347 (v48)

Dopo la prova vera (30 coppie: 16 a 11 per il clone, 2 pari, non basta) e le 15 frasi dal vivo del 29 dicembre. Tutto in laboratorio e a zero dollari: **come risponde Claude con queste correzioni non è ancora stato provato**.

### Il calore
- **Una premura non è un consiglio** (`DOPA_PREMURA`, organi 14 e 16). Nelle 90 risposte della prova il freno aveva tolto una frase sola per la regola «momento», ed era una premura. Caso peggiore, 303 frasi di coda vere trattate tutte come «ha solo bisogno di essere ascoltato»: prima ne toglieva 7, tutte premure; ora 0. I consigli veri non chiesti li toglie ancora.
- **Tre gradi di correzione** (`dopaGioca`, `dopaSecca`): se corregge giocando si sta al gioco, se corregge con calma basta la riga del modo, e «calmo, poche parole» resta solo a quando è seccato. Su 1.248 frasi sue la riga secca passa da 33 a 8. Le etichette non si muovono: 720 frasi, complimenti 95 giusti su 96 e critiche 15 su 15.
- **Una cosa appena messa in memoria è già in mente** (`zitta`, organo 18): accanto alla frase ne resta il numero, non il testo, se la frase non la tocca.
- La regola dell'organo 15 dice «prima lui»: una reazione sentita, una premura sì, un consiglio no.

### I cinque difetti
1. **Due argomenti nella stessa frase** (`bancoAltri`): la frase lunga si divide dove cambia discorso e ogni argomento ha i suoi posti (due fatti e una conversazione). Le parole cercate sono le più rare di tutta la frase, non le prime otto, che a voce sono riempitivi. Google riceve sempre una richiesta sola.
2. **Il complimento a un altro** (`DOPA_ALTRI`): «è molto bravo» di un film non è più una lode a JARVIS. Cambiano 4 frasi su 1.248, tutte giuste.
3. **«Quante volte…»** (`bancoConto`, `tempoFinestra` da un mese a un altro): per i litigi conta i giorni su tutto il periodo, frase per frase, e dice da quando comincia l'archivio. Se non lo chiede lui tornano le ultime due volte, solo col permesso della parte riservata. Per tutto il resto niente numero, perché contare sulle parole direbbe il falso: tornano più appunti, ognuno col suo giorno.
4. **Le righe che non c'entrano.** Sette cause, ognuna misurata:
   - la *forma* di domanda allargava le maglie: su 320 frasi vere 108 sembrano domande e 25 cercano un ricordo (`bancoCercaRicordo`); 72 non aprono nemmeno la ricerca (`bancoSoloAdesso`);
   - **il suo nome** (`bancoSenzaNome`, `laboratorio/calore/nome.py`): metà dei ricordi dicono «JARVIS», e chiamarlo per nome li faceva salire tutti di 0,11, il doppio della soglia per tornare in mente. Nelle altre frasi lo scarto è 0,01. Succedeva in 35 frasi su 303. Ora a Google va la frase senza il nome, se è detto solo per chiamarlo;
   - una frase che rimanda al discorso («che ne pensi?») vale per il discorso, non per quelle tre parole;
   - un mese intero non è un momento: con un argomento resta la soglia di sempre, e si cerca in tutto il mese;
   - una cifra torna solo se si parla di soldi; «cosa è successo ieri» vuole i fatti di ieri; un impegno con la data vale per quel giorno;
   - la parte privata di una conversazione torna solo se la frase tocca proprio quella.
5. **Il ricordo buono rimasto fuori**: ora torna, da un appunto della notte.

| | clone pubblicato (v47) | v48 |
|---|---|---|
| righe di memoria accanto a 320 frasi vere | 877 | **441** |
| conversazioni vecchie, sulle stesse | 207 | **75** |
| caratteri accanto alla frase, media | 2.511 | 2.052 |
| 487 domande, risposta già davanti | 469 | 469 (+0, −0) |
| 14 domande con una data, risposta precisa | 14 | 14 |
| preparazione in laboratorio, media | 109 ms | 104 ms |

**Lette alla cieca** 150 righe a caso, mescolate fra le due versioni: serviva il 28 % prima (40 su 144) e il 38 % adesso (31 su 82). Delle 40 utili ne sono uscite 10, quasi tutte una in più su un argomento che davanti c'è già. Sei righe su dieci restano inutili: si può fare meglio.

### Il JARVIS 347
`INCLUSI_GITHUB` fra le chiavi note (`costruisci.py`, `teca.ts`). Costruito dal sorgente pubblicato: a organi spenti 225 richieste su 225 identiche. Organi in 83 combinazioni, 996 turni: nessun errore. Sedici richieste insieme con organi diversi: 48 su 48 come da sole.

## Le due prove vere dell'1 e 2 gennaio 2027 (clone v48)
### Il dialogo, 30 frasi mai viste: non passa
Cervello nuovo tutto acceso contro JARVIS, voto alla cieca: 9 al cervello nuovo, 16 a JARVIS, 5 pari. Ne servivano 18 su 25. Quattro giri di voti insieme: 45 a 42, 19 pari.
Dove perde è più asciutto: 27 parole contro 34 nelle 16 coppie perse. I pezzi del dialogo non si propongono per JARVIS.

### La memoria da sola, 40 domande con la risposta nota: passa
`laboratorio/dialogo/prova30.py --memoria`, `laboratorio/peso/` (sorteggio, conto a vuoto, foglio alla cieca, conto finale). Regola scritta prima: contano le domande dove uno solo risponde giusto.
Sono a discorso iniziato; le domande dell'esame vengono solo dalla metà aperta e partono dal database col loro numero. JARVIS può cercare coi suoi strumenti, e i vettori delle ricerche nuove li fa la chiave del clone.

| domande | quante | memoria nuova | JARVIS |
|---|---|---|---|
| esame | 19 | 18 | 17 |
| conversazioni passate | 7 | 6 | 2 |
| seguito della battuta di prima | 4 | 4 | 1 |
| nome storpiato dalla voce | 4 | 4 | 2 |
| dopo un cambio di argomento | 2 | 2 | 0 |
| cose cambiate | 2 | 2 | 2 |
| **totale** | **38** | **36** | **24** |

Una sola giusta: 12 a 0. Due domande fuori, serviva GitHub, chiuso nella prova. JARVIS ha cercato in 18 domande su 40, la memoria in 7. 106 chiamate, 2,37 $.

Limiti: sull'esame i due sono quasi pari; il vantaggio è sulle domande scritte costruendo la memoria. Ha giudicato Claude, alla cieca (senza le dubbie 10 a 0).
Gli appunti della notte erano scritti a mano: senza, il fatto giusto è davanti in 32 domande su 40 (con 36, JARVIS 17) e in 434 su 487 (con 469, JARVIS 280).

**Tempi.** Prima parola 0,46 s JARVIS, 1,22 la copia. Il salto segue l'organo 12 (`svelto`, `thinking: between_tools`), non la memoria: la notte dell'1 gennaio le versioni con `svelto` erano le più veloci (0,67–0,70 contro 1,21), nelle due prove dopo le più lente. La memoria va portata senza `svelto`.

## Una memoria più leggera per il database (2 gennaio 2027, v49)
Stesse identiche cose davanti a Claude, meno lavoro. Cinque letture riscritte in `banco.ts`, nessuna tabella nuova:
- **significato**: una lettura sola per tutti gli indizi, e ogni vettore si tira fuori una volta (`vettore + zero`), non una per ogni distanza;
- **quanto sono rare le parole**: il nome proprio si controlla prima con un'occhiata (`strpos`), poi con la regola intera; con la macchina del tempo la memoria si scompone una volta sola, non una per parola;
- **parole**: `to_tsquery` si prepara una volta, non una per riga;
- **appunti e indice**: gli spazi dei riassunti si mettono a posto solo se ce n'è bisogno (era il passaggio più caro: 30 millesimi di millesimo l'uno, su 40 riassunti).

Processore del database a turno, in laboratorio (`laboratorio/peso/cpu.py`): JARVIS 14 ms, memoria nuova da 41 a 29; con la macchina del tempo, cioè nelle prove, da 110 a 63 (JARVIS 22).
Il di più rispetto a JARVIS scende da 27 a 15 ms. Preparazione prima di Claude, mediana: da 48 a 41 ms (JARVIS 30).

Uguale a prima in 2.437 richieste su 2.437 (`uguali49.py`, `uguali327.py`, `batteria_testi.py`): tre versioni, adesso e allora, le 487 domande e le 327 frasi vere dentro la loro conversazione.

## Le cose private (2 gennaio 2027)
`laboratorio/peso/private.py`: che cosa di delicato arriva accanto alla frase quando la frase non ne parla. 327 frasi vere, JARVIS contro la sola memoria nuova.
- 31 volte JARVIS ha davanti una cosa davvero privata che non c'entra e la memoria nuova no; il contrario mai.
- Le 162 righe diverse che la memoria nuova aggiunge sono state lette tutte: nessuna privata fuori posto.
- Uguali in tutti e due: le conversazioni delle ultime 48 ore e la loro parte riservata, che mette JARVIS con la sua regola.

## Il sonno col modello vero (2 gennaio 2027, v50)

Haiku 5.5 ha riletto 101 conversazioni e scritto 301 appunti: 261 passavano il controllo, 40 no. Spesa 0,032 $. Le tre regole scritte il 25 dicembre:

| regola | esito |
|---|---|
| 1. con dieci volte la memoria guadagna sul banco, perdendo al massimo una domanda | sì: sulle 85 conversazioni +9 −0, +8 −0, +8 −0 (tre estrazioni) |
| 2. riletti tutti, sbagliati al massimo 2 su 100 | **no: 15 su 261 (5,7)**. Cinque copiano un anno sbagliato del riassunto; gli altri cambiano chi ha fatto cosa o aggiungono una parola. Tre erano cose private |
| 3. l'esame di oggi non peggiora | sì: 78 su 80, senza appunti 77 |

Risposte pronte sulle 487 domande (`peso/giri.py`, `peso/conta_giri.py`):

| memoria | oggi | con dieci volte i ricordi |
|---|---|---|
| JARVIS | 280 | 199 |
| memoria nuova senza appunti | 434 | 382 |
| con gli appunti del modello | 450 | 428 |
| con gli appunti scritti a mano | 469 | – |

Togliendo sbagliati e privati il guadagno resta (449). Per questo il controllo del codice è più severo: **tutte** le parole dell'appunto vengono dalla
conversazione (prima tre su quattro), l'anno del riassunto si corregge prima che il modello legga, il giorno della settimana deve tornare col calendario, più
parole di coppia e di salute fra quelle che non passano. Sugli stessi appunti ne lascia 175, 3 sbagliati (1,7 su cento), nessuno privato; 445 su 487, e con dieci
volte i ricordi +7 −0, +7 −0, +6 −0. **Non è una prova**: è stato scelto dopo aver visto gli sbagli. Serve un giro nuovo del modello, riletto da capo.
Fino ad allora la memoria nuova si intende senza appunti: nelle 327 frasi vere mette davanti una cosa delicata fuori posto in 65 (JARVIS 109), con 24 ms di
processore del database a turno (JARVIS 13).

## Portarla in JARVIS, un pezzo alla volta (2 gennaio 2027, piano scritto, niente ancora fatto)

Quanto rende ogni pezzo, messo sopra quelli prima (`peso/passi.py`, 487 domande; «una ricerca» = gli strumenti di JARVIS con la frase com'è detta):

| pezzo | davanti | davanti o con una ricerca |
|---|---|---|
| JARVIS 347 | 280 | 331 |
| 1 · la ricerca nuova al posto di `conversazioni_cerca` (senza indice) | 280 | 471 |
| 2 · i ricordi che tornano da soli (`banco, tempo, sapere, continuita, cancello`) | 404 | 477 |
| 3 · l'indice delle frasi (`indice`) | 434 | 479 |

Lo strumento da solo trova la risposta 91 volte (JARVIS), 355 (nuovo). Nella prova vera JARVIS ha sbagliato 14 domande su 38 e in 7 aveva cercato fra le conversazioni: con le parole della domanda
la ricerca nuova la trova in 6 di quelle 7, quella di oggi in 2 (`peso/ricerca40.py`). Sulle 80 dell'esame, che non ho scritto mentre costruivo la memoria, il vantaggio è piccolo: 71 → 77 davanti.

- **Vettori** (`peso/vettori_frase.py`): 1,67 testi a frase invece di 1. Giorno medio 125 frasi, massimo 543: con la quota di 1.000 al giorno, oltre 300 frasi si torna a un testo solo.
- **Google fermo**: 413 su 487 con le sole parole (JARVIS 75 senza il suo motore di riserva, che in laboratorio non c'è).
- **Tempi sul server**, a copia calda, 24 frasi: 139 ms JARVIS, 143 la memoria nuova senza appunti.
- **Nel codice**: pezzo 1, un aggancio e una funzione SQL di sola lettura; pezzo 2, quattro agganci (conversazioni, fatti vicini, fatti recenti, riga della memoria), un ruolo di sola lettura, tre indici per
  le parole, la tabella dei centri (tre righe); pezzo 3, la tabella delle frasi e il lavoro di notte. Il nucleo resta com'è: 126 fatti, il tetto di JARVIS è 400.
- **Interruttori**: una riga di `jarvis_cache`, letta a ogni frase. Se la memoria nuova sbaglia o passa il secondo, quella frase usa la memoria di oggi.
- **Pubblicare JARVIS costa**: la prova generale fa domande vere a Claude, 0,445 $ l'ultima volta. Quindi una pubblicazione sola, tutto spento, poi si accende.

