# JARVIS — Mark 14 (multipiattaforma)

> **Documento di apertura per la chat nuova dedicata a JARVIS Mark 14.**
> Aggiornato al **30 nov 2026**. Chi legge: sei l'assistente di **Alessandro** («Sir», del Lei, italiano, tono maggiordomo alla Tony Stark, confronto maturo).
> Prima di lavorare leggi anche: **`CLAUDE.md`** (regole del progetto), **`docs/REGISTRO-BUILD.md`** (storico build e cervelli, la voce più nuova in cima), **`docs/DOSSIER-JARVIS.md`** (architettura generale). Questo file è il punto di partenza di Mark 14; non ripete tutto, rimanda.

---

## 0. Come far girare questa chat al massimo (leggere per primo)

Per avere qui la stessa capacità delle chat migliori:

- **Modello e sforzo:** tenere la chat su **Opus 5.5** con sforzo **alto** (`/model`, `/effort high`). È la potenza di base.
- **Niente argomenti di cyber-sicurezza in questa chat.** Sono il tema che fa scattare un classificatore di sicurezza e declassa il modello per l'intera conversazione. Qualunque discussione di quel tipo va tenuta in una **chat separata, usa-e-getta**; questa resta sul lavoro dell'app di JARVIS e così resta su Opus 5.5.
- **Un pezzo alla volta, richieste precise:** vale la REGOLA FONDAMENTALE di `CLAUDE.md` (risparmio, niente cambi non richiesti).

---

## 1. Stato attuale (verificato il 2 dic 2026, 01:50)

- **Chat di lavoro:** una sola chat alla volta tocca codice e cervello (1 dic, il signore: «lavora questa», la sessione `session_014JqBbK…`). Le altre, se aperte, leggono e scrivono solo documenti: due chat che caricano sullo stesso ramo si pestano i commit e un push durante un Compila lo annulla.
- **Ramo Xcode:** `claude/build-23`. **Version app:** `13.9`. **Ultima build:** `13.9 (33)` = la 32 + cuffie (la voce segue l'uscita nuova) + anticipo anche dopo le foto + frase doppia non ridetta + misure (folla, voce fuori). Compila VERDE (run 46778843379), 2 dic. La 13.9 (32) era la 30 + l'isola; la 31 è scartata.
- **Cervello vivo:** `jarvis` **versione 200** = v195 + tre vizi corretti («da qui non vedo», note dell'app dette ad alta voce, «lo prendo da quello che mi dice lei»), commit `99700cc`, sha256 `069db63b…`, 2 dic 01:20. `jarvis-briefing` **versione 50**.
- **Problemi aperti (1 dic):** tagli quando si ferma a pensare (il verdetto «aspetto» del cervello arriva dopo che la pausa è scaduta); anticipo spento per 10 minuti dopo ogni foto (risposte a ~3,4 s invece di ~0,8 s); la memoria legge solo gli 80 fatti più recenti e perde quelli importanti ma vecchi (Vinyl Hustler); l'archivio salva doppioni e nomi storpiati; vizi «da qui non vedo» e «lo prendo da quello che mi dice lei»; voce sparita con l'isola uscendo per scegliere una foto (causa da capire).
- **⭐ Cervello di riferimento (il migliore, da cui tornare sempre, col suo via):** `jarvis` **v187** (sha256 `1f407a64…`, commit **`ccbd47f145891d56d9d266d7558c419272f666b9`**, copia in `supabase/riferimento/cervello-migliore-30nov/`) + `jarvis-briefing` v50 (sha256 `25ee3928…`). Comando di ritorno in cima a `docs/REGISTRO-BUILD.md`. Secondo punto di ritorno: v181 del 29 nov (`supabase/riferimento/cervello-migliore-29nov/`).
- **Supabase:** progetto «Discosizer Serate» (`axalouhijcsizqgnneco`). Cervello = Edge Function `jarvis`, file unico `supabase/functions/jarvis/index.ts`.
- **Chiave API:** «JARVIS» nell'organizzazione Console di Matteo (piano Ultra, 200 $/mese di credito). Ricarica solo a mano.

---

## 2. Cos'è JARVIS

Assistente vocale personale di Alessandro, stile Iron Man. App vera (non una skill), **un solo cervello** su Supabase servito a tre dispositivi che già condividono conversazione e stato:

- **iPhone** 15 Pro — app nativa Swift (TestFlight)
- **Apple Watch** SE 2 — app watchOS + complicazione
- **Mac** — la stessa app iPhone installata da TestFlight

Carattere: maggiordomo inglese alla Tony Stark, acuto, simpatico, confidente e amico, con molta umanità e grande intelligenza; il «ritratto» completo del carattere è in `docs/` e nella memoria del progetto. **Regola del 27 nov:** il carattere non si tocca più, si migliora giorno per giorno dai dialoghi (lui parla con JARVIS, poi chiede l'analisi; si corregge solo un errore vero che si ripete).

### Come si pubblica il cervello (solo col suo via)
1. push del file su GitHub (ramo `claude/build-23`);
2. `insert into jarvis_deploy_codici (codice, scade) values ('<hex48>', now()+interval '10 minutes')`;
3. `select net.http_get(url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-deploy?funzione=jarvis&da=github&ref=claude/build-23&sha=<sha256 del file>&codice=<hex>', timeout_milliseconds := 600000)`;
4. dopo ~170 s leggere `net._http_response where id=…`; la prova generale deve risultare «superata».

### Controllo compilazione app
Push con **`[compila]`** nel messaggio del commit → workflow **Compila** su GitHub (`gh run … -R Matteocosta1/jarvis`). Consegnare solo se verde. **Mai push mentre un controllo Compila è in corso** (lo annulla).

---

## 3. Risultati raggiunti (cosa funziona oggi)

JARVIS è nella forma migliore mai avuta (Alessandro, 30 nov: «per me questo è il miglior cervello», «JARVIS secondo me adesso è perfetto»). In sintesi, quello che è già vivo:

- **Dialogo** umano e fluido, con toni ed emozioni, interruzione a voce, lui ha sempre la priorità; voce ElevenLabs v4 Turbo.
- **Memoria** (seconda memoria): fatti, persone, promesse, cose viste con gli Occhi, idee, filo della giornata; memoria per significato (Gemini + motore Supabase di riserva).
- **Sezioni**: Occhi (fotocamera + web + riconoscimento dischi/prezzi), LiDAR, Studio (3D), Musica (Apple Music), Social (Instagram), Browser (YouTube), Spesa, Meteo, Diario/Vitals, Confidente, Interprete, Cucina, Scanner, Documenti (PDF a voce), reparto Bea, SISTEMI (GitHub, Supabase, Archivio, Costi, EDITH), Protocolli (Lavoro/Rientro/Notte).
- **Briefing** del mattino con meteo, posta, impegni, novità sulle sue passioni; e le date di oggi dalla memoria + checklist serata.
- **Le modalità a comando vocale** (novità 30 nov): vetrina (registri cliente/amico/Beatrice), missione (col Piano), ufficio, pista, focus, lezione, confronto, relax. La modalità attiva la tiene il cervello (in `jarvis_cache`), vale su tutti i dispositivi, si spegne dopo 3 ore di silenzio. I Protocolli restano separati.
- **Iniziativa** (30 nov): nei primi scambi della giornata (dalle 5, dopo una pausa vera) una frase gentile su una ricorrenza/compleanno/promessa di oggi, mai nelle notifiche scritte, mai in vetrina.
- **Foto della libreria rivedibili in chat** (build 13.9 (28)).
- **Sicurezza cervello**: dopo aver letto contenuti dal web (NON_FIDATI), le azioni verso il mondo chiedono conferma; dopo il «sì» le rifà tutte. Prezzi e valori di mercato sempre con ricerca web prima di dare una cifra; `web_fetch` per leggere pagine intere.

Lo storico completo build per build è in `docs/REGISTRO-BUILD.md`.

---

## 4. Cos'è Mark 14 — lo scopo

**JARVIS multipiattaforma** (issue GitHub **#25**): un solo assistente che «vive» sui dispositivi intorno a lui, a bisogno. Il cervello è già uno solo, quindi JARVIS non va «installato»: gli serve una finestra su qualunque schermo. Le quattro strade ragionate con Alessandro il 30 nov:

1. **JARVIS da un QR** — l'iPhone mostra un QR, un dispositivo qualsiasi (TV, PC, tablet) lo apre nel browser e diventa JARVIS; permesso temporaneo che scade, niente accesso alla memoria, su un dispositivo non suo parte in **modalità vetrina**.
2. **AirPlay** — voce di JARVIS dalle casse / sulla TV, cervello sul telefono (fattibile con Apple già oggi).
3. **I suoi dispositivi** (iPhone, Watch, Mac, iPad) che si passano conversazione e modalità — in buona parte già c'è.
4. **FRIDAY** — gemella con la memoria di Beatrice (vedi §6).

### ⚠️ Confine tecnico ed etico (deciso il 30 nov — non riaprire)
L'idea di un programma che **si installa da solo** sui dispositivi altrui via Wi-Fi **non si fa**: è tecnicamente impossibile su dispositivi altrui bloccati, è un malware e sarebbe illegale, e non serve. L'obiettivo vero (JARVIS/FRIDAY che aiutano anche quando il telefono non è in mano) si raggiunge con le strade sopra + l'SOS su Apple Watch. Se il tema torna, spiegarlo con calma e riportare qui, senza costruire nulla in quella direzione.

### Altri cantieri collegati (idee del 30 nov, in cantiere)
- **Agenti**: dentro l'app due agenti (un «guardiano» che segnala posta/scadenze/serate senza agire; uno della memoria/archivio e checklist) + un «collega interno» per sezioni e briefing che riferisce solo a JARVIS. Tutti da costruire (al 30 nov **non esistono ancora**), con regola: nulla che muova soldi o scriva a clienti senza il suo sì. Gli **11 agenti di Messina** sono un progetto a parte (corporation + trasporti), separati da JARVIS.
- **Archivio dei lavori + checklist** tenuti da JARVIS.
- **Lista modalità** da ampliare nel tempo (a comando vocale).
- **Swipe che cancella davvero** i messaggi dalla chat: rimandato (rischio sul filo della conversazione), da rivedere quando si lavora per Messina.

---

## 5. Protezione di Beatrice (il cuore «umano» di Mark 14)

Nato dall'esempio del 30 nov (Bea aggredita, telefono strappato). La versione che aiuta davvero:
- **FRIDAY sull'Apple Watch** (quando Bea ne avrà uno): se le strappano il telefono, l'orologio resta al polso → allarme e posizione a lui e ai contatti scelti, con una pressione o una frase.
- **Codice di pericolo** per FRIDAY che fa partire tutto in automatico.
- **SOS Emergenze di Apple** già pronto, agganciato.
- **FRIDAY da QR** su un dispositivo pubblico — ci va perché qualcuno lo apre, mai di nascosto.

Esiste già il «Tocco d'aiuto» per Bea (Comando rapido «Aiuto Ale» sul tasto Azione, segreto `BEA_SOS_CHIAVE`), da completare con lei quando avrà il suo telefono.

---

## 6. FRIDAY (track collegato ma separato)

«JARVIS al femminile» per Beatrice: app separata, parte delle funzioni di JARVIS, **memoria sua**, cervello dentro il progetto Supabase «Gestionale Bea Pilates», codice dentro il repository `jarvis`. Dettagli e stato nella memoria del progetto (area `friday`). Al 27 nov: carattere di FRIDAY da forgiare con gli audio di Bea (15 domande già date), poi cervello nuovo, passo passo; in stand-by, senza fretta. In Mark 14 FRIDAY entra come gemella multipiattaforma e per l'SOS di cui sopra.

---

## 7. Regole di lavoro (sempre)

Valgono integralmente quelle di `CLAUDE.md`. Le più importanti:

1. **REGOLA FONDAMENTALE (risparmio):** ogni modifica si valuta anche in costo PRIMA di proporla; se una spesa o le chiamate si moltiplicano, comunicarlo subito; niente prove a pagamento senza il suo via.
2. **Un pezzo alla volta**; non cambiare le dinamiche che funzionano; **quello che funziona non si tocca** (il cervello prima di tutto); ogni idea prima si comunica e si prova insieme.
3. Prima di modificare il codice: spiegare e aspettare il suo sì (salvo «fallo / massima competenza»). Il design lo cambia solo lui.
4. Cervello e build si pubblicano solo col suo via. Mai dire «risolto» se non è verificato sul telefono. Zero errori **e** zero warning.
5. Tenere traccia delle build è compito di Claude (`docs/REGISTRO-BUILD.md`). Niente subagenti.
6. Mockup e app devono restare identici.

---

## 8. Primi passi proposti per Mark 14 (da confermare con lui)

Nessuno è ancora stato avviato. Da decidere con Alessandro **dove** immagina JARVIS «a bisogno» (casa sua: TV salotto + casse studio? una serata Discosizer? da altri, quando lo presenta?) e **in che ordine** costruire. Ipotesi di partenza, dalla più semplice:

1. **AirPlay** (voce/schermo di JARVIS su TV e casse) — il primo assaggio di multipiattaforma, poco codice.
2. **JARVIS da QR** in sola voce su un dispositivo qualsiasi (in vetrina se non è suo).
3. **SOS FRIDAY sull'Apple Watch** — la cosa che nell'esempio di Bea farebbe davvero la differenza.
4. Agenti interni (partendo dal «collega interno» del briefing, che in parte esiste già come funzione del briefing).

Ogni passo: prima nel mockup realistico, poi app + cervello in una sola build, un pezzo alla volta, misurando i costi prima.
