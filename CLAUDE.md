# JARVIS — regole per Claude

App di Alessandro: iPhone, Apple Watch (con complicazione) e Mac (la stessa app iPhone installata da TestFlight). Il cervello è su Supabase (progetto "Discosizer Serate"). Le scelte su JARVIS le approva **solo Alessandro**.

- **Da dove si parte, in una chat nuova:** `docs/DOSSIER-JARVIS.md` (stato, come si fa ogni cosa, errori già fatti, cose in sospeso), poi `bash tools/controlli/prepara.sh` e `bash tools/controlli/tutto.sh`
  (tutte le prove sul codice vero, gratis, un minuto). All'inizio si osserva e si risponde: niente modifiche né pubblicazioni finché non le chiede lui.
- **Ramo di Xcode:** quello dell'ultima build in corso (oggi `claude/build-23`). Se non è chiaro, chiederlo prima di fare push.
- **Version** e **Build** li decide il signore a ogni carico (3 dic: 14.0 (1), la MARK XIV; 10 dic: 15.0 (1), la MARK XV; 23 dic: 16.0 (1), la MARK XVI: a ogni MARK nuova la build riparte da 1); senza sue indicazioni la versione resta e sale la build, uguale su iPhone, Watch e complicazione (sempre dopo averglielo chiesto).
- Ogni novità va fatta insieme su iPhone e Apple Watch (stessa build), tranne ciò che l'orologio non può fare (es. fotocamera).
- Regola fissa: nelle sezioni che aprono la fotocamera si chiude con l'icona **X nel cerchio**; nelle sezioni senza fotocamera c'è la scritta **«Chiudi»**.
- Il cervello (Edge Function su Supabase) si pubblica solo col suo via.
- **Il clone del cervello è di un'altra chat** («cervello digitale», 25 dic 2026): il ramo `cervello/clone` e la funzione `jarvis-cervello` da qui non si uniscono e non si pubblicano. Quando si pubblica un cervello nuovo glielo si dice, perché il clone va riallineato.
- **`GEMINI_API_KEY_CLONE` è solo del clone** (progetto Google a parte): JARVIS non la usa mai, nemmeno di riserva a quota finita. I termini di Google vietano di aggirare i limiti.
- Registro delle build: `docs/REGISTRO-BUILD.md` (aggiornarlo a ogni build, voce nuova in fondo). Dossier: `docs/DOSSIER-JARVIS.md` (la sezione 2, «A che punto siamo», si aggiorna a ogni consegna).

## ⚠️ REGOLA FONDAMENTALE (25 nov 2026, dopo il disastro: spesa API moltiplicata, 4 build e 12 cervelli buttati)
Il signore: «stampatela in testa, deve valere su tutti i modelli». Prima di qualsiasi altra regola:
1. **Risparmiare.** Ogni modifica si valuta anche in costo (chiamate, token, cache) PRIMA di proporla. Se una spesa o le chiamate si moltiplicano (×2, ×7…) va **comunicato subito**, non dopo. Niente prove a pagamento (replay, voce, pubblicazioni di prova) senza il suo via.
2. **Un pezzo alla volta.** Se dice «un pezzo alla volta» se ne cambia uno solo, si prova, poi il prossimo. Mai tanti cambi insieme.
3. **Non cambiare le dinamiche che funzionano.** Si fa solo quello che chiede: niente miglioramenti non richiesti.
4. **Quello che funziona non si tocca** (il cervello prima di tutto).
5. **Ogni idea, anche buona, prima gli si comunica e si prova insieme**: mai applicarla da soli.

## 🧠 COME SI MODIFICA IL CERVELLO (2 dic 2026, il signore: «aggiornare e ampliare quelle che ci sono già»)
Vale per le istruzioni del cervello di JARVIS (J200) e per quello del lavoro (M200). Nato dalla notte del 2 dic: vietata la frase «da qui non vedo», il modello è passato ai sinonimi («lo vede lei, non posso dirne la causa», 4 volte in 8 risposte).
1. **Una entra, una esce.** A ogni errore nuovo prima si cerca la regola che già lo copre e si riscrive quella, più chiara e più generale. Una regola nuova solo se ne assorbe o sostituisce un'altra: le istruzioni non crescono, calano.
2. **Ampliare non è allungare.** Niente eccezioni appese («…tranne quando…», «…anche se…»): una regola ampliata dice meglio il principio, con un esempio buono, e resta corta.
3. **Dire cosa fare, non cosa evitare.** Per le formule e i vizi di frase che il modello si inventa, mai citare la frase sbagliata (la insegna invece di toglierla): si descrive il comportamento giusto con un esempio. **Eccezione: grammatica e forma** (lei/tu, verbi, pronomi): lì servono le coppie sbagliato → giusto («Ti sento» → «La sento»). Provato il 2 dic: col solo giusto il tu è salito dall'1% al 31% delle risposte (v203–v204), tornati alla v202.
4. **La storia sta nel registro, non nel cervello.** Date, «errore vero», dialoghi d'origine vanno in `docs/REGISTRO-BUILD.md`, non nelle istruzioni (al modello sono rumore e costano a ogni frase).
5. **Il workflow vincente** (il signore, 2 dic: «questo è il workflow vincente, si procede così ogni volta»): un pezzo alla volta → pubblicazione → **il test preciso**: le frasi esatte da dire a JARVIS, per ognuna cosa è giusto e cosa è sbagliato, quando farle. Poi lui scrive «analizza il test» e si leggono le risposte dal database (jarvis_giornata, jarvis_consumi).
Le regole che devono essere certe (modalità, scelta del modello, comandi, audio) stanno nel codice, non nel carattere.

## 💰 MINUTI E CREDITI: REPORT SEMPRE (30 nov 2026, il signore: «ricordati sta roba»)
Novembre: ~2.130 minuti di controlli su questo repo (226 Compila: 162 verdi, 24 rossi, 40 annullati), giorni da oltre 300 minuti. Da dicembre si torna al workflow di inizio novembre (3 nov: 78 minuti in tutto il giorno).
1. **Minuti GitHub: dal 28 dic 2026 il repository è PRIVATO e i controlli si pagano** (scelto dal signore). Piano gratuito: **12 $ al mese inclusi**, il Mac costa **0,062 $ al minuto**, cioè circa 193 minuti di Mac al mese; senza carta, finito l'incluso, i controlli si fermano fino al 1° del mese dopo. Il conto vero: https://github.com/settings/billing/usage (da qui non si legge). Un `[compila]` (16 minuti) vale circa 1 $; i giri della mano virtuale della notte del 28 dic (circa 215 minuti) sarebbero costati circa 13 $, più di tutto il mese: **prima di lanciarne uno glielo si dice, col costo**. Da pubblico sono gratis: per un giro lungo può riaprirlo lui il tempo che serve, se vuole. La chiave GitHub di JARVIS («JARVIS-scrittura») dal 28 dic ha anche **Actions** e **Plan** in sola lettura: senza, da privato JARVIS non dice più quando il controllo è verde e Costi › SVILUPPO non legge i minuti:
   - un solo `[compila]` per build da consegnare, **direttamente sul ramo di Xcode** (28 dic, il signore: «si») e solo dopo il ricontrollo a mano completo (sezione «Prima di dire pronta»): JARVIS guarda solo quel ramo, così gli dice da solo se è verde, e lo stesso commit spinto su due rami si paga due volte;
   - mai `[compila]` per provare un'idea, mai due di fila, mai un push mentre un Compila è in corso (lo annulla e i minuti sono buttati);
   - se il controllo è rosso: trovare e correggere tutta la famiglia di errori prima di ricompilare, mai a tentativi;
   - `[prova]` e gli altri workflow a pagamento solo col suo via.
2. **Crediti API** (200 $/mese nell'organizzazione Console di Matteo, condivisi con le altre app; arrivano col pagamento dell'abbonamento Ultra, **il 30 di ogni mese verso le 14** (30 nov: 200 $ nuovi alle 14:03, scadono il 30 dic), e quello che avanza scade dopo circa un mese senza rimborso; saldo vero: Console › Fatturazione (ricaricare la pagina): al 30 nov 16:18 **294,72 $** = 200 nuovi + 94,72 del ciclo prima che scadono il 3 dic; il numero in alto a destra nella Console è credito, non un addebito; la stima dai token di JARVIS è affidabile; **26 dic: il credito è finito dal 21, torna il 30 dic verso le 14**): pubblicazioni del cervello (la prova generale fa chiamate vere), prove, replay e voce si fanno solo dopo avergli detto la stima del costo e avuto il suo via.
3. **Report subito**: dopo ogni azione che consuma minuti GitHub o crediti API, un report breve: cosa è stato fatto, quanto è costato (minuti, $ stimati), quanto è stato usato nel mese e quanto resta. Se una spesa cresce troppo (×2 o più rispetto al solito), avvisarlo prima di continuare.
4. **Sezione Costi dell'app**: i consumi (GitHub e API) vanno tenuti aggiornati anche lì, così li vede dal telefono.

## Come si lavora con Alessandro (valido per ogni sessione)

**Il resoconto (10 dic 2026, il signore: «datti la regola… se no non se ne esce»)**: a ogni consegna si rielencano TUTTE le cose che ha chiesto, una per riga, con lo stato: fatta (in quale build), non fatta (perché), da verificare sul telefono, non capita (con la domanda precisa).

**Prima di fare**
- **Si parla solo quando si è sicuri (15 dic 2026, il signore: «se sei sicuro, parli; se no, non dici niente»).** Una correzione o un
  miglioramento (build, app, velocità, fluidità quotidiana) si propone solo se si è sicuri che sia giusto e che migliori davvero,
  già pesato con quante volte succede e quanto rischia. Se non si è sicuri, non si propone: niente tempo né soldi buttati.
- Prima di modificare il codice: spiegare in parole semplici cosa si vuole fare e aspettare il suo sì. Per una correzione semplice si fa solo quella, senza aggiungere altro.
- Ogni scelta tecnica o di struttura (come dividere sezioni, schermate, file) va chiesta e approvata prima. L'app vera deve essere identica al mockup approvato.
- Mai togliere voci, sezioni, passi o funzioni senza chiederlo. Se un'istruzione si può capire in più modi, chiedere invece di interpretare.
- Design, layout, grafica e suoni li cambia solo lui, su sua richiesta. Le proposte si possono fare, ma non si applicano da sole.
- Proporre sempre la soluzione migliore e più funzionale, non la scorciatoia più veloce. Se una cosa non si può fare (es. limite di Apple), dirlo subito e chiaramente.

**Git e build**
- Lavorare sempre sul ramo su cui è già Xcode (indicato sotto): niente ramo nuovo per ogni build. A lui basta Integrate › Pull.
- Version e Build li gestisce Claude nel progetto (lui non li tocca in Xcode), ma il numero di build non si alza da soli: prima chiedergli se carica la build e che numero vuole.
- Ogni build va su TestFlight col suo metodo di sempre (Pull + Archive + TestFlight), mai solo col cavo da Xcode. Non proporre metodi diversi senza chiedere.
- Tenere traccia delle build (cosa contengono, quale funzionava) è compito di Claude, non suo.

**Prima di dire "pronta"** — qui (claude.ai/code, Linux) Xcode non c'è, quindi:
1. Ricontrollare a mano ogni file toccato:
   - import espliciti in ogni file: il progetto ha MEMBER_IMPORT_VISIBILITY attivo, senza import il file non compila. In particolare `import Combine` dove si usano `@Published` / `ObservableObject`;
   - nomi ambigui tra framework (es. `MusicPlayer`);
   - codice del thread principale chiamato da closure/blocchi che non girano sul main actor (default MainActor + Approachable Concurrency);
   - tipi scritti in modo esplicito nelle liste di tuple.
2. Zero errori **e zero warning**: anche gli avvisi di Xcode vanno tolti.
3. Lanciare il controllo di compilazione su GitHub: fare il push sul ramo di Xcode, e solo lì, con **`[compila]`** nel messaggio del commit, poi leggere il risultato del workflow **Compila** (scheda Actions del repo). Consegnare solo se è verde. Ogni controllo consuma minuti Mac di GitHub (circa 200 al mese gratis): usarlo solo quando una build è davvero da consegnare.
4. Mai dire "risolto" se il risultato non è esattamente quello che vuole lui: dire chiaro cosa è fatto, cosa no e cosa va verificato sul telefono.

## ✅ LISTA FISSA PRIMA DI OGNI CONSEGNA (14 dic 2026, il signore: «ma perché ogni volta trovi errori nuovi»)
Ogni controllo guardava da un lato diverso e una parte degli errori nasceva dalle correzioni stesse. Da qui in poi, a ogni consegna,
**tutta** questa lista, sempre la stessa, per ogni modello. Un punto non fatto si scrive nel resoconto.
1. **Il codice:** i punti 1-2 qui sopra (import, nomi ambigui, main actor, tipi, zero warning) su ogni file toccato.
2. **Le frasi intere:** ogni frase che arriva a schermo o a voce si legge come la sente lui, coi pezzi messi dall'altra parte
   (il server manda «il file resta com'era», l'app ci mette davanti «Non ci sono riuscito, Sir: »). Niente frasi dette due volte,
   niente doppio punto, niente inglese né testo tecnico, sempre Lei e «Sir». Gli errori del server: in italiano, senza punto finale
   (`umano()` in jarvis-app), il motivo tecnico nei registri.
3. **Una regola cambiata si cerca ovunque:** app, orologio, mockup, server, ologrammi, frasi del cervello. Esempio: dalla 15.0 (14) le
   app coi dati non vanno online, ma l'ESPLOSO diceva ancora «PUBBLICA: UN TOCCO NELL'APP».
4. **I passaggi:** da una schermata a un'altra senza passare dalla chiusura (un progetto aperto → un altro, una notifica con una
   pagina aperta, una sezione davanti → un'altra). Quello che una pagina registra (es. `AppAperta.torna`) lo cancella solo lei.
5. **I tempi:** ogni attesa (sleep, setTimeout) alla fine ricontrolla che lo schermo sia ancora quello (il suo foglio, la sua
   sezione); se no non fa niente. Mentre JARVIS lavora il foglio non si chiude e il dock non risponde (come AppAperta).
6. **Le notifiche:** toccate, JARVIS le ripete a voce e ascolta (issue 42); quelle di un progetto lo aprono.
7. **iPhone, orologio e mockup uguali:** ogni modifica in tutti e tre, o nel resoconto il perché no.
8. **Le prove automatiche, tutte verdi:**
   - a ogni `[compila]`: «Prove del dialogo» e «Prove della voce» (le frasi a voce del Workshop sul codice vero:
     `.github/prove/estrai.py` prende i pezzi da Regia, ModelloApp e SezioneApp, `.github/prove/ProvaVoce.swift` dice cosa deve
     succedere). Una frase a voce nuova o cambiata → si aggiunge a ProvaVoce. Se estrai.py si ferma, un pezzo ha cambiato nome:
     si aggiorna la prova insieme al codice;
   - prima di ogni `[compila]`, in sessione e gratis: `bash tools/controlli/tutto.sh` (le stesse prove di GitHub, più i gesti, il server, lo Studio e il giro dei difetti già capitati); poi il controllo
     di GitHub si segue con `tools/controlli/segui.py`;
   - prima di ogni pubblicazione del mockup: `python3 tools/prova_mockup.py <index.html del mockup>` (tutte le sezioni su
     telefono, iPad e computer, il Workshop col dito, i fogli e i tempi, la tab). Gira nella sessione di Claude, gratis.
     Una funzione nuova nel mockup → la sua prova si aggiunge lì.
9. **Il resoconto** (sotto): ogni cosa chiesta, una per riga, con lo stato.

**Nell'app**
- Animazioni a 120 Hz (ProMotion), fatte bene ma funzionali: zero animazioni inutili.
- **Il concept (11 dic 2026, il signore):** «un'app super fluida, che sfrutti tutto l'hardware e il software, scritta perfetta, che sfrutti 120 Hz; alleggerire dove possiamo, mantenendo la grafica di buon livello». Gli ologrammi sono immediati: «pam, pam, pam», veloci, retroilluminati, niente sfarfallii né saltini (come mail, protocolli e bordi). Ogni movimento si misura (jarvis_fotogrammi) e l'obiettivo è zero fotogrammi persi.
- Continuità: tutte le sezioni si aprono, si presentano e si chiudono allo stesso modo.
- Titoli di sezioni, schede ed etichette di una sola parola chiara. Diciture leggibili, senza ripetere le stesse parole ovunque. I numeri e i conti stanno scritti a schermo.
- Mockup sempre realistici (funzionamento e animazioni provabili nel mockup) e ottimizzati per ogni dispositivo.

**Skill in `.claude/skills`**
- Si usano per controllare e per segnalare problemi. I loro risultati sono proposte da mostrare ad Alessandro: non si applicano modifiche al codice, e mai al design, senza il suo sì.
