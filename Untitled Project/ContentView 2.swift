import SwiftUI
import Combine
import AVFoundation
import QuartzCore
import UIKit
import UniformTypeIdentifiers

/// Le schede delle icone della corona.
/// Le ultime righe di stato del menu SISTEMI, ricordate sul telefono: all'apertura si vedono subito, poi si aggiornano.
enum MemoriaSistemi {
    static func leggi() -> [String: String] {
        // le scritte d'errore salvate dalla build 11 non si mostrano più: solo dati veri
        (UserDefaults.standard.dictionary(forKey: "statoSistemi") as? [String: String] ?? [:]).filter { !$0.value.contains("raggiungibile") }
    }
    static func salva(_ stato: [String: String]) { UserDefaults.standard.set(stato, forKey: "statoSistemi") }
}

enum SchedaApp: String, Identifiable {
    case diario, sonno, cuore, briefing, meteo, email, spesa, shazam, foto, serata, messaggi, telefono, bea
    case github, supabase, archivio, costi, edith
    case scanner
    case satellite                                  // build 23: INTELLIGENCE › SATELLITE
    case musica                 // build 23: MUSICA, dall'icona in alto prima di SISTEMI
    case app                    // 15.0 (10): APP, la prima icona in alto (la bacchetta): crea app, siti, negozi, portfolio, programmi
    case obiettivi              // 15.0 (35): OBIETTIVI, la seconda icona in alto (il mirino): le ricerche che JARVIS porta avanti da solo
    var id: String { rawValue }
}

struct ContentView: View {
    @EnvironmentObject var jarvis: Jarvis
    @ObservedObject private var comandi = Comandi.condiviso
    @AppStorage("ascoltaApertura") private var ascoltaApertura = true
    @State private var testo = ""
    @State private var mostraImpostazioni = false
    @State private var mostraBrowser = false
    @State private var aperturaPagina: AperturaPagina?   // MARK X: STUDIO e SOCIAL, la pagina del mockup (icone in alto, voce, Occhi)
    @State private var chiediPulizia = false
    @State private var sorgenteFoto: UIImagePickerController.SourceType?
    @State private var sceltaFile = false            // 6 dic · FILE: il selettore dell'app File (fotocamera › Allega un file)
    @State private var primaApertura = true
    @State private var avvioRimandato = false        // 14 nov: l'app svegliata dietro (dal polso, da una notifica): l'avvio aspetta che lei la apra
    @State private var ascoltaDopoAvvio = false      // l'ascolto all'apertura parte a sequenza finita: col microfono aperto l'iPhone abbassa l'altoparlante (e il Mac registrerebbe la musica)
    @State private var acceso = false            // sequenza di avvio: le icone si accendono una dopo l'altra
    @State private var regiaChat = RegiaChat()     // la chat che si carica all'avvio e si svuota col cestino (ChatAnimata.swift)
    @State private var sottotitolo = ""                  // AVVIO SISTEMI all'avvio, poi SISTEMI IN LINEA e la MARK (ScrittaAvvio)
    @State private var testaArrivate = 0         // MARK X: quante icone in alto sono già arrivate (da destra, una alla volta, a tempo con l'avvio)
    /// 20 nov · avvio SINGOLO: quando è partita la voce d'avvio (lo zero dell'avvio olografico delle icone in alto); nil = scena spenta.
    @State private var avvioOlo: Date? = nil
    /// Avvio SINGOLO interrotto (voce sfumata prima della fine): da qui la scena si spegne tremolando invece di sparire di colpo.
    @State private var oloSpegni: Date? = nil
    /// Le icone in alto entrano al posto dell'ologramma (di colpo, col lampo), anche quelle che arrivano tutte insieme a voce sfumata.
    @State private var oloStile = false
    @State private var bagliore = false          // MARK X: a «SISTEMI IN LINEA» il titolo prende un leggero bagliore bianco, poi resta fermo
    @State private var iconaAttiva: Int?         // scorciatoia in corso: pulsa finché JARVIS non ha finito
    @State private var scegliLingua = false       // icona Interprete: scelta della lingua
    @State private var nomeAvvio = ""             // NOMI (27 dic): la sezione che si è accesa con l'ultimo click, scritta accanto ad AVVIO
    @State private var cuffieInVista = false      // le cuffie accanto alla MARK: quando la MARK è scritta
    @State private var mostraVitals = false
    @State private var mostraConfidente = false
    @State private var mostraRicordi: VistaRicordi.Scheda?
    @State private var guidaRicordi = false          // build 22: TRACCIA con la Guida già accesa («portami al luogo»)
    @State private var salvaRicordi = false          // build 22: TRACCIA salva subito il posto dove si trova («ricorda questo luogo»)
    @State private var mostraSentinella = false
    @State private var mostraWiretap = false
    @State private var mostraLidar = false            // STRUMENTI › LiDAR: la scansione della stanza
    @State private var mostraProfiler = false
    @State private var mostraSistemi = false        // il menu SISTEMI in alto: GitHub, Supabase, Archivio
    @State private var statoSistemi: [String: String] = MemoriaSistemi.leggi()   // la riga di stato sotto ogni voce del menu: le ultime lette, subito
    @State private var scheda: SchedaApp?          // le schede delle icone: Diario, Sonno, Cuore, Meteo, Spesa…
    @State private var aiutoBea: AiutoBea?          // il Tocco d'aiuto di Bea: schermata a tutto schermo
    // build 22: la tendina PROTOCOLLI, giù col dito dalla parte alta di JARVIS (titolo e reattore), su per mandarla via
    @State private var tendinaAperta = false
    @State private var tendinaTrascina: CGFloat = 0      // di quanto la sta tirando il dito (in giù da chiusa, in su da aperta)
    @State private var altezzaTendina: CGFloat = 640     // misurata appena la tendina c'è
    @ObservedObject private var protocolli = Protocolli.condiviso
    /// MARK XVI: il palco (icone, cerchi, ruota, dita). In @State e non osservato: si ridisegnano solo le sue viste, mai tutta la schermata.
    @State private var palco = PalcoIcone()
    /// MARK XI: la click wheel della corona, dentro il palco.
    private var ruota: RuotaCorona { palco.ruota }
    @State private var rettCorona: CGRect = .zero              // la corona sullo schermo (coordinate globali), per sapere se il dito è sull'anello
    @State private var tiroCorona = false                      // il dito tira giù la tendina dalla corona (le icone, i cerchi e la ruota sono del palco)
    @State private var dock = LenteDock()
    /// MARK XI: le sezioni aperte (fino a 10), nel contenitore sopra JARVIS al posto delle schermate di iOS.
    @StateObject private var pila = PilaSezioni()
    @State private var naviga = NavigaSezioni()                // i gesti fra le sezioni (letti solo dal contenitore)
    @State private var ultimaDavanti: UUID?                    // 13.7: l'ultima sezione stata davanti (al centro della tab PAGINE)
    @State private var pilaCopre = false                       // una sezione è davanti del tutto: JARVIS sotto si ferma (jarvisCoperto)
    @State private var riprendo: Sezione?                      // la sezione che torna davanti da dietro (non una richiesta nuova)                      // MARK XI: la lente del Dock in alto (anche lei non osservata qui)
    @State private var giroDavanti: [UUID] = []                // le sezioni state davanti, dall'ultima: «Jarvis, quella di prima»
    @State private var modoTestata: ModoCorona?                // il dito sulla testata: scorre sul Dock (.ruota) o tira giù la tendina
    @State private var turnoRichiamo = 0                       // 5 nov: il richiamo si riaccende a discesa della sezione finita
    private enum ModoCorona { case ruota, tendina }
    @Environment(\.scenePhase) private var scena

    /// Il richiamo «Jarvis» resta in ascolto ovunque nell'app (schede, Occhi, Cucina, Impostazioni, SISTEMI, Browser, LiDAR…),
    /// tranne dove il microfono serve già a qualcun altro: Interprete, Allenatore, Sentinella, Wiretap, Shazam, La mia voce,
    /// e (per ora) Profiler e Scanner. App in secondo piano: spento, tranne se un dialogo è in corso (11 nov, #16: finisce lui).
    private var schermoLibero: Bool {
        // 11 nov (#16): fuori dall'app il microfono resta acceso solo finché il dialogo continua (poi JARVIS lo richiude)
        let inPrimoPiano: Bool = scena == .active || jarvis.dialogoPuoContinuareFuori
        let micLibero: Bool = jarvis.interprete == nil && !jarvis.allenatore && !jarvis.micOccupato && !mostraSentinella && pila.voce(.wiretap) == nil   // MARK XI: il Wiretap registra anche dietro
        let nienteEscluso: Bool = scheda != .shazam && scheda != .scanner && sorgenteFoto == nil && !mostraProfiler
        // iPhone, tastiera aperta (23 ott): JARVIS resta in attesa e appena lei parla passa in ascolto; mentre preme i tasti il microfono
        // tace (i tasti non lo fanno partire) e un attimo dopo l'ultimo tasto torna in attesa. Chiusa la tastiera: la voce di sempre
        let nonScrive: Bool = !(tastiera && scrive) || UIDevice.current.userInterfaceIdiom != .phone   // solo iPhone (iPad e Mac come prima)
        return inPrimoPiano && micLibero && nienteEscluso && nonScrive
    }

    /// La scheda aperta sopra la schermata principale, per i suoi tasti a voce («ne parliamo», «incolla», «ti penso»…).
    private var sezioneAperta: Reparto? {
        if mostraConfidente { return .confidente }
        if mostraVitals { return .vitals }
        if mostraRicordi != nil { return .ricordi }
        if let s = scheda { return Reparto(rawValue: s.rawValue) }
        return nil
    }

    /// Qualcosa è aperto sopra la schermata principale (per JARVIS: prima di aprire Occhi va chiuso).
    private var qualcosaAperto: Bool {
        scheda != nil || mostraRicordi != nil || sorgenteFoto != nil || mostraImpostazioni || mostraBrowser || mostraSentinella
            || mostraWiretap || mostraProfiler || mostraVitals || mostraConfidente || mostraLidar || mostraSistemi
            || jarvis.pagina != nil || jarvis.interprete != nil || jarvis.documento != nil || jarvis.allenatore || scegliLingua || chiediPulizia
    }
    @FocusState private var tastiera: Bool
    /// Sta premendo i tasti: vero a ogni tasto, torna falso 1,2 secondi dopo l'ultimo (e subito con Invia o con la tastiera chiusa).
    /// Con la tastiera aperta e `scrive` falso JARVIS è in attesa come sempre: qualsiasi frase lo mette in ascolto.
    @State private var scrive = false
    @State private var giroTasti = 0                     // ogni tasto ha il suo numero: l'attesa riparte solo dopo l'ultimo
    /// Il reattore grande al centro (falso: è in piccolo in alto). Segue la tastiera: quando scende rientra insieme a lei,
    /// con la sua stessa durata e curva (keyboardWillHide), in un movimento solo.
    @State private var reattoreGrande = true
    /// La curva della tastiera di iOS (parte veloce e si posa piano, circa 0,25 s): reattore, riga di stato e chat si muovono con lei.
    static let curvaTastiera: Animation = .timingCurve(0.38, 0.7, 0.125, 1, duration: 0.25)
    @State private var durataRientro: Double = 0.25      // la durata vera dell'ultima discesa della tastiera (per far scorrere la chat insieme)
    @State private var salitaTastiera: (quando: Date, durata: Double)?   // l'ultima keyboardWillShow: quando e quanto dura la salita
    /// Il reattore piccolo e il microfono spento mentre si scrive: solo sull'iPhone (iPad e Mac restano come prima).
    private var telefono: Bool { UIDevice.current.userInterfaceIdiom == .phone }
    /// Una schermata aperta da JARVIS o dal Tocco d'aiuto di Bea, non dal signore.
    private var schermataDaSola: Bool {
        let pagina: Bool = jarvis.pagina != nil
        let occhi: Bool = jarvis.occhi != nil
        let interprete: Bool = jarvis.interprete != nil
        return pagina || occhi || interprete || jarvis.allenatore || aiutoBea != nil
    }

    var body: some View { let _ = RegistaTocco.conta("ModoCorona");
        // 4 nov: la catena dei collegamenti di `body` è divisa in tre pezzi (schermata, collegata e qui), che il compilatore
        // controlla uno alla volta: tutta insieme era troppo lunga («unable to type-check this expression in reasonable time»).
        // Stesso ordine e stesse cose di prima. MARK XVI: in mezzo c'è il palco (icone, cerchi, dita).
        colPalco
            .onChange(of: comandi.richiesta) { eseguiComando() }
            .fullScreenCover(item: $aiutoBea) { a in VistaAiutoBea(aiuto: a) { aiutoBea = nil } }
            .overlay { FotoDallaChat() }                          // 13.9 (22): FOTO aperto toccando una foto di Occhi in chat
            .onChange(of: jarvis.fase) { _, nuova in if nuova == .attesa { iconaAttiva = nil } }
            .onChange(of: schermoLibero, initial: true) { _, libero in consentiRichiamo(libero) }
            .onChange(of: qualcosaAperto, initial: true) { _, aperto in jarvis.schermataAperta = aperto }
            .onChange(of: sezioneAperta, initial: true) { _, r in jarvis.sezioneAperta = r }
            .onChange(of: aiutoBea != nil, initial: true) { _, aperto in jarvis.soccorsoAperto = aperto }
            // si apre una schermata da sola (pagina web, Occhi, Interprete, Allenatore, l'SOS di Bea): la tastiera si chiude
            .onChange(of: schermataDaSola) { _, aperta in
                if aperta && telefono { tastiera = false }
            }
            // decisione 15 (24 ott): JARVIS apre una schermata da solo (Occhi, pagina web, Interprete, l'SOS di Bea, qualsiasi foglio
            // o schermata intera): la tendina PROTOCOLLI risale da sola, anche se era solo tirata a metà
            .onChange(of: qualcosaAperto || schermataDaSola) { _, aperta in
                if aperta && (tendinaAperta || tendinaTrascina != 0) { chiudiTendina() }
            }
            .task {                                               // il menu SISTEMI si prepara da solo, a avvio finito: all'apertura è già fresco
                try? await Task.sleep(for: .seconds(8))
                await caricaStatoSistemi()
            }
            #if DEBUG
            // 9 nov: solo nella versione di prova (mai su TestFlight, che è Release): il controllo su GitHub apre da solo la sezione
            // passata all'avvio (-provaSezione telefono) per fotografare gli ologrammi nel simulatore
            .task {
                guard let nome = UserDefaults.standard.string(forKey: "provaSezione"), let r = Reparto(rawValue: nome) else { return }
                try? await Task.sleep(for: .seconds(6))
                jarvis.repartoRichiesto = r
            }
            .task {                                             // 6 dic: -provaTastiera 1, il primo campo della sezione prende la tastiera
                guard UserDefaults.standard.bool(forKey: "provaTastiera") else { return }
                try? await Task.sleep(for: .seconds(12))
                ProvaTastiera.tocca()
            }
            .overlay {                                          // -provaBanco costi: il banco degli ologrammi coi dati del mockup
                if let b = UserDefaults.standard.string(forKey: "provaBanco") { BancoProveOlo(sezione: b) }
            }
            .overlay { if RegistaTocco.acceso { BancoCampioni() } }
            #endif
            .onChange(of: jarvis.chiudiChiesto) { _, _ in        // «Jarvis, chiudi» / «torna»: si torna alla schermata principale
                if tendinaAperta { chiudiTendina() }               // decisione 15: «Jarvis, chiudi» manda su anche la tendina PROTOCOLLI
                if naviga.modo == .sfoglio, pila.voceDavanti == nil { naviga.chiesta = .esci; return }   // le pagine olografiche aperte da JARVIS
                if jarvis.documento != nil { jarvis.documento = nil; return }   // 23 dic: l'anteprima del documento sta sopra a tutto: «chiudi» chiude lei
                chiudiTutto()
            }
    }

    /// MARK XVI: il palco sa cosa c'è intorno (si scrive, si parla, una sezione davanti, Occhi o Cucina al lavoro).
    private var colPalco: some View {
        collegata
            .onChange(of: tastiera, initial: true) { _, aperta in
                if aperta { ruota.spegni() }                                   // MARK XI: si scrive, l'ologramma della ruota si spegne
                palco.chat = aperta && telefono
            }
            .onChange(of: jarvis.fase, initial: true) { _, f in palco.voce = f != .attesa }
            .onChange(of: pilaCopre, initial: true) { _, c in palco.coperto = c }
            .onChange(of: palcoLibero, initial: true) { _, si in palco.libera(si) }
            .onChange(of: iconaAlLavoro, initial: true) { _, k in palco.alLavoro = k }
    }
    private var iconaAlLavoro: Int { jarvis.fase == .attesa ? -1 : (iconaAttiva ?? -1) }

    /// Le dita sono del palco: JARVIS davanti, niente tastiera, tendina, menu SISTEMI o schermata sopra.
    private var palcoLibero: Bool {
        pila.davanti == nil && !(telefono && tastiera) && !tendinaAperta && !mostraSistemi && aiutoBea == nil && !mostraImpostazioni
    }

    /// La schermata con i suoi collegamenti di mezzo: le sezioni del contenitore, i reparti chiesti a voce, la fotocamera di
    /// sistema, l'avvio (vedi `body`).
    private var collegata: some View {
        schermata
            .onChange(of: mostraWiretap) { _, aperto in if !aperto { jarvis.riunioneSubito = false } }
            // MARK XI: lo stato di ogni sezione acceso = davanti nel contenitore; spento = dietro (se ci sta andando) o chiusa
            .onChange(of: sezioniAccese) { prima, adesso in sincronizzaSezioni(prima: prima, adesso: adesso) }
            // 14.0 (36): niente più tetto di 10 sezioni vive; se iOS chiede memoria (come fa con le app dietro nell'App Switcher)
            // si chiudono le 3 più vecchie che stanno dietro, mai quella davanti, il Wiretap o quelle nella tab alta
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
                liberaMemoria()
            }
            .onReceive(NotificationCenter.default.publisher(for: .jarvisChiudiSezione)) { n in
                guard let id = n.userInfo?["id"] as? UUID, let v = pila.voci.first(where: { $0.id == id }) else { return }
                spegniStato(v.sezione)
            }
            // 4 nov: le sezioni aperte a voce («sezioni aperte», «quella di prima», «chiudi il meteo», «mettila da parte»…)
            .onReceive(NotificationCenter.default.publisher(for: .jarvisComandoSezioni)) { n in
                if let c = n.userInfo?["comando"] as? ComandoVocale { comandoSezioni(c) }
            }
            .onChange(of: pila.davanti) { prima, d in
                if let prima { ultimaDavanti = prima }                // 13.7: la tab PAGINE si apre su questa
                davantiCambiata(d)
            }
            // 23 nov (il signore: «fai le 38 miniature dalle sezioni vere… c'è aperto Mail, lì ci va la miniatura di Mail»): la tab
            // PAGINE non fotografa più le sezioni: ogni carta ha la miniatura fissa della sua sezione (Assets «Miniatura-<nome>»)
            // comandi vocali: «attiva la Sentinella», «apri il Wiretap», «fammi un profilo», «fai un giro»
            .onChange(of: jarvis.repartiChiesti) { _, _ in repartoChiesto() }
            .onChange(of: mostraLidar, initial: true) { _, aperto in jarvis.lidarAperto = aperto }
            // 4 nov: gli Occhi e l'Interprete aperti da JARVIS («cosa vedi?», «traduci in inglese») salgono nel contenitore e la
            // sezione davanti va dietro da sola; si chiude solo quello che starebbe sopra di loro (la pagina web, il menu SISTEMI…)
            .onChange(of: jarvis.occhi != nil) { _, aperti in if aperti { liberaSopra() } }
            .onChange(of: jarvis.interprete != nil) { _, aperto in if aperto { liberaSopra() } }
            // 9 nov: la lingua c'è (scelta nel pannello, a voce o cambiata dentro): la sezione la ricorda, la scelta è finita
            .onChange(of: jarvis.interprete) { _, l in if let l { scegliLingua = false; pila.linguaInterprete(l) } }
            .fullScreenCover(isPresented: Binding(get: { sorgenteFoto != nil }, set: { if !$0 { sorgenteFoto = nil } })) {
                // 27 nov · FOTO INSIEME: dalla libreria il selettore di iOS con la scelta multipla (fino a 6); la fotocamera, una foto
                Group {
                    if sorgenteFoto == .photoLibrary || !UIImagePickerController.isSourceTypeAvailable(.camera) {
                        SceltaFoto(limite: 6, suFoto: { immagini in
                            jarvis.impostaFoto(immagini)
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(450))   // il selettore finisce di chiudersi
                                tastiera = true
                            }
                        }, suVideo: { url, altre in                                 // 4 dic · VIDEO: anche i video, uno alla volta
                            jarvis.impostaVideo(url, conAltre: altre)
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(450))
                                tastiera = true
                            }
                        })
                    } else {
                Fotocamera(sorgente: .camera) { immagine in
                    jarvis.impostaFoto(immagine)
                    // 13.8 (4) (issue #18: «dopo aver selezionato una foto non deve partire subito con "Che cos'è?" e l'analisi»):
                    // prima partiva l'ascolto e, in silenzio, la foto andava al cervello con «Che cos'è?». Ora la foto resta sopra il
                    // campo (con la X per toglierla) e si apre la tastiera: il signore scrive, se vuole, e la manda lui con la freccia.
                    // Mandata senza testo, la domanda è «Che cos'è?» (come prima); può anche toccare il reattore e chiederlo a voce.
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(450))   // la fotocamera/libreria finisce di chiudersi
                        tastiera = true
                    }
                }
                    }
                }
                .ignoresSafeArea()
            }
            .onAppear { allaComparsa() }
    }

    /// La schermata compare: chi la comanda da fuori si aggancia, poi l'avvio. (1 gen 2027: fuori dalla catena qui sopra, che per il compilatore era al limite:
    /// sul Mac di GitHub una riga in più l'ha fermato.)
    private func allaComparsa() {
        Aptica.prepara()
        preparaPalco()                                                              // MARK XVI: icone, cerchi, ruota e dita
        #if DEBUG && os(iOS)
        if RegistaTocco.acceso { agganciaRegista() }                                // banco del tocco (solo ramo claude/tocco)
        #endif
        MotoreGuida.condiviso.parla = { [jarvis] frase in jarvis.annuncia(frase) }   // build 23: la GUIDA di SATELLITE parla
        Regia.condivisa.pila = pila                                                 // 12.0 (10): la regia vede le sezioni aperte
        Regia.condivisa.vai = { strada in regiaVai(strada) }                        // e le muove
        MiniSezioni.chiedi = { frase in chiedi(frase) }                              // 14.0 (33): le domande dai tasti della 3V
        MiniSezioni.chiediDiario = { domanda in jarvis.chiediDiario(domanda) }       // 14.0 (36): il Diario dalla 3V, senza chiuderlo
        MiniSezioni.annuncia = { [jarvis] frase, seguito in seguito ? jarvis.annunciaConSeguito(frase) : jarvis.annuncia(frase) }   // 14.0 (37): frasi fisse dei tasti della 3V
        MiniSezioni.mandaDietro = { mandaDietroDavanti() }                           // 15.0 (2): dopo lo scatto torna nella tab alta
        // 14 nov (il signore: «avvio l'Apple Watch e l'iPhone appoggiato, con JARVIS chiuso, fa il suono di avvio; a volte
        // anche mentre ascolto le canzoni»): l'orologio, parlando con l'iPhone (parola d'ordine, MUSICA), sveglia l'app in
        // sottofondo e iOS ne costruisce la schermata: partiva la sequenza d'avvio con la sua musica. Dietro, l'avvio aspetta:
        // parte solo quando lui apre davvero JARVIS.
        if UIApplication.shared.applicationState == .background { avvioRimandato = true } else { accendi() }
        if Portachiavi.leggi().isEmpty, !UserDefaults.standard.bool(forKey: "provaTastiera"), !UserDefaults.standard.bool(forKey: "bancoTocco") { mostraImpostazioni = true; return }
        if primaApertura {
            primaApertura = false
            if comandi.richiesta == nil && ascoltaApertura {
                // sul Mac il microfono non cancella l'eco: aperto subito registrerebbe la musica d'avvio e la chat che si carica,
                // e dalla trascrizione vuota verrebbe «Non ho capito, Sir». Lì si apre a sequenza finita.
                ascoltaDopoAvvio = true                         // iPhone e Mac: dopo l'avvio, così musica e pulsazioni escono a pieno volume
            }
        }
        eseguiComando()
    }

    /// La schermata di JARVIS (reattore, chat, tendina, contenitore delle sezioni) con i primi collegamenti: protocolli, pagina
    /// web, Studio e Social, isola, Occhi e LiDAR dallo Studio (vedi `body`).
    private var schermata: some View {
        GeometryReader { g in
            // schermo grande (il Mac, un iPad in orizzontale): la stessa interfaccia dell'iPhone, centrata,
            // con il reattore che cresce con la finestra e la conversazione sotto, più stretta e al centro
            let alto = g.size.height + g.safeAreaInsets.bottom      // l'altezza vera, anche con la tastiera aperta
            let mac = ProcessInfo.processInfo.isiOSAppOnMac
            let grande = mac || (g.size.width >= 900 && g.size.width > alto * 1.15)
            // la conversazione: più bassa, così il reattore prende quasi tutto lo schermo; sul Mac anche il testo è più grande
            let zc: CGFloat = mac ? 1.25 : 1
            let altezzaChat = max(140, alto * 0.18)
            let altezzaCorona: CGFloat = ContentView.latoCorona / 2 + ContentView.raggioCorona + 40
            let altezzaTesti: CGFloat = mac ? 125 * 1.25 : 125      // stato, telemetria e la frase sotto il reattore
            // la corona con sotto il nome INTELLIGENCE, poi i testi: nessuna sovrapposizione
            // la corona tiene tutto il suo spazio (anche il nome INTELLIGENCE in basso) più un respiro: niente scritte sopra
            let scala = max(0.3, min(3, (g.size.width - 32) / 430, max(0.7, (alto - 70 - altezzaTesti - altezzaChat - 60 - 10) / (altezzaCorona + 12))))   // anche la larghezza conta
            ZStack {
                Group { if RegistaTocco.acceso { Color.fondo.ignoresSafeArea() } else { SfondoHUD(fase: jarvis.fase) } }      // banco: il Mac di GitHub disegna piano
                    .onChange(of: caldoVetro, initial: true) { _, c in CaloreVetro.condiviso.imposta(c) }   // 13.9 (18): i vetri seguono lo sfondo
                if mostraSistemi { menuSistemi.zIndex(10) }
                if grande {
                    ZStack(alignment: .bottom) {
                        VStack(spacing: 0) {
                            intestazione()
                                .contentShape(Rectangle())
                                .highPriorityGesture(gestoTestata)
                                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { Filo.condiviso.sottoIcone = $0 }   // 13.0: FILO sotto le icone
                            Spacer(minLength: 0)
                            corona()
                                .frame(width: 430)
                                .scaleEffect(scala, anchor: .top)                     // il reattore cresce con lo schermo
                                .frame(width: g.size.width, height: (altezzaCorona + 12) * scala, alignment: .top)
                            testiHUD
                                .modifier(ScritteSottoCerchi(palco: palco, soloSuggerimento: false))
                                .frame(maxWidth: max(0, min(640, (g.size.width - 32) / 1.25)))
                                .scaleEffect(mac ? 1.25 : 1, anchor: .top)
                                .frame(height: altezzaTesti, alignment: .top)
                                .contentShape(Rectangle())
                                .highPriorityGesture(tiraGiuTendina)
                            Spacer(minLength: 0)
                            Color.clear.frame(height: altezzaChat + 60)           // il posto della conversazione
                        }
                        .ignoresSafeArea(.keyboard, edges: .bottom)                // il reattore resta fermo
                        .overlayPreferenceValue(PostiTesta.self) { posti in ologrammiAvvio(posti) }   // 20 nov: avvio SINGOLO
                        VStack(spacing: 0) {
                            registro
                                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { Pagine.condivisa.chatAlto = $0.minY; Pagine.condivisa.chatBasso = $0.maxY }
                            barraTesto
                        }
                        .frame(width: max(0, min(860, g.size.width - 32)) / zc, height: (altezzaChat + 60) / zc)
                        .scaleEffect(zc, anchor: .bottom)                          // sul Mac la chat è più grande, stessa forma
                        .frame(width: g.size.width, height: altezzaChat + 60, alignment: .bottom)
                    }
                } else {
                    VStack(spacing: 0) {
                        intestazione(mini: telefono && !reattoreGrande, stretta: g.size.width < ContentView.larghezzaStretta)
                            .contentShape(Rectangle())
                                .highPriorityGesture(gestoTestata)
                                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { Filo.condiviso.sottoIcone = $0 }   // 13.0: FILO sotto le icone
                        // con la tastiera aperta (reattore piccolo) la riga di stato sotto il titolo: cosa fa JARVIS, cosa sente, gli avvisi
                        if telefono && !reattoreGrande && g.size.height > 300 {   // iPhone piccolo girato: non c'è posto, niente riga
                            rigaStato
                                .transition(.opacity)
                        }
                        // mentre scrive il reattore grande lascia il posto alla chat (resta in piccolo in alto): sopra la tastiera la chat, il testo e il tasto per inviare
                        if reattoreGrande || !telefono {
                            // con la tastiera le icone delle sezioni e gli archi si spengono e lasciano il posto alla chat (il reattore vola)
                            centroHUD
                                .transition(.opacity)
                        }
                        registro
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { Pagine.condivisa.chatAlto = $0.minY; Pagine.condivisa.chatBasso = $0.maxY }   // 13.7
                        barraTesto
                    }
                    // 14 nov: con una sezione davanti del tutto, JARVIS sotto non è più «sullo schermo» per l'accessibilità (VoiceOver e
                    // le mani di JARVIS leggono solo quello che si vede)
                    .accessibilityHidden(pilaCopre)
                    // 27 ott (video del signore 01:34, misurato fotogramma per fotogramma): aprendo la tastiera titolo e icone salivano di
                    // ~10 punti e ridiscendevano in 0,2 s. Lo spazio si accorcia subito (sale la tastiera) ma il reattore grande lascia
                    // il posto un attimo dopo: per quell'attimo il contenuto è più alto dello spazio e iOS lo centrava, spingendo su la
                    // testata. Ancorato in alto, la testata resta ferma (l'eccedenza va in basso, dietro la tastiera che sale).
                    // 14.0 (20) (video del signore 21:44 / 22:17 / 22:19, banco nel simulatore 6 dic): mai più alta dello spazio, vedi tendina(_:)
                    .frame(maxWidth: .infinity, maxHeight: g.size.height, alignment: .top)
                    // build 23: il reattore sopra la schermata, nel suo posto grande o in quello piccolo (vola dall'uno all'altro)
                    .overlayPreferenceValue(PostiReattore.self) { posti in reattoreVolante(posti) }
                    .overlayPreferenceValue(PostiTesta.self) { posti in ologrammiAvvio(posti) }   // 20 nov: avvio SINGOLO, sopra il reattore
                    .onChange(of: tastiera) { _, aperta in
                        guard telefono else { return }                      // iPad: come prima, niente reattore piccolo
                        if aperta {
                            // di solito keyboardWillShow è appena arrivata (o arriva subito dopo): il volo parte con la sua durata
                            if let s = salitaTastiera, Date().timeIntervalSince(s.quando) < 0.2 {
                                vola(grande: false, durata: s.durata - Date().timeIntervalSince(s.quando))
                            } else {
                                // rete di sicurezza (tastiera fisica, nessuna notifica): il volo con la durata di sempre
                                Task {
                                    try? await Task.sleep(for: .milliseconds(80))
                                    if tastiera && reattoreGrande { vola(grande: false, durata: 0.25) }
                                }
                            }
                        } else {
                            // rete di sicurezza (tastiera fisica, notifica mancata): di solito il rientro lo fa già keyboardWillHide qui sotto
                            Task {
                                try? await Task.sleep(for: .milliseconds(60))
                                if !tastiera && !reattoreGrande { vola(grande: true, durata: 0.25) }
                            }
                        }
                    }
                    // il reattore vola su mentre la tastiera sale, con la durata e la curva della tastiera stessa;
                    // la tastiera ricompare senza che il campo sia cambiato (app riaperta, iPhone girato…): il reattore torna piccolo
                    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { n in
                        let d = ContentView.durataTastiera(n)
                        salitaTastiera = (Date(), d)
                        if telefono && tastiera && reattoreGrande { vola(grande: false, durata: d) }
                    }
                    // il reattore torna giù mentre la tastiera scende, con la durata e la curva della tastiera stessa (anche nello swipe,
                    // dove la tastiera è già a metà): un movimento solo, la chat non si allunga prima per poi restringersi
                    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { n in
                        guard telefono, !reattoreGrande else { return }
                        let d = max(ContentView.durataTastiera(n), 0.2)
                        durataRientro = d
                        vola(grande: true, durata: d)
                    }
                    // tornato dal layout largo (iPhone girato) a tastiera chiusa: il reattore grande al suo posto
                    .onAppear { if telefono { reattoreGrande = !tastiera } }
                }
                // MARK XVI: INTRECCIO, il rullo coi nomi sotto le icone in alto ingrandite (sopra JARVIS, sotto SISTEMI e tendina)
                RulloNomi(dock: dock)
                    .zIndex(8)
                // 26 ott notte (il signore): lo swipe giù dal bordo in alto è di iOS (Centro notifiche), senza linguetta; i PROTOCOLLI
                // scendono con lo swipe giù da metà pagina (titolo, reattore e corona, testi). Tolta la fascia dell'ora che li apriva.
                tendina(g)
                // 13.7 · PAGINE, la tab bassa (in basso a sinistra, accanto a IN ATTESA): sopra la schermata di JARVIS, sotto il menu
                // SISTEMI, la tendina e le sezioni. Si forma all'avvio e si richiama con lo swipe verso destra dal bordo sinistro.
                StratoPagine(voci: pila.voci,
                             icone: Dictionary(tutteLeIcone.map { ($0.nome, $0.icona) }, uniquingKeysWith: { a, _ in a }),
                             ultima: ultimaDavanti,
                             sezioneDavanti: pila.davanti != nil,
                             davanti: pila.davanti,
                             tastiera: tastiera,
                             tendina: tendinaAperta || tendinaTrascina != 0,
                             parla: !jarvis.parziale.isEmpty,
                             apri: { id in portaDavanti(id) },
                             chiudi: { id in chiudiDietro(id, davvero: true) })   // 15.0 (2): la carta buttata via chiude davvero
                    // 14.0 (36): con una sezione davanti la tab bassa resta e sta sopra di lei (sotto la 3V), come la 3V sta sopra le sezioni
                    .zIndex(pila.davanti != nil ? 25.5 : 9)
                // 26 ott sera (video del signore 21:58: alla chiusura di Studio e Social quasi un secondo di nero): STUDIO e SOCIAL
                // non sono più una schermata di iOS ma uno strato qui sopra JARVIS (StratoPagina, in PaginaPiena.swift): salgono e
                // scendono come le altre schede e JARVIS sotto resta sempre disegnato. Sopra tutto, anche la tendina (19-20).
                // MARK XI: le sezioni, nel contenitore (davanti una, dietro le altre vive)
                strato
                    .zIndex(25)
                // 12.0 (16): i widget FILO («mostrami…», «fissalo»), in alto a destra sopra le sezioni
                StratoFilo(daParte: mostraSistemi || tendinaAperta || tendinaTrascina != 0,   // 13.1: col menu SISTEMI e i PROTOCOLLI si fa da parte
                           suSezione: pila.davanti != nil,                                 // 13.1: sopra una sezione, vetro con la trasparenza dinamica
                           dock: dock)                                                     // MARK XVI: col rullo dei nomi scende di 35 punti
                    .zIndex(26)
                // 14.0 (29): la pagina presa dalla tab bassa vola qui sopra, sopra le due tab (non prende mai il dito)
                StratoTrascina()
                    .zIndex(27)
                // MARK XI: Studio e Social stanno nel contenitore come le altre sezioni (la pagina web resta viva dietro)
            }
            .environment(\.jarvisCoperto, pilaCopre)

            .frame(width: g.size.width, height: g.size.height)
            // 26 ott notte (foto del signore 23:29, «menu a tendina inutile»): tolto il blocco dello swipe di iOS dall'alto: con il
            // blocco iOS mostrava sempre la sua linguetta grigia sotto la Dynamic Island. I PROTOCOLLI si aprono tirando giù da titolo,
            // reattore e testi, come prima.
        }
        // MARK XI (3 nov sera, «DEFINITIVA»): il bordo in basso è tutto di iOS (si esce dall'app al primo swipe); lo swipe su delle
        // sezioni parte poco sopra la barretta (GestoBassoSezioni). Con la tendina aperta o tirata, è fermo (come nel mockup).
        // debug 13.8 (8), punto 8: anche col menu SISTEMI aperto (la PILA usciva sopra il menu)
        .onChange(of: tendinaAperta || tendinaTrascina != 0 || mostraSistemi) { _, ferma in naviga.bassoFermo = ferma }
        // 4 nov: quando cambia la sezione davanti (aperta, chiusa, mandata dietro con lo swipe) le icone del Dock tornano allineate
        .onChange(of: pila.davanti) { if dock.x != nil { dock.lascia() } }
        // app in sottofondo a metà di una tirata: il gesto non finisce mai, la tendina non deve restare appesa
        .onChange(of: scena) { _, fase in
            if fase != .active && !tendinaAperta { tendinaTrascina = 0 }
            if fase == .background { jarvis.vaInSottofondo() }      // 25 ott: niente risposte a frasi vecchie al ritorno
            if fase == .active { jarvis.tornaDavanti() }            // 11 nov (#16): il dialogo fuori dall'app finisce qui
            if fase == .active { palco.disegnaSeDavanti() }         // MARK XVI: le figure delle icone, se l'app era nata dietro
            if fase == .active, avvioRimandato { avvioRimandato = false; accendi() }   // 14 nov: svegliata dietro, l'avvio parte adesso
            // 12 nov: l'app sta uscendo con un dialogo in corso: l'isola VOCE si accende adesso (iOS la permette solo da davanti)
            if fase == .inactive, jarvis.dialogoPuoContinuareFuori { jarvis.aggiornaIsolaVoce() }
        }
        // 13.8 (4) (il signore, 22:34: «la tendina voglio poterla chiamare in ogni momento e in ogni sezione»): con una sezione
        // davanti si tira giù dalla testata (TendinaOvunque, sulla finestra), con lo stesso inseguimento del dito di sempre
        .onAppear {
            TendinaOvunque.segue = { s in tendinaSegue(s) }
            TendinaOvunque.lascia = { s, p in tendinaLasciata(s, previsto: p) }
        }
        .onChange(of: pila.davanti != nil && tendinaLibera && aiutoBea == nil, initial: true) { _, si in TendinaOvunque.attiva = si }
        // «Jarvis, protocollo notte»: si chiude quello che è aperto, scende la tendina e il protocollo parte (come nel mockup)
        .onReceive(protocolli.$richiesta.dropFirst()) { _ in
            chiudiTutto()
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(400))
                apriTendina()
                try? await Task.sleep(for: .milliseconds(600))
                if let p = Protocolli.condiviso.prendiRichiesto() { Protocolli.condiviso.avvia(p) }
            }
        }
        .fullScreenCover(item: $jarvis.pagina) { p in
            // 15.0 (2): una pagina HTML dell'Archivio si disegna (PaginaHTML); il resto nel browser interno, come sempre
            if PaginaHTML.dellArchivio(p.url) {
                PaginaHTML(url: p.url).aperturaHUD("Archivio", icona: "externaldrive.badge.icloud").paginaPiena()
            } else {
                BrowserInterno(url: p.url).ignoresSafeArea().aperturaHUD("Browser", icona: "globe").paginaPiena()
            }
        }
        // 26 nov · DOCUMENTI: l'anteprima del PDF a pagina piena (MODIFICA · INVIA), come tutte le sezioni
        .fullScreenCover(item: $jarvis.documento) { d in
            VistaDocumento(doc: d,
                           modifica: { jarvis.annunciaConSeguito("Cosa cambio, Sir?") },
                           inviato: { jarvis.annuncia("Fatto, Sir. Una copia è nell'Archivio, cartella Documenti.") })
        }
        // Studio e Social: lo strato sopra JARVIS, nel corpo qui sopra (dopo la tendina)
        .onReceive(NotificationCenter.default.publisher(for: .jarvisApriPagina)) { n in
            guard let a = n.userInfo?["a"] as? AperturaPagina else { return }
            // 4 nov: Studio e Social salgono nel contenitore e la sezione davanti va dietro da sola (sincronizzaSezioni), viva,
            // come nel mockup. Si chiude solo quello che sta sopra a tutto (liberaSopra); se era aperta la pagina web o la
            // fotocamera di sistema (schermate di iOS) si aspetta che siano giù (al massimo 3 s), come prima.
            let coperta = jarvis.pagina != nil || sorgenteFoto != nil
            // 4 nov (il signore, scelta A): Studio o Social già davanti e una richiesta nuova per loro («Jarvis, crea una
            // piastra…»): prima si perdeva. Ora la pagina scende (il lavoro dello Studio si salva uscendo) e risale subito con
            // la richiesta, come nella MARK X.
            let rifai = aperturaPagina?.sezione == a.sezione && a.conRichiesta
            liberaSopra()
            Task { @MainActor in
                if rifai {
                    aperturaPagina = nil
                    try? await Task.sleep(for: .milliseconds(550))            // la discesa finita: poi sale quella nuova
                }
                if coperta {
                    for _ in 0..<60 {
                        try? await Task.sleep(for: .milliseconds(50))
                        if PaginaMarkX.schermoLibero() { break }
                    }
                }
                alzaPagina(a)
            }
        }
        .onOpenURL { url in                                 // MARK X · i tasti della Dynamic Island (it.discosizer.jarvis://isola/…)
            // 13 nov: un modello 3D di uno scanner (Condividi › JARVIS, o «Apri con»): LiDAR lo apre come OGGETTO, con le misure
            if ImportaScanner.accetta(url) {
                LidarAperta.importa = url
                apriReparto(.lidar)
                return
            }
            // 6 dic · FILE (issue 37): WhatsApp › Esporta chat › JARVIS (o «Apri con» un PDF o un testo): pronto sopra il campo
            if LettoreFile.accetta(url) {
                jarvis.impostaFile(url)
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(600))
                    if acceso && PaginaMarkX.schermoLibero() { tastiera = true }   // non durante l'avvio, non sotto un'altra schermata
                }
                return
            }
            guard let c = IsolaJarvis.comando(url) else { return }
            switch c {
            case "percorso":                                 // TRAVEL › Percorso: SATELLITE con TRAVEL aperto
                RichiestaSatellite.condivisa.azione = .travel("", "mezzi")
                apriReparto(.satellite)
            case "guida":                                    // GUIDA › Apri: la guida di SATELLITE
                if let l = MotoreGuida.condiviso.luogo { RichiestaSatellite.condivisa.azione = .guida(l.nome); apriReparto(.satellite) }
            case "radar":                                    // PIOGGIA › Radar: il Meteo con il radar in testa
                apriReparto(.meteo)
            case "workshop":                                 // 30 dic · WORKSHOP › Apri: la sezione, sul progetto di cui parla l'isola
                OfficinaApp.condivisa.daAprire = IsolaJarvis.progettoWorkshop
                apriReparto(.app)
            default: break                                   // «apri», «basta», «ferma»: JARVIS davanti, il resto l'ha già fatto l'isola
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .jarvisVaiA)) { n in   // LIDAR e OCCHI dello Studio: quelli veri
            let lidar = n.userInfo?["dove"] as? String == "lidar"
            Task { @MainActor in
                // 26 ott sera: come Occhi → Studio, si aspetta che lo Studio (o Social) sia davvero chiuso (al massimo 3 s):
                // iOS non apre gli Occhi o LiDAR mentre un'altra schermata si sta ancora chiudendo.
                try? await Task.sleep(for: .milliseconds(150))
                for _ in 0..<60 {
                    if PaginaMarkX.schermoLibero() { break }
                    try? await Task.sleep(for: .milliseconds(50))
                }
                if lidar { LidarAperta.richiesta = (.oggetto, nil, false) }   // LiDAR parte già su Oggetto (in silenzio, come sempre)
                apriReparto(lidar ? .lidar : .occhi)
            }
        }
    }

    /// Sequenza di avvio alla Stark: suono, icone che si accendono in fila, «SISTEMI IN LINEA».
    private func accendi() {
        guard !acceso else { return }
        Suoni.apriAvvio()                   // 13 nov: da qui il tasto Azione o una notifica (anche nel primo istante) fanno sfumare la voce
        if ChiamataJarvis.attiva { Suoni.sfumaAvvio() }   // 16.0 (35): aperta durante la telefonata di JARVIS: la voce dell'avvio non resta sopra
        Suoni.preparaAudio()                // l'audio è dell'app prima che suoni l'avvio: i tasti del volume lo regolano (solo la prima volta)
        withAnimation(.spring(duration: 0.6 / Avvio.velocita, bounce: 0.35)) { acceso = true }   // il reattore è pieno prima della prima icona
        preparaPalco()
        palco.avvioInizia()                                              // MARK XVI: tutto spento, ogni icona aspetta il suo click
        sottotitolo = ScrittaAvvio.avvio                                 // AVVIO, e a ogni click il nome della sua sezione
        let chatDaCaricare = !visibili.isEmpty && !UIAccessibility.isReduceMotionEnabled
        if chatDaCaricare { regiaChat.fase = .nascosta }      // la chat aspetta la fine delle icone
        Task { @MainActor in
            let v = Avvio.velocita
            try? await Task.sleep(for: .seconds(0.65 / v))
            let elenco = tutteLeIcone
            // la partitura: l'istante di ogni icona dall'inizio della musica (150 ms, 110 tra i gruppi, INTELLIGENCE 120, tutto ÷ velocità).
            // È la stessa partitura con cui è montata la traccia «avvio»: ogni pulsazione cade sulla sua icona.
            var colpi: [Double] = []; var t = 0.0
            for k in 0..<elenco.count {
                if k > 0 && elenco[k - 1].gruppo != elenco[k].gruppo { t += 0.110 }
                colpi.append(t / v)
                t += elenco[k].gruppo == "INTELLIGENCE" ? 0.120 : 0.150
            }
            // la partitura vera (quella della traccia): STRUMENTI e INTELLIGENCE su tutto lo scarico della musica
            if Avvio.colpi.count == elenco.count { colpi = Avvio.colpi.map { $0 / v } }
            let fineMusica = colpi.last ?? 0
            // l'aptica: un tocco sull'ULTIMA icona di ogni gruppo (cinque in tutto)
            let tempiAptica = (0..<elenco.count).filter { $0 == elenco.count - 1 || elenco[$0 + 1].gruppo != elenco[$0].gruppo }.map { colpi[$0] }
            // un solo orologio per musica, icone e aptica: niente pause in fila che sommano i ritardi
            Suoni.plim(0)                                                  // parte la musica d'avvio
            let ritardoAudio = AVAudioSession.sharedInstance().outputLatency   // il suono arriva all'altoparlante un attimo dopo
            let zero = CACurrentMediaTime() + ritardoAudio
            Aptica.avvio(tempi: tempiAptica.map { $0 + ritardoAudio })
            // 20 nov · avvio SINGOLO (scelto dal signore sul mockup): le icone in alto nascono come ologrammi grandi in alto a destra,
            // una alla volta dentro l'anello della percentuale, e sul loro suono si stringono al loro posto (AvvioOlografico.swift).
            // Con «Riduci movimento» resta l'arrivo di prima (solo dissolvenza).
            let olo = !UIAccessibility.isReduceMotionEnabled
            if olo { oloStile = true; oloSpegni = nil; avvioOlo = Date(timeIntervalSinceNow: zero - CACurrentMediaTime()) }
            // 13.7 · la tab PAGINE si forma su «interface» e dentro scorrono come dischi le icone di tutte le sezioni
            if olo, let inizio = avvioOlo {
                // 23 nov (il signore: «36»; oggi 38 col Workshop e Obiettivi): le carte dell'avvio, nell'ordine del mockup (`Pagine.carteAvvio`)
                let icone: [String: String] = Dictionary(tutteLeIcone.map { ($0.nome, $0.icona) }, uniquingKeysWith: { a, _ in a })
                let carte: [(nome: String, icona: String)] = Pagine.carteAvvio.map { (nome: $0, icona: icone[$0] ?? Pagine.iconeAvvio[$0] ?? "square.grid.2x2") }
                Pagine.condivisa.avvio(zero: inizio, nomi: carte.map(\.nome), icone: carte.map(\.icona), vivo: { avvioOlo != nil && oloSpegni == nil && pila.davanti == nil && !tastiera })
            }
            // MARK X: le icone in alto arrivano da destra, rapide (0,2 s), una alla volta; partono 110 ms prima del loro suono.
            // 12.0 (14): non più coi colpi della corona ma coi suoni di caricamento del finale di JARVIS II (`Avvio.testaVoce`),
            // da Social a Impostazioni; il bagliore del titolo con l'ultima. Se la voce dell'avvio viene sfumata prima (il signore
            // chiede qualcosa) arrivano tutte insieme alla fine della sequenza (qui sotto, dopo `attendiFineAvvio`).
            let nTesta = ContentView.postoTesta.totale
            Task { @MainActor in
                for j in 0..<nTesta {
                    let posa = Avvio.testaVoce[min(j, Avvio.testaVoce.count - 1)]
                    // SINGOLO: l'icona vera prende il posto dell'ologramma esattamente sul suo suono (di prima: arrivo da destra in 0,2 s, 110 ms prima)
                    let manca = zero + posa - (olo ? 0 : 0.110) - CACurrentMediaTime()
                    if manca > 0 { try? await Task.sleep(for: .seconds(manca)) }
                    guard testaArrivate < nTesta else { return }               // sono già arrivate tutte (voce sfumata prima)
                    if olo {
                        var senza = Transaction()
                        senza.disablesAnimations = true                        // c'è di colpo, col lampo (ArrivoTesta)
                        withTransaction(senza) { testaArrivate = max(testaArrivate, j + 1) }
                    } else {
                        withAnimation(.timingCurve(0.2, 0.9, 0.3, 1, duration: 0.2)) { testaArrivate = max(testaArrivate, j + 1) }
                    }
                }
                if !olo { try? await Task.sleep(for: .milliseconds(110)) }     // l'ultima si posa sul suo bip: lì il bagliore
                withAnimation(.easeOut(duration: 1.6)) { bagliore = true }
                guard olo else { return }
                // la scena olografica si spegne da sola (OPERATIVI, poi il tremolio): finita, si toglie
                let resta = zero + AvvioOlo.fine + 0.05 - CACurrentMediaTime()
                if resta > 0 { try? await Task.sleep(for: .seconds(resta)) }
                avvioOlo = nil
            }
            // «SISTEMI IN LINEA» sulla chiusura della musica (4,35 s nel tempo di base), mai prima di 120 ms dopo l'ultima icona
            let inLinea = zero + max(Avvio.chiusuraMusica / v, fineMusica + 0.120 / v)
            // v266 (5 nov sera, il signore: «la chat deve partire subito a fine animazione» e «nello stesso istante che arriva
            // l'ultima icona, l'ultimo click, loading, carica la chat»): sul colpo dell'ultima icona (Bea) parte il caricamento HUD,
            // poi la stampa. Prima: «Sistemi in linea», 0,9 s di respiro, il caricamento, la stampa. Come il mockup v266.
            let chatStampa: Task<Void, Never>?
            if chatDaCaricare {
                chatStampa = Task { @MainActor in
                    let manca = zero + fineMusica - CACurrentMediaTime()
                    if manca > 0 { try? await Task.sleep(for: .seconds(manca)) }
                    guard preparaChat() else { return }
                    try? await Task.sleep(for: .seconds(TempiChat.carica))
                    await stampaChat()
                }
            } else {
                chatStampa = nil
            }
            // MARK XVI (il signore, 23 dic 04:45: «ci devono essere i click delle icone, devono caricare»): ogni icona si accende al suo posto,
            // esattamente sul suo click (0,17 s), e a ogni click accanto ad AVVIO c'è il suo nome (NOMI, 27 dic)
            for k in 0..<elenco.count {                             // la corona e, in fondo, INTELLIGENCE sulla curva
                let manca = zero + colpi[k] - CACurrentMediaTime()
                if manca > 0 { try? await Task.sleep(for: .seconds(manca)) }
                palco.avvioAccese(k + 1)
                nomeAvvio = elenco[k].nome.uppercased()
                if k > 0 { Suoni.plim(k) }
            }
            let resta = inLinea - CACurrentMediaTime()
            if resta > 0 { try? await Task.sleep(for: .seconds(resta)) }
            Suoni.inLinea()
            sottotitolo = ScrittaAvvio.linea
            // 13 nov: il nome della versione (MARK X, deciso dal signore il 26 ott) arriva 2,4 s (÷ velocità) dopo «Sistemi in linea»,
            // come nel mockup. Con la voce dell'avvio (16,6 s) aspettava la fine della voce: «Sistemi in linea» restava scritto 15 s
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(2.4 / Avvio.velocita))
                guard sottotitolo == ScrittaAvvio.linea else { return }
                sottotitolo = ContentView.marca
                try? await Task.sleep(for: .seconds(PassiScritta.cuffie))
                withAnimation(.easeOut(duration: 0.6)) { cuffieInVista = true }
            }
            if !Suoni.avvioSuona {                                        // senza la voce dell'avvio (file mancante): come prima
                testaArrivate = ContentView.postoTesta.totale             // per sicurezza: a sistemi in linea ci sono tutte
                avvioOlo = nil                                            // senza la voce niente scena olografica (a 2,7 s non è ancora comparsa)
                withAnimation(.easeOut(duration: 1.6)) { bagliore = true }    // MARK X: il bagliore bianco si accende e resta fermo
            }
            await chatStampa?.value                                       // v266: la chat è partita sull'ultima icona
            // 12.0 (14): la voce di JARVIS II continua dopo icone e chat (fino a 16,6 s). Il microfono aspetta che finisca: aperto
            // prima sentirebbe la voce dell'avvio. Se il signore chiede qualcosa (tasto Azione, reattore, notifica) sfuma in 0,5 s.
            if jarvis.ascoltoDaAvvio { Suoni.sfumaAvvio() }              // 13 nov: il tocco sul reattore durante le icone vale adesso
            await Suoni.attendiFineAvvio()
            if testaArrivate < ContentView.postoTesta.totale {            // voce sfumata prima dei suoi bip: le icone arrivano adesso
                spegniOlo()                                               // e la scena olografica si spegne tremolando (0,34 s)
                withAnimation(.timingCurve(0.2, 0.9, 0.3, 1, duration: 0.2)) { testaArrivate = ContentView.postoTesta.totale }
                withAnimation(.easeOut(duration: 1.6)) { bagliore = true }
            }
            if !Impostazioni.richiamo { await Suoni.fineAvvioAudio() }   // col «Jarvis» acceso l'audio lo prende lui, come nella 12
            jarvis.avvioInCorso = false                            // finito: ora il microfono può accendersi
            // 13 nov: il tocco sul reattore durante l'avvio («voglio parlare»): ascolto col bip, come ogni tocco sul reattore
            let daTocco = jarvis.prendiAscoltoDaAvvio()
            if ascoltaDopoAvvio || daTocco {                       // ora che musica e chat hanno finito, in ascolto
                ascoltaDopoAvvio = false
                // icone e chat caricate: JARVIS si mette in ascolto da solo, come col tocco sul reattore
                // (finito l'ascolto, il richiamo «Jarvis» e i battiti di mani riprendono come sempre)
                try? await Task.sleep(for: .milliseconds(300))        // la coda dei suoni si spegne
                jarvis.ascoltaSubito(bip: daTocco)
            }
        }
    }

    /// Avvio SINGOLO interrotto: la scena olografica si spegne tremolando (come alla fine), poi si toglie.
    private func spegniOlo() {
        guard avvioOlo != nil, oloSpegni == nil else { return }
        oloSpegni = Date()
        Pagine.condivisa.interrompiAvvio()                                 // 13.7: anche la tab PAGINE dell'avvio si richiude
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(AvvioOlo.fine - AvvioOlo.spegni + 0.05))
            avvioOlo = nil
            oloSpegni = nil
        }
    }

    /// Avvio SINGOLO: gli ologrammi delle icone in alto, sopra titolo e reattore ma sotto sezioni, tendina, menu SISTEMI e tab
    /// (che li coprono se si aprono durante l'avvio). Con la tastiera aperta (testata stretta, reattore piccolo) non c'è.
    @ViewBuilder
    private func ologrammiAvvio(_ posti: [Int: Anchor<CGRect>]) -> some View {
        if let inizio = avvioOlo, !tastiera {
            GeometryReader { geo in
                AvvioOlografico(inizio: inizio,
                                spegniDa: oloSpegni,
                                testata: posti[AvvioOlografico.testata].map { a in geo[a] },
                                posti: (0..<ContentView.postoTesta.totale).compactMap { j in posti[j].map { a in geo[a] } },
                                arrivate: testaArrivate)
            }
        }
    }

    /// La chat si carica come una scheda: caricamento HUD (`preparaChat`), poi si stampa dall'alto e i caratteri si decodificano
    /// (`stampaChat`). v266: all'avvio il caricamento parte sul colpo dell'ultima icona.
    /// Il caricamento HUD (dura `TempiChat.carica`). Falso: non c'è niente da caricare.
    private func preparaChat() -> Bool {
        guard regiaChat.fase == .nascosta else { return false }
        if visibili.isEmpty { regiaChat.fase = .normale; return false }
        withAnimation(.easeOut(duration: 0.2)) { regiaChat.fase = .carica }
        return true
    }

    /// v266: la stampa dall'alto, con i caratteri che si decodificano.
    private func stampaChat() async {
        Suoni.chatCarica()                    // il suono dei caratteri parte con la stampa: dura quanto la decodifica
        let ora = Date()
        regiaChat.nata = ora                  // 13.9 (15) · chat TAB: la cornice nasce con la stampa, sul suono della chat
        regiaChat.fase = .stampa(ora)
        try? await Task.sleep(for: .seconds(TempiChat.stampa + TempiChat.decodifica + 0.1))
        Suoni.chatPronta()
        regiaChat.fase = .normale
    }

    /// Cestino › Pulisci: la chat si svuota settore per settore verso sinistra, poi si cancella davvero.
    private func svuotaChat() {
        guard !visibili.isEmpty, regiaChat.fase == .normale, !UIAccessibility.isReduceMotionEnabled else {
            jarvis.nuovaConversazione(); return
        }
        jarvis.interrompi()
        Suoni.chatSvuota()
        Aptica.svuota(durata: TempiChat.svuotaScala + TempiChat.svuotaRiga)
        regiaChat.fase = .svuota(Date())
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(TempiChat.totaleSvuota))
            jarvis.nuovaConversazione()
            regiaChat.fase = .normale
        }
    }

    private func eseguiComando() {
        #if DEBUG && os(iOS)
        let conParola: Bool = !Portachiavi.leggi().isEmpty || RegistaTocco.acceso        // banco: sul simulatore la parola d'ordine non c'è
        #else
        let conParola: Bool = !Portachiavi.leggi().isEmpty
        #endif
        guard let r = comandi.richiesta, conParola else { return }
        comandi.richiesta = nil
        // 13 nov: ogni comando che apre JARVIS (Siri, una notifica: briefing, avviso, pioggia, Bea) è il signore che chiede qualcosa: la
        // voce dell'avvio sfuma appena icone e chat sono finite, e quello che ha chiesto non le finisce sopra.
        // 12.0 (16) (il signore: «dal tasto Azione c'è l'avvio sbagliato»): il tasto Azione no. L'avvio è identico a quello dall'icona
        // (voce intera, icone in alto sui bip del finale), poi il bip e JARVIS ascolta
        if r != .ascolta { Suoni.sfumaAvvio() }
        switch r {
        case .ascolta:
            jarvis.interrompi()
            // 7 nov notte (il signore: «se lo lancio dal tasto Azione il volume è basso»): durante l'avvio il microfono aspetta la fine
            // della musica, come aprendo dall'icona (col microfono aperto l'iPhone abbassa l'altoparlante e i tasti del volume non
            // regolano più la musica). A JARVIS già acceso il tasto Azione resta immediato.
            // 12.0 (14): la voce dell'avvio (JARVIS II) sfuma appena icone e chat sono finite: il signore vuole parlare
            if jarvis.avvioInCorso { ascoltaDopoAvvio = true } else { jarvis.ascoltaSubito() }
        case .briefing:
            Task { await jarvis.invia("Buongiorno Jarvis, il briefing per favore.") }
        case .leggi(let testo):
            // 15.0 (16) (debug dell'avvio): aperta toccando la notifica, l'ascolto lo apre la lettura quando finisce di parlare;
            // l'ascolto «di fine avvio» (300 ms dopo) poteva arrivare prima che la voce partisse e aprire il microfono sopra di lei
            ascoltaDopoAvvio = false
            jarvis.leggiEAscolta(testo)          // 15.0 (16) · issue 42: la ripete e ascolta la risposta
        case .diario(let domanda):
            ascoltaDopoAvvio = false             // 15.0 (16): come sopra, ascolta la lettura del diario
            jarvis.chiediDiario(domanda)
        case .guarda:
            jarvis.interrompi()
            jarvis.guardaAutomatico()
        case .beaSOS(let lat, let lon, let prova, let id):
            jarvis.interrompi()
            scheda = nil
            aiutoBea = AiutoBea(lat: lat, lon: lon, prova: prova)
            // visto: il cervello segna che l'avviso è stato aperto
            if id > 0 { Task { _ = await VistaVitals.chiama(["bea_sos_visto": id]) } }
            // 16.0 (35): dopo la chiamata risposta l'ha già detto al telefono: l'allarme si apre e basta
            if !ChiamataJarvis.prendiBeaDetta() { jarvis.leggi(prova ? "Prova del Tocco d'aiuto di Bea, Sir: funziona." : "Sir, Bea ha chiesto aiuto. La chiami subito.") }
        case .radar:
            apriReparto(.meteo)                      // la notifica della pioggia: il Meteo con RADAR in testa
        case .app:
            apriReparto(.app)                        // 15.0 (10): «Pronta: … La apro, Sir?», toccata: la sezione App
        case .obiettivo(let testo):
            // 15.0 (35): una buona nuova di un obiettivo, toccata: la sezione Obiettivi con la pagina dell'obiettivo (RegistroObiettivi
            // ha già l'id) e JARVIS la ripete a voce e ascolta, come ogni notifica (issue 42)
            ascoltaDopoAvvio = false
            apriReparto(.obiettivi)
            if !testo.isEmpty { jarvis.leggiEAscolta(testo) }   // 16.0 (35): vuoto dopo la chiamata (l'ha già sentita): la pagina e basta
        }
    }

    /// 22 dic (debug): i puntini di «sto facendo» solo se la frase non è già chiusa: si leggeva «La ascolto, Sir……» e «A che ora, Sir?…»
    private func conPuntini(_ s: String) -> String { ".!?…".contains(s.last ?? " ") ? s : s + "…" }

    /// La riga di stato con la tastiera aperta: la fase («PARLO», «LA ASCOLTO»…) e sotto la frase che sta sentendo,
    /// quello che sta facendo («Cerco sul web…») o l'avviso. Gli stessi testi che con la tastiera chiusa stanno sotto il reattore.
    private var rigaStato: some View {
        // solo cosa sente o cosa fa: i suggerimenti («tocchi il reattore…») qui non valgono, il reattore piccolo chiude la tastiera
        let frase: String = !jarvis.parziale.isEmpty ? jarvis.parziale : (jarvis.stato.map(conPuntini) ?? "")
        return VStack(alignment: .leading, spacing: 1) {                   // MARK XVI (23 dic, 05:09): allineata a sinistra col titolo
            Text(jarvis.etichettaFase)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .tracking(3)
                .foregroundStyle(Color.ciano)
                .contentTransition(.numericText())
                .animation(.easeOut(duration: 0.3), value: jarvis.fase)
            if let avviso = jarvis.avviso {
                Text(avviso)
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .lineLimit(1)
                    .frame(minHeight: 17, alignment: .leading)
            } else {
                DettoInChat(dock: dock, frase: frase, voce: !jarvis.parziale.isEmpty)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 2)
        .padding(.bottom, 2)
    }

    /// MARK XVI (il signore, 23 dic 05:09): con la chat aperta la frase detta ha una riga sempre pronta sotto la fase (la chat non salta quando
    /// arriva), la seconda si apre se serve. Col rullo dei nomi aperto resta una riga stretta alla sua sinistra: si leggono le ultime parole.
    private struct DettoInChat: View {
        @ObservedObject var dock: LenteDock
        let frase: String
        let voce: Bool
        @State private var alta = 1                   // quante righe servirebbero
        @State private var righe = 1                  // quante sono aperte

        var body: some View { let _ = RegistaTocco.conta("DettoInChat");
            let rullo = dock.x != nil
            Group {
                if rullo {
                    ViewThatFits(in: .horizontal) {
                        riga.lineLimit(1).fixedSize()
                        riga.lineLimit(1).fixedSize()
                            .frame(width: 176, alignment: .trailing)
                            .clipped()
                            .mask(LinearGradient(stops: [Gradient.Stop(color: .clear, location: 0), Gradient.Stop(color: .black, location: 0.22)],
                                                 startPoint: .leading, endPoint: .trailing))
                    }
                    .frame(width: 176, alignment: .leading)
                } else {
                    riga.lineLimit(2).truncationMode(.head)       // mentre parla si vede la fine della frase, quella appena detta
                        .fixedSize(horizontal: false, vertical: true)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in
                            alta = h > 24 ? 2 : 1
                            apri(alta)
                        }
                }
            }
            .frame(height: CGFloat(righe) * 17, alignment: .bottomLeading)
            .clipped()
            .onChange(of: rullo) { _, su in apri(su ? 1 : alta) }
        }

        /// La chat si accorcia (o si riallunga) insieme alla riga che si apre.
        private func apri(_ n: Int) {
            guard n != righe else { return }
            withAnimation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.2)) { righe = n }
        }

        private var riga: some View {
            Text(frase.isEmpty ? " " : frase)
                .font(.system(size: 13))
                .foregroundStyle(voce ? Color.white : Color.tenue)
        }
    }

    private var suggerimento: String {
        switch jarvis.fase {
        case .attesa:
            // 9 nov (logica approvata dal signore): la riga dice cosa sente in ciascuno dei tre stati
            if jarvis.micSpento { return "Non ascolto nulla · tocchi il reattore per parlare" }
            // 13 nov: durante la voce dell'avvio il microfono è chiuso e un tocco fa parlare (la voce sfuma, poi ascolta): «Mi parli · un
            // tocco: solo «Jarvis»» qui sarebbe falso. Le parole sono quelle di SPENTO, approvate il 9 nov
            if jarvis.avvioInCorso { return "Tocchi il reattore per parlare" }
            if jarvis.musicaSuona { return "Dica «Jarvis»: abbasso la musica" }
            if jarvis.riservato { return "Sento solo «Jarvis» · un tocco per tutto" }
            return "Mi parli · un tocco: solo «Jarvis»"
        case .ascolto: return "La ascolto, signore…"
        case .elaboro: return "Un momento…"
        case .parlo: return "Tocchi il reattore per interrompermi"
        }
    }

    /// Decisione 16 (24 ott): sotto questa larghezza (iPhone da 375 punti: SE 2ª e 3ª gen., 12 e 13 mini; 320 con lo Zoom
    /// dello schermo) il titolo con la tastiera aperta non va mai a capo e non tocca le icone (rete di sicurezza sul titolo).
    /// Da 390 punti in su (15 Pro compreso) resta tutto com'era.
    static let larghezzaStretta: CGFloat = 385
    /// MARK X (26 ott): il nome della versione sotto il titolo.
    static let marca = "MARK XVI"                        // 21 dic: MARK XVI, Version 16.0 build 35 (il signore: «prepariamo la mark XVI… nella nuova build 35»)
    // prima: "MARK XV"                         // 10 dic: MARK XV, Version 15.0 build 1 (il signore, 11:30: «questa build sarà incredibile, sarà la Mark 15»)
    // prima: "MARK XIV"                        // 3 dic: MARK XIV, Version 14.0 build 1 (il signore: «penso che sia il momento della 14, nuovo cervello»)
    /// MARK X: il posto di ogni icona in alto nell'arrivo da destra (da sinistra a destra). Studio e Social arrivano con le tappe 2 e 3.
    /// 15.0 (10) (12 dic, il signore: «App per prima»): sette icone, App prima di Social, come il mockup MARK XV.
    /// 15.0 (35) (21 dic, il signore: «una sezione sua, con l'icona in alto tra Workshop e Social»): otto icone, Obiettivi seconda.
    enum postoTesta { static let app = 0, obiettivi = 1, social = 2, musica = 3, studio = 4, sistemi = 5, cestino = 6, impostazioni = 7, totale = 8 }
    /// 5 nov (il signore: «vanno distanziate un minimo»): il margine per lato di ogni icona in alto, 3,5 punti (era 2): fra due
    /// icone 3 punti in più, e un tocco più largo. Con la tastiera aperta resta 1 (lì c'è il reattore piccolo).
    /// 15.0 (35) (21 dic, il signore: «testata e avvio identici all'app», con Obiettivi): 1,9375 = (14 × 3,5 − 18) / 16, con le stesse
    /// correzioni per icona: le 8 icone occupano esattamente il posto delle 7, titolo e bordo destro restano dove sono e lo spazio a
    /// vista fra le icone resta uguale fra tutte. Con la tastiera 0,5 (era 1), come il mockup.
    static let margineDock: CGFloat = 1.9375
    static let margineMini: CGFloat = 0.5

    /// `mini`: con la tastiera aperta (solo iPhone) qui c'è il posto del reattore piccolo, tra il titolo e i tasti: il reattore vero
    /// ci vola sopra dal centro (`reattoreVolante`). Build 23: le icone sono quattro (MUSICA, SISTEMI, cestino, Impostazioni); come nel
    /// mockup («.telefono.b23») le icone hanno 1 punto in meno per lato e, con la tastiera aperta, le lettere del titolo 1 punto più vicine:
    /// così il reattore piccolo non tocca né il titolo né le icone.
    /// `stretta`: schermo più stretto di `larghezzaStretta` (decisione 16): il titolo non va mai a capo e non tocca le icone.
    /// Il titolo su una riga, a misura fissa (20 punti, spaziatura 5 come il mockup): l'ultimo punto attaccato alla S.
    ///
    private func titoloJarvis(spazio: CGFloat, misura: CGFloat) -> some View {
        (Text("J.A.R.V.I.").tracking(spazio) + Text("S."))
            .font(.system(size: misura, weight: .bold, design: .monospaced))
            .lineLimit(1)
            .fixedSize()
    }

    private func intestazione(mini: Bool = false, stretta: Bool = false) -> some View {
        HStack(alignment: .rigaMark, spacing: 0) {          // le icone sulla stessa riga di «MARK VIII», strette tra loro
            VStack(alignment: .leading, spacing: 2) {
                // l'ultimo punto attaccato alla S (la spaziatura delle lettere lo staccava)
                // 26 ott (foto del signore): con la tastiera aperta e 7 icone in testata, sul 15 Pro restano ~192 punti e il titolo ne
                // vuole ~208: la «S.» andava a capo. Ora prima si stringe solo lo spazio tra le lettere (le lettere restano uguali, come il
                // mockup b32), poi, solo se ancora non ci sta, il testo; sempre su una riga, mai tagliato.
                // 26 ott notte (video del signore 23:03: «la scritta JARVIS che vola»): chiusa la tastiera, il titolo saltava fin
                // sotto l'ora per 1,5 s mentre MARK X e le icone restavano al loro posto. Lo spostava ViewThatFits, che cambiando
                // misura (stretta con la tastiera, larga senza) rimetteva il titolo fuori dall'area sicura in alto. Ora il titolo è
                // un testo solo, sempre lo stesso: le misure possibili si contano a parte (nascoste) e si sceglie la più larga che
                // entra nel posto libero accanto alle icone. Stesse misure e stesso ordine di prima.
                // 26 ott notte (il signore: «la scritta JARVIS deve rimanere ferma, bastava impaginare bene»): una misura sola, quella
                // del mockup approvato (20 punti, spaziatura 5), uguale con e senza tastiera: niente più cambi di misura né salti.
                titoloJarvis(spazio: stretta ? 2 : 5, misura: stretta ? 18 : 20)
                    .foregroundStyle(.white)
                    .shadow(color: .ciano.opacity(0.5), radius: 10)
                    .shadow(color: .white.opacity(bagliore ? 0.38 : 0), radius: 7)      // MARK X: bagliore bianco, si accende una volta e resta
                    .shadow(color: .white.opacity(bagliore ? 0.15 : 0), radius: 16)
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    // NOMI (il signore, 27 dic, sul mockup «JARVIS Avvio»): AVVIO fermo e accanto il nome della sezione che si accende
                    ScrittaAvvio(testo: sottotitolo, nome: nomeAvvio)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .tracking(3)
                    // 8 nov · CUFFIE (il signore: «scritta piccola con logo cuffie, finché sono collegate, non invadente… accanto a
                    // MARK XI»): «· EARPODS» sulla stessa riga, stesso carattere e grigio, come il mockup v285; con la tastiera no
                    if !mini && cuffieInVista { IndicatoreCuffie() }
                }
                .alignmentGuide(.rigaMark) { d in d[VerticalAlignment.center] }
            }
            .frame(maxWidth: .infinity, alignment: .leading)          // tutto il posto libero accanto alle icone (prima: lo Spacer)
            .opacity(acceso ? 1 : 0)
            .offset(x: acceso ? 0 : -12)
            if mini {
                // il posto del reattore piccolo (34 punti): il reattore vero ci arriva volando e, toccato, chiude la tastiera e basta
                Button { Aptica.click(); tastiera = false } label: {              // 26 dic: come il reattore piccolo che ci sta sopra
                    Color.clear
                        .frame(width: 22, height: 34)               // MARK X (mockup b32): della misura delle icone, 5 dal titolo e 2 dalle icone
                        .contentShape(Rectangle())                  // si tocca tutto il quadrato, non solo il disegno
                }
                .anchorPreference(key: PostiReattore.self, value: .bounds) { ["piccolo": $0] }
                .padding(.leading, 5).padding(.trailing, 2)
                .alignmentGuide(.rigaMark) { d in d[VerticalAlignment.center] }
                .accessibilityHidden(true)                          // per VoiceOver c'è il reattore stesso («Chiudi la tastiera»)
            }
            // 15.0 (10): APP, la prima in alto (la bacchetta del mockup, stesso tratto delle altre)
            Button { toccaDock(ContentView.postoTesta.app) } label: {
                IconaBacchetta()
                    .frame(width: 18, height: 18)
                    .foregroundStyle(Color.ciano)
                    .padding(.vertical, 8).padding(.horizontal, mini ? ContentView.margineMini : ContentView.margineDock)
                    .contentShape(Rectangle())
            }
            .alignmentGuide(.rigaMark) { d in d[VerticalAlignment.center] }
            .anchorPreference(key: PostiTesta.self, value: .bounds) { [ContentView.postoTesta.app: $0] }
            .arrivoTesta(ContentView.postoTesta.app, arrivate: testaArrivate, olo: oloStile)
            .modifier(PostoDock(dock: dock, indice: ContentView.postoTesta.app))
            .accessibilityLabel("Workshop")
            // 15.0 (35): OBIETTIVI, la seconda in alto (il mirino del mockup, stesso tratto delle altre), fra Workshop e Social
            Button { toccaDock(ContentView.postoTesta.obiettivi) } label: {
                IconaObiettivi()
                    .frame(width: 18, height: 18)
                    .foregroundStyle(Color.ciano)
                    .padding(.vertical, 8).padding(.horizontal, mini ? ContentView.margineMini : ContentView.margineDock)
                    .contentShape(Rectangle())
            }
            .alignmentGuide(.rigaMark) { d in d[VerticalAlignment.center] }
            .anchorPreference(key: PostiTesta.self, value: .bounds) { [ContentView.postoTesta.obiettivi: $0] }
            .arrivoTesta(ContentView.postoTesta.obiettivi, arrivate: testaArrivate, olo: oloStile)
            .modifier(PostoDock(dock: dock, indice: ContentView.postoTesta.obiettivi))
            .accessibilityLabel("Obiettivi")
            // MARK X: SOCIAL (Instagram di @kingrusto, il glifo ufficiale in ciano); dalla 15.0 (10) dopo APP
            Button { toccaDock(ContentView.postoTesta.social) } label: {
                IconaSocial()
                    .foregroundStyle(Color.ciano)
                    .padding(.vertical, 8).padding(.horizontal, mini ? ContentView.margineMini : ContentView.margineDock)   // MARK X: 6 icone, 2 per lato (mockup b32); con la tastiera 1
                    .contentShape(Rectangle())
            }
            .alignmentGuide(.rigaMark) { d in d[VerticalAlignment.center] }
            .anchorPreference(key: PostiTesta.self, value: .bounds) { [ContentView.postoTesta.social: $0] }   // 20 nov: qui si posa l'ologramma (sul tasto, come nella 13.6 (1))
            .arrivoTesta(ContentView.postoTesta.social, arrivate: testaArrivate, olo: oloStile)
            .modifier(PostoDock(dock: dock, indice: ContentView.postoTesta.social))
            .accessibilityLabel("Social")
            // build 23: MUSICA, prima di SISTEMI (il vinile olografico del mockup)
            Button { toccaDock(ContentView.postoTesta.musica) } label: {
                VinileDock()                                        // 9 nov notte: gira mentre la musica suona
                    .frame(width: 18, height: 18)
                    .foregroundStyle(Color.ciano)
                    // 27 ott notte (il signore): il disco un poco più a destra, verso Studio
                    .padding(.vertical, 8).padding(.leading, (mini ? ContentView.margineMini : ContentView.margineDock) + 0.6).padding(.trailing, (mini ? ContentView.margineMini : ContentView.margineDock) - 0.6)
                    .contentShape(Rectangle())
            }
            .alignmentGuide(.rigaMark) { d in d[VerticalAlignment.center] }
            .anchorPreference(key: PostiTesta.self, value: .bounds) { [ContentView.postoTesta.musica: $0] }   // 20 nov: qui si posa l'ologramma (sul tasto, come nella 13.6 (1))
            .arrivoTesta(ContentView.postoTesta.musica, arrivate: testaArrivate, olo: oloStile)
            .modifier(PostoDock(dock: dock, indice: ContentView.postoTesta.musica))
            .accessibilityLabel("Musica")
            // MARK X: STUDIO, subito dopo MUSICA (ordine deciso dal signore: Social, Musica, Studio, Sistemi, Cestino, Impostazioni)
            Button { toccaDock(ContentView.postoTesta.studio) } label: {
                IconaStudio(pieno: true)                            // 27 ott: alta 15 punti come le altre 5 (misurate sulla foto), cubo più grande
                    .frame(width: 18, height: 18)                       // 27 ott notte (il signore): Studio più grande, armonico con le altre (20 un filo troppo)
                    .foregroundStyle(Color.ciano)
                    // 27 ott: il riquadro è 2 punti più stretto di prima ma il disegno quasi uguale: +0,75 per lato e la distanza a vista
                    // dalle icone vicine resta quella di sempre (~7,5 punti, misurata sulla foto), uguale tra tutte e 6
                    .padding(.vertical, 8)
                    .padding(.leading, (mini ? ContentView.margineMini : ContentView.margineDock) + 0.55).padding(.trailing, (mini ? ContentView.margineMini : ContentView.margineDock) + 0.25)   // spazi a vista uguali
                    .contentShape(Rectangle())
            }
            .alignmentGuide(.rigaMark) { d in d[VerticalAlignment.center] }
            .anchorPreference(key: PostiTesta.self, value: .bounds) { [ContentView.postoTesta.studio: $0] }   // 20 nov: qui si posa l'ologramma (sul tasto, come nella 13.6 (1))
            .arrivoTesta(ContentView.postoTesta.studio, arrivate: testaArrivate, olo: oloStile)
            .modifier(PostoDock(dock: dock, indice: ContentView.postoTesta.studio))
            .accessibilityLabel("Studio")
            Button { toccaDock(ContentView.postoTesta.sistemi) } label: {
                Image(systemName: "server.rack")
                    .font(.system(size: 11.8, weight: .semibold))   // 27 ott notte (il signore): linee spesse come Social (1,33 pt, misurate sulla foto)                      // 27 ott notte (il signore: «sembra sempre grande»): larga e piena di righe, a vista pesa di più: 13,5 × 10,5 pt
                    .foregroundStyle(Color.ciano)
                    .padding(.vertical, 8).padding(.horizontal, mini ? ContentView.margineMini : ContentView.margineDock)   // MARK X: 6 icone, 2 per lato (mockup b32); con la tastiera 1
                    .contentShape(Rectangle())          // 27 ott (il signore): niente alone intorno all'icona col menu aperto
            }
            .alignmentGuide(.rigaMark) { d in d[VerticalAlignment.center] }
            .anchorPreference(key: PostiTesta.self, value: .bounds) { [ContentView.postoTesta.sistemi: $0] }   // 20 nov: qui si posa l'ologramma (sul tasto, come nella 13.6 (1))
            .arrivoTesta(ContentView.postoTesta.sistemi, arrivate: testaArrivate, olo: oloStile)
            .modifier(PostoDock(dock: dock, indice: ContentView.postoTesta.sistemi))
            .accessibilityLabel("Sistemi")
            Button { toccaDock(ContentView.postoTesta.cestino) } label: {
                Image(systemName: "trash")
                    .font(.system(size: 13.9, weight: .semibold))                      // 27 ott notte (misurato: 15 × 17,3 pt a 16): lato maggiore 15 pt come le altre; tratto leggero come Social e Musica (foto 02:49: il tratto pieno le faceva sembrare più grandi)
                    .foregroundStyle(Color.ciano)
                    // 27 ott (misurato sulla foto: SISTEMI-cestino 7,3 punti, gli altri 7): 0,3 in meno a sinistra
                    .padding(.vertical, 8).padding(.leading, (mini ? ContentView.margineMini : ContentView.margineDock) - 0.8)   /* 27 ott notte: SISTEMI-cestino era troppo larga */.padding(.trailing, (mini ? ContentView.margineMini : ContentView.margineDock) + 0.35)   // foto 02:49: cestino-impostazioni 6,3 → 7
                    .contentShape(Rectangle())          // 13.1: si tocca tutto il riquadro, come le altre icone in alto (prima solo il disegno)
            }
            .alignmentGuide(.rigaMark) { d in d[VerticalAlignment.center] }
            .anchorPreference(key: PostiTesta.self, value: .bounds) { [ContentView.postoTesta.cestino: $0] }   // 20 nov: qui si posa l'ologramma (sul tasto, come nella 13.6 (1))
            .arrivoTesta(ContentView.postoTesta.cestino, arrivate: testaArrivate, olo: oloStile)
            .modifier(PostoDock(dock: dock, indice: ContentView.postoTesta.cestino))
            .accessibilityLabel("Pulisci la conversazione")
            .confirmationDialog("Pulire la conversazione?", isPresented: $chiediPulizia, titleVisibility: .visible) {
                Button("Pulisci", role: .destructive) { svuotaChat() }
                Button("Annulla", role: .cancel) {}
            } message: {
                Text("Memoria e note di JARVIS restano: si cancella solo la chat sullo schermo.")
            }
            Button { toccaDock(ContentView.postoTesta.impostazioni) } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 14.4, weight: .regular))                      // 27 ott notte (misurata: 17,7 × 17,7 pt a 17): lato maggiore 15 pt come le altre
                    .foregroundStyle(Color.ciano)
                    .padding(.vertical, 8).padding(.leading, (mini ? ContentView.margineMini : ContentView.margineDock) + 0.35).padding(.trailing, mini ? ContentView.margineMini : ContentView.margineDock)   // foto 02:49: spazio 7
                    // 9 nov notte (il signore: «l'icona di impostazioni mi piace che si animi all'avvio e alla chiusura… aggiungiamola»):
                    // la rotella gira di un quarto aprendo Impostazioni e torna chiudendo, ora anche nel mockup
                    .rotationEffect(.degrees(mostraImpostazioni ? 90 : 0))
                    .animation(.spring(duration: 0.5), value: mostraImpostazioni)
                    .contentShape(Rectangle())          // 13.1: si tocca tutto il riquadro, come le altre icone in alto (prima solo il disegno)
            }
            .alignmentGuide(.rigaMark) { d in d[VerticalAlignment.center] }
            .anchorPreference(key: PostiTesta.self, value: .bounds) { [ContentView.postoTesta.impostazioni: $0] }   // 20 nov: qui si posa l'ologramma (sul tasto, come nella 13.6 (1))
            .arrivoTesta(ContentView.postoTesta.impostazioni, arrivate: testaArrivate, olo: oloStile)
            .modifier(PostoDock(dock: dock, indice: ContentView.postoTesta.impostazioni))
            .accessibilityLabel("Impostazioni")
        }
        .buttonStyle(StileStark())
        // MARK XI: sul Mac il puntatore sopra le icone le ingrandisce (senza premere), con il click per icona
        .onContinuousHover(coordinateSpace: .global) { fase in
            guard ProcessInfo.processInfo.isiOSAppOnMac, testaArrivate >= ContentView.postoTesta.totale else { return }
            switch fase {
            case .active(let p): if sulDock(p) { dock.segui(p.x, mac: true) } else if dock.x != nil { dock.lascia() }
            case .ended: if dock.x != nil { dock.lascia() }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        // 20 nov · avvio SINGOLO: la testata misurata (sotto di lei, a destra, nasce la tab e lì nasce l'anello degli ologrammi).
        // «transform»: si AGGIUNGE ai posti delle 6 icone che arrivano da dentro (13.6 (3): con `anchorPreference` li sostituiva e
        // la scena non partiva mai)
        .transformAnchorPreference(key: PostiTesta.self, value: .bounds) { posti, riquadro in posti[AvvioOlografico.testata] = riquadro }
        // 26 ott sera (testata «non fluida» con la tastiera): sul 15 Pro, aprendo la tastiera arriva il posto del reattore piccolo e il
        // titolo a spaziatura 5 non ci stava più: scattava di colpo a una spaziatura più stretta (prima rimpiccioliva di colpo). Ora fa
        // posto la testata, non il titolo: le icone si avvicinano di 1 punto per lato e lo spazio vuoto prima delle icone può arrivare a 0
        // (20 punti, ne servivano ~16), e tutto scivola insieme. Il titolo resta identico al mockup b32 (lettere e spaziatura uguali);
        // ViewThatFits resta solo per gli iPhone più stretti (SE).
        .animation(ContentView.curvaTastiera, value: mini)
    }

    /// Scorciatoie in alto: per aggiungere una funzione nuova basta una riga in più qui.
    /// In quattro gruppi, separati da una linea sottile:
    /// LA GIORNATA (cosa c'è oggi) · IL SIGNORE (come sta) · I SENSI (cosa vede e sente JARVIS) · STRUMENTI.
    /// In quattro gruppi lungo i tre quarti di cerchio attorno al reattore, da sinistra in basso verso destra in basso:
    /// BIOMETRICS (come sta) · OPERATIONS (la giornata) · PERCEPTION (cosa vede e sente JARVIS) · ENGINEERING (8 nov: i nomi in
    /// inglese, scelta del signore; prima SIGNORE · DAILY · SENSI · STRUMENTI).
    private var scorciatoie: [(gruppo: String, icona: String, nome: String, azione: () -> Void)] {
        [
            ("BIOMETRICS", "book.closed", "Diario", { tastiera = false; scheda = .diario }),
            ("BIOMETRICS", "person.2.wave.2", "Confidente", { tastiera = false; mostraConfidente = true }),
            ("BIOMETRICS", "waveform.path.ecg", "Vitals", { tastiera = false; mostraVitals = true }),
            ("BIOMETRICS", "bed.double", "Sonno", { tastiera = false; scheda = .sonno }),
            ("BIOMETRICS", "heart", "Cuore", { tastiera = false; scheda = .cuore }),
            ("BIOMETRICS", "figure.pilates", "Trainer", { tastiera = false; jarvis.interrompi(); jarvis.allenatore = true }),

            ("OPERATIONS", "sun.horizon", "Briefing", { tastiera = false; scheda = .briefing }),
            ("OPERATIONS", "cloud.sun", "Meteo", { tastiera = false; scheda = .meteo }),
            ("OPERATIONS", "envelope.badge", "Email", { tastiera = false; scheda = .email }),
            ("OPERATIONS", "envelope", "Messaggi", { tastiera = false; scheda = .messaggi }),
            ("OPERATIONS", "cart", "Spesa", { tastiera = false; scheda = .spesa }),

            ("PERCEPTION", "eye", "Occhi", { tastiera = false; jarvis.guardaManuale() }),
            ("PERCEPTION", "fork.knife", "Cucina", { tastiera = false; jarvis.guardaCucina() }),
            ("PERCEPTION", "barcode.viewfinder", "Scanner", { tastiera = false; scheda = .scanner }),
            ("PERCEPTION", "shazam.logo", "Shazam", { tastiera = false; jarvis.interrompi(); scheda = .shazam }),
            ("PERCEPTION", "photo.on.rectangle", "Foto", { tastiera = false; scheda = .foto }),

            ("ENGINEERING", "brain.head.profile", "Ricordi", { tastiera = false; guidaRicordi = false; salvaRicordi = false; mostraRicordi = .traccia }),   // build 22: si apre su TRACCIA, come nel mockup
            ("ENGINEERING", "globe.europe.africa", "Interprete", { tastiera = false; apriInterprete() }),
            ("ENGINEERING", "globe", "Browser", { tastiera = false; mostraBrowser = true }),   // 13.1: la tastiera di JARVIS si chiude, come per le altre icone
            ("ENGINEERING", "music.note.list", "Serata", { tastiera = false; scheda = .serata }),
            ("ENGINEERING", "phone", "Telefono", { tastiera = false; scheda = .telefono }),
            ("ENGINEERING", "cube.transparent", "LiDAR", { tastiera = false; jarvis.interrompi(); mostraLidar = true }),
        ]
    }

    private func chiedi(_ frase: String, nascosto: String? = nil) {
        tastiera = false
        Task { await jarvis.invia(frase, nascosto: nascosto) }
    }

    /// Le icone in corona attorno al reattore, divise per gruppo con un arco e il nome del gruppo.
    /// All'avvio ogni icona appare grande e trasparente e in pochi millisecondi si restringe e si accende, una dopo l'altra.
    private static let raggioCorona: CGFloat = 160
    private static let latoCorona: CGFloat = 372

    /// Angolo (in radianti) di ogni icona sui tre quarti di cerchio: da sinistra in basso, su per la sinistra,
    /// sopra il reattore e giù per la destra. Il quarto in basso resta libero per la chat.
    /// I gruppi occupano archi proporzionali, separati da un vuoto.
    private var angoli: [Double] {
        let elenco = scorciatoie
        let gruppi = elenco.map(\.gruppo).reduce(into: [String]()) { if $0.last != $1 { $0.append($1) } }
        let inizio = 0.75 * .pi, fine = 2.25 * .pi                      // 135° → 405°, sul lato in basso niente
        let vuoto = 0.04 * 2 * .pi                                       // spazio tra un gruppo e l'altro
        let utile = (fine - inizio) - vuoto * Double(gruppi.count - 1)
        let passo = utile / Double(elenco.count - 1)
        var out: [Double] = []
        var a = inizio
        for (k, s) in elenco.enumerated() {
            if k > 0 && elenco[k - 1].gruppo != s.gruppo { a += vuoto }
            out.append(a)
            a += passo
        }
        // il passo è calcolato sugli intervalli tra le icone: l'ultima cade esattamente a 405°
        // INTELLIGENCE chiude il cerchio in basso (90°), con lo stesso passo della corona
        let centro = 2.5 * Double.pi
        let n = intelligence.count
        for j in 0..<n { out.append(centro + (Double(j) - Double(n - 1) / 2) * passo) }
        return out
    }

    /// La corona più INTELLIGENCE, nell'ordine di accensione.
    private var tutteLeIcone: [(gruppo: String, icona: String, nome: String, azione: () -> Void)] {
        scorciatoie + intelligence.map { (gruppo: "INTELLIGENCE", icona: $0.icona, nome: $0.nome, azione: $0.azione) }
    }

    /// Il centro del HUD: la corona col reattore, lo stato, la telemetria, la frase in corso e gli avvisi.
    /// Sull'iPhone il reattore non sta qui dentro ma sopra (`reattoreVolante`): qui c'è solo il suo posto, da cui vola nella barra in alto.
    private var centroHUD: some View {
        VStack(spacing: 0) {
            corona(reattoreFuori: telefono)
                .padding(.top, 26)        // il reattore più verso il centro dello schermo
            testiHUD
                .modifier(ScritteSottoCerchi(palco: palco, soloSuggerimento: false))         // MARK XVI: coi cerchi scendono, sotto c'è INTELLIGENCE
                .contentShape(Rectangle())
                .highPriorityGesture(tiraGiuTendina)
        }
    }

    /// Sotto il reattore: lo stato, la telemetria, la frase che sta dicendo (o il suggerimento) e gli avvisi.
    private var testiHUD: some View {
        VStack(spacing: 0) {
            Text(jarvis.etichettaFase)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .tracking(4)
                .foregroundStyle(Color.ciano)
                .contentTransition(.numericText())
                .animation(.easeOut(duration: 0.3), value: jarvis.fase)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { if !palco.fisica.attiva { Pagine.condivisa.fase = $0 } }   // 13.7: la tab PAGINE si ferma prima
                .padding(.top, 8)
            Group { if RegistaTocco.acceso { Text("BANCO DEL TOCCO").font(.system(size: 10, design: .monospaced)).foregroundStyle(Color.tenue) } else { TelemetriaHUD(fase: jarvis.fase) } }
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { if !palco.fisica.attiva { Pagine.condivisa.tele = $0 } }
                .padding(.top, 4)
                .opacity(acceso ? 1 : 0)
            if !jarvis.diagnosiMac.isEmpty {         // solo sul Mac: cosa sente il microfono in attesa
                Text(jarvis.diagnosiMac)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Color.tenue)
                    .lineLimit(1)
                    .padding(.top, 2)
            }

            Text(!jarvis.parziale.isEmpty ? jarvis.parziale : (jarvis.stato.map(conPuntini) ?? suggerimento))
                .font(.system(size: 15))
                .foregroundStyle(jarvis.parziale.isEmpty ? Color.tenue : .white)
                .multilineTextAlignment(.center)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { if !palco.fisica.attiva { Pagine.condivisa.sugg = $0 } }   // 13.7: la tab PAGINE finisce sopra
                .padding(.horizontal, 24)
                .frame(minHeight: 44)
                .modifier(ScritteSottoCerchi(palco: palco, soloSuggerimento: true, resta: !jarvis.parziale.isEmpty || jarvis.stato != nil))

            if let avviso = jarvis.avviso {
                Text(avviso)
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
        }
    }

    /// `reattoreFuori`: il reattore lo disegna `reattoreVolante` (iPhone), qui resta il suo posto (240 × 240), misurato.
    private func corona(reattoreFuori: Bool = false) -> some View {
        let elenco = tutteLeIcone
        let ang = angoli
        let r = ContentView.raggioCorona
        // il cerchio ora è intero: in basso c'è INTELLIGENCE, con il suo nome sotto le icone
        let altezza = ContentView.latoCorona / 2 + r + 40
        return ZStack {
            // il reattore al centro, della misura di sempre (sull'iPhone solo il suo posto: il reattore vola sopra)
            if reattoreFuori {
                Color.clear
                    .frame(width: 240, height: 240)
                    .anchorPreference(key: PostiReattore.self, value: .bounds) { ["grande": $0] }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            } else {
                Button { toccaReattore(piccolo: false) } label: { reattore }
                    .buttonStyle(StileStark())
                    // 9 nov (logica approvata dal signore): pressione lunga sul reattore = microfono SPENTO (sordo); un tocco lo riaccende
                    .simultaneousGesture(LongPressGesture(minimumDuration: 0.6).onEnded { _ in if !palco.occupato { jarvis.spegniMicrofono(daDito: true) } })
                    .scaleEffect(acceso ? 1 : 0.7)
                    .opacity(acceso ? 1 : 0)
                    .accessibilityLabel("Parla con Jarvis")
                    .modifier(VeloRuota(ruota: ruota))
                ologramma
                scenaPalco(piccolo: false)
            }
            // MARK XVI: le icone le disegna il palco, tutte insieme (prima 27 tasti ricalcolati a ogni fotogramma). Qui restano per VoiceOver e
            // per le mani di JARVIS: un tasto vero per ogni sezione, al suo posto
            Color.clear
                .frame(width: ContentView.latoCorona, height: ContentView.latoCorona)
                .accessibilityChildren {
                    ForEach(Array(elenco.enumerated()), id: \.offset) { k, s in
                        Button(s.nome) { toccaIcona(k) }
                            .frame(width: 38, height: 38)
                            .position(x: ContentView.latoCorona / 2 + r * CGFloat(cos(ang[k])), y: ContentView.latoCorona / 2 + r * CGFloat(sin(ang[k])))
                    }
                }
        }
        .frame(maxWidth: .infinity).frame(height: ContentView.latoCorona)          // largo quanto lo schermo: i nomi non vengono tagliati
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { q in
            rettCorona = q
            palco.rett = q
            palco.lato = ContentView.latoCorona
            Pagine.condivisa.anello = (rett: q, angoli: ang, raggio: r, lato: ContentView.latoCorona)   // 13.7: il posto della tab PAGINE
        }
        .contentShape(Rectangle())
        .highPriorityGesture(gestoCorona)                                          // MARK XI: la tendina (le icone, i cerchi e la ruota sono del palco)
        .frame(maxWidth: .infinity).frame(height: altezza, alignment: .top)       // sotto resta lo spazio per la chat
    }

    /// MARK XVI: quello che sta attorno al reattore e sopra di lui: le icone di vetro, i cinque cerchi, il tasto VISTA. `piccolo`: si scrive,
    /// le icone volano via col reattore, rimpicciolendo con lui.
    @ViewBuilder private func scenaPalco(piccolo: Bool) -> some View {
        VistaAnello(palco: palco)
            .scaleEffect(piccolo ? ContentView.latoMini / ContentView.latoReattore : 1)
            .opacity(piccolo ? 0 : 1)
        VistaCerchi(palco: palco)
        TastoVista(palco: palco, nascosto: piccolo || !jarvis.parziale.isEmpty || jarvis.avviso != nil)
            .offset(x: 160, y: 243)
    }

    /// Il reattore toccato: parla (o, piccolo, chiude la tastiera e basta). Se il dito era del palco (un cerchio sopra il reattore, un
    /// pizzico) non è un tocco sul reattore.
    private func toccaReattore(piccolo: Bool) {
        guard !palco.occupato else { return }
        #if DEBUG && os(iOS)
        if RegistaTocco.acceso { RegistaTocco.condiviso.preso("reattore"); if !piccolo { return } }
        #endif
        tastiera = false                                   // piccolo: chiude la tastiera e basta
        // 26 dic (il signore: «ma sì, mettilo dai, il tocco leggero»): piccolo dà il tocco leggero, senza click; il grande ha già il suo
        if piccolo { Aptica.click() } else { jarvis.toccaReattore() }
    }

    /// Un'icona toccata (sull'anello, dentro un cerchio, al centro della ruota, da VoiceOver): apre la sua sezione.
    private func toccaIcona(_ k: Int) {
        let elenco = tutteLeIcone
        guard elenco.indices.contains(k) else { return }
        let s = elenco[k]
        guard !(jarvis.fase == .elaboro && s.nome != "Browser" && (s.gruppo != "INTELLIGENCE" || s.nome == "Bea")) else { return }
        palco.sezioneAperta()                               // l'ologramma si spegne, i cerchi aperti si richiudono
        Suoni.tocco()
        if ["Occhi", "Cucina"].contains(s.nome) { iconaAttiva = k }
        s.azione()
    }

    /// Le icone, i loro angoli e le dita: una volta, quando la schermata c'è.
    private func preparaPalco() {
        palco.prepara(tutteLeIcone.map { (gruppo: $0.gruppo, icona: $0.icona, nome: $0.nome) }, angoli: angoli)
        palco.apri = { k in toccaIcona(k) }
        palco.pizzicoIniziato = { if tendinaTrascina != 0, !tendinaAperta { chiudiTendina() } }
        palco.sgombra = {                                                        // un comando a voce per l'interfaccia: la sezione davanti va da parte, viva
            let davanti = pila.voceDavanti != nil
            liberaSopra()
            if davanti || naviga.modo == .sfoglio { naviga.chiesta = .aggancio }     // anche dalle pagine olografiche
        }
        palco.installa()
        Task { @MainActor in                                                      // la finestra può arrivare un attimo dopo
            for _ in 0..<20 where !palco.installato {
                try? await Task.sleep(for: .milliseconds(100))
                palco.installa()
            }
        }
    }

    /// Il lato della ghiera del reattore (MARK XVI: 320, prima 290).
    static let latoReattore: CGFloat = 320

    /// Il reattore: la ghiera, il cuore e le coordinate, nel quadrato di 240 (quello che si tocca).
    private var reattore: some View {
        ZStack {
            // MARK XVI (22 dic, 15:26): «quello di oggi, più grande»: 320 punti invece di 290, il cuore in proporzione (308 → 340)
            if RegistaTocco.acceso {                                                            // banco: il cuore fermo, il Mac di GitHub disegna piano
                Circle().fill(Color.ciano.opacity(0.12)).overlay(Circle().stroke(Color.ciano.opacity(0.5), lineWidth: 2)).frame(width: ContentView.latoReattore, height: ContentView.latoReattore)
            } else {
            VetroReattore(caldo: caldoVetro).frame(width: ContentView.latoReattore, height: ContentView.latoReattore)
            AnelliHUD(fase: jarvis.fase).frame(width: ContentView.latoReattore, height: ContentView.latoReattore)
            Reattore(fase: jarvis.fase, piccolo: telefono && !reattoreGrande).frame(width: 340, height: 340)        // 7 nov sera (il signore: «140 il cuore»): era 220
            EtichetteGhiera(fase: jarvis.fase, palco: palco).frame(width: ContentView.latoReattore, height: ContentView.latoReattore)   // le coordinate sopra il cuore, niente sopra di loro
            }
        }
        .frame(width: 240, height: 240)
        // MARK XI: si tocca il cerchio del reattore, non il quadrato degli anelli (290): l'anello delle icone resta della ruota
        .contentShape(Circle())
    }

    /// Il lato del reattore piccolo nella barra in alto (tastiera aperta): gli anelli da 290 rimpiccioliti a 34.
    static let latoMini: CGFloat = 26                  // 26 ott notte: il disegno visibile del reattore grande quanto le icone (con 18 era più piccolo)

    /// Build 23, come nel mockup («vola»): un reattore solo, che con la tastiera vola dal suo posto al centro al posto piccolo nella
    /// barra in alto (tra «J.A.R.V.I.S.» e le icone) rimpicciolendo, e ritorno, nello stesso tempo e con la stessa curva della
    /// tastiera di iOS (keyboardWillShow / keyboardWillHide). Solo posizione e scala: non sparisce al centro per ricomparire in alto.
    @ViewBuilder private func reattoreVolante(_ posti: [String: Anchor<CGRect>]) -> some View {
        let piccolo = !reattoreGrande
        GeometryReader { g in
            if telefono, let posto = posti[piccolo ? "piccolo" : "grande"] {     // iPad e Mac: il reattore resta nella corona
                let r = g[posto]
                Button { toccaReattore(piccolo: piccolo) } label: { reattore }
                .buttonStyle(StileStark())
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.6).onEnded { _ in if !piccolo, !palco.occupato { jarvis.spegniMicrofono(daDito: true) } })   // 9 nov: SPENTO
                .scaleEffect(piccolo ? ContentView.latoMini / ContentView.latoReattore : (acceso ? 1 : 0.7))
                .shadow(color: .ciano.opacity(piccolo ? 0.85 : 0), radius: 3)       // MARK X (mockup b32): piccolo, ma luminoso
                .opacity(acceso ? 1 : 0)
                .position(x: r.midX, y: r.midY)
                .highPriorityGesture(tiraGiuTendina)                    // giù col dito dal reattore: la tendina PROTOCOLLI, come prima
                // 1 gen (il robot, iOS 18.6): da piccolo, preso in pieno, il tocco non arrivava (di lato sì, 4 volte su 4). Lo prende il tasto della testata che gli
                // sta sotto (`intestazione`, il suo posto): chiude la tastiera allo stesso modo, e da lì si tira giù anche la tendina
                .allowsHitTesting(!piccolo)
                .accessibilityLabel(piccolo ? "Chiudi la tastiera" : "Parla con Jarvis")
                .modifier(VeloRuota(ruota: ruota))
                if !piccolo {
                    ologramma.position(x: r.midX, y: r.midY)            // MARK XI: l'ologramma dell'icona in alto, al posto del reattore
                }
                ZStack { scenaPalco(piccolo: piccolo) }
                    .position(x: r.midX, y: r.midY)                     // MARK XVI: le icone e i cerchi, sopra il reattore e insieme a lui
            }
        }
    }

    /// Il volo del reattore (e con lui la chat che sale, la riga di stato, le icone che si spengono): la durata della tastiera,
    /// la curva della tastiera di iOS.
    private func vola(grande: Bool, durata: Double) {
        guard reattoreGrande != grande else { return }
        withAnimation(.timingCurve(0.38, 0.7, 0.125, 1, duration: max(durata, 0.2))) { reattoreGrande = grande }
    }

    /// La durata dell'animazione della tastiera scritta nella notifica di iOS (di solito 0,25 s).
    private static func durataTastiera(_ n: Notification) -> Double {
        (n.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
    }

    /// INTELLIGENCE: il reparto speciale, una fila centrata sotto il reattore. Si accende dopo la corona,
    /// con lo stesso «plim», lo stesso ingresso (grande e trasparente → piccola e nitida) e lo stesso tocco.
    private var intelligence: [(icona: String, nome: String, azione: () -> Void)] {
        [
            ("dot.radiowaves.left.and.right", "Sentinella", { tastiera = false; jarvis.interrompi(); mostraSentinella = true }),
            ("profiler", "Profiler", { tastiera = false; jarvis.interrompi(); profiler() }),
            ("waveform.and.mic", "Wiretap", { tastiera = false; jarvis.interrompi(); mostraWiretap = true }),
            ("satellite", "Satellite", { tastiera = false; scheda = .satellite }),   // build 23: SATELLITE prima di Bea (Bea sull'ultimo colpo)
            ("link", "Bea", { tastiera = false; scheda = .bea }),                    // 20 ott: Bea passa in INTELLIGENCE
        ]
    }

    // MARK: Build 22 · la tendina PROTOCOLLI (come il Centro di Controllo di iOS, come nel mockup)

    /// Il velo scuro e la tendina. Chiusa sta appena sopra lo schermo; mentre il dito la tira segue il dito.
    @ViewBuilder private func tendina(_ g: GeometryProxy) -> some View {
        let chiusa = -(altezzaTendina + 12)
        let y: CGFloat = tendinaAperta ? min(0, tendinaTrascina) : min(0, chiusa + max(0, tendinaTrascina))
        let quanto = max(0, min(1, 1 + y / (altezzaTendina + 12)))          // 0 chiusa, 1 tutta giù
        Color.black.opacity(0.45 * quanto)
            .ignoresSafeArea()
            .allowsHitTesting(tendinaAperta)
            .onTapGesture { chiudiTendina() }
            .zIndex(pila.davanti != nil ? 27 : 19)              // 13.8 (4): chiamata da una sezione, sta sopra la sezione (e sopra FILO)
        TendinaProtocolli(margineAlto: g.safeAreaInsets.top, visibile: quanto, suSezione: pila.davanti != nil) { chiudiTendina() }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in if h > 100 { altezzaTendina = h } }
            .offset(y: y)
            .gesture(
                // su col dito per mandarla via (giù non va oltre: è già tutta aperta)
                DragGesture(minimumDistance: 10)
                    .onChanged { v in
                        guard tendinaAperta, abs(v.translation.height) > abs(v.translation.width) else { return }
                        tendinaTrascina = min(0, v.translation.height)
                    }
                    .onEnded { v in
                        guard tendinaAperta else { return }
                        let su = -min(0, v.predictedEndTranslation.height)
                        if -tendinaTrascina > altezzaTendina * 0.3 || su > altezzaTendina * 0.5 { chiudiTendina() }
                        else { withAnimation(ContentView.curvaTendina) { tendinaTrascina = 0 } }
                    }
            )
            // 14.0 (20) (il signore, video 21:44 / 22:17 / 22:19: «quando clicco sulla tastiera sale su e va a confondersi con le
            // scritte», in Confidente e Messaggi; trovato col banco nel simulatore, 6 dic): con «maxHeight: .infinity» la tendina, anche
            // chiusa, diceva alla schermata di essere alta quanto è (≈ 600 punti). Con la tastiera su lo spazio è più basso: la schermata
            // diventava più alta della cornice e iOS la centrava, spingendo in su TUTTO (sezioni, testata e «Chiudi» sotto l'ora).
            // Col tetto all'altezza dello spazio la tendina non allarga più la schermata (quello che avanza resta sotto, dietro la
            // tastiera), e la pagina resta ferma: sale solo il campo, dentro la pagina, sotto la sua testata.
            .frame(maxHeight: g.size.height, alignment: .top)
            .ignoresSafeArea(edges: .top)
            .ignoresSafeArea(.keyboard)
            .opacity(quanto > 0 ? 1 : 0)                       // chiusa del tutto: nemmeno l'ombra sotto la barra di stato
            .allowsHitTesting(tendinaAperta)
            .accessibilityHidden(!tendinaAperta)
            .zIndex(pila.davanti != nil ? 28 : 20)
    }

    /// Giù col dito dal titolo o dal reattore: la tendina segue il dito (anche se torna su) e, lasciata oltre un terzo
    /// (o lanciata), scende tutta. Ha la precedenza sui tasti sotto solo quando il dito si muove: un tocco resta un tocco,
    /// e una tirata che finisce sul reattore non lo accende.
    private var tiraGiuTendina: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .onChanged { v in tendinaSegue(v.translation) }
            .onEnded { v in tendinaLasciata(v.translation, previsto: v.predictedEndTranslation) }
    }

    /// 5 nov (il signore: «si aprono involontariamente e si cliccano male… come il Dock di Apple»): il tocco su un'icona in alto.
    /// Sul Mac (il puntatore le ha già ingrandite) apre; sull'iPhone apre solo se le icone sono già ingrandite (dopo il dito che
    /// scorre o un primo tocco): altrimenti le ingrandisce attorno all'icona toccata, e il tocco dopo apre quella giusta.
    private func toccaDock(_ i: Int) {
        guard testaArrivate >= ContentView.postoTesta.totale else { return }          // durante l'arrivo delle icone non si apre niente
        if ProcessInfo.processInfo.isiOSAppOnMac || dock.trattenuta || UIAccessibility.isVoiceOverRunning {   // VoiceOver: apre subito
            Suoni.clickDock()
            azioneDock(i)
        } else {
            dock.mostra(i)
        }
    }

    /// 5 nov (video del signore: «chiudendo il Trainer l'animazione si ferma a metà per circa un secondo»): riaccendere il
    /// richiamo («Jarvis» in attesa) prepara il microfono sul thread principale (sessione audio e motore nuovo) e capitava a metà
    /// della discesa della sezione, fermandola. Ora, quando il microfono torna libero, il richiamo si riaccende a discesa finita
    /// (0,45 s dopo); quando si deve spegnere, subito come prima. Il richiamo resta quello di sempre: cambia solo l'istante.
    private func consentiRichiamo(_ libero: Bool) {
        turnoRichiamo += 1
        guard libero else { jarvis.richiamoConsentito = false; return }
        guard !jarvis.richiamoConsentito else { return }
        let mio = turnoRichiamo
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            guard mio == turnoRichiamo, schermoLibero else { return }
            jarvis.richiamoConsentito = true
        }
    }

    /// MARK XI: cosa fa ogni icona del Dock (dal tocco sull'icona ingrandita).
    private func azioneDock(_ i: Int) {
        // 4 nov: la lente si spegne sempre quando un'icona apre qualcosa. Sul Mac il puntatore era ancora sopra l'icona quando la
        // sezione la copriva: l'icona restava ingrandita (anche dopo lo swipe veloce); ora le icone tornano sempre allineate.
        if dock.x != nil { dock.lascia() }
        #if DEBUG && os(iOS)
        if RegistaTocco.acceso { RegistaTocco.condiviso.dockPreso(i); return }
        #endif
        switch i {
        case ContentView.postoTesta.app:
            Suoni.tocco(); if telefono { tastiera = false }; scheda = .app
        case ContentView.postoTesta.obiettivi:
            Suoni.tocco(); if telefono { tastiera = false }; scheda = .obiettivi
        case ContentView.postoTesta.social:
            Suoni.tocco(); if telefono { tastiera = false }; jarvis.interrompi(); alzaPagina(AperturaPagina(sezione: "Social"))
        case ContentView.postoTesta.musica:
            Suoni.tocco(); if telefono { tastiera = false }; scheda = .musica
        case ContentView.postoTesta.studio:
            Suoni.tocco(); if telefono { tastiera = false }; jarvis.interrompi(); alzaPagina(AperturaPagina(sezione: "Studio"))
        case ContentView.postoTesta.sistemi:
            jarvis.interrompi(); withAnimation(.spring(duration: 0.35, bounce: 0.2)) { mostraSistemi.toggle() }
        case ContentView.postoTesta.cestino:
            chiediPulizia = true
        case ContentView.postoTesta.impostazioni:
            if telefono { tastiera = false }; mostraImpostazioni = true
        default: break
        }
    }

    /// Il dito sulla testata: partito sulle icone del Dock (arrivate tutte) scorre sul Dock con la lente; partito altrove (il titolo)
    /// tira giù la tendina PROTOCOLLI, come sempre. Deciso al primo movimento.
    private var gestoTestata: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)               // 10, come iOS: con 6 il dito che scivola appena perdeva il tocco
            .onChanged { v in
                if modoTestata == nil {
                    modoTestata = sulDock(v.startLocation) ? .ruota : .tendina
                    if modoTestata == .tendina, dock.x != nil { dock.lascia() }          // tirata altrove: le icone tornano piccole
                }
                if modoTestata == .ruota { dock.segui(v.location.x) } else { tendinaSegue(v.translation) }
            }
            .onEnded { v in
                if modoTestata == .ruota {
                    // 5 nov: alzando il dito non si apre niente: le icone restano grandi e aspettano il tocco (come il Dock)
                    dock.trattieni()
                } else {
                    tendinaLasciata(v.translation, previsto: v.predictedEndTranslation)
                }
                modoTestata = nil
            }
    }

    /// Il punto è sulle icone del Dock (a destra del titolo, all'altezza delle icone), finito il loro arrivo.
    private func sulDock(_ p: CGPoint) -> Bool {
        guard testaArrivate >= ContentView.postoTesta.totale, !mostraSistemi else { return false }
        return dock.vicino(p)
    }

    private func tendinaSegue(_ spostamento: CGSize) {
        guard !tendinaAperta, tendinaLibera else { return }
        if tendinaTrascina > 0 { tendinaTrascina = max(0.5, spostamento.height); return }   // già partita: segue il dito su e giù
        guard spostamento.height > 0, abs(spostamento.height) > abs(spostamento.width) * 1.2 else { return }
        tendinaTrascina = spostamento.height
    }

    private func tendinaLasciata(_ spostamento: CGSize, previsto: CGSize) {
        guard !tendinaAperta, tendinaTrascina > 0 else { tendinaTrascina = 0; return }
        if spostamento.height > altezzaTendina * 0.3 || previsto.height > altezzaTendina * 0.6 { apriTendina() }
        else { withAnimation(ContentView.curvaTendina) { tendinaTrascina = 0 } }
    }

    // MARK: MARK XI · il contenitore delle sezioni

    /// Le sezioni accese adesso (lo stato di sempre acceso), cioè quella davanti (di solito una sola).
    private var sezioniAccese: [Sezione] {
        var a: [Sezione] = []
        if mostraImpostazioni { a.append(.impostazioni) }
        if mostraBrowser { a.append(.browser) }
        if jarvis.occhi != nil { a.append(.occhi) }
        if jarvis.interprete != nil || scegliLingua { a.append(.interprete) }      // 9 nov: senza lingua, la sceglie lì dentro
        if mostraSentinella { a.append(.sentinella) }
        if mostraWiretap { a.append(.wiretap) }
        if mostraProfiler { a.append(.profiler) }
        if jarvis.allenatore { a.append(.allenatore) }
        if mostraLidar { a.append(.lidar) }
        if mostraVitals { a.append(.vitals) }
        if mostraRicordi != nil { a.append(.ricordi) }
        if mostraConfidente { a.append(.confidente) }
        if let sc = scheda { a.append(.scheda(sc)) }
        if let p = aperturaPagina { a.append(.pagina(p.sezione)) }
        return a
    }

    /// Una sezione si è accesa: davanti (se un'altra era davanti, va dietro). Una si è spenta: dietro o chiusa.
    private func sincronizzaSezioni(prima: [Sezione], adesso: [Sezione]) {
        let unaScheda: (Sezione) -> Bool = { if case .scheda = $0 { return true } else { return false } }
        let unaPagina: (Sezione) -> Bool = { if case .pagina = $0 { return true } else { return false } }
        for s in prima where !adesso.contains(s) {
            // una scheda al posto di un'altra (lo stato delle schede è uno solo): quella di prima va dietro, non si chiude
            if unaScheda(s), adesso.contains(where: unaScheda) { pila.vaDietro(s) }
            // 4 nov: lo stesso per Studio e Social (anche la pagina ha uno stato solo): Social aperto sopra Studio (o il
            // contrario) e quello di prima resta vivo dietro, con il suo lavoro («tutte restano vive dietro, anche Studio e Social»)
            if unaPagina(s), adesso.contains(where: unaPagina) { pila.vaDietro(s) }
            // 15.0 (2) (il signore, 10 dic 13:10: «tornano nella tab alta»): una sezione partita dalla tab alta (15.0 (3): tutte, non
            // solo quelle con la fotocamera) non si chiude (la X, «Chiudi», «chiudi», dopo lo scatto) e non resta carta (verso JARVIS,
            // un'altra sezione): scende dietro, come sempre, e finita la discesa la sua carta vola nella 3V
            let torna = MiniSezioni.condivise.torna(s, pila: pila)
            if torna != nil { pila.vaDietro(s) }
            var chiusa = false
            withAnimation(StratoPagina.discesa()) { chiusa = pila.spenta(s) }
            // 15.0 (3): la carta parte mentre la pagina scende (prima 0,35 s: aspettava la discesa per aprire la tab bassa)
            if chiusa { sezioneChiusa(s) } else if let id = torna { MiniSezioni.rientra(id, attesa: 0.1) }
        }
        for s in adesso where !prima.contains(s) {
            // quella che era davanti ed è ancora accesa va dietro (come nel mockup: la sezione di prima resta viva)
            if let d = pila.voceDavanti?.sezione, d != s, adesso.contains(d) { pila.vaDietro(d); spegniStato(d) }
            // riaperta da zero (non ripresa da dietro): Occhi con un'altra richiesta, Interprete in un'altra lingua, Studio o Social
            // con una frase o una foto. Quella vecchia si chiude e sale la nuova.
            if riprendo != s, let vecchia = pila.voce(s), nuovaRichiesta(s, vecchia) {
                pila.togli(s)
            }
            if riprendo == s { riprendo = nil }
            let occhiata: Occhiata? = s == .occhi ? jarvis.occhi : nil
            let lingua: Lingua? = s == .interprete ? jarvis.interprete : nil
            let pagina: AperturaPagina? = aperturaPagina.flatMap { s == .pagina($0.sezione) ? $0 : nil }
            withAnimation(StratoPagina.salita) {
                if let vecchia = pila.accesa(s, ricordi: s == .ricordi ? mostraRicordi : nil, occhiata: occhiata, lingua: lingua, pagina: pagina) {
                    pila.togli(vecchia)                               // oltre PilaSezioni.massimo: la più vecchia si chiude
                    sezioneChiusa(vecchia)
                }
            }
            palco.sezioneAperta()                                       // MARK XVI: la ruota torna a posto, i cerchi aperti si richiudono
        }
    }

    /// La richiesta è nuova (non la stessa sezione che torna davanti)?
    private func nuovaRichiesta(_ s: Sezione, _ v: PilaSezioni.Voce) -> Bool {
        switch s {
        case .occhi: return true
        case .interprete: return v.lingua?.id != jarvis.interprete?.id
        case .pagina:
            guard let a = aperturaPagina else { return false }
            return a.conRichiesta
        default: return false
        }
    }

    /// Quello che succedeva alla chiusura della schermata di iOS (onDismiss).
    private func sezioneChiusa(_ s: Sezione) {
        switch s {
        case .impostazioni:
            eseguiComando()
            if jarvis.svuotaChiesto {                    // «Nuova conversazione»: a foglio chiuso, la stessa animazione del cestino
                jarvis.svuotaChiesto = false
                Task { @MainActor in try? await Task.sleep(for: .milliseconds(250)); svuotaChat() }
            }
        case .occhi: jarvis.occhiChiusi([])
        default: break
        }
    }

    /// Spegne lo stato della sezione (davanti → dietro, se prima è stata segnata con `vaDietro`; altrimenti la chiude).
    private func spegniStato(_ s: Sezione) {
        switch s {
        case .impostazioni: mostraImpostazioni = false
        case .browser: mostraBrowser = false
        case .occhi: jarvis.occhiChiusi([])               // dietro: JARVIS non resta ad aspettare la foto (davanti la riaspetta)
        case .interprete: jarvis.interprete = nil; scegliLingua = false
        case .sentinella: mostraSentinella = false
        case .wiretap: mostraWiretap = false
        case .profiler: mostraProfiler = false
        case .allenatore: jarvis.allenatore = false
        case .lidar: mostraLidar = false
        case .vitals: mostraVitals = false
        case .ricordi: mostraRicordi = nil
        case .confidente: mostraConfidente = false
        case .scheda(let sc): if scheda == sc { scheda = nil }
        case .pagina: aperturaPagina = nil
        }
    }

    /// Riaccende lo stato di una sezione che sta dietro: torna davanti (le spente si riaprono, la fotocamera col suo suono).
    private func accendiStato(_ v: PilaSezioni.Voce) {
        riprendo = v.sezione
        switch v.sezione {
        case .impostazioni: mostraImpostazioni = true
        case .browser: mostraBrowser = true
        case .occhi: if let o = v.occhiata { jarvis.riprendiOcchi(o) }       // la stessa inquadratura, e JARVIS riaspetta la foto
        case .interprete: if let l = v.lingua { jarvis.interprete = l } else { scegliLingua = true }   // 9 nov: senza lingua, la scelta
        case .wiretap: mostraWiretap = true
        case .sentinella: mostraSentinella = true
        case .profiler: profiler()
        case .allenatore: jarvis.allenatore = true
        case .lidar: mostraLidar = true
        case .vitals: mostraVitals = true
        case .ricordi: mostraRicordi = v.ricordi ?? .ricordi
        case .confidente: mostraConfidente = true
        case .scheda(let sc): scheda = sc
        case .pagina: aperturaPagina = v.pagina
        }
    }

    /// Manda dietro la sezione davanti (resta viva, o spenta se ha la fotocamera): davanti torna JARVIS.
    private func mandaDietroDavanti() {
        guard let d = pila.voceDavanti?.sezione else { return }
        pila.vaDietro(d)
        spegniStato(d)
    }

    /// Porta davanti una sezione che sta dietro (dalle pagine olografiche o dallo swipe dai bordi); nil: JARVIS.
    private func portaDavanti(_ id: UUID?) {
        guard let id else { mandaDietroDavanti(); return }
        guard let v = pila.voci.first(where: { $0.id == id }), pila.davanti != id else { return }
        mandaDietroDavanti()
        accendiStato(v)
    }

    /// Il contenitore: le sezioni in ordine d'apertura; quella davanti si vede e si tocca, le altre restano vive e invisibili
    /// (le spente non si disegnano). Con i gesti per muoversi fra loro (NavigaSezioni.swift).
    private var strato: some View {
        StratoSezioniVista(pila: pila, naviga: naviga, reattore: CGPoint(x: rettCorona.midX, y: rettCorona.midY),
                           diametroReattore: rettCorona.height * ContentView.latoReattore / ContentView.latoCorona,
                           vista: { v in vistaSezione(v) },
                           portaDavanti: { id in portaDavanti(id) },
                           chiudiDietro: { id in chiudiDietro(id, davvero: true) },   // 15.0 (2): la pagina buttata via chiude davvero
                           icone: Dictionary(tutteLeIcone.map { ($0.nome, $0.icona) }, uniquingKeysWith: { a, _ in a }))
    }

    /// Dalle pagine olografiche (o a voce, «chiudi il meteo»): la sezione si chiude, davanti o dietro che sia.
    /// `davvero` (15.0 (2)): la sua carta buttata via (tab bassa, PILA) la chiude anche se è partita dalla tab alta; a voce ci torna.
    private func chiudiDietro(_ id: UUID, davvero: Bool = false) {
        guard let v = pila.voci.first(where: { $0.id == id }) else { return }
        if davvero { MiniSezioni.condivise.dallaTabAlta.remove(Regia.chiave(v.nomeVisto)) }
        if v.sezione == .wiretap { chiudiWiretap(); return }       // 9 nov: con del testo si salva da solo nell'Archivio
        if pila.davanti == id { spegniStato(v.sezione); return }
        pila.togli(v.sezione)
        sezioneChiusa(v.sezione)
    }

    /// 4 nov (il signore): il Wiretap chiuso da fuori (pagine olografiche, «chiudi tutto», «chiudi il Wiretap»). 9 nov notte: niente
    /// più verbale automatico; con del testo si salva da solo nell'Archivio (cartella Wiretap). Dietro, poi esce anche dall'elenco.
    private func chiudiWiretap() {
        guard let v = pila.voce(.wiretap) else { return }
        let dietro = pila.davanti != v.id
        if let comeIlSuoChiudi = WiretapAperto.chiudi { comeIlSuoChiudi() } else if !dietro { mostraWiretap = false }
        if dietro { pila.togli(.wiretap) }
    }

    /// 14.0 (36) · iOS chiede memoria: le 3 sezioni più vecchie dietro si chiudono (in ordine d'apertura), dopo il gesto in corso.
    private func liberaMemoria() {
        let restano = Pagine.condivisa.in3V
        let vecchie = pila.voci.filter { $0.id != pila.davanti && $0.sezione != .wiretap && !restano.contains($0.id) }.prefix(3)
        guard !vecchie.isEmpty else { return }
        let sezioni: [Sezione] = vecchie.map(\.sezione)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            for s in sezioni where pila.voce(s) != nil && pila.voceDavanti?.sezione != s {
                pila.togli(s)
                sezioneChiusa(s)
            }
        }
    }

    /// «Jarvis, chiudi tutto» (4 nov, il signore): si chiudono tutte le sezioni aperte, anche quelle dietro, e quello che sta
    /// sopra (come «Jarvis, chiudi»). Il Wiretap con del testo lo salva nell'Archivio (9 nov).
    private func chiudiTutteLeSezioni() {
        MiniSezioni.condivise.dallaTabAlta.removeAll()                // 15.0 (2): chiude davvero, niente torna nella tab alta
        if tendinaAperta || tendinaTrascina != 0 { chiudiTendina() }
        for v in pila.voci where v.id != pila.davanti && v.sezione != .wiretap {
            pila.togli(v.sezione)
            sezioneChiusa(v.sezione)
        }
        chiudiWiretap()
        chiudiTutto()
    }

    /// 12.0 (10): le strade della regia (Regia.swift), come i comandi a voce delle sezioni ma senza le frasi di JARVIS: parla il
    /// cervello, che sa cosa ha fatto.
    private func regiaVai(_ strada: Regia.Strada) {
        switch strada {
        case .apri(let r): apriReparto(r)
        case .pagina(let nome): jarvis.apriPagina(nome, voce: nil, scheda: nil, parla: false)
        case .chiudi(let nome): if let v = pila.voci.first(where: { $0.sezione.nome == nome }) { chiudiDietro(v.id) }
        case .chiudiTutto: chiudiTutteLeSezioni()
        case .daParte: if pila.voceDavanti != nil { liberaSopra(); naviga.chiesta = .aggancio }
        case .diPrima: if let id = sezioneDiPrima() { liberaSopra(); naviga.chiesta = .porta(id) }
        case .sfoglia: if !pila.voci.isEmpty { liberaSopra(); naviga.chiesta = .sfoglio }
        case .pagine(let si):                                       // 13.9 (34): la tab bassa PAGINE a voce, come la richiama il dito
            let p = Pagine.condivisa
            if !si { p.chiudi(muto: false) }
            else if p.su { p.stringi(false) }                       // già lì, piccola: si apre grande
            else { p.apri(davanti: p.ordine.firstIndex { $0 == ultimaDavanti } ?? max(0, p.ordine.count - 1)) }   // 14.0 (31): le carte (senza quelle nella 3V)
        }
    }

    /// MARK XI (4 nov, il signore): i comandi a voce delle sezioni aperte. JARVIS parla solo quando non si vede cosa è successo
    /// (una sezione chiusa dietro, una che non c'è) e solo se il microfono è il suo: dalle sezioni col microfono (Wiretap,
    /// Interprete, Trainer…) la sua voce finirebbe nell'ascolto, e lì basta la vibrazione.
    private func comandoSezioni(_ c: ComandoVocale) {
        let parla = schermoLibero
        let fatto = { Aptica.tocca(.medium) }   // il comando è arrivato, come gli altri
        let dici: (String) -> Void = { frase in
            if parla { jarvis.annuncia(frase) } else { Aptica.esito(.warning) }
        }
        switch c {
        case .chiudiSezioni:
            fatto()
            let cerano = !pila.voci.isEmpty
            chiudiTutteLeSezioni()
            if !cerano, palco.unPassoIndietro(tutto: true) { return }          // MARK XVI: nessuna sezione e i cerchi in scena: si torna alle icone
            if parla && cerano { jarvis.annuncia(Battute.chiusoTutto()) }      // 12.0 (10): «Fatto, Sir. Tavolo sgombro.»
        case .chiudiSezione(let nome):
            guard let v = pila.voci.first(where: { $0.sezione.nome == nome }) else { dici("La sezione \(nome) non è aperta, Sir."); return }
            fatto()
            let dietro = pila.davanti != v.id
            chiudiDietro(v.id)
            if dietro && parla { jarvis.annuncia("Sezione \(nome) chiusa, Sir.") }      // non si vede: lo dice
        case .sezioniAperte:
            guard !pila.voci.isEmpty else { dici("Nessuna sezione aperta, Sir."); return }
            fatto()
            liberaSopra()
            naviga.chiesta = .sfoglio
        case .sezionePrima:
            guard let id = sezioneDiPrima() else {
                dici(pila.voci.isEmpty ? "Nessuna sezione aperta, Sir." : "Non c'è un'altra sezione aperta, Sir.")
                return
            }
            fatto()
            liberaSopra()
            naviga.chiesta = .porta(id)
            if parla, let nome = pila.voci.first(where: { $0.id == id })?.sezione.nome { jarvis.annuncia(Battute.diPrima(nome)) }   // 12.0 (10)
        case .daParte:
            guard pila.voceDavanti != nil || naviga.modo == .sfoglio else {
                dici(pila.voci.isEmpty ? "Nessuna sezione aperta, Sir." : "Nessuna sezione davanti, Sir.")
                return
            }
            fatto()
            liberaSopra()
            if parla, let nome = pila.voceDavanti?.sezione.nome { jarvis.annuncia(Battute.messaDaParte(nome)) }   // 12.0 (10)
            naviga.chiesta = .aggancio
        // 1 gen 2027: «Jarvis, apri la musica» detto nel Trainer, nello Scanner, nel Profiler o nell'Interprete (vedi `apreUnAltra`)
        case .apri(let r):
            fatto()
            apriReparto(r)
        case .pagina(let nome, let voce, let cosa):              // Studio e Social
            jarvis.apriPagina(nome, voce: voce, scheda: cosa, parla: false)
        default:
            break
        }
    }

    /// MARK XI · i comandi sentiti dal Wiretap che valgono per JARVIS e la sezione davanti: le sezioni aperte a voce («quella di
    /// prima», «chiudi il meteo», «fai il verbale»…), «Jarvis, apri…» (4 nov, il signore: il Wiretap davanti va dietro e continua a
    /// registrare) e, col Wiretap dietro, «Jarvis, chiudi».
    /// Il richiamo di JARVIS tace (il microfono è del Wiretap): qui si fa quello che farebbe lui, senza la sua voce, che finirebbe
    /// nella registrazione (basta la vibrazione). Con davanti una sezione col suo microfono (Trainer, Interprete, Sentinella,
    /// Profiler, Scanner) il comando l'ha già sentito lei: qui si fanno solo quelli del Wiretap.
    private func comandoDalWiretap(_ c: ComandoVocale) {
        let delWiretap: Bool = c == .chiudiSezione(Sezione.wiretap.nome)      // «fai il verbale», «ferma la registrazione»…
        let altroOrecchio: Bool = jarvis.interprete != nil || jarvis.allenatore || mostraSentinella || mostraProfiler || scheda == .scanner
        guard delWiretap || !altroOrecchio else { return }
        if c.navigaSezioni { comandoSezioni(c); return }
        switch c {
        case .torna:                                     // come «Jarvis, chiudi» da JARVIS: la sezione davanti (il Wiretap dietro resta)
            Aptica.tocca(.medium)
            if tendinaAperta { chiudiTendina() }
            chiudiTutto()
        case .apri(let r):
            if r == .scanner && LidarAperta.aperta { return }      // come JARVIS: dentro LiDAR «scansione» è la stanza
            Aptica.tocca(.medium)
            apriReparto(r)
        case .pagina(let nome, let voce, let cosa):              // Studio e Social
            jarvis.apriPagina(nome, voce: voce, scheda: cosa, parla: false)
        default:
            break
        }
    }

    /// È cambiata la sezione davanti: a salita finita (la molla si posa in ~0,5 s) JARVIS sotto si ferma; e si ricorda l'ordine
    /// in cui sono state davanti (le chiuse escono), per «Jarvis, quella di prima».
    private func davantiCambiata(_ d: UUID?) {
        Regia.condivisa.evento(pila.voci.first { $0.id == d }.map { "davanti \($0.sezione.nome)" } ?? "davanti JARVIS")   // 12.0 (10)
        if let v = pila.voci.first(where: { $0.id == d }) { Abitudini.segna("sezione", v.sezione.nome) }   // 12.0 (12) · B6: le sue abitudini
        if let d {
            giroDavanti.removeAll { id in id == d || !pila.voci.contains { $0.id == id } }
            giroDavanti.append(d)
        }
        if d == nil { pilaCopre = false; return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(550))
            if pila.davanti == d { pilaCopre = true }
        }
    }

    /// La sezione che era davanti prima di quella di adesso (con JARVIS davanti: l'ultima che c'era).
    private func sezioneDiPrima() -> UUID? {
        let vive = Set(pila.voci.map(\.id))
        let davanti = pila.davanti
        if let id = giroDavanti.last(where: { vive.contains($0) && $0 != davanti }) { return id }
        return pila.voci.last(where: { $0.id != davanti })?.id
    }

    /// La vista di ogni sezione: quella che prima stava nella sua schermata di iOS, uguale.
    @ViewBuilder private func vistaSezione(_ v: PilaSezioni.Voce) -> some View {
        switch v.sezione {
        case .impostazioni:
            // 9 nov (il signore: «facciamola come le altre: click, caricamento, apertura»): il caricamento HUD con i suoni di tutte le
            // sezioni, poi la pagina si stampa dall'alto (ConBarraChiudi legge la stampa)
            ImpostazioniView().environmentObject(jarvis)
                .aperturaHUD("Impostazioni", icona: "gearshape")
                .paginaPiena()
        case .browser:
            BrowserPrivato()
        case .occhi:
            if let o = v.occhiata {
                Occhi(automatico: o.automatico, video: o.video, cucina: o.cucina, zoomIniziale: o.zoom, frontaleIniziale: o.frontale,
                      oloIniziale: o.olo, etiIniziale: o.eti, agganciaIniziale: o.aggancia, mandaIniziale: o.manda, aereoIniziale: o.aereo,
                      recSecondi: o.rec, raggiXIniziale: o.raggiX, cieloIniziale: o.cielo) { dati in jarvis.occhiChiusi(dati) }
                    .aperturaHUD(o.cucina ? "Cucina" : "Occhi", icona: o.cucina ? "fork.knife" : "eye", conX: true, soloSfuma: true)      // 26 ott notte: il caricamento come le altre schede
            }
        case .interprete:
            // 9 nov notte (il signore: «si apre due volte ed è orribile così»): una sezione sola, come il mockup. Dall'icona si apre
            // senza lingua e la si sceglie nel pannello LINGUA, lì dentro; «Jarvis, traduci in tedesco» la apre già con la lingua
            Interprete(lingua: v.lingua ?? jarvis.interprete, scelta: { l in jarvis.interrompi(); jarvis.interprete = l }) {
                jarvis.interprete = nil; scegliLingua = false
            }
            .paginaPiena()
        case .sentinella:
            VistaSentinella(chiudi: { mostraSentinella = false }, comando: comandoDaReparto)
        case .wiretap:
            VistaWiretap(verbale: { testo, minuti in
                // 13.9 (3): anche a voce col Wiretap dietro un'altra sezione: esce dall'elenco (davanti si chiude come sempre)
                let dietro: Bool = pila.voce(.wiretap).map { $0.id != pila.davanti } ?? false
                mostraWiretap = false
                if dietro { pila.togli(.wiretap) }
                jarvis.verbaleWiretap(testo, minuti: minuti)
            }, chiudi: { mostraWiretap = false }, comando: comandoDaReparto, aJarvis: comandoDalWiretap, avviaSubito: jarvis.riunioneSubito,
                         consumaAvvio: { jarvis.riunioneSubito = false })
        case .profiler:
            VistaProfiler { dati, nome in
                mostraProfiler = false
                if !dati.isEmpty { jarvis.profila(dati, nome: nome) }
            }
            .aperturaHUD("Profiler", icona: "person.text.rectangle", conX: true, soloSfuma: true)                                 // 26 ott notte: il caricamento come tutte le sezioni
        case .allenatore:
            Allenatore { jarvis.allenatore = false }
        case .lidar:
            VistaLidar(chiudi: { mostraLidar = false }, chiedi: { frase in mostraLidar = false; chiedi(frase) })
                .aperturaHUD("LiDAR", icona: "cube.transparent", conX: true)                                                  // 26 ott notte: il caricamento come le altre schede
                .environmentObject(jarvis)          // i comandi a voce di LiDAR («fine scansione», «salva»…)
        case .vitals:
            VistaVitals { frase in mostraVitals = false; chiedi(frase) }.paginaPiena()
        case .ricordi:
            VistaRicordi(iniziale: v.ricordi ?? .ricordi, guida: guidaRicordi, salva: salvaRicordi) { frase in mostraRicordi = nil; chiedi(frase) }.paginaPiena()
        case .confidente:
            VistaConfidente(jarvis: jarvis, invia: { testo, nascosto in mostraConfidente = false; chiedi(testo, nascosto: nascosto) },
                            aVoce: { mostraConfidente = false; jarvis.chiediDiario("Modalità confidente. Mi racconti pure, Sir: la ascolto.") }).paginaPiena()
        case .scheda(let sc):
            vistaScheda(sc).paginaPiena()
        case .pagina:
            if let a = v.pagina {
                // MARK X: Studio e Social (la pagina del mockup), ora una sezione come le altre: si chiudono col loro «Chiudi»
                // o trascinando giù dalla fascia dell'ora
                // 8 nov mattina: nel margine sicuro come ogni sezione (la pagina web va a tutto schermo da sé, VistaStudio)
                VistaStudio(apertura: a, parla: { [jarvis] frase in jarvis.annuncia(frase) }, chiudi: { aperturaPagina = nil })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .paginaPiena()
            }
        }
    }

    /// Le schede delle icone.
    @ViewBuilder private func vistaScheda(_ sc: SchedaApp) -> some View {
        switch sc {
        case .diario: VistaDiario(chiedi: daScheda) {
            scheda = nil
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                jarvis.chiediDiario("Diario, Sir. Mi racconti com'è andata oggi: la ascolto.")
            }
        }
        case .sonno: VistaSonno(chiedi: daScheda)
        case .cuore: VistaCuoreTelefono(chiedi: daScheda)
        case .briefing: VistaBriefing(chiedi: daScheda) { altra in
            scheda = nil
            Task { try? await Task.sleep(for: .milliseconds(500)); scheda = altra }
        }
        case .meteo: VistaMeteo(chiedi: daScheda)
        case .email: VistaPosta(chiedi: daScheda) { frase, testo in scheda = nil; chiedi(frase, nascosto: testo) }   // 7 nov: il lettore
        case .spesa: VistaSpesa(chiedi: daScheda)
        case .shazam: VistaShazam(chiedi: daScheda, apriMusica: { scheda = .musica })
        case .foto: VistaFotoScheda(chiedi: daScheda)
        case .serata: VistaSerata(chiedi: daScheda)
        case .messaggi: VistaMessaggi(chiedi: daScheda)
        case .telefono: VistaTelefono(chiedi: daScheda)
        case .github: VistaGitHub(chiedi: daScheda, apri: apriPagina)
        case .supabase: VistaSupabase(chiedi: daScheda)
        case .archivio: VistaArchivio(chiedi: daScheda, apri: apriPagina)
        case .costi: VistaCosti(chiedi: daScheda)
        case .edith: VistaEdith(chiedi: daScheda)
        case .scanner: VistaScanner(chiedi: daScheda)
        case .bea: VistaBea(chiedi: daScheda)
        case .satellite: VistaSatellite(parla: { [jarvis] frase in jarvis.annuncia(frase) })
        case .musica: VistaMusica()
        case .app: VistaApp(chiedi: daScheda)
        case .obiettivi: VistaObiettivi(chiedi: daScheda)
        }
    }

    // MARK: MARK XI · la click wheel

    /// Il dito sulla corona: giù, la tendina PROTOCOLLI di sempre. MARK XVI: se il dito è già del palco (un'icona, la ruota, un cerchio, un
    /// pizzico) qui non succede niente: decide uno solo.
    private var gestoCorona: some Gesture {
        DragGesture(minimumDistance: 7, coordinateSpace: .global)
            .onChanged { v in
                guard tiroCorona || !palco.occupato else { return }
                tiroCorona = true
                if v.translation.height > 0 || tendinaTrascina > 0 { tendinaSegue(v.translation) }
            }
            .onEnded { v in
                if tiroCorona { tendinaLasciata(v.translation, previsto: v.predictedEndTranslation) }
                tiroCorona = false
            }
    }

    /// L'ologramma dell'icona in alto, nel reattore: toccato apre la sezione, come il tocco sull'icona.
    private var ologramma: some View {
        OlogrammaRuota(ruota: ruota, voci: tutteLeIcone.map { (nome: $0.nome, gruppo: $0.gruppo, icona: $0.icona) }, aperte: pila.nomiAperti) { k in toccaIcona(k) }
    }

    /// La tendina scende solo sulla schermata principale libera: niente tastiera aperta, niente menu SISTEMI.
    private var tendinaLibera: Bool { !tastiera && !mostraSistemi }

    private func apriTendina() {
        if !tendinaAperta { Suoni.clickTesta() }                 // il click delle icone in alto, come nel mockup
        if telefono { tastiera = false }
        withAnimation(ContentView.curvaTendina) { tendinaAperta = true; tendinaTrascina = 0 }
    }

    private func chiudiTendina() {
        withAnimation(ContentView.curvaTendina) { tendinaAperta = false; tendinaTrascina = 0 }
    }

    /// La curva della tendina: parte decisa e si posa piano (0,42 s, come nel mockup).
    static let curvaTendina: Animation = .timingCurve(0.2, 0.9, 0.25, 1, duration: 0.42)

    /// Chiude tutto quello che è aperto sopra la schermata principale.
    private func chiudiTutto() {
        if telefono { tastiera = false }
        if !tendinaAperta { tendinaTrascina = 0 }        // una tirata rimasta a metà (gesto interrotto) non resta appesa
        mostraSentinella = false
        if mostraWiretap { chiudiWiretap() }              // 4 nov: davanti con del testo, parte il verbale (niente si perde)
        mostraProfiler = false
        scheda = nil
        mostraVitals = false
        mostraConfidente = false
        mostraRicordi = nil
        mostraBrowser = false
        withAnimation(.spring(duration: 0.3)) { mostraSistemi = false }
        mostraImpostazioni = false
        jarvis.pagina = nil
        sorgenteFoto = nil
        scegliLingua = false
        jarvis.interprete = nil                           // 1 gen 2027: con la lingua scelta «chiudi tutto» e «protocollo notte» non lo chiudevano
        chiediPulizia = false
        jarvis.allenatore = false
        mostraLidar = false
        jarvis.occhiChiusi([])
        PalcoIcone.chiudiFogli()
        aperturaPagina = nil                              // 4 nov: anche Studio e Social («Jarvis, chiudi» non li chiudeva)
    }

    /// 4 nov · MARK XI: prima che salga una sezione chiesta da JARVIS (Studio, Social, gli Occhi, l'Interprete) si chiude solo
    /// quello che sta sopra a tutto: la tendina PROTOCOLLI (decisione 15), la tastiera, il menu SISTEMI, la pagina web e la
    /// fotocamera di sistema, la domanda «Pulire la conversazione?». La sezione davanti no: va dietro da sola
    /// (sincronizzaSezioni) e resta viva, come nel mockup.
    private func liberaSopra() {
        if tendinaAperta || tendinaTrascina != 0 { chiudiTendina() }
        if telefono { tastiera = false }
        if mostraSistemi { withAnimation(.spring(duration: 0.3)) { mostraSistemi = false } }
        jarvis.pagina = nil
        sorgenteFoto = nil
        chiediPulizia = false
        PalcoIcone.chiudiFogli()
    }

    /// 26 ott sera: Studio o Social salgono come strato sopra JARVIS (StratoPagina), con la salita delle altre schede. A salita
    /// finita (la molla si posa in ~0,5 s) JARVIS sotto è tutto coperto e le sue animazioni si fermano (jarvisCoperto).
    private func alzaPagina(_ a: AperturaPagina) {
        aperturaPagina = a                                   // MARK XI: nel contenitore, come le altre sezioni
    }

    /// Studio o Social si chiudono (scendono come le altre sezioni).
    private func abbassaPagina(_ durata: Double = 0.35) {
        _ = durata
        aperturaPagina = nil
    }

    /// La sezione del contenitore che apre un reparto (nil: non è una sezione, oppure ogni richiesta riparte da capo, come gli
    /// Occhi, il giro e la Cucina).
    private func sezione(di r: Reparto) -> Sezione? {
        switch r {
        case .sentinella: return .sentinella
        case .wiretap: return .wiretap
        case .profiler: return .profiler
        case .occhi, .giro, .cucina: return nil
        case .vitals: return .vitals
        case .confidente: return .confidente
        case .allenatore: return .allenatore
        case .ricordi: return .ricordi
        case .interprete: return .interprete
        case .browser: return .browser
        case .lidar: return .lidar
        case .impostazioni: return .impostazioni
        case .sistemi, .pulisci: return nil
        case .scanner: return .scheda(.scanner)
        case .satellite: return .scheda(.satellite)
        case .diario: return .scheda(.diario)
        case .sonno: return .scheda(.sonno)
        case .cuore: return .scheda(.cuore)
        case .bea: return .scheda(.bea)
        case .briefing: return .scheda(.briefing)
        case .meteo: return .scheda(.meteo)
        case .email: return .scheda(.email)
        case .spesa: return .scheda(.spesa)
        case .shazam: return .scheda(.shazam)
        case .foto: return .scheda(.foto)
        case .serata: return .scheda(.serata)
        case .messaggi: return .scheda(.messaggi)
        case .telefono: return .scheda(.telefono)
        case .github: return .scheda(.github)
        case .supabase: return .scheda(.supabase)
        case .archivio: return .scheda(.archivio)
        case .costi: return .scheda(.costi)
        case .edith: return .scheda(.edith)
        case .musica: return .scheda(.musica)
        case .app: return .scheda(.app)
        case .obiettivi: return .scheda(.obiettivi)
        }
    }

    /// Il reparto è chiesto con qualcosa da fare appena aperto (TRACCIA di Ricordi con la guida o il salvataggio, la guida, il
    /// TRAVEL o la ricognizione di SATELLITE, un modo di LiDAR, i video del Browser): allora non è solo «apri».
    private func conRichiesta(_ r: Reparto) -> Bool {
        switch r {
        case .ricordi: return jarvis.richiestaTraccia
        case .satellite: return RichiestaSatellite.condivisa.azione != nil
        case .lidar: return LidarAperta.richiesta != nil || LidarAperta.importa != nil   // 13 nov: anche un modello dello scanner
        case .browser: return CercaVideo.richiesta != nil || CercaWeb.richiesta != nil
        case .shazam: return VistaShazam.ascoltaSubito                  // 5 nov: a voce Shazam ascolta subito, anche se è già aperto
        default: return false
        }
    }

    /// 4 nov (il signore, strada B): la sezione già aperta fa sul posto la richiesta nuova («portami al luogo», «come arrivo da
    /// Bea?», «metro laser», «video di…»), senza riaprirsi. Ricordi riceve qui la guida e il salvataggio; SATELLITE, LiDAR e il
    /// Browser trovano la richiesta dove l'ha lasciata JARVIS (RichiestaSatellite, LidarAperta, CercaVideo).
    private func richiestaSulPosto(_ r: Reparto, guida: Bool, salva: Bool) {
        NotificationCenter.default.post(name: .jarvisRichiestaSezione, object: nil,
                                        userInfo: ["reparto": r.rawValue, "guida": guida, "salva": salva])
    }

    /// JARVIS chiede un reparto («attiva la Sentinella», «apri il meteo»).
    private func repartoChiesto() {
        guard let r = jarvis.repartoRichiesto else { return }
        jarvis.repartoRichiesto = nil
        apriReparto(r)
    }

    /// Apre un reparto chiesto a voce; se ce n'è già uno aperto, prima lo chiude.
    private func apriReparto(_ r: Reparto) {
        // MARK XI: le sezioni stanno nel contenitore: quella davanti va dietro (resta viva) e la nuova sale subito. Solo la pagina
        // web e la fotocamera di sistema sono ancora schermate di iOS: lì si aspetta che si chiudano.
        let aperto = jarvis.pagina != nil || sorgenteFoto != nil
        if r == .shazam { VistaShazam.ascoltaSubito = true }               // 5 nov: chiesto a voce, Shazam ascolta subito
        if tendinaAperta { chiudiTendina() }      // come nel mockup: la sezione chiesta a voce non si apre con la tendina PROTOCOLLI rimasta giù dietro
        // 4 nov (il signore, strada B): già aperta, davanti o dietro, e con una richiesta nuova: la fa sul posto (sotto)
        let s: Sezione? = sezione(di: r)
        let sulPosto: Bool = s.map { pila.voce($0) != nil } == true && conRichiesta(r)
        let guida = jarvis.guidaTraccia, salva = jarvis.salvaTraccia
        // 4 nov (il signore): chiesta mentre è già davanti («Jarvis, apri il meteo» col Meteo aperto) resta ferma, senza andare dietro
        // e tornare; JARVIS risponde lo stesso (la sua frase l'ha già detta). Con una richiesta nuova, la fa lì
        if let s, pila.voceDavanti?.sezione == s {
            liberaSopra()
            if sulPosto {
                if r == .ricordi { jarvis.guidaTraccia = false; jarvis.salvaTraccia = false; jarvis.richiestaTraccia = false }
                richiestaSulPosto(r, guida: guida, salva: salva)
            }
            return
        }
        mandaDietroDavanti()
        chiudiTutto()
        Task {
            if aperto { try? await Task.sleep(for: .milliseconds(700)) }     // il tempo che la schermata si chiuda
            switch r {
            case .sentinella: mostraSentinella = true
            case .wiretap: mostraWiretap = true
            case .profiler: profiler()
            case .occhi: jarvis.guardaManuale(aVoce: true)        // 13.9 (22): aperti a voce, le foto si scelgono e partono insieme
            case .giro: jarvis.giroAVoce()
            case .cucina: jarvis.guardaCucina()
            case .scanner: scheda = .scanner
            case .diario: scheda = .diario
            case .sonno: scheda = .sonno
            case .cuore: scheda = .cuore
            case .briefing: scheda = .briefing
            case .meteo: scheda = .meteo
            case .email: scheda = .email
            case .spesa: scheda = .spesa
            case .shazam: scheda = .shazam
            case .foto: scheda = .foto
            case .serata: scheda = .serata
            case .messaggi: scheda = .messaggi
            case .telefono: scheda = .telefono
            case .github: scheda = .github
            case .supabase: scheda = .supabase
            case .archivio: scheda = .archivio
            case .vitals: mostraVitals = true
            case .confidente: mostraConfidente = true
            case .allenatore: jarvis.allenatore = true
            case .bea: scheda = .bea
            case .satellite: scheda = .satellite
            case .ricordi:                                         // build 22: TRACCIA per prima, come nel mockup
                guidaRicordi = jarvis.guidaTraccia                 // con la Guida solo se è stato «portami al luogo»
                salvaRicordi = jarvis.salvaTraccia                 // e salva subito solo se è stato «ricorda questo luogo»
                jarvis.guidaTraccia = false
                jarvis.salvaTraccia = false
                jarvis.richiestaTraccia = false
                mostraRicordi = .traccia
            case .interprete: apriInterprete()
            case .browser: mostraBrowser = true
            case .lidar: mostraLidar = true
            case .costi: scheda = .costi
            case .edith: scheda = .edith
            case .sistemi: withAnimation(.spring(duration: 0.35, bounce: 0.2)) { mostraSistemi = true }
            case .impostazioni: mostraImpostazioni = true
            case .pulisci: svuotaChat()
            case .musica: scheda = .musica
            case .app: scheda = .app
            case .obiettivi: scheda = .obiettivi
            }
            // 4 nov (il signore, strada B): era dietro: prima torna davanti (la salita), poi fa la richiesta, come nel mockup
            if sulPosto {
                try? await Task.sleep(for: .milliseconds(380))
                richiestaSulPosto(r, guida: guida, salva: salva)
            }
            await riallineaSezioni()
        }
    }

    /// 1 gen 2027 (il robot, una volta su 34): due sezioni chieste nello stesso fotogramma (lo schermo fermo un attimo) e SwiftUI salta i cambi della seconda
    /// («tried to update multiple times per frame»): era accesa ma non saliva, e non saliva nemmeno richiedendola. Un attimo dopo l'apertura si ricontrolla:
    /// se per due volte quella accesa non è quella davanti, si rimettono in pari.
    private func riallineaSezioni() async {
        var vista: [Sezione]?
        for _ in 0..<2 {
            try? await Task.sleep(for: .milliseconds(120))
            let accese: [Sezione] = sezioniAccese
            guard accese != quellaDavanti, vista == nil || vista == accese else { return }
            vista = accese
        }
        sincronizzaSezioni(prima: quellaDavanti, adesso: sezioniAccese)
        // gli stessi cambi li hanno saltati anche questi: JARVIS credeva davanti la sezione di prima
        jarvis.schermataAperta = qualcosaAperto
        jarvis.sezioneAperta = sezioneAperta
        jarvis.lidarAperto = mostraLidar
    }
    private var quellaDavanti: [Sezione] { pila.voceDavanti.map { [$0.sezione] } ?? [] }

    /// Un comando detto dentro un reparto («Jarvis, torna», «Jarvis, apri il Wiretap»).
    private func comandoDaReparto(_ c: ComandoVocale) {
        switch c {
        case .torna:
            mostraSentinella = false
            mostraWiretap = false
            mostraProfiler = false
            scheda = nil
        case .apri(let r):
            apriReparto(r)
        case .interprete(let codice):
            // 4 nov · MARK XI: come da JARVIS, l'Interprete sale e la sezione davanti va dietro da sola, viva (prima si chiudeva:
            // il Wiretap perdeva il testo senza verbale)
            jarvis.apriInterprete(codice)
        default:
            break                                   // gli altri li gestisce il reparto stesso
        }
    }

    /// 9 nov notte: l'icona (o «Jarvis, apri l'interprete»). Se l'Interprete è già aperto, anche dietro, torna con la sua lingua e
    /// la sua conversazione; se no sale senza lingua e la si sceglie lì dentro (una sola apertura, come il mockup).
    private func apriInterprete() {
        if let l = pila.voce(.interprete)?.lingua ?? jarvis.interprete { jarvis.interprete = l } else { scegliLingua = true }
    }

    /// Profiler: la sua schermata, con la scheda da compilare dopo lo scatto.
    private func profiler() { mostraProfiler = true }

    /// Da una scheda: chiude la scheda e passa la frase a JARVIS.
    private func daScheda(_ frase: String) {
        scheda = nil
        chiedi(frase)
    }

    /// Da una scheda: chiude la scheda e apre la pagina nel browser interno.
    private func apriPagina(_ url: URL) {
        scheda = nil
        Task { try? await Task.sleep(for: .milliseconds(450)); jarvis.pagina = PaginaWeb(url: url) }
    }

    /// SISTEMI: il reparto tecnico, dal tasto in alto. Un menu da HUD con GitHub, Supabase e Archivio,
    /// ognuno con una riga di stato viva (letta dal cervello all'apertura).
    private var menuSistemi: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.opacity(0.001).ignoresSafeArea()
                .onTapGesture { withAnimation(.spring(duration: 0.3)) { mostraSistemi = false } }
            VStack(alignment: .leading, spacing: 2) {
                Text("SISTEMI")
                    .font(.system(size: 8, weight: .bold, design: .monospaced)).tracking(2)
                    .foregroundStyle(Color.ciano)
                    .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 4)
                voceSistemi(logo: "github-logo", simbolo: nil, nome: "GitHub", stato: statoSistemi["github"] ?? "…") { scheda = .github }
                voceSistemi(logo: "supabase-logo", simbolo: nil, nome: "Supabase", stato: statoSistemi["supabase"] ?? "…") { scheda = .supabase }
                voceSistemi(logo: nil, simbolo: "archivio", nome: "Archivio", stato: statoSistemi["archivio"] ?? "…") { scheda = .archivio }
                voceSistemi(logo: UIImage(named: "langfuse-logo") != nil ? "langfuse-logo" : nil, simbolo: "costi", nome: "Costi", stato: statoSistemi["costi"] ?? "…") { scheda = .costi }
                voceSistemi(logo: nil, simbolo: "edith", nome: "EDITH", stato: "porte · fughe · link · domini") { scheda = .edith }
            }
            .padding(6)
            .frame(width: 262)
            .background(Color.fondo.opacity(0.96))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.ciano.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.6), radius: 20, y: 8)
            .padding(.trailing, 16)
            .padding(.top, 56)
            .transition(.scale(scale: 0.9, anchor: .topTrailing).combined(with: .opacity))
        }
        .task { await caricaStatoSistemi() }
    }

    private func voceSistemi(logo: String?, simbolo: String?, nome: String, stato: String, azione: @escaping () -> Void) -> some View {
        Button {
            Suoni.tocco()
            withAnimation(.spring(duration: 0.3)) { mostraSistemi = false }
            tastiera = false
            azione()
        } label: {
            HStack(spacing: 12) {
                Group {
                    if let logo {
                        Image(logo).resizable().renderingMode(.template).scaledToFit()
                    } else if simbolo == "costi" {
                        Image(systemName: "gauge.with.dots.needle.33percent").resizable().scaledToFit()
                    } else if simbolo == "edith" {
                        Image(systemName: "eyeglasses").resizable().scaledToFit()       // gli occhiali di EDITH
                    } else {
                        IconaArchivio()
                    }
                }
                .foregroundStyle(Color.ciano)
                .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(nome).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                    Text(stato).font(.system(size: 10, design: .monospaced)).foregroundStyle(Color.tenue).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(StileStark())
    }

    /// Le righe di stato del menu: chiamate leggere al cervello, tutte insieme.
    private func caricaStatoSistemi() async {
        // le quattro voci partono insieme e ognuna si scrive appena arriva (Archivio e Costi non aspettano Supabase).
        // Solo letture riuscite: se una fallisce resta la riga buona di prima, e riprova una volta.
        async let a: Void = leggiSistema("archivio")
        async let s: Void = leggiSistema("supabase")
        async let g: Void = leggiSistema("github")
        async let k: Void = leggiSistema("costi")
        _ = await (a, s, g, k)
    }

    private func leggiSistema(_ voce: String) async {
        let corpo: [String: Any]
        switch voce {
        case "supabase": corpo = ["supabase": true, "ore": 24]
        case "costi": corpo = ["consumi": true]
        default: corpo = [voce: true]
        }
        for tentativo in 0..<2 {
            if tentativo > 0 { try? await Task.sleep(for: .seconds(2)) }
            if Task.isCancelled { return }                      // menu chiuso: niente da segnare
            if let r = await VistaVitals.chiama(corpo, attesa: 30), let riga = Self.rigaSistema(voce, r) {
                statoSistemi[voce] = riga
                MemoriaSistemi.salva(statoSistemi)              // la prossima volta il menu la mostra subito
                return
            }
        }
    }

    /// La riga di stato di una voce, solo se la lettura è riuscita (nil = fallita: resta quella di prima).
    private static func rigaSistema(_ voce: String, _ r: [String: Any]) -> String? {
        if let e = r["errore"] as? String { return e.contains("manca") ? "non collegato" : nil }
        switch voce {
        case "archivio":
            let file = r["file"] as? [[String: Any]] ?? [], cartelle = r["cartelle"] as? [[String: Any]] ?? []
            return "\(file.count) file · \(Battute.quanti(cartelle.count, "cartella", "cartelle"))"
        case "supabase":
            let log = r["log"] as? [String: Any]
            let errori = ((log?["richieste"] as? [[String: Any]])?.count ?? 0) + ((log?["console"] as? [[String: Any]])?.count ?? 0)
            let mb = (r["database_mb"] as? NSNumber)?.doubleValue ?? 0
            return "\(errori == 0 ? "nessun errore" : Battute.quanti(errori, "errore", "errori")) · \(Int(mb)) MB"
        case "github":
            let repo = r["repository"] as? [[String: Any]] ?? []
            let issue = repo.reduce(0) { $0 + (($1["issue_aperte"] as? NSNumber)?.intValue ?? 0) }
            return "\(repo.count) repository · \(Battute.quanti(issue, "issue aperta", "issue aperte"))"
        case "costi":
            let oggi = (r["dollari_oggi"] as? NSNumber)?.doubleValue ?? 0, mese = (r["dollari_mese"] as? NSNumber)?.doubleValue ?? 0
            return String(format: "oggi %.2f · mese %.2f $", oggi, mese).replacingOccurrences(of: ".", with: ",")
        default: return nil
        }
    }

    private var registro: some View {
        ScrollViewReader { proxy in
            ScrollView {
                // 13.9 (27) (il signore, 29 nov: «a volte la chat non visualizza i messaggi», e tornano appena la tocca): la pila «pigra»
                // (LazyVStack) disegnava solo le righe che credeva in vista e, quando la chat cambiava altezza mentre scorreva da sola
                // all'ultimo messaggio (reattore, tastiera, messaggio nuovo), a volte non ne disegnava nessuna fino al primo tocco.
                // I messaggi sono al massimo 60 (`salva`): si disegnano sempre tutti, e il conto non si può più sbagliare.
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(visibili) { m in
                        RigaChat(m: m, attivo: regiaChat.fase == .normale, jarvis: jarvis)
                            .id(m.id)
                    }
                }
                // 13.9 (35) (il signore, 3 dic, con la foto: svuotata la chat restava una cornice stretta e alta, «orrenda»; «la lasciamo
                // vuota e aperta»): la chat è larga quanto il suo posto anche senza messaggi (prima la larghezza la davano i messaggi)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CorniceChat.margine)                                     // 13.9 (15) · chat TAB: dentro la scheda
            }
            .scrollDismissesKeyboard(.interactively)
            .modifier(SfumaChat(attiva: !inStampa))
            .padding(CorniceChat.scheda)                                          // le scritte scorrono dentro il vetro, lontane dagli angoli
            .onChange(of: jarvis.messaggi.count) {
                if let ultimo = visibili.last {
                    withAnimation { proxy.scrollTo(ultimo.id, anchor: .bottom) }
                }
            }
            .onAppear {
                if let ultimo = visibili.last { proxy.scrollTo(ultimo.id, anchor: .bottom) }
            }
            // si apre la tastiera e la chat si accorcia: l'ultimo messaggio resta in vista
            .onChange(of: tastiera) { _, aperta in
                guard aperta, telefono, let ultimo = visibili.last else { return }
                withAnimation(ContentView.curvaTastiera) { proxy.scrollTo(ultimo.id, anchor: .bottom) }
            }
            // il reattore grande rientra e la chat si accorcia: l'ultimo messaggio resta in vista
            .onChange(of: reattoreGrande) { _, grande in
                guard grande, let ultimo = visibili.last else { return }
                withAnimation(.timingCurve(0.38, 0.7, 0.125, 1, duration: durataRientro)) { proxy.scrollTo(ultimo.id, anchor: .bottom) }   // insieme al reattore
            }
        }
        .coordinateSpace(.named("chat"))
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { regiaChat.altezza = $0 }
        .environment(\.regiaChat, regiaChat)
        .modifier(EffettiChat(regia: regiaChat))
        .background { SfondoChatTab(regia: regiaChat, fermo: pilaCopre) }        // 13.9 (15) · il vetro e la cornice delle tab
    }

    /// 13.9 (18) · issue 22: JARVIS pensa o parla, lo sfondo è caldo (come SfondoHUD).
    private var caldoVetro: Bool { jarvis.fase == .elaboro || jarvis.fase == .parlo }

    /// 13.9 (16): i messaggi che si vedono in chat (senza quelli tolti con lo swipe; il cervello li legge tutti).
    /// 13.9 (27): gli ultimi 60, quanti ne restano dopo una riapertura (`salva`): con la pila non più «pigra» una sessione lunghissima
    /// non disegna centinaia di righe.
    private var visibili: [Messaggio] { Array(jarvis.messaggi.filter { $0.tolto != true }.suffix(60)) }

    /// 13.9 (15): la chat si sta stampando (la maschera è quella della riga che scende, niente sfumature).
    private var inStampa: Bool {
        if case .stampa = regiaChat.fase { return true }
        return false
    }

    private var barraTesto: some View {
        VStack(spacing: 6) {
            if let dati = jarvis.foto {
                HStack(spacing: 10) {
                    FotoDaDati(dati: dati)
                        .frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 8))
                    Text("Foto pronta: mi dica cosa vuole sapere, o invii così.")
                        .font(.footnote).foregroundStyle(Color.tenue)
                    Spacer()
                    Button { jarvis.foto = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.tenue).areaDito(12) }
                        .accessibilityLabel("Togli la foto")
                }
                .padding(.horizontal, 16)
            }
            // 4 dic · VIDEO (pagina «JARVIS · Video», approvata alle 23:40): il primo fotogramma con la durata in ciano; mentre il
            // telefono prepara fotogrammi e parlato «Guardo il video…», poi «Video pronto…»; la x lo toglie
            if jarvis.videoAttivo {
                HStack(spacing: 10) {
                    MiniaturaVideo(dati: jarvis.videoCopertina, durata: jarvis.videoSecondi > 0 ? VideoBreve.durata(jarvis.videoSecondi) : "")
                    Group {
                        if jarvis.videoPronto == nil {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.mini).tint(Color.ciano)
                                Text("Guardo il video…")
                            }
                        } else {
                            Text(jarvis.videoAltre ? "Video pronto (le foto scelte insieme restano fuori): mi dica cosa vuole sapere, o invii così."
                                                   : "Video pronto: mi dica cosa vuole sapere, o invii così.")
                        }
                    }
                    .font(.footnote).foregroundStyle(Color.tenue)
                    Spacer()
                    Button { jarvis.togliVideo() } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.tenue).areaDito(12) }
                        .accessibilityLabel("Togli il video")
                }
                .padding(.horizontal, 16)
            }
            // 6 dic · FILE (pagina «JARVIS · Video», scheda FILE): il foglio con la sigla; mentre il telefono lo apre «Apro la chat…»,
            // poi «Chat con Bea pronta: 1.240 messaggi, dal … al …»; la x lo toglie
            if jarvis.fileInLettura != nil || jarvis.filePronto != nil {
                HStack(spacing: 10) {
                    IconaFile(sigla: jarvis.filePronto?.sigla ?? jarvis.siglaInLettura)
                    Group {
                        if let f = jarvis.filePronto {
                            Text(f.frasePronta)
                        } else {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.mini).tint(Color.ciano)
                                Text(jarvis.fileInLettura ?? "")
                            }
                        }
                    }
                    .font(.footnote).foregroundStyle(Color.tenue)
                    Spacer()
                    Button { jarvis.togliFile() } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.tenue).areaDito(12) }
                        .accessibilityLabel("Togli il file")
                }
                .padding(.horizontal, 16)
            }
            // 27 nov · FOTO INSIEME (mockup v111): le foto scelte in fila, ognuna con la sua x; la x a destra le toglie tutte
            if !jarvis.fotoInsieme.isEmpty {
                HStack(spacing: 10) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(jarvis.fotoInsieme.enumerated()), id: \.offset) { k, dati in
                                MiniaturaPronta(dati: dati) { jarvis.togliFoto(k) }
                            }
                        }
                        .padding(.top, 6).padding(.trailing, 6)
                    }
                    .frame(width: min(CGFloat(jarvis.fotoInsieme.count) * 50 + 6, 200))
                    Text("\(jarvis.fotoInsieme.count) foto pronte: mi dica cosa vuole sapere, o invii così.")
                        .font(.footnote).foregroundStyle(Color.tenue)
                    Spacer(minLength: 0)
                    Button { jarvis.fotoInsieme = [] } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.tenue).areaDito(12) }
                        .accessibilityLabel("Togli le foto")
                }
                .padding(.horizontal, 16)
            }
            HStack(spacing: 8) {
            Menu {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button { sorgenteFoto = .camera } label: { Label("Scatta una foto", systemImage: "camera") }
                }
                Button { sorgenteFoto = .photoLibrary } label: { Label("Scegli dalla libreria", systemImage: "photo") }
                Button { sceltaFile = true } label: { Label("Allega un file", systemImage: "doc") }   // 6 dic · FILE (issue 37)
            } label: {
                Image(systemName: "camera.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(Tinta.l)
                    .shadow(color: Tinta.c.opacity(0.75), radius: 1.5)
                    .frame(width: 44, height: 44)
                    .background { VetroBarra(caldo: caldoVetro) }                 // MARK XVI: fotocamera, campo e freccia, un vetro solo
            }
            .accessibilityLabel("Fotocamera")
            // 6 dic · FILE: una chat di WhatsApp esportata (zip), un PDF o un testo; letto, resta sopra il campo e si apre la tastiera
            .fileImporter(isPresented: $sceltaFile, allowedContentTypes: [.zip, .pdf, .plainText, .commaSeparatedText]) { esito in
                guard case .success(let url) = esito else { return }
                jarvis.impostaFile(url)
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(450))   // il selettore finisce di chiudersi
                    tastiera = true
                }
            }
            TextField("Oppure scriva qui, signore…", text: $testo, axis: .vertical)
                .lineLimit(1...4)
                .focused($tastiera)
                .onChange(of: tastiera) { _, _ in scrive = false }                        // tastiera su o giù: in attesa, non sta ancora scrivendo
                .onChange(of: testo) { _, nuovo in
                    guard tastiera, !nuovo.isEmpty else { return }
                    scrive = true                                                        // preme i tasti: microfono zitto
                    giroTasti += 1
                    let mio = giroTasti
                    Task {
                        try? await Task.sleep(for: .milliseconds(1200))
                        if mio == giroTasti { scrive = false }                           // smesso di scrivere: di nuovo in attesa
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background { VetroBarra(caldo: caldoVetro, vivo: tastiera) }          // 13.9 (18): il vetro delle tab, come la chat
                .clipShape(RoundedRectangle(cornerRadius: 12))
            Button {
                let t = testo
                testo = ""
                scrive = false                      // la tastiera resta aperta: di nuovo in attesa, risponde e si può interrompere
                if jarvis.comandoScritto(t) { tastiera = false; return }   // 22 dic: un comando («apri il meteo») fa come a voce
                if telefono { Task { await jarvis.inviaScritto(t) } } else { Task { await jarvis.invia(t) } }   // iPhone: scritto mentre risponde vale come interromperlo a voce
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Tinta.l)
                    .shadow(color: Tinta.c.opacity(0.75), radius: 1.5)
                    .frame(width: 44, height: 44)
                    .background { VetroBarra(caldo: caldoVetro) }                  // MARK XVI (il signore, 22 dic 17:56): non più il riquadro pieno
                    .contentShape(RoundedRectangle(cornerRadius: 12))
            }
            .disabled((testo.trimmingCharacters(in: .whitespaces).isEmpty && jarvis.foto == nil && jarvis.fotoInsieme.isEmpty && jarvis.videoPronto == nil && jarvis.filePronto == nil) || (!telefono && jarvis.fase == .elaboro))   // iPhone: anche mentre pensa (vale come interromperlo); iPad e Mac come prima
            .accessibilityLabel("Invia")
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 10)
    }
}

/// MARK XVI · MISTO: sotto tutto il reattore il vetro scuro delle tab, tondo (fondo, luce dall'alto, bagliore dal bordo, filo). Sta fermo:
/// si disegna una volta, e quando JARVIS lavora o parla passa dal ciano al caldo.
struct VetroReattore: View {
    let caldo: Bool
    var body: some View { let _ = RegistaTocco.conta("VetroReattore");
        ZStack {
            vetro(CaloreVetro.fondo(0), Color.ciano).opacity(caldo ? 0 : 1)
            vetro(CaloreVetro.fondo(1), Color.orange).opacity(caldo ? 1 : 0)
        }
        .animation(.easeOut(duration: 0.5), value: caldo)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func vetro(_ fondo: Color, _ base: Color) -> some View {
        Canvas { gc, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2), R = Double(min(size.width, size.height)) / 2, r = R * 0.99
            let bordo = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            let luce: [Gradient.Stop] = [Gradient.Stop(color: base.opacity(0.102), location: 0), Gradient.Stop(color: base.opacity(0.026), location: 0.4),
                                         Gradient.Stop(color: base.opacity(0.06), location: 1)]
            gc.fill(bordo, with: .color(fondo.opacity(0.527)))
            gc.fill(bordo, with: .linearGradient(Gradient(stops: luce), startPoint: CGPoint(x: c.x, y: c.y - r), endPoint: CGPoint(x: c.x, y: c.y + r)))
            gc.fill(bordo, with: .radialGradient(Gradient(colors: [base.opacity(0), base.opacity(0.145)]), center: c, startRadius: R * 0.78, endRadius: r))
            gc.stroke(bordo, with: .color(base.opacity(0.255)), lineWidth: 1)
        }
    }
}

/// Le fasce attorno al reattore (dal 7 nov la GHIERA): più veloci quando JARVIS ascolta e pensa, arancioni quando lavora e parla.
/// Puro contorno: il reattore resta il cuore.
struct AnelliHUD: View {
    let fase: Fase
    @Environment(\.jarvisCoperto) private var coperto    // 26 ott sera: sotto Studio o Social si ferma sull'ultimo fotogramma
    var body: some View { let _ = RegistaTocco.conta("AnelliHUD");
        TimelineView(.animation(minimumInterval: nil, paused: coperto)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let caldo = fase == .elaboro || fase == .parlo
            let fretta: Double = fase == .elaboro ? 2.2 : (fase == .ascolto ? 1.4 : 1)
            Canvas { gc, size in
                // 7 nov sera (il signore: «la mia scelta per il reattore è Ghiera»): la GHIERA, come il mockup v274 (prova GHIERA
                // di «Fasce reattore»). Una ghiera tecnica alla Stark: 120 tacche graduate (ogni 10 lunga), il controanello
                // tratteggiato che gira al contrario, il binario con tre archi e i fermi alle estremità, il raggio di scansione che
                // passa piano, l'anello interno. Le coordinate 000 · 090 · 180 · 270 le disegna EtichetteGhiera, sopra il cuore.
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let R = Double(min(size.width, size.height)) / 2
                let base = caldo ? Color.orange : Color.ciano
                func punto(_ r: Double, _ a: Double) -> CGPoint { CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a)) }
                func cerchio(_ r: Double) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)) }
                // il bordo e le 120 tacche che scorrono piano
                gc.stroke(cerchio(R * 0.99), with: .color(base.opacity(0.32)), lineWidth: 0.8)
                var lunghe = Path(), medie = Path(), corte = Path()
                for k in 0..<120 {
                    let a = Double(k) / 120 * 2 * .pi + t * 0.03 * fretta
                    if k % 10 == 0 { lunghe.move(to: punto(R * 0.985, a)); lunghe.addLine(to: punto(R * 0.925, a)) }
                    else if k % 5 == 0 { medie.move(to: punto(R * 0.985, a)); medie.addLine(to: punto(R * 0.945, a)) }
                    else { corte.move(to: punto(R * 0.985, a)); corte.addLine(to: punto(R * 0.962, a)) }
                }
                gc.stroke(lunghe, with: .color(base.opacity(0.75)), lineWidth: 1.4)
                gc.stroke(medie, with: .color(base.opacity(0.42)), lineWidth: 0.8)
                gc.stroke(corte, with: .color(base.opacity(0.2)), lineWidth: 0.8)
                // il controanello tratteggiato, che gira al contrario (la fase del tratteggio lo fa girare)
                gc.stroke(cerchio(R * 0.9), with: .color(base.opacity(0.45)),
                          style: StrokeStyle(lineWidth: 1, dash: [1.6, 4.2], dashPhase: t * 0.12 * fretta * R * 0.9))
                // il binario (13.7, VELO: senza i tre archi coi fermi, il signore 21 nov 20:30 «toglimi quelle 3 linee curve con le lineette»)
                gc.stroke(cerchio(R * 0.855), with: .color(base.opacity(0.1)), lineWidth: 3.2)
                // il raggio di scansione: una scia che sfuma dietro
                let sa = t * 0.7 * fretta
                for i in 0..<18 {
                    let a0 = sa - Double(i) * 0.035
                    var p = Path(); p.addArc(center: c, radius: R * 0.9, startAngle: .radians(a0 - 0.035), endAngle: .radians(a0), clockwise: false)
                    gc.stroke(p, with: .color(base.opacity(0.16 * (1 - Double(i) / 18))), lineWidth: R * 0.17)
                }
                // l'anello interno, sottile
                gc.stroke(cerchio(R * 0.78), with: .color(base.opacity(0.3)), lineWidth: 0.8)
            }
            .animation(.easeInOut(duration: 0.8), value: caldo)
        }
        .allowsHitTesting(false)
    }
}

/// 7 nov sera (il signore: «nessuna sovrapposizione su numeri o scritte»): le coordinate della GHIERA, fisse e sempre dritte, sopra
/// il cuore del reattore. Ognuna nel suo riquadro scuro, così sopra i numeri non passa niente (mockup v274, ghieraEtichette).
struct EtichetteGhiera: View {
    let fase: Fase
    let palco: PalcoIcone
    var body: some View { let _ = RegistaTocco.conta("EtichetteGhiera");
        let base = fase == .elaboro || fase == .parlo ? Color.orange : Color.ciano
        GeometryReader { g in
            let R = Double(min(g.size.width, g.size.height)) / 2
            let c = CGPoint(x: g.size.width / 2, y: g.size.height / 2)
            ForEach(0..<4, id: \.self) { n in
                let a = Double(n) * .pi / 2 - .pi / 2
                Text(["000", "090", "180", "270"][n])
                    .font(.system(size: 7, weight: .semibold, design: .monospaced))
                    .foregroundStyle(base.opacity(0.95))
                    .frame(width: 26, height: 12)
                    .background(Color(red: 0.02, green: 0.03, blue: 0.035).opacity(0.82))
                    .overlay(Rectangle().stroke(base.opacity(0.6), lineWidth: 0.8))
                    .modifier(CoordinataLibera(palco: palco, x: R * 0.9 * cos(a), y: R * 0.9 * sin(a)))   // MARK XVI: sparisce se ci passa sopra un'icona o un cerchio
                    .position(x: c.x + R * 0.9 * cos(a), y: c.y + R * 0.9 * sin(a))
            }
        }
        .animation(.easeInOut(duration: 0.8), value: fase == .elaboro || fase == .parlo)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Una riga di telemetria che cambia ogni pochi secondi, come i dati che scorrono nell'armatura.
struct TelemetriaHUD: View {
    let fase: Fase
    var body: some View { let _ = RegistaTocco.conta("TelemetriaHUD");
        TimelineView(.periodic(from: .now, by: 2.5)) { ctx in
            let k = Int(ctx.date.timeIntervalSinceReferenceDate / 2.5)
            let ora = Date().formatted(.dateTime.hour().minute().second())
            let voci = ["SISTEMI NOMINALI", "VOCE \(Impostazioni.voceCloud ? "CLOUD" : "LOCALE")", "ORECCHIO \(Impostazioni.interruzioneVocale ? "ATTIVO" : "SPENTO")",
                        "MEMORIA SINCRONIZZATA", "T \(ora)", "\(ContentView.marca) · BUILD \(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?")"]
            let riga = fase == .elaboro ? "ELABORAZIONE IN CORSO" : (fase == .ascolto ? "CANALE AUDIO APERTO" : voci[k % voci.count])
            Text(riga)
                .font(.system(size: 8, weight: .medium, design: .monospaced))
                .tracking(2)
                .foregroundStyle(Color.tenue)
                .contentTransition(.numericText())
                .animation(.easeInOut(duration: 0.4), value: riga)
                .id(riga)
        }
    }
}

/// Tasti alla Stark: si schiacciano, si illuminano e tornano su con una molla.
/// L'icona del Profiler, disegnata a mano: il fascicolo del dossier con la sagoma e le righe della scheda. Ferma.
struct IconaProfiler: View {
    var body: some View { let _ = RegistaTocco.conta("IconaProfiler");
        ZStack(alignment: .topLeading) {
            Path { p in
                p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 7, y: 0)); p.addLine(to: CGPoint(x: 9, y: 2.5))
                p.addLine(to: CGPoint(x: 20, y: 2.5)); p.addLine(to: CGPoint(x: 20, y: 15)); p.addLine(to: CGPoint(x: 0, y: 15))
                p.closeSubpath()
            }
            .stroke(style: StrokeStyle(lineWidth: 1.3, lineJoin: .round))
            Image(systemName: "person.fill").font(.system(size: 7, weight: .semibold))
                .position(x: 5.5, y: 9)
            ForEach(0..<3, id: \.self) { k in
                Capsule().frame(width: 7, height: 1.1).opacity(0.75)
                    .position(x: 14.5, y: 6.5 + Double(k) * 2.8)
            }
        }
        .frame(width: 20, height: 15)
    }
}

/// Archivio: una cartella con una piccola nuvola, nello stile delle altre icone.
struct IconaArchivio: View {
    var body: some View { let _ = RegistaTocco.conta("IconaArchivio");
        ZStack(alignment: .topLeading) {
            Path { p in
                p.move(to: CGPoint(x: 0, y: 5)); p.addLine(to: CGPoint(x: 6.5, y: 5)); p.addLine(to: CGPoint(x: 8.5, y: 7.5))
                p.addLine(to: CGPoint(x: 21, y: 7.5)); p.addLine(to: CGPoint(x: 21, y: 19)); p.addLine(to: CGPoint(x: 0, y: 19))
                p.closeSubpath()
            }
            .stroke(style: StrokeStyle(lineWidth: 1.3, lineJoin: .round))
            Image(systemName: "cloud.fill").font(.system(size: 8, weight: .semibold))
                .position(x: 15, y: 3.5)
        }
        .frame(width: 21, height: 19)
    }
}

struct StileStark: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .brightness(configuration.isPressed ? 0.25 : 0)
            .animation(.spring(duration: 0.25, bounce: 0.5), value: configuration.isPressed)
    }
}

/// Una riga di luce che scorre dall'alto in basso sull'icona in lavorazione, come una scansione.
struct AnelloScansione: View {
    let attivo: Bool
    var body: some View { let _ = RegistaTocco.conta("AnelloScansione");
        if attivo {
            TimelineView(.animation(minimumInterval: nil)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                let y = (t * 0.9).truncatingRemainder(dividingBy: 1)
                GeometryReader { g in
                    LinearGradient(colors: [.clear, Color.ciano.opacity(0.9), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 8)
                        .offset(y: CGFloat(y) * (g.size.height + 8) - 8)
                }
            }
            .allowsHitTesting(false)
        }
    }
}

/// MARK XVI: il vetro scuro delle tab per la fotocamera, il campo e la freccia: lo stesso per tutti e tre; con la tastiera su il bordo del
/// campo si accende un po' di più.
struct VetroBarra: View {
    let caldo: Bool
    var vivo = false
    var body: some View { let _ = RegistaTocco.conta("VetroBarra");
        let forma = RoundedRectangle(cornerRadius: 12)
        ZStack {
            forma.fill(CaloreVetro.fondo(caldo ? 1 : 0).opacity(0.62))
                .animation(.easeInOut(duration: 0.9), value: caldo)                 // issue 22: si scalda con lo sfondo
            LuceOlografica(forma: forma, conBordo: false)
            forma.strokeBorder(Tinta.c.opacity(vivo ? 0.55 : 0.34), lineWidth: 1)
        }
    }
}

struct RigaMessaggio: View {
    let m: Messaggio
    var rimescola: Double = 0          // 0 = testo vero, 1 = caratteri da computer (chat che carica o si svuota)
    var body: some View { let _ = RegistaTocco.conta("RigaMessaggio");
        let jarvis = m.ruolo == "assistant"
        HStack(alignment: .top, spacing: 10) {
            Rectangle()
                .fill(jarvis ? Color.ciano : Color(red: 0.11, green: 0.21, blue: 0.25))
                .frame(width: 2)
                .shadow(color: jarvis ? Color.ciano.opacity(0.75) : .clear, radius: jarvis ? 3 : 0)   // 13.9 (15) · chat TAB: la barra di JARVIS si illumina
            VStack(alignment: .leading, spacing: 4) {
                Text(Glifi.rimescola("\(jarvis ? "JARVIS" : "SIGNORE") · \(m.data.formatted(date: .omitted, time: .shortened))", rimescola))
                    .font(.system(size: 9, weight: .medium, design: .monospaced))      // MARK XVI (il signore, 22 dic 17:19): le scritte della chat un filo più piccole
                    .tracking(2)
                    .foregroundStyle(jarvis ? Color.ciano : Color.tenue)
                Text(Glifi.rimescola(m.testo.isEmpty ? "…" : (m.conFoto ? (m.fotoVideo.map { "📷 \($0) · " } ?? m.video.map { "🎞 \($0) · " } ?? m.nFoto.map { "📷 \($0) foto · " } ?? "📷 ") + m.testo : m.testo), rimescola))
                    .font(.system(size: 14)).lineSpacing(2.3)          // MARK XVI: erano 16
                    .foregroundStyle(Color(red: 0.81, green: 0.91, blue: 0.95))
                    .shadow(color: jarvis ? Color.ciano.opacity(0.2) : .clear, radius: jarvis ? 5 : 0)  // 13.9 (15) · il testo di JARVIS ha la sua luce
                    .textSelection(.enabled)
                if let k = m.fotoOcchi, !k.isEmpty { FotoInChat(ids: k) }   // 13.9 (22): la pila delle FOTO di Occhi, un tocco apre FOTO
                if let k = m.fotoChat, !k.isEmpty { FotoInChat(ids: k) }    // 13.9 (28): le foto mandate dalla libreria, un tocco le rivede
                if let f = m.allegatoFile { ChipFile(file: f) }              // 6 dic · FILE: la chat, il PDF o il testo mandati
                if let immagini = m.immagini, !immagini.isEmpty {
                    GalleriaMessaggio(immagini: immagini)
                        .padding(.top, 2)
                }
                if !m.azioni.isEmpty {
                    Text("▸ " + descriviAzioni(m.azioni))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Color.tenue)                   // 13.8 (4) (issue #18): grigio come le altre scritte, non verde oliva
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct ImpostazioniView: View {
    @EnvironmentObject var jarvis: Jarvis
    @Environment(\.chiudiOVia) private var chiudi
    @AppStorage("indirizzo") private var indirizzo = Impostazioni.indirizzoPredefinito
    @AppStorage("voce") private var voce = ""
    @AppStorage("muto") private var muto = false
    @AppStorage("ascoltaApertura") private var ascoltaApertura = true
    @AppStorage("voceCloud") private var voceCloud = true
    @AppStorage("idVoceCloud") private var idVoceCloud = ""
    @AppStorage("interruzioneVocale") private var interruzioneVocale = true
    @AppStorage("richiamo") private var richiamo = true
    @AppStorage("ascoltoSempre") private var ascoltoSempre = true   // difetto 7 (25 ott): acceso anche sul Mac, come si comportava già
    @AppStorage("battitoMani") private var battitoMani = true
    @AppStorage("suoni") private var suoni = true
    @AppStorage("suonoAvvio") private var suonoAvvio = "hud"
    @State private var parola = Portachiavi.leggi()
    @State private var voci: [AVSpeechSynthesisVoice] = []
    @State private var vociCloud: [VoceRemota] = []
    @State private var statoCloud = ""

    var body: some View { let _ = RegistaTocco.conta("ImpostazioniView");
        NavigationStack {
            Form {
                // 7 nov (il signore: «falle tutte uguali»): le righe come i pannelli delle altre sezioni (velo ciano), non il grigio di iOS
                Group {
                Section {
                    SecureField("Parola d'ordine", text: $parola)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: { Text("Accesso") } footer: {
                    Text("La stessa impostata come JARVIS_TOKEN su Supabase. Resta nel portachiavi dell'iPhone.")
                }

                Section {
                    Toggle("Voce di JARVIS (cloud)", isOn: $voceCloud)
                    if voceCloud {
                        // 30 dic (il signore: «fallo»): la pagina della scelta è nostra (VistaVoce.swift), col velo ciano come le altre: quella di iOS restava grigia
                        NavigationLink { PaginaVoceCloud(voci: vociCloud) } label: { LabeledContent("Voce cloud", value: nomeVoceCloud) }
                        if !statoCloud.isEmpty {
                            Text(statoCloud).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                } header: { Text("Voce di JARVIS") } footer: {
                    Text("Voce neurale ElevenLabs, generata dal cervello. Se il cloud non risponde, JARVIS usa la voce dell'iPhone qui sotto.")
                }
                .task(id: voceCloud) { await caricaVociCloud() }

                Section("Voce dell'iPhone") {
                    Picker("Voce", selection: $voce) {
                        Text("Automatica (la migliore installata)").tag("")
                        ForEach(voci, id: \.identifier) { v in
                            Text("\(v.name) · \(qualita(v))").tag(v.identifier)
                        }
                    }
                    Toggle("Silenzioso (solo testo)", isOn: $muto)
                    Toggle("In ascolto appena si apre", isOn: $ascoltaApertura)
                    Button("Prova la voce") {
                        Task { await jarvis.parla("Buonasera, Sir. Sistemi in linea, e pronto a servirla.") }
                    }
                }

                Section {
                    Toggle("Interruzione a voce", isOn: $interruzioneVocale)
                    Toggle("Richiamo «Jarvis» senza toccare", isOn: $richiamo)
                    if richiamo { Toggle("Risponde a qualsiasi frase (non solo «Jarvis»)", isOn: $ascoltoSempre) }
                    if richiamo { Toggle("Due battiti di mani per chiamarlo", isOn: $battitoMani) }
                    NavigationLink("La mia voce") { VistaLaMiaVoce() }
                    Toggle("Suoni dell'interfaccia", isOn: $suoni)
                    if suoni {
                        Picker("Suono delle icone all'avvio", selection: $suonoAvvio) {
                            Text("HUD (tick digitali)").tag("hud")
                            Text("Note").tag("note")
                            Text("Nessuno").tag("off")
                        }
                    }
                } header: { Text("Alla Stark") } footer: {
                    Text("Con l'interruzione a voce, mentre JARVIS parla basta dire «Jarvis», «basta» o «aspetta» per zittirlo e prendere la parola. L'iPhone tiene acceso il microfono mentre lui parla; se la voce le sembra meno piena, la spenga. Con il richiamo, quando JARVIS è in attesa e l'app è aperta basta dire «Jarvis, …»: le altre voci vengono ignorate. Il microfono resta acceso, quindi consuma un po' più di batteria.")
                }

                SezioneChiamate()          // 16.0 (35) · MARK XVI: JARVIS che chiama (ChiamataJarvis.swift), come il mockup

                Section {
                    TextField("Indirizzo", text: $indirizzo)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.footnote.monospaced())
                } header: { Text("Cervello") } footer: {
                    Text("Le voci Premium si scaricano da Impostazioni › Accessibilità › Contenuti letti › Voci › Italiano.")
                }

                Section {
                    Text("«Ehi Siri, parla con Jarvis» · «Ehi Siri, buongiorno Jarvis»")
                        .font(.footnote)
                    Text("Tasto Azione: Impostazioni › Tasto Azione › Comando rapido › Jarvis › Parla con Jarvis")
                        .font(.footnote).foregroundStyle(.secondary)
                } header: { Text("Siri e tasto Azione") }

                Section {
                    Text("Comando rapido «\(Strumenti.comandoInvio)»: riceve numero e testo e invia SMS o iMessage senza chiedere conferma.")
                        .font(.footnote)
                    Text("Briefing: automazione «Sveglia › Quando viene interrotta» › Briefing di Jarvis.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Text("Meteo locale fornito da \u{F8FF} Meteo.")
                        .font(.footnote).foregroundStyle(.secondary)
                } header: { Text("Automazioni") }

                Section {
                    Button("Nuova conversazione", role: .destructive) { jarvis.svuotaChiesto = true; chiudi() }   // si chiude e la chat si svuota con l'animazione del cestino
                } footer: {
                    Text("Cancella la cronologia sull'iPhone. Note e memoria di JARVIS restano nel cervello.")
                }
                }
                .listRowBackground(Color.ciano.opacity(0.06))
            }
            // 7 nov (il signore: «le pagine devono avere tutte lo stesso sfondo»): niente grigio di iOS dietro le righe; la testata
            // allo stesso posto delle altre sezioni (16 punti sotto «Fatto» e dal bordo)
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 16, for: .scrollContent)
            .contentMargins(.horizontal, 16, for: .scrollContent)
            // 5 nov (il signore: «se scorro si vede quella barra grigia»): «Fatto» in una riga sua sopra la pagina, come «Chiudi»
            // 7 nov sera: la testata nella riga di «Fatto», come in tutte le sezioni
            // 9 nov (il signore: «chiudi»): «Chiudi» come tutte le sezioni senza fotocamera e come il mockup (prima «Fatto»)
            .modifier(ConBarraChiudi(tinta: Color.ciano, testo: "Chiudi",
                                     testata: DatiTestata(titolo: "Impostazioni", sottotitolo: "configurazione nucleo", icona: "gearshape")) {
                Portachiavi.salva(parola.trimmingCharacters(in: .whitespacesAndNewlines))
                chiudi()
            })
            .background(SfondoSezione())                     // dietro anche alla riga di «Fatto», come nelle altre sezioni
            .navigationBarTitleDisplayMode(.inline)
            .task { voci = await Jarvis.vociPronte() }               // 1 gen: l'elenco da dietro: sul filo principale, su iOS 27, poteva fermare la pagina
        }
        // 4 nov (il signore: «ciano come il resto, mai il blu di iOS»): interruttori, «Fatto», il ritorno da «La mia voce» e il
        // cursore in ciano, come nel mockup
        .tint(Color.ciano)
        // 14.0 (33): la scheda nella 3V (come la pagina di prova): voce e ascolto, un tocco accende o spegne come l'interruttore di qui
        .schedaTab("Impostazioni", MiniSezioni.Dati(grande: "Voce e ascolto", piccole: [voceCloud ? "Voce cloud: predefinita" : "Voce dell'iPhone"],
                                                    voci: [MiniSezioni.Voce(id: "voceCloud", testo: "Voce di JARVIS (cloud)", coda: voceCloud ? "ACCESO" : "SPENTO"),
                                                           MiniSezioni.Voce(id: "muto", testo: "Silenzioso (solo testo)", coda: muto ? "ACCESO" : "SPENTO"),
                                                           MiniSezioni.Voce(id: "ascoltaApertura", testo: "In ascolto appena si apre", coda: ascoltaApertura ? "ACCESO" : "SPENTO")])) { id in
            Suoni.tocco()
            switch id {
            case "voceCloud": voceCloud.toggle()
            case "muto": muto.toggle()
            case "ascoltaApertura": ascoltaApertura.toggle()
            default: break
            }
            return nil
        }
    }

    /// La voce scelta, come nella riga di prima: «Predefinita», oppure nome e descrizione (niente finché l'elenco non è arrivato).
    private var nomeVoceCloud: String { idVoceCloud.isEmpty ? "Predefinita" : (vociCloud.first { $0.id == idVoceCloud }?.scritta ?? "") }

    private func caricaVociCloud() async {
        guard voceCloud else { return }
        #if DEBUG && os(iOS)
        if RegistaTocco.acceso {                                                                 // banco: tre voci finte, sul simulatore l'elenco vero non arriva
            vociCloud = [VoceRemota(id: "prova-1", nome: "Voce uno", descrizione: "calma e profonda, adatta ai racconti lunghi"),
                         VoceRemota(id: "prova-2", nome: "Voce due", descrizione: nil), VoceRemota(id: "prova-3", nome: "Voce tre", descrizione: "chiara")]
            statoCloud = "Attiva · 3 voci."
            return
        }
        #endif
        statoCloud = "Cerco le voci…"
        if let elenco = await VoceCloud.elencoVoci() {
            vociCloud = elenco
            statoCloud = elenco.isEmpty ? "Attiva, con la voce scelta nel cervello. Le voci dell'account non si vedono: alla chiave ElevenLabs forse manca il permesso «Voices · Read»." : "Attiva · \(elenco.count) voci disponibili."
        } else {
            statoCloud = "Non ancora attiva: manca la chiave ElevenLabs nel cervello. Intanto parla la voce dell'iPhone."
        }
    }

    private func qualita(_ v: AVSpeechSynthesisVoice) -> String {
        switch v.quality {
        case .premium: return "Premium"
        case .enhanced: return "Ottimizzata"
        default: return "Base"
        }
    }
}

// Registro di bordo leggibile: «dati_leggi ×6» diventa «ha consultato le serate (6 letture)»
func descriviAzioni(_ azioni: [String]) -> String {
    let nomi: [String: (String, String)] = [
        "dati_leggi": ("ha consultato le serate", "letture"),
        "serata_riepilogo": ("ha fatto i conti della serata", "serate"),
        "note_salva": ("ha salvato una nota", "note"),
        "note_cerca": ("ha consultato le note", "ricerche"),
        "note_completa": ("ha aggiornato una nota", "note"),
        "memoria_salva": ("se l'è segnato in memoria", "ricordi"),
        "memoria_dimentica": ("ha dimenticato", "ricordi"),
        "web_search": ("ha cercato sul web", "ricerche"),
        "meteo": ("ha guardato il meteo", "controlli"),
        "discogs_cerca": ("ha cercato su Discogs", "ricerche"),
        "calendario_crea": ("ha segnato in calendario", "eventi"),
        "calendario_leggi": ("ha guardato il calendario", "letture"),
        "promemoria_crea": ("ha creato un promemoria", "promemoria"),
        "contatti_cerca": ("ha cercato in rubrica", "ricerche"),
        "chiama": ("ha preparato la chiamata", "chiamate"),
        "messaggio": ("ha preparato il messaggio", "messaggi"),
        "naviga": ("ha preparato il percorso", "percorsi"),
        "invia_messaggio": ("ha inviato il messaggio", "messaggi"),
        "riconosci_musica": ("ha ascoltato la musica", "ascolti"),
        "apri_apple_music": ("ha aperto Apple Music", "volte"),
        "immagini_cerca": ("ha cercato immagini", "ricerche"),
        "foto_cerca": ("ha cercato tra le sue foto", "ricerche"),
        "apri_pagina": ("ha aperto la pagina", "pagine"),
        "salute_battito": ("ha letto i battiti", "letture"),
        "musica_riproduci": ("ha messo la musica", "brani"),
        "musica_controllo": ("ha comandato la musica", "comandi"),
        "meteo_qui": ("ha guardato il cielo qui", "controlli"),
        "bar_magazzino": ("ha controllato bar e magazzino", "controlli"),
    ]
    var ordine: [String] = []
    var conta: [String: Int] = [:]
    for a in azioni {
        if conta[a] == nil { ordine.append(a) }
        conta[a, default: 0] += 1
    }
    return ordine.map { a in
        let (frase, unita) = nomi[a] ?? (a, "volte")
        let n = conta[a] ?? 1
        return n > 1 ? "\(frase) (\(n) \(unita))" : frase
    }.joined(separator: " · ")
}

/// 16.0 (1) (24 dic): una foto dai suoi dati, a riempire lo spazio che le si dà. Riceve solo i dati: finché la foto è quella non si
/// rifà. Prima stava scritta nelle schermate e si riapriva da capo a ogni parola sentita, mentre la foto aspettava la domanda.
struct FotoDaDati: View {
    let dati: Data
    var body: some View { let _ = RegistaTocco.conta("FotoDaDati");
        if let img = UIImage(data: dati) { Image(uiImage: img).resizable().scaledToFill() }
    }
}

/// 4 dic · VIDEO: il video scelto, sopra il campo: il primo fotogramma con la durata in ciano in basso a destra.
private struct MiniaturaVideo: View {
    let dati: Data?
    let durata: String
    var body: some View { let _ = RegistaTocco.conta("MiniaturaVideo");
        ZStack(alignment: .bottomTrailing) {
            if let dati, let img = UIImage(data: dati) {
                Image(uiImage: img).resizable().scaledToFill().frame(width: 44, height: 44)
            } else {
                Color.fondo.frame(width: 44, height: 44)
            }
            if !durata.isEmpty {
                Text(durata)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.ciano)
                    .shadow(color: .black, radius: 2)
                    .padding(.trailing, 3).padding(.bottom, 2)
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(red: 0.11, green: 0.21, blue: 0.25), lineWidth: dati == nil ? 1 : 0))
        .accessibilityLabel(durata.isEmpty ? "Video" : "Video di \(durata)")
    }
}

/// 27 nov · FOTO INSIEME: una delle foto scelte, sopra il campo, con la sua x per toglierla.
private struct MiniaturaPronta: View {
    let dati: Data
    let togli: () -> Void
    var body: some View { let _ = RegistaTocco.conta("MiniaturaPronta");
        FotoDaDati(dati: dati)
            .frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(alignment: .topTrailing) {
                Button(action: togli) {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 16))
                        .symbolRenderingMode(.palette).foregroundStyle(Color.tenue, Color.fondo)
                        .areaDito(10)
                }
                .offset(x: 6, y: -6)
                .accessibilityLabel("Togli questa foto")
            }
    }
}

/// Fotocamera o libreria foto (UIKit dentro SwiftUI).
struct Fotocamera: UIViewControllerRepresentable {
    let sorgente: UIImagePickerController.SourceType
    let suFoto: (UIImage) -> Void
    @Environment(\.chiudiOVia) var chiudi

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = UIImagePickerController.isSourceTypeAvailable(sorgente) ? sorgente : .photoLibrary
        p.delegate = context.coordinator
        return p
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinatore { Coordinatore(self) }

    final class Coordinatore: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let padre: Fotocamera
        init(_ padre: Fotocamera) { self.padre = padre }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            let immagine = info[.originalImage] as? UIImage
            padre.chiudi()
            if let immagine { padre.suFoto(immagine) }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { padre.chiudi() }
    }
}

/// Build 23: i due posti del reattore, misurati nella schermata (grande al centro, piccolo nella barra in alto con la tastiera aperta).
nonisolated private struct PostiReattore: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] { [:] }
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// La riga di «MARK VIII»: le icone in alto a destra si allineano al centro di quella scritta.
extension VerticalAlignment {
    nonisolated private enum RigaMark: AlignmentID {
        static func defaultValue(in d: ViewDimensions) -> CGFloat { d[VerticalAlignment.center] }
    }
    nonisolated static let rigaMark = VerticalAlignment(RigaMark.self)
}


// MARK: - MARK X · arrivo delle icone in alto
private struct ArrivoTesta: ViewModifier {
    let posto: Int, arrivate: Int
    /// 20 nov · avvio SINGOLO: l'icona non arriva da destra, prende il posto del suo ologramma con un lampo (come «icoCarica» del mockup).
    let olo: Bool
    func body(content: Content) -> some View {
        let dentro = posto < arrivate
        let attivo = olo, alone = Color.ciano                  // copiati qui: la chiusura del lampo gira fuori dal main actor
        content
            .opacity(dentro ? 1 : 0)
            .offset(x: dentro || olo || UIAccessibility.isReduceMotionEnabled ? 0 : 28)   // da destra; con «Riduci movimento» solo dissolvenza
            // il lampo parte quando l'icona entra; conta solo nell'avvio SINGOLO (a scena finita `olo` torna falso senza rifarlo)
            .keyframeAnimator(initialValue: 0.0, trigger: dentro) { vista, lampo in
                vista
                    .brightness(0.35 * (attivo ? lampo : 0))
                    .shadow(color: alone.opacity(0.95 * (attivo ? lampo : 0)), radius: 6 * (attivo ? lampo : 0))
            } keyframes: { _ in
                CubicKeyframe(1.0, duration: 0.15)
                CubicKeyframe(0.0, duration: 0.35)
            }
            .allowsHitTesting(dentro)
    }
}
extension View {
    /// L'icona in alto arriva quando tocca a lei (vedi `accendi()`): da destra, o (avvio SINGOLO) al posto del suo ologramma.
    func arrivoTesta(_ posto: Int, arrivate: Int, olo: Bool = false) -> some View { modifier(ArrivoTesta(posto: posto, arrivate: arrivate, olo: olo)) }
}

#if DEBUG && os(iOS)
extension ContentView {
    /// Il banco del tocco (RegistaTocco.swift): quello che il regista legge e rimette a posto. Solo ramo claude/tocco.
    private func agganciaRegista() {
        RegistaTocco.condiviso.ganci = GanciTocco(palco: palco, dock: dock, naviga: naviga, pila: pila, jarvis: jarvis,
                                                  chiudiSezioni: { chiudiTutteLeSezioni() },
                                                  tendina: { (aperta: tendinaAperta, tira: tendinaTrascina) },
                                                  chiudiTendina: { chiudiTendina() },
                                                  tastiera: { tastiera },
                                                  scrivi: { si in tastiera = si },
                                                  sistemi: { mostraSistemi },
                                                  accese: { sezioniAccese.map(\.nome) })
        RegistaTocco.condiviso.parti()
    }
}
#endif
