import SwiftUI
import Combine
import UIKit
import WatchKit
import Charts
import AVFoundation

/// I suoni del signore anche al polso: gli stessi file dell'iPhone, trascinati nel target dell'orologio.
/// «tick» (o «tocco») al tocco di un'icona, «avvio» all'inizio dell'animazione, «scheda» e «schedapronta» nelle sezioni.
/// Se mancano, silenzio e solo vibrazione.
@MainActor
enum SuoniOrologio {
    private static var lettori: [AVAudioPlayer] = []
    private static var cache: [String: URL?] = [:]

    /// Decisione 37 (24 ott): i suoni non cambiano più la sessione audio mentre JARVIS parla o ascolta.
    /// Prima ogni suono metteva la categoria `.ambient` anche sulla sessione attiva di JARVIS (`.playAndRecord` mentre ascolta
    /// e mentre parla con l'orecchio acceso, `.playback` senza orecchio). Cambiare categoria a sessione attiva vale subito:
    /// `.ambient` non registra, quindi microfono, aggiunta e orecchio delle interruzioni restavano sordi; e `.ambient` segue la
    /// modalità silenziosa, quindi con il Watch in silenzioso la voce di JARVIS poteva ammutolire a metà frase.
    /// Ora, finché l'audio è di JARVIS (anche Shazam e la voce dell'allarme della Sentinella), il suono suona nella sessione
    /// così com'è, senza toccarla; gli altri momenti restano come prima (`.ambient`). Nessun suono cambia: cambia solo il canale.
    static weak var jarvis: JarvisOrologio?
    private static var audioDiJarvis: Bool {
        (jarvis?.usaAudio ?? false) || Musica.inAscolto || SentinellaOrologio.condiviso.parla
    }
    /// La categoria dei suoni (`.ambient`), solo se l'audio non è di JARVIS. Vero se l'ha messa.
    @discardableResult private static func sessioneSuoni() -> Bool {
        guard !audioDiJarvis else { return false }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        return true
    }
    private static func file(_ nome: String) -> URL? {
        if let u = cache[nome] { return u }
        let u = ["m4a", "mp3", "wav", "caf"].lazy.compactMap { Bundle.main.url(forResource: nome, withExtension: $0) }.first
        cache[nome] = u
        return u
    }
    static func tick() { suona(file("tick") ?? file("tocco"), volume: 1.0) }          // click: 100%
    /// MARK XI: lo scatto della barra quando un'icona passa al centro (il click «ruota» dell'iPhone) e il tono dell'ologramma che si crea.
    static func scatto() { suona(file("ruota"), volume: 0.86) }
    static func tonoOlo() { suona(file("olo"), volume: 0.86) }
    /// Avvio del polso («avvioorologio»; se manca, quello dell'iPhone). 13 nov: JARVIS II ad hoc, un click di caricamento per
    /// ognuna delle 25 icone del polso (15.0 (14): anche App), al passo del polso (`AvvioOrologio.colpi` ÷ 1,15), poi la voce e la coda che sfuma.
    /// `fra`: la musica parte fra tanti secondi, al campione esatto (play(atTime:) sull'orologio dell'audio).
    static func avvio(fra: TimeInterval = 0) {                           // 100%
        if let p = lettoreAvvio {
            lettoreAvvio = nil
            if fra > 0 { p.play(atTime: p.deviceCurrentTime + fra) } else { p.play() }
            fineVoce = Date().addingTimeInterval(max(0, fra) + p.duration)    // 14 nov: quando finisce davvero la voce dell'avvio
            lettori.append(p); lettoreVoce = p; return
        }
        suona(file("avvioorologio") ?? file("avvio"), volume: 1.0)
    }
    // 12.0 (14) · l'avvio è JARVIS II (16,6 s): la voce continua dopo le icone. Il microfono aspetta che finisca; se il signore
    // tocca il reattore o JARVIS deve parlare, sfuma in mezzo secondo (come sull'iPhone).
    private static var lettoreVoce: AVAudioPlayer?
    private static var fineVoce: Date?
    private static var chiudiVoce = false
    /// 13 nov: l'avvio è aperto dall'accensione (`apriAvvio`, prima che parta il file) a sequenza finita: una richiesta nel primo
    /// istante (la complicazione che apre l'app) non va persa. Fuori dall'avvio non resta niente in sospeso.
    private static var avvioAperto = false
    static func apriAvvio() { avvioAperto = true; chiudiVoce = false }
    static func sfumaAvvio() { if avvioAperto || lettoreVoce != nil { chiudiVoce = true } }
    static func attendiFineAvvio() async {
        try? await Task.sleep(for: .milliseconds(100))                  // play(atTime:) può partire un attimo dopo
        // 14 nov (il signore: «quando inizia a parlare parte il microfono e lo interrompe; deve finire di parlare»): si aspetta la
        // fine vera della traccia (il suo orario), non solo «isPlaying», che al polso può risultare falso un attimo: il microfono
        // (che cambia la sessione audio) partiva sopra la voce e la tagliava. Solo il tocco sul reattore la accorcia (chiudiVoce).
        while let p = lettoreVoce, p.isPlaying || (fineVoce.map { Date() < $0 } ?? false) {
            if chiudiVoce {
                p.setVolume(0, fadeDuration: 0.5)
                try? await Task.sleep(for: .milliseconds(520))
                p.stop()
                break
            }
            try? await Task.sleep(for: .milliseconds(50))
        }
        lettoreVoce = nil
        fineVoce = nil
        chiudiVoce = false
        avvioAperto = false
    }
    /// L'avvio si carica prima: quando parte, parte all'istante (le icone sono agganciate alla musica).
    static func preparaAvvio() {
        guard let url = file("avvioorologio") ?? file("avvio"), let p = try? AVAudioPlayer(contentsOf: url) else { return }
        if sessioneSuoni() {                                             // decisione 37: non sulla sessione di JARVIS
            try? AVAudioSession.sharedInstance().setActive(true)        // l'audio è dell'app prima che suoni: la corona lo regola
        }
        p.volume = 1.0
        p.prepareToPlay()
        lettoreAvvio = p
    }
    private static var lettoreAvvio: AVAudioPlayer?
    /// Conferme (Shazam e le altre): solo la vibrazione. Il suono «pronto» è tolto (20 ott, su richiesta).
    static func pronto() {}
    /// Spunte verdi «Fatto» (promesse, spesa, ricordi): il suono «pronto» resta, 100%.
    static func fatto() { suona(file("pronto"), volume: 1.0) }
    /// Click delle icone in alto (Ricordi, Cronologia): «clicktesta», 50%.
    static func clickTesta() { sfumaAvvio(); suona(file("clicktesta") ?? file("tick"), volume: 1.0) }   // 13 nov: come il tocco, la voce dell'avvio sfuma
    /// La conversazione si svuota: «chatsvuota», 70%.
    static func chatSvuota() { suona(file("chatsvuota"), volume: 1.0) }
    /// 13.7: la pressione lunga sul reattore, microfono SPENTO: lo stesso suono dell'iPhone («spento», scelto dal signore il 9 nov).
    static func spento() { suona(file("spento"), volume: 1.0) }
    /// La conversazione si ricarica all'avvio: «chatcarica», 70%.
    static func chatCarica() { suona(file("chatcarica"), volume: 0.7) }
    /// Apertura delle sezioni senza fotocamera (Bea, Spesa): «apertura», 70%; «schedaPronta» lo sfuma.
    static func apertura() {
        guard let url = file("apertura"), let p = try? AVAudioPlayer(contentsOf: url) else { schedaApre(); return }
        sessioneSuoni()                                                   // decisione 37: .ambient solo se JARVIS non usa l'audio
        p.volume = 1.0
        lettoreScheda?.stop()
        lettoreScheda = p
        p.play()
    }
    /// Una sezione si apre (caricamento) e quando è pronta: «scheda» e «schedapronta», come sull'iPhone.
    static func schedaApre() {
        guard let url = file("scheda"), let p = try? AVAudioPlayer(contentsOf: url) else { return }
        sessioneSuoni()                                                   // decisione 37: .ambient solo se JARVIS non usa l'audio
        p.volume = 1.0                                                    // schede: 100%
        lettoreScheda?.stop()
        lettoreScheda = p
        p.play()
    }
    static func schedaPronta() {
        if let p = lettoreScheda, p.isPlaying { p.setVolume(0, fadeDuration: 0.18) }
        suona(file("schedapronta"), volume: 1.0)
    }
    private static var lettoreScheda: AVAudioPlayer?
    private static func suona(_ url: URL?, volume: Float) {
        guard let url, let p = try? AVAudioPlayer(contentsOf: url) else { return }
        sessioneSuoni()                                                   // decisione 37: .ambient solo se JARVIS non usa l'audio
        p.volume = volume
        lettori.removeAll { !$0.isPlaying }
        lettori.append(p)
        p.play()
    }
}

/// Schermata dell'orologio: il reattore, il campo per dettare e la risposta di JARVIS.
struct VistaOrologio: View {
    @EnvironmentObject var jarvis: JarvisOrologio
    @Environment(\.scenePhase) private var scena
    @ObservedObject private var cuore = Cuore.condiviso
    @ObservedObject private var sentinella = SentinellaOrologio.condiviso
    @ObservedObject private var schedaSi = SchedaSi.condivisa       // 13.1 (2): il sì dal polso
    @State private var mostraSentinella = false
    @State private var scheda: Reparto?                  // la sezione aperta (Diario, Sonno, Meteo…)
    @State private var polso: SchermataPolso?            // build 22: PROTOCOLLI, TRACCIA, RADAR, PRIORITÀ
    @State private var dettato = ""
    @State private var chiediPulizia = false
    @State private var mostraVitals = false
    /// 15.0 (19) (debug del polso, 14 dic): ogni apertura o chiusura ha il suo numero; la sezione si mostra 0,35 s dopo (il tempo che
    /// la precedente si chiuda) solo se nel frattempo non ne è arrivata un'altra. Prima «apri il meteo» e subito «chiudi» lasciava
    /// aprire il Meteo lo stesso, e due aperture di fila ne mostravano due.
    @State private var apertura = 0
    /// La sezione che si sta aprendo (quei 0,35 s): per la regia è già davanti, così un «chiudi» la trova e il cervello sa cosa c'è.
    @State private var inApertura: String?
    @State private var accese = 0                        // quante icone si sono già accese all'avvio
    @State private var acceso = false                    // sequenza di avvio: reattore e icone si accendono in fila
    @State private var zeroAvvio: Date?                  // 13.7: l'inizio della traccia d'avvio (sul suono che si sente): la testa si scrive a tempo
    @State private var iconeAvvio: [(nome: String, quando: Double)] = []   // NOMI (27 dic): le icone nell'ordine in cui si accendono, coi loro click
    @State private var testaFinita = false               // 13.7: la testa ha finito di scriversi (J.A.R.V.I.S. · MARK XIV · SISTEMI IN LINEA)
    /// 13.8 (2) (il signore, 22 nov 08:44, video: «le icone caricano così e non è bello»): aprendo l'app il Watch mostra per un attimo
    /// la sua foto dell'ultima volta (la schermata piena, perfino quella di una versione vecchia), poi tutto si spegne e parte l'avvio.
    /// In sottofondo la schermata resta solo col suo fondo, come il primo istante dell'avvio: la foto che il Watch tiene è quella, e
    /// l'avvio parte senza salti. Tornando attiva (senza un avvio nuovo) il contenuto riappare in 0,25 s.
    @State private var perLaFoto = false
    /// 13.8 (3): dove comincia la testa sullo schermo (la prima misura, a schermata ferma). Con l'altezza dello schermo dice quanto
    /// spazio c'è per il reattore, la barra e lo stato.
    @State private var testaY: CGFloat = 0
    @State private var iconaAttiva: Int?                 // scorciatoia in corso: pulsa finché JARVIS non ha finito
    @State private var chatDa: Date?                      // la conversazione si decodifica all'avvio (come sull'iPhone)
    @State private var svuotaDa: Date?                    // la conversazione si ritira verso sinistra quando si pulisce
    @State private var barraInFondo = false                // avvio: la barra parte dall'ultima icona (Bea)
    @State private var scorriA: Int?                       // avvio: l'icona che sta per accendersi, che la barra porta sul bordo sinistro
    @State private var mostraVitalsA = false               // banco
    @State private var mostraVitalsB = false               // banco
    @State private var mostraVitalsC = false               // banco
    @State private var mostraVitalsE = false               // banco
    @State private var mostraVitalsF = false               // banco
    @State private var mostraVitalsG = false               // banco
    @State private var passoBarra = 0.15                   // quanto dura ogni scorrimento (il tempo fino al colpo dopo)
    /// MARK XI: la barra va col dito, con l'ologramma nel reattore (non osservata qui: la leggono solo barra, icone e ologramma)
    @State private var ruota = RuotaPolso()
    @AppStorage("vibrazioni") private var vibrazioni = true   // al posto dei suoni dell'iPhone: tocchi sul polso

    private let ciano = Color(red: 0.282, green: 0.886, blue: 0.91)

    var body: some View {
        let _: Void = ProvaPolso.accesa ? Self._printChanges() : ()
        NavigationStack {
            principale
                .avvisaRighe()                                        // MARK XI: toccando fuori dalla riga delle foto, la corona torna alla pagina
                .onAppear { jarvis.principaleVisibile = true }       // build 31: in attesa ascolta solo dalla schermata principale
                .onDisappear { jarvis.principaleVisibile = false }
                .navigationDestination(isPresented: $mostraVitals) { VistaVitalsOrologio() }
                .navigationDestination(isPresented: $mostraVitalsA) { VistaVitalsNuovaA() }          // banco
                .navigationDestination(isPresented: $mostraVitalsB) { VistaVitalsNuovaB() }          // banco
                .navigationDestination(isPresented: $mostraVitalsC) { VistaVitalsNuovaC() }          // banco
                .navigationDestination(isPresented: $mostraVitalsE) { VistaVitalsNuovaA().equatable() }          // banco
                .navigationDestination(isPresented: $mostraVitalsF) { PaginaVitalsA() }          // banco
                .navigationDestination(isPresented: $mostraVitalsG) { PaginaVitalsVecchia() }          // banco
                .navigationDestination(isPresented: $mostraSentinella) { VistaSentinellaOrologio() }
                .navigationDestination(item: $scheda) { r in paginaScheda(r) }
                .navigationDestination(item: $polso) { s in paginaPolso(s) }
                // 13.8 (2) (il signore, 22 nov 08:55: «togliamo quei due tasti in alto che ci rubano spazio… sono veramente inutili»):
                // niente più Ricordi e Conversazione nella riga dell'ora (Ricordi resta una sezione, come prima)
        }
        // 13.1 (2): il sì dal polso (mockup FUORI): la scheda Sì / No sopra l'app, ovunque si trovi
        .overlay {
            if let s = schedaSi.scheda {
                VistaSchedaSi(scheda: s).transition(.opacity.combined(with: .offset(y: 8)))
            }
        }
        .animation(.easeOut(duration: 0.26), value: schedaSi.scheda)
        // 13.4: l'allarme del cuore sta sopra anche alla scheda del sì (il tasto ANNULLA resta sempre libero)
        .overlay { if cuore.conto != nil { allarme } }
        // Sentinella: «Perimetro violato, Sir» a tutto schermo, ovunque si trovi nell'app
        .fullScreenCover(item: $sentinella.allarme) { a in VistaAllarmeOrologio(allarme: a) }
        .confirmationDialog("Pulire la conversazione? Memoria e note restano.", isPresented: $chiediPulizia) {
            Button("Pulisci", role: .destructive) { svuotaChat() }
            Button("Annulla", role: .cancel) {}
        }
        .onChange(of: jarvis.svuotaRichiesto) { _, chiesto in
            guard chiesto else { return }
            jarvis.svuotaRichiesto = false
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.45))   // la Cronologia ha finito di chiudersi: la chat si vede mentre si ritira
                chiediPulizia = true
            }
        }
        .onAppear {
            jarvis.controllaCollegamento()
            PosizioneOrologio.risveglia()            // il GPS si scalda subito: la domanda non lo aspetta
            accendi()
            // build 23, decisione 39: la guida chiesta dal polso non parte sull'iPhone: JARVIS dice il motivo
            let j = jarvis
            GuidaPolso.condivisa.annuncia = { [weak j] motivo in j?.annunciaGuida(motivo) }
            // 12.0 (10): la regia al polso apre e chiude le sezioni con le strade della schermata
            let regia = RegiaPolso.condivisa
            regia.apri = { r in apri(r) }
            regia.apriPolso = { s in apriPolso(s) }
            regia.chiudi = {
                apertura += 1; inApertura = nil                        // 15.0 (19): un'apertura in arrivo non riapre dopo il «chiudi»
                mostraVitals = false; mostraSentinella = false; scheda = nil; polso = nil; mostraVitalsA = false; mostraVitalsB = false; mostraVitalsC = false; mostraVitalsE = false; mostraVitalsF = false; mostraVitalsG = false
                aggiornaRegia()
            }
        }
        // 12.0 (10): la regia al polso sa quale sezione è aperta (anche chiusa col dito)
        .onChange(of: scheda) { _, _ in aggiornaRegia() }
        .onChange(of: polso) { _, _ in aggiornaRegia() }
        .onChange(of: mostraVitals) { _, _ in aggiornaRegia() }
        .onChange(of: mostraSentinella) { _, _ in aggiornaRegia() }
        .onChange(of: scena) { _, fase in
            if fase == .background { perLaFoto = true }         // 13.8 (2): la foto del Watch è il fondo dell'avvio, non la schermata piena
            else if fase == .active, perLaFoto { withAnimation(.easeOut(duration: 0.25)) { perLaFoto = false } }
            jarvis.scenaCambiata(attiva: fase == .active)       // build 30: fuori schermo niente ascolti da soli
            if fase == .active { PonteOrologio.condiviso.mandaBatteria() }   // 13.7: la batteria del polso per la tab PAGINE
            if fase == .active { PosizioneOrologio.risveglia() } else if fase == .background { PosizioneOrologio.dormi(); jarvis.vaInSottofondo() }
        }
        // comando vocale: «apri il meteo», «fammi vedere la spesa»
        .onChange(of: jarvis.repartoRichiesto) { _, r in
            guard let r else { return }
            jarvis.repartoRichiesto = nil
            jarvis.diciSeSoloIPhone(r)          // decisione 36: «… vive sull'iPhone, Sir.» anche a voce (le altre: niente)
            apri(r)
        }
        // build 22, comando a frase esatta: «protocollo notte», «traccia il luogo», «radar pioggia», «rapporto posta»
        .onChange(of: jarvis.polsoRichiesto) { _, s in
            guard let s else { return }
            jarvis.polsoRichiesto = nil
            apriPolso(s)
        }
        .onChange(of: jarvis.fase) { vecchia, nuova in
            // vibrazioni alla Stark: risposta in arrivo e risposta finita
            // 26 ott sera (il signore: «troppi bip, si perde la naturalezza»): niente vibrazione quando comincia e finisce di parlare
            if nuova == .attesa { iconaAttiva = nil }
        }
    }

    /// 12.0 (10): la sezione aperta sul polso, per la regia (nil: la schermata principale).
    private func aggiornaRegia() {
        if let inApertura { RegiaPolso.condivisa.davanti = inApertura; return }   // 15.0 (19): si sta aprendo, è già lei davanti
        if mostraVitals || mostraVitalsA || mostraVitalsB || mostraVitalsC || mostraVitalsE || mostraVitalsF || mostraVitalsG { RegiaPolso.condivisa.davanti = "Vitals" }
        else if mostraSentinella { RegiaPolso.condivisa.davanti = "Sentinella" }
        else if let scheda { RegiaPolso.condivisa.davanti = RegiaPolso.nome(scheda) }
        else if let polso { RegiaPolso.condivisa.davanti = RegiaPolso.nome(polso) }
        else { RegiaPolso.condivisa.davanti = nil }
    }

    /// Apre una sezione dal tocco o dalla voce; se ce n'è una aperta, prima torna indietro.
    private func apri(_ r: Reparto) {
        // 15.0 (19): una sezione che vive solo sull'iPhone non chiude quella aperta al polso (prima la chiudeva e poi non apriva niente)
        guard let via = strada(r) else {
            jarvis.stato = "\(JarvisOrologio.nomeIPhone(r)): questa sezione vive sull'iPhone, Sir."   // 13.1: «LiDAR», «EDITH», «Trainer»
            return
        }
        apertura += 1
        let mia = apertura
        inApertura = via.nome
        mostraVitals = false
        mostraSentinella = false
        scheda = nil
        polso = nil
        aggiornaRegia()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            guard apertura == mia else { return }                    // nel frattempo un'altra apertura o un «chiudi»
            inApertura = nil
            strada(r)?.mostra()
            aggiornaRegia()
        }
    }

    /// Cosa apre ogni sezione del polso e il suo nome per la regia (nil: non è una schermata, come Confidente o Pulisci);
    /// nil del tutto: la sezione vive sull'iPhone.
    private func strada(_ r: Reparto) -> (nome: String?, mostra: () -> Void)? {
        switch r {
        case .vitals: return ("Vitals", { switch ProvaPolso.variante { case 8: scheda = .vitals; case 9, 17, 18, 19: mostraVitalsA = true; case 10: mostraVitalsB = true; case 15: mostraVitalsE = true; case 16: mostraVitalsC = true; case 20: mostraVitalsF = true; case 21: mostraVitalsG = true; default: mostraVitals = true } })
        case .sentinella: return ("Sentinella", { mostraSentinella = true })
        case .confidente: return (nil, { jarvis.chiedi("Modalità confidente. Ho bisogno di parlarti di una cosa.") })
        case .interprete: return (nil, { jarvis.chiedi("Fammi da interprete: ti dirò una frase e la lingua, tu traducila e dimmela ad alta voce.") })
        case .diario, .sonno, .cuore, .briefing, .meteo, .email, .spesa, .shazam, .serata, .ricordi, .github, .supabase, .archivio, .bea,
             .musica,                                    // build 23: MUSICA, la musica dell'iPhone comandata dal polso
             .sistemi, .impostazioni, .costi,             // build 30: SISTEMI, IMPOSTAZIONI e COSTI anche al polso
             .app,                                        // 15.0 (12): APP, si crea a voce dal polso
             .obiettivi:                                  // 15.0 (35): OBIETTIVI, le buone nuove al polso
            return (RegiaPolso.nome(r), { scheda = r })
        case .pulisci: return (nil, { svuotaChat() })                        // «Jarvis, pulisci»: come il cestino
        case .satellite: return ("Satellite", { polso = .satellite(nil) })   // build 23: SATELLITE, i luoghi con la distanza
        default: return nil
        }
    }

    /// Apre una schermata nuova della build 22; se ce n'è una aperta, prima torna indietro.
    private func apriPolso(_ s: SchermataPolso) {
        apertura += 1                                                // 15.0 (19): come apri
        let mia = apertura
        inApertura = RegiaPolso.nome(s)
        mostraVitals = false
        mostraSentinella = false
        scheda = nil
        polso = nil
        aggiornaRegia()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            guard apertura == mia else { return }
            inApertura = nil
            polso = s
            aggiornaRegia()
        }
    }

    @ViewBuilder private func paginaPolso(_ s: SchermataPolso) -> some View {
        switch s {
        case .protocolli(let p): VistaProtocolliOrologio(avvia: p)
        case .traccia: VistaTracciaOrologio()
        case .radar: VistaRadarOrologio()
        case .priorita: VistaPrioritaOrologio()
        case .organismo: VistaOrganismoOrologio()
        case .satellite(let a): VistaSatelliteOrologio(azione: a)
        case .social(let k): VistaSocialOrologio(scheda: k)
        case .travel(let n, let k): VistaTravelOrologio(detto: n, iniziale: k)
        }
    }

    @ViewBuilder private func paginaScheda(_ r: Reparto) -> some View {
        switch r {
        case .diario: VistaDiarioOrologio()
        case .sonno: VistaSonnoOrologio()
        case .cuore: VistaCuore().aperturaOrologio("Cuore")
        case .briefing: VistaBriefingOrologio()
        case .meteo: VistaMeteoOrologio()
        case .email: VistaPostaOrologio()
        case .spesa: VistaSpesaOrologio().aperturaOrologio("Spesa")      // 3 nov: elenco vero, si apre come Ricordi e Bea
        case .shazam: VistaShazamOrologio()
        case .serata: VistaSerataOrologio()
        case .ricordi: VistaRicordiOrologio().aperturaOrologio("Ricordi")
        case .github: VistaGitHubOrologio()
        case .supabase: VistaSupabaseOrologio()
        case .archivio: VistaArchivioOrologio()
        case .bea: VistaBeaOrologio().aperturaOrologio("Bea")
        case .musica: VistaMusicaOrologio()
        case .sistemi: VistaSistemiOrologio()
        case .impostazioni: VistaImpostazioniOrologio()
        case .costi: VistaCostiOrologio()
        case .app: VistaAppOrologio()
        case .obiettivi: VistaObiettiviOrologio()
        case .vitals: VistaVitalsOrologio()           // banco, variante 8
        default: EmptyView()
        }
    }

    private func vibra(_ tipo: WKHapticType) {
        guard vibrazioni else { return }
        WKInterfaceDevice.current().play(tipo)
    }

    /// Sequenza di avvio: vibrazione, reattore che sboccia, icone in fila, «SISTEMI IN LINEA».
    /// Pulisci: domanda e risposta si ritirano verso sinistra, poi la conversazione si cancella (come il cestino dell'iPhone).
    private func svuotaChat() {
        guard !jarvis.risposta.isEmpty || !jarvis.domanda.isEmpty else {
            if !jarvis.storia.isEmpty { SuoniOrologio.chatSvuota(); vibra(.click) }
            jarvis.cancellaConversazione(); return
        }
        jarvis.ferma()
        SuoniOrologio.chatSvuota()
        vibra(.click)
        chatDa = nil
        svuotaDa = Date()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.38))                 // come sull'iPhone: righe che si ritirano, barra da 100 a 0, poi pulito
            jarvis.cancellaConversazione()
            svuotaDa = nil
        }
    }

    private func accendi() {
        guard !acceso else { return }
        SuoniOrologio.apriAvvio()                                      // 13 nov: da qui un tocco (reattore, complicazione) fa sfumare la voce
        // 5 nov sera (il signore: «all'avvio, con la musica e le icone, si sentono diversi beep simili a quelli del microfono: vanno
        // tolti»): sul polso ogni vibrazione ha anche il suo suono; .start (il bip del microfono), .directionUp e .success suonavano
        // sopra la musica. All'avvio resta solo il tocco leggero (.click), sui colpi di sempre, senza bip.
        vibra(.click)
        Task { @MainActor in
            let v = AvvioOrologio.velocita
            SuoniOrologio.preparaAvvio()
            barraInFondo = true                                        // la barra parte dall'ultima icona
            try? await Task.sleep(for: .seconds(AvvioOrologio.attesaApertura))   // finita l'animazione d'apertura del Watch
            withAnimation(.spring(duration: 0.36 / v, bounce: 0.35)) { acceso = true }   // il reattore è pieno prima della prima icona
            try? await Task.sleep(for: .seconds(0.4 / v))
            // al polso le icone si accendono al contrario: da Bea a Supabase, la barra scorre all'indietro con loro
            // e la sequenza finisce sulle prime icone, cioè dove la barra resta a riposo
            let elenco = AvvioOrologio.ordine(scorciatoie.count).map { scorciatoie[$0] }
            // la partitura (150 ms, 110 tra i gruppi, l'ultimo gruppo 120, tutto ÷ velocità): è quella con cui è montata «avvioorologio»
            var colpi: [Double] = []; var t = 0.0
            for k in 0..<elenco.count {
                if k > 0 && elenco[k - 1].gruppo != elenco[k].gruppo { t += 0.110 }
                colpi.append(t / v)
                t += elenco[k].gruppo == elenco.last?.gruppo ? 0.120 : 0.150
            }
            // la partitura vera (quella della traccia): le ultime 9 icone sui colpi dello scarico della musica
            if AvvioOrologio.colpi.count == elenco.count { colpi = AvvioOrologio.colpi.map { $0 / v } }
            // la prima icona deve partire PRIMA della musica (la sua molla arriva sul primo colpo): la musica parte dopo l'anticipo
            let pre = AvvioOrologio.anticipo(0, elenco.count)
            SuoniOrologio.avvio(fra: pre)                                  // programmata al campione: niente ritardi del Task
            // un solo orologio: niente pause in fila che sommano i ritardi; il suono arriva all'altoparlante un attimo dopo
            // 13.7 (il signore: «il timing delle icone perfetto, clic per clic»): + 19 ms, l'attacco del clic dentro la traccia
            // (misurato: il suono del clic parte 17–21 ms dopo il colpo della partitura), come il mockup
            let zero = Date().addingTimeInterval(pre + AVAudioSession.sharedInstance().outputLatency + 0.019)
            iconeAvvio = zip(elenco, colpi).map { (nome: nomeAvvio($0.frase), quando: $1) }
            zeroAvvio = zero
            Task { @MainActor in                                       // la testa finita: a voce finita compare lo stato
                try? await Task.sleep(for: .seconds(max(0, zero.timeIntervalSinceNow + VoceAvvioPolso.fine + 0.2)))
                withAnimation(.easeOut(duration: 0.35)) { testaFinita = true }
            }
            var prima = -10.0, kv = 0
            for k in 0..<elenco.count {
                // ogni icona parte prima del suo colpo di quanto la sua molla ci mette ad «arrivare»: l'arrivo cade sul beep
                let quando = max(prima, colpi[k] - AvvioOrologio.anticipo(k, elenco.count))
                prima = quando
                // i tocchi sul polso restano sul colpo: quelli già scaduti partono adesso
                // l'aptica come sull'iPhone: un tocco solo quando si chiude un gruppo (marcato), l'ultimo pieno; sul colpo, non in anticipo
                while kv < elenco.count && colpi[kv] <= quando {
                    let fineGruppo = kv == elenco.count - 1 || elenco[kv + 1].gruppo != elenco[kv].gruppo
                    if fineGruppo {
                        let tocco: WKHapticType = .click
                        let fra = colpi[kv] - Date().timeIntervalSince(zero)
                        if fra > 0.005 { Task { @MainActor in try? await Task.sleep(for: .seconds(fra)); vibra(tocco) } } else { vibra(tocco) }
                    }
                    kv += 1
                }
                if k >= AvvioOrologio.colpiTraccia {                      // MARK X: l'icona in più ha il suo clic, sul suo colpo
                    let fra = colpi[k] - Date().timeIntervalSince(zero)
                    Task { @MainActor in if fra > 0.005 { try? await Task.sleep(for: .seconds(fra)) }; SuoniOrologio.tick() }
                }
                let manca = quando - Date().timeIntervalSince(zero)
                if manca > 0 { try? await Task.sleep(for: .seconds(manca)) }
                accese = k + 1                                         // la molla la dà ogni icona (svelta nella coda)
                // la barra segue: porta sul bordo sinistro la PROSSIMA icona, così compare già dentro lo schermo
                // e la fila appena accesa resta visibile alla sua destra
                let ordine = AvvioOrologio.ordine(scorciatoie.count)
                let prossima = k + 1 < colpi.count ? max(quando, colpi[k + 1] - AvvioOrologio.anticipo(k + 1, elenco.count)) : quando + 0.15 / v
                passoBarra = max(0.06, prossima - quando)               // arriva in posizione prima che la prossima parta
                scorriA = ordine[min(k + 1, ordine.count - 1)]
            }
            while kv < elenco.count {                                  // i tocchi rimasti (la raffica finale è partita in anticipo)
                if kv == elenco.count - 1 || elenco[kv + 1].gruppo != elenco[kv].gruppo {
                    let tocco: WKHapticType = .click
                    let fra = colpi[kv] - Date().timeIntervalSince(zero)
                    if fra > 0.005 { Task { @MainActor in try? await Task.sleep(for: .seconds(fra)); vibra(tocco) } } else { vibra(tocco) }
                }
                kv += 1
            }
            let resta = (colpi.last ?? 0) + 0.370 / v - Date().timeIntervalSince(zero)   // la coda della musica
            if resta > 0 { try? await Task.sleep(for: .seconds(resta)) }
            vibra(.click)
            if !jarvis.risposta.isEmpty || !jarvis.domanda.isEmpty {     // c'è la conversazione di prima: si ricarica decodificandosi
                try? await Task.sleep(for: .seconds(0.9 / v))         // un respiro, come sull'iPhone
                SuoniOrologio.chatCarica()
                chatDa = Date()
                Task { @MainActor in try? await Task.sleep(for: .seconds(1.3 / v)); chatDa = nil }
            }
            // icone (e chat) caricate: JARVIS si mette in ascolto da solo; il suono della chat prima finisce
            let ricarica = chatDa != nil
            Task { @MainActor in
                try? await Task.sleep(for: .seconds((ricarica ? 1.4 : 0.4) / v))   // la coda della musica (o il suono della chat) finisce prima
                if jarvis.toccoDuranteAvvio { SuoniOrologio.sfumaAvvio() }  // il tocco sul reattore durante le icone vale adesso (la complicazione no: voce intera)
                // 15.0 (16) (debug dell'avvio): aperta toccando una notifica, come sull'iPhone la voce dell'avvio sfuma a icone finite e
                // JARVIS dice subito la notifica (prima si aspettava tutta la voce dell'avvio)
                if JarvisOrologio.notificaDaDire != nil { SuoniOrologio.sfumaAvvio() }
                await SuoniOrologio.attendiFineAvvio()                  // 12.0 (14): la voce di JARVIS II finisce (o sfuma) prima del microfono
                jarvis.ascoltaDopoAvvio()
            }
        }
    }

    /// Conto alla rovescia dell'allarme cuore: un tocco su ANNULLA e non parte nulla.
    private var allarme: some View {
        ZStack {
            Color.red.opacity(0.92).ignoresSafeArea()
            VStack(spacing: 6) {
                Text("❤︎ \(Int(cuore.bpmAllarme)) bpm")
                    .font(.title3.bold())
                Text("Chiamo il contatto di emergenza tra")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                Text("\(cuore.conto ?? 0)")
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                Button("ANNULLA") { cuore.annulla() }
                    .font(.headline)
                    .tint(.white)
            }
            .foregroundStyle(.white)
            .padding()
        }
    }

    /// Il riquadro del reattore: 142 punti (il mockup), meno se lo schermo non ci sta. Sotto restano testa (20), barra e stato
    /// (34 − 30 + 10), gli spazi (12) e 10 punti dal bordo: 56 in tutto. 13.8 (3) (il signore, 09:34: «hai ridotto veramente tanto la
    /// misura del reattore, è piccolissimo»): SINTESI non si stringe più, resta grande; si accorcia solo il riquadro (al massimo di
    /// 24 punti), cioè la barra sale un poco sopra la sfera. Prima la misura dello schermo toglieva l'ora due volte e il reattore
    /// scendeva al 70 %.
    private var latoReattore: CGFloat {
        let schermo = WKInterfaceDevice.current().screenBounds.height
        guard testaY > 0, schermo > 0 else { return 142 }
        return min(142, max(118, schermo - testaY - 56))
    }

    private var principale: some View {
        ScrollView {
            VStack(spacing: 8) {
                // 13.7 (il signore, 21 nov 21:47: «questo è il layout da seguire»; mockup «JARVIS Approvato»): in alto J.A.R.V.I.S. e
                // MARK XIV con sotto la riga dei sistemi; SINTESI grande; le icone un po' sopra il reattore; sotto le icone lo stato
                // del microfono in ciano (dal 13.8 solo la parola, senza la frase sotto)
                VStack(spacing: 4) {
                    TestaPolso(zero: zeroAvvio, icone: iconeAvvio, finita: testaFinita)
                        // la prima misura, a schermata ferma (scorrendo la testa si sposta, ma il riquadro non deve cambiare)
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { y in if testaY == 0, y > 0 { testaY = y } }
                    Button { jarvis.toccaReattore() } label: { reattore }   // 26 ott sera: niente click in più, la vibrazione d'inizio ascolto basta
                        .modifier(DoppioTocco())                                // 12.0 (12) · C2: il doppio tocco delle dita fa come il tocco
                        .buttonStyle(StileStarkOrologio())
                        // 13.7 (come l'iPhone): la pressione lunga spegne il microfono (SPENTO); il dito che si alza dopo non è un tocco
                        .simultaneousGesture(LongPressGesture(minimumDuration: 0.6).onEnded { _ in
                            if jarvis.spegniMicrofono() { vibra(.click); SuoniOrologio.spento() }   // il tocco leggero (gli altri hanno il bip), poi «spento»
                        })
                        .scaleEffect(acceso ? 1 : 0.6)
                        .opacity(acceso ? 1 : 0)
                        .modifier(VeloPolso(ruota: ruota))
                        .overlay {
                            // MARK XI: l'ologramma dell'icona al centro della barra, al posto del reattore; toccato, apre la sezione
                            OlogrammaPolso(ruota: ruota, nomi: scorciatoie.map { nomeScorciatoia($0.frase) }, gruppi: scorciatoie.map(\.gruppo),
                                           icona: { k, lato in iconaOlogramma(scorciatoie[k].icona, lato: lato) },
                                           apri: { k in ruota.spegni(); toccaScorciatoia(k) })
                        }

                    barraRapida
                        .padding(.horizontal, -4)                            // 13.9 (2): la barra da bordo a bordo, la prima icona a 2 punti (come il mockup)
                        .padding(.top, -30)                                  // le icone un po' sopra SINTESI
                        .zIndex(1)

                    Text(jarvis.etichettaFase)
                        .font(.system(size: 7.5, weight: .bold, design: .monospaced)).tracking(1.6)
                        .foregroundStyle(TintaOrologio.ciano)
                        .lineLimit(1)
                        .frame(height: 9)
                        .padding(.top, 1)
                        .opacity(testaFinita ? 1 : 0)                        // all'avvio compare a voce finita
                        .animation(.easeOut(duration: 0.35), value: testaFinita)

                    // 13.8 (il signore, 22 nov 07:38: «vanno tolte le descrizioni sotto lo stato del reattore, lascia solo
                    // riservato, spento…»): sotto il reattore solo la parola dello stato, niente frasi di aiuto
                }

                // In alternativa si scrive (tastiera o scarabocchio).
                TextField("Scriva, Sir", text: $dettato)
                    .multilineTextAlignment(.center)
                    .onSubmit {
                        let testo = dettato
                        dettato = ""
                        jarvis.chiedi(testo)
                    }

                if let stato = jarvis.stato {
                    Text(stato)
                        .font(.footnote)
                        .foregroundStyle(ciano)
                        .multilineTextAlignment(.center)
                }

                if !jarvis.domanda.isEmpty {
                    TestoChatOrologio(testo: jarvis.domanda, stampaDa: chatDa, svuotaDa: svuotaDa, ordine: 0)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if !jarvis.risposta.isEmpty {
                    TestoChatOrologio(testo: jarvis.risposta, stampaDa: chatDa, svuotaDa: svuotaDa, ordine: 1)
                        .font(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if let s = svuotaDa { BarraSvuotaOrologio(inizio: s, colore: ciano) }   // la barra della pulizia, come sull'iPhone

                if !jarvis.immagini.isEmpty {
                    RigaCorona(quanti: jarvis.immagini.count) {     // MARK XI: col dito e, toccata, con la corona
                        HStack(spacing: 4) {
                            ForEach(Array(jarvis.immagini.enumerated()), id: \.element.id) { k, foto in
                                NavigationLink {
                                    VistaFoto(foto: jarvis.immagini, iniziale: k)
                                } label: {
                                    MiniaturaOrologio(foto: foto, grande: false)
                                        .frame(width: 56, height: 56)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                }
                                .buttonStyle(.plain)
                                .id(k)
                            }
                        }
                    }
                }

                if jarvis.fase != .attesa {
                    Button("Stop", role: .destructive) { jarvis.ferma() }
                } else if !jarvis.risposta.isEmpty {
                    Button("Ripeti") { jarvis.ripeti() }
                }
            }
            .padding(.horizontal, 4)
            .opacity(perLaFoto ? 0 : 1)
        }
        .background { sfondo }
    }

    private var caldo: Bool { jarvis.fase == .elaboro || jarvis.fase == .parlo }

    /// 13.7 · SINTESI grande (21 nov 21:23): il riquadro è largo quanto lo schermo e alto 142 punti, il disegno (208 punti) ne esce
    /// un poco e sfuma; lo stato non è più dentro il reattore ma sotto le icone.
    private var reattore: some View {
        ReattorePolso(ruota: ruota, fase: jarvis.fase)
            .frame(width: 208, height: 208)
            // 13.9 (2) (il signore, 23 nov 09:41, video: «le icone nel caricamento ancora non ci siamo con la posizione: l'ultima è
            // tagliata»): con il solo maxWidth il riquadro restava largo quanto il disegno (208, più dello schermo da 184) e allargava
            // tutta la schermata, centrata: tutto andava 12 punti a sinistra (Supabase tagliata dal bordo, la testa a 6 punti invece
            // di 17). Con minWidth 0 il riquadro è largo quanto lo schermo e il disegno ne esce ai lati e sfuma, come il mockup
            .frame(minWidth: 0, maxWidth: .infinity)
            .frame(height: latoReattore)
            .contentShape(Circle())
    }

    /// Sfondo: un bagliore azzurro o arancione secondo la fase.
    private var sfondo: some View {
        ZStack {
            RadialGradient(colors: [ReattoreOrologio.colore(caldo ? 1 : 0, 0.28, schiarisci: 0), .black],
                           center: UnitPoint(x: 0.5, y: 0.3), startRadius: 0, endRadius: 160)
            // MARK XVI: la griglia FINE dell'iPhone in scala col polso (quadri da 23,56 divisi in quattro). Disegnata una volta, si sposta
            // soltanto (prima si ridisegnava 60 volte al secondo: meno batteria)
            GrigliaFinePolso(caldo: caldo)
                .mask(RadialGradient(colors: [.black, .clear], center: UnitPoint(x: 0.5, y: 0.35), startRadius: 20, endRadius: 150))
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.8), value: caldo)
    }

    /// Scorciatoie: un tocco e JARVIS fa la domanda. Per aggiungerne una basta una riga.
    /// Build 30 (deciso dal signore, 25 ott): in testa, cioè quelle che restano sullo schermo dopo l'avvio, SYSTEMS:
    /// Supabase · GitHub · Archivio · Cestino · Musica · Impostazioni · Sistemi. Poi per tipo come sull'iPhone:
    /// OPERATIONS · BIOMETRICS · PERCEPTION · ENGINEERING · INTELLIGENCE, separati da una linea sottile.
    /// 8 nov (il signore): i nomi in inglese; 05:2x «Polso: SISTEMI → SYSTEMS» anche il gruppo in testa.
    /// Occhi, Cucina e Allenatore restano solo sull'iPhone (servono la fotocamera); la Foto e il Browser pure.
    /// frase "#vitals" apre la pagina Vitals, "#sentinella" la Sentinella; frase nil pulisce la conversazione.
    private var scorciatoie: [(gruppo: String, icona: String, frase: String?)] {
        [
            ("SYSTEMS", "logo:supabase-logo", "#supabase"),      // i loghi veri, come sull'iPhone
            ("SYSTEMS", "logo:github-logo", "#github"),
            ("SYSTEMS", "archivio", "#archivio"),                // la cartella con la nuvola
            ("SYSTEMS", "trash", nil),                           // pulisce la conversazione
            ("SYSTEMS", "bacchetta", "#app"),                    // 15.0 (12): APP, la bacchetta dell'iPhone, prima di SOCIAL come nel mockup
            ("SYSTEMS", "obiettivi", "#obiettivi"),              // 15.0 (35): OBIETTIVI, il mirino dell'iPhone, fra Workshop e Social come lì
            ("SYSTEMS", "logo:GlifoInstagram", "@social"),       // MARK X: SOCIAL, il glifo Instagram dell'iPhone, prima di MUSICA come lì
            ("SYSTEMS", "vinile", "#musica"),                    // MUSICA: il vinile olografico dell'iPhone
            ("SYSTEMS", "gearshape", "#impostazioni"),
            ("SYSTEMS", "server.rack", "#sistemi"),              // la pagina SISTEMI, come il menu dell'iPhone

            ("OPERATIONS", "sun.horizon", "#briefing"),
            ("OPERATIONS", "cloud.sun", "#meteo"),
            ("OPERATIONS", "envelope", "#email"),
            ("OPERATIONS", "cart", "#spesa"),

            ("BIOMETRICS", "book.closed", "#diario"),
            ("BIOMETRICS", "person.2.wave.2", "Modalità confidente. Ho bisogno di parlarti di una cosa."),
            ("BIOMETRICS", "waveform.path.ecg", "#vitals"),
            ("BIOMETRICS", "bed.double", "#sonno"),
            ("BIOMETRICS", "heart", "#cuore"),

            ("PERCEPTION", "shazam.logo", "#shazam"),

            ("ENGINEERING", "brain.head.profile", "#ricordi"),
            ("ENGINEERING", "globe.europe.africa", "Fammi da interprete: ti dirò una frase e la lingua, tu traducila e dimmela ad alta voce."),
            ("ENGINEERING", "music.note.list", "#serata"),

            ("INTELLIGENCE", "dot.radiowaves.left.and.right", "#sentinella"),   // la Sentinella: allarmi e «Guarda ora»
            ("INTELLIGENCE", "satellite", "#satellite"),                         // build 23: SATELLITE prima di Bea, come sull'iPhone
            ("INTELLIGENCE", "link", "#bea"),                                    // 20 ott: Bea passa in INTELLIGENCE, come sull'iPhone
        ]
    }

    /// L'icona nell'ologramma: i simboli a 34 punti, i disegni e i loghi (fatti per 15) ingranditi alla stessa misura.
    /// L'icona dell'ologramma grande `lato` punti (le proporzioni di prima, fatte per 64: 34 punti, i loghi × 2,4).
    @ViewBuilder private func iconaOlogramma(_ icona: String, lato: Double = 64) -> some View {
        if icona.hasPrefix("logo:") || ["archivio", "satellite", "vinile", "bacchetta", "obiettivi"].contains(icona) {
            iconaScorciatoia(icona).scaleEffect(2.4 * lato / 64)
        } else {
            iconaScorciatoia(icona).font(.system(size: 34 * lato / 64))
        }
    }

    /// Il tocco su una scorciatoia: dalla barra o dall'ologramma (MARK XI), lo stesso.
    private func toccaScorciatoia(_ k: Int) {
        guard scorciatoie.indices.contains(k) else { return }
        let s = scorciatoie[k]
        SuoniOrologio.sfumaAvvio()                                      // 13 nov: toccata durante la voce dell'avvio, la voce sfuma
        vibra(.click); SuoniOrologio.tick()
        if s.frase == "@social" { apriPolso(.social(nil)) }
        else if let f = s.frase, f.hasPrefix("#"), let r = Reparto(rawValue: String(f.dropFirst())) { apri(r) }
        else if let frase = s.frase { iconaAttiva = k; jarvis.chiedi(frase) }
        else { chiediPulizia = true }
    }

    /// MARK XI: i centri delle icone nella barra (34 punti ciascuna, 6 fra due, la linea di 1 punto fra i gruppi, 2 all'inizio).
    private func misuraBarra(larghezza: CGFloat) {
        let elenco = scorciatoie
        var x: CGFloat = 2, centri: [CGFloat] = []
        for (k, s) in elenco.enumerated() {
            if k > 0 && elenco[k - 1].gruppo != s.gruppo { x += 1 + 6 }
            centri.append(x + 17)
            x += 34 + 6
        }
        ruota.centri = centri
        ruota.larghezza = larghezza
        ruota.larghezzaTotale = x - 6 + 2
    }

    /// Il nome di una scorciatoia per VoiceOver (a schermo c'è solo l'icona): lo stesso della sezione che apre.
    private func nomeScorciatoia(_ frase: String?) -> String {
        guard let frase else { return "Pulisci" }
        if frase == "@social" { return "Social" }
        if frase.hasPrefix("Modalità confidente") { return "Confidente" }
        if frase.hasPrefix("Fammi da interprete") { return "Interprete" }
        let nome = String(frase.dropFirst())
        switch nome {
        case "github": return "GitHub"
        case "supabase": return "Supabase"
        default: return nome.prefix(1).uppercased() + nome.dropFirst()
        }
    }

    /// Il nome di una sezione nella scritta dell'avvio, lo stesso della sua testata: il Workshop qui sopra è ancora «App», il cestino è l'azione.
    private func nomeAvvio(_ frase: String?) -> String {
        guard let frase else { return "CESTINO" }
        return frase == "#app" ? "WORKSHOP" : nomeScorciatoia(frase).uppercased()
    }

    /// L'icona di una scorciatoia: un simbolo di sistema, un logo dagli Assets («logo:nome») o la cartella dell'Archivio.
    @ViewBuilder private func iconaScorciatoia(_ icona: String) -> some View {
        if icona.hasPrefix("logo:") {
            Image(String(icona.dropFirst(5))).resizable().renderingMode(.template).scaledToFit().frame(width: 15, height: 15)
        } else if icona == "archivio" {
            IconaArchivioOrologio().scaleEffect(0.75)
        } else if icona == "satellite" {
            IconaSatellite(lato: 15)                                    // build 23: disegnata come nel mockup
        } else if icona == "vinile" {
            IconaVinileOrologio().frame(width: 16, height: 16)          // build 30: lo stesso disegno della MUSICA dell'iPhone
        } else if icona == "bacchetta" {
            IconaBacchetta().frame(width: 15, height: 15)               // 15.0 (12): lo stesso disegno della APP dell'iPhone
        } else if icona == "obiettivi" {
            IconaObiettivi().frame(width: 15, height: 15)               // 15.0 (35): lo stesso mirino di OBIETTIVI dell'iPhone
        } else {
            Image(systemName: icona)
        }
    }

    private var barraRapida: some View {
        let n = scorciatoie.count
        let posto: (Int) -> Int = { n - 1 - $0 }                  // il posto di un'icona nell'ordine d'accensione (al contrario)
        return GeometryReader { g in
            HStack(spacing: 6) {
                ForEach(Array(scorciatoie.enumerated()), id: \.offset) { k, s in
                    let inCorso = iconaAttiva == k && jarvis.fase != .attesa
                    if k > 0 && scorciatoie[k - 1].gruppo != s.gruppo {
                        Rectangle()
                            .fill(LinearGradient(colors: [.clear, ReattoreOrologio.colore(caldo ? 1 : 0, 0.6, schiarisci: 0), .clear], startPoint: .top, endPoint: .bottom))
                            .frame(width: 1, height: 26)
                            .opacity(posto(k) < accese ? 1 : 0)
                            .animation(.easeOut(duration: 0.3), value: accese)
                    }
                    Button {
                        ruota.spegni()
                        toccaScorciatoia(k)
                    } label: {
                        iconaScorciatoia(s.icona)
                            .font(.system(size: 14))
                            .symbolEffect(.pulse, options: .repeating, isActive: inCorso)
                            .frame(width: 34, height: 34)
                            // 13.7 (il signore: «le icone un po' meno trasparenti, che giocano con la trasparenza» sopra SINTESI): fondo
                            // scuro velato col colore sopra, chiaro in alto; il reattore si intravede dietro
                            .background {
                                ZStack {
                                    Color(red: 3 / 255, green: 12 / 255, blue: 16 / 255).opacity(0.58)
                                    RadialGradient(colors: [ReattoreOrologio.colore(caldo ? 1 : 0, inCorso ? 0.3 : 0.2, schiarisci: 0),
                                                            ReattoreOrologio.colore(caldo ? 1 : 0, inCorso ? 0.3 : 0.07, schiarisci: 0)],
                                                   center: UnitPoint(x: 0.5, y: 0.38), startRadius: 0, endRadius: 19)
                                }
                            }
                            .overlay(Circle().stroke(ReattoreOrologio.colore(caldo ? 1 : 0, inCorso ? 1 : 0.5, schiarisci: 0), lineWidth: inCorso ? 1.4 : 0.8))
                            .overlay(AnelloRotanteOrologio(attivo: inCorso, colore: ReattoreOrologio.colore(caldo ? 1 : 0, 1, schiarisci: 0.3)))
                            .clipShape(Circle())
                            .shadow(color: ReattoreOrologio.colore(caldo ? 1 : 0, inCorso ? 0.7 : 0, schiarisci: 0), radius: 6)
                            .foregroundStyle(ReattoreOrologio.colore(caldo ? 1 : 0, 1, schiarisci: 0.2))
                    }
                    .buttonStyle(StileStarkOrologio())
                    .modifier(IconaSegueRuota(ruota: ruota, indice: k))     // MARK XI: lente al centro e anello con l'ologramma
                    .accessibilityLabel(nomeScorciatoia(s.frase))          // 3 nov: VoiceOver dice il nome della sezione
                    .opacity(posto(k) < accese ? 1 : 0)
                    .scaleEffect(posto(k) < accese ? 1 : 2.4)               // come sull'iPhone: grande e trasparente, poi si restringe e si accende
                    .brightness(posto(k) == accese - 1 && accese < n ? 0.35 : 0)   // lampo solo mentre si accende
                    .animation(.spring(duration: AvvioOrologio.molla(posto(k), n), bounce: 0.25), value: accese)
                    .id(k)
                }
            }
            .padding(.horizontal, 2)
            .fixedSize()
            .modifier(BarraSegueRuota(ruota: ruota))
            .frame(width: g.size.width, alignment: .leading)
            .onAppear { misuraBarra(larghezza: g.size.width) }
            .onChange(of: g.size.width) { _, w in misuraBarra(larghezza: w) }
        }
        .frame(height: 34)
        // la barra taglia ai lati; sopra e sotto lascia uscire 15 punti, anche durante l'avvio (come il mockup, clip-path −12 sulla barra
        // da 40). 13.8 (2) (il signore, 22 nov 08:44: «le icone caricano così e non è bello»): all'avvio le icone nascono grandi (×2,4)
        // e si restringono, e la maschera esatta di 34 punti le tagliava piatte sopra e sotto
        .mask { Rectangle().padding(.vertical, -15) }
        .contentShape(Rectangle())
        // MARK XI: il dito sposta la barra (sotto i 5 punti è un tocco sull'icona), con l'ologramma (5 nov: la corona non più)
        .highPriorityGesture(
            DragGesture(minimumDistance: 5)
                .onChanged { v in if accese >= n { ruota.trascina(v.location.x) } }
                .onEnded { _ in ruota.lascia() }
        )
        .onChange(of: barraInFondo) { _, si in if si { ruota.inFondo() } }
        .onChange(of: scorriA) { _, k in if let k { ruota.scorriA(k, durata: passoBarra) } }
        // 5 nov (il signore: «mentre le scorro JARVIS si illumina di arancio e cerca di ascoltare»): con la ruota viva il
        // microfono d'attesa è spento; si riapre fatta la scelta (o spenta la ruota dopo 5 s)
        .onReceive(ruota.$vivo.removeDuplicates()) { vivo in jarvis.iconeInMoto = vivo }
        // 13.7: toccato il reattore durante l'avvio (la voce sfuma e JARVIS ascolta) la testa si completa subito, e lo stato si vede
        .onChange(of: jarvis.fase) { _, f in if f != .attesa, zeroAvvio != nil, !testaFinita { withAnimation(.easeOut(duration: 0.35)) { testaFinita = true } } }
        .disabled(jarvis.fase == .elaboro)
    }

}

/// Tasti alla Stark anche sul polso: si schiacciano, si illuminano e tornano su con una molla.
struct StileStarkOrologio: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.85 : 1)
            .brightness(configuration.isPressed ? 0.3 : 0)
            .animation(.spring(duration: 0.25, bounce: 0.5), value: configuration.isPressed)
    }
}

/// Un arco di luce che gira intorno all'icona in lavorazione.
struct AnelloRotanteOrologio: View {
    let attivo: Bool
    let colore: Color
    var body: some View {
        if attivo {
            TimelineView(.animation(minimumInterval: nil)) { ctx in               // 4 nov: al massimo dell'orologio, 60 Hz (prima 30)
                let giro = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) / 1.2 * 360
                Circle()
                    .trim(from: 0, to: 0.28)
                    .stroke(colore, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(giro))
                    .padding(1)
            }
            .allowsHitTesting(false)
        }
    }
}

/// La conversazione sull'orologio, con il tasto per cancellarla.
struct VistaCronologia: View {
    @EnvironmentObject var jarvis: JarvisOrologio
    @Environment(\.dismiss) private var chiudi

    var body: some View {
        List {
            if jarvis.storia.isEmpty {
                Text("Nessuna conversazione, Sir.")
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(jarvis.storia.enumerated()), id: \.offset) { _, m in
                VStack(alignment: .leading, spacing: 2) {
                    Text(m["role"] == "user" ? "Lei" : "JARVIS")
                        .font(.caption2)
                        .foregroundStyle(m["role"] == "user" ? Color.secondary : Color(red: 0.282, green: 0.886, blue: 0.91))
                    Text(m["content"] ?? "")
                        .font(.footnote)
                }
            }
            if !jarvis.storia.isEmpty {
                Button("Cancella conversazione", role: .destructive) {
                    jarvis.svuotaRichiesto = true            // la conferma e la cancellazione le fa la schermata principale
                    chiudi()
                }
            }
        }
        .navigationTitle("Cronologia")
    }
}

/// Banco: le strade delle varianti 4 (tasti e strada fuori dalla lista) e 7 (il collegamento col solo nome).
private struct StradeProva: ViewModifier {
    @Binding var organismo: Bool
    @Binding var cuore: Bool
    func body(content: Content) -> some View {
        if ProvaPolso.tasti {
            content
                .navigationDestination(isPresented: $organismo) { VistaOrganismoOrologio() }
                .navigationDestination(isPresented: $cuore) { VistaCuore() }
        } else if ProvaPolso.nomi {
            content.navigationDestination(for: String.self) { s in if s == "cuore" { VistaCuore() } else { VistaOrganismoOrologio() } }
        } else { content }
    }
}

/// Banco: la variante 6 è senza il caricamento sopra.
private struct AperturaProva: ViewModifier {
    func body(content: Content) -> some View {
        if ProvaPolso.variante == 6 { content } else { content.aperturaOrologio("Vitals") }
    }
}

/// Vitals sull'orologio: tutto quello che c'è sull'iPhone, in formato polso.
/// Oggi (sonno, battito, passi, calorie, allenamenti), periodo 7/30 giorni con medie, grafici di umore e sonno,
/// battito e passi, la lettura, il diario da rileggere e cancellare, le domande a JARVIS e l'allarme cuore.
struct VistaVitalsOrologio: View {
    @EnvironmentObject var jarvis: JarvisOrologio
    @Environment(\.dismiss) private var chiudi
    @ObservedObject private var cuore = Cuore.condiviso
    @State private var oggi: SaluteOggi?
    @State private var dati: DatiVitals?
    @State private var giorni = 7
    @State private var confermaTutto = false
    @State private var storia: [Date: SaluteStorica.Valori] = [:]      // 9 nov: per la prontezza dell'ologramma
    private let ciano = Color(red: 0.282, green: 0.886, blue: 0.91)
    @State private var vaiOrganismo = false          // banco, variante 4
    @State private var vaiCuore = false              // banco, variante 4

    var body: some View {
        let _: Void = ProvaPolso.accesa ? Self._printChanges() : ()
        List {
            // BUILD 22 · B — Organismo: la persona olografica con la prontezza (file OrganismoOrologio.swift)
            Section {
                if ProvaPolso.tasti {
                    Button { vaiOrganismo = true } label: { Label("Organismo", systemImage: "figure.stand").foregroundStyle(ciano) }
                } else if ProvaPolso.nomi {
                    NavigationLink(value: "organismo") { Label("Organismo", systemImage: "figure.stand").foregroundStyle(ciano) }
                } else {
                NavigationLink { VistaOrganismoOrologio() } label: {
                    Label("Organismo", systemImage: "figure.stand").foregroundStyle(ciano)
                }
                }
                // 9 nov (build 19): la prova scelta sull'iPhone (SCANSIONE, ANELLI, RADAR), in piccolo, con la prontezza, come il mockup
                let organismo = DatiOrganismo.calcola(oggi: oggi, storia: storia, diario: dati)
                HStack(spacing: 8) {
                    OlogrammaVitalsProve(dati: DatiVitalsOlo.da(organismo, giorni: dati?.giorni ?? []), piccolo: true).frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("PRONTEZZA").font(.system(size: 8, weight: .semibold, design: .monospaced)).foregroundStyle(ciano)
                        Text(organismo.prontezza.map { "\($0)%" } ?? "—").font(.system(size: 16, weight: .semibold, design: .rounded))
                    }
                }
            }
            Section {
                riga("heart.fill", .red, "Battito ora", cuore.ultimo.map { "\(Int($0.rounded())) bpm" } ?? "—")
                riga("bed.double.fill", ciano, "Sonno", oggi?.sonno ?? (oggi == nil ? "…" : "—"))
                if let o = oggi?.orari { Text(o).font(.footnote).foregroundStyle(.secondary) }
                if let f = oggi?.fasi { Text(f).font(.caption2).foregroundStyle(.secondary) }
                if let p = oggi?.pisolini { Text("Pisolino \(p)").font(.caption2).foregroundStyle(ciano) }
                riga("heart.text.square", .pink, "A riposo", oggi?.battito.map { b in "\(b) bpm" + (oggi?.battitoMedia.map { " · media \($0)" } ?? "") } ?? "—")
                riga("figure.walk", .green, "Passi", oggi?.passi.map { $0.formatted() } ?? "—")
                riga("flame.fill", .orange, "Calorie", oggi?.calorie.map { "\($0) kcal" } ?? "—")
                ForEach(oggi?.allenamenti ?? [], id: \.self) { a in
                    Label(a, systemImage: "figure.run").font(.caption2)
                }
            } header: { Text("Oggi") }

            Section {
                if ProvaPolso.senzaScelta { Text("Periodo") } else {
                Picker("Periodo", selection: $giorni) {
                    Text("7 giorni").tag(7)
                    Text("30 giorni").tag(30)
                }
                }
                if let d = dati {
                    riga("face.smiling", ciano, "Umore", d.mediaUmore.map { String(format: "%.1f / 10", $0) } ?? "—")
                    riga("bed.double", ciano, "Sonno", d.mediaSonno.map { String(format: "%.1f h", $0) } ?? "—")
                    riga("heart", .pink, "Riposo", d.mediaBattito.map { "\(Int($0)) bpm" } ?? "—")
                } else {
                    Text("Leggo i Vitals…").font(.footnote).foregroundStyle(.secondary)
                }
            } header: { Text("Medie") }

            if let d = dati, !d.giorni.isEmpty {
                Section {
                    Chart {
                        ForEach(d.giorni) { g in
                            if let s = g.sonno {
                                BarMark(x: .value("Giorno", g.data, unit: .day), y: .value("Valore", s))
                                    .foregroundStyle(Color.orange.opacity(0.5))
                            }
                        }
                        ForEach(d.giorni.filter { $0.punteggio != nil }) { g in
                            LineMark(x: .value("Giorno", g.data, unit: .day), y: .value("Valore", g.punteggio!))
                                .foregroundStyle(ciano)
                                .interpolationMethod(.catmullRom)
                        }
                    }
                    .chartYScale(domain: 0...10)
                    .chartXAxis(.hidden)
                    .frame(height: 90)
                    Text("Linea: umore · barre: ore di sonno").font(.caption2).foregroundStyle(.secondary)
                } header: { Text("Umore e sonno") }

                if !d.battiti.isEmpty {
                    Section {
                        Chart(d.battiti) { g in
                            LineMark(x: .value("Giorno", g.data, unit: .day), y: .value("bpm", g.battito ?? 0))
                                .foregroundStyle(Color.red)
                                .interpolationMethod(.catmullRom)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .chartXAxis(.hidden)
                        .frame(height: 70)
                    } header: { Text("Battito a riposo") }
                }

                if !d.passiGiorni.isEmpty {
                    Section {
                        Chart(d.passiGiorni) { g in
                            BarMark(x: .value("Giorno", g.data, unit: .day), y: .value("Passi", g.passi ?? 0))
                                .foregroundStyle(ciano.opacity(0.6))
                        }
                        .chartXAxis(.hidden)
                        .frame(height: 70)
                    } header: { Text("Passi") }
                }
            }

            if let d = dati {
                Section {
                    ForEach(d.frasi, id: \.self) { f in Text(f).font(.footnote) }
                } header: { Text("Lettura") }
            }

            Section {
                Button { jarvis.chiedi("Come sto ultimamente? Guarda i miei Vitals: umore, sonno e cuore."); chiudi() } label: {
                    Label("Come sto?", systemImage: "waveform")
                }
                Button { jarvis.chiedi("Come ho dormito stanotte?"); chiudi() } label: {
                    Label("Il mio sonno", systemImage: "bed.double")
                }
                Button { jarvis.chiedi("Come sta il mio cuore oggi?"); chiudi() } label: {
                    Label("Il mio cuore", systemImage: "heart")
                }
            }

            if let d = dati, !d.pagine.isEmpty {
                Section {
                    ForEach(d.pagine) { p in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(p.giorno)\(p.umore.map { " · \($0)" } ?? "")").font(.caption2).foregroundStyle(ciano)
                            Text(p.risposta).font(.footnote).lineLimit(4)
                        }
                        .swipeActions {
                            Button(role: .destructive) { Task { await cancella(p.id) } } label: { Label("Cancella", systemImage: "trash") }
                        }
                    }
                    Button("Cancella tutto il diario", role: .destructive) { confermaTutto = true }
                } header: { Text("Diario") }
            }

            Section {
                if ProvaPolso.tasti {
                    Button { vaiCuore = true } label: { Label("Allarme cuore", systemImage: "bell.badge.fill").foregroundStyle(.red) }
                } else if ProvaPolso.nomi {
                    NavigationLink(value: "cuore") { Label("Allarme cuore", systemImage: "bell.badge.fill").foregroundStyle(.red) }
                } else {
                NavigationLink { VistaCuore() } label: {
                    Label("Allarme cuore", systemImage: "bell.badge.fill").foregroundStyle(.red)
                }
                }
            }
        }
        .modifier(StradeProva(organismo: $vaiOrganismo, cuore: $vaiCuore))
        .navigationTitle("Vitals")
        .modifier(AperturaProva())
        .task {
            await cuore.aggiornaUltimo()
            oggi = await SaluteOggi.leggi()
        }
        .task(id: giorni) { await carica() }
        .task { storia = await SaluteStorica.giorni(30) }
        .confirmationDialog("Cancellare tutto il diario?", isPresented: $confermaTutto) {
            Button("Cancella tutto", role: .destructive) { Task { await cancella(nil) } }
            Button("Annulla", role: .cancel) {}
        }
    }

    private func riga(_ icona: String, _ colore: Color, _ titolo: String, _ valore: String) -> some View {
        HStack {
            Image(systemName: icona).foregroundStyle(colore).frame(width: 20)
            Text(titolo).font(.footnote)
            Spacer()
            Text(valore).font(.footnote.bold()).lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    private func carica() async {
        async let salute = SaluteStorica.giorni(giorni)
        let o = await VistaVitalsOrologio.chiama(["vitals": true, "giorni": giorni])
        let s = await salute
        if ProvaPolso.variante == 1 { dati = DatiVitals(o ?? [:], salute: s, giorni: giorni); return }                 // senza animazione
        if ProvaPolso.variante == 2 { try? await Task.sleep(for: .milliseconds(1700)) }                                 // a pagina già scoperta
        withAnimation { dati = DatiVitals(o ?? [:], salute: s, giorni: giorni) }
    }

    /// nil = tutto il diario
    private func cancella(_ id: Int?) async {
        let valore: Any = id.map { $0 as Any } ?? "tutto"
        _ = await VistaVitalsOrologio.chiama(["diario_cancella": valore])
        WKInterfaceDevice.current().play(.click)
        await carica()
    }

    /// `attesa`: quanti secondi aspettare il cervello (PRIORITÀ legge la posta e ne mette di più, come l'iPhone).
    static func chiama(_ corpo: [String: Any], attesa: TimeInterval = 20) async -> [String: Any]? {
        guard let url = URL(string: ImpostazioniOrologio.indirizzo) else { return nil }
        let token = PortachiaviOrologio.leggi()
        guard !token.isEmpty else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = attesa
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(token, forHTTPHeaderField: "x-jarvis-token")
        req.httpBody = try? JSONSerialization.data(withJSONObject: corpo)
        guard let (d, _) = try? await URLSession.shared.data(for: req) else { return nil }
        return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
    }
}

/// Banco, variante 9: «dismiss» si legge nel tasto, non nella pagina.
struct DomandaPolsoA: View {
    let testo: String, icona: String, frase: String
    @EnvironmentObject var jarvis: JarvisOrologio
    @Environment(\.dismiss) private var chiudi
    var body: some View { Button { jarvis.chiedi(frase); chiudi() } label: { Label(testo, systemImage: icona) } }
}

/// Banco, variante 10: nessun «dismiss», chiude la regia.
struct DomandaPolsoB: View {
    let testo: String, icona: String, frase: String
    @EnvironmentObject var jarvis: JarvisOrologio
    var body: some View { Button { jarvis.chiedi(frase); RegiaPolso.condivisa.chiudi?() } label: { Label(testo, systemImage: icona) } }
}

/// Vitals sull'orologio: tutto quello che c'è sull'iPhone, in formato polso.
/// Oggi (sonno, battito, passi, calorie, allenamenti), periodo 7/30 giorni con medie, grafici di umore e sonno,
/// battito e passi, la lettura, il diario da rileggere e cancellare, le domande a JARVIS e l'allarme cuore.
struct VistaVitalsNuovaA: View {
    @EnvironmentObject var jarvis: JarvisOrologio
    @ObservedObject private var cuore = Cuore.condiviso
    @State private var oggi: SaluteOggi?
    @State private var dati: DatiVitals?
    @State private var giorni = 7
    @State private var confermaTutto = false
    @State private var storia: [Date: SaluteStorica.Valori] = [:]      // 9 nov: per la prontezza dell'ologramma
    private let ciano = Color(red: 0.282, green: 0.886, blue: 0.91)
    @State private var vaiOrganismo = false          // banco, variante 4
    @State private var vaiCuore = false              // banco, variante 4

    var body: some View {
        let _: Void = ProvaPolso.accesa ? Self._printChanges() : ()
        List {
            // BUILD 22 · B — Organismo: la persona olografica con la prontezza (file OrganismoOrologio.swift)
            Section {
                if ProvaPolso.tasti {
                    Button { vaiOrganismo = true } label: { Label("Organismo", systemImage: "figure.stand").foregroundStyle(ciano) }
                } else if ProvaPolso.nomi {
                    NavigationLink(value: "organismo") { Label("Organismo", systemImage: "figure.stand").foregroundStyle(ciano) }
                } else {
                NavigationLink { VistaOrganismoOrologio() } label: {
                    Label("Organismo", systemImage: "figure.stand").foregroundStyle(ciano)
                }
                }
                // 9 nov (build 19): la prova scelta sull'iPhone (SCANSIONE, ANELLI, RADAR), in piccolo, con la prontezza, come il mockup
                let organismo = DatiOrganismo.calcola(oggi: oggi, storia: storia, diario: dati)
                HStack(spacing: 8) {
                    OlogrammaVitalsProve(dati: DatiVitalsOlo.da(organismo, giorni: dati?.giorni ?? []), piccolo: true).frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("PRONTEZZA").font(.system(size: 8, weight: .semibold, design: .monospaced)).foregroundStyle(ciano)
                        Text(organismo.prontezza.map { "\($0)%" } ?? "—").font(.system(size: 16, weight: .semibold, design: .rounded))
                    }
                }
            }
            Section {
                riga("heart.fill", .red, "Battito ora", cuore.ultimo.map { "\(Int($0.rounded())) bpm" } ?? "—")
                riga("bed.double.fill", ciano, "Sonno", oggi?.sonno ?? (oggi == nil ? "…" : "—"))
                if let o = oggi?.orari { Text(o).font(.footnote).foregroundStyle(.secondary) }
                if let f = oggi?.fasi { Text(f).font(.caption2).foregroundStyle(.secondary) }
                if let p = oggi?.pisolini { Text("Pisolino \(p)").font(.caption2).foregroundStyle(ciano) }
                riga("heart.text.square", .pink, "A riposo", oggi?.battito.map { b in "\(b) bpm" + (oggi?.battitoMedia.map { " · media \($0)" } ?? "") } ?? "—")
                riga("figure.walk", .green, "Passi", oggi?.passi.map { $0.formatted() } ?? "—")
                riga("flame.fill", .orange, "Calorie", oggi?.calorie.map { "\($0) kcal" } ?? "—")
                ForEach(oggi?.allenamenti ?? [], id: \.self) { a in
                    Label(a, systemImage: "figure.run").font(.caption2)
                }
            } header: { Text("Oggi") }

            Section {
                if ProvaPolso.senzaScelta { Text("Periodo") } else {
                Picker("Periodo", selection: $giorni) {
                    Text("7 giorni").tag(7)
                    Text("30 giorni").tag(30)
                }
                }
                if let d = dati {
                    riga("face.smiling", ciano, "Umore", d.mediaUmore.map { String(format: "%.1f / 10", $0) } ?? "—")
                    riga("bed.double", ciano, "Sonno", d.mediaSonno.map { String(format: "%.1f h", $0) } ?? "—")
                    riga("heart", .pink, "Riposo", d.mediaBattito.map { "\(Int($0)) bpm" } ?? "—")
                } else {
                    Text("Leggo i Vitals…").font(.footnote).foregroundStyle(.secondary)
                }
            } header: { Text("Medie") }

            if let d = dati, !d.giorni.isEmpty {
                Section {
                    Chart {
                        ForEach(d.giorni) { g in
                            if let s = g.sonno {
                                BarMark(x: .value("Giorno", g.data, unit: .day), y: .value("Valore", s))
                                    .foregroundStyle(Color.orange.opacity(0.5))
                            }
                        }
                        ForEach(d.giorni.filter { $0.punteggio != nil }) { g in
                            LineMark(x: .value("Giorno", g.data, unit: .day), y: .value("Valore", g.punteggio!))
                                .foregroundStyle(ciano)
                                .interpolationMethod(.catmullRom)
                        }
                    }
                    .chartYScale(domain: 0...10)
                    .chartXAxis(.hidden)
                    .frame(height: 90)
                    Text("Linea: umore · barre: ore di sonno").font(.caption2).foregroundStyle(.secondary)
                } header: { Text("Umore e sonno") }

                if !d.battiti.isEmpty {
                    Section {
                        Chart(d.battiti) { g in
                            LineMark(x: .value("Giorno", g.data, unit: .day), y: .value("bpm", g.battito ?? 0))
                                .foregroundStyle(Color.red)
                                .interpolationMethod(.catmullRom)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .chartXAxis(.hidden)
                        .frame(height: 70)
                    } header: { Text("Battito a riposo") }
                }

                if !d.passiGiorni.isEmpty {
                    Section {
                        Chart(d.passiGiorni) { g in
                            BarMark(x: .value("Giorno", g.data, unit: .day), y: .value("Passi", g.passi ?? 0))
                                .foregroundStyle(ciano.opacity(0.6))
                        }
                        .chartXAxis(.hidden)
                        .frame(height: 70)
                    } header: { Text("Passi") }
                }
            }

            if let d = dati {
                Section {
                    ForEach(d.frasi, id: \.self) { f in Text(f).font(.footnote) }
                } header: { Text("Lettura") }
            }

            Section {
                DomandaPolsoA(testo: "Come sto?", icona: "waveform", frase: "Come sto ultimamente? Guarda i miei Vitals: umore, sonno e cuore.")
                DomandaPolsoA(testo: "Il mio sonno", icona: "bed.double", frase: "Come ho dormito stanotte?")
                DomandaPolsoA(testo: "Il mio cuore", icona: "heart", frase: "Come sta il mio cuore oggi?")
            }

            if let d = dati, !d.pagine.isEmpty {
                Section {
                    ForEach(d.pagine) { p in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(p.giorno)\(p.umore.map { " · \($0)" } ?? "")").font(.caption2).foregroundStyle(ciano)
                            Text(p.risposta).font(.footnote).lineLimit(4)
                        }
                        .swipeActions {
                            Button(role: .destructive) { Task { await cancella(p.id) } } label: { Label("Cancella", systemImage: "trash") }
                        }
                    }
                    Button("Cancella tutto il diario", role: .destructive) { confermaTutto = true }
                } header: { Text("Diario") }
            }

            Section {
                if ProvaPolso.tasti {
                    Button { vaiCuore = true } label: { Label("Allarme cuore", systemImage: "bell.badge.fill").foregroundStyle(.red) }
                } else if ProvaPolso.nomi {
                    NavigationLink(value: "cuore") { Label("Allarme cuore", systemImage: "bell.badge.fill").foregroundStyle(.red) }
                } else {
                NavigationLink { VistaCuore() } label: {
                    Label("Allarme cuore", systemImage: "bell.badge.fill").foregroundStyle(.red)
                }
                }
            }
        }
        .modifier(StradeProva(organismo: $vaiOrganismo, cuore: $vaiCuore))
        .navigationTitle("Vitals")
        .modifier(AperturaProva())
        .task {
            await cuore.aggiornaUltimo()
            oggi = await SaluteOggi.leggi()
        }
        .task(id: giorni) { await carica() }
        .task { storia = await SaluteStorica.giorni(30) }
        .confirmationDialog("Cancellare tutto il diario?", isPresented: $confermaTutto) {
            Button("Cancella tutto", role: .destructive) { Task { await cancella(nil) } }
            Button("Annulla", role: .cancel) {}
        }
    }

    private func riga(_ icona: String, _ colore: Color, _ titolo: String, _ valore: String) -> some View {
        HStack {
            Image(systemName: icona).foregroundStyle(colore).frame(width: 20)
            Text(titolo).font(.footnote)
            Spacer()
            Text(valore).font(.footnote.bold()).lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    private func carica() async {
        async let salute = SaluteStorica.giorni(giorni)
        let o = await VistaVitalsOrologio.chiama(["vitals": true, "giorni": giorni])
        let s = await salute
        if ProvaPolso.variante == 1 { dati = DatiVitals(o ?? [:], salute: s, giorni: giorni); return }                 // senza animazione
        if ProvaPolso.variante == 2 { try? await Task.sleep(for: .milliseconds(1700)) }                                 // a pagina già scoperta
        withAnimation { dati = DatiVitals(o ?? [:], salute: s, giorni: giorni) }
    }

    /// nil = tutto il diario
    private func cancella(_ id: Int?) async {
        let valore: Any = id.map { $0 as Any } ?? "tutto"
        _ = await VistaVitalsOrologio.chiama(["diario_cancella": valore])
        WKInterfaceDevice.current().play(.click)
        await carica()
    }
}

/// Vitals sull'orologio: tutto quello che c'è sull'iPhone, in formato polso.
/// Oggi (sonno, battito, passi, calorie, allenamenti), periodo 7/30 giorni con medie, grafici di umore e sonno,
/// battito e passi, la lettura, il diario da rileggere e cancellare, le domande a JARVIS e l'allarme cuore.
struct VistaVitalsNuovaB: View {
    @EnvironmentObject var jarvis: JarvisOrologio
    @ObservedObject private var cuore = Cuore.condiviso
    @State private var oggi: SaluteOggi?
    @State private var dati: DatiVitals?
    @State private var giorni = 7
    @State private var confermaTutto = false
    @State private var storia: [Date: SaluteStorica.Valori] = [:]      // 9 nov: per la prontezza dell'ologramma
    private let ciano = Color(red: 0.282, green: 0.886, blue: 0.91)
    @State private var vaiOrganismo = false          // banco, variante 4
    @State private var vaiCuore = false              // banco, variante 4

    var body: some View {
        let _: Void = ProvaPolso.accesa ? Self._printChanges() : ()
        List {
            // BUILD 22 · B — Organismo: la persona olografica con la prontezza (file OrganismoOrologio.swift)
            Section {
                if ProvaPolso.tasti {
                    Button { vaiOrganismo = true } label: { Label("Organismo", systemImage: "figure.stand").foregroundStyle(ciano) }
                } else if ProvaPolso.nomi {
                    NavigationLink(value: "organismo") { Label("Organismo", systemImage: "figure.stand").foregroundStyle(ciano) }
                } else {
                NavigationLink { VistaOrganismoOrologio() } label: {
                    Label("Organismo", systemImage: "figure.stand").foregroundStyle(ciano)
                }
                }
                // 9 nov (build 19): la prova scelta sull'iPhone (SCANSIONE, ANELLI, RADAR), in piccolo, con la prontezza, come il mockup
                let organismo = DatiOrganismo.calcola(oggi: oggi, storia: storia, diario: dati)
                HStack(spacing: 8) {
                    OlogrammaVitalsProve(dati: DatiVitalsOlo.da(organismo, giorni: dati?.giorni ?? []), piccolo: true).frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("PRONTEZZA").font(.system(size: 8, weight: .semibold, design: .monospaced)).foregroundStyle(ciano)
                        Text(organismo.prontezza.map { "\($0)%" } ?? "—").font(.system(size: 16, weight: .semibold, design: .rounded))
                    }
                }
            }
            Section {
                riga("heart.fill", .red, "Battito ora", cuore.ultimo.map { "\(Int($0.rounded())) bpm" } ?? "—")
                riga("bed.double.fill", ciano, "Sonno", oggi?.sonno ?? (oggi == nil ? "…" : "—"))
                if let o = oggi?.orari { Text(o).font(.footnote).foregroundStyle(.secondary) }
                if let f = oggi?.fasi { Text(f).font(.caption2).foregroundStyle(.secondary) }
                if let p = oggi?.pisolini { Text("Pisolino \(p)").font(.caption2).foregroundStyle(ciano) }
                riga("heart.text.square", .pink, "A riposo", oggi?.battito.map { b in "\(b) bpm" + (oggi?.battitoMedia.map { " · media \($0)" } ?? "") } ?? "—")
                riga("figure.walk", .green, "Passi", oggi?.passi.map { $0.formatted() } ?? "—")
                riga("flame.fill", .orange, "Calorie", oggi?.calorie.map { "\($0) kcal" } ?? "—")
                ForEach(oggi?.allenamenti ?? [], id: \.self) { a in
                    Label(a, systemImage: "figure.run").font(.caption2)
                }
            } header: { Text("Oggi") }

            Section {
                if ProvaPolso.senzaScelta { Text("Periodo") } else {
                Picker("Periodo", selection: $giorni) {
                    Text("7 giorni").tag(7)
                    Text("30 giorni").tag(30)
                }
                }
                if let d = dati {
                    riga("face.smiling", ciano, "Umore", d.mediaUmore.map { String(format: "%.1f / 10", $0) } ?? "—")
                    riga("bed.double", ciano, "Sonno", d.mediaSonno.map { String(format: "%.1f h", $0) } ?? "—")
                    riga("heart", .pink, "Riposo", d.mediaBattito.map { "\(Int($0)) bpm" } ?? "—")
                } else {
                    Text("Leggo i Vitals…").font(.footnote).foregroundStyle(.secondary)
                }
            } header: { Text("Medie") }

            if let d = dati, !d.giorni.isEmpty {
                Section {
                    Chart {
                        ForEach(d.giorni) { g in
                            if let s = g.sonno {
                                BarMark(x: .value("Giorno", g.data, unit: .day), y: .value("Valore", s))
                                    .foregroundStyle(Color.orange.opacity(0.5))
                            }
                        }
                        ForEach(d.giorni.filter { $0.punteggio != nil }) { g in
                            LineMark(x: .value("Giorno", g.data, unit: .day), y: .value("Valore", g.punteggio!))
                                .foregroundStyle(ciano)
                                .interpolationMethod(.catmullRom)
                        }
                    }
                    .chartYScale(domain: 0...10)
                    .chartXAxis(.hidden)
                    .frame(height: 90)
                    Text("Linea: umore · barre: ore di sonno").font(.caption2).foregroundStyle(.secondary)
                } header: { Text("Umore e sonno") }

                if !d.battiti.isEmpty {
                    Section {
                        Chart(d.battiti) { g in
                            LineMark(x: .value("Giorno", g.data, unit: .day), y: .value("bpm", g.battito ?? 0))
                                .foregroundStyle(Color.red)
                                .interpolationMethod(.catmullRom)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .chartXAxis(.hidden)
                        .frame(height: 70)
                    } header: { Text("Battito a riposo") }
                }

                if !d.passiGiorni.isEmpty {
                    Section {
                        Chart(d.passiGiorni) { g in
                            BarMark(x: .value("Giorno", g.data, unit: .day), y: .value("Passi", g.passi ?? 0))
                                .foregroundStyle(ciano.opacity(0.6))
                        }
                        .chartXAxis(.hidden)
                        .frame(height: 70)
                    } header: { Text("Passi") }
                }
            }

            if let d = dati {
                Section {
                    ForEach(d.frasi, id: \.self) { f in Text(f).font(.footnote) }
                } header: { Text("Lettura") }
            }

            Section {
                DomandaPolsoB(testo: "Come sto?", icona: "waveform", frase: "Come sto ultimamente? Guarda i miei Vitals: umore, sonno e cuore.")
                DomandaPolsoB(testo: "Il mio sonno", icona: "bed.double", frase: "Come ho dormito stanotte?")
                DomandaPolsoB(testo: "Il mio cuore", icona: "heart", frase: "Come sta il mio cuore oggi?")
            }

            if let d = dati, !d.pagine.isEmpty {
                Section {
                    ForEach(d.pagine) { p in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(p.giorno)\(p.umore.map { " · \($0)" } ?? "")").font(.caption2).foregroundStyle(ciano)
                            Text(p.risposta).font(.footnote).lineLimit(4)
                        }
                        .swipeActions {
                            Button(role: .destructive) { Task { await cancella(p.id) } } label: { Label("Cancella", systemImage: "trash") }
                        }
                    }
                    Button("Cancella tutto il diario", role: .destructive) { confermaTutto = true }
                } header: { Text("Diario") }
            }

            Section {
                if ProvaPolso.tasti {
                    Button { vaiCuore = true } label: { Label("Allarme cuore", systemImage: "bell.badge.fill").foregroundStyle(.red) }
                } else if ProvaPolso.nomi {
                    NavigationLink(value: "cuore") { Label("Allarme cuore", systemImage: "bell.badge.fill").foregroundStyle(.red) }
                } else {
                NavigationLink { VistaCuore() } label: {
                    Label("Allarme cuore", systemImage: "bell.badge.fill").foregroundStyle(.red)
                }
                }
            }
        }
        .modifier(StradeProva(organismo: $vaiOrganismo, cuore: $vaiCuore))
        .navigationTitle("Vitals")
        .modifier(AperturaProva())
        .task {
            await cuore.aggiornaUltimo()
            oggi = await SaluteOggi.leggi()
        }
        .task(id: giorni) { await carica() }
        .task { storia = await SaluteStorica.giorni(30) }
        .confirmationDialog("Cancellare tutto il diario?", isPresented: $confermaTutto) {
            Button("Cancella tutto", role: .destructive) { Task { await cancella(nil) } }
            Button("Annulla", role: .cancel) {}
        }
    }

    private func riga(_ icona: String, _ colore: Color, _ titolo: String, _ valore: String) -> some View {
        HStack {
            Image(systemName: icona).foregroundStyle(colore).frame(width: 20)
            Text(titolo).font(.footnote)
            Spacer()
            Text(valore).font(.footnote.bold()).lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    private func carica() async {
        async let salute = SaluteStorica.giorni(giorni)
        let o = await VistaVitalsOrologio.chiama(["vitals": true, "giorni": giorni])
        let s = await salute
        if ProvaPolso.variante == 1 { dati = DatiVitals(o ?? [:], salute: s, giorni: giorni); return }                 // senza animazione
        if ProvaPolso.variante == 2 { try? await Task.sleep(for: .milliseconds(1700)) }                                 // a pagina già scoperta
        withAnimation { dati = DatiVitals(o ?? [:], salute: s, giorni: giorni) }
    }

    /// nil = tutto il diario
    private func cancella(_ id: Int?) async {
        let valore: Any = id.map { $0 as Any } ?? "tutto"
        _ = await VistaVitalsOrologio.chiama(["diario_cancella": valore])
        WKInterfaceDevice.current().play(.click)
        await carica()
    }
}

struct VistaVitalsNuovaC: View {
    @EnvironmentObject var jarvis: JarvisOrologio
    @ObservedObject private var cuore = Cuore.condiviso
    @State private var oggi: SaluteOggi?
    @State private var dati: DatiVitals?
    @State private var giorni = 7
    @State private var confermaTutto = false
    @State private var storia: [Date: SaluteStorica.Valori] = [:]      // 9 nov: per la prontezza dell'ologramma
    private var ciano: Color { TintaOrologio.ciano }
    @State private var vaiOrganismo = false          // banco, variante 4
    @State private var vaiCuore = false              // banco, variante 4

    var body: some View {
        let _: Void = ProvaPolso.accesa ? Self._printChanges() : ()
        List {
            // BUILD 22 · B — Organismo: la persona olografica con la prontezza (file OrganismoOrologio.swift)
            Section {
                if ProvaPolso.tasti {
                    Button { vaiOrganismo = true } label: { Label("Organismo", systemImage: "figure.stand").foregroundStyle(ciano) }
                } else if ProvaPolso.nomi {
                    NavigationLink(value: "organismo") { Label("Organismo", systemImage: "figure.stand").foregroundStyle(ciano) }
                } else {
                NavigationLink { VistaOrganismoOrologio() } label: {
                    Label("Organismo", systemImage: "figure.stand").foregroundStyle(ciano)
                }
                }
                // 9 nov (build 19): la prova scelta sull'iPhone (SCANSIONE, ANELLI, RADAR), in piccolo, con la prontezza, come il mockup
                let organismo = DatiOrganismo.calcola(oggi: oggi, storia: storia, diario: dati)
                HStack(spacing: 8) {
                    OlogrammaVitalsProve(dati: DatiVitalsOlo.da(organismo, giorni: dati?.giorni ?? []), piccolo: true).frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("PRONTEZZA").font(.system(size: 8, weight: .semibold, design: .monospaced)).foregroundStyle(ciano)
                        Text(organismo.prontezza.map { "\($0)%" } ?? "—").font(.system(size: 16, weight: .semibold, design: .rounded))
                    }
                }
            }
            Section {
                riga("heart.fill", .red, "Battito ora", cuore.ultimo.map { "\(Int($0.rounded())) bpm" } ?? "—")
                riga("bed.double.fill", ciano, "Sonno", oggi?.sonno ?? (oggi == nil ? "…" : "—"))
                if let o = oggi?.orari { Text(o).font(.footnote).foregroundStyle(.secondary) }
                if let f = oggi?.fasi { Text(f).font(.caption2).foregroundStyle(.secondary) }
                if let p = oggi?.pisolini { Text("Pisolino \(p)").font(.caption2).foregroundStyle(ciano) }
                riga("heart.text.square", .pink, "A riposo", oggi?.battito.map { b in "\(b) bpm" + (oggi?.battitoMedia.map { " · media \($0)" } ?? "") } ?? "—")
                riga("figure.walk", .green, "Passi", oggi?.passi.map { $0.formatted() } ?? "—")
                riga("flame.fill", .orange, "Calorie", oggi?.calorie.map { "\($0) kcal" } ?? "—")
                ForEach(oggi?.allenamenti ?? [], id: \.self) { a in
                    Label(a, systemImage: "figure.run").font(.caption2)
                }
            } header: { Text("Oggi") }

            Section {
                if ProvaPolso.senzaScelta { Text("Periodo") } else {
                Picker("Periodo", selection: $giorni) {
                    Text("7 giorni").tag(7)
                    Text("30 giorni").tag(30)
                }
                }
                if let d = dati {
                    riga("face.smiling", ciano, "Umore", d.mediaUmore.map { String(format: "%.1f / 10", $0) } ?? "—")
                    riga("bed.double", ciano, "Sonno", d.mediaSonno.map { String(format: "%.1f h", $0) } ?? "—")
                    riga("heart", .pink, "Riposo", d.mediaBattito.map { "\(Int($0)) bpm" } ?? "—")
                } else {
                    Text("Leggo i Vitals…").font(.footnote).foregroundStyle(.secondary)
                }
            } header: { Text("Medie") }

            if let d = dati, !d.giorni.isEmpty {
                Section {
                    Chart {
                        ForEach(d.giorni) { g in
                            if let s = g.sonno {
                                BarMark(x: .value("Giorno", g.data, unit: .day), y: .value("Valore", s))
                                    .foregroundStyle(Color.orange.opacity(0.5))
                            }
                        }
                        ForEach(d.giorni.filter { $0.punteggio != nil }) { g in
                            LineMark(x: .value("Giorno", g.data, unit: .day), y: .value("Valore", g.punteggio!))
                                .foregroundStyle(ciano)
                                .interpolationMethod(.catmullRom)
                        }
                    }
                    .chartYScale(domain: 0...10)
                    .chartXAxis(.hidden)
                    .frame(height: 90)
                    Text("Linea: umore · barre: ore di sonno").font(.caption2).foregroundStyle(.secondary)
                } header: { Text("Umore e sonno") }

                if !d.battiti.isEmpty {
                    Section {
                        Chart(d.battiti) { g in
                            LineMark(x: .value("Giorno", g.data, unit: .day), y: .value("bpm", g.battito ?? 0))
                                .foregroundStyle(Color.red)
                                .interpolationMethod(.catmullRom)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .chartXAxis(.hidden)
                        .frame(height: 70)
                    } header: { Text("Battito a riposo") }
                }

                if !d.passiGiorni.isEmpty {
                    Section {
                        Chart(d.passiGiorni) { g in
                            BarMark(x: .value("Giorno", g.data, unit: .day), y: .value("Passi", g.passi ?? 0))
                                .foregroundStyle(ciano.opacity(0.6))
                        }
                        .chartXAxis(.hidden)
                        .frame(height: 70)
                    } header: { Text("Passi") }
                }
            }

            if let d = dati {
                Section {
                    ForEach(d.frasi, id: \.self) { f in Text(f).font(.footnote) }
                } header: { Text("Lettura") }
            }

            Section {
                DomandaPolsoA(testo: "Come sto?", icona: "waveform", frase: "Come sto ultimamente? Guarda i miei Vitals: umore, sonno e cuore.")
                DomandaPolsoA(testo: "Il mio sonno", icona: "bed.double", frase: "Come ho dormito stanotte?")
                DomandaPolsoA(testo: "Il mio cuore", icona: "heart", frase: "Come sta il mio cuore oggi?")
            }

            if let d = dati, !d.pagine.isEmpty {
                Section {
                    ForEach(d.pagine) { p in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(p.giorno)\(p.umore.map { " · \($0)" } ?? "")").font(.caption2).foregroundStyle(ciano)
                            Text(p.risposta).font(.footnote).lineLimit(4)
                        }
                        .swipeActions {
                            Button(role: .destructive) { Task { await cancella(p.id) } } label: { Label("Cancella", systemImage: "trash") }
                        }
                    }
                    Button("Cancella tutto il diario", role: .destructive) { confermaTutto = true }
                } header: { Text("Diario") }
            }

            Section {
                if ProvaPolso.tasti {
                    Button { vaiCuore = true } label: { Label("Allarme cuore", systemImage: "bell.badge.fill").foregroundStyle(.red) }
                } else if ProvaPolso.nomi {
                    NavigationLink(value: "cuore") { Label("Allarme cuore", systemImage: "bell.badge.fill").foregroundStyle(.red) }
                } else {
                NavigationLink { VistaCuore() } label: {
                    Label("Allarme cuore", systemImage: "bell.badge.fill").foregroundStyle(.red)
                }
                }
            }
        }
        .modifier(StradeProva(organismo: $vaiOrganismo, cuore: $vaiCuore))
        .navigationTitle("Vitals")
        .modifier(AperturaProva())
        .task {
            await cuore.aggiornaUltimo()
            oggi = await SaluteOggi.leggi()
        }
        .task(id: giorni) { await carica() }
        .task { storia = await SaluteStorica.giorni(30) }
        .confirmationDialog("Cancellare tutto il diario?", isPresented: $confermaTutto) {
            Button("Cancella tutto", role: .destructive) { Task { await cancella(nil) } }
            Button("Annulla", role: .cancel) {}
        }
    }

    private func riga(_ icona: String, _ colore: Color, _ titolo: String, _ valore: String) -> some View {
        HStack {
            Image(systemName: icona).foregroundStyle(colore).frame(width: 20)
            Text(titolo).font(.footnote)
            Spacer()
            Text(valore).font(.footnote.bold()).lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    private func carica() async {
        async let salute = SaluteStorica.giorni(giorni)
        let o = await VistaVitalsOrologio.chiama(["vitals": true, "giorni": giorni])
        let s = await salute
        if ProvaPolso.variante == 1 { dati = DatiVitals(o ?? [:], salute: s, giorni: giorni); return }                 // senza animazione
        if ProvaPolso.variante == 2 { try? await Task.sleep(for: .milliseconds(1700)) }                                 // a pagina già scoperta
        withAnimation { dati = DatiVitals(o ?? [:], salute: s, giorni: giorni) }
    }

    /// nil = tutto il diario
    private func cancella(_ id: Int?) async {
        let valore: Any = id.map { $0 as Any } ?? "tutto"
        _ = await VistaVitalsOrologio.chiama(["diario_cancella": valore])
        WKInterfaceDevice.current().play(.click)
        await carica()
    }
}

/// Banco, varianti 20 e 21: la pagina come la vede la pila, senza niente dentro: anche confrontata a byte è sempre uguale a sé stessa.
struct PaginaVitalsA: View { var body: some View { VistaVitalsNuovaA() } }
struct PaginaVitalsVecchia: View { var body: some View { VistaVitalsOrologio() } }

/// Banco, variante 15: la pagina si dichiara sempre uguale a sé stessa.
extension VistaVitalsNuovaA: Equatable {
    nonisolated static func == (a: VistaVitalsNuovaA, b: VistaVitalsNuovaA) -> Bool { true }
}

/// Ricordi: la seconda memoria sul polso. La lista della spesa da spuntare,
/// le promesse con il loro avviso, le ultime cose segnate. Per aggiungere: basta dirlo a JARVIS.
struct VistaRicordiOrologio: View {
    @EnvironmentObject var jarvis: JarvisOrologio
    @Environment(\.dismiss) private var chiudi
    @State private var dati: [String: Any]?
    @State private var errore = false
    private let ciano = Color(red: 0.282, green: 0.886, blue: 0.91)

    var body: some View {
        List {
            Section {
                NavigationLink { VistaTracciaOrologio() } label: { Label("Traccia", systemImage: "location.north.line") }   // build 22
            }
            if let d = dati {
                let posti = (d["posti"] as? [[String: Any]] ?? []).prefix(8)
                if !posti.isEmpty {
                    Section {
                        ForEach(Array(posti.enumerated()), id: \.element.chiaveRiga) { _, p in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p["testo"] as? String ?? "").font(.footnote).lineLimit(2)
                                Text([p["luogo"] as? String, p["quando_leggibile"] as? String].compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption2).foregroundStyle(.secondary)
                                if let lat = (p["lat"] as? NSNumber)?.doubleValue, let lon = (p["lon"] as? NSNumber)?.doubleValue,
                                   let url = URL(string: "https://maps.apple.com/?daddr=\(lat),\(lon)&dirflg=w") {
                                    Link(destination: url) { Label("Portami lì", systemImage: "figure.walk").font(.caption2) }
                                }
                            }
                            .swipeActions { cancellaTasto(p) }
                        }
                    } header: { Label("Posti", systemImage: "mappin.and.ellipse") }
                }

                Section {
                    let spesa = d["spesa"] as? [[String: Any]] ?? []
                    if spesa.isEmpty { Text("Lista vuota").font(.footnote).foregroundStyle(.secondary) }
                    ForEach(Array(spesa.enumerated()), id: \.element.chiaveRiga) { _, r in
                        Button { Task { await spunta(r) } } label: {
                            Label(r["testo"] as? String ?? "", systemImage: "circle")
                        }
                        .swipeActions { cancellaTasto(r) }
                    }
                } header: { Label("Spesa", systemImage: "cart.fill") }

                let promesse = d["promesse"] as? [[String: Any]] ?? []
                if !promesse.isEmpty {
                    Section {
                        ForEach(Array(promesse.enumerated()), id: \.element.chiaveRiga) { _, r in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r["testo"] as? String ?? "").font(.footnote)
                                Text([r["persona"] as? String, r["quando_leggibile"] as? String].compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            .swipeActions {
                                Button { Task { await spunta(r) } } label: { Label("Fatta", systemImage: "checkmark") }.tint(.green)
                                cancellaTasto(r)
                            }
                        }
                    } header: { Label("Promesse", systemImage: "hand.raised.fill") }
                }

                let ultimi = d["ricordi"] as? [[String: Any]] ?? []
                if !ultimi.isEmpty {
                    Section {
                        ForEach(Array(ultimi.enumerated()), id: \.element.chiaveRiga) { _, r in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r["testo"] as? String ?? "").font(.footnote).lineLimit(3)
                                Text([r["tipo"] as? String, r["luogo"] as? String, r["quando_leggibile"] as? String].compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            .swipeActions { cancellaTasto(r) }
                        }
                    } header: { Label("Ultimi ricordi", systemImage: "brain.head.profile") }
                }
            } else if errore {
                Text("Non raggiungo la memoria, Sir.").font(.footnote)
            } else {
                ProgressView()
            }

            Section {
                Button { jarvis.chiedi("Ricordati questo posto: dove sono adesso."); chiudi() } label: { Label("Ricorda dove sono", systemImage: "mappin.and.ellipse") }
                Button { jarvis.chiedi("Com'è andata oggi?"); chiudi() } label: { Label("Com'è andata oggi?", systemImage: "clock.arrow.circlepath") }
            }
        }
        .navigationTitle("Ricordi")
        .task { await carica() }
    }

    private func carica() async {
        let o = await VistaVitalsOrologio.chiama(["ricordi": true])
        errore = o == nil
        withAnimation { dati = o }
    }

    private func spunta(_ r: [String: Any]) async {
        guard let id = (r["id"] as? NSNumber)?.intValue else { return }
        WKInterfaceDevice.current().play(.success)
        SuoniOrologio.fatto()
        _ = await VistaVitalsOrologio.chiama(["ricordo_fatto": id])
        await carica()
    }

    /// Scorrendo verso sinistra: cancella il ricordo (anche dalla memoria dell'iPhone).
    private func cancellaTasto(_ r: [String: Any]) -> some View {
        Button(role: .destructive) { Task { await cancella(r) } } label: { Label("Cancella", systemImage: "trash") }
    }

    private func cancella(_ r: [String: Any]) async {
        guard let id = (r["id"] as? NSNumber)?.intValue else { return }
        WKInterfaceDevice.current().play(.click)
        _ = await VistaVitalsOrologio.chiama(["ricordo_elimina": id])
        await carica()
    }
}

/// Il cuore: ultimo battito, sorveglianza e prova dell'allarme.
struct VistaCuore: View {
    @ObservedObject private var cuore = Cuore.condiviso
    @State private var confermaProva = false
    @State private var confermaSOS = false

    var body: some View {
        List {
            Section {
                HStack {
                    // 9 nov (build 19): la prova del cuore scelta sull'iPhone (BATTITO, PETTO, ECG), in piccolo, al ritmo di adesso
                    OlogrammaCuorePiccolo(dati: DatiCuoreOlo(adesso: cuore.ultimo ?? 0))
                        .frame(width: 42, height: 42)
                    Text(cuore.ultimo.map { "\(Int($0.rounded())) bpm" } ?? "—")
                        .font(.title2.bold())
                }
                if let q = cuore.ultimoQuando {
                    Text(q.formatted(date: .omitted, time: .shortened))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section {
                Button { confermaSOS = true } label: {
                    HStack {
                        Spacer()
                        Label("SOS · CHIEDI AIUTO", systemImage: "sos.circle.fill").font(.system(size: 15, weight: .heavy))
                        Spacer()
                    }
                    .padding(.vertical, 6)
                }
                .tint(.red).buttonStyle(.borderedProminent)
            } footer: {
                Text("Manda subito SMS, WhatsApp e chiamata al contatto di emergenza, con la sua posizione.")
            }
            Section {
                Toggle("Sorveglianza", isOn: $cuore.sorveglianza)
                    .tint(TintaOrologio.ciano)                     // 4 nov: ciano come gli altri interruttori del polso
            } footer: {
                Text("Sopra \(Int(Cuore.soglia)) o sotto \(Int(Cuore.sogliaBassa)) bpm a riposo: \(Cuore.secondiPerAnnullare) secondi per annullare, poi SMS e chiamata al contatto di emergenza, con la posizione.")
            }
            Section {
                Button("Prova allarme") { confermaProva = true }
            } footer: {
                Text("Manda al contatto un SMS e una chiamata di PROVA.")
            }
            if let e = cuore.esito {
                Text(e).font(.footnote)
            }
        }
        .navigationTitle("Cuore")
        .task { await cuore.aggiornaUltimo() }
        .confirmationDialog("Chiedo aiuto al contatto di emergenza, con la sua posizione?", isPresented: $confermaSOS, titleVisibility: .visible) {
            Button("SÌ, CHIEDI AIUTO", role: .destructive) { cuore.avviaAllarme(bpm: cuore.ultimo ?? 0, prova: false, motivo: "manuale") }
            Button("Annulla", role: .cancel) {}
        }
        .confirmationDialog("Mando una PROVA al contatto di emergenza?", isPresented: $confermaProva) {
            Button("Manda la prova") { cuore.avviaAllarme(bpm: cuore.ultimo ?? 0, prova: true) }
            Button("Annulla", role: .cancel) {}
        }
    }
}

/// Miniatura: dal web oppure dai dati arrivati dall'iPhone.
struct MiniaturaOrologio: View {
    let foto: FotoOrologio
    let grande: Bool
    var body: some View {
        if let d = foto.dati, let img = UIImage(data: d) {
            Image(uiImage: img).resizable().aspectRatio(contentMode: grande ? .fit : .fill)
        } else if let s = grande ? (foto.grande ?? foto.url) : (foto.url ?? foto.grande), let url = URL(string: s) {
            AsyncImage(url: url) { img in
                img.resizable().aspectRatio(contentMode: grande ? .fit : .fill)
            } placeholder: {
                Color.gray.opacity(0.2)
            }
        } else {
            Color.gray.opacity(0.2)
        }
    }
}

/// Le immagini a schermo intero, una per pagina; «Apri la pagina» la apre nel browser dell'orologio.
struct VistaFoto: View {
    let foto: [FotoOrologio]
    @State var iniziale: Int
    var body: some View {
        TabView(selection: $iniziale) {
            ForEach(Array(foto.enumerated()), id: \.element.id) { k, f in
                ScrollView {
                    VStack(spacing: 6) {
                        MiniaturaOrologio(foto: f, grande: true)
                            .frame(maxWidth: .infinity)
                        if let t = f.titolo, !t.isEmpty {
                            Text(t).font(.footnote).multilineTextAlignment(.center)
                        }
                        if let p = f.pagina, let url = URL(string: p) {
                            Link(destination: url) { Label("Apri la pagina", systemImage: "safari") }
                        }
                    }
                }
                .tag(k)
            }
        }
        .tabViewStyle(.verticalPage)
    }
}

/// Archivio: la cartella con la piccola nuvola, la stessa dell'iPhone.
struct IconaArchivioOrologio: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            Path { p in
                p.move(to: CGPoint(x: 0, y: 5)); p.addLine(to: CGPoint(x: 6.5, y: 5)); p.addLine(to: CGPoint(x: 8.5, y: 7.5))
                p.addLine(to: CGPoint(x: 21, y: 7.5)); p.addLine(to: CGPoint(x: 21, y: 19)); p.addLine(to: CGPoint(x: 0, y: 19))
                p.closeSubpath()
            }
            .stroke(style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))
            Image(systemName: "cloud.fill").font(.system(size: 8, weight: .semibold))
                .position(x: 15, y: 3.5)
        }
        .frame(width: 21, height: 19)
    }
}


/// Domanda e risposta sull'orologio: si decodificano all'avvio e si ritirano verso sinistra quando si pulisce.
struct TestoChatOrologio: View {
    let testo: String
    let stampaDa: Date?
    let svuotaDa: Date?
    let ordine: Double            // 0 = domanda (sopra), 1 = risposta (sotto)

    private static let glifi = Array("ABCDEFGHJKLMNPQRSTUVWXYZ0123456789#%&*+=<>/\\|▪▫░▒")
    private static func rimescola(_ s: String, _ q: Double) -> String {
        guard q > 0 else { return s }
        return String(s.map { c in (c == " " || c == "\n" || Double.random(in: 0..<1) > q) ? c : (glifi.randomElement() ?? c) })
    }

    var body: some View {
        if let s = svuotaDa {
            TimelineView(.animation) { ctx in
                let p = min(1, max(0, (ctx.date.timeIntervalSince(s) - (1 - ordine) * 0.75) / 0.38))   // prima la risposta, poi la domanda (tempi dell'iPhone)
                let e = p * p * (3 - 2 * p)
                Text(Self.rimescola(testo, min(1, p * 2.2)))
                    .mask(alignment: .leading) { GeometryReader { g in Rectangle().frame(width: g.size.width * (1 - e)) } }
            }
        } else if let s = stampaDa {
            TimelineView(.animation) { ctx in
                let t = ctx.date.timeIntervalSince(s) - ordine * 0.35 / AvvioOrologio.velocita         // prima la domanda, poi la risposta
                Text(Self.rimescola(testo, t < 0 ? 1 : max(0, 1 - t / (0.42 / AvvioOrologio.velocita))))
                    .opacity(t < 0 ? 0 : 1)
            }
        } else {
            Text(testo)
        }
    }
}


/// I numeri dell'avvio al polso (+35%; la raffica finale in anticipo di 110 ms con la molla svelta).
/// 13.7 · le parole della voce d'avvio al polso (secondi dall'inizio della traccia «avvioorologio»; la voce è la stessa
/// dell'iPhone, misurata: 0 ms di scarto; i tempi del mockup `VOCE_AVVIO`).
enum VoceAvvioPolso {
    static let importing = 10.02        // «Importing»: J.A.R.V.I.S. comincia a scriversi…
    static let from = 11.30             // …fino a «from»
    static let home = 11.46             // «home interface»: MARK XIV
    static let fineInterface = 12.20
    static let systems = 13.14          // «Systems»: AVVIO SISTEMI diventa SISTEMI IN LINEA…
    static let operational = 14.44      // …fino a «operational», con un lampo
    static let fine = 15.08             // la voce è finita
}

/// 13.7 · la testa del polso (il signore, 21 nov 21:47: «questo è il layout da seguire»; mockup «JARVIS Approvato»): J.A.R.V.I.S. a
/// sinistra e MARK XIV a destra, sotto al centro e piccola, in grigio, la riga dei sistemi. All'avvio si scrivono decodificandosi
/// a tempo con la voce: J.A.R.V.I.S. su «Importing… from», MARK XIV su «home interface». La riga sotto (NOMI, scelta dal signore il
/// 27 dic, come sull'iPhone): AVVIO fermo e accanto il nome dell'icona di quel click; finite le icone AVVIO SISTEMI, che diventa
/// SISTEMI IN LINEA, una lettera alla volta da sinistra, da «Systems» a «operational», con un lampo. Tutto è una funzione del tempo
/// della traccia (niente ritardi in fila).
private struct TestaPolso: View {
    /// L'inizio della traccia d'avvio, sul suono che si sente (nil: la traccia non è ancora partita).
    let zero: Date?
    /// Le icone nell'ordine in cui si accendono: il nome e il suo click (secondi della traccia).
    let icone: [(nome: String, quando: Double)]
    /// La testa è scritta (finita la voce, o toccato il reattore durante l'avvio).
    let finita: Bool

    private static let testa = "J.A.R.V.I.S.", marca = "MARK XVI", linea = "SISTEMI IN LINEA"   // 3 dic: MARK XIV; 21 dic: MARK XVI
    private static let glifi = Array("ABCDEFGHJKLMNPQRSTUVWXYZ0123456789#%&*+=<>/\\|▪▫░▒")

    var body: some View {
        if finita {
            righe(TestaPolso.testa, TestaPolso.marca, nil, lampo: 0)
        } else if let zero {
            TimelineView(.animation) { ctx in
                let t = ctx.date.timeIntervalSince(zero), V = VoceAvvioPolso.self
                let pT = min(1, max(0, (t - V.importing) / (V.from - V.importing)))
                let pC = min(1, max(0, (t - V.home) / (V.fineInterface - V.home)))
                // il lampo: 0,34 s dopo «operational», con 0,25 s per accendersi e spegnersi (la transizione del mockup)
                let lampo = min(1, max(0, (t - V.operational) / 0.25)) * min(1, max(0, (V.operational + 0.34 + 0.25 - t) / 0.25))
                righe(t >= V.importing ? TestaPolso.decodifica(TestaPolso.testa, pT) : " ",
                      pC > 0 ? TestaPolso.decodifica(TestaPolso.marca, pC) : " ", t, lampo: lampo)
            }
        } else {
            righe(" ", " ", -1, lampo: 0)
        }
    }

    /// `t`: a che punto è la traccia (nil: la riga dei sistemi è arrivata, ferma).
    private func righe(_ a: String, _ b: String, _ t: Double?, lampo: Double) -> some View {
        VStack(spacing: 1) {
            HStack(spacing: 0) {
                Text(a)
                Spacer(minLength: 4)
                Text(b)
            }
            .font(.system(size: 8.5, weight: .semibold, design: .monospaced)).tracking(1.2)
            .foregroundStyle(TintaOrologio.ciano)
            .lineLimit(1)
            .frame(height: 11)
            sistemi(t, lampo: lampo)
                .font(.system(size: 6.5, weight: .semibold, design: .monospaced)).tracking(1.6)
                .shadow(color: TintaOrologio.ciano.opacity(0.9 * lampo), radius: 3)
                .lineLimit(1)
                .frame(height: 8)
        }
        .padding(.horizontal, 13)                          // 17 punti dal bordo, come il mockup (la vista ne ha già 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("J.A.R.V.I.S. MARK XVI, sistemi in linea")
    }

    /// La scritta che si decodifica: le lettere scoperte, tre glifi che cambiano davanti, il resto vuoto (spazi e punti restano).
    private static func decodifica(_ testo: String, _ p: Double) -> String {
        let c = Array(testo), n = Double(c.count)
        return String(c.enumerated().map { i, ch -> Character in
            if ch == " " || ch == "·" || ch == "." { return ch }
            if Double(i) < p * n { return ch }
            if p > 0 && Double(i) < p * n + 3 { return TestaPolso.glifi.randomElement() ?? ch }
            return " "
        })
    }

    /// La riga dei sistemi, con gli stessi passi dell'iPhone (PassiScritta.swift): AVVIO non si sposta mai mentre i nomi cambiano.
    @ViewBuilder
    private func sistemi(_ t: Double?, lampo: Double) -> some View {
        if let t, t < VoceAvvioPolso.systems {
            nomi(t)
        } else if let t, t < VoceAvvioPolso.operational + 0.6 {
            inLinea(t - VoceAvvioPolso.systems, lampo: lampo)
        } else {
            parola(TestaPolso.linea, a: 1, luce: 0)
        }
    }

    /// AVVIO e il nome di turno. Al centro sta il posto di «AVVIO SISTEMI»: i nomi partono tutti dallo stesso punto, anche i più lunghi.
    private func nomi(_ t: Double) -> some View {
        let via: Double = PassiScritta.avvioVia(t - VoceAvvioPolso.systems + 0.14)      // sparita quando la voce dice «Systems»
        let entra: Double = PassiScritta.lim((t + 0.25) / 0.25) * via
        let di = turno(t)
        let passo = PassiScritta.nome(t - (di?.quando ?? t))
        return Text("AVVIO SISTEMI").hidden().overlay(alignment: .leading) {
            ZStack(alignment: .leading) {
                parola("AVVIO", a: entra, luce: 0)
                if let di {
                    parola("      " + di.nome, a: passo.a * via, luce: passo.luce)       // sei posti: «AVVIO» e lo spazio
                        .offset(y: CGFloat(passo.giu * 0.65))                              // il carattere è 6,5 (iPhone 10)
                }
            }
            .fixedSize()
        }
    }

    /// SISTEMI IN LINEA da «Systems» a «operational»: una lettera alla volta, l'ultima arriva sulla fine della parola. `lampo`: quello di
    /// «operational», su tutta la riga.
    private func inLinea(_ t: Double, lampo: Double) -> some View {
        let passo: Double = (VoceAvvioPolso.operational - VoceAvvioPolso.systems) / Double(TestaPolso.linea.count)
        var riga = AttributedString()
        for p in PassiScritta.pezzi(TestaPolso.linea, { PassiScritta.linea($0, t, attesa: 0, passo: passo) }) {
            var lettera = AttributedString(p.testo)
            lettera.foregroundColor = TestaPolso.grigio(max(lampo, p.luce), p.a)
            riga.append(lettera)
        }
        return Text(riga)
    }

    /// Il nome di turno: l'ultima icona accesa; finite le icone (con la coda della musica, 0,37 s ÷ velocità) SISTEMI.
    private func turno(_ t: Double) -> (nome: String, quando: Double)? {
        let fine: Double = (icone.last?.quando ?? 0) + 0.37 / AvvioOrologio.velocita
        if t >= fine { return (nome: "SISTEMI", quando: fine) }
        return icone.last { t >= $0.quando }
    }

    private func parola(_ riga: String, a: Double, luce: Double) -> some View { Text(riga).foregroundStyle(TestaPolso.grigio(luce, a)) }

    /// Il grigio della riga dei sistemi, verso il bianco quando c'è luce.
    private static func grigio(_ l: Double, _ a: Double) -> Color {
        let r: Double = (190 + 33 * l) / 255, g: Double = (205 + 45 * l) / 255, b: Double = (210 + 45 * l) / 255
        return Color(red: r, green: g, blue: b).opacity((0.55 + 0.4 * l) * a)
    }
}

/// 13.7 · il reattore del polso: si ferma sull'ultimo fotogramma mentre c'è l'ologramma della ruota (è velato all'1,5 %: così
/// l'orologio disegna solo l'ologramma).
private struct ReattorePolso: View {
    @ObservedObject var ruota: RuotaPolso
    let fase: JarvisOrologio.Fase
    var body: some View { ReattoreOrologio(fase: fase, fermo: ruota.vivo) }
}

enum AvvioOrologio {
    static let velocita = 1.15          // il polso è piccolo: +15%, scelto dal signore sul mock (l'iPhone resta a +60%)
    /// L'apertura di un'app sul Watch (lo zoom dall'icona) dura circa mezzo secondo: la sequenza parte quando lo schermo si vede.
    static let attesaApertura = 0.6
    /// La molla di ogni icona, per posto d'accensione: più svelta verso la fine, dove i colpi si avvicinano.
    /// Le prime 11 0,32 s come sull'iPhone; le ultime 9 (sullo scarico della musica; build 23: con SATELLITE, prima 8) 0,14.
    /// 15.0 (12): con APP (25 icone) le prime 15 restano a 0,32 come con 24, la svelta parte sempre dalla 16ª (prima `n - 9`).
    static func molla(_ posto: Int, _ n: Int) -> Double { (posto >= min(n - 9, 15) ? 0.14 : 0.32) / velocita }   // ÷ velocità, come tutto
    /// Una molla con rimbalzo 0,25 raggiunge il 90% della sua misura al 44,5% della durata: lì l'occhio la vede arrivata.
    /// L'icona parte con questo anticipo sul suo colpo, così l'arrivo cade sul beep.
    static func anticipo(_ posto: Int, _ n: Int) -> Double { 0.445 * molla(posto, n) }
    /// La partitura del polso (secondi a velocità normale, nell'ordine d'accensione, da Bea a Supabase): è quella con cui
    /// è montata «avvioorologio». Segue la musica (misurata): le prime 11 da 0 al colpo forte di 2,499 s (passo 250 ms),
    /// poi la pausa (2,6–2,8 s, il respiro), poi le ultime 9 su tutto lo SCARICO (2,885 → 3,724 s, una ogni 105 ms):
    /// Briefing si accende sull'ultimo colpo dello scarico, poi la musica sfuma.
    /// Build 23 (con SATELLITE, 20 icone): le ultime 9 si dividono lo scarico, una ogni 105 ms (la traccia ha un colpo in più).
    /// Build 30 (23 icone: Musica, Impostazioni e Sistemi in testa, scelto dal signore): la traccia è rimontata con 3 colpi in
    /// più prima del colpo forte (le tre battute che lo precedono, ripetute): 14 colpi da 250 ms (0 → 3,249 s), il respiro,
    /// poi lo scarico come prima, spostato di 0,75 s (3,635 → 4,474 s). Verificato sulla traccia: 22 colpi su 22 entro 30 ms.
    static let colpi: [Double] = [0, 0.25, 0.50, 0.75, 1.00, 1.25, 1.499, 1.749, 1.999, 2.249, 2.499, 2.749, 2.999, 3.249,
                                  3.635, 3.740, 3.845, 3.950, 4.054, 4.159, 4.264, 4.369, 4.474,
                                  4.579,   // MARK X: SOCIAL è la 24ª icona: un colpo in più, 105 ms dopo l'ultimo della traccia (stesso passo)
                                  4.684,   // 15.0 (12): APP è la 25ª: un colpo in più, 105 ms dopo (dalla 15.0 (14) il clic è nella traccia)
                                  4.789]   // 15.0 (35): OBIETTIVI è la 26ª icona: un colpo in più, 105 ms dopo (il clic è nella traccia, vedi sotto)
    /// I colpi che la traccia «avvioorologio» ha già dentro: dopo questi il clic lo suona l'app, sullo stesso orologio.
    /// 13 nov · JARVIS II al polso, versione ad hoc: tutti e 24 i click di caricamento sono nella traccia, ognuno sul colpo della sua
    /// icona al campione (anche l'ultima ad accendersi, col click finale che sull'iPhone ha Bea); prima il 24° era il «tick» suonato
    /// dall'app, con un suono diverso e a tempo di Task, non al campione.
    /// 15.0 (14) · APP è la 25ª: il suo clic è nella traccia (copia del 24°, 91,3 ms dopo = 105 ms del polso ÷ 1,15; correlazione 0,999),
    /// non più il «tick» dell'app (il signore: «rifaccio la musica»).
    /// 16.0 (35) (debug, il signore: «il nuovo avvio col timing perfetto come l'altra»): con OBIETTIVI il 26° clic è nella traccia come il 25°
    /// (copia del 25°, 91,312 ms dopo, al campione; −15,8 LUFS e −0,9 dBTP come prima), non il «tick» dell'app.
    static let colpiTraccia = 26
    /// L'ordine d'accensione al polso: dall'ultima icona alla prima (la barra finisce dov'è a riposo).
    static func ordine(_ n: Int) -> [Int] { Array((0..<n).reversed()) }

}

/// La barra in fondo mentre la conversazione si svuota: da 100% a 0%, con le voci della pulizia (come sull'iPhone).
struct BarraSvuotaOrologio: View {
    let inizio: Date
    let colore: Color
    private let voci = ["ARCHIVIO", "PULIZIA", "MEMORIA LIBERA"]

    var body: some View {
        TimelineView(.animation) { ctx in
            let q = min(1, ctx.date.timeIntervalSince(inizio) / 1.13)          // 0,75 + 0,38 s, gli stessi tempi dell'iPhone
            VStack(spacing: 4) {
                HStack {
                    Text(voci[min(2, Int(q * 3))])
                    Spacer()
                    Text("\(Int(((1 - q) * 100).rounded()))%").monospacedDigit()
                }
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .foregroundStyle(colore)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(colore.opacity(0.15))
                        Capsule().fill(colore).frame(width: g.size.width * (1 - q)).shadow(color: colore, radius: 3)
                    }
                }
                .frame(height: 3)
            }
        }
        .allowsHitTesting(false)
    }
}

/// 12.0 (12) · C2: sugli Apple Watch col doppio tocco delle dita (Series 9 e successivi, Ultra 2, watchOS 11) il gesto fa come il
/// tocco sul reattore: ferma JARVIS mentre parla e lo mette in ascolto, senza toccare lo schermo. Sul SE 2 il gesto non c'è:
/// resta il tocco.
private struct DoppioTocco: ViewModifier {
    func body(content: Content) -> some View {
        if #available(watchOS 11.0, *) {
            content.handGestureShortcut(.primaryAction)
        } else {
            content
        }
    }
}

/// La griglia FINE sul polso: scende piano, 3,7 punti al secondo.
private struct GrigliaFinePolso: View {
    let caldo: Bool
    @State private var giu = false
    private static let quadro: CGFloat = 23.56

    var body: some View {
        GeometryReader { g in
            ZStack {
                trama(0).opacity(caldo ? 0 : 1)
                trama(1).opacity(caldo ? 1 : 0)
            }
            .frame(width: g.size.width, height: g.size.height + Self.quadro)
            .offset(y: giu ? 0 : -Self.quadro)
            .animation(giu ? .linear(duration: Double(Self.quadro) / 3.72).repeatForever(autoreverses: false) : nil, value: giu)
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { giu = true }
        .onDisappear { giu = false }
    }

    private func trama(_ calore: Double) -> some View {
        Canvas { gc, size in
            let d = Self.quadro / 4, x0 = (size.width / 2).truncatingRemainder(dividingBy: Self.quadro) - Self.quadro
            var grandi = Path(), piccole = Path()
            var i = 0
            while x0 + CGFloat(i) * d < size.width {
                let x = x0 + CGFloat(i) * d
                if i % 4 == 0 { grandi.addRect(CGRect(x: x, y: 0, width: 1, height: size.height)) } else { piccole.addRect(CGRect(x: x, y: 0, width: 0.5, height: size.height)) }
                i += 1
            }
            i = 0
            while CGFloat(i) * d < size.height {
                let y = CGFloat(i) * d
                if i % 4 == 0 { grandi.addRect(CGRect(x: 0, y: y, width: size.width, height: 1)) } else { piccole.addRect(CGRect(x: 0, y: y, width: size.width, height: 0.5)) }
                i += 1
            }
            gc.fill(piccole, with: .color(ReattoreOrologio.colore(calore, 0.042, schiarisci: 0)))
            gc.fill(grandi, with: .color(ReattoreOrologio.colore(calore, 0.11, schiarisci: 0)))
        }
    }
}
