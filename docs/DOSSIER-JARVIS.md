# JARVIS · DOSSIER DELLA MARK XVI

> **Chi legge è Claude, in una chat nuova.** Questo è l'unico documento di passaggio: metodo, stato, architettura, comandi, errori già fatti, cose in sospeso.
> Scritto il 26 dic 2026 dalla chat «JARVIS Mark XIV» (30 nov – 26 dic), che ha fatto tutto fino alla 16.0 (1). Quello che c'è qui è stato controllato quel giorno sul codice,
> sul server o provando i comandi; dove non lo è, c'è scritto.
> Le regole di Alessandro stanno in `CLAUDE.md` (sempre valide, vincono su questo file). La storia di ogni build e di ogni cervello sta in `docs/REGISTRO-BUILD.md`.

**Indice:** 1 Come si parte · 2 A che punto siamo · 3 Come si lavora con lui · 4 Cos'è JARVIS e com'è fatto · 5 Il codice dell'app · 6 L'interfaccia MARK XVI ·
7 Come si fa (app, server, cervello, mockup, analisi) · 8 Gli strumenti di controllo · 9 Errori già fatti · 10 Decisioni prese, da non riaprire · 11 In sospeso ·
12 Altre chat e rami · 13 Link · 14 Dove sta il resto

---

## 1. Come si parte (cinque minuti, 0 $)

1. **Agganciare il repository** `Matteocosta1/jarvis` con permesso di scrittura (strumento `add_repo`, accesso `push`) e clonare il ramo di Xcode. `main` è fermo al 21 novembre: non si usa.
   ```bash
   git clone -q --filter=blob:none -b claude/build-23 https://github.com/Matteocosta1/jarvis /home/claude/jarvis
   ```
   Poi `register_repo_root` sulla cartella: carica `CLAUDE.md` e le skill (`.claude/skills`).
2. **Leggere per intero** `CLAUDE.md` e questo dossier. Del registro (1,1 MB) solo le ultime voci: `tail -n 60 docs/REGISTRO-BUILD.md`; per il resto si cerca con `grep`.
3. **Preparare i controlli e provarli** (40 secondi più uno o due minuti):
   ```bash
   bash tools/controlli/prepara.sh      # il compilatore Swift per Linux, una volta sola per chat
   bash tools/controlli/tutto.sh        # deve finire con TUTTO VERDE
   ```
4. **Controllare che lo stato sia ancora quello della sezione 2** (qualcun altro può averci lavorato): `git ls-remote origin refs/heads/claude/build-23`, l'elenco delle funzioni di
   Supabase (`list_edge_functions`, progetto `axalouhijcsizqgnneco`) e la query «è arrivata la build?» della sezione 7.6.
5. **La prima risposta ad Alessandro:** poche righe. A che punto siamo, se le prove sono verdi, cosa è cambiato rispetto al dossier, cosa aspetta una sua decisione. Poi ci si ferma.
   Niente modifiche, niente proposte di lavoro non chieste.

**La prima notte di una chat nuova è il momento più pericoloso.** Il 30 novembre una chat appena aperta ha pubblicato tre cervelli e una build in poche ore senza vederne funzionare uno
sul telefono; lui: «la chat nuova mi ha creato solo problemi», e si è tornati indietro. All'inizio si osserva, si risponde e si fa solo quello che chiede.

## 2. A che punto siamo (2 gennaio 2027, ore 20:45)

| Cosa | Adesso | Come si ricontrolla |
|---|---|---|
| App | **16.0 (2), MARK XVI**, codice nel commit `58c64f1b`: l'avvio identico ma senza scatti, lo sfondo quasi fermo, il rullo che è un menu, SISTEMI in vetro olografico (registro 2 gen 03:44). Sotto c'è la 16.0 (1) intera (`571e1731`): chiamate e tocco, swipe e due tab, la scritta NOMI, CIELO negli Occhi, EDITH, il laboratorio del Workshop (7.8), i conflitti fra voce, dito e sezioni. Controllo di GitHub verde alle 20:37 (giro 53345104084, 21 minuti, 0 errori, 0 avvisi del codice) | `git log`, `tools/controlli/segui.py` |
| **CIELO negli Occhi** | **nell'app** dal 29 dic, uguale al mockup «JARVIS Avvio»; provato col robot anche sul suo iOS 18.6. Nella notte del 30 il pannello è diventato un foglio solo (chiuso e riaperto di corsa a volte restava vuoto). Aspetta le prove sul suo telefono (sezione 11, A, punto 8) | `tools/cielo/LEGGIMI.md`, registro 29 dic 06:07 e 18:49 |
| Sul suo telefono | la **16.0 (1)**, dal 2 gennaio, 01:50 (100 misure dei fotogrammi fino alle 03:39, gettone per le chiamate arrivato). La 16.0 (2) è pronta da caricare: appena arriva si leggono i fotogrammi e si confrontano le due | query 7.6 |
| Ramo di Xcode | `claude/build-23` (lui fa solo Integrate › Pull) | `git ls-remote` |
| Cervello `jarvis` | versione 347, `index.ts` sha256 `0f017656…`, uguale al repository; in linea dal 31 dic, 19:25 (i minuti veri in Costi). Prima: 346, `53166a469ecc…`, nel commit `9cfa1a03` | sha del file; `source_sha256` `ea760fa8…` |
| Cervello di riferimento | versione 333 del 10 dic (copia in `supabase/riferimento/cervello-migliore-10dic-v333`, comando di ritorno in testa al registro) | registro, righe 61–69 |
| Credito API | **tornato il 31 dic alle 19:25** (non il 30 alle 14). Si rinnova il 30 di ogni mese, quello che avanza scade | il giro «riscaldo»; il saldo vero nella Console › Fatturazione |
| Memoria di JARVIS | 432 fatti, 127 nel nucleo | query 7.6 |

**Le funzioni in linea**, con l'impronta che dà `list_edge_functions` (se è uguale, nessuno le ha toccate):

| Funzione | Versione | Impronta | A cosa serve |
|---|---|---|---|
| `jarvis` | 347 | source `ea760fa8` | il cervello: conversazione, strumenti, voce, schede |
| `jarvis-app` | 45 | source `cf4c6eed` | Workshop col laboratorio (7.8), Obiettivi (`obi_*`), chiamate (`ch_*`), automazioni. In linea dal 31 dic, 20:41; le versioni di prima e come tornarci nel registro, 30 dic 07:50 |
| `jarvis-briefing` | 64 | sha del file `618f8b85` | briefing, maggiordomo, notte, diario, novità, promesse, radar, isola |
| `jarvis-bea-sos` | 34 | source `238e1526` | il «Tocco d'aiuto» |
| `jarvis-deploy` | 40 | source `bd74ac17` | pubblica le altre funzioni da GitHub |
| `jarvis-systems` | 21 | ezbr `2a067cdd` | controllo dei sistemi ogni ora, riepilogo alle 21 (nessun modello) |
| `jarvis-ascolto` | 49 | ezbr `70fc86ef` | trascrive l'audio dell'orologio (il Mac passa dal cervello, azione `trascrivi`) |
| `jarvis-allarme` | 47 | ezbr `df4f5ad7` | battito alto dal polso: messaggio e telefonata al contatto d'emergenza |
| `jarvis-file` | 8 | ezbr `ed1d077f` | legge PDF, Word, Excel, ZIP e crea PDF e ZIP nell'Archivio |
| `jarvis-filo` | 11 | ezbr `ace15a77` | passa la conversazione fra iPhone e Mac |
| `jarvis-fotogrammi` | 10 | ezbr `73d90a96` | riceve le misure dei fotogrammi, dal 29 dic anche quelle del cielo (`cielo-…`) |
| `jarvis-cielo` | 1 | source `03d3aa54` | dal 29 dic: la sera degli eventi celesti li calcola (gli stessi di PROSSIMI, solo quelli che da dove si trova si vedono), guarda le nuvole di Apple Meteo e fa mandare un avviso a `jarvis-briefing`. Uno solo a sera, nessun modello |
| `social`, `social-token`, `social-facebook` | 18, 16, 11 | `6c9e23f7`, `ce1d079e`, `6e9ad045` | la sezione Social (Instagram) |
| `studio-inventa`, `browser-video`, `travel-voli` | 19, 14, 14 | `c926eae3`, `6850b80d`, `2e13c220` | CREA dello Studio, video del Browser, voli di Travel |

**Un cervello si riconosce dall'impronta, non dal numero:** ogni segreto aggiunto su Supabase alza di uno la versione di tutte le funzioni senza cambiarle.

**Il numero della build.** La 16.0 (1) è sul telefono: ogni consegna nuova sale di uno, sempre dopo averglielo detto.

**Cosa aspettiamo da lui:** che la installi, le prove della sezione 11, il sì alla riga in `jarvis-fotogrammi` (11, B bis, 5).

## 3. Come si lavora con lui

- Alessandro («King Rusto») decide da solo su JARVIS. Si chiama **«Sir»** e gli si dà del **Lei**, in italiano corretto. Lui dice «J», «Jarvis», «fratello»: è affetto, il Lei resta.
- **Confronto da pari.** Niente «ha ragione» di riflesso: se non si è d'accordo si dice e si spiega; se si è sbagliato si dice una volta, asciutto, e si risolve. Niente scuse a valanga.
- **Si parla quando si è sicuri.** Separare sempre *verificato* e *non verificato*. Mai «funziona» o «risolto» per una cosa provata solo qui: i 120 Hz, i suoni, le dita e la voce vera si vedono solo sul suo telefono.
- **Prima di toccare il codice** si spiega in parole semplici e si aspetta il sì. Se dice «fallo», «producilo», «massima competenza», si fa fino in fondo senza rifargli la domanda.
- **Si fa quello che chiede, niente di più.** Un'idea buona si propone, non si applica. Una proposta ritirata dieci minuti dopo lo irrita: si pesa prima (quante volte succede, quanto rischia, quanto costa).
- **Una cosa che non si può fare** (un limite di Apple) si dice subito, con le strade possibili.
- **A ogni consegna** l'elenco di *tutte* le cose chieste, una per riga, con lo stato: fatta, non fatta e perché, da verificare sul telefono, non capita.
- **Le istruzioni per lui** (Xcode, App Store Connect, console): un passo alla volta, col link diretto. Mai l'elenco lungo.
- **Risposte corte**, con esempi pratici. Niente racconto dei passi, niente gergo: «il controllo di GitHub», non «la CI».
- **Prima di spendere si chiede.** Le pubblicazioni gratis si fanno col suo via, quelle a pagamento con la stima in dollari davanti.
- Il repository è **privato** (dal 28 dic; prima era pubblico, e può essere riaperto per un giro lungo): mai scriverci segreti, dialoghi, ricordi o cose personali sue o di altri. In chat le chiavi non si mostrano mai.
- Gli argomenti di sicurezza informatica stanno in un'altra chat (regola sua): qui no.
- Niente agenti e sottoagenti: i controlli li fa Claude da sé.

**Come suona una buona risposta** (numeri inventati). Lui: «è sul telefono, analizza i fotogrammi».
Sì: «Ho letto 214 movimenti, Sir. Icone e cerchi vanno a 120 Hz, con lo 0,4 % di fotogrammi persi. L'unico punto debole è la ruota: 6 %, sempre nel primo secondo dopo l'apertura. Il Mac non è ancora arrivato. Se vuole guardo la ruota.»
No: «Ho eseguito una query sulla tabella raggruppando per movimento…» (il racconto dei passi), «Tutto perfetto!» (senza numeri), oppure cinque proposte di ottimizzazione che non ha chiesto.

## 4. Cos'è JARVIS e com'è fatto

Un assistente vocale personale alla Tony Stark: un'app vera su **iPhone 15 Pro** (resta su iOS 18), **Apple Watch SE 2** e **Mac** (la stessa app dell'iPhone, da TestFlight).
Il cervello è **uno solo**, su Supabase, e i dispositivi condividono conversazione, memoria e stato.

```
 iPhone / Mac ──┐   POST con x-jarvis-token, risposta a righe JSON in arrivo
 Apple Watch ───┼──► jarvis (cervello) ──► Anthropic · ElevenLabs (voce) · Gemini (memoria per significato)
                │        │                 posta iCloud · Discogs · Serper · GitHub · Instagram · Apple Meteo
                │        ▼
                │     Postgres (tabelle jarvis_*) ◄── pg_cron, 18 giri ──► jarvis-briefing · jarvis-app · jarvis-systems
                └──► jarvis-app · jarvis-ascolto · jarvis-filo · jarvis-fotogrammi · social · studio-inventa · travel-voli · browser-video
 notifiche e telefonate: APNs (notifiche normali e spinte VoIP) da jarvis-briefing, jarvis-app, jarvis-bea-sos
```

- **Progetto Supabase:** «Discosizer Serate», `axalouhijcsizqgnneco`. Dentro ci sono anche le tabelle e le funzioni dell'app delle serate (`serate`, `ingressi`, `sumup_*`, `discosizer-social`,
  `sumup-sync`, `pdf-serata`, `invia-notifica`, `watch-api`, `avviso-admin`, `backup-*`): **non sono di JARVIS, non si toccano**.
- **Il cervello** è un file solo, `supabase/functions/jarvis/index.ts` (8.601 righe, 820 KB). Lui vuole che resti un file unico. In testa c'è il protocollo coi dispositivi.
- **I modelli** (variabili `MODELLO`, `MODELLO_RISERVA`, `MODELLO_RAPIDO`; la scelta è in `scegliModello`): **Sonnet 5.5 fa quasi tutto**, comandi secchi, foto e orologio compresi. Opus 5.5 solo quando lui chiede
  davvero di ragionare, analizzare, scrivere un testo vero o fare conti. Haiku 5.5 i lavori di servizio: briefing, posta, maggiordomo, etichette degli Occhi. Negli ultimi 14 giorni: Sonnet 651 turni, Haiku 31, Opus 3;
  la prima parola di Sonnet arriva in 0,95 s di mediana. Le istruzioni stanno in cache un'ora e un giro ogni 5 minuti le tiene calde quando serve.
- **La voce:** ElevenLabs v4 Turbo, la voce creata da lui, coi toni. L'ascolto è di Apple sull'iPhone, di ElevenLabs Scribe su Mac e orologio.
- **La memoria:** `jarvis_memoria` (i fatti; le categorie profilo, persone, casa, lessico sono il **nucleo**, sempre in testa), `jarvis_ricordi` (oggetti, posti, promesse), `jarvis_episodi` (i riassunti
  delle conversazioni), `jarvis_giornata` (le battute, cancellate dopo 3 giorni quando sono già un ricordo), `jarvis_riservate` (quelle del Confidente, tenute a parte), `jarvis_diario`, `jarvis_note`.
  La ricerca per significato usa Gemini, di riserva il motore di Supabase.
- **Le altre tabelle che servono:** `jarvis_consumi` (ogni chiamata a un modello o alla voce: token, tempi, esito), `jarvis_azioni` (strumenti usati e com'è andata), `jarvis_fotogrammi`, `jarvis_app*`
  (Workshop), `jarvis_obiettivi`, `jarvis_chiamate*`, `jarvis_voip`, `jarvis_systems`, `jarvis_sviluppo` (le spese di sviluppo che legge Costi › SVILUPPO), `jarvis_cache`, `jarvis_deploy_codici`.
- **I giri programmati** (pg_cron: 26, di cui 18 di JARVIS): ogni minuto promesse e `jarvis-app-auto` (automazioni, obiettivi, chiamate); ogni 2 attese e build finite; ogni 5 riscaldo; ogni 10 radar, episodi, Social ed eventi del cielo;
  ogni 15 Instagram; ogni ora i sistemi. Ora di Roma: costruzioni del Workshop alle 3, memoria della notte alle 4, novità alle 5, briefing alle 9 (segreto `BRIEFING_ORA`), maggiordomo alle 10, 15 e 19, diario alle 23:30.
  In pg_cron gli orari sono in **UTC** e doppi, per l'ora legale: è la funzione a scartare quello sbagliato.
- **I segreti** stanno solo su Supabase. I nomi si leggono nel codice (`Deno.env.get`). `GEMINI_API_KEY_CLONE` è del clone: JARVIS non la usa mai.
- **La parola d'ordine** (`x-jarvis-token`) sta nel Portachiavi del telefono, messa da Impostazioni › Accesso. Dal database le funzioni si chiamano con `public.intestazioni_interne()`: **mai mostrarne il contenuto**.

## 5. Il codice dell'app

109.000 righe di Swift in 200 file: `Untitled Project/` (iPhone e Mac, 163), `JarvisOrologio Watch App/` (28), `JarvisIsola/` (Dynamic Island), `JarvisComplicazione/`, `JarvisVoce/` (notifiche con la voce)
e **tre file fuori dalle cartelle**: `BrowserPrivato.swift`, `ReattoreHUD.swift`, `SchedeSistemi.swift` (un controllo fatto cartella per cartella li salta: è già successo).
Impostazioni che contano: Swift 5, `MainActor` di base, **MEMBER_IMPORT_VISIBILITY** (ogni file importa quello che usa, `Combine` compreso), iOS 17.6, watchOS 10.6. Sull'orologio `Int` è a **32 bit**.
33 file Swift dell'iPhone (più 14 fra suoni e modelli) sono compilati anche per l'orologio (elenco `membershipExceptions` nel `project.pbxproj`): se si toccano, valgono le regole di tutti e due.

| Tema | File |
|---|---|
| La schermata di JARVIS | `ContentView 2.swift` (elenco delle icone, icone in alto, chat, avvio) · `StratoSezioni` (il contenitore delle sezioni) · `NavigaSezioni` (PILA, bordi, AGGANCIO) · `PaginaPiena` |
| MARK XVI, il palco | `PalcoIcone` (la regia: un orologio, un riconoscitore delle dita) · `FisicaCerchi` (tutto il conto, senza schermo) · `DisegnoPalco`, `IconeVive`, `PartiVive` (solo disegno) · `RuotaCorona` · `RulloNomi` (il disegno del rullo) · `RulloMano` (il rullo che si prende e si gira: `MotoreRullo`, conti senza schermo) · `TabDaParte` · `LenteDock` · `MenuSistemi` (SISTEMI in vetro) |
| Il reattore e lo sfondo | `ScenaReattore` (i conti, senza schermo) · `LuceReattore` (Metal, su un filo e un orologio suoi: gira anche se lo schermo è fermo) · `ReattoreHUD.swift` (chi lo mette al suo posto) · `SfondoVivo` (i quadratini, strati di iOS, niente lavoro per fotogramma) |
| Il dialogo | `Jarvis 2.swift` (il cuore, 5.900 righe) · `DialogoVivo` (fine frase, rumore, intonazione) · `Orecchio` (interruzione) · `Richiamo` («Jarvis…» in attesa) · `AscoltoCloud` (Mac) · `VoceImpronta` · `Suoni` · `Aptica` |
| I comandi a voce fatti dall'app | `ComandiVocali` · `Regia` (apre e muove le sezioni, anche su richiesta del cervello) · `ComandoPalco` · `ComandoChiamata` · `Insieme` · `Filo` · `Piano` · `ManiJarvis` · `Storpiature` |
| Le due tab | alta (3V): `FiloWidget`, `FiloMedia` · bassa (PAGINE): `TabPagine` · trascinare fra le due: `TrascinaTab` · bordi e misura dei fotogrammi: `GestoFasce` |
| L'avvio | `AvvioOlografico` (`PassiAvvio`: lo stato dell'avvio, lo guarda solo chi lo mostra; gli ologrammi in alto e la scritta sotto il titolo, `ScrittaAvvio`) · `PassiScritta` (i suoi tempi, gli stessi dell'orologio) · `ChatAnimata` · tracce `avvio.m4a` e `avvioorologio.m4a` |
| Le telefonate | `ChiamataJarvis` (PushKit e CallKit) · `ComandoChiamata` |
| Workshop e Obiettivi | `SezioneApp`, `AppAperta`, `PonteApp`, `ModelloApp`, `OlogrammiApp` · `SezioneObiettivi`, `ModelloObiettivi`, `OlogrammiObiettivi` |
| Gli ologrammi | `ProveOlo` (il motore: `Tav`, `OP`, `ProveOloVista`) · `Prove<Sezione>` · `ProveTavolaA/B/C` · `OlogrammiSezioni`, `OlogrammiNuovi` · `Organismo` |
| La fotocamera | `Occhi`, `OcchiStark`, `OcchiAereo`, `FotoOcchi` · `RaggiX` (X-RAY) · cartella `Cielo/` (CIELO: conti, scena, scheda grafica, pannello, voce; `tools/cielo/LEGGIMI.md`) · `Profiler` · `Sentinella` · `SchedaScanner` · `Allenatore` (Trainer) · `Lidar*` |
| Studio e Social | una pagina web sola, `Studio3D/markx.html`, generata dal mockup con `tools/studio_app.py`; il ponte è `StudioWeb.swift` |
| Le altre sezioni | `SchedeSignore`, `SchedeDaily`, `SchedeSensi` (schede e cornice comune) · `Satellite*` · `Travel*` · `MusicaJarvis` · `Wiretap` · `Interprete` · `Confidente` · `Bea` · `Vitals` · `Ricordi` · `Traccia` · `Edith` |
| L'orologio | `JarvisOrologio 2.swift` (il dialogo) · `VistaOrologio 2.swift` · `RuotaPolso` · `SchedeOrologio` · `RegiaPolso` · `PonteOrologio 2.swift` (il ponte con l'iPhone) |

**Aggiungere una sezione** vuol dire metterla in tutti questi posti, col nome identico (lo controlla `prova_nomi.py`, che ferma il controllo se ne manca uno): `SchedaApp` o `Sezione` · `Regia.destinazioni` ·
`.regia("Nome")` e `.schedaTab("Nome")` nella sua vista · `ComandiVocali.nomeSezione` · `Abitudini.detta` · `Pagine.carteAvvio` e `iconeAvvio` (oggi 38 carte) · la miniatura `Miniature/Miniatura-nome` ·
l'icona (corona o Dock) e il suo colpo nella musica d'avvio (come si aggiunge al campione, senza rifare la traccia: registro, «il 25° clic» e «il 26° clic») · i tre ologrammi · l'orologio · il mockup.

## 6. L'interfaccia MARK XVI

Il mockup di riferimento della grafica è **«JARVIS Prove»** (versione `1798000204-511e`); la scritta dell'avvio, **CIELO**, il Workshop, **lo sfondo quasi fermo, il rullo da girare e SISTEMI in vetro** sono in **«JARVIS Avvio»** (2 gen, versione `1798873039-d2e5`: la copia di «JARVIS Prove» con le righe CIELO, ORA e SCRITTA; NOMI è quella scelta e già accesa). È quello che lui ha aperto accanto alla chat. «JARVIS Mark XVI» (`1797955709-29d8`) è il mockup intero con le sezioni vere, ma ha ancora l'avvio vecchio con le scie.
Per sua scelta «JARVIS Prove» e «JARVIS Mark XVI» **restano fermi**.

| Parola | Cosa vuol dire |
|---|---|
| **SCALA** | reattore solo › icone › cinque cerchi › un cerchio aperto. Un pizzico è uno scalino; il tasto VISTA (sotto il reattore a destra) fa il successivo. Non scende mai da sola |
| **cinque cerchi** | BIOMETRICS, OPERATIONS, PERCEPTION, ENGINEERING, INTELLIGENCE: le 27 icone della corona per gruppo |
| **ruota, click wheel, GHIERA 3** | il dito sull'anello gira la corona; la scelta nasce in ologramma nel reattore; al centro del cerchio aperto l'icona si anima (icone vive) |
| **icone in alto, Dock** | Workshop, Obiettivi, Social, Musica, Studio, Sistemi, Cestino, Impostazioni. Ingrandite mostrano il **rullo** dei nomi (INTRECCIO), che dal 2 gen è un menu: si prende e si gira col dito, e il tocco su un nome apre la sezione. Le icone ingrandite restano toccabili |
| **3V, tab alta, FILO** | il visualizzatore veloce in alto a destra: mostra quello che JARVIS dice o trova senza aprire le sezioni |
| **PAGINE, tab bassa** | le sezioni aperte come carte. **PILA**: le stesse a tutto schermo, con lo swipe su lento |
| **AGGANCIO** | la sezione lanciata nel reattore: resta viva dietro |
| **PROTOCOLLI** | la tendina LAVORO · RIENTRO · NOTTE, solo luci. Le **modalità** (vetrina, missione, ufficio, pista, focus, lezione, confronto, relax) sono un'altra cosa: stanno nel cervello |
| **TUFFO 2, IBRIDI, LUCE, MISTO, FINE** | i nomi scelti da lui: come entrano ed escono le icone, i segni dei cerchi, il centro del cerchio aperto, la tinta unica (72, 226, 232), lo sfondo |
| **J200, M200** | il cervello di JARVIS e la sua copia per il lavoro (Messina) |

Regole fisse, oltre a quelle di `CLAUDE.md`:
- **Le tab e i cerchi:** un cerchio aperto disturba solo la tab che toccherebbe davvero. PERCEPTION fa sparire la alta (poi riappare dov'era); BIOMETRICS e INTELLIGENCE stringono la bassa. **Con la ruota in mano spariscono tutte e due e tornano insieme** (28 dic, scelta sua: la bassa non diventa più piccola lì). Rullo aperto: la alta scende di 35 punti.
  Chi arriva dopo vince: una tab richiamata da lui con la ruota ancora accesa si vede subito e la ruota torna a posto. I 10 secondi di una tab ripartono quando riappare.
- **I suoni** delle icone, dei cerchi e delle sezioni li ha scelti lui; al ritorno è lo stesso suono al contrario. Volumi, istanti e file non si toccano. Le vibrazioni passano tutte da `Aptica`.
- **L'avvio è identico, sempre** (2 gen, 04:50: «deve essere uguale ad oggi l avvio», «microfono compreso», «deve solo essere tutto piu fluido»): tempi, sequenza, disegni, suoni e microfono non si toccano. Si toglie solo il lavoro che fa perdere fotogrammi.
- **Lo sfondo a quadratini** scende di 0,76 punti al secondo (un quadro in 50 secondi): «deve sembrare quasi statico». Uguale al polso e nel mockup.
- **Il tasto della vista** sta sulla riga di «IN ATTESA», a destra (2 gen, 05:00); coi cerchi scende dove stava.
- **120 Hz:** animazioni su `CADisplayLink` a 80–120, figure preparate una volta e poi spostate, niente lavoro sul filo dello schermo mentre qualcosa si muove, la schermata di JARVIS che non si ridisegna per colpa delle icone.
- **Tasti vuoti** (bordo e scritta), mai pieni. Tutto in ciano, mai il blu di iOS. Titoli di una parola. Niente frasi di spiegazione sotto i numeri.
- **Negli esempi** dei mockup mai Discosizer, serate o musica: la sua vita è altro.
- **Al polso** niente cerchi (l'orologio non sente due dita): colore, reattore e sfondo sì. All'avvio 26 icone coi loro colpi nella traccia.
- **Il dito** (26 dic, provato sull'iPhone simulato): fino a 10 punti è ancora un tocco, oltre è un gesto. Un tasto col solo bordo, o una riga con un vuoto in mezzo, vuole `.contentShape(Rectangle())` **dentro** l'etichetta: se no risponde solo la scritta.
  Un tasto piccolo prende `.areaDito(…)`: l'area cresce, il disegno e gli spazi no. Uno swipe si misura con `partito` e `spostamento` (`GestoFasce.swift`), mai con `translation`: su iOS 27 riparte da zero quando lo swipe è riconosciuto.
  Niente viste trasparenti sopra le sezioni per sentire uno swipe: il riconoscitore sta sulla finestra e chiede al momento se può (una vista che se ne va con l'animazione resta viva fino alla fine).

**Differenze note fra mockup e app** (volute, il mockup è fermo): Travel e Bea col Lei nell'app; la frase dell'obiettivo in PAUSA; i singolari («1 cosa»); Obiettivi trentottesima carta dell'avvio;
nel mockup un pizzico largo attorno a un cerchio aperto prende il vicino.

## 7. Come si fa

### 7.1 Una modifica all'app
1. Dire cosa si cambia e aspettare il sì. Lavorare su un ramo a parte (`git checkout -b lavoro-…`), mai direttamente su quello di Xcode.
2. Leggere tutta la catena che usa quel pezzo prima di cambiare un numero. Stessa modifica su iPhone, orologio e mockup, o si scrive perché no.
3. `bash tools/controlli/tutto.sh`. Una frase a voce nuova si aggiunge a `.github/prove/ProvaVoce.swift`; un gesto nuovo a `ProvaPalco.swift` o al banco dei gesti. I punti nuovi del giro si leggono uno per uno.
4. Rileggere a mano ogni file toccato con la **LISTA FISSA** di `CLAUDE.md`. Per la concorrenza e le prestazioni ci sono le skill: segnalano, non decidono.
5. Voce nel registro, `tutto.sh` tutto verde, poi il lavoro va sul ramo di Xcode (in avanti veloce) col suo unico controllo di GitHub (7.2). Finché non è verde lui non fa Pull: se è rosso glielo si dice subito e si corregge.
6. Consegna: l'elenco delle cose chieste con lo stato, cosa provare sul telefono, e «può fare Pull».

### 7.2 Il controllo di GitHub
Parte **solo** se il messaggio dell'ultimo commit contiene `[compila]`; dura circa 17 minuti, **circa 1 $ dei 12 inclusi al mese** (il repository è privato dal 28 dic). Rifà le prove e compila con Xcode 27 in Release: è l'unica prova vera che l'app si compila.
**Dal 28 dic si lancia una volta sola e direttamente sul ramo di Xcode** (scelto da lui): JARVIS guarda solo quel ramo e gli dice da sé «verde: può fare Archive», «rosso» o «non è partito». Lo stesso commit spinto anche su un altro ramo fa partire un secondo controllo, che si paga: gli altri rami si allineano dopo, con un commit `[skip ci]` in testa.
```bash
git push origin HEAD:refs/heads/claude/build-23                    # il ramo di Xcode, col [compila] nel messaggio e «16.0 (1) · …» in testa
nohup python3 -u tools/controlli/segui.py > /tmp/segui.log 2>&1 &  # VERDE · ROSSO con file e righe · SENZA MAC
```
- Uno solo per build, a lavoro finito (`tutto.sh` tutto verde) e col suo via. **Mai un push sullo stesso ramo mentre gira**: lo annulla. I commit di soli documenti portano `[skip ci]`.
- «SENZA MAC»: GitHub non aveva un Mac libero, il giro muore dopo un quarto d'ora e finisce «failure». Non è un errore e non costa: si rilancia (`--rilancia`, un commit vuoto). Dal 28 dic anche JARVIS lo distingue dal rosso, e distingue i minuti inclusi finiti
  (GitHub chiude il lavoro in due secondi): `maiPartito` in `jarvis-briefing`, provato sui 35 rossi veri da novembre (14 erano così).
- **I minuti** si contano dai lavori: ogni lavoro che ha avuto una macchina, arrotondato al minuto (dicembre: 3.285 così, 3.287 nel conto di GitHub). I 12 $ valgono per tutti i repository privati dell'account insieme. Quando il repository di JARVIS diventa pubblico o privato lo segna da sé `jarvis-briefing` (`jarvis_cache`, chiave `github_visibilita`).
- Per sapere dov'è un ramo adesso: `git ls-remote origin refs/heads/claude/build-23` (i riferimenti locali possono essere vecchi).

### 7.3 Pubblicare una funzione di Supabase (gratis, tranne il cervello con la prova generale)
Il file deve già essere su GitHub. `ref` è il commit, `sha` lo `sha256sum` del file: se non combaciano non pubblica.
```sql
with c as (insert into jarvis_deploy_codici (codice, scade)
  values (encode(sha256((gen_random_uuid()::text || gen_random_uuid()::text || clock_timestamp()::text)::bytea), 'hex'), now() + interval '5 minutes') returning codice)
select net.http_get(url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-deploy?funzione=NOME&da=github&ref=COMMIT&sha=SHA256&codice=' || c.codice,
  timeout_milliseconds := 120000) from c;
-- dopo qualche secondo (il cervello: fino a tre minuti)
select status_code, content from net._http_response where id = NUMERO;
```
Prima: scaricare la funzione in linea (`get_edge_function`) e verificare che sia uguale a quella del repository, altrimenti si cancella il lavoro di qualcuno. Dopo: rileggerla, provarla dal vivo, scrivere nel registro
come si torna indietro. La copia di prova (`NOME-prova`) la crea e la toglie lui. Altri parametri: `verifica=1` (calcola solo l'impronta del file su GitHub), `salta_prova=1`.

**Provare una funzione dal vivo, gratis:**
```sql
select net.http_post(url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-app', headers := public.intestazioni_interne(),
  body := jsonb_build_object('azione', 'elenco'), timeout_milliseconds := 30000);
```
Prima di mandare un'azione si legge nel codice cosa scrive: `elenco`, `obi_elenco`, `ch_voci` leggono e basta.

### 7.4 Il cervello
Solo col suo via, un pezzo alla volta, con le regole «COME SI MODIFICA IL CERVELLO» di `CLAUDE.md` (una entra, una esce; dire cosa fare; la storia nel registro). In più:
- **il costo prima**: la prova generale fa domande vere (1,22 $ misurati il 30 nov, prima dei risparmi del 5 dic); con `salta_prova=1` la pubblicazione costa 0, ma il primo turno riscrive la cache delle istruzioni;
- **il punto di ritorno prima**: versione, impronta e comando nel registro;
- **dopo**: le frasi esatte da dire a JARVIS, per ognuna cosa è giusto e cosa è sbagliato; lui prova e scrive «analizza il test»;
- **dirgli che il clone va riallineato** e scrivere nel registro quanti fatti ha il nucleo.

### 7.5 Il mockup
La sorgente è l'artifact stesso: `index.html` è un file solo, leggibile, circa 7 MB. `list_files`, poi `read_file` con `paths: ["index.html"]` (da solo) lo scarica; servono anche `xray/*.txt` e `v1216/*` per provarlo.
Si aggiorna con `publish_files`, `slug` e `base_version` dell'ultima versione letta. A lui si dice «aggiornato», mai «pubblicato».
Il registro cita cartelle come `prove-sorgenti/` e `/home/claude/mk16f`: stavano nel disco della chat di prima. I pezzi dei cerchi e delle icone sono dentro `index.html` di «JARVIS Prove»; i suoni originali li ha lui.
La prova automatica è `python3 tools/prova_mockup.py <index.html>` (qui dura 8–9 minuti). Su «JARVIS Mark XVI» oggi ne passano **170 su 184**: è il punto di partenza. 12 delle 14 rosse sono lo stesso difetto del
mockup (un cerchio disegnato col raggio negativo mentre le icone nascono con le scie, che nell'app non ci sono); le altre due sono «RADAR · ERRORE» e «tolti tutti i progetti».
Su «JARVIS Avvio» ne passano **296 su 296** (2 gen; 79 sono il capitolo `laboratorio`, che si lancia anche da solo): vuole accanto anche `xray/*.txt`, `cielo/cielo.js` e `workshop/*.js`, e va lanciata da sola (due insieme scadono). Se balla un tempo degli ologrammi dell'avvio si rifà da solo con `tools/cielo/prove/solo.py index.html avvio_olo`.
Su «JARVIS Prove» non arriva in fondo, la pagina è troppo pesante per sei browser insieme: lì si provano le cose toccate una per una.
La pagina di Studio e Social dell'app si rigenera dal mockup con `tools/studio_app.py`: le toppe che non si trovano fermano lo script, apposta.

### 7.6 Leggere i dati veri
```sql
-- è arrivata la build sul telefono? (gettone per le chiamate e prime misure)
select (select count(*) from jarvis_voip) as gettoni, (select string_agg(distinct build, ', ') from jarvis_fotogrammi where creato > now() - interval '7 days') as build_viste;
-- «analizza i fotogrammi»: persi per movimento (palco-icone, palco-cerchi, palco-cerchio, palco-ruota, palco-rullo, alta, bassa…; dalla 16.0 (2) l'app manda anche avvio-corona, avvio-chat, avvio-ologrammi e reattore, ma la funzione li butta finché non sono nel suo elenco: 11, B bis, 5)
select movimento, count(*) as misure, round(avg(hz)) as hz, round(100.0 * sum(persi) / nullif(sum(fotogrammi) + sum(persi), 0), 1) as persi_pct, max(buco_max_ms) as buco_ms
from jarvis_fotogrammi where build = '16.0 (2)' group by 1 order by persi_pct desc nulls last;
-- «analizza il test»: le battute delle ultime ore (il contenuto è personale: si legge, non si copia nel repository)
select to_char(creato at time zone 'Europe/Rome', 'HH24:MI:SS') as ora, dispositivo, signore, jarvis from jarvis_giornata where creato > now() - interval '3 hours' order by creato;
-- tempi e modelli dei turni; strumenti non riusciti
select servizio, modello, count(*), percentile_disc(0.5) within group (order by ms_prima_parola) as parola_ms from jarvis_consumi where creato > now() - interval '1 day' group by 1, 2 order by 3 desc;
select to_char(creato at time zone 'Europe/Rome', 'DD HH24:MI') as ora, dispositivo, strumento, esito from jarvis_azioni where errore and creato > now() - interval '3 days' order by creato desc;
-- i giri programmati che non sono riusciti
select j.jobname, count(*) filter (where d.status <> 'succeeded') as falliti, count(*) as giri from cron.job_run_details d join cron.job j using (jobid) where d.start_time > now() - interval '1 day' group by 1 having count(*) filter (where d.status <> 'succeeded') > 0;
-- i fatti del nucleo della memoria
select count(*) from jarvis_memoria where categoria in ('profilo', 'persone', 'casa', 'lessico');
```
Le colonne non hanno tutte lo stesso nome: `jarvis_consumi.creato`, `jarvis_app.creata`, `jarvis_chiamate.creata`, `jarvis_obiettivi` senza «stato». In dubbio, `information_schema.columns`.
Gli errori delle funzioni si leggono con `query_logs`. Le risposte di `net._http_response` durano circa sei ore.

### 7.7 Il registro
`docs/REGISTRO-BUILD.md`, voce nuova **in fondo**: data e ora, build o funzione, la sua frase, cosa è cambiato e perché, cosa non è stato toccato, prove, controllo di GitHub (commit, giro, esito), costo, cosa provare, come tornare indietro.
Le spese vere vanno anche in `jarvis_sviluppo` (`tipo`, `cosa`, `minuti`, `dollari`), così le vede in Costi › SVILUPPO: l'ultima riga è del 6 dicembre, quello che è venuto dopo non c'è.

### 7.8 Il laboratorio del Workshop (30 dic)
Com'è fatto e perché: registro, 30 dic 07:50. Per lavorarci:
- **Il server** è `jarvis-app`, da «LABORATORIO» in giù: `scriviScheda` (le prove dalla sua richiesta), `testoProve` (cosa ne sa chi scrive l'app), `apriCorsa` e `macchina` (la corsa su GitHub), `decidi` (passata, si corregge, ci si ferma), `chiudiCorsa`, `dilloFine` (telefonata o notifica), `isolaLavoro`, `giroLaboratorio` (ogni minuto: corse ferme, STANOTTE alle 7).
  Le storie intere, gratis: `node --no-warnings supabase/prove/prova-laboratorio.mjs "parola"`. Una regola nuova ha la sua storia.
- **La macchina** sta in `jarvis-programmi` (privato: `add_repo` con accesso `push`): `.jarvis/pagina.mjs`, `programma.py`, `prova.mjs`; il suo banco in `.jarvis/banco`. Una prova uguale per tutti si cambia solo con una pagina rotta apposta che la fa scattare e una giusta che passa.
- **L'interruttore:** `jarvis_cache` «workshop_prove» = `{"accese": true|false, "solo": "prova-"}`. Spento, si costruisce come prima; `solo` lo lascia acceso per i progetti di prova (nome «Prova …»), che poi si eliminano. **Acceso per tutti dal 1 gen, 03:56**, con la telefonata «lavoro finito» (`jarvis_chiamate_voci` «workshop»).
- **Provare dal vivo senza mandargli niente sul telefono:** prima `update jarvis_cache set valore = jsonb_build_object('quando', (extract(epoch from now() + interval '2 hours') * 1000)::bigint) where chiave = 'workshop_visto'` (per il server sta guardando), alla fine `'quando', 0`.
- **L'app e il server si capiscono?** `python3 tools/workshop/contratto/prova.py`. **I tipi e gli ologrammi senza Xcode:** `tools/workshop/LEGGIMI.md`. **Col dito, sull'iPhone virtuale:** ramo `claude/tocco-dopo`, `ProveWorkshop.swift`: le risposte vere del server coi loro tempi (`tools/tocco/workshop/racconta.mjs`), si lancia con `[tocco-cielo] 27: workshop workshop-isola workshop-corsa 18: …`.

## 8. Gli strumenti di controllo

Xcode qui non c'è. `tools/controlli/` fa girare il **codice vero** su Linux, gratis. Quello che costruisce sta in `banco-jarvis`, accanto al repository.

| Comando | Cosa prova |
|---|---|
| `tutto.sh` | tutte le prove qui sotto, una riga l'una (un minuto) |
| `.github/prove/` | dialogo, 1.139 prove a voce (sei a tappeto con le frasi delle chiamate, 238 sul cielo), nomi delle sezioni (346 controlli), 151 prove del palco, 111 frasi del palco: le stesse che rifà GitHub |
| `gesti/prova.sh` | dita finte sul palco vero, sulle fasce delle tab, sulle tab che cambiano misura, sui bordi delle sezioni, sugli swipe di iOS e sul rullo che si gira: 14.721 prove (gli swipe come li conta iOS 18 e come li conta iOS 27, col dito svelto e col dito calmo) e 120.000 passi a caso |
| `server/prova_server.py` | i tipi delle 17 funzioni; `noti.txt` sono gli avvisi già visti |
| `supabase/prove/*` | le funzioni vere del server con dati finti (`prova-chiamate.ts`: le chiamate su un orologio fermo, 46 casi) |
| `chiamate/prova.sh` | 63 dialoghi interi sulle chiamate (`dialoghi.txt`): l'app vera che parla col server vero. Una frase che non va si aggiunge lì prima di correggere |
| `incroci/prova.py` | **ogni frase con ogni sezione davanti**: la strada vera di un comando a voce (`eseguiComandoLocale` e quelli che chiama), 5.182 combinazioni, comprese quelle dette dentro le sezioni col microfono. Le frasi che devono avere un padrone stanno in `attese.txt`. `prova.py "frase"` dice chi la prende da ogni sezione. Una frase nuova a voce si prova qui prima |
| `lampo/prova.py` | **aperte e chiuse al volo**: le funzioni vere di Sentinella, Interprete, Trainer, Shazam, Musica, Wiretap e DETTA con fotocamera, microfono e voce finti, fermate in ogni momento; e `seCambia` con uno SwiftUI che salta le azioni (1.556 prove, un minuto) |
| `studio/prova_studio.py` | la pagina vera dello Studio in un browser, coi casi d'errore |
| `scritta/ProvaScritta.swift` | i passi della scritta dell'avvio (`PassiScritta.swift`, uguali su iPhone, orologio e mockup): lettere in ordine, niente scatti quando si ferma, cuffie solo a MARK scritta |
| `giro.py` | diciotto ricerche dei difetti già capitati (attese, impostazioni, cicli, risorse, forzature, tasti «occupato», ponte col polso, frasi col tu, simboli, margini della finestra, dito misurato dentro la cosa che si muove…, pagine del polso senza guscio, `.onChange` nuovi, sezioni che restano in memoria, chi tiene fermo il filo su cui gira: voci di iOS e semafori). Mostra solo i punti nuovi rispetto all'ultima build consegnata: sospetti da leggere, non errori |
| `disegno/foto.sh` | un'immagine del palco disegnata dal codice vero: da guardare prima di una build con la grafica cambiata |
| `disegno/reattore.sh`, `disegno/luce.sh` (riga «reattore» di `tutto.sh`) | il reattore della scheda grafica contro quello di prima, punto per punto: i conti di `ScenaReattore` e il programma di `LuceReattore` fatti girare qui |
| `tools/workshop/contratto/prova.py` (riga «contratto» di `tutto.sh`) | l'app vera e il server vero del Workshop si capiscono: 427 controlli su 107 risposte |
| `tools/workshop/controlla.py NomeFile` | i tipi di un file dell'app senza Xcode, contro finte firme di iOS (`LEGGIMI.md`) |
| `segui.py` | segue il controllo di GitHub |
| `tools/prova_mockup.py` | clicca tutto il mockup intero (7.5) |
| `.github/prove/cielo/` (riga «cielo» di `tutto.sh`) | CIELO sul codice vero: dove stanno gli astri contro un'altra libreria, i satelliti, il dito, i nomi, il lavoro per fotogramma (3.178); sul Mac di GitHub anche il programma della scheda grafica, fotografato e misurato |
| `tools/cielo/finte/` | i tipi e l'isolamento dei file del cielo e degli Occhi, senza Xcode, contro finte firme di iOS: trova qui gli errori che costerebbero un `[compila]` |
| `tools/cielo/prove/` | CIELO nel mockup: ogni comando su quattro schermi (645), 111 frasi, i nomi che non saltano, i conti contro un'altra libreria |

**Non vedono:** la compilazione vera di SwiftUI, gli avvisi di Xcode, i 120 Hz, i suoni, il microfono, le dita vere. Una prova verde qui non è «funziona».
Una prova che si ferma perché un pezzo dell'app ha cambiato forma si aggiorna insieme al codice; non si toglie.

## 9. Errori già fatti, e cosa hanno insegnato

1. **Troppe cose insieme** (25 nov: spesa moltiplicata, 4 build e 12 cervelli buttati; 30 nov: tre cervelli in una notte). Un cambio, una prova vera, poi il prossimo.
2. **Consegnare e poi trovare altri errori.** Ogni controllo guardava da un lato diverso. Da lì la LISTA FISSA: sempre tutta, a ogni consegna.
3. **Una correzione che ne rompe un'altra** (23 dic: una sezione messa da parte non si aggiornava più, per una correzione dello stesso giorno). Dopo ogni correzione si cercano le conseguenze ovunque, prima di consegnare.
4. **Dire una cosa che non si sa.** L'app diceva «Nessun obiettivo acceso» senza rete; Claude ha detto «funziona di sicuro» di un link che sul telefono non si apriva. Se non è verificato, si dice che non lo è.
5. **Fermarsi al primo errore.** Un errore di Xcode ha sempre dei fratelli: si cerca tutta la famiglia prima di ricompilare.
6. **Un nome solo.** Il Workshop si chiamava «App» in un punto: per undici giorni a voce non si trovava. Un nome cambiato si cerca in app, orologio, mockup, server, ologrammi, frasi del cervello.
7. **Cambiare un numero senza leggere chi lo usa** (30 nov: la pausa allungata e poi accorciata da un'altra regola). Si legge la catena e si misura sui dati veri.
8. **Regole del cervello che citano la frase sbagliata:** il modello la impara. Si descrive il comportamento giusto con un esempio (eccezione: Lei e verbi, lì servono le coppie sbagliato → giusto).
9. **Regole scritte verso il chiedere:** JARVIS diventa uno che fa domande invece di agire.
10. **L'orologio ha `Int` a 32 bit:** i millisecondi dal 1970 chiudono l'app. `Int64`, e niente numeri grandi scritti nel codice comune.
11. **Le schermate di iOS sopra il palco:** le dita del palco stanno sulla finestra e non vedono cosa c'è davanti. Ogni cosa nuova a tutto schermo deve dirlo a `PalcoIcone`.
12. **Suoni, vibrazioni e immagini sul filo dello schermo:** erano i buchi di fotogrammi. Si preparano prima o si fanno su un'altra coda.
13. **Proporre e poi ritirare.** Le miniature delle foto in chat (22 dic): un rallentamento mai misurato. Prima si misura, poi si propone.
14. **Un'API si prova prima di costruirci sopra**, dal database e gratis.
15. **Leggere la finestra di iOS mentre SwiftUI disegna** (`safeAreaInsets` dentro un `body`, all'avvio): su iOS 27 quella vista si blocca per sempre. La tab alta non compariva più e nessuna prova l'aveva detto:
    guardavano lo stato («aperta»), non lo schermo (26 dic). Una prova sulla grafica guarda dove sta la cosa e la sua foto, non l'interruttore.
16. **Una misura segnata da qualche parte invecchia.** Il palco si ricordava dove stavano le due tab e a schermo fermo non le riguardava: ingrandita la tab, il dito sulla parte nuova apriva anche l'icona sotto (26 dic). Un posto che può cambiare
    si legge nel momento in cui serve, cioè quando il dito si appoggia.
17. **Il dito si misura da un posto fermo.** `DragGesture` misurato dentro la vista che si sposta col dito si annulla da sé (la tab bassa tremava; la tab alta, uscendo, cancellava la notifica), e `translation` di un pan non conta i primi 10 punti: con un dito calmo
    lì dentro c'è zero e lo swipe si perde. Coordinate di un contenitore fermo, e la partenza segnata quando il dito si appoggia (27 dic).
18. **Provare alla velocità giusta e sul suo iOS.** Per un giorno il robot ha fatto solo colpi da 83 ms, su iOS 27: tutto verde, e sul suo iPhone uno swipe calmo dal bordo si perdeva. Prima di dire «i gesti vanno»: dita di 0,2–0,8 s, e iOS 18.6 (sezione 12, `[tocco-insieme]`).

19. **Una prova che aspetta senza un limite si paga.** Il primo giro del robot sul cielo (29 dic) ha perso 71 minuti: su iOS 27 l'avviso della fotocamera ha un tasto dentro un altro uguale, il robot si è fermato e l'app lo aspettava per sempre. Ogni attesa ha un massimo,
    gli esiti si leggono dal vivo mentre gira (rami `…-vivo`, ogni minuto), e se qualcosa si ferma si ferma subito anche il conto.
20. **Chi si chiude deve portarsi via le sue attese.** Senza fotocamera gli Occhi si chiudono due secondi dopo il cielo: chiusi e riaperti intanto, si chiudevano quelli nuovi. E una funzione che tiene la vista che la tiene resta in memoria. Una cosa che si chiude ferma le attese e lascia le funzioni (`RegiaCielo.congeda`).
21. **Il filo principale non chiede mai lo schermo a Metal.** `nextDrawable()` su uno strato che non si vede più aspetta un secondo intero: chiusi gli Occhi a voce col cielo acceso, l'app restava ferma un secondo, più volte (29 dic). Si chiede da un filo a parte, e se due fotogrammi
    sono ancora in viaggio il terzo si salta. Il robot l'aveva scritto fin dal secondo giro (righe `F` di `spia.log`: quanto l'app è rimasta ferma, in millesimi) e nessuna prova lo guardava: **a ogni giro si leggono le `F` sopra 250**, e ogni chiusura si misura.
22. **Un oggetto seguito da più viste si cambia una volta sola.** Due scritture di fila sullo stesso oggetto, la seconda con `withAnimation`: SwiftUI è avvisato *prima* del cambio, finisce la prima a metà della seconda, e la prima vista iscritta resta indietro (il pannello del cielo che si riapriva vuoto, 29 dic).
    Chi è la prima cambia a ogni avvio: per questo in un giro si vedeva otto volte su nove e in altri mai, e la prima correzione sembrava buona. Rimedio: un foglio solo (`struct`), una scrittura, una vista che lo guarda e lo passa, l'animazione sulla vista (`.animation(_, value:)`).
    Cercato in tutta l'app: lo stesso schema c'è solo nel pannello di X-RAY (`RaggiX.swift`, il tasto della scheda: `dati.scheda`, poi `dati.aperto` animato), provato da solo col robot: 400 aperture su iOS 27 e 400 su iOS 18.6, mai vuoto.
23. **Al polso, una pagina aperta con `isPresented:` o con `NavigationLink { … }` sta sempre in `PaginaPolso<…>`** (`SchedeOrologio.swift`). Appena acceso l'orologio SwiftUI non sa ancora confrontare due viste e guarda i byte: una pagina che tiene qualcosa dentro le sembra sempre cambiata, la pila la rifà, e l'app resta ferma da qualche secondo a minuti
    (Vitals sul 44 mm, 30 dic: 4.478 ridisegni in 41 secondi). Un guscio vuoto è sempre uguale a sé stesso. Come si è trovato: `_printChanges()` nella pagina (migliaia di «@self changed») e un campione dei fili (`TypeDescriptorCache::drain_queue` al lavoro in sottofondo). Lo controlla `giro.py pagine`. Con `item:` non succede.
24. **I blocchi dei primi minuti si cercano a freddo, e si spiegano guardando su cosa è fermo il filo principale.** Su un telefono o un orologio virtuale acceso da un po' le ripetizioni escono tutte buone e non dicono niente: la tastiera chiusa sette volte senza un difetto, poi a freddo ferma 17 secondi al primo colpo; Vitals com'era prima 0 su 10 sul Mac caldo, 9 su 9 su quello freddo (30 dic).
    Quindi: dispositivo appena creato, app appena installata, e subito la mossa. La riga `B` della spia ha chiuso la questione della tastiera in un colpo: aspettava iOS (`UIKeyboardTaskQueue waitUntilAllTasksAreFinished`), non JARVIS.
25. **`DragGesture` dentro una pagina che scorre: su iOS 27 il colpo svelto non scorre più** (31 dic e 1 gen: l'elenco del Workshop, la chat, FILO, le mappe, gli ologrammi in cima alle sezioni). Se il dito passa la distanza minima in un fotogramma solo, il gesto di SwiftUI parte insieme allo scorrimento e iOS annulla quest'ultimo; vale anche partendo fino a 16 punti sopra la riga.
    Su iOS 18.6, con gli stessi colpi, non succede. Il rimedio è uno swipe di iOS che in verticale non comincia mai, e sta tutto in `GestoFasce.swift`: `SwipeSinistra` (righe e messaggi), `TrascinaDiLato` (destra, sinistra o tutt'e due: FILO, Satellite, LiDAR), `DitoOlo` (gli ologrammi: gira, sceglie, ferma lo slancio). Ogni trascinamento nuovo in una pagina si fa con questi.
    Si prova con colpi da 500 a 4.000 punti al secondo, non con uno solo, e partendo da ogni punto della pagina (`scorri-tutto`, `olo`).
26. **Una prova rossa si legge fino in fondo prima di chiamarla difetto, e prima di chiamarla errore della prova.** Lo stesso giorno la pagina che non scorreva sembrava colpa del robot ed era vera; la pagina nera dietro il foglio PROVE sembrava vera ed era il Mac virtuale lento. Le ha distinte una prova fatta apposta.
    E la notte dopo, al contrario: il reattore piccolo «che non risponde al secondo tocco» (27 dic) era quello che non risponde se preso in pieno: il robot si spostava di qualche punto a ogni tocco e nessuno aveva guardato dove.
27. **Gli oggetti di iOS che parlano con un servizio si creano una volta e si tengono** (1 gen). Liberare un `SFSpeechRecognizer` (la pagina di un progetto col suo DETTA che si chiude) fa aspettare il filo principale: 0,3–0,7 secondi su iOS 18.6, una volta 20. L'elenco delle voci (`AVSpeechSynthesisVoice.speechVoices()`) si chiede da dietro e si tiene; iOS 18.6, solo perché lo si è chiesto, dice tre volte che le voci sono cambiate: chi rilegge a ogni avviso non finisce più.
28. **`.onChange` non è una garanzia** (1 gen, il robot). Con lo schermo occupato SwiftUI salta l'azione dal terzo cambio dello stesso fotogramma in poi («tried to update multiple times per frame») e non la ripete: una sezione chiusa restava davanti e «Chiudi» non faceva più niente, le icone prendevano il dito da sotto una sezione.
    Lo stato che decide chi è davanti, di chi sono le dita, di chi è il microfono, e ogni richiesta, si segue con **`seCambia`** (`PaginaPiena.swift`), non con `.onChange`. E una richiesta è un conto che sale (`repartiChiesti`, `chiudiChiesto`, al polso `richieste`), non un valore da azzerare dopo averlo letto: azzerarlo è già un secondo cambio.
29. **Chi si accende piano, dopo l'attesa si chiede se lo vogliono ancora.** Fotocamera, riconoscitore, voce scaricata, brano: in quell'attimo la sezione può essere chiusa o andata dietro (`voluta`, `turno`, `fermato`, `partenza`). La Sentinella sorvegliava a schermata chiusa. E chi finisce col microfono non spegne l'audio se intanto è di un altro (`richiamoAcceso`, `unAltroAscolta`): il «Jarvis» in attesa restava sordo.
    E una sezione chiusa è viva finché non è scesa: `.onDisappear` arriva dopo (circa un secondo, su iOS 27 anche tre), e il suo `.task` intanto va avanti. Chi accende il microfono chiede prima se la sezione è ancora fra le aperte (`OrecchioComandi.eChiusa`).
30. **Andare dietro non è sparire.** `.onDisappear` non scatta: le sezioni restano vive. Quello che ascolta, misura o si ridisegna si ferma con `.pausaDietro` o `.chiudiFoglioDietro` (DETTA, la bussola, «La mia voce»).
31. **Un'azione a voce col valore libero («apri *») dice quando è sua** con `.solo`: la frase è sua solo se nomina una cosa che c'è. Senza, la sezione davanti ruba le frasi a tutte le altre.
32. **Una funzione messa dentro un oggetto della sezione si toglie alla chiusura** (`orecchio.comando = { … }`, i dati di un ologramma con le sue azioni): la funzione tiene la sezione, la sezione tiene l'oggetto, e restano in memoria tutti e due a ogni chiusura. Erano otto sezioni. `congeda()` in `.onDisappear`; la ricerca `resta` del giro dei difetti trova i posti nuovi, e il robot li conta
    (`esiti/conta/` su iOS 18: a sezioni chiuse gli oggetti dell'app non devono crescere da una prova all'altra).
33. **La catena dei collegamenti di `ContentView` è al limite del compilatore:** una riga in più e Xcode si ferma («unable to type-check this expression in reasonable time»), e da qui non si vede. Si fa compilare prima al robot, poi si spende il `[compila]`.
34. **«Più veloce» non vuol dire «più corto»** (2 gen). Aveva chiesto un avvio fluido e veloce, e nel mockup si era trovato un avvio accorciato: «deve essere uguale ad oggi l avvio… nn cambi niente di tuo iniziativa senza chiedere». La fluidità si fa a tempi, curve e disegni fermi. Se una parola si può capire in due modi, si chiede.
35. **Con `.opacity(0)` SwiftUI butta via gli strati** e li rifà quando la vista ricompare: il primo fotogramma si perde proprio lì. Una cosa che deve accendersi al volo si monta prima, a schermo fermo, e si tiene a `.quasiNiente` (0,0002, `ChatAnimata.swift`): è già disegnata e non si vede.
36. **Chi guarda lo stato si ridisegna.** Un valore di `ContentView` che cambia 27 volte durante un'animazione rifà 27 volte tutta la schermata. Quello che cambia mentre qualcosa si muove sta in un oggetto suo, guardato solo dalla vista che lo mostra (`PassiAvvio`, `TempoRiga`). E le figure sempre uguali si disegnano una volta e si tengono già aperte in memoria (`PalcoIcone.inMemoria`).
37. **Quello che gira sempre non passa dal filo dello schermo.** Il reattore sta su un filo e su un orologio suoi, lo sfondo sono strati di iOS: quando iOS si ferma per accendere il microfono, loro continuano.
38. **Chi misura non deve pesare su quello che misura.** La prima riga scritta dal nostro contafotogrammi costava un quarto di secondo nel mezzo dell'avvio (ora `Fotogrammi.scalda()` la prepara prima), e una spia del robot chiudeva l'app al secondo lancio. Un fermo in più può essere il termometro.
39. **Su iOS 27 `allowsHitTesting(false)` su un gruppo fa ridisegnare tutto il gruppo** appena dentro si muove qualcosa, anche i pezzi fermi (la tab dell'avvio: undici ridisegni a fotogramma, da 60 a 13 al secondo; su iOS 18 no). Il rimedio è `.geometryGroup()` su ogni pezzo fermo (`PezzoFermo` in `TabPagine`), non su quello che si muove: messo sulle carte bastava nella prova da sola, nell'avvio vero no. Una cura si riprova nella situazione vera.
    Come si è trovato: la prova `fluidotab` del robot (commit `063b677b`) toglie gli effetti uno per volta e poi li rimette da soli, contando i ridisegni di ogni strato. Togliendone uno non cambiava niente; rimessi da soli ce n'era uno che bastava.
40. **Prima del rimedio si controlla che il male ci sia.** Dal codice sembrava che le animazioni di SwiftUI si fermassero a 60: avevo già scritto un orologio nostro. I documenti di Apple dicono che va da sé a 120 con la chiave che nell'app c'è già, e una misura pubblica lo conferma: non è entrato.
41. **Un filo in comune non si fa aspettare** (2 gen). `Task.detached`, `@concurrent` e le funzioni `nonisolated async` girano su pochi fili in comune, tanti quanti i processori (sei sull'iPhone, tre sul Mac di GitHub). Una chiamata di iOS che tiene fermo chi la fa va su una `DispatchQueue` sua, con `withCheckedContinuation` (`Jarvis.daiVoci`). Errore vero, mio, del 1 gennaio: le voci di iOS chieste da `Task.detached`. Su iOS 27 `AVSpeechSynthesisVoice` tiene fermo il filo finché non risponde un lavoro suo, che gira su quegli stessi fili: con iOS lento, l'avvio e due aperture di Impostazioni li tenevano fermi tutti e tre. Lo schermo si muove, ma l'app non ascolta e non risponde più, e nessun contafotogrammi lo dice.
42. **`.contentShape` decide il dito di tutto quello che c'è dentro**, anche di un figlio spostato fuori con `.offset`: si vede, e non si tocca. Il tasto della vista, sceso sotto il quadrato della corona, sul Mac e sull'iPad non prendeva il clic. Un tasto che sta fuori dal riquadro va in un `.overlay` dopo il `contentShape`. E una cosa spostata si prova su tutti gli schermi: sull'iPhone andava.

## 10. Decisioni prese: non riaprirle

- Il repository `jarvis` è **privato** (28 dic 2026, 15:31, scelto da lui). I controlli si pagano: conti e regole in `CLAUDE.md`, «Minuti e crediti».
- **L'avvio resta identico** (2 gen, 04:50–05:06): stessa durata, stessa sequenza, stessi disegni e suoni, «microfono compreso». Rifiutati l'avvio più corto e qualunque ritocco non chiesto. I due fermi che restano (1,2 s quando iOS accende il microfono a fine avvio, 0,8 s all'apertura del Workshop quando il «Jarvis» in attesa si spegne) stanno nell'ascolto: non si toccano se non lo dice lui.
- Il cuore dell'ascolto e la telefonata non si toccano; `completion()` di PushKit in `ChiamataJarvis.swift` resta dov'è.
- Il **carattere** di JARVIS non si rifà: si corregge solo un errore vero che si ripete nei dialoghi.
- La issue 46 (ascolto col telefono in tasca): niente codice, per sua scelta.
- Lasciati perdere: rivelatore di bugie (18 dic), domotica (21 dic), dialogo «alla Muse» di Meta (9 dic), JARVIS che si installa da solo sui dispositivi altrui (mai).
- Bocciati nella grafica MARK XVI: le interfacce Incastro, Nano, Alveare, Raggio, Fasce, Nido, Visore; le icone COMETE, VORTICE e SCHEGGE; i cerchi OLOGRAMMI; i centri ACCESA e BIANCA; l'avvio con le scie; le lettere a caso nella scritta dell'avvio (27 dic: «ruota un po' senza senso»; scelta NOMI fra CARICA, NOMI e LUCE); i fili delle tab;
  i timer che fanno rientrare le icone.
- Modelli 5.6 (deciso il 22 dic): si provano sul campo quando torna il credito, prima Sonnet e il giorno dopo Opus, senza una prova a parte a pagamento.
- Il tetto del nucleo della memoria passa da 400 a 1.000 fatti, ma **insieme al prossimo cervello**, mai da solo (25 dic).
- L'indice doppio di `jarvis_consumi` si toglie solo se scrive «togli il doppione».
- **Vibrazioni e click** (26 dic, «102 click impazzisco… va bene così come ora»): il tocco leggero senza click sta solo su riduci e apri delle due tab, i tre tasti dell'allarme di Bea, SOS in Cuore, «Apri Mail», «Apri la pagina» nel visore
  e il reattore piccolo. Gli altri tasti senza risposta restano così, orologio compreso: non si ripropongono.

## 11. In sospeso, in ordine

**A. Quando installa la 16.0 (2)**. Prove sul telefono, da dargli poche alla volta. Prima le nuove (2 gen), poi quelle della 16.0 (1), che valgono ancora tutte:
0. **l'avvio:** identico, ma senza scatti (gli ologrammi, la chat che si stampa, la tab PAGINE, il reattore che non si ferma mai); lo sfondo quasi fermo; il rullo preso e girato col dito, lanciato, toccato su un nome; SISTEMI in vetro (aprirlo, una voce, il tocco fuori); il tasto della vista sulla riga di «IN ATTESA»; Vitals aperto due volte. Sul Mac: il rullo col puntatore e dove sta il tasto della vista;
1. l'avvio: icone sui click, accanto ad AVVIO il nome della sezione che si accende (NOMI, 27 dic), poi SISTEMI IN LINEA e MARK XVI che si scrivono da sinistra; ultima carta OBIETTIVI;
2. pizzico avanti e indietro lungo la SCALA, tasto VISTA, ruota, ruota dentro un cerchio, rullo in alto; le due tab con PERCEPTION e BIOMETRICS aperti; la griglia girata con le due tab aperte (spariscono e tornano insieme, 28 dic);
3. a voce: «apri i cerchi», «apri Perception», «nascondi le icone», «chiudi il Workshop», «apri lo Studio e metti i raggi X»;
4. Impostazioni › Chiamate › **Prova la chiamata**, poi «chiamami tra un minuto»: squillo da bloccato e in mano, voce in cornetta, congedo, musica che riparte, notifica al polso; poi «domani ho il treno alle 10,
   chiamami alle 8» (La chiamo domani alle 8:00) e «domani non chiamarmi alle 8» (annullata). Dal 26 dic anche: «chiamami adesso»; «chiamami ogni mattina alle 8» → «domani non chiamarmi» → «il sabato e la
   domenica non chiamarmi»; «chiamami il 28 e il 29 alle 9»; «chiamami domani alle 8» → «no, alle 9»;
5. suoni e vibrazioni col microfono acceso; uno scatto dagli Occhi; l'orologio, e in particolare: riacceso l'orologio, aprire subito JARVIS e poi Vitals (dal 30 dic si apre subito; prima poteva restare ferma anche minuti);
6. il tocco: scorrere e toccare a filo dello schermo in una sezione; due o tre swipe di fila dal bordo sinistro con tre sezioni aperte (le PAGINE non escono); stringere a dita larghe; le icone in fretta, senza mirare; lo swipe «indietro» nel Browser.
7. le due tab: i tre tasti della bassa (più larghi) e della alta, col tocco leggero su riduci e apri; mandate via piano e richiamate piano dai bordi, al primo colpo; la bassa segue il dito senza tremare; piccola, toccata sulle icone, si riapre; ingrandite con due dita, il dito dentro la tab non tocca le icone sotto; il tocco leggero nell'allarme di Bea, in Cuore (SOS), su «Apri Mail», «Apri la pagina» e sul reattore piccolo.
8. **CIELO** (di sera, all'aperto; di giorno col Sole): negli Occhi il cerchio CIELO, l'ultimo a destra. Le stelle cadono su quelle vere? Se no: «allinea il cielo» e toccare l'astro vero. Trascinare, lanciare, SEGUI; toccare stelle e nomi; i sette tasti; un altro cerchio lo chiude.
   A voce: «guarda il cielo», «che stella è quella?», «un'altra», «dov'è Giove?», «cosa si vede stanotte?», «quando passa la Stazione?», «raccontami il mito», «che senso ha?», «chiudi il cielo». E «com'è il cielo?» deve restare del Meteo.
9. **IL WORKSHOP CHE SI PROVA DA SOLO:** «crea un'app per i lotti in magazzino, con pezzi, prezzo e il totale in euro», poi chiudere l'app: l'isola segue i cinque passi, alla fine JARVIS chiama (o notifica). Il tasto PROVE; MODIFICA («fondo più chiaro») e intanto usare la versione di prima; CORREGGI su «Mostra».
   A voce: «a che punto è…», «prova…», «correggi…», «non chiamarmi per il Workshop». Un'automazione nuova: si vede la notifica che arriverà e le prossime tre volte.
10. **LE SEZIONI E IL MICROFONO** (1 gen, pomeriggio; sul virtuale JARVIS in attesa non c'è): dopo ognuna, «Jarvis» deve rispondere subito. Shazam chiuso mentre ascolta (e la canzone non parte); Interprete aperto e chiuso senza scegliere la lingua; una frase tradotta dalla tab alta; DETTA acceso in un messaggio e poi «Jarvis, apri il meteo»; Sentinella aperta e chiusa subito.
    Scanner aperto e chiuso subito, prima che finisca di aprirsi. Nel Trainer: «Jarvis, apri la musica» (il Trainer va dietro e torna come prima). E «Jarvis, apri la spesa» con la virgola, «apri la rubrica», «riapri il meteo».
Poi si leggono i fotogrammi (7.6): è la prima volta che la MARK XVI si misura a 120 Hz. E i tempi della voce: `app->>'ms_testo'`, `'ms_frase'`, `'ms_orecchio'`, `'ms_suono_vero'` nelle righe `turno_app` di `jarvis_consumi`
(prima della 16.0: 1,11 s dalla prima parola al suono; stima della 16.0: 0,91).

**A bis. La strada decisa da lui il 29 dic (04:38), in quest'ordine:**
1. **CIELO negli Occhi**: **fatto**, mockup e app (29 dic). Col suo sì delle 18:49 ci sono anche le misure sul server e **gli avvisi la sera degli eventi** (`jarvis-cielo`, ogni 10 minuti; il primo il 3 gennaio alle 21:30, le Quadrantidi).
   Per vedere i prossimi senza mandare niente: `{ "anteprima": true, "giorni": 31 }` con le intestazioni interne; per spegnerli: `spento: true` in `jarvis_cache` «cielo». Le prove: `supabase/prove/prova-cielo.ts`.
   Da non rompere: «scansiona il cielo» è di AEREO, «com'è il cielo» è del Meteo (`schemaMeteo` in `Insieme.swift` prende la parola «cielo»). Al polso niente: senza fotocamera non c'è CIELO, e «cosa si vede stanotte?» detto lì va al cervello, che non ha questi conti;
2. **ricerche e pagamenti sempre con la sua autorizzazione.** Studiato il 29 dic: oggi JARVIS da solo in Italia non può pagare con carta (il portafoglio per assistenti di Stripe Link vale per USA e Canada; in Europa la conferma della banca è quasi sempre richiesta). Si può: JARVIS cerca, prepara e apre la pagina, lui paga con Apple Pay;
3. **Workshop che costruisce a passi e si prova da solo**: **fatto** (30 dic – 1 gen): app, orologio, server, mockup e macchina delle prove; registro 30 dic 07:50, qui 7.8;
4. **negozio che incassa con Stripe.**
Le altre due idee del 29 dic (menù e carta dei vini, foto notturne con la posa lunga) le ha **scartate**: non riproporle.

**B. Il credito è tornato (31 dic, 19:25). Col suo via, una cosa al giorno:**
0. **fatto il 31 dic:** il cervello coi minuti di Mac veri (347, 0,445 $). Il suo file e quello di `claude/conferma-azioni` toccano gli stessi pezzi: si uniscono a mano;
1. pubblicare il cervello del ramo `claude/conferma-azioni` (`e3da3a7`): col sì parte solo l'azione messa da parte, identica e una volta sola; dentro c'è anche il tetto a 1.000 fatti. La prova gratis è
   `node --experimental-strip-types --no-warnings supabase/prove/prova-conferma.mjs` su quel ramo (230 casi). Costo stimato: circa 1,2 $ con la prova generale. Poi il test a voce, il conto del nucleo nel registro e l'avviso per il clone.
   Prima controllare sul progetto il massimo di righe per lettura (di base 1.000);
2. segreto `MODELLO_RISERVA` = `claude-sonnet-5-6,claude-sonnet-5-5`; il giorno dopo `MODELLO` = `claude-opus-5-6`. Niente build né pubblicazioni. Confronto con `ms_prima_parola`; per tornare indietro si rimettono i valori di prima;
3. il primo giro vero di un Obiettivo (circa 0,05 $).

**B bis. Proposte coi numeri, NON ancora approvate** (registro, «STUDIO DEL DIALOGO SUI DATI VERI», 26 dic):
1. cervello: i ricordi delle conversazioni in tempo (`TETTO_SIGNIFICATO_MS` da 150 a 450) e la ricerca fra le conversazioni del cervello nuovo (organo 8) dentro lo strumento che c'è già;
2. app: audio e microfono pronti mentre il cervello pensa (stima altri 0,4 s a risposta). Prima si leggono `ms_testo` e `ms_orecchio` della 16.0, poi un tentativo solo.
3. app: la risposta anticipata anche nelle pause a metà frase (a 0,35 · 0,45 · 0,6 · 0,8 s, quattro tentativi invece di tre): stima dell'altra chat su 279 turni veri, 0,2 s in meno in media e 0,7 nei discorsi lunghi, con le chiamate al cervello da −8 a +2 %.
   Il pezzo è scritto in `cervello/telefono/voce.patch` sul ramo `cervello/clone` (si legge, quel ramo non si unisce). La «sveglia dopo 15 secondi di silenzio» che sta nello stesso file vale solo se la porta `sveglia` del server fa quello che fa l'allerta del clone: da controllare prima. Tocca l'ascolto: solo col suo sì, un pezzo da solo;
4. misurare sul suo telefono quanto si ferma ogni sezione quando si apre («apre-…» in `jarvis_fotogrammi`): una riga nell'elenco della funzione `jarvis-fotogrammi` e poche nell'app, 0 $. Oggi le aperture si conoscono solo sull'iPhone virtuale;
5. **le misure dell'avvio dal suo telefono:** l'app dalla 16.0 (2) le manda già (`avvio-corona`, `avvio-chat`, `avvio-ologrammi`, `reattore`), la funzione `jarvis-fotogrammi` le butta finché i nomi non sono nel suo elenco (`ammessa`). Una riga, 0 $, col suo sì.
Da non riaprire senza dati nuovi: accorciare la pausa di fine frase, i riconoscitori pronti di fine turno.

**B ter. Del tocco:** niente in sospeso. Il reattore piccolo (tastiera aperta) che preso in pieno non rispondeva su iOS 18 è corretto nella 16.0 (1) (registro, 1 gen 00:38).

**C. Piccole, solo se le chiede:** il tasto IDEE del Workshop dice «Oggi non mi viene niente di buono, Sir» anche quando manca il credito (la frase sta nell'app); oltre 300 fatti nel nucleo va portato a lui l'elenco dei doppioni;
«chiamami domattina presto» senza un'ora va al cervello, che le chiamate non le programma (dal 30 dic guardare cosa risponde: non deve promettere); «aggiungi il latte e chiamami alle 8» fa solo la chiamata.

**C bis. Prima di passare a iOS 27 o all'iPhone 16 Pro Max:** l'elenco delle voci sul filo principale (`Jarvis.voceScelta()`, 65–85 secondi su un telefono virtuale appena nato) e i colpi svelti che non facevano scorrere le pagine sono corretti nella 16.0 (1) (registro, 1 gen 00:38). **Prima di passare a iOS 27 serve la 16.0 (2):** nella (1) le voci chieste da dietro possono fermare tutta l'app (sezione 9, 41). Resta da provarlo su un telefono vero con iOS 27, e da riguardare la chat: sull'iPhone virtuale 57 colpi svelti giusti su 60 (prima 8 su 24), i tre mancati nello stesso giro, sul Mac più lento (53073296307). Il 2 gennaio si è trovato e corretto il ridisegno a vuoto della tab dell'avvio (sezione 9, 39): prima del passaggio conviene cercare lo stesso schema nelle sezioni (un gruppo che non prende il dito, con dentro qualcosa che si muove e qualcosa di fermo) e rifare `27: fluido`. E il microfono di una sezione chiusa quando se ne apre subito un'altra: su iOS 27 resta acceso due o tre secondi in più (registro, 1 gen 11:47). Se sul telefono vero succede, l'orecchio si ferma quando la sezione esce dall'elenco (`PilaSezioni.spenta`), non in `.onDisappear`. Restano chieste dal filo dello schermo le voci dell'Interprete senza rete (`MotoreInterprete.parla`) e quelle del polso: se lì iOS 27 è lento, lo schermo aspetta; si guardano su un telefono vero.

**D. Idee approvate o raccontate, senza data:** i potenziamenti del Workshop (più orari, app condivise, intelligenza nelle app, contatti dei siti…: elenco nel registro, 13 dic); JARVIS multipiattaforma (issue 25); iniziativa del maggiordomo (issue 44).
Del 30 novembre, senza traccia nel registro: JARVIS da un QR su uno schermo qualsiasi (in vetrina), voce e schermo su TV e casse con AirPlay, agenti interni (uno per scadenze e posta, uno per memoria e archivio, uno per i briefing),
archivio dei lavori con le checklist, lo swipe che cancella davvero un messaggio della chat (rimandato a quando JARVIS lavorerà per Messina).

**Le issue di GitHub** (47 aperte) non sono un elenco di lavori: molte sono già fatte e mai chiuse (per esempio 42, 45, 47). Si lavora su una issue solo quando la nomina lui.

## 12. Altre chat e rami

- **«Cervello digitale»** lavora sul clone: ramo `cervello/clone`, funzione `jarvis-cervello`, tabelle `clone_*`, funzioni `cervello-*` e `jarvis-sonno`. Da qui non si uniscono, non si pubblicano, non si correggono.
  In quel ramo il file del cervello è di ottobre: unirlo farebbe danni.
- **FRIDAY** (l'app per Beatrice): rami `friday-app` e `friday-cervello`, un altro progetto Supabase. Altra chat.
- **`claude/prova-spesa`** (28 dic): il cervello coi minuti veri, in linea dal 31 dic e già dentro il ramo di Xcode.
- **Una sola chat per volta** scrive sul ramo di Xcode. Se `claude/build-23` è più avanti di quanto ci si aspetta, si guarda chi ha scritto prima di toccare.
- **Il robot che tocca** (26 dic, fatto dalla chat «JARVIS Mark XIV»): l'app vera su un iPhone 15 Pro simulato di Apple, nei Mac di GitHub, con le dita nel punto esatto. Il ramo `claude/tocco` ha il robot (`ProveTocco.swift`, `RegistaTocco.swift`,
  `tools/tocco/`, il workflow **Tocco**) e il codice di prima; `claude/tocco-dopo` ha il robot sulla build. **Non si uniscono mai al ramo di Xcode.** Per un giro nuovo: si uniscono le novità di `claude/build-23` dentro `claude/tocco-dopo`, si scrive in
  `tools/tocco/prove.txt` quali prove e su quale ramo, si spinge `claude/tocco` con `[tocco]` nel messaggio. **Il giro da usare è `[tocco-insieme]`** (27 dic): compila una volta con Xcode 27.1 e prova la stessa app su iOS 27.2 e, sui Mac `macos-15`, sull'iPhone 15 Pro virtuale con **iOS 18.6, il suo** (i gruppi col nome che finisce in 18 solo lì, quelli in 27 solo su iOS 27; con un gruppo `@claude/tocco-prima-mano` anche il confronto con prima). Con `[tocco-alta]` parte invece il giro senza robot (ramo `claude/tocco-alta-d`, `ProvaAlta.swift`): apre da sé la tab alta e tutte le sezioni, fotografa ogni passo e tiene il registro del sistema. Gli esiti arrivano nei rami `tocco-esiti/…`. Circa 40 minuti d'orologio ma su più Mac insieme: **da privato si paga** (0,062 $ al minuto di Mac), prima gli si dice il costo. Non vede: le vibrazioni, i 120 Hz. I gesti durano quanto si chiede (`RegistaTocco.strada`, un punto ogni 40 ms): con un punto ogni 16 ms il simulatore li consegna tutti in 83 ms.
  Le prove si scrivono in `ProveTocco.swift` (l'ultima, `griglia`, 28 dic: la ruota con le due tab aperte). Se GitHub non ha Mac liberi un gruppo muore dopo 15 minuti di coda: si rilancia; se manca solo iOS 18, `[tocco-solo18]` con «app NUMERO-DEL-GIRO» usa l'app già compilata.
  Mai far aprire al robot sezioni che chiedono un permesso di iOS (Foto, Occhi…): il foglio di iOS resta davanti e tutto il resto del giro è perso.
  **Per filmare l'avvio** (28 dic): `[filmato] ramo X` compila l'app di un ramo e la tiene un giorno, poi `[scritta] ramo X app GIRO` la filma a simulatore caldo, con la scritta sotto J.A.R.V.I.S. anche da sola (`tools/tocco/scritta`), su iOS 27.2 e 18.6.
  I rami `tocco-esiti/…`, `claude/tocco-alta-…` e `claude/tocco-prima-mano` sono solo misure già lette: si possono cancellare dalla pagina dei rami di GitHub (da una sessione di Claude il permesso non c'è).
  **Per il cielo** (29 dic): `[tocco-cielo] 27: cielo 18: cielo altri: sì` nel commit su `claude/tocco`: compila `claude/tocco-dopo`, prova su iOS 27, iPhone 16 Pro Max e iPad (18 minuti) e poi su iOS 18.6 (8). Solo il suo iOS: `[tocco-cielo] 18: cielo` (circa 14). Le prove sono in `ProveCielo.swift`; un pezzo solo, per esempio `18: cielo-tasti`.
  Dalla sera del 29 dic, nello stesso messaggio: `codice claude/RAMO` (l'app da un altro ramo), `[fili]` e `[memoria]` (i controlli di Apple su corse e memoria), `[tocco-cielo18] app GIRO 18: prove` (solo iOS 18.6, con l'app già compilata da un altro giro). Nelle righe 27: e 18: valgono tutte le prove; `censimento` per ultimo, perché lascia il Browser davanti.
  Righe nuove negli esiti: `B` nella spia = su cosa era fermo il filo principale (oltre 1,4 s anche in `controllo-blocchi.txt`), `lamentele*.txt` = gli avvisi di SwiftUI. Su iOS 27 i Mac di GitHub sono lenti: un blocco vale solo se la riga `B` indica il nostro codice o se c'è anche su iOS 18.6.
  **L'orologio** (30 dic, ramo `claude/tocco-dopo`: `ProvaPolso.swift`, `tools/tocco/orologio*.sh`, `DitoPolso.m`): `[orologio]` compila l'app del polso, apre da sé le 29 schermate, le fotografa e misura quanto resta ferma, su watchOS 27 (SE 3) e 11.5 (SE 2 da 44, il suo, e da 40); `[orologio11] app GIRO` rifà solo watchOS 11.5 con l'app già compilata.
  Una riga `sole: vitals:22:3 vitals:0:4 riavvia …` (schermata, variante, volte; la 22 è Vitals com'era prima della correzione) apre una schermata sola tante volte con l'app appena partita. Una riga `dito: vitals|Organismo|0;…` (schermata, inizio della scritta, variante) tocca davvero quella riga con un dito finto; `[solo-dito]` fa solo questo. Per watchOS 27 le stesse righe si chiamano `sole27:` e `dito27:`.
- **Per il Workshop** (31 dic, `claude/tocco-dopo`, `ProveWorkshop.swift`): `[tocco-cielo] 27: workshop workshop-isola workshop-corsa workshop-scorri 18: …`. Il server è finto ma le risposte sono quelle vere coi loro tempi (`tools/tocco/workshop/racconta.mjs`). `workshop-scorri`: colpi di dito da 500 a 4.000 punti al secondo sull'elenco, sulla chat e su FILO, e lo swipe di ELIMINA in tutti i modi.
  **Per tutta l'app** (1 gen, `ProveTutto.swift`): `scorri-tutto` (35 sezioni, 18 colpi ciascuna da una griglia di punti), `olo` (gli ologrammi: scorrere, toccare, girare), `filo`, `filo-svelto`, `reattorino`. Con `[tocco-cielo18] app GIRO 18: …` si riusa l'app già compilata da un altro giro, senza aspettare la compilazione.
  **Per gli incroci fra dito, voce e sezioni** (1 gen, `ProveTocca.swift`): `tocca-1…4` (ogni tasto di ogni sezione), `scimmia-1…3` (dita, voce e chiusure a caso, sempre le stesse per lo stesso numero), `incroci` (50 frasi dette nell'app vera), `aperture` (quanto si ferma ogni sezione la prima volta e la seconda), `raffica` (due o tre richieste nello stesso attimo), `volo` (le sezioni col microfono chiuse o mandate dietro mentre si accendono), `detta`, `riposo` e `dietro` (chi si ridisegna a schermo fermo).
  Per leggerli: `tools/tocco/leggi/` nel ramo del robot; `incoerenti.py spia.log` a ogni giro (dice se una sezione accesa non è quella davanti, se le dita sono delle icone con una sezione aperta, e quante volte è servita la ronda di `seCambia`).
  **Se l'app si chiude da sola sull'iPhone virtuale 18.6** (`esiti/crash-*.ips.txt`) si legge il filo caduto: `_ReportRPCTimeout` sotto `AURemoteIO` è l'audio del Mac virtuale fermo (nel simulatore il servizio audio gira dentro l'app), non una riga nostra: si rilancia con la stessa app, e `volo` da solo. Tre volte il 1 gennaio. Qualunque altro nome è un difetto vero.
  **Per la fluidità** (2 gen, `ProveFluido.swift`): `[tocco-cielo] [svelta] 27: fluido 18: fluido` compila `claude/tocco-dopo` come la build vera (`[svelta]`: ottimizzata, circa 25 minuti), poi misura su iOS 27 (15) e 18.6 (10) l'avvio pezzo per pezzo, la casa ferma e nelle quattro fasi, il rullo, le aperture e le chiusure delle sezioni, e fotografa l'avvio a istanti fissi.
  Nella spia: righe `F` (quanto si è fermato lo schermo), `L` (quali strati si sono ridisegnati), `Q` e `N` (cosa faceva il filo principale, ogni 4 millesimi), `T` (quali viste si sono rifatte). Con `app GIRO` si riusa l'app già compilata: `[tocco-cielo18] app GIRO 18: fluido`, `[tocco-cielo] app GIRO 27: rullo sistemi vista dock icone cerchi pizzico reattore`.
  **I giri possono andare in parallelo** (fino a cinque Mac insieme), ma il codice di `claude/tocco-dopo` si prende all'inizio: non si spinge lì finché il giro non è arrivato a «Compila JARVIS». **I Mac di GitHub non sono uguali:** lo stesso codice dà 51 o 43 fotogrammi al secondo; un prima e dopo si guarda nei fermi e nel loro perché, o su più giri, non su un numero solo. `tabavvio`: la tab dell'avvio che nasce (swipe, voce, avvio interrotto), da sola: insieme a `fluido` non parte.
  **Lo schermo grande** (2 gen): `[tocco-cielo] app GIRO 27: vista altri: fluidogrande [solo-ipad]`: l'iPad in orizzontale, in verticale e con le misure del Mac (tasto della vista, rullo, SISTEMI, il puntatore); senza `[solo-ipad]` anche l'iPhone 16 Pro Max. `voci`: dieci aperture di Impostazioni di fila, e dopo ognuna un lavoro qualsiasi deve passare subito dai fili in comune.
  Nella spia, riga `C`: i fili in comune tacciono da più di otto secondi. Il Mac li fotografa tre volte (`campione-ORA-comune-N.txt`): se in `cooperative` c'è fermo un nome nostro è un blocco (lo schermo si muove e l'app no); se i fili di riserva stanno tutti in `__workq_kernreturn` sono liberi, ed è il Mac di GitHub carico, di solito sulla priorità bassa (53341035093, su iOS 27). Se il robot aspetta lo stesso comando da due minuti la fotografia è `campione-ORA-muta.txt`.
  Un fermo di 20 secondi con `XPCCompilerConnection` o `MTLCompilerScheduler` in cima alla riga `B` è il servizio che compila i programmi della scheda grafica sul Mac di GitHub, non l'app: è successo anche il 1 gennaio, col codice di prima. Si rilancia.
  Al polso: `[orologio]` con una riga `lab: sì`. Su watchOS `URLSession.shared` non passa da `URLProtocol`: lì il finto risponde dentro la pagina.
- JARVIS stesso può scrivere codice, solo su rami `jarvis/…`.
- `claude/build-24` è di ottobre nonostante il numero. I rami `archivio/…` e i vecchi `claude/…` sono punti di ritorno: non si cancellano.
- `main` ha solo un `CLAUDE.md` che manda al ramo di Xcode: se il ramo cambia, va cambiato anche lì.

## 13. Link

- Mockup: «JARVIS Prove» `afaa55d6-d6d0-4aeb-a2a7-4951da10e738` · «JARVIS Avvio» `07bac8a2-0009-48ea-ba94-9a4427fe3279` · «JARVIS Mark XVI» `4700dbf4-33b3-419f-9ff9-c47eb1387448` · «JARVIS Workshop» `56189a06-56a4-49fb-97e1-507dcc79d4e6` · manuale (30 nov, MARK XIII) `c88234de-8a25-48ec-aba8-416aa1b5346a`
- Controlli: https://github.com/Matteocosta1/jarvis/actions · minuti: https://github.com/settings/billing/usage
- Supabase, funzioni: https://supabase.com/dashboard/project/axalouhijcsizqgnneco/functions · segreti: https://supabase.com/dashboard/project/axalouhijcsizqgnneco/functions/secrets
- Credito API: https://platform.claude.com (Fatturazione) · chiavi: https://console.anthropic.com/settings/keys
- App Store Connect: https://appstoreconnect.apple.com/apps · chiavi Apple: https://developer.apple.com/account/resources/authkeys/list
- Programmi e automazioni del Workshop: https://github.com/Matteocosta1/jarvis-programmi (privato) · siti del Workshop: https://github.com/Matteocosta1/matteocosta1.github.io

## 14. Dove sta il resto

- `docs/REGISTRO-BUILD.md`: ogni build e ogni cervello, con le sue parole. Le voci del 22–23 dic sono la specifica della grafica MARK XVI.
- `docs/archivio/DOSSIER-FINO-ALLA-MARK-XV.md`: il dossier di prima. Vale per i dettagli storici (avvio, suoni, EDITH, LiDAR, comandi, Workshop); lo stato lì è superato.
- `supabase/riferimento/`: i cervelli migliori, da cui tornare. `supabase/sql/`: le migrazioni.
- La chat di prima, «JARVIS Mark XIV»: se serve una sua frase precisa che il registro non ha, si cerca con la ricerca delle chat passate (vale solo fuori dai progetti; da provare di là, da qui non si può).
- La memoria dell'account (Claude la vede da sé): gusti, persone, decisioni. Le regole per le app sono in «regole-app».
- I documenti «MARK-14» e «METODO-E-LEZIONI» sono confluiti qui; restano nella storia di GitHub (`git show 03d5821:docs/MARK-14.md`). Le pagine di MARK-14 su FRIDAY non sono state riportate: FRIDAY ha la sua chat.
