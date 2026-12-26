> **SUPERATO.** Dal 26 dic 2026 vale `docs/DOSSIER-JARVIS.md`. Questo resta per i dettagli storici: avvio, suoni, vibrazioni, EDITH, LiDAR, comandi a voce, MARK XI, Workshop.
> Stato, versioni, ramo, prezzi e lavori in sospeso scritti qui non valgono più.

# J.A.R.V.I.S. — Dossier di progetto

> Documento di passaggio per una nuova chat. Aggiornato al **20 ott 2026, ore 9:10**.
> Chi legge: sei l'assistente di **Alessandro** (socio di Matteo in Discosizer). Si parla **italiano**, tono **maggiordomo alla Tony Stark** («Signore»), confronto maturo: dì apertamente quando non sei d'accordo.
> **Regola ferrea**: nelle sue app **non prendere iniziative** che non ha chiesto, soprattutto su **suoni e grafica**. Le proposte si fanno; si applicano solo al suo sì. Ogni novità va **anche sul Watch**, nel possibile.

---

## 1. Cos'è JARVIS

Assistente vocale personale di Alessandro, stile Iron Man. **App vera**, non una skill. Un **unico cervello** (Supabase Edge Function) servito a tre dispositivi:

- **iPhone** 15 Pro — app nativa Swift (TestFlight)
- **Apple Watch** SE 2 — app watchOS
- **Mac** (di Matteo) — la stessa app iPhone, «Designed for iPad»

## 2. Architettura

- **Cervello**: Edge Function `jarvis` su Supabase, progetto **«Discosizer Serate»** (`axalouhijcsizqgnneco`). File unico `supabase/functions/jarvis/index.ts` (~240 KB).
- **Modello**: Claude (Anthropic), chiave API «JARVIS» (account King Rusto). Ricarica solo a mano. Tre modelli a seconda della domanda: **Haiku** per comandi secchi, **Sonnet** per le domande normali e per tutto il Watch, **Opus** per foto, richieste lunghe e ragionamenti. Non si tocca: vuole che resti intelligente com'è.
- **Cache** delle istruzioni: **1 ora** (`ttl: "1h"`, dal 20 ott, cervello v104). Prima era 5 minuti e le ricariche costavano il grosso della spesa (~4,5 $/giorno di test). Controllare i costi dopo un giorno d'uso.
- **Voce**: ElevenLabs (endpoint `voceTts`), trascrizione Mac via Scribe (`trascrivi`); su iPhone `SFSpeechRecognizer`.
- **Database serate**: Supabase «Discosizer Serate» (lettura). Org su piano Pro dal 15 ott.
- **Push**: APNs (briefing, SOS Bea).
- **Salute** (dal 13 nov: 12.0 (17), cervello v135): il dispositivo legge Salute mentre il signore parla (iPhone quando la frase parla di salute, orologio a ogni frase) e la manda con la domanda (`salute_pronta`; `SalutePronta` in `Benessere.swift`, `ArgomentoSalute` in `DialogoVivo.swift`): il cervello risponde in un passaggio solo. Il riposo detto a voce che Salute non ha: `riposo_segna` → `jarvis_riposi` → pagina di diario del giorno (`riposo_detto_min`) → Vitals.

## 3. Flusso di deploy (IMPORTANTE)

Alessandro **non incolla file**. Flusso fisso:

1. Codice → GitHub **Matteocosta1/jarvis**, ramo `main`.
2. Cervello: Edge Function `jarvis-deploy`: si inserisce un codice usa-e-getta in `jarvis_deploy_codici` (sha256 hex, scadenza), poi `net.http_get` su `…/functions/v1/jarvis-deploy?funzione=jarvis&da=github&ref=<commit>&sha=<sha256 di index.ts>&codice=<codice>`; l'esito si legge in `net._http_response`. Fa una **prova generale** (copia `jarvis-prova`, 3 domande vere): se non passa, non va in produzione.
3. App: lui fa **Pull in Xcode**, alza il numero di **Build** (uguale su tutti e tre i target: app, Watch, Complicazione), Archive, TestFlight.

Versione cervello: **v104**. Etichetta app: **MARK VII — 5.0**. Ultima build in lavorazione: **16** (20 ott, mattina).

**Punto di ritorno**: ramo `claude/mark-vii-suoni-ok` = versione approvata del 20 ott prima dell'aptica (suoni, avvio nuovo, chat animata, EDITH). Ramo `claude/mark-v` = Mark V 3.0.

## 4. Cronologia breve

Mark I (Mac/Chrome) → II/III (cervello su Supabase, app Swift) → IV (HUD, interruzione a voce, briefing push) → Occhi → Vitals/Diario → Seconda memoria → SENSI → Reparto Bea + Tocco d'aiuto → Mark VI/VII (Mac, SISTEMI, Costi, EDITH, sottovoce, Systems Check) → **20 ott: EDITH difesa, chat animata, suoni nuovi, avvio con pulsazioni, aptica, cache 1h**.

## 5. Interfaccia

- Corona di icone principale: 22 icone in 4 gruppi (SIGNORE, DAILY, SENSI, STRUMENTI) + **INTELLIGENCE** sotto. **Dal 20 ott sera**: in STRUMENTI **LiDAR** al posto di Bea; INTELLIGENCE = Sentinella, Profiler, Wiretap, **Bea** (26 icone, traccia d'avvio con 26 pulsazioni; «SISTEMI IN LINEA» sulla chiusura della musica, 4,35 s base). Watch: Bea in INTELLIGENCE dopo Sentinella. **Niente nuove sezioni lì**: le novità vanno nel menu **SISTEMI** (GitHub, Supabase, Archivio, Costi, EDITH).
- Header: le tre icone (SISTEMI, cestino, rotella) ravvicinate (padding orizzontale 5), sulla riga «MARK VII-5.0».
- Titoli di una sola parola. Mock sempre ottimizzati per tutti i dispositivi.
- Il Watch ha 19 icone in 6 gruppi (GIORNATA, SIGNORE, SENSI, STRUMENTI, INTELLIGENCE, SISTEMI).

## 6. Avvio (20 ott)

- Musica d'avvio `avvio.m4a`: la musica di sempre **con una pulsazione mixata per ogni icona** (dal file «sci-fi device pulsations» di Mixkit: 4 colpi puliti, passa-alto 350 Hz, picco al 70% della musica, prima icona di ogni gruppo +1,5 dB, nessun accento finale). Volume app 80%.
- Passo base: 150 ms per icona, 110 ms tra i gruppi, **INTELLIGENCE 120 ms**; dopo l'ultima icona **370 ms** (coda della musica) → «SISTEMI IN LINEA» → se la chat ha messaggi, **900 ms** di respiro → caricamento chat.
- **Dal 20 ott sera: iPhone/Mac +60%, Watch +15%** (`Avvio.velocita = 1.6`, `AvvioOrologio.velocita = 1.15` in `ChatAnimata.swift`, `AvvioOrologio` sul Watch): ogni tempo ÷1,6, caricamento chat compreso. `avvio.m4a`/`avvioorologio.m4a` **rimissati**: musica accelerata intera (rubberband, tono invariato) + le pulsazioni originali posate su ogni icona (scarto ≤2 ms). Icone, musica e aptica su **un solo orologio** (`CACurrentMediaTime` + latenza audio), niente pause in fila.
- **Scarico (iPhone, 20 ott sera)**: STRUMENTI e INTELLIGENCE (10 icone) distribuite su tutto lo scarico della musica (2,885→3,724 s), Bea sull'ultimo colpo (`Avvio.colpi`).
- **SINCRO**: da **Ricordi** (prima: Interprete) in poi (Watch: dalla 2ª icona di STRUMENTI) l'icona parte **110 ms prima** del colpo con la stessa molla più svelta (0,12 s), così arriva sul beep. Valore scelto da Alessandro sul mock.
- Watch: traccia propria `avvioorologio.m4a` con 19 pulsazioni. **Dal 20 ott sera le icone si accendono al contrario** (da Archivio a Briefing) e la barra scorre all'indietro con loro (la prossima icona sul bordo sinistro), finendo sulle prime, dove resta a riposo; raffica finale = GIORNATA a 120 ms. Parte dopo l'animazione d'apertura del Watch (0,6 s). Sfondo con la griglia dell'iPhone (passo 14). Aptica a fine gruppo. **Partitura sulla musica** (`AvvioOrologio.colpi`, misurata): prime 11 da 0 al colpo forte 2,499 s; pausa 2,6–2,8; ultime 8 su tutto lo **scarico** della musica (2,885→3,724 s, ogni 120 ms), Briefing sull'ultimo colpo. Molle 0,32 / 0,14 ÷ velocità; ogni icona parte prima del colpo del 44,5% della sua molla (lì è al 90%), così l'arrivo cade sul beep;  la musica parte al campione con play(atTime:).
- **Dal 13 nov (12.0 (14)) l'avvio è JARVIS II, versione SFUMATA** (file creato da Alessandro): iPhone/Mac `avvio.m4a` (16,6 s: click di caricamento sulle 27 icone, poi la voce; le 6 icone in alto sui suoni di caricamento del finale, `Avvio.testaVoce`); Watch `avvioorologio.m4a` ad hoc (24 click dentro la traccia sui colpi del polso, poi la stessa voce; dalla 15.0 (14) 25: anche App). Il microfono aspetta la fine della voce; tocco sul reattore, tasto Azione, complicazione, notifiche, icone = la voce sfuma (0,5 s) a icone finite e JARVIS fa quello che è stato chiesto (`Suoni.apriAvvio/sfumaAvvio/attendiFineAvvio`, `SuoniOrologio` uguali).
- I «plim» sintetici e il suono «inlinea» restano **spenti** di default (`suonoAvvio` = off).
- **Aptica** all'avvio (Core Haptics, `Aptica.swift`): **5 tocchi**, uno sull'ultima icona di ogni gruppo, in crescendo, l'ultimo (Wiretap) più pieno. Idea di Alessandro. Niente tocco per icona (sarebbe ronzio).

## 7. Chat animata (`ChatAnimata.swift`, 20 ott)

- All'avvio, se la chat ha messaggi: resta nascosta, poi **caricamento HUD con barra a linea unica** (voci: collegamento al cervello, recupero conversazione, decodifica), poi si **stampa dall'alto** con la riga ciano e i caratteri che si decodificano da simboli. Suono `chatcarica` (caratteri digitali) parte con la stampa. Chat vuota: niente.
- **Cestino › Pulisci** e **Impostazioni › Nuova conversazione**: i messaggi si ritirano **verso sinistra uno alla volta dal basso**, barra in fondo da 100% a 0% (archivio conversazione, pulizia schermo, memoria libera). Suono `chatsvuota` = carta appallottolata (Mixkit «pile of paper trash»). Aptica: tocco morbido che cala.
- Il caricamento **a tacche col mirino** resta per tutte le sezioni; la **barra a linea unica è solo della chat**.
- Watch: domanda e risposta si decodificano all'avvio e si ritirano verso sinistra al Pulisci (`TestoChatOrologio`).

## 8. Suoni (stato definitivo 20 ott)

Volumi (dal 20 ott sera, «Pieno+»): **tutto 100%** con file alzati di +4 dB col limitatore, tranne **chatcarica 70%** (invariato). File in `Untitled Project/` (il Watch li prende via membership exceptions nel pbxproj).

| Momento | File | Note |
|---|---|---|
| Click icone/reattore | `tick` | 50% |
| Click SISTEMI, cestino, rotella (Watch: Ricordi, Cronologia) | `clicktesta` | 50%, Mixkit «click menu select small» |
| Apertura di **tutte le schede** (Bea e Spesa comprese) | `scheda` | 70%; sfuma quando pronta |
| Scheda stampata | `schedapronta` | 70% |
| **Fotocamera pronta** (Occhi, Cucina, Allenatore, Profiler, **Scanner**) | `aperturacamera` | 70%, Mixkit «sci-fi interface robot click». Lo Scanner prima fa anche il caricamento da scheda |
| **Conferme** (Fatto, spunte, foto scattata, Shazam, ricordi, SOS, messaggi, prodotto trovato, applauso) | `pronto` solo su spunte verdi «Fatto» (promesse, spesa, ricordi) e **SOS** (`Suoni.fatto()`, 100%) | Tolto il 20 ott da applauso, Shazam, foto, messaggi, chiamate, dettature, prodotto trovato, fine risposta: lì solo vibrazione |
| Caricamento chat | `chatcarica` | 70% |
| Svuotamento chat | `chatsvuota` | 70% |
| `apertura` (Mixkit «interface hint») | nel progetto, **non usato** | |

Bip generati (`ascolto`) restano solo per «parli adesso»: reattore, Interprete, dettature.
Tentativi **scartati** da Alessandro: normalizzazione loudness a -18 LUFS (sentita peggio), pausa 300 ms nello Scanner, aptica UIKit per famiglia (sostituita da Core Haptics).

## 9. Aptica (`Aptica.swift`, iPhone)

Click → selezione fine · Fotocamera pronta → clack medio secco · Pronto → notifica successo · Svuotamento → continuo morbido in calo + punto fermo · Avvio → i 5 tocchi **forti** (0,9; l'ultimo 1,0 + coda di 120 ms). Vibrazioni permesse anche col microfono aperto (`setAllowHapticsAndSystemSoundsDuringRecording`). Watch: click per icona, `.directionUp` a fine gruppo, `.success` finale. Un transitorio ogni 100 ms al massimo; motore scaldato all'`onAppear`; sul Mac tace; Watch con i suoi `WKHaptic` di sempre.

## 10. Voce: silenzio

«**muto**, **stop**, **basta**, **zitto**, **Jarvis basta**» (+ taci, silenzio, fermati, stai zitto, basta così): JARVIS tace e torna in attesa **senza rispondere**, anche se lei sta parlando con un'altra persona. `Jarvis.eSoloSilenzio` (iPhone/Mac, in `interrottoAVoce`, `instrada`, `fraseSentitaMac`) e `JarvisOrologio.eSoloSilenzio` (Watch). Frasi brevi (≤6 parole) fatte solo di quelle parole; «basta con la musica» resta un comando.

## 11. EDITH — solo difesa

Voce in SISTEMI, icona occhiali. Servizi gratuiti/senza chiave. **9 strumenti**, tutti nel cervello e con scheda in `Edith.swift`:
Porte · Fughe · Link · Domini · Password (SHA-1 on-device) · **Azienda** (VIES) · **IBAN** (MOD-97 + ABI) · **Numero** (prefissi) · **Reputazione** (Serper). A voce funzionano anche sul Watch.

**Instant Kill** (idea di Alessandro, in standby): modalità difensiva «si tolgono le chiavi, non si attacca». Proposta a 3 livelli: Allerta (controllo completo), Blindatura (cervello risponde solo al suo iPhone, rotazione chiavi, avviso a Matteo), Protocollo (link diretti a Trova iPhone, ID Apple, Google, GitHub, Instagram, banca; salvataggio log). Attivazione voce + Face ID. Niente contrattacco (615-ter c.p.).

## 11b. LiDAR (`Lidar.swift`, 20 ott)

RoomPlan (Apple) per la cattura, con numeri dal vivo (pareti, m², altezza); poi RoomBuilder e risultato di JARVIS: **Pianta** (Canvas ciano, misure per parete, porte arancio, finestre), **3D** (USDZ parametrico in SceneKit a fil di ferro che ruota), **Archivio** (Documenti › LiDAR, `archivio.json`). Misure, capienza indicativa 1,2 persone/m² (DM 19/08/1996, sale da ballo), Salva/Condividi (PNG + USDZ)/Chiedi. Voce: «scansiona la stanza», «LiDAR», «planimetria». Solo iPhone Pro; sul Mac mostra l'archivio.

## 11c. Build 21 e comandi vocali (21 ott)

- **Dialogo**: microfono spento solo durante l'avvio (`avvioInCorso`); a «SISTEMI IN LINEA» si apre l'ascolto, e dopo ogni risposta torna ad ascoltare da solo come nell'ultima versione buona. Fix: a fine risposta niente `setActive(false)` mentre riparte il microfono dell'attesa; riserva in `Richiamo.accendi` (`setActive(true)`). In LiDAR il microfono resta acceso (voluto da lui).
- **Comandi nuovi** (`ComandiVocali.swift`, parametro `dentro:`): LiDAR «fine scansione», «quanto è grande?», «quante persone ci stanno?», «salva», «mostrami il 3D» (eseguiti da `VistaLidar` via `jarvis.azioneLidar`); Sentinella «Jarvis, chi è passato?», «Jarvis, schermo nero», «Jarvis, spegni la Sentinella»; Wiretap «Jarvis, fai il verbale» / «fine riunione»; ovunque «traduci in inglese» (Interprete già sulla lingua, anche sul Watch).
- **Comandi per ogni sezione** (21 ott, pomeriggio): Allenatore e Interprete hanno ora un loro `OrecchioComandi` («Jarvis, …»): Allenatore fine serie, quante ripetizioni, postura, pausa/riprendi, azzera, conta mani/ginocchia/busto, cambia fotocamera; Interprete ascolta me/lui, passa al francese, cambia lingua, ripeti, turni automatici/manuali (l'orecchio è acceso solo tra un turno e l'altro; nel turno del signore una frase «Jarvis, …» è un comando, non si traduce). Allenatore: con l'orecchio acceso la voce usa playAndRecord, non playback. Comandi rapidi dalla schermata (`.rapido`): «scrivi il diario», «ho bisogno di parlarti», «cosa cucino?», «registra la riunione» (Wiretap che parte già). «Che canzone è?» resta al cervello (riconosci_musica).
- **GitHub**: `github_scrivi` resta com'è (scrive anche su main, chiede conferma): deciso da lui il 21 ott, lo usa con cautela.
- **Lista da stampare**: `docs/comandi/COMANDI-JARVIS.pdf` (sorgente `.html` accanto): da aggiornare a ogni comando nuovo.
- Il battito di mani e il controllo dell'impronta vocale solo col rumore: lasciati così, per sua scelta.

## 11d. MARK XI (11.0, 3 nov) — come ci si muove
- **iPhone/Mac**: click wheel sulla corona (dito sull'anello; ologramma dell'icona in alto nel reattore, tocco = apre); lente e click del Dock in alto (sul Mac anche col puntatore); le sezioni restano aperte (fino a 10) in un contenitore sopra JARVIS: swipe su dalla fascia poco sopra la barretta di iOS, come iPhone (pagina attaccata al dito; sollevata piano e ferma = vibrazione e pagine olografiche a metà pagina da sfogliare; lanciata = AGGANCIO, vola dentro il reattore a tempo col suono), bordi destro/sinistro = la sezione accanto (anche due dita sul trackpad del Mac). Tutte restano vive dietro (anche Studio e Social); fotocamera e microfono dietro in pausa, davanti riprendono da dove erano; il Wiretap dietro continua a registrare. La tendina PROTOCOLLI scende dall'alto come prima (titolo e centro del reattore).
- **Polso**: la barra delle icone solo col dito (ologramma nel reattore; dal 5 nov la corona non comanda più le icone, il signore: «avevo sbagliato io»); con la ruota viva il microfono d'attesa è spento, si riapre spenta la ruota. Nelle sezioni la corona per le pagine e, toccate, per le righe di lato (ore del Meteo, foto della chat). Sul polso niente sezioni dietro (watchOS).
- **AGGANCIO** (dal 4 nov, 11.0 (2)): lo stile ORIGINE · AGGANCIO II del mockup (diaframma e anelli giroscopici, poi il laser di AGGANCIO II con scintille a vortice, staffe che diventano un rombo, mirino, lampo e battiti), prospettiva della pagina come il mockup, tutto spento a 1,1 s.
- **Foto** (dal 4 nov, 11.0 (2)): la ricerca usa l'analisi di tutta la galleria (IndiceFoto, una volta sola, poi le nuove; conto a schermo), il dizionario italiano delle 1.303 categorie di Apple (DizionarioFoto) e gli album di Apple per selfie, screenshot, preferite e ritratti.
- **Ologrammi delle sezioni** (dal 4 nov, 11.0 (3), mockup v247): Cuore (il cuore che batte al ritmo di adesso, l'anello 40-180 con oggi, adesso e a riposo), Meteo (il cielo di adesso con la rosa dei venti), Foto (il pannello dell'analisi con la foto letta dal laser e le cose trovate; le parole capite sotto il campo; i risultati nuovi col laser); al polso Cuore e Meteo in piccolo. `OlogrammiSezioni.swift` è di iPhone e orologio insieme (nell'elenco dei file condivisi del progetto).
- **Frequenza**: tutte le animazioni al massimo dello schermo: 120 Hz su iPhone e Mac (anche Trainer, Traccia, Occhi, Vitals, Satellite), 60 Hz sull'orologio. Solo la ripresa LiDAR resta a 60 (ARKit). Dal 4 nov le sezioni dietro fermano le loro animazioni (e la fotocamera della Guida di Ricordi) e davanti ripartono; Studio e Social no (pagina web).
- **Aperture a voce** (dal 4 nov, 11.0 (3)): quando JARVIS apre Studio, Social, Occhi o l'Interprete, la sezione davanti va dietro viva (non si chiude); si chiude solo quello che sta sopra a tutto (tendina, tastiera, SISTEMI, pagina web, fotocamera di sistema). Una sezione che va dietro chiude il suo foglio di iOS (Dossier di SATELLITE, visore delle foto, Registro…). Una richiesta nuova a Studio o Social già davanti: la pagina scende e risale con la richiesta (scelta A). «Jarvis, chiudi» chiude anche Studio e Social. «Jarvis, apri il meteo» col Meteo già davanti: resta fermo.
- **Le sezioni a voce** (dal 4 nov, 11.0 (3), mockup v249 › A VOCE): «Jarvis, sezioni aperte» (le pagine olografiche, come sollevata piano col dito), «Jarvis, quella di prima» (torna davanti quella di prima), «Jarvis, chiudi il meteo» (qualsiasi sezione per nome, anche dietro), «Jarvis, mettila da parte» (AGGANCIO nel reattore, resta dietro), «Jarvis, chiudi tutto» (tutte, anche quelle dietro). Valgono anche dai microfoni di Wiretap, Sentinella, Interprete, Trainer, Profiler e Scanner (lì JARVIS non parla, vibra). JARVIS dice qualcosa solo se non si vede («Sezione Meteo chiusa, Sir.», «La sezione Meteo non è aperta, Sir.», «Nessuna sezione aperta, Sir.»). Riconoscimento: `ComandoVocale.navigazione` e `nomeSezione` (ComandiVocali.swift, in comune con l'orologio, dove vanno al cervello come prima); esecuzione: `ContentView.comandoSezioni` e `StratoSezioniVista` (le stesse animazioni del dito).
- **Niente si perde** (dal 4 nov, 11.0 (3)): il Wiretap chiuso da fuori (pagine olografiche, «chiudi tutto», per nome) fa come il suo «Chiudi» (con testo parte il verbale) e all'undicesima sezione non si chiude mai da solo. LiDAR: alla ✕ (e a «Modalità») con una scansione non salvata «SALVARE LA SCANSIONE?» uguale allo Studio (`FoglioSalva` in SchedeSignore.swift); chiusa in un altro modo si salva da sola; ARCHIVIO con ELIMINA › CONFERMA (3 s). Messaggi e Confidente tengono la bozza (file protetto sul telefono, `Bozze` in Comunicazioni.swift); «Cancella» nel Confidente.
- **Richieste nuove sul posto** (strada B, dal 4 nov sera, 11.0 (3), mockup v253): Ricordi, Browser, SATELLITE e LiDAR già aperti, davanti o dietro, e una richiesta nuova a voce («portami al luogo», «video di…», «come arrivo da Bea?», «metro laser»): la sezione torna davanti (0,38 s) e la fa lì, senza riaprirsi (`ContentView.richiestaSulPosto` › `.jarvisRichiestaSezione`). LiDAR con una scansione non salvata chiede prima «SALVARE LA SCANSIONE?»; la frase del modo la dice LiDAR quando parte. Il Browser dietro non prende più le frasi a voce (vanno a JARVIS). «Cerca…» da solo è di JARVIS; «cerca su Google…» o «googla…» aprono il Browser da ovunque e cercano lì (mockup v254).
- **Ologrammi nuovi** (dal 5 nov, dopo la 11.0 (3), mockup v261): Diario (il libro di oggi, la penna di luce, l'umore di 7 giorni), Sonno (la luna e l'anello delle fasi), Briefing (il quadrante delle 24 ore con alba, tramonto, adesso e impegni), Spesa (il carrello, i cubi che cadono dentro), Serata (l'anello dei soldi in «Da dove arrivano i soldi»), Bea (la sua foto in ologramma: Vision ritaglia la persona, salvata solo sul telefono). Al polso in piccolo tutti tranne Bea. `OlogrammiNuovi.swift` (iPhone e orologio), `OlogrammaBea.swift` (iPhone).
- **Le tre prove di ogni ologramma** (dalla 11.0 (6), mockup v262–v265): Diario (ELICA, RILIEVO, ORBITA), Sonno (LETTO, dal v266 al posto di ONDA; CICLI, NOTTI), Briefing (RADAR, GLOBO, PISTA), Spesa (CASSA, SCAFFALE, ANELLO), Serata (FLUSSO, TORRI, REATTORE), Bea (PUNTI, LINEE, VETRO e, dal v266, SCUDO: quattro chip): si scelgono con le chip sotto l'ologramma, la scelta resta (`@AppStorage` «oloProva.<sezione>») e va al polso nel contesto dell'orologio («oloProve»), dove la riga della sezione mostra la stessa prova in piccolo (46 punti, senza scritte né dita). Il dito di lato gira (con lo slancio), il tocco su un elemento apre il riquadro (in Spesa il tocco spunta la voce, come nella lista). File: `ProveOlo.swift` (il motore, `ProveOloVista`, `ProvaOloPiccola`) e `ProveDiario/Sonno/Briefing/Spesa/Serata/Bea.swift`, tutti anche dell'orologio. Gli ologrammi della v261 (`OlogrammaDiario`, `OlogrammaNotte`, `OlogrammaGiornata`, `OlogrammaSpesa`, `OlogrammaSoldi`, `OlogrammaBea`) restano nel codice ma non si usano più.
- **Click wheel** (dalla 11.0 (6)): l'ologramma dell'icona nasce con la GRIGLIA (`NascitaGriglia` in OlogrammiNuovi.swift, iPhone e polso) e l'icona è tagliata dalle righe di scansione (`RigheIcona`). Dal v266: nascita a 1,5× (GRIGLIA 0,31 s), appena la ruota arriva sull'icona; mentre gira tutto tenue (icona 20%), l'anello e la luce piena solo quando nasce.
- **Messaggi, Email, Confidente** (dal v267, 11.0 (6)): BOLLE (i messaggi di JARVIS come fumetti su un'elica), SMISTA (la casella come pila di lastre con le PRIORITÀ in alto; anche al polso), BILANCIA (la chat incollata sui piatti, il cuore di oggi nel perno). File: `ProveMessaggi.swift`, `ProvePosta.swift`, `ProveConfidente.swift`; la vista per un ologramma solo è `OloSingolaVista` (polso: `OloPiccolaVista`).
- **Avvio, la chat** (dal v266, 11.0 (6)): il caricamento HUD parte sul colpo dell'ultima icona (Bea), poi la stampa; le icone e la musica come prima.
- **Aperture** (dal 5 nov): tutte le sezioni in 0,45 s, iPhone e polso (`Apertura` in SchedeSignore.swift, `AperturaPolso` in SchedeOrologio.swift); dalla 11.0 (6) caricamento 0,28 s, stampa 0,32 s, dissolvenza 0,25 s.
- **Swipe su** (dalla 11.0 (6)): parte senza scatto; le pagine accanto si intravedono dal 18% dell'altezza, alla pausa oltre il 28% si completano con vibrazione e suono.
- **Icone in alto come il Dock** (dal 5 nov): il primo tocco le ingrandisce, il tocco sull'icona grande la apre; alzando il dito non si apre niente.
- File: `RuotaCorona.swift`, `OlogrammaRuota.swift`, `LenteDock.swift`, `StratoSezioni.swift`, `NavigaSezioni.swift`, `FotoLocali 2.swift`, `DizionarioFoto.swift`, `OlogrammiSezioni.swift`, `OlogrammaFoto.swift`; al polso `RuotaPolso.swift`, `OlogrammaPolso.swift`, `RigaCorona.swift`. Dettagli nel registro delle build (11.0 (1), (2) e (3)).

## 11e. JARVIS su Supabase e sul codice, per gradi (progetto approvato dal signore il 4 dic 2026)

L'idea è di JARVIS stesso (4 dic, 01:57): «pieni poteri no, per gradi e sempre col suo sì».

**Già prima:** sul database solo lettura (`supabase_stato`, `supabase_log`, `supabase_query`); scrive solo nelle sue tabelle (note, memoria, diario, spesa, Bea, ricordi) coi suoi strumenti.

**Grado 1 — i dati delle serate (cervello v249, `supabase_scrivi`)**
- Tabelle e colonne che può aggiungere o modificare: `serate` (nome, data, capienza_max, traguardo), `prezzi_serata` (prezzo, per serata), `voci_spesa` (spese della serata: categoria, nome, importo, ordine), `bar_prodotti` (nome, categoria, unità, contenuto, formato, costo, scorta minima, attivo, ordine, nota), `bar_carichi` (data, prodotto, confezioni, costo, fornitore, nota).
- Fuori: cassa e ingressi contati (`chiusure_cassa`, `ingressi`, SumUp), profili e permessi, `persone_dentro` della serata, tutte le tabelle di JARVIS. Niente cancellazioni, niente struttura (tabelle, colonne, funzioni): quelle restano a Claude Code.
- Sempre in due tempi: la prima chiamata dà l'anteprima («serata del 13: prezzo 15 → 20»), JARVIS la dice e chiede il sì; solo col sì nel messaggio dopo (entro 5 minuti, valori identici) scrive. La stessa chiamata rifatta nello stesso turno non passa.
- Ogni scrittura si segna in `jarvis_modifiche_db` (prima e dopo); «annulla l'ultima modifica» la rimette com'era, anche lei col sì (entro 24 ore; se la riga nel frattempo è cambiata, non la tocca). L'unica cancellazione possibile è togliere una riga che JARVIS stesso aveva aggiunto, per annullarla.
- Le modifiche alle serate e alle spese finiscono anche nel `registro` dell'app Discosizer (trigger già esistenti).

**Grado 2 — il codice**
- **2A (cervello v250, pubblicato il 4 dic):** il codice lo scrive solo su un ramo suo (`jarvis/…`, creato dal ramo di Xcode), mai su quello di Xcode; i documenti `.md` come prima. Il controllo di compilazione parte solo con `controlla=true` all'ultima scrittura (il `[compila]` lo mette il cervello). Cervello (`supabase/`), controlli (`.github/`), regole di Claude (`.claude/`, `CLAUDE.md`) e progetto Xcode non li scrive.
- **2B (cervello v251, `github_controllo`):** «com'è andato il controllo?» → verde, rosso, in corso o annullato, da quanto; se è rosso gli errori e i warning con file e riga. Il controllo Compila li scrive come annotazioni (al massimo 10 + 10, più la riga «Risultato: N errori, M warning»). Repository pubblico: si leggono senza permessi; privato: il token di JARVIS deve avere Actions e Checks in lettura.
- **2C (cervello v251, `github_porta`):** porta un ramo `jarvis/…` sul ramo di Xcode, in due tempi come il grado 1 (anteprima → sì entro 5 minuti). Solo se: il controllo dell'ultimo commit del ramo è verde, il ramo contiene già tutto il ramo di Xcode, non tocca file protetti, sul ramo di Xcode non c'è un controllo in corso (un push lo annullerebbe), Version e Build sono uguali su tutti i target. Fa un commit sopra il ramo con la build +1 su tutti i target e sposta il ramo di Xcode in avanti veloce (mai forzato); poi il signore fa Pull + Archive come sempre. Il Pull in Xcode resta suo.

## 11f. Sezione WORKSHOP (prima «App»; MARK XV, 12 dic 2026)

**13 dic, il signore: «la sezione app forse sarebbe meglio si chiamasse workshop»** (15.0 (14)): il nome che si vede è Workshop ovunque
(iPhone, Mac, orologio, scheda della 3V, ologramma «ORBITA · WORKSHOP», caricamento «workshop in linea», «Non raggiungo il workshop»,
«La trova nel Workshop»), a voce «apri il workshop» (anche «apri app»). Restano uguali il tipo APP dentro la sezione e i nomi interni
(funzione `jarvis-app`, tabelle `jarvis_app…`, file `SezioneApp.swift`, `.app`). Mockup: «JARVIS Workshop» e MARK XV.

Il signore (11-12 dic): «siti web, e-commerce, mini siti, portfoli… mini app dove gli descrivi l'app e lui te la crea». Mockup approvato:
MARK XV (sezione App) e la pagina «JARVIS App» (`/home/claude/app-mock`, pagina costruita da `costruisci.py`, portata in MARK XV da `porta-main.py`).
- **Dove sta:** la prima icona in alto (la bacchetta). Funzione `jarvis-app` su Supabase, **a parte dal cervello** (che non cambia): tabelle
  `jarvis_app` (i progetti), `jarvis_app_versioni` (il codice di ogni versione), `jarvis_app_dati` (i dati delle app, che usano anche JARVIS a voce),
  `jarvis_automazioni`. Costi in `jarvis_consumi` col servizio «app» (anche nella sezione Costi).
- **Costruire:** Sonnet scrive un file solo (HTML per app, siti, negozi, portfolio; Python per i programmi), circa 0,05–0,15 $ e un minuto;
  «Stanotte» (o un lavoro lungo) lo costruisce il giro delle 3 (pg_cron `jarvis-app-notte`). A fine lavoro la notifica «Pronta».
- **Colori:** gli strumenti (APP, programmi) coi colori di JARVIS; quello che va fuori (siti, negozi, portfolio) coi colori suoi.
- **Pezzi:** 1 tabelle e funzione (12 dic) · 2 la sezione in Swift, 15.0 (10) · 3 l'app aperta a schermo pieno, 15.0 (11) (VOCE · MODIFICA ·
  VERSIONI · PUBBLICA · CODICE, voce dentro le app col modello veloce: scelta B; pubblicazione su GitHub Pages, repository
  `matteocosta1.github.io`, scelta del signore 12 dic) · 5 orologio e tab, 15.0 (12) · 6 automazioni e AVVIA, 15.0 (13).
- **PUBBLICA va solo per siti e portfolio** (15.0 (14), il signore: «SI»): le APP coi dati restano in JARVIS (online si aprirebbero
  vuote e non salverebbero niente), i negozi andranno su Shopify, i programmi girano su GitHub: JARVIS dice il motivo; la funzione risponde 409.
- **Orologio e tab (15.0 (12)):** si crea a voce anche dal polso (icona App prima di Social, `AppOrologio.swift`: dettatura dell'orologio,
  gratis) e dalla scheda della 3V (CREA A VOCE, la stessa forma delle altre schede). Il tipo, il nome e il lavoro lungo li capisce la funzione
  (`crea` con `auto: true`, la stessa logica del CREA dell'iPhone); le automazioni rispondono 409 finché non arriva il loro pezzo.
  Il modello del progetto e la bacchetta stanno in `ModelloApp.swift`, condiviso con l'orologio insieme a `OlogrammiApp.swift`.
- **Automazioni (15.0 (13), scelta del signore 14:01: passi fissi + programmi):** la frase («ogni giorno alle 9 controlla gli ordini di
  Denim e avvisami») diventa un orario (capito dal codice, ora di Roma) e dei passi fissi scritti una volta dal modello veloce (~0,0002 $):
  `sito` (risponde? è cambiato?), `dati` (una sua app: elementi nuovi?), `chiedi` (il modello veloce coi dati letti, ~0,0002 $ a giro),
  `programma` (avvia un suo programma), `avvisa` (la notifica). Un passo con «se» falso ferma il giro: niente notifiche a vuoto. Quello che i
  passi non sanno fare diventa un programma (l'officina lo scrive, ~0,01–0,05 $). Quello che JARVIS non vede (la posta) lo dice col motivo.
  Il giro: pg_cron `jarvis-app-auto` ogni minuto guarda nel database e chiama la funzione solo se una deve partire. Nell'app: la riga con
  l'orario e la prossima volta, la leva; toccata, l'ultimo giro e sotto ELIMINA › CONFERMA (3 s, come Studio, Satellite e Lidar;
  15.0 (14), azione `auto_elimina`: gli avvii già fatti restano nei costi).
  Gli orari capiti (13 dic, uguali in funzione, iPhone e mockup): ogni ora / giorno / settimana / mese, anche «tutti i giorni», «tutte le
  sere», «tutti i lunedì»; «alle 9 e mezza» 9:30; senza ora mezzogiorno 12, mezzanotte 0, mattina 8, pomeriggio 15, sera 20, notte 3,
  se no 9. «Ogni 2 ore», «ogni 3 giorni»: JARVIS dice subito che non lo sa ancora fare (gratis, prima del modello). Un'automazione la
  prende un giro solo (anche se due si sovrappongono); «nuovi» guarda gli ultimi 2.000 elementi dell'app.
- **VOCE dentro un'app (limiti, 13 dic):** dati + codice oltre 250.000 caratteri: la voce non parte (sopra i 100.000 token Haiku costa ×5);
  una risposta tagliata (troppi dati da riscrivere) lo dice. I dati toccati col dito si salvano anche chiudendo subito, con due nuovi
  tentativi se la rete non risponde, e prima di una frase a voce.
- **AVVIA (scelta del signore: repository privato):** il programma gira su GitHub nel repository privato `Matteocosta1/jarvis-programmi`
  (workflow «Avvia», Linux leggero `ubuntu-slim`, 0,002 $ al minuto dei gratis del piano; `.jarvis/esegui.py`). JARVIS scrive
  `richieste/<avvio>.json` (l'avvio e una chiave usa e getta, niente codice né file); il runner chiede il codice e i link firmati dei file
  della cartella dell'Archivio (prima riga del programma `# CARTELLA: …`, se no `programmi/<id>`), lo fa girare in `archivio/`, rimette i
  file nuovi o cambiati e manda il registro; poi la richiesta si cancella (`[skip ci]`). Tabella `jarvis_avvii`. Provato: ~30 s di attesa
  su GitHub, poi il programma; 1 minuto a avvio.
- **Strumenti nelle app (15.0 (15), 13 dic, il signore: «prepara»):** window.JARVIS (`PonteApp.swift`): scansiona, excel, web, promemoria,
  gratis; le regole dell'officina li insegnano alle APP nuove (non a siti e portfolio). Dettagli nel registro.
- **A voce (15.0 (16)):** «apri / vai al / chiudi il workshop» senza cervello, anche al polso. Dentro: «crea …» (anche «crea stanotte …»),
  «stanotte creami …» (col verbo), «dammi delle idee» (le dice), «costruisci ora / fallo ora <progetto>», «apri <progetto>» (nome intero,
  posizione «la seconda», parole del nome; con più progetti chiede quale; il nome di una sezione resta la sezione). Dentro un progetto
  «‹ Workshop» o «Jarvis, torna» tornano all'elenco.
- **Elimina (15.0 (17)):** lo swipe a sinistra sulla riga di un progetto, poi CONFERMA nel riquadro (3 secondi, poi ELIMINA); online esce anche da GitHub Pages; no se si costruisce, se gira o se un'automazione lo usa. Solo iPhone (sul polso le carte non si toccano).
- **Da fare (13 dic, il signore: «lo faremo, per ora basta così»):** (a) ~~strada 1~~ fatta nella 15.0 (15); mockup in MARK XV e «JARVIS Workshop»
  (13 dic): `window.JARVIS` nelle app con `scansiona()` (scanner a schermo pieno con la X nel cerchio, solo iPhone), `excel(nome, colonne, righe)`
  (file .xlsx vero, € col punto delle migliaia e riga Totale; nell'iPhone «Condividi» di iOS), `web(url)` (lettura tramite `jarvis-app`),
  `promemoria(testo, quando)` (notifica di iOS anche ad app chiusa). App d'esempio: Dispensa, Lavori (EXCEL), Inventario PC (seriali).
  Orari predefiniti confermati: pomeriggio 15:00, notte 3:00. (b) **Potenziamenti proposti** (13 dic, da scegliere): 1 contatti e visite dei
  siti · 2 dominio suo · 3 negozio che incassa (Stripe a vendita o Shopify) · 4 file dal telefono ai programmi · 5 più orari (ogni 2 ore,
  ogni 15 min, lun–ven, 1° del mese) · 6 automazioni che preparano file · 7 app condivise (Bea, Matteo) · 8 intelligenza dentro le app ·
  9 scanner che legge il testo · 10 app sul polso · 11 DUPLICA. Priorità proposte: 5, 7, 8, 1. Ordine di lavoro: lui sceglie → mockup →
  suo sì → una build sola con la strada 1 → test un pezzo alla volta.

## 12. Lavori in sospeso

1. **Build 16**: in upload il 20 ott mattina. Avviso Xcode «CFBundleVersion 15 vs 16»: i tre target risultano a 16, probabilmente avviso vecchio; se l'upload fallisce, Clean Build Folder e ricontrollare Build Settings › Current Project Version.
2. **Test della build**: «Jarvis, muto» mentre parla con qualcuno; avvio con pulsazioni e i 5 tocchi; chat che si carica/svuota; Scanner; Watch.
3. **Costi**: verificare dopo un giorno quanto ha risparmiato la cache da 1 ora. Idee non applicate: strumenti a gruppi (rischio piccolo), meno Opus (**no**, vuole l'intelligenza intatta).
4. **Instant Kill**: quando lo chiede lui.
5. **Tocco d'aiuto di Bea**: completare con lei (tasto Azione, mappa nella schermata allarme; mockup in `docs/bea`).
6. Mock completo pubblicato (artifact «JARVIS Mark VII») con avvio, chat, sezioni e tutti i suoni: ricostruirlo solo se serve, è fedele all'app.

## 13. Note operative

- Siti suoni: **Pixabay** (gratis), **Mixkit** (gratis), Zapsplat (registrazione), Freesound (licenze varie), ElevenLabs Sound Effects (crediti). Tutti i suoni scelti sono di Mixkit/Pixabay.
- Suoni: li manda lui; io taglio silenzi, pareggio e converto in m4a. Non cambiare file o volumi senza che lo chieda.
- Modello: su Max 20x può capitare l'auto-switch; non è un bug del progetto.
- Chat lunghe rallentano: una chat per sessione/argomento, dossier aggiornato a fine sessione.
- **File chiave**: `supabase/functions/jarvis/index.ts` (cervello) · `supabase/functions/jarvis-systems/index.ts` · `Untitled Project/`: `Jarvis 2.swift`, `ContentView 2.swift`, `Suoni.swift`, `Aptica.swift`, `ChatAnimata.swift`, `Edith.swift`, `Orecchio.swift`, `SchedeSignore.swift` (CorniceScheda), `SchedaScanner.swift`, `Bea.swift`, `SchedeDaily.swift`, `Occhi.swift` · `JarvisOrologio Watch App/`: `VistaOrologio 2.swift` (SuoniOrologio, avvio, TestoChatOrologio), `JarvisOrologio 2.swift`, `SchedeOrologio.swift`, `BeaOrologio.swift` · `docs/edith`, `docs/costi`, `docs/bea`, `docs/mac`.

---

*Per ripartire: allega questo file e di' «continuiamo JARVIS». Gusti, persone e decisioni sono nella memoria dell'account.*

- **5 nov sera · swipe su lento = la PILA, come l'App Switcher di iOS** (11.0 (6), mockup v268 approvato «identico»): sezioni aperte in ordine d'uso (la più recente davanti a destra), pagina al 68,3% al centro, la precedente sporge di 0,198 pagine, icona e nome sopra ogni pagina, vetro olografico con trasparenza dinamica (al centro si legge, le altre trasparenti), dietro JARVIS sfocato; dito di lato scorre, in su chiude, tocco apre, tocco fuori torna a JARVIS; da JARVIS le pagine entrano da sinistra.
