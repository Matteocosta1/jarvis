import Foundation
import SwiftUI
import Combine
import AVFoundation
import Security
import WatchKit

// MARK: - Impostazioni e portachiavi dell'orologio

enum ImpostazioniOrologio {
    /// Idea B (25 ott): un numero per questa installazione, così il cervello capisce quando orologio e Mac (o iPhone) gli mandano
    /// la stessa frase e fa rispondere uno solo.
    static var idDispositivo: String {
        if let id = UserDefaults.standard.string(forKey: "idDispositivoJarvis"), !id.isEmpty { return id }
        let nuovo = UUID().uuidString
        UserDefaults.standard.set(nuovo, forKey: "idDispositivoJarvis")
        return nuovo
    }
    static let indirizzoPredefinito = "https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis"
    static var indirizzo: String { UserDefaults.standard.string(forKey: "indirizzo") ?? indirizzoPredefinito }
    /// Idea D (25 ott): il cervello sa ricevere la frase come audio insieme alla richiesta della risposta (lo dice la sveglia).
    /// Finché non l'ha detto, l'orologio usa la strada di prima: trascrizione e poi risposta.
    static var giroUnico: Bool { UserDefaults.standard.bool(forKey: "giroUnicoCervello") }
    /// Mentre JARVIS parla, il microfono resta in ascolto: se il signore inizia a parlare, JARVIS tace e lo ascolta.
    static var interruzioneVocale: Bool { UserDefaults.standard.object(forKey: "interruzioneVocaleOrologio") as? Bool ?? true }
}

/// La parola d'ordine arriva dall'iPhone e resta nel portachiavi dell'orologio.
enum PortachiaviOrologio {
    private static let servizio = "it.discosizer.jarvis.token"

    static func leggi() -> String {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: servizio,
                                kSecReturnData as String: true,
                                kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return "" }
        return String(decoding: d, as: UTF8.self)
    }

    static func salva(_ valore: String) {
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: servizio]
        SecItemDelete(base as CFDictionary)
        guard !valore.isEmpty else { return }
        var nuovo = base
        nuovo[kSecValueData as String] = Data(valore.utf8)
        nuovo[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly   // resta su questo dispositivo: non viaggia nei backup
        SecItemAdd(nuovo as CFDictionary, nil)
    }
}

// MARK: - JARVIS sull'orologio

@MainActor
final class JarvisOrologio: NSObject, ObservableObject {
    enum Fase { case attesa, ascolto, elaboro, parlo }

    @Published var fase: Fase = .attesa {
        didSet {
            if fase != oldValue { segnalaUso() }
            if fase != .attesa { SuoniOrologio.sfumaAvvio() }   // 12.0 (14): se ascolta o parla, la voce dell'avvio sfuma
            // build 31: in attesa il microfono resta acceso come sull'iPhone (`apriAttesa`); fuori dall'attesa si chiude
            if fase == .attesa { if oldValue != .attesa { programmaAttesa() } } else { chiudiAttesa() }
        }
    }
    @Published var domanda = ""
    @Published var risposta = ""
    /// Cronologia › Cancella conversazione: la schermata principale chiede conferma e svuota con l'animazione e il suono.
    @Published var svuotaRichiesto = false
    @Published var stato: String?
    @Published var immagini: [FotoOrologio] = []  // immagini della risposta (web, Discogs, Shazam, foto del signore)
    /// Comando vocale: la schermata apre questa sezione. 1 gen 2027, come sull'iPhone: la schermata guarda il conto delle richieste. Prima guardava la
    /// sezione e la azzerava: saltato un cambio da SwiftUI, quella sezione non si apriva più nemmeno richiedendola.
    var repartoRichiesto: Reparto? { didSet { if repartoRichiesto != nil { richieste += 1 } } }
    /// build 22: comando a frase esatta, la schermata nuova da aprire
    var polsoRichiesto: SchermataPolso? { didSet { if polsoRichiesto != nil { richieste += 1 } } }
    @Published private(set) var richieste = 0
    /// La risposta come arriva dal cervello, toni compresi («[whispers]»): serve alla voce; a schermo e in cronologia va senza.
    private var rispostaGrezza = ""

    @Published private(set) var storia: [[String: String]] = [] { didSet { salvaStoria() } }   // ultimi scambi, solo testo
    private var compito: Task<Void, Never>?
    private let sintesi = AVSpeechSynthesizer()
    /// L'avviso detto mentre lavora («la linea fa i capricci»): sintesi a parte, senza delegato. Prima usava `sintesi`, e la sua
    /// fine (`didFinish` → `voceFinita`) faceva passare la coda alla frase dopo mentre la frase della risposta stava suonando.
    private let sintesiInciso = AVSpeechSynthesizer()
    private var lettore: AVAudioPlayer?
    private var turnoVoce = 0                         // ogni risposta detta ha il suo numero
    private var registratore: AVAudioRecorder?
    private var timerAscolto: Timer?
    private var parlatoRilevato = false
    private var silenzioDa: Date?
    private var livello: Float?                       // livello del microfono, smussato
    private var fondo: Float?                         // rumore di fondo della stanza
    private var inizioAscolto = Date()
    private var automatico = false                    // ascolto partito da solo (fine avvio, dopo una risposta): se tace, si chiude in silenzio
    private var riascolta = false                     // detta la risposta, riascolta da solo
    private var ascoltaDopoNotifica = false           // 15.0 (16) · issue 42: detta la notifica toccata, ascolta la risposta
    /// La domanda che il signore ha interrotto (toccando o parlando mentre JARVIS pensava o parlava, anche solo per «muto»):
    /// la prossima frase detta a voce la completa, come sull'iPhone (22 ott, chiesto dal signore).
    private var daUnire: String?
    private var quandoDaUnire = Date.distantPast      // l'interruzione vale due minuti (deciso dal signore, 24 ott), come sull'iPhone
    private var inCorso: String?                      // la domanda a cui sta rispondendo adesso (nil: risposta finita, annuncio, errore)
    /// Revisione del dialogo (24 ott), come sull'iPhone: le frasi della risposta dette per intero (H2) e se la risposta è già
    /// nella cronologia (arrivata tutta): se il signore interrompe, nella cronologia resta il punto esatto in cui l'ha fermato.
    private var dettoFinora = ""
    private var rispostaInStoria = false
    /// «Aspetta» e poi silenzio: dopo 5 secondi «Mi dica, Sir» e lo ascolta ancora; se tace, torna in attesa (deciso dal signore).
    /// 12 nov (P6, come l'iPhone): `fraseAMeta`, il cervello ha detto che la frase era rimasta a metà: se tace, JARVIS chiede il
    /// pezzo che manca, sul punto («Cosa gli ha detto, Sir?»).
    private enum DopoAspetta { case no, aspetta, miDica, fraseAMeta }
    private var dopoAspetta = DopoAspetta.no
    /// 12 nov (P6): la prossima domanda è la frase a metà rimandata (il cervello sa che il signore si è fermato lì); `dopoAspettoTurno`
    /// vale per la richiesta in corso (anche se riparte per la parola d'ordine)
    private var dopoAspettoProssimo = false
    private var dopoAspettoTurno = false
    /// 12 nov (P5, come l'iPhone): la frase l'ha presa l'ascolto in attesa (senza tocco): se non era per JARVIS, il cervello tace
    private var liberaProssima = false
    private var liberaTurno = false
    /// 12 nov (P5): domanda, risposta e immagini a schermo prima della frase presa in attesa: se non era per JARVIS, tornano quelle
    private var schermoPrima: (domanda: String, risposta: String, immagini: [FotoOrologio])?
    /// 12.0 (10), come l'iPhone: la frase su cui JARVIS ha appena taciuto. Per 8 secondi (deciso dal signore) «Jarvis?», «ci sei?»,
    /// «dico a te» vogliono dire che era per lui. `recuperoProssimo`/`recuperoTurno`: «nome» (l'ha detto chiaro) o «libero» (ha
    /// insistito senza nome: decide il cervello); `baseRecupero`: la frase taciuta, se il recupero libero viene taciuto di nuovo.
    private var fraseTaciuta: (testo: String, quando: Date)?
    private var recuperoProssimo: String?
    private var recuperoTurno: String?
    private var baseRecupero: String?
    /// 12.0 (10): la risposta interrotta (tocco, voce, telefonata), per «dicevi?», «continua pure»: vale due minuti, come
    /// l'interruzione; `suDomanda`: si era fermato su una sua domanda (allora «vai», «prego» sono la risposta del signore)
    private var ripresa: (s: RispostaSospesa, quando: Date, suDomanda: Bool)?
    /// 12.0 (10): il «Dicevo…» davanti alla ripresa dopo una pausa lunga: non è della risposta (non conta in `dettoFinora`)
    private var attaccoRipresa: String?
    /// 12.0 (10): quando è finita l'ultima risposta e quando ha cominciato la frase del signore (al cervello: «dopo_risposta_s»)
    private var fineUltimaRisposta: Date?
    private var inizioUltimaFrase: Date?
    /// 12 nov (A1, come l'iPhone): la frase su cui il cervello ha detto che il signore non aveva finito; la prossima frase detta
    /// a voce (entro due minuti) la continua e partono insieme
    private var fraseIncompleta: (testo: String, quando: Date)?
    private var fraseIncompletaValida: String? {
        guard let f = fraseIncompleta, Date().timeIntervalSince(f.quando) < 120 else { return nil }
        return f.testo
    }
    private var fineVoce = Date.distantPast            // quando il signore ha smesso di parlare (l'ultima frase)
    private var limiteInizio: TimeInterval = 7         // quanto aspettare che cominci a parlare
    private var voceSentita: TimeInterval = 0          // M7: quanti secondi di voce nella frase (decide la pausa di fine frase)
    /// 12 nov (il dialogo nuovo al polso, come l'iPhone dell'11 nov): «ascoltami» o «fammi finire» detto da solo → l'ascolto dopo
    /// aspetta almeno 3,5 s di silenzio e lo lascia parlare fino a 90 s. Al polso le parole arrivano solo a frase finita
    /// (le trascrive il cervello), quindi vale per l'ascolto DOPO, non dentro la stessa frase.
    private var ascoltoLungo = false
    private var ascoltoLungoProssimo = false
    /// M7: la frase con cui il signore interrompe è registrata insieme alla voce di JARVIS: queste parole poi si tolgono.
    private var ecoDaTogliere: String?
    private var ecoMonitor = ""                        // quello che JARVIS ha detto da quando l'orecchio registra
    /// M7: per 2 secondi dopo la domanda il microfono resta aperto per un'aggiunta («…e anche domani»), come sull'iPhone.
    private var ultimaTrascrizione: Task<TrascrittoOrologio, Never>?
    private var primaParte: Task<TrascrittoOrologio, Never>?   // la frase di prima, se quella che sta dicendo è la sua aggiunta
    private var aggiunta: AVAudioRecorder?
    private var timerAggiunta: Timer?
    private var inizioAggiunta = Date()
    private var colpiAggiunta = 0
    private var livelloAggiunta: Float?
    private var fondoAggiunta: Float = -60
    /// 26 ott sera: l'ascolto è partito da solo in attesa (non toccando il reattore): si conferma con le parole prima di reagire.
    private var daAttesa = false
    private var provaSilenziosa: UUID?
    /// 26 ott sera (deciso dal signore): sentita una voce nei 2 secondi dopo la domanda, l'orologio la registra IN SILENZIO
    /// (niente bip, niente «Trascrivo», la domanda va avanti) finché il signore tace; poi la trascrive. Solo se ci sono parole
    /// vere ferma la domanda e la unisce all'aggiunta. Prima un rumore bastava a fermare tutto: bip, «Trascrivo» e 0 caratteri.
    private var aggiuntaMuta = false
    private var silenzioMuto: Date?
    private var voceMuta: TimeInterval = 0
    // 25 ott (build 30), «ascolto, trascrivo» di continuo anche senza parlare: il rumore della stanza passava per la sua voce
    // (bastava un picco di 0,2 s sopra fondo+9, minimo -50 dB) e l'aggiunta dopo ogni frase si riapriva da sola all'infinito,
    // anche con l'app in sottofondo. Ora: per cominciare servono 0,4 s di voce di fila; la soglia tiene conto di quanto forte
    // parla davvero il signore (imparato dalle frasi trascritte con parole vere); l'aggiunta non si riapre dopo un'aggiunta;
    // fuori dallo schermo (polso giù, altra app) niente ascolti da soli.
    private var primoPiano = true                      // la schermata di JARVIS è attiva
    private var tickVoce = 0                           // controlli di fila (0,2 s l'uno) sopra la soglia
    private var sommaVoce: Float = 0                   // il livello della sua voce in questa frase (somma e conteggio)
    private var contaVoce = 0
    private var livelloUltimaFrase: Float?             // da imparare solo se la trascrizione ha parole vere
    private var ascoltoDaAggiunta = false              // l'ascolto in corso è il seguito di un'aggiunta: dopo, niente altra aggiunta
    // Build 31 (25 ott, chiesto dal signore: «come l'iPhone»): in attesa il microfono resta acceso, JARVIS sembra in attesa
    // e quando il signore ricomincia a parlare lo prende dalla prima parola (lo stesso registratore continua come ascolto).
    // Solo con la schermata principale davanti e il polso alzato; mai con il microfono spento a mano o «Riascolto» spento.
    private var attesaRec: AVAudioRecorder?
    private var timerAttesa: Timer?
    private var inizioAttesa = Date()
    private var livelloAttesa: Float?
    private var fondoAttesa: Float?
    private var colpiAttesa = 0
    private var attesaProgrammata: Task<Void, Never>?
    private var avvioFinito = false                    // l'attesa col microfono parte solo finita la musica d'avvio
    /// La schermata principale di JARVIS è quella davanti (nessuna sezione aperta): la imposta `VistaOrologio`.
    var principaleVisibile = true {
        didSet { if principaleVisibile { programmaAttesa() } else { chiudiAttesa() } }
    }
    /// 5 nov (il signore: «mentre scorro le icone JARVIS si illumina di arancio e cerca di ascoltare: il microfono va spento
    /// mentre le icone sono in rotazione, fino alla scelta»): la ruota delle icone è viva (la imposta `VistaOrologio`). Intanto
    /// niente attesa col microfono (gli scatti e i click della ruota sembravano la sua voce); si riapre quando la ruota si spegne.
    var iconeInMoto = false {
        didSet {
            guard iconeInMoto != oldValue else { return }
            if iconeInMoto { chiudiAttesa() } else { programmaAttesa() }
        }
    }
    /// Quanto forte arriva di solito la voce del signore al microfono del polso (dB), imparato dalle sue frasi vere.
    private static var voceNota: Float? {
        get { UserDefaults.standard.object(forKey: "voceNotaOrologio") as? Float }
        set { UserDefaults.standard.set(newValue, forKey: "voceNotaOrologio") }
    }
    /// La soglia della voce: sopra il rumore di fondo (+`margine`), mai sotto -50 dB, e non più di 18 dB sotto la sua voce
    /// abituale (al massimo -35 dB, così una voce imparata male non lo rende sordo).
    private func sogliaVoce(fondo f: Float, margine: Float) -> Float {
        var s = max(f + margine, -50)
        if let v = Self.voceNota { s = max(s, min(v - 18, -35)) }
        return s
    }
    /// La frase appena trascritta ha parole vere: il livello a cui l'ha detta diventa (in media) la sua voce abituale.
    private func imparaVoce(_ testo: String) {
        defer { livelloUltimaFrase = nil }
        guard let l = livelloUltimaFrase, l > -50 else { return }
        let parole = testo.split(whereSeparator: { !$0.isLetter }).count
        guard parole >= 2, !JarvisOrologio.soloRumore(testo) else { return }
        Self.voceNota = Self.voceNota.map { $0 * 0.7 + l * 0.3 } ?? l
    }
    private var timerUso: Timer?
    // Orecchio mentre JARVIS parla: un secondo registratore che misura solo il volume, per capire se il signore sta parlando
    private var monitor: AVAudioRecorder?
    private var timerMonitor: Timer?
    private var inizioParlato = Date()
    // quanto forte si sente JARVIS stesso dall'altoparlante: il microfono negli ultimi 15 controlli (3 secondi della sua voce) in cui
    // JARVIS parlava a voce piena e si sentiva solo lui. 13 nov, prova dei tre punti: prima era il più forte del primo secondo, fisso
    // per tutta la risposta. Si contano i controlli, non i secondi: una pausa lunga fra due frasi non svuota il riferimento
    private var ecoSentita: [Float] = []
    private var fondoPolso: Float = 0                  // il livello più basso sentito in questa risposta: la stanza
    private var colpiVoce = 0
    // 14 nov (il signore: «una persona interrotta si zittisce e ascolta; la voce non scende come un computer»): la pausa mentre il
    // signore comincia a parlare (prima la voce scendeva al 40% al primo segnale)
    private var fermoDa: Date?
    private var fraseInPausa: AVAudioPlayer?          // la frase fermata a metà (solo se stava suonando davvero)
    private var silenziVoce = 0
    // Voce a frasi: la prima frase si dice mentre il resto della risposta sta ancora arrivando
    private var bufferFrase = ""
    private var frasiVoce: [String] = []   // le frasi della risposta già mandate alla voce (punto 4: il «prima» della frase dopo)
    private var codaVoce: [(testo: String, audio: Task<Data?, Never>)] = []
    private var lettoreCoda: Task<Void, Never>?
    private var flussoAperto = false                   // il cervello sta ancora scrivendo
    private var giaParlato = false                     // almeno una frase di questa risposta è già partita
    private var fineFrase: CheckedContinuation<Void, Never>?
    private var fraseInVoce = false                    // una frase della coda si sta scaricando o dicendo
    private var orecchioSospeso = false                // Shazam ascolta la musica: niente orecchio per le interruzioni
    /// Idea A e B (25 ott): la domanda in corso è stata detta a voce (non un tasto): il cervello lo sa, e se anche un altro
    /// dispositivo l'ha sentita risponde uno solo.
    private var domandaAVoce = false
    /// Idea D: la frase partita col giro unico, la cui trascrizione arriva dentro la risposta (nil: strada di prima).
    private var canaleUnico: CanaleUnico?
    /// Difetto 3 (controllo del 25 ott): la risposta com'era quando il volume l'ha fermata. Se poi nella registrazione non c'è
    /// nessuna sua parola (una tosse, una porta, una risata vicino), JARVIS riprende da lì invece di dire «Non ho capito».
    private struct RispostaSospesa {
        let domanda: String                            // la domanda a cui stava rispondendo
        let completa: String?                          // la risposta intera, se era già arrivata tutta (senza i toni)
        let detto: String                              // le frasi già dette per intero
        let storia: [[String: String]]                 // la cronologia prima del segno d'interruzione
    }
    private var sospesa: RispostaSospesa?

    override init() {
        super.init()
        sintesi.delegate = self
        if let d = UserDefaults.standard.data(forKey: "storiaOrologio"),
           let s = try? JSONDecoder().decode([[String: String]].self, from: d) { storia = s }
        if let ultima = storia.last, ultima["role"] == "assistant" { risposta = ultima["content"] ?? "" }
        if storia.count >= 2, let d = storia[storia.count - 2]["content"], storia[storia.count - 2]["role"] == "user" { domanda = d }
        SuoniOrologio.jarvis = self                  // decisione 37: i suoni del polso sanno quando l'audio è di JARVIS
        JarvisOrologio.corrente = self               // 15.0 (16) · issue 42: la notifica toccata lo trova qui
        // Decisione 38b (24 ott), come sull'iPhone (Jarvis 2.swift, `audioInterrotto`): una telefonata, Siri, un allarme si
        // prendono l'audio. Prima al polso nessuno lo sentiva: il lettore si fermava senza dire «finito» e JARVIS restava
        // «parlo» per sempre (fino a un tocco), oppure l'ascolto restava aperto su un microfono muto.
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            let tipo = (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init(rawValue:))
            guard let tipo else { return }
            Task { @MainActor [weak self] in self?.audioInterrotto(iniziato: tipo == .began) }
        }
    }

    /// Decisione 38b: l'audio dell'orologio è stato preso da altro (telefonata, Siri, un allarme) o restituito. Come sull'iPhone:
    /// mentre pensa o parla si ferma come se l'avesse interrotto il signore (poi «continua» o «dicevi?» riprende da lì);
    /// mentre ascolta, l'ascolto si chiude senza mandare niente. A chiamata finita non c'è niente da riaccendere: al polso non
    /// c'è il «Jarvis» in attesa dell'iPhone, e il prossimo tocco (o la complicazione) riapre l'audio da capo.
    private func audioInterrotto(iniziato: Bool) {
        guard iniziato else { programmaAttesa(); return }   // build 31: finita la telefonata (o Siri) torna in ascolto d'attesa
        chiudiAttesa()
        switch fase {
        case .parlo, .elaboro:
            segnaInterruzione()
            ferma()                                      // anche Shazam, se stava ascoltando la musica (decisione 38c)
        case .ascolto:
            dopoAspetta = .no                            // come `fermaAscolto(invia: false)` dell'iPhone: niente «Mi dica, Sir» dopo
            primaParte = nil                             // la frase di prima non parte con un'aggiunta che non c'è più
            fraseIncompleta = nil                        // 12 nov (E12): né il seguito di una frase rimasta a metà
            ferma()
        case .attesa:
            break
        }
        chiudiAggiunta(spegniAudio: false)               // anche il microfono dell'aggiunta: l'audio adesso è della telefonata
    }

    private func salvaStoria() {
        if let d = try? JSONEncoder().encode(storia) { UserDefaults.standard.set(d, forKey: "storiaOrologio") }
    }

    /// Decisione del signore (24 ott, M8): mentre il signore usa l'orologio, l'iPhone per 10 secondi non prende le frasi senza
    /// «Jarvis» (sentirebbe la domanda fatta al polso o la voce dell'orologio e risponderebbe anche lui). L'orologio glielo dice
    /// a ogni cambio di fase, ogni 4 secondi mentre ascolta, pensa o parla, e quando ha finito (i 10 secondi contano da lì).
    private func segnalaUso() {
        PonteOrologio.condiviso.segnalaUso(forza: fase == .attesa)
        if fase == .attesa {
            timerUso?.invalidate()
            timerUso = nil
        } else if timerUso == nil {
            timerUso = Timer.vivo(withTimeInterval: 4, repeats: true) { _ in
                Task { @MainActor in PonteOrologio.condiviso.segnalaUso() }
            }
        }
    }

    /// Cancella la conversazione sull'orologio. Memoria e note di JARVIS restano nel cervello.
    func cancellaConversazione() {
        ferma()
        daUnire = nil
        inCorso = nil
        rispostaInStoria = false
        dopoAspetta = .no
        fraseIncompleta = nil                            // 12 nov (E12)
        schermoPrima = nil
        fraseTaciuta = nil                               // 12.0 (10)
        ripresa = nil
        storia = []
        domanda = ""
        risposta = ""
        immagini = []
    }

    // MARK: Interazione

    func controllaCollegamento() {
        let indirizzo = ImpostazioniOrologio.indirizzo
        let gia = PortachiaviOrologio.leggi()
        // idea D: il cervello si sveglia (come sull'iPhone) e dice se sa ricevere la frase come audio insieme alla risposta
        if !gia.isEmpty { Task { await JarvisOrologio.riscalda(token: gia, indirizzo: indirizzo) } }
        guard gia.isEmpty else { return }
        stato = "Mi collego all'iPhone…"
        Task {
            let ok = await PonteOrologio.condiviso.chiediToken()
            if ok { await JarvisOrologio.riscalda(token: PortachiaviOrologio.leggi(), indirizzo: indirizzo) }
            if fase == .attesa { stato = ok ? nil : "Apra JARVIS sull'iPhone vicino a me, Sir: così ricevo la parola d'ordine." }
        }
    }

    // MARK: Sottovoce («sbatti, …»): come sull'iPhone, risponde a voce bassissima per 10 minuti; «voce normale» torna come prima
    private var sottovoceFino = Date.distantPast
    /// Build 30: il volume della voce scelto in IMPOSTAZIONI (20–100%, di base 100%); sottovoce resta appena udibile.
    private var volumeVoce: Float {
        Date() < sottovoceFino ? 0.05 : Float(UserDefaults.standard.object(forKey: ImpostazioniPolso.volume) as? Double ?? 1)
    }
    /// Build 30, IMPOSTAZIONI: sottovoce acceso a mano vale 10 minuti, come «piano» detto a voce.
    var sottovoce: Bool {
        get { Date() < sottovoceFino }
        set { sottovoceFino = newValue ? Date().addingTimeInterval(600) : .distantPast }
    }

    /// Revisione del dialogo (24 ott, M1): la stessa regola dell'iPhone (`Dialogo.volume`): «qual è il piano per stasera?» e
    /// «ma è una voce normale?» sono domande, non ordini.
    private func togliSbatti(_ frase: String) -> String {
        let (resto, cambio) = Dialogo.volume(frase)
        switch cambio {
        case .normale?: sottovoceFino = .distantPast; return ""
        case .sottovoce?: sottovoceFino = Date().addingTimeInterval(600); return resto
        case nil: return frase
        }
    }

    /// `aVoce`: la frase detta a voce (e non scritta o da un tasto): se prima l'aveva interrotto, completa la domanda di prima.
    func chiedi(_ grezzo: String, aVoce: Bool = false) {
        var testo = togliSbatti(grezzo.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !testo.isEmpty else {
            stato = Date() < sottovoceFino ? "🤫 Sottovoce" : nil
            if fase == .elaboro { compito = nil; fase = .attesa }   // solo «piano» o «voce normale»: prima restava a «pensare»
            return
        }
        if Self.eSoloSilenzio(testo) {                          // «muto», «stop», «basta», «zitto», «Jarvis, basta»: tace e resta in attesa
            if fase == .elaboro || fase == .parlo { segnaInterruzione() }
            fraseIncompleta = nil                               // 12 nov (E12): zittito, la frase rimasta a metà non si riprende
            ferma()
            return
        }
        // 12.0 (10), come l'iPhone: «Jarvis?», «ci sei?», «dico a te» entro 8 secondi dalla frase su cui ha taciuto: era per lui.
        // Detto col nome (o dopo un tocco) JARVIS risponde a quella; senza nome la frase di prima e il richiamo vanno insieme al
        // cervello, che decide (poteva parlare ancora con l'altra persona)
        var recuperoQui = false
        if aVoce, let t = fraseTaciutaValida(), let parere = FineFrase.richiamoDopoSilenzio(testo) {
            let certo = !liberaProssima || FineFrase.haNome(testo)
            testo = certo ? (parere.isEmpty ? t.testo : t.testo + " … " + parere) : t.testo + " … " + testo
            baseRecupero = certo ? nil : t.testo
            recuperoProssimo = certo ? "nome" : "libero"
            if certo { liberaProssima = false }
            fraseTaciuta = nil
            recuperoQui = true
        } else {
            fraseTaciuta = nil                                  // una frase nuova: quella taciuta non si rivendica più
            baseRecupero = nil
        }
        // 12.0 (10): «dicevi?», «continua pure», «scusa, vai avanti»: JARVIS finisce la SUA frase, dal punto esatto (deciso dal signore)
        if aVoce, !recuperoQui, let r = ripresaValida(), FineFrase.chiedeDiContinuare(testo, dopoDomanda: r.suDomanda, libera: liberaProssima) {
            ripresa = nil
            liberaProssima = false
            riprendiRisposta(r.s, chiesta: true, attacco: Date().timeIntervalSince(r.quando) > 4)
            return
        }
        // l'interruzione vale due minuti (deciso dal signore, 24 ott): dopo, la frase è una domanda nuova
        let prima = aVoce && Date().timeIntervalSince(quandoDaUnire) < Dialogo.validitaInterruzione ? daUnire : nil
        daUnire = nil
        // solo «aspetta», «ascoltami»: lo riascolto, la frase vera arriva adesso. Come sull'iPhone (`instrada`) vale sempre,
        // non solo dopo un'interruzione: prima, detto al microfono che si riapre dopo la risposta, andava al cervello come domanda.
        if aVoce, Seguito.soloAspetta(testo) || JarvisOrologio.soloLasciamiFinire(testo) {
            daUnire = prima                                     // se l'aveva interrotto, la domanda interrotta resta da completare
            ferma()
            // 12 nov: «ascoltami», «fammi finire», «lasciami parlare»: l'ascolto che parte adesso è quello lungo
            let t = testo.lowercased()
            if t.contains("ascolt") || JarvisOrologio.soloLasciamiFinire(testo) { ascoltoLungoProssimo = true }
            // se tace: «Mi dica, Sir» 5 secondi dopo che ha smesso di parlare (fine frase e trascrizione sono già passate)
            let limite = max(1.5, Dialogo.silenzioDopoAspetta - Date().timeIntervalSince(fineVoce))
            Task { await self.ascolta(limiteInizio: limite, aspetta: .aspetta) }
            return
        }
        dopoAspetta = .no
        ripresa = nil                                           // 12.0 (10): una domanda vera: la risposta interrotta resta lì
        // 12 nov (A1): il seguito della frase rimasta a metà: partono insieme, come una frase sola
        if aVoce, let inc = fraseIncompletaValida { testo = inc + " " + testo }
        fraseIncompleta = nil
        ferma()
        // l'aveva interrotto: come sull'iPhone decide il cervello, che vede la domanda interrotta e la frase nuova.
        // M7: la nota sta in testa al messaggio, come sull'iPhone (il cervello la riconosce lì); la domanda interrotta resta
        // al suo posto nella cronologia, con la risposta per quanto l'aveva sentita.
        var perCervello: String?
        if let prima { perCervello = JarvisOrologio.notaInterruzione(prima) + testo }
        schermoPrima = (domanda: domanda, risposta: risposta, immagini: immagini)
        dialogoSegna(testo)                                      // 13.0: la fretta delle frasi secche, niente congedo in arrivo
        domanda = testo
        risposta = ""
        rispostaGrezza = ""
        immagini = []
        stato = nil
        fase = .elaboro
        rispostaInStoria = false
        // una domanda di prima rimasta senza risposta (un errore, «Stop») non resta; quella interrotta sì
        if storia.last?["role"] == "user", prima == nil { storia.removeLast() }
        storia.append(JarvisOrologio.battuta("user", perCervello ?? testo))
        inCorso = testo
        storia = Array(storia.suffix(20))                  // 12 nov: 20 battute (prima 12); quelle vecchie le esclude il cervello
        while storia.first?["role"] == "assistant" { storia.removeFirst() }   // la cronologia deve iniziare con l'utente
        domandaAVoce = aVoce
        dopoAspettoTurno = dopoAspettoProssimo && aVoce    // 12 nov (P6): la frase a metà rimandata
        dopoAspettoProssimo = false
        liberaTurno = liberaProssima && aVoce              // 12 nov (P5): presa dall'ascolto in attesa
        liberaProssima = false
        recuperoTurno = recuperoProssimo                   // 12.0 (10)
        recuperoProssimo = nil
        compito = Task { await self.turno(nuovoTentativo: true) }
    }

    /// 12 nov (P6, come l'iPhone): la frase era rimasta a metà («Gli ho detto che…») e il signore tace. Come una persona, JARVIS
    /// chiede il pezzo che manca, sul punto («Cosa gli ha detto, Sir?»): la frase riparte uguale, col segno che si è fermato lì.
    private func rispondiAFraseAMeta() {
        dopoAspetta = .no
        guard let frase = fraseIncompletaValida else { return }
        fraseIncompleta = nil
        dopoAspettoProssimo = true
        chiedi(frase, aVoce: true)
    }

    /// 12 nov (P5, come l'iPhone): la frase presa dall'ascolto in attesa non era per JARVIS (parlava con un'altra persona, al
    /// telefono, alla TV). Come una persona, non dice niente: la frase esce dalla cronologia, sullo schermo torna quello di prima
    /// e l'orologio torna in attesa, in silenzio.
    private func silenzioDalCervello() {
        // 12.0 (10): la frase resta in memoria 8 secondi (deciso dal signore): se lui la rivendica, JARVIS risponde a quella
        let taciuta = baseRecupero ?? domanda
        if !taciuta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { fraseTaciuta = (taciuta, Date()) }
        baseRecupero = nil
        if storia.last?["role"] == "user" { storia.removeLast() }
        if let s = schermoPrima { domanda = s.domanda; risposta = s.risposta; immagini = s.immagini } else { domanda = "" }
        schermoPrima = nil
        inCorso = nil
        flussoAperto = false
        tornaInAttesaMuto()
    }

    /// 12.0 (10): la frase taciuta, se il signore ha cominciato a parlare entro 8 secondi dal silenzio di JARVIS.
    private func fraseTaciutaValida() -> (testo: String, quando: Date)? {
        guard let t = fraseTaciuta else { return nil }
        let inizio = inizioUltimaFrase ?? Date()
        guard inizio.timeIntervalSince(t.quando) < FineFrase.memoriaSilenzio, Date().timeIntervalSince(t.quando) < 60 else {
            fraseTaciuta = nil
            return nil
        }
        return t
    }

    /// 12.0 (10): la risposta interrotta, se l'interruzione vale ancora (due minuti).
    private func ripresaValida() -> (s: RispostaSospesa, quando: Date, suDomanda: Bool)? {
        guard let r = ripresa, Date().timeIntervalSince(r.quando) < Dialogo.validitaInterruzione else { ripresa = nil; return nil }
        return r
    }

    /// 12 nov: «fammi finire», «lasciami parlare», «non interrompermi» detti da soli (al massimo 6 parole).
    nonisolated static func soloLasciamiFinire(_ frase: String) -> Bool {
        let parole = frase.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased()
            .components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        guard !parole.isEmpty, parole.count <= 6 else { return false }
        let t = " " + parole.joined(separator: " ") + " "
        return [" fammi finire ", " lasciami finire ", " fammi parlare ", " lasciami parlare ", " non interrompermi "].contains { t.contains($0) }
    }

    /// 12 nov (come l'iPhone dell'11 nov, il caso Pierpaolo): ogni battuta porta il momento in cui è stata detta («quando», in
    /// millisecondi). Il cervello mette giorno e ora davanti alle frasi di prima e lascia fuori quelle di più di 8 ore fa.
    /// Le battute salvate prima di oggi non l'hanno: il cervello le tratta come prima.
    nonisolated static func battuta(_ ruolo: String, _ testo: String) -> [String: String] {
        ["role": ruolo, "content": testo, "quando": String(Int64(Date().timeIntervalSince1970 * 1000))]
    }

    /// La nota che va davanti alla frase quando il signore aveva interrotto la risposta a `prima` (il cervello la riconosce lì).
    nonisolated static func notaInterruzione(_ prima: String) -> String {
        "(ti ho interrotto mentre rispondevi a «\(prima)». Se questa frase completa, corregge o aggiunge qualcosa a quella richiesta, rispondi tenendo conto di tutte e due insieme; se è una domanda nuova, rispondi solo a questa, senza riprendere la risposta interrotta) "
    }

    /// Come sull'iPhone: la frase è solo un ordine di silenzio.
    nonisolated static func eSoloSilenzio(_ frase: String) -> Bool {
        let parole = frase.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        guard !parole.isEmpty, parole.count <= 6 else { return false }
        let silenzio: Set<String> = ["muto", "muta", "zitto", "zitta", "basta", "stop", "fermati", "fermo", "silenzio", "taci", "shh", "sst"]
        let contorno: Set<String> = ["ok", "okay", "ehi", "hey", "dai", "adesso", "ora", "per", "favore", "stai", "sta", "fai", "e", "ho", "detto",
                                     "grazie", "va", "bene", "così", "cosi", "un", "attimo", "aspetta", "mettiti", "in", "attesa", "please"]
        let nomi = FineFrase.nomiJarvis                    // 12.0 (10): la lista dell'iPhone
        guard parole.contains(where: { silenzio.contains($0) }) else { return false }
        return parole.allSatisfy { p in silenzio.contains(p) || contorno.contains(p) || nomi.contains(where: { p.hasPrefix($0) }) }
    }

    func ferma() {
        sospesa = nil                                  // difetto 3: fermato davvero, niente da riprendere
        inCorso = nil                                  // fermato: quello che dice dopo non è più «la risposta in corso»
        riascolta = false
        compito?.cancel()
        compito = nil
        chiudiMicrofono()
        zittisci()
        stato = nil
        fase = .attesa
    }

    func ripeti() {
        guard !risposta.isEmpty else { return }
        parla(risposta)
    }

    // MARK: Ascolto col reattore: tocco, parlo, si ferma da solo quando taccio (o al secondo tocco)

    /// Ricorda la domanda che il signore sta interrompendo: quello che dirà adesso la completa.
    private func segnaInterruzione() {
        guard let d = inCorso else { return }           // solo una risposta in corso: non un annuncio, un errore o una risposta già finita
        // 12.0 (10): la risposta com'era, per «dicevi?» (la cronologia sotto cambia col punto del taglio)
        let completa: String? = rispostaInStoria && storia.last?["role"] == "assistant" ? storia.last?["content"] : nil
        let s = RispostaSospesa(domanda: d, completa: completa, detto: dettoFinora, storia: storia)
        let ultimaDetta = TagVoce.togli(dettoFinora).trimmingCharacters(in: .whitespacesAndNewlines)
        ripresa = (s, Date(), JarvisOrologio.stavaChiedendo(s) || ultimaDetta.hasSuffix("?"))
        daUnire = d
        quandoDaUnire = Date()
        // H2/M7: nella cronologia la risposta resta per quello che il signore ha sentito davvero, col punto del taglio
        // (prima restava tutta, come se l'avesse sentita, oppure non restava niente se era ancora in arrivo)
        if rispostaInStoria, storia.last?["role"] == "assistant" {
            storia[storia.count - 1]["content"] = Dialogo.rispostaInterrotta(storia[storia.count - 1]["content"] ?? "", detto: dettoFinora)
        } else if !risposta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, storia.last?["role"] == "user" {
            storia.append(JarvisOrologio.battuta("assistant", Dialogo.rispostaInterrotta(risposta, detto: dettoFinora)))
        }
        rispostaInStoria = false
    }

    /// SPENTO: il microfono è sordo davvero (niente orecchio dell'attesa). Dal 13.7, come sull'iPhone, ci si arriva con la pressione
    /// lunga sul reattore (prima col tocco); il tocco lo riaccende e ascolta subito. Riaprendo l'app riparte acceso.
    @Published var micSpento = false {
        didSet { if micSpento { chiudiAttesa() } else if fase == .attesa { programmaAttesa() } }   // build 31
    }
    /// 13.7 (il signore: «le modalità riservato e spento (con pressione lunga del dito)… anche su Apple Watch»), come l'iPhone del
    /// 9 nov: RISERVATO, scelto col tocco sul reattore in attesa. L'orecchio dell'attesa resta aperto ma va avanti solo una frase con
    /// «Jarvis»; niente congedo da solo. Un altro tocco torna IN ATTESA. Riaprendo l'app riparte IN ATTESA.
    @Published var riservato = false
    /// La pressione lunga: il dito che si alza dopo non è un tocco (vale per il rilascio che segue, al massimo 3 s, una volta sola).
    private var rilascioDaIgnorare: Date?

    /// Lo stato sotto le icone: IN ATTESA, RISERVATO, SPENTO (in attesa); LA ASCOLTO, ELABORO, PARLO (le parole dell'iPhone).
    var etichettaFase: String {
        switch fase {
        case .attesa: return micSpento ? "SPENTO" : (riservato ? "RISERVATO" : "IN ATTESA")
        case .ascolto: return "LA ASCOLTO"
        case .elaboro: return "ELABORO"
        case .parlo: return "PARLO"
        }
    }

    /// 13.7 · la pressione lunga sul reattore (0,6 s, come l'iPhone): SPENTO. Vero se l'ha spento adesso (la vista vibra e suona).
    /// Durante la sequenza d'avvio no: lì il microfono è già chiuso e il tocco serve a parlare subito.
    @discardableResult func spegniMicrofono() -> Bool {
        guard fase == .attesa, avvioFinito else { return false }
        rilascioDaIgnorare = Date()                          // anche se era già spento: il rilascio non lo riaccende
        guard !micSpento else { return false }
        riservato = false
        micSpento = true
        return true
    }

    func toccaReattore() {
        switch fase {
        case .attesa:
            // 13 nov (avvio SFUMATA): durante la sequenza d'avvio il microfono è chiuso. Il tocco vuol dire «voglio parlare»: la voce
            // dell'avvio sfuma a icone finite e JARVIS ascolta subito dopo (`ascoltaDopoAvvio`). Prima il tocco spegneva il microfono
            // (SPENTO) e la voce andava avanti fino in fondo: a fine avvio niente ascolto
            if !avvioFinito {
                micSpento = false
                ascoltoDaAvvio = true
                toccoDuranteAvvio = true                     // 14 nov: solo il tocco sul reattore accorcia la voce dell'avvio
                SuoniOrologio.sfumaAvvio()
                return
            }
            if let r = rilascioDaIgnorare {                   // il dito alzato dopo la pressione lunga non è un tocco
                rilascioDaIgnorare = nil
                if Date().timeIntervalSince(r) < 3 { return }
            }
            // 13.7 (come l'iPhone, logica del 9 nov): SPENTO → il tocco lo riaccende e ascolta subito; altrimenti il tocco passa fra
            // IN ATTESA e RISERVATO (solo «Jarvis»)
            if micSpento { micSpento = false; Task { await self.ascolta() } } else { riservato.toggle() }
        case .ascolto: fermaEInvia()
        case .elaboro, .parlo:
            micSpento = false
            segnaInterruzione()
            ferma()
            Task { await self.ascolta() }
        }
    }

    /// Tocco sulla complicazione del quadrante: JARVIS si apre e ascolta subito.
    func ascoltaDaComplicazione() {
        guard fase == .attesa else { return }
        micSpento = false                                    // tocco voluto sulla complicazione: il microfono si riaccende
        // 14 nov (il signore: «appena parte la voce di JARVIS finisce e parte il microfono: è sbagliato, deve finire la voce e poi
        // parte il microfono; se voglio prima, tocco il reattore»): aperta dalla complicazione l'app fa l'avvio intero, come
        // dall'icona e come il tasto Azione dell'iPhone; finita la voce, il bip e JARVIS ascolta. Prima la complicazione faceva
        // sfumare la voce appena finite le icone. Ad accorciarla resta solo il tocco sul reattore.
        if !avvioFinito {
            ascoltoDaAvvio = true
            return
        }
        Task {
            try? await Task.sleep(for: .milliseconds(400))   // il tempo che l'app sia davvero in primo piano
            if fase == .attesa { await ascolta() }
        }
    }

    /// Fine dell'avvio: JARVIS si mette in ascolto da solo, come col tocco sul reattore.
    func ascoltaDopoAvvio() {
        avvioFinito = true
        toccoDuranteAvvio = false
        // 15.0 (16) · issue 42: aperta toccando una notifica di JARVIS: finito l'avvio la dice e ascolta la risposta
        if let n = JarvisOrologio.notificaDaDire {
            JarvisOrologio.notificaDaDire = nil
            ascoltoDaAvvio = false
            diciNotifica(n)
            return
        }
        if ascoltoDaAvvio {                                 // 13 nov: toccato durante l'avvio (reattore o complicazione): ascolta adesso
            ascoltoDaAvvio = false
            Task { await self.ascolta() }
            return
        }
        programmaAttesa()                                   // build 31: in attesa col microfono acceso, come sull'iPhone
    }
    /// 13 nov: il signore ha toccato il reattore (o la complicazione) durante la sequenza d'avvio: a sequenza finita ascolta.
    private(set) var ascoltoDaAvvio = false

    // MARK: 15.0 (16) · issue 42: la notifica di JARVIS toccata al polso
    // Il signore (13 dic): «quando mi fa una notifica e mi dice qualcosa, io devo poter cliccare sulla notifica e lui si apre
    // l'applicazione e a voce mi ripete la notifica e interagiamo». Come sull'iPhone: il maggiordomo, le iniziative, il diario.

    /// Il JARVIS dell'orologio (uno solo). Se la notifica arriva prima che l'app l'abbia creato o durante l'avvio, aspetta in
    /// `notificaDaDire` e si dice a fine avvio.
    static weak var corrente: JarvisOrologio?
    static var notificaDaDire: String?

    static func notificaToccata(_ testo: String) {
        let t = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        if let j = corrente, j.avvioFinito { j.diciNotifica(t) } else { notificaDaDire = t }
    }

    /// Nella cronologia come sua battuta (il cervello capisce a cosa risponde, come col congedo), detta, poi l'ascolto.
    private func diciNotifica(_ testo: String) {
        if fase != .attesa { ferma() }                // stava ascoltando, pensando o parlando: il tocco sulla notifica vince
        let pulito = TagVoce.togli(testo).trimmingCharacters(in: .whitespacesAndNewlines)
        if let ultima = storia.last, ultima["role"] == "assistant", let prima = ultima["content"] {
            storia[storia.count - 1] = JarvisOrologio.battuta("assistant", prima + " " + pulito)
        } else {
            storia.append(JarvisOrologio.battuta("assistant", pulito))
        }
        risposta = pulito
        parla(testo)
        ascoltaDopoNotifica = true                    // dopo `parla`, che zittisce (e azzera il segno)
    }
    /// 14 nov: il reattore toccato durante l'avvio (lui ha fretta): la voce dell'avvio sfuma. La complicazione no.
    private(set) var toccoDuranteAvvio = false

    // MARK: 13.0 · il congedo e la fretta al polso (come l'iPhone, nei limiti dell'orologio)
    // Il signore (13 nov): «adatta quello che puoi a Apple Watch e fai sì che funzioni bene». Al polso la frase arriva al cervello
    // come audio: la fretta si conta sul testo trascritto e vale dalla frase dopo (riga RITMO nella regia del polso); il congedo
    // («Will that be all, Sir?» e varianti) solo dopo una cosa vera fatta dal cervello (una nota, un promemoria, il diario…),
    // 9 secondi di silenzio dopo la risposta, al massimo uno ogni 15 minuti, mai di fretta; la risposta la dà il cervello, che lo
    // vede nella cronologia.

    private var azioniTurno: [String] = []
    private var congedoDopo = false
    private var congedo: Task<Void, Never>?
    private var ultimoCongedo = Date.distantPast

    /// Gli strumenti che fanno una cosa vera (scrivono, segnano, mandano), non quelli che leggono.
    nonisolated static func cosaVera(_ azioni: [String]) -> Bool {
        let vere: Set<String> = ["memoria_salva", "memoria_dimentica", "note_salva", "note_completa", "ricorda", "ricordi_fatto", "diario_scrivi",
                                 "diario_cancella", "riposo_segna", "archivio_salva", "archivio_elimina", "impegni_conferma", "bea_segna", "bea_fatto",
                                 "posta_rispondi", "github_scrivi"]
        return azioni.contains { vere.contains($0) }
    }

    /// La frase del signore, trascritta: conta per la fretta e ferma il congedo in arrivo.
    private func dialogoSegna(_ testo: String) {
        congedo?.cancel()
        Battute.ritmo(testo, dopoRisposta: FineFrase.dopoRisposta(fine: fineUltimaRisposta, inizio: inizioUltimaFrase))
    }

    /// 9 secondi di silenzio dopo la risposta di una cosa vera: «Sarà tutto, Sir?» (sempre variato).
    private func programmaCongedo() {
        congedo?.cancel()
        guard Battute.umore != .fretta, Date().timeIntervalSince(ultimoCongedo) > 15 * 60 else { return }
        let da = Date()
        congedo = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(9))
            guard let self, !Task.isCancelled, self.fase == .attesa, self.primoPiano, !self.micSpento, !self.riservato, Battute.umore != .fretta,
                  (self.inizioUltimaFrase ?? .distantPast) <= da, Date().timeIntervalSince(self.ultimoCongedo) > 15 * 60 else { return }
            self.ultimoCongedo = Date()
            let frase = Battute.congedo()
            // il cervello lo vede: «no, è tutto» si capisce (in coda alla sua ultima risposta: la cronologia resta alternata)
            if let ultima = self.storia.last, ultima["role"] == "assistant", let testo = ultima["content"] {
                self.storia[self.storia.count - 1] = JarvisOrologio.battuta("assistant", testo + " " + frase)
            } else {
                self.storia.append(JarvisOrologio.battuta("assistant", frase))
            }
            self.risposta = frase
            self.riascolta = true
            self.parla(frase)
        }
    }

    /// Detta la risposta: riascolta da solo (se il signore tace, il microfono si chiude dopo 2 secondi).
    private func dopoRisposta() {
        fineUltimaRisposta = Date()                     // 12.0 (10): per «dopo_risposta_s»
        if congedoDopo { congedoDopo = false; programmaCongedo() }   // 13.0
        // build 31: detta la risposta JARVIS torna in attesa col microfono acceso (`apriAttesa`, come sull'iPhone): non serve
        // più l'ascolto da solo di 2 secondi che poi si chiudeva
        riascolta = false
        programmaAttesa()
    }

    /// `limiteInizio`: quanto aspettare che cominci a parlare; `aspetta`: ascolto dopo «aspetta» (se tace: «Mi dica, Sir»)
    /// o dopo «Mi dica, Sir» (se tace: torna in attesa in silenzio).
    private func ascolta(automatico auto: Bool = false, limiteInizio limite: TimeInterval = 7, aspetta: DopoAspetta = .no) async {
        daAttesa = false                                 // ascolto chiesto (tocco, voce, complicazione): reagisce come sempre
        congedo?.cancel()                                // 13.0: il signore parla: niente congedo
        liberaProssima = false                           // 12 nov (P5): la frase che arriva adesso è chiesta
        inizioUltimaFrase = Date()                       // 12.0 (10)
        provaSilenziosa = nil
        if ProvaPolso.accesa { return }                       // banco: il microfono non si chiede
        guard await AVAudioApplication.requestRecordPermission() else {
            stato = "Mi serve il microfono, Sir: lo attivi in Impostazioni › Privacy e sicurezza › Microfono."
            return
        }
        guard fase == .attesa, !micSpento else { return }   // microfono spento a mano: niente ascolto finché non ritocca
        // build 30: con lo schermo spento o l'app in sottofondo niente ascolti partiti da soli (fine avvio, dopo una risposta,
        // dopo «aspetta»): prima il microfono restava a sentire la stanza anche col polso giù
        if !primoPiano && (auto || aspetta != .no) { return }
        PosizioneOrologio.scalda()                          // difetto 5: il GPS si sveglia mentre il signore parla
        SalutePronta.prepara()                              // 13 nov (12.0 (17)): e Salute si legge intanto (al polso a ogni frase)
        zittisci()
        chiudiAggiunta(spegniAudio: false)
        chiudiAttesa()
        limiteInizio = limite
        dopoAspetta = aspetta
        ascoltoLungo = ascoltoLungoProssimo                // 12 nov: dopo «ascoltami» da solo, l'ascolto lungo
        ascoltoLungoProssimo = false
        voceSentita = 0
        tickVoce = 0
        sommaVoce = 0
        contaVoce = 0
        ascoltoDaAggiunta = false
        ecoDaTogliere = nil
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playAndRecord, mode: .default)
            try s.setActive(true)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("voce.m4a")
            try? FileManager.default.removeItem(at: url)
            let impostazioni: [String: Any] = [AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                                               AVSampleRateKey: 16_000,
                                               AVNumberOfChannelsKey: 1,
                                               AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue]
            let r = try AVAudioRecorder(url: url, settings: impostazioni)
            r.isMeteringEnabled = true
            guard r.record() else {
                try? s.setActive(false, options: .notifyOthersOnDeactivation)
                stato = "Il microfono non parte, Sir. Riprovi."
                return
            }
            registratore = r
            automatico = auto
            parlatoRilevato = false
            silenzioDa = nil
            livello = nil
            fondo = nil
            inizioAscolto = Date()
            domanda = ""
            stato = "La ascolto, Sir…"
            fase = .ascolto
            WKInterfaceDevice.current().play(.start)
            timerAscolto = Timer.vivo(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in self?.controllaSilenzio() }
            }
        } catch {
            stato = "Il microfono non è disponibile, Sir: riprovi tra un momento."   // 15.0 (19): niente testo di sistema a schermo
        }
    }

    private func controllaSilenzio() {
        guard fase == .ascolto, let r = registratore else { return }
        r.updateMeters()
        let grezzo = r.averagePower(forChannel: 0)          // decibel: -160 silenzio, 0 massimo
        Volume.voce.mettiDecibel(grezzo)                    // il reattore si gonfia con la voce
        let ora = Date()
        // 26 ott: il "tic" dell'aptica e il fruscio d'avvio del microfono (~0,6 s) non entrano nemmeno nella media del livello
        guard ora.timeIntervalSince(inizioAscolto) > 0.8 else { return }
        // soglie che si adattano al rumore della stanza: il fondo è il livello più basso sentito (che risale piano)
        livello = livello == nil ? grezzo : (livello! * 0.6 + grezzo * 0.4)
        let l = livello!
        fondo = min(l, (fondo ?? l) + 0.08)
        // build 30: sopra la soglia (rumore di fondo +9, e vicino alla sua voce abituale); per COMINCIARE una frase servono
        // due controlli di fila (0,4 s): un colpo, una porta, un fruscio di 0,2 s non sono il signore. A frase cominciata
        // basta un controllo, come prima (le pause tra le parole non spezzano la frase).
        let sopra = l > sogliaVoce(fondo: fondo!, margine: 9)
        tickVoce = sopra ? tickVoce + 1 : 0
        let voce = sopra && (parlatoRilevato || tickVoce >= 2)
        if voce {
            voceSentita += parlatoRilevato ? 0.2 : 0.4  // all'inizio contano tutti e due i controlli di fila
            parlatoRilevato = true
            silenzioDa = nil
            sommaVoce += l
            contaVoce += 1
        } else if parlatoRilevato {
            if let da = silenzioDa {
                // M7: la pausa di fine frase come sull'iPhone, per quanto si può senza le parole (l'orologio non le ha finché
                // non trascrive): una risposta corta («sì», «che ore sono?») 0,8 s come prima; una frase normale 1,2 s;
                // un discorso lungo 1,6 s (lì le pause per pensare sono più probabili). Prima 0,8 s per tutto: tagliava i pensieri.
                // 12 nov (il signore: «dico tre parole e già risponde», anche al polso): un po' più di pazienza (1,0 / 1,4 / 1,8 s
                // invece di 0,8 / 1,2 / 1,6) e il suo ritmo imparato: se riprende spesso subito dopo l'invio, la pausa cresce (fino a
                // ×1,5); con «ascoltami» almeno 3,5 s.
                let base = (voceSentita < 1.5 ? 1.0 : (voceSentita > 6 ? 1.8 : 1.4)) * RitmoSignore.condiviso.fattore
                let pausa = ascoltoLungo ? max(base, 3.5) : base
                if ora.timeIntervalSince(da) > pausa { fermaEInvia(); return }
            } else {
                silenzioDa = ora
            }
        }
        let durata = ora.timeIntervalSince(inizioAscolto)
        if !parlatoRilevato && automatico && durata > 2 {       // partito da solo e nessuno parla: si chiude in silenzio dopo 2 secondi
            chiudiMicrofono()
            fase = .attesa
            stato = nil
        } else if !parlatoRilevato && durata > limiteInizio {
            chiudiMicrofono()
            fase = .attesa
            switch dopoAspetta {
            case .aspetta: stato = nil; miDica()          // «aspetta» e poi silenzio: «Mi dica, Sir» (deciso dal signore, 24 ott)
            case .fraseAMeta: stato = nil; rispondiAFraseAMeta()   // 12 nov (P6): frase a metà e silenzio: la domanda sul punto
            case .miDica: stato = nil; dopoAspetta = .no; fraseIncompleta = nil   // nemmeno dopo «Mi dica»: torna in attesa, in silenzio
            case .no: stato = "Non ho sentito nulla, Sir. Tocchi il reattore e parli."; fraseIncompleta = nil   // E12
            }
        } else if durata > (ascoltoLungo ? 90 : 45) {          // 12 nov: prima 25 s (un discorso si tagliava a metà); 90 con «ascoltami»
            fermaEInvia()
        }
    }

    private func fermaEInvia() {
        guard fase == .ascolto, let r = registratore else { return }
        let fondoStanza = fondo
        livelloUltimaFrase = contaVoce > 0 ? sommaVoce / Float(contaVoce) : nil   // build 30: si impara se la trascrizione ha parole
        let senzaAggiunta = ascoltoDaAggiunta || !primoPiano                      // build 30: niente aggiunta dopo un'aggiunta
        // 12 nov: il suo ritmo. Una frase chiusa riporta piano ai tempi normali; se poi riprende a parlare (aggiunta), sale
        if ascoltoDaAggiunta { RitmoSignore.condiviso.ripresa() } else { RitmoSignore.condiviso.fraseChiusaBene() }
        ascoltoDaAggiunta = false
        ascoltoLungo = false
        fineVoce = silenzioDa ?? Date()
        dopoAspetta = .no                                // ha parlato: l'attesa dopo «aspetta» è chiusa (la rimette chiedi, se serve)
        timerAscolto?.invalidate()
        timerAscolto = nil
        r.stop()
        registratore = nil
        let audio = try? Data(contentsOf: r.url)        // letto subito: il microfono dell'aggiunta registra già su un altro file
        // 26 ott sera: la frase partita da sola in attesa va al cervello in silenzio (niente bip, niente «Trascrivo»): il cervello la
        // trascrive dentro la stessa richiesta (veloce come col tocco) e solo con parole vere l'orologio fa il bip e risponde.
        let silenzioso = daAttesa
        daAttesa = false
        if silenzioso, !(ImpostazioniOrologio.giroUnico && ecoDaTogliere == nil && primaParte == nil && !PortachiaviOrologio.leggi().isEmpty
                         && (audio?.count ?? 0) > 1_000) { trascriviInSilenzio(audio); return }
        // 26 ott sera (il signore: «troppi bip»): l'unico suono del dialogo è quello d'inizio ascolto; il resto lo dice il reattore
        fase = .elaboro
        stato = silenzioso ? nil : "Trascrivo…"
        let eco = ecoDaTogliere
        ecoDaTogliere = nil
        let prima = primaParte                          // c'era una frase prima, e questa è la sua aggiunta
        primaParte = nil
        let token = PortachiaviOrologio.leggi()
        canaleUnico = nil
        // Idea D (25 ott): una frase normale (non un'interruzione sopra JARVIS, non l'aggiunta a una frase di prima) va al cervello
        // in una richiesta sola, l'audio insieme alla domanda: il cervello la trascrive, la rimanda subito e intanto prepara la
        // risposta. Un giro di rete in meno al polso. Se il cervello non lo sa fare, o la trascrizione non riesce, la strada di prima.
        if ImpostazioniOrologio.giroUnico, eco == nil, prima == nil, !token.isEmpty, let audio, audio.count > 1_000 {
            let canale = CanaleUnico()
            canale.silenzioso = silenzioso
            canale.presaInAttesa = silenzioso            // 12.0 (10): `silenzioso` si spegne con le parole vere, questo resta
            canale.prima = Date().timeIntervalSince(quandoDaUnire) < Dialogo.validitaInterruzione ? daUnire : nil
            canaleUnico = canale
            ultimaTrascrizione = Task { await canale.attendi() }
            compito = Task { await self.turno(nuovoTentativo: true, unico: (audio: audio, canale: canale)) }
            if !senzaAggiunta && !silenzioso { ascoltaAggiunta(fondo: fondoStanza) } else { spegniAudioSeLibero() }   // M7: 2 s per un'aggiunta
            return
        }
        let indirizzo = JarvisOrologio.indirizzoAscolto
        let trascrizione = Task { () -> TrascrittoOrologio in
            guard let audio, audio.count > 1_000 else { return TrascrittoOrologio(testo: nil, errore: nil, vuoto: true) }
            let (testo, errore) = await JarvisOrologio.trascrivi(audio, token: token, indirizzo: indirizzo)
            return TrascrittoOrologio(testo: testo, errore: errore, vuoto: false)
        }
        ultimaTrascrizione = trascrizione
        compito = Task { await self.dopoTrascrizione(trascrizione, eco: eco, prima: prima) }
        if !senzaAggiunta { ascoltaAggiunta(fondo: fondoStanza) } else { spegniAudioSeLibero() }   // M7: 2 s per un'aggiunta
    }

    // MARK: L'aggiunta subito dopo la domanda (M7, come sull'iPhone e come deciso dal signore: 2 secondi)

    /// Per 2 secondi dopo la domanda un registratore resta acceso: se il signore riprende a parlare («…e anche domani»),
    /// quella frase si registra dall'inizio e parte insieme alla prima (decide il cervello, come sull'iPhone).
    /// Prima il microfono si chiudeva subito e la seconda frase andava persa.
    private func ascoltaAggiunta(fondo stanza: Float?) {
        chiudiAggiunta(spegniAudio: false)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("aggiunta-\(UUID().uuidString).m4a")
        let impostazioni: [String: Any] = [AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: 16_000,
                                           AVNumberOfChannelsKey: 1, AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue]
        guard let r = try? AVAudioRecorder(url: url, settings: impostazioni) else { spegniAudioSeLibero(); return }
        r.isMeteringEnabled = true
        guard r.record() else { spegniAudioSeLibero(); return }
        aggiunta = r
        inizioAggiunta = Date()
        colpiAggiunta = 0
        livelloAggiunta = nil
        fondoAggiunta = stanza ?? -60
        timerAggiunta = Timer.vivo(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.controllaAggiunta() }
        }
    }

    private func controllaAggiunta() {
        guard let r = aggiunta else { return }
        guard primoPiano else { chiudiAggiunta(spegniAudio: true); return }   // build 30: polso giù o app in sottofondo
        if aggiuntaMuta { controllaMuta(r); return }
        let trascorso = Date().timeIntervalSince(inizioAggiunta)
        // finita la finestra (o JARVIS sta già rispondendo, o un comando ha già fatto il suo): si chiude
        guard fase == .elaboro, trascorso < Dialogo.finestraAggiunta || (colpiAggiunta > 0 && trascorso < Dialogo.finestraAggiunta + 0.6) else {
            chiudiAggiunta(spegniAudio: true)            // il microfono si spegne, se JARVIS non sta parlando
            return
        }
        r.updateMeters()
        let grezzo = r.averagePower(forChannel: 0)
        // il primo istante contiene il «tic» dell'aptica di fine ascolto e il fruscio d'avvio del microfono (~0,6 s, 26 ott):
        // passava per l'aggiunta, l'app chiudeva la linea col cervello e la domanda vera si perdeva. Nel primo 0,8 s non si misura.
        guard trascorso > 0.8 else { return }
        livelloAggiunta = livelloAggiunta.map { $0 * 0.6 + grezzo * 0.4 } ?? grezzo
        // build 30: più netta di prima (fondo +12 invece di +9, vicino alla sua voce abituale, 0,6 s di fila invece di 0,4):
        // il rumore della stanza la faceva scattare da sola, la risposta si perdeva e ripartiva l'ascolto
        if livelloAggiunta! > sogliaVoce(fondo: fondoAggiunta, margine: 12) { colpiAggiunta += 1 } else { colpiAggiunta = 0 }
        if colpiAggiunta >= 3 {                          // voce per più di mezzo secondo: forse sta parlando di nuovo
            aggiuntaMuta = true                          // si registra in silenzio; la domanda intanto va avanti
            silenzioMuto = nil
            voceMuta = 0.6
        }
    }

    /// L'aggiunta in silenzio: finisce dopo una pausa (come una frase: 0,8 s se corta, 1,2 s se più lunga), al massimo 12 s,
    /// o appena JARVIS comincia a rispondere (da lì il microfono sentirebbe la sua voce).
    private func controllaMuta(_ r: AVAudioRecorder) {
        r.updateMeters()
        let grezzo = r.averagePower(forChannel: 0)
        livelloAggiunta = livelloAggiunta.map { $0 * 0.6 + grezzo * 0.4 } ?? grezzo
        let ora = Date()
        if livelloAggiunta! > sogliaVoce(fondo: fondoAggiunta, margine: 9) {
            silenzioMuto = nil
            voceMuta += 0.2
        } else if silenzioMuto == nil {
            silenzioMuto = ora
        }
        let pausa = voceMuta < 1.5 ? 0.8 : 1.2
        if fase != .elaboro || ora.timeIntervalSince(inizioAggiunta) > 12 || (silenzioMuto.map { ora.timeIntervalSince($0) > pausa } ?? false) {
            concludiMuta()
        }
    }

    /// Fine dell'aggiunta in silenzio: si trascrive. Parole vere → si ferma la domanda e parte unita all'aggiunta (bip e
    /// «Trascrivo» solo adesso); niente parole (un rumore, un fruscio) → si butta e non cambia niente.
    private func concludiMuta(spegniAudio: Bool = true) {
        guard aggiuntaMuta, let r = aggiunta else { return }
        timerAggiunta?.invalidate()
        timerAggiunta = nil
        aggiunta = nil
        aggiuntaMuta = false
        r.stop()
        let audio = try? Data(contentsOf: r.url)
        r.deleteRecording()
        if spegniAudio { spegniAudioSeLibero() }
        let token = PortachiaviOrologio.leggi()
        guard let audio, audio.count > 1_000, !token.isEmpty else { return }
        Task { [weak self] in
            let (testo, _) = await JarvisOrologio.trascrivi(audio, token: token, indirizzo: JarvisOrologio.indirizzoAscolto)
            self?.aggiuntaTrascritta(testo)
        }
    }

    private func aggiuntaTrascritta(_ grezzo: String?) {
        guard primoPiano, fase != .ascolto else { return }   // nel frattempo è partito un altro ascolto: vale quello
        var t = (grezzo ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if fase == .parlo || giaParlato { t = Dialogo.togliEco(t, detto: risposta).trimmingCharacters(in: .whitespacesAndNewlines) }   // la voce di JARVIS non conta
        guard !t.isEmpty, !JarvisOrologio.soloRumore(t), t.contains(where: { $0.isLetter }) else { return }   // solo rumore: niente
        RitmoSignore.condiviso.ripresa()                 // 12 nov: aveva ancora da dire: la prossima volta un po' più di pazienza
        // parole vere: come prima, la domanda si ferma e parte insieme all'aggiunta
        var prima: Task<TrascrittoOrologio, Never>?
        if fase == .elaboro && inCorso == nil {
            prima = ultimaTrascrizione                   // la domanda era ancora in trascrizione: parte insieme a questa
            if let c = canaleUnico, c.esito == nil {
                c.soloTesto = true                       // idea D: il giro unico serve solo per il testo della domanda
                compito = nil
            } else {
                compito?.cancel()
                compito = nil
            }
        } else {
            segnaInterruzione()                          // già dal cervello o già in voce: come un'interruzione, la completa
            inCorso = nil
            compito?.cancel()
            compito = nil
        }
        zittisci()
        fase = .elaboro
        stato = "Trascrivo…"
        let testo = t
        compito = Task { await self.dopoTrascrizione(Task { TrascrittoOrologio(testo: testo, errore: nil, vuoto: false) }, eco: nil, prima: prima) }
    }

    private func chiudiAggiunta(spegniAudio: Bool) {
        timerAggiunta?.invalidate()
        timerAggiunta = nil
        if let r = aggiunta { r.stop(); r.deleteRecording() }
        aggiunta = nil
        aggiuntaMuta = false
        if spegniAudio { spegniAudioSeLibero() }
    }

    /// Il microfono si spegne, ma non se JARVIS sta parlando o ascoltando.
    private func spegniAudioSeLibero() {
        guard fase != .parlo, fase != .ascolto else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Il signore sta già parlando e il registratore lo sta già registrando dall'inizio della frase: si continua da lì
    /// come un ascolto normale (stesse pause), senza perdere le prime parole. `eco`: le parole di JARVIS finite nel file.
    private func continuaAscolto(_ r: AVAudioRecorder, eco: String? = nil, daAggiunta: Bool = false) {
        PosizioneOrologio.scalda()                       // difetto 5: il GPS si sveglia mentre il signore parla
        SalutePronta.prepara()                           // 13 nov (12.0 (17)): e Salute si legge intanto (al polso a ogni frase)
        timerAscolto?.invalidate()
        registratore = r
        automatico = false
        parlatoRilevato = true
        voceSentita = 0.4
        tickVoce = 0
        sommaVoce = 0
        contaVoce = 0
        ascoltoDaAggiunta = daAggiunta
        silenzioDa = nil
        livello = nil
        if fondo == nil { fondo = -60 }                  // il rumore della stanza: quello misurato all'ultimo ascolto
        inizioAscolto = Date().addingTimeInterval(-1)    // niente «tic» da saltare: il signore parla già
        limiteInizio = 7
        dopoAspetta = .no
        ecoDaTogliere = eco
        domanda = ""
        stato = "La ascolto, Sir…"
        fase = .ascolto
        timerAscolto = Timer.vivo(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.controllaSilenzio() }
        }
    }

    /// 25 ott, come sull'iPhone: l'app va in sottofondo (polso giù, altra app). La frase che stava registrando si butta,
    /// non si trascrive al ritorno; anche l'aggiunta dei 2 secondi si chiude.
    func vaInSottofondo() {
        primoPiano = false
        riascolta = false                                // build 30: tornando non riparte un ascolto da solo
        chiudiAggiunta(spegniAudio: false)
        chiudiAttesa()
        guard fase == .ascolto else { return }
        chiudiMicrofono()
        primaParte = nil
        dopoAspetta = .no
        fase = .attesa
        stato = nil
    }

    /// Build 30: la schermata di JARVIS è attiva (polso alzato, app davanti) o no. Fuori schermo: si chiude l'aggiunta e un
    /// ascolto partito da solo in cui il signore non ha ancora parlato; niente nuovi ascolti da soli finché non torna attiva.
    func scenaCambiata(attiva: Bool) {
        primoPiano = attiva
        guard !attiva else { programmaAttesa(); return }   // build 31: polso alzato, di nuovo in ascolto d'attesa
        chiudiAttesa()
        if fase == .attesa { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        chiudiAggiunta(spegniAudio: fase != .elaboro)
        if fase == .ascolto, automatico, !parlatoRilevato {
            chiudiMicrofono()
            dopoAspetta = .no
            fase = .attesa
            stato = nil
        }
    }

    // MARK: Build 31: in attesa col microfono acceso, come sull'iPhone

    /// Si può ascoltare in attesa? Schermata principale davanti, polso alzato, microfono non spento a mano, «Riascolto» acceso,
    /// nessun altro che usa l'audio (Shazam, la voce della Sentinella, l'avviso della linea).
    private var attesaPossibile: Bool {
        avvioFinito && fase == .attesa && primoPiano && principaleVisibile && !iconeInMoto && !micSpento
            && (UserDefaults.standard.object(forKey: ImpostazioniPolso.riascolto) as? Bool ?? true)
            && !Musica.inAscolto && !SentinellaOrologio.condiviso.parla && !sintesiInciso.isSpeaking
            && AVAudioApplication.shared.recordPermission == .granted
    }

    /// L'attesa col microfono si apre poco dopo (la coda della voce di JARVIS o del suono non entra nel microfono).
    func programmaAttesa() {
        attesaProgrammata?.cancel()
        attesaProgrammata = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            self?.apriAttesa()
        }
    }

    private func registratoreAttesa() -> AVAudioRecorder? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("attesa.m4a")
        try? FileManager.default.removeItem(at: url)
        let impostazioni: [String: Any] = [AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: 16_000,
                                           AVNumberOfChannelsKey: 1, AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue]
        guard let r = try? AVAudioRecorder(url: url, settings: impostazioni) else { return nil }
        r.isMeteringEnabled = true
        return r.record() ? r : nil
    }

    private func apriAttesa() {
        guard attesaRec == nil, attesaPossibile else { return }
        let s = AVAudioSession.sharedInstance()
        do {
            try s.setCategory(.playAndRecord, mode: .default)
            try s.setActive(true)
        } catch { return }
        guard let r = registratoreAttesa() else { return }
        attesaRec = r
        inizioAttesa = Date()
        livelloAttesa = nil
        fondoAttesa = fondo
        colpiAttesa = 0
        timerAttesa = Timer.vivo(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.controllaAttesa() }
        }
    }

    private func controllaAttesa() {
        guard let r = attesaRec else { return }
        guard attesaPossibile else { chiudiAttesa(); return }
        r.updateMeters()
        let grezzo = r.averagePower(forChannel: 0)
        let trascorso = Date().timeIntervalSince(inizioAttesa)
        // 26 ott: all'avvio del registratore il microfono dell'orologio fa un fruscio di ~0,6 s (−28 dB, misurato sugli audio
        // mandati a vuoto): passava per voce, partiva «trascrivo» col solo fruscio e, tornato in attesa, di nuovo all'infinito.
        // Nel primo 0,8 s non si misura niente (la registrazione c'è già: se il signore parla subito, la frase resta intera).
        guard trascorso > 0.8 else { return }
        let l = livelloAttesa.map { $0 * 0.6 + grezzo * 0.4 } ?? grezzo
        livelloAttesa = l
        fondoAttesa = min(l, (fondoAttesa ?? l) + 0.08)
        // la stessa regola dell'inizio frase: sopra la soglia (rumore +9 e vicino alla sua voce abituale) per 0,4 s di fila
        // 26 ott sera (il signore: «deve ripartire solo con la voce»): più netta di prima (rumore +12 invece di +9, 0,6 s di fila
        // invece di 0,4): un colpo, un bicchiere, una porta non bastano più. Niente vibrazione qui: il bip arriva solo se c'erano parole.
        if l > sogliaVoce(fondo: fondoAttesa!, margine: 12) { colpiAttesa += 1 } else { colpiAttesa = 0 }
        if colpiAttesa >= 3 {
            // il signore parla: lo stesso registratore (che l'ha preso dall'inizio) continua come ascolto normale
            timerAttesa?.invalidate()
            timerAttesa = nil
            attesaRec = nil
            fondo = fondoAttesa
            dopoAspetta = .no
            continuaAscolto(r)
            daAttesa = true                              // partito da solo: si trascrive in silenzio, si va avanti solo con parole vere
            inizioUltimaFrase = Date().addingTimeInterval(-0.6)   // 12.0 (10): la voce è cominciata 3 controlli fa
            return
        }
        // niente voce da 6 secondi: il silenzio registrato si butta e si riparte, così quando parla va solo la sua frase
        if trascorso > 6, colpiAttesa == 0 {
            r.stop()
            r.deleteRecording()
            if let nuovo = registratoreAttesa() { attesaRec = nuovo; inizioAttesa = Date() } else { chiudiAttesa() }
        }
    }

    /// 26 ott sera: c'erano solo rumori: si torna in attesa senza bip, senza scritte, e l'ascolto in attesa riparte.
    private func tornaInAttesaMuto() {
        guard fase == .elaboro else { return }
        livelloUltimaFrase = nil
        compito = nil
        stato = nil
        fase = .attesa
        programmaAttesa()
    }

    /// 13.7 · RISERVATO: nella frase c'è il suo nome («Jarvis», anche come lo scrive a volte la trascrizione).
    nonisolated static func chiamaJarvis(_ t: String) -> Bool {
        let parole = t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT"))
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9 ]", with: " ", options: .regularExpression)
            .split(separator: " ")
        // le stesse storpiature che l'iPhone riconosce come suo nome (Build22: «jarvi…», «giarvi…», «charvis», «jarves», «jarbis»)
        return parole.contains { p in ["jarvi", "giarvi", "jervis", "charvis", "jarves", "jarbis"].contains { p.hasPrefix($0) } }
    }

    /// Nella trascrizione ci sono parole vere (non vuota, non solo «ah», «mh», versi).
    nonisolated static func paroleVere(_ t: String) -> Bool {
        let s = t.trimmingCharacters(in: .whitespacesAndNewlines)
        return s.contains(where: { $0.isLetter }) && !soloRumore(s)
    }

    /// 26 ott sera: la frase partita da sola in attesa (nessun tocco) si trascrive senza bip e senza «Trascrivo»; JARVIS resta in
    /// attesa. Solo se ci sono parole vere fa il bip e va avanti come sempre; un rumore (0 parole, «ah», «mh») si butta in silenzio.
    private func trascriviInSilenzio(_ audio: Data?) {
        fase = .attesa
        stato = nil
        let token = PortachiaviOrologio.leggi()
        guard let audio, audio.count > 1_000, !token.isEmpty else { programmaAttesa(); return }
        let indirizzo = JarvisOrologio.indirizzoAscolto
        let mio = UUID()
        provaSilenziosa = mio
        programmaAttesa()                                // intanto l'attesa riparte: se parla di nuovo, vale la frase nuova
        Task { [weak self] in
            let (testo, errore) = await JarvisOrologio.trascrivi(audio, token: token, indirizzo: indirizzo)
            guard let self, self.provaSilenziosa == mio, self.fase == .attesa else { return }
            self.provaSilenziosa = nil
            let t = (testo ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard errore == nil, JarvisOrologio.paroleVere(t) else {
                self.livelloUltimaFrase = nil            // un rumore: non diventa la sua «voce abituale»
                return
            }
            // 13.7 · RISERVATO: va avanti solo una frase che lo chiama per nome (le altre restano fuori, senza bip né scritte)
            if self.riservato, !JarvisOrologio.chiamaJarvis(t) { return }
            self.chiudiAttesa()
            self.fase = .elaboro
            self.stato = "Trascrivo…"
            let prima = self.primaParte
            self.primaParte = nil
            self.liberaProssima = true                   // 12 nov (P5): presa in attesa, senza tocco: se non era per JARVIS, tace
            self.compito = Task { await self.dopoTrascrizione(Task { TrascrittoOrologio(testo: t, errore: nil, vuoto: false) }, eco: nil, prima: prima) }
        }
    }

    private func chiudiAttesa() {
        attesaProgrammata?.cancel()
        attesaProgrammata = nil
        timerAttesa?.invalidate()
        timerAttesa = nil
        if let r = attesaRec { r.stop(); r.deleteRecording() }
        attesaRec = nil
    }

    private func chiudiMicrofono() {
        timerAscolto?.invalidate()
        timerAscolto = nil
        daAttesa = false
        guard let r = registratore else { return }
        r.stop()
        registratore = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)   // spegne il microfono
    }

    /// La frase è trascritta: comando, domanda o aggiunta a quella di prima.
    /// `eco`: la frase interrompeva JARVIS (le sue parole sono nella registrazione e si tolgono); `prima`: la frase di prima,
    /// se questa è la sua aggiunta (va nella conversazione come domanda interrotta, e questa la completa).
    private func dopoTrascrizione(_ trascrizione: Task<TrascrittoOrologio, Never>, eco: String?, prima: Task<TrascrittoOrologio, Never>?) async {
        let esito = await trascrizione.value
        guard !Task.isCancelled, fase == .elaboro else { return }
        var testo = esito.testo?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let eco, let t = testo { testo = Dialogo.togliEco(t, detto: eco) }
        if eco == nil { imparaVoce(testo ?? "") } else { livelloUltimaFrase = nil }   // build 30: con JARVIS in sottofondo no
        if let prima {
            let q = (await prima.value).testo?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !Task.isCancelled, fase == .elaboro else { return }
            if !q.isEmpty {
                guard let aggiunta = testo, !aggiunta.isEmpty else { chiedi(q, aVoce: true); return }   // l'aggiunta non si è capita: vale la prima
                if storia.last?["role"] == "user" { storia.removeLast() }                  // una domanda vecchia senza risposta
                storia.append(JarvisOrologio.battuta("user", q))                           // la prima, come domanda interrotta
                daUnire = q
                quandoDaUnire = Date()
                chiedi(aggiunta, aVoce: true)
                return
            }
        }
        // difetto 3: la frase con cui «l'aveva interrotto» era solo un rumore (dopo aver tolto la voce di JARVIS non resta nessuna
        // parola): non era il signore. JARVIS riprende la risposta da dove si era fermato
        if eco != nil, let s = sospesa {
            sospesa = nil
            if esito.vuoto || (esito.errore == nil && JarvisOrologio.soloRumore(testo ?? "")) { riprendiRisposta(s, breve: true); return }
            // 12 nov (P1, come l'iPhone nei limiti del polso: le sue parole arrivano solo a frase finita, quindi la voce si è già
            // fermata): «sì», «certo», «esatto», «ah ok» detti mentre JARVIS parlava sono segnali d'ascolto, JARVIS riprende da dove
            // si era fermato; «ho capito», «ok grazie», «sì sì sì»: ha capito, JARVIS resta fermo lì (il punto è già segnato)
            if esito.errore == nil, let t = testo {
                switch FineFrase.segnaleDAscolto(t) {
                case .ascolto:
                    // ma se stava facendo una domanda («…la chiamo?»), quel «sì» è la risposta: va avanti come frase sua
                    if JarvisOrologio.stavaChiedendo(s) { break }
                    riprendiRisposta(s, breve: true)
                    return
                case .chiusura:
                    compito = nil
                    stato = nil
                    fase = .attesa
                    dopoRisposta()
                    return
                case .nessuno:
                    break
                }
            }
        }
        if esito.vuoto {
            compito = nil
            fase = .attesa
            stato = "Non ho sentito nulla, Sir."
            return
        }
        let errore = esito.errore
        if let testo, !testo.isEmpty {
            // build 22: i comandi a frase esatta («protocollo notte», «radar pioggia»…), prima di tutto il resto
            // «ricorda questo luogo» sul polso va al cervello: lo salva lui con la posizione dell'orologio
            if let d = ComandoDedicato.riconosci(testo), d != .salvaLuogo { dedicato(d); return }
            // 16.0 (35) · MARK XVI: «Jarvis, chiamami alle 8», «annulla la chiamata delle 8» anche dal polso (squilla l'iPhone), gratis
            // 26 dic: come l'iPhone, vale l'ultima intenzione («chiamami alle 8, anzi lascia stare» la programmava lo stesso)
            if let c = ChiamateAVoce.capisci(FineFrase.ultimaIntenzione(testo), consuma: true) {
                compito = nil
                daUnire = nil
                inCorso = nil
                parla(await ChiamateAVoce.esegui(c) { await VistaObiettiviOrologio.chiama($0, attesa: 15) })
                return
            }
            // build 23: le frasi esatte degli Occhi alla Stark e dei modi di LiDAR vivono sull'iPhone (fotocamera, LiDAR):
            // al polso la schermata scrive «… vive sull'iPhone, Sir.», come per «apri gli occhi»; prima andavano al cervello
            if let r = JarvisOrologio.fraseDellIPhone(testo) {
                compito = nil
                repartoRichiesto = r
                daUnire = nil
                inCorso = nil
                fase = .attesa
                return
            }
            // un comando («apri il diario», «fammi vedere il meteo»): la sezione si apre qui, senza passare dal cervello
            // (12.0 (10): più comandi in una frase vanno al cervello, che li fa in fila con la regia al polso)
            var comando = FineFrase.comandoComposto(testo) ? nil : ComandoVocale.riconosci(testo)
            // i comandi rapidi che sull'orologio hanno la loro sezione: «scrivi il diario» → Diario, «ho bisogno di parlarti» → Confidente
            if case .rapido(let a)? = comando {
                switch a {
                case .diario: comando = .apri(.diario)
                case .confidente: comando = .apri(.confidente)
                case .cucina, .riunione, .video, .occhiFlash, .indiceFoto: comando = nil    // vivono sull'iPhone: la frase va al cervello
                }
            }
            // MARK X: «apri Instagram», «leggimi i messaggi di Instagram»: SOCIAL al polso; lo Studio vive sull'iPhone
            if case .pagina(let sezione, _, let scheda)? = comando {
                compito = nil
                daUnire = nil
                inCorso = nil
                if sezione == "Social" { polsoRichiesto = .social(scheda); parla("Instagram, Sir.") }
                else { stato = "Studio: questa sezione vive sull'iPhone, Sir."; fase = .attesa }
                return
            }
            if case .apri(let reparto)? = comando {
                compito = nil
                repartoRichiesto = reparto
                daUnire = nil                          // un comando è un'azione nuova: la domanda interrotta non si porta dietro
                inCorso = nil
                // una sezione che vive sull'iPhone (Occhi, LiDAR, Trainer…): la schermata scrive «… vive sull'iPhone, Sir.»
                // e JARVIS non annuncia un'apertura che al polso non c'è (prima diceva «Occhi aperti, Sir.», «LiDAR pronto…»)
                if !JarvisOrologio.soloIPhone(reparto), let a = reparto.annuncio { parla(a) } else { fase = .attesa }
                return
            }
            // «traduci in inglese»: come la sezione Interprete dell'orologio, già sulla lingua
            if case .interprete(let codice)? = comando, let lingua = ComandoVocale.lingueAVoce.first(where: { $0.codice == codice })?.parole.first {
                chiedi("Fammi da interprete in \(lingua): ti dirò una frase, tu traducila in \(lingua) e dimmela ad alta voce.")
                return
            }
            // 12.0 (10): con la MUSICA davanti sul polso, «pausa», «avanti», «indietro», «play» partono subito, con la battuta di
            // JARVIS (ma «dicevi?», «vai avanti» dopo un'interruzione restano la ripresa della sua frase)
            if let tasto = RegiaPolso.condivisa.tastoDetto(testo) {     // 12.0 (12) · errore 2: con la Musica davanti, «avanti» è la canzone
                compito = nil
                daUnire = nil
                inCorso = nil
                parla(await RegiaPolso.condivisa.subito(tasto))
                return
            }
            chiedi(testo, aVoce: true)
        } else {
            compito = nil
            fase = .attesa
            stato = errore ?? "Non ho capito, Sir. Riprovi."
        }
    }

    /// Difetto 3: nella registrazione non c'è nessuna parola vera, solo rumore (una tosse, una risata trascritta «ahah»).
    nonisolated static func soloRumore(_ t: String) -> Bool {
        let parole = t.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
        let versi: Set<String> = ["ah", "ahah", "ahahah", "ahahahah", "haha", "hahaha", "hahahaha", "mh", "mmh", "mm", "hm", "hmm",
                                  "ehm", "uhm", "coff", "etciù", "etciu"]
        return parole.allSatisfy { versi.contains($0) }
    }

    /// 12 nov (P1): la frase che JARVIS stava dicendo quando il signore ha parlato era una domanda? (Serve la risposta arrivata tutta:
    /// la frase interrotta è la prima dopo quelle dette per intero.)
    private static func stavaChiedendo(_ s: RispostaSospesa) -> Bool {
        guard let completa = s.completa else { return false }
        let detto = TagVoce.togli(s.detto).trimmingCharacters(in: .whitespacesAndNewlines)
        let resto: Substring
        if detto.isEmpty { resto = completa[...] } else if let k = Dialogo.taglio(completa, dopo: detto) { resto = completa[k...] } else { return false }
        guard let fine = resto.firstIndex(where: { ".!?".contains($0) }) else { return false }
        return resto[fine] == "?"
    }

    /// Difetto 3: riprende la risposta fermata da un rumore. Se era già arrivata tutta, dice da solo le frasi che mancavano
    /// (dal punto esatto, `Dialogo.taglio`); se no, chiede al cervello il seguito come un «continua» (decisione 53: stesso
    /// modello, riparte dal segno d'interruzione). Prima JARVIS scriveva «Non ho capito, Sir.» e la risposta era persa.
    /// 12.0 (10): `chiesta`, il signore ha detto «dicevi?» (se l'aveva già detta tutta, JARVIS lo dice); `attacco`, dopo una pausa
    /// lunga davanti al resto va un «Dicevo…», come farebbe una persona.
    /// `breve` (14 nov): era solo un attimo (un rumore, un «sì»): a volte riparte con «Dicevo…» (il signore: «è umano»).
    private func riprendiRisposta(_ s: RispostaSospesa, chiesta: Bool = false, attacco: Bool = false, breve: Bool = false) {
        compito = nil
        stato = nil
        if let completa = s.completa {
            let detto = TagVoce.togli(s.detto).trimmingCharacters(in: .whitespacesAndNewlines)
            let resto: String? = detto.isEmpty ? completa : Dialogo.taglio(completa, dopo: detto).map { String(completa[$0...]) }
            if let resto {
                storia = s.storia                      // il signore non l'ha interrotto: la risposta resta intera in cronologia
                daUnire = nil
                domanda = s.domanda
                risposta = completa
                rispostaGrezza = ""
                rispostaInStoria = true
                inCorso = s.domanda
                riascolta = true                       // come a fine risposta: detta tutta, riascolta da solo
                let r = resto.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !r.isEmpty else {                // l'aveva già detta tutta
                    if chiesta { inCorso = nil; parla(Battute.avevoFinito()) } else { fase = .attesa; dopoRisposta() }
                    return
                }
                iniziaFlussoVoce()
                dettoFinora = s.detto                  // se poi lo interrompe davvero, il punto del taglio resta giusto
                if attacco, let a = Battute.dicevo() { attaccoRipresa = a; accodaFrase(a) }   // 12.0 (10): «Dicevo…»
                else if breve, let a = Battute.ripresaBreve() { attaccoRipresa = a; accodaFrase(a) }
                accodaPezzo(r)
                chiudiFlussoVoce()
                return
            }
        }
        // la risposta era ancora in arrivo (o il punto non si ritrova): il seguito dal cervello, dal segno d'interruzione
        daUnire = s.domanda
        quandoDaUnire = Date()
        chiedi("continua", aVoce: true)
        domanda = s.domanda                            // a schermo resta la sua domanda (il «continua» non l'ha detto lui)
        inCorso = s.domanda
    }

    /// Le sezioni che al polso non ci sono (servono la fotocamera, il LiDAR o lo schermo dell'iPhone): `VistaOrologio.apri`
    /// scrive «… vive sull'iPhone, Sir.» (il Trainer: «Trainer: questa sezione vive sull'iPhone, Sir.»), senza l'annuncio
    /// d'apertura; la stessa frase JARVIS la dice anche a voce (decisione 36, `diciSeSoloIPhone`).
    private static func soloIPhone(_ r: Reparto) -> Bool {
        switch r {
        case .occhi, .giro, .profiler, .wiretap, .cucina, .scanner, .foto, .browser, .messaggi, .telefono, .lidar,
             .edith, .allenatore:                             // build 30: Sistemi, Impostazioni e Costi ora ci sono anche al polso
            return true
        default:
            return false
        }
    }

    /// Decisione 36 (24 ott): una sezione che vive sull'iPhone, chiesta al polso, si dice anche a voce, non solo scritta.
    /// La frase è la stessa che `VistaOrologio.apri` scrive sotto il reattore. La chiama la schermata quando arriva la
    /// richiesta (`repartoRichiesto`): vale per tutte le strade che la mandano («apri gli occhi», «modalità specchio»…).
    /// Solo se JARVIS è libero: non parla sopra un ascolto o un'altra risposta.
    func diciSeSoloIPhone(_ r: Reparto) {
        guard JarvisOrologio.soloIPhone(r), fase == .attesa else { return }
        parla("\(JarvisOrologio.nomeIPhone(r)): questa sezione vive sull'iPhone, Sir.")
    }

    /// 13.1 (debug del polso): il nome della sezione come si legge sull'iPhone («LiDAR», «EDITH», «Trainer»; il giro è degli
    /// Occhi). Prima si leggeva il nome interno con la maiuscola: «Lidar», «Edith», «Giro».
    static func nomeIPhone(_ r: Reparto) -> String {
        switch r {
        case .lidar: return "LiDAR"
        case .edith: return "EDITH"
        case .giro: return "Occhi"
        case .allenatore: return "Trainer"
        default: return r.rawValue.capitalized
        }
    }

    /// Decisione 37 (24 ott): JARVIS sta usando l'audio per parlare o ascoltare, quindi la sessione è sua (.playAndRecord o
    /// .playback): i suoni del polso (`SuoniOrologio`) in questi momenti non le cambiano categoria. Ascolto, voce (anche la
    /// frase che si sta scaricando), l'aggiunta dei 2 secondi dopo la domanda, Shazam dentro una risposta, l'avviso
    /// «la linea fa i capricci».
    var usaAudio: Bool {
        fase == .ascolto || fase == .parlo || aggiunta != nil || attesaRec != nil || orecchioSospeso || fraseInVoce || sintesiInciso.isSpeaking
    }

    // MARK: Build 22: comandi a frase esatta

    /// Un comando a frase esatta: si apre la sua schermata, senza passare dal cervello (come i comandi di sempre).
    private func dedicato(_ d: ComandoDedicato) {
        compito = nil
        daUnire = nil                          // un comando è un'azione nuova: la domanda interrotta non si porta dietro
        inCorso = nil
        stato = nil
        let reparto: Reparto?
        switch d {
        case .protocollo(let p):
            polsoRichiesto = .protocolli(p)    // la schermata dei protocolli si apre e parte da sola (JARVIS non parla)
            fase = .attesa
            return
        case .traccia, .guida: polsoRichiesto = .traccia; reparto = .ricordi   // sul polso niente fotocamera: la bussola
        case .salvaLuogo: return                                              // non arriva qui (va al cervello, vedi sopra)
        case .radar: polsoRichiesto = .radar; reparto = .meteo
        case .priorita: polsoRichiesto = .priorita; reparto = .email
        case .organismo: polsoRichiesto = .organismo; reparto = .vitals   // direttamente l'Organismo, non l'elenco di Vitals
        case .ologramma, .allenamento: repartoRichiesto = .allenatore; reparto = nil   // il Trainer vive sull'iPhone: lo scrive la schermata
        case .satellite(.travel(let n, let k)):
            // TRAVEL al polso (mockup approvato 26 ott sera): la pagina chiesta, con la frase dell'iPhone
            polsoRichiesto = .travel(n, k)
            parla(k == "voli" ? "Il suo volo, Sir." : k == "treni" ? "Le partenze, Sir." : k == "bici" ? "Le bici qui vicino, Sir."
                  : k == "taxi" ? "Il radiotaxi, Sir." : k == "piedi" ? "A piedi, Sir." : "Ecco come arrivare, Sir.")
            return
        case .satellite(let a): polsoRichiesto = .satellite(a); reparto = .satellite  // build 23: SATELLITE; «guidami a…» fa partire la guida
        case .fermaGuida:                                                             // build 23: la guida vive sull'iPhone: si ferma lì
            Task { @MainActor in
                // lo stato vero, dall'iPhone; se l'iPhone non risponde la guida non si può fermare da qui: lo dice
                // (prima diceva «Guida fermata, Sir.» anche se il messaggio non era arrivato e la guida continuava)
                guard await GuidaPolso.condivisa.aggiorna() else { parla("L'iPhone non risponde, Sir: lo tenga vicino."); return }
                let c_era = GuidaPolso.condivisa.dati != nil
                GuidaPolso.condivisa.ferma()
                parla(c_era ? "Guida fermata, Sir." : "Non c'è nessuna guida in corso, Sir.")
            }
            return
        }
        if let a = reparto?.annuncio { parla(a) } else { fase = .attesa }
    }

    /// Build 23: «mostra le etichette», «scansione olografica», «aggancia il bersaglio», «cerca questo sul web»… (le stesse frasi
    /// di `ComandoOcchi`, OcchiStark.swift, che è solo dell'iPhone) e i modi di LiDAR («metro laser», «mappa la stanza»…).
    private static func fraseDellIPhone(_ frase: String) -> Reparto? {
        var t = frase.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT"))
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9 ]", with: " ", options: .regularExpression)
            .split(separator: " ").map(String.init)
        while let p = t.first, ["ehi", "ok", "hey", "jarvis", "giarvis", "jervis"].contains(p) { t.removeFirst() }
        let occhi: Set<String> = ["mostra le etichette", "togli le etichette", "scansione olografica", "disattiva l ologramma",
                                  "aggancia il bersaglio", "cerca questo sul web",
                                  "manda questo pezzo allo studio", "pubblica questa foto su instagram"]   // MARK X
        if occhi.contains(t.joined(separator: " ")) { return .occhi }
        if ComandoVocale.modoLidar(t) != nil { return .lidar }
        return nil
    }

    /// Decisione 39 (24 ott): la guida chiesta dal polso non è partita sull'iPhone: JARVIS dice il motivo («Non ho la sua
    /// posizione, Sir.», «Non trovo una strada a piedi fino a lì, Sir.»), che GUIDA intanto scrive. Se sta finendo una frase
    /// (l'annuncio di SATELLITE) la lascia finire; se il signore sta parlando o ha chiesto altro, il motivo resta solo scritto.
    func annunciaGuida(_ motivo: String) {
        Task { @MainActor in
            for _ in 0..<40 where fase == .parlo { try? await Task.sleep(for: .milliseconds(100)) }   // al massimo 4 secondi
            guard fase == .attesa else { return }
            parla(motivo)
        }
    }

    nonisolated static func trascrivi(_ audio: Data, token: String, indirizzo: String) async -> (String?, String?) {
        guard !token.isEmpty, let url = URL(string: indirizzo) else { return (nil, "Manca la parola d'ordine, Sir: apra JARVIS sull'iPhone.") }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 30
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(token, forHTTPHeaderField: "x-jarvis-token")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["audio": audio.base64EncodedString(), "formato": "m4a"])
        guard let (d, r) = try? await URLSession.shared.data(for: req) else { return (nil, "Non raggiungo le mie orecchie in cloud, Sir.") }
        let codice = (r as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
        if codice == 200 { return (json?["testo"] as? String, nil) }
        if codice == 401 { return (nil, "La parola d'ordine non coincide, Sir.") }
        let dettaglio = json?["errore"] as? String ?? "codice \(codice)"
        if dettaglio.contains(" 401") || dettaglio.contains(" 403") {
            return (nil, "La chiave ElevenLabs non ha il permesso Speech to Text, Sir.")
        }
        return (nil, "Non sono riuscito a trascrivere, Sir: riprovi tra un momento.")   // 15.0 (20): niente dettaglio tecnico
    }

    // MARK: Dialogo con il cervello

    /// `lascia`, `soloTesto`, `ripiega`: idea D, il giro unico si ferma dopo la trascrizione (comando dell'app, testo per
    /// l'aggiunta, trascrizione fallita nel cervello).
    /// `silenzio`: c'era solo rumore; `nonPerMe` (12 nov, P5): il cervello dice che la frase presa in attesa non era per JARVIS.
    private enum Esito { case fine(String), nonAutorizzato, errore(String), client([String: Any]), doppione, lascia(String), soloTesto, ripiega, silenzio,
                         nonPerMe, aspetto }

    /// Strumenti che l'orologio sa eseguire per il cervello.
    static let strumenti = ["salute_battito", "salute_riepilogo", "riconosci_musica", "meteo_qui", "foto_cerca"]

    private func eseguiStrumento(_ nome: String, _ input: [String: Any]) async -> (String, Bool) {
        switch nome {
        case "salute_battito":
            stato = "guardo il cuore"
            let ore = (input["ore"] as? NSNumber)?.doubleValue ?? 3
            return (await Cuore.condiviso.riepilogo(ore: ore), false)
        case "salute_riepilogo":
            stato = "guardo l'app Salute"
            return await Benessere.riepilogo(giorni: (input["giorni"] as? NSNumber)?.intValue ?? 2)
        case "foto_cerca":
            stato = "cerco tra le sue foto sull'iPhone"
            let (testo, miniature) = await PonteOrologio.condiviso.cercaFoto(input)
            immagini.append(contentsOf: miniature.prefix(8).map { FotoOrologio(dati: $0, titolo: "Le sue foto") })
            return (testo, false)
        case "meteo_qui":
            stato = "guardo il cielo"
            return await MeteoQui.adesso(ore: (input["ore"] as? NSNumber)?.intValue ?? 6)
        case "riconosci_musica":
            await aspettaFineVoce()                               // come sull'iPhone: prima finisce «Ascolto.», poi Shazam
            guard !Task.isCancelled else { return ("{\"errore\": \"interrotto dal signore\"}", true) }   // niente Shazam a domanda fermata
            stato = "ascolto la musica"
            WKInterfaceDevice.current().play(.start)
            let secondi = (input["secondi"] as? NSNumber)?.doubleValue ?? 15
            let esito = await Musica.riconosci(secondi: secondi)
            orecchioSospeso = false
            if Task.isCancelled {
                // fermato o interrotto mentre ascoltava la musica: l'audio adesso è dell'ascolto che è partito dopo, non si spegne
            } else if giaParlato {
                fase = .parlo                                     // la risposta continua a frasi: voce e orecchio come prima
                attivaAudio()
            } else {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
            switch esito {
            case .trovato(let b):
                if let c = b.copertina {
                    immagini.append(FotoOrologio(url: c.absoluteString, grande: c.absoluteString,
                                                 pagina: (b.appleMusic ?? b.web)?.absoluteString, titolo: "\(b.artista) – \(b.titolo)"))
                }
                var out: [String: Any] = ["trovato": true, "titolo": b.titolo, "artista": b.artista]
                if let a = b.album { out["album_o_sottotitolo"] = a }
                if !b.generi.isEmpty { out["generi"] = b.generi }
                let d = (try? JSONSerialization.data(withJSONObject: out)) ?? Data("{}".utf8)
                return (String(decoding: d, as: UTF8.self), false)
            case .nessuno:
                return ("{\"trovato\": false, \"nota\": \"nessun brano riconosciuto\"}", false)
            case .errore(let e):
                let d = (try? JSONSerialization.data(withJSONObject: ["trovato": false, "errore": e] as [String: Any])) ?? Data("{}".utf8)
                return (String(decoding: d, as: UTF8.self), true)
            }
        case "regia":                                             // 12.0 (10): la regia al polso (sezioni e musica)
            stato = "all'opera"
            return await RegiaPolso.condivisa.esegui(input)
        case "piano":                                             // 14 nov: più passi senza guida (PianoPolso.swift)
            let esito = PianoPolso.condiviso.esegui(input)
            stato = esito.riga
            return (esito.testo, esito.errore)
        default:
            return ("{\"errore\": \"strumento \(nome) non disponibile sull'orologio: va fatto dall'iPhone\"}", true)
        }
    }

    /// 13 nov (briefing già pronto): salute dall'orologio e impegni di oggi dall'iPhone, insieme; quello che non è pronto in 0,8 s
    /// resta fuori (il cervello non lo nomina).
    private func datiBriefingPolso() async -> [String: String] {
        let raccolta = RaccoltaBriefingPolso()
        raccolta.aggiungi("salute") {
            let (testo, errore) = await Benessere.riepilogo(giorni: 2)
            return errore ? nil : testo
        }
        raccolta.aggiungi("calendario") {
            let impegni = await PonteOrologio.condiviso.impegniDiOggi()
            guard !impegni.isEmpty else { return nil }
            let eventi: [[String: String]] = impegni.map { i in
                let minuti = max(0, Int(i.m.rounded()))
                return ["titolo": i.nome, "inizio": String(format: "%02d:%02d", minuti / 60 % 24, minuti % 60)]
            }
            guard let d = try? JSONSerialization.data(withJSONObject: ["eventi": eventi]) else { return nil }
            return String(data: d, encoding: .utf8)
        }
        return await raccolta.attendi(fino: 0.8)
    }

    /// `unico`: idea D, la frase parte come audio in questa stessa richiesta (la trascrizione arriva con «trascritto»).
    private func turno(nuovoTentativo: Bool, unico: (audio: Data, canale: CanaleUnico)? = nil) async {
        // idea D: chi aspetta il testo della frase (l'aggiunta) non resta mai appeso, qualunque cosa succeda qui
        defer { unico?.canale.consegna(TrascrittoOrologio(testo: nil, errore: nil, vuoto: false)) }
        var token = PortachiaviOrologio.leggi()
        if token.isEmpty {
            stato = "Chiedo la parola d'ordine all'iPhone…"
            _ = await PonteOrologio.condiviso.chiediToken()
            token = PortachiaviOrologio.leggi()
            if token.isEmpty {
                fallisci("Non ho ancora la parola d'ordine, Sir. Apra JARVIS sull'iPhone e riprovi.")
                return
            }
        }
        // 25 ott, crash della 27: l'orologio (arm64_32) ha Int a 32 bit; i millisecondi dal 1970 (~1,76 bilioni) non ci stanno
        // e Int(...) chiudeva l'app appena preparata la domanda. Per «fine» si usa Int64.
        do {
            var corpo: [String: Any] = ["messaggi": storia, "dispositivo": "orologio", "strumenti_client": JarvisOrologio.strumenti,
                                        "strumenti_client_def": [RegiaPolso.definizione, PianoPolso.definizione],          // 12.0 (10): la regia al polso
                                        "schermo": RegiaPolso.condivisa.catalogo()]
            if let u = unico {
                // idea D: la cronologia come la preparerebbe `chiedi`, senza la domanda nuova (la aggiunge il cervello con la nota)
                corpo["messaggi"] = storiaSenzaDomanda(prima: u.canale.prima)
                corpo["audio_domanda"] = u.audio.base64EncodedString()
                corpo["formato_audio"] = "m4a"
                // 12 nov (A1): se la frase di prima era rimasta a metà, quella nuova la continua
                corpo["prefisso_domanda"] = (u.canale.prima.map { JarvisOrologio.notaInterruzione($0) } ?? "") + (fraseIncompletaValida.map { $0 + " " } ?? "")
                corpo["a_voce"] = true
                corpo["capisce_aspetto"] = true
                // 12 nov (P5, come l'iPhone): l'orologio sa tacere se la frase non era per JARVIS; questa l'ha presa l'ascolto in
                // attesa, senza tocco (il cervello tace solo se dentro non c'è «Jarvis»)
                corpo["capisce_silenzio"] = true
                if u.canale.silenzioso {
                    corpo["ascolto_libero"] = true
                    // 12.0 (10): quanto dopo la sua ultima risposta (il seguito è quasi sempre per JARVIS)
                    if let s = FineFrase.dopoRisposta(fine: fineUltimaRisposta, inizio: inizioUltimaFrase) { corpo["dopo_risposta_s"] = s }
                }
                corpo["arbitro"] = ["id": ImpostazioniOrologio.idDispositivo, "fine": Int64(fineVoce.timeIntervalSince1970 * 1000)] as [String: Any]
            } else if domandaAVoce {
                // idea B: se anche il Mac (o l'iPhone) ha sentito la stessa frase, il cervello fa rispondere uno solo
                corpo["a_voce"] = true
                // 12 nov (A1): il cervello può dire che il signore non ha finito; P6: la frase a metà rimandata, la domanda sul punto
                if dopoAspettoTurno { corpo["dopo_aspetto"] = true } else { corpo["capisce_aspetto"] = true }
                corpo["capisce_silenzio"] = true         // 12 nov (P5)
                if liberaTurno {
                    corpo["ascolto_libero"] = true
                    if let s = FineFrase.dopoRisposta(fine: fineUltimaRisposta, inizio: inizioUltimaFrase) { corpo["dopo_risposta_s"] = s }   // 12.0 (10)
                }
                if let r = recuperoTurno { corpo["recupero"] = r }   // 12.0 (10): recupero dopo un silenzio sbagliato
                corpo["arbitro"] = ["id": ImpostazioniOrologio.idDispositivo, "fine": Int64(fineVoce.timeIntervalSince1970 * 1000)] as [String: Any]
            }
            // 13 nov (il signore: «A», il briefing già pronto), come sull'iPhone: «Briefing a voce» porta con sé la salute (dall'orologio)
            // e gli impegni di oggi (dall'iPhone), letti insieme in 0,8 s al massimo mentre l'orologio cerca la posizione (prova dei tre
            // punti: prima dopo); il cervello risponde in un passaggio solo
            let raccoltaBriefing: Task<[String: String], Never>?
            if unico == nil, storia.last?["role"] == "user", storia.last?["content"]?.lowercased().contains("il briefing per favore") == true {
                raccoltaBriefing = Task { await self.datiBriefingPolso() }
            } else {
                raccoltaBriefing = nil
            }
            let posizione = await PosizioneOrologio.attuale()      // dove si trova il signore: serve alla seconda memoria
            if let posizione { corpo["posizione"] = posizione }
            // 13 nov (12.0 (17)): la Salute letta mentre parlava va con la domanda; il cervello la usa solo se la domanda è sulla
            // salute (watchOS non ha le parole dal vivo: qui non si sa ancora di cosa parla)
            if raccoltaBriefing == nil, let salute = await SalutePronta.perDomanda(attesa: 0.5) { corpo["salute_pronta"] = salute }
            if let raccoltaBriefing {
                corpo["briefing"] = true
                corpo["briefing_telefono"] = await raccoltaBriefing.value
            }
            if unico == nil { iniziaFlussoVoce() }               // col giro unico la voce si prepara quando la frase è accettata
            // 14 nov (più passi senza guida): un piano fa più giri col cervello (era 5, come sull'iPhone ora 12)
            for _ in 0..<12 {
                switch try await flussoConRitentativi(token: token, corpo: corpo, richiesta: UUID().uuidString, canale: unico?.canale) {
                case .fine(let testo):
                    guard !Task.isCancelled else { return }
                    risposta = TagVoce.togli(testo)                               // i toni della voce non si vedono
                    rispostaGrezza = ""
                    stato = nil
                    storia.append(JarvisOrologio.battuta("assistant", TagVoce.togli(testo)))
                    rispostaInStoria = true                                      // se ora la interrompe, qui si segna il punto
                    compito = nil
                    riascolta = true                                             // detta la risposta, riascolta da solo
                    if JarvisOrologio.cosaVera(azioniTurno) { congedoDopo = true }   // 13.0: detta la risposta, forse il congedo
                    if giaParlato { chiudiFlussoVoce() } else { parla(testo) }   // già partito a frasi: dice solo il resto
                    return
                case .nonAutorizzato:
                    if nuovoTentativo, await PonteOrologio.condiviso.chiediToken(soloDiretta: true) {
                        await turno(nuovoTentativo: false, unico: unico)   // l'iPhone aveva una parola d'ordine più recente
                    } else {
                        fallisci("La parola d'ordine non coincide, Sir. La controlli nell'app JARVIS sull'iPhone.")
                    }
                    return
                case .errore(let messaggio):
                    fallisci(messaggio)
                    return
                case .doppione:
                    doppione()                                   // idea B: risponde un altro dispositivo
                    return
                case .lascia(let testo):
                    // idea D: la frase è un comando dell'orologio (o va detta diversamente): la richiesta è già chiusa, si fa
                    // come con la strada di prima, con il testo già trascritto
                    await dopoTrascrizione(Task { TrascrittoOrologio(testo: testo, errore: nil, vuoto: false) }, eco: nil, prima: nil)
                    return
                case .soloTesto:
                    return                                       // idea D: il testo serviva all'aggiunta, che riparte da sé
                case .silenzio:
                    tornaInAttesaMuto()                          // 26 ott sera: era solo rumore, JARVIS resta in attesa senza dire niente
                    return
                case .nonPerMe:
                    guard !Task.isCancelled else { return }
                    silenzioDalCervello()                        // 12 nov (P5): la frase non era per JARVIS: non dice niente
                    return
                case .aspetto:
                    // 12 nov (A1): il cervello dice che il signore non aveva finito («gli ho detto…»): niente risposta, l'orologio
                    // lo riascolta e la frase dopo continua questa. P6 (revisione del dialogo, come l'iPhone): se tace, verso i 3
                    // secondi dalla sua ultima parola JARVIS chiede il pezzo che manca (prima «Mi dica, Sir» dopo 5 secondi)
                    guard !Task.isCancelled else { return }
                    if storia.last?["role"] == "user" { storia.removeLast() }
                    if !domanda.isEmpty { fraseIncompleta = (domanda, Date()) }
                    inCorso = nil
                    compito = nil
                    stato = nil
                    flussoAperto = false
                    fase = .attesa
                    let resta = max(1.2, 3.0 - Date().timeIntervalSince(fineVoce))
                    Task { await self.ascolta(limiteInizio: resta, aspetta: .fraseAMeta) }
                    return
                case .ripiega:
                    // idea D: il cervello non è riuscito a trascrivere: la strada di prima (le orecchie in cloud, più servizi in gara)
                    guard let u = unico else { fallisci("Non sono riuscito a trascrivere, Sir. Riprovi."); return }
                    let (testo, errore) = await JarvisOrologio.trascrivi(u.audio, token: token, indirizzo: JarvisOrologio.indirizzoAscolto)
                    let esito = TrascrittoOrologio(testo: testo, errore: errore, vuoto: false)
                    if u.canale.silenzioso {                     // partita da sola: solo con parole vere
                        // 13.7 · RISERVATO: solo una frase che lo chiama per nome
                        guard errore == nil, JarvisOrologio.paroleVere(testo ?? ""), !riservato || JarvisOrologio.chiamaJarvis(testo ?? "") else {
                            u.canale.consegna(esito); tornaInAttesaMuto(); return
                        }
                        u.canale.silenzioso = false
                    }
                    u.canale.consegna(esito)
                    if u.canale.soloTesto { return }
                    await dopoTrascrizione(Task { esito }, eco: nil, prima: nil)
                    return
                case .client(let e):
                    // il cervello chiede all'orologio di eseguire uno strumento (es. leggere i battiti)
                    let richieste = e["richieste"] as? [[String: Any]] ?? []
                    var risultati = e["risultati_server"] as? [[String: Any]] ?? []
                    for q in richieste {
                        try Task.checkCancellation()
                        let (contenuto, errore) = await eseguiStrumento(q["name"] as? String ?? "", q["input"] as? [String: Any] ?? [:])
                        risultati.append(["tool_use_id": q["id"] as? String ?? "", "content": contenuto, "is_error": errore])
                    }
                    try Task.checkCancellation()
                    let lavoro: Any = e["lavoro"] ?? [Any]()
                    let modello: Any = e["modello"] ?? ""
                    let azioniFatte: Any = e["azioni"] ?? [Any]()
                    let detto: Any = e["detto"] ?? ""
                    let continua: [String: Any] = ["lavoro": lavoro, "risultati": risultati,
                                                   "modello": modello, "azioni": azioniFatte, "detto": detto]
                    corpo = ["messaggi": [Any](), "dispositivo": "orologio", "strumenti_client": JarvisOrologio.strumenti,
                             "strumenti_client_def": [RegiaPolso.definizione, PianoPolso.definizione], "continua": continua]
                    if let posizione { corpo["posizione"] = posizione }
                    if let salute = await SalutePronta.perDomanda(attesa: 0) { corpo["salute_pronta"] = salute }   // 13 nov (12.0 (17))
                }
            }
            fallisci("Mi sono perso in troppi passaggi, Sir. Riformuli pure.")
        } catch {
            if Task.isCancelled { return }
            if let e = error as? URLError, e.code == .cancelled { return }
            fallisci(JarvisOrologio.spiegaErroreRete(error))
        }
    }

    /// Se la linea cade (o scade il tempo), riprova da sola fino a quattro volte (pause 1, 2, 4 s) con lo stesso numero di richiesta,
    /// così il cervello riconosce il doppione. Al secondo inciampo JARVIS lo dice a voce.
    private func flussoConRitentativi(token: String, corpo: [String: Any], richiesta: String, canale: CanaleUnico? = nil) async throws -> Esito {
        var tentativo = 0
        while true {
            do {
                return try await flusso(token: token, corpo: corpo, richiesta: richiesta, canale: canale)
            } catch let e as URLError where JarvisOrologio.lineaCaduta(e) && tentativo < 3 {
                tentativo += 1
                risposta = ""                                 // quello arrivato a metà si butta: la risposta ricomincia intera
                rispostaGrezza = ""
                zittisci()
                fase = .elaboro                               // sta ancora lavorando: niente «attesa» a metà
                iniziaFlussoVoce()
                switch tentativo {
                case 1: stato = "Connessione persa, riprovo…"
                case 2:
                    stato = "La linea fa i capricci, insisto…"
                    parlaInciso("Un attimo, Sir: la linea fa i capricci. Insisto.")
                default: stato = "Ultimo tentativo…"
                }
                try await Task.sleep(for: .seconds(Double(1 << (tentativo - 1))))
            }
        }
    }

    nonisolated private static func lineaCaduta(_ e: URLError) -> Bool {
        [.networkConnectionLost, .timedOut, .notConnectedToInternet, .cannotConnectToHost, .cannotFindHost,
         .dnsLookupFailed, .secureConnectionFailed, .resourceUnavailable].contains(e.code)
    }

    nonisolated private static func spiegaErroreRete(_ e: Error) -> String {
        guard let u = e as? URLError else { return "Non raggiungo il mio cervello, Sir. Riprovi tra un momento." }   // 15.0 (19): niente testo di sistema
        switch u.code {
        case .networkConnectionLost: return "Il server è irraggiungibile, Sir: ho insistito quattro volte, la linea non ha collaborato. Mi conceda un momento e me lo richieda."
        case .timedOut: return "Il mio cervello non ha risposto in tempo, Sir, nemmeno al quarto tentativo. Riprovi tra poco."
        case .notConnectedToInternet: return "Siamo senza rete, Sir. Appena torna il campo sono di nuovo operativo."
        case .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed: return "Non raggiungo il mio cervello, Sir: la rete c'è ma non mi fa passare. Riprovi tra un momento."
        default: return "Un intoppo di rete, Sir. Riprovi tra un momento."   // 15.0 (19): senza il codice numerico
        }
    }

    /// Una frase detta a voce senza cambiare fase (per gli avvisi mentre sta ancora lavorando): voce dell'orologio, subito.
    private func parlaInciso(_ testo: String) {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .spokenAudio)
        try? s.setActive(true)
        let u = AVSpeechUtterance(string: testo)
        u.voice = AVSpeechSynthesisVoice(language: "it-IT")
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 1.03
        u.volume = volumeVoce
        sintesiInciso.speak(u)
    }

    private func flusso(token: String, corpo: [String: Any], richiesta: String, canale: CanaleUnico? = nil) async throws -> Esito {
        guard let url = URL(string: ImpostazioniOrologio.indirizzo) else { return .errore("Indirizzo del cervello non valido.") }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 90
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(token, forHTTPHeaderField: "x-jarvis-token")
        req.setValue(richiesta, forHTTPHeaderField: "x-richiesta")
        req.httpBody = try JSONSerialization.data(withJSONObject: corpo)

        let (righe, resp) = try await URLSession.shared.bytes(for: req, delegate: canale?.presa)
        let codice = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if codice == 401 { return .nonAutorizzato }
        guard codice == 200 else {
            if let canale, canale.esito == nil { canale.presa.chiudi(); return .ripiega }   // idea D: la strada di prima
            return .errore("Il mio cervello ha avuto un intoppo, Sir. Riprovi tra un momento.")   // 15.0 (20): senza il codice, come l'iPhone
        }

        for try await riga in righe.lines {
            try Task.checkCancellation()
            guard let dati = riga.data(using: .utf8),
                  let e = (try? JSONSerialization.jsonObject(with: dati)) as? [String: Any],
                  let tipo = e["t"] as? String else { continue }
            switch tipo {
            case "testo":
                if let pezzo = e["d"] as? String {
                    rispostaGrezza += pezzo
                    risposta = TagVoce.togli(rispostaGrezza, inCorso: true)      // a schermo senza i toni; la voce li riceve tutti
                    stato = nil
                    accodaPezzo(pezzo)
                }
            case "stato":
                stato = e["d"] as? String
                diciPrimaDelloStrumento()                                    // punto 1: il cervello sta usando uno strumento
            case "immagini":
                let nuove = (e["d"] as? [[String: Any]] ?? []).compactMap { d -> FotoOrologio? in
                    guard let m = (d["miniatura"] ?? d["grande"]) as? String else { return nil }
                    return FotoOrologio(url: m, grande: d["grande"] as? String, pagina: d["pagina"] as? String, titolo: d["titolo"] as? String)
                }
                immagini = Array((immagini + nuove).prefix(10))
            case "fine":
                azioniTurno = e["azioni"] as? [String] ?? []                  // 13.0: per il congedo (una cosa vera fatta?)
                return .fine(e["testo"] as? String ?? rispostaGrezza)
            case "errore":
                return .errore(e["d"] as? String ?? "Un intoppo tecnico, Sir.")
            case "client":
                diciPrimaDelloStrumento()                                    // punto 1: tocca all'orologio eseguire uno strumento
                return .client(e)
            case "doppione":
                return .doppione
            case "aspetto":
                return .aspetto                          // 12 nov (A1): il signore non ha finito di parlare
            case "silenzio":
                return .nonPerMe                         // 12 nov (P5): la frase presa in attesa non era per JARVIS
            case "trascritto":
                // idea D: la frase detta, trascritta dal cervello dentro questa stessa richiesta
                guard let canale, canale.esito == nil else { break }   // un nuovo tentativo dopo la linea caduta: già fatto
                let t = (e["d"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if t.isEmpty, e["errore"] != nil { canale.presa.chiudi(); return .ripiega }
                if canale.silenzioso {                                 // partita da sola in attesa: si va avanti solo con parole vere
                    // 13.7 · RISERVATO: solo una frase che lo chiama per nome (le altre restano fuori, come un rumore)
                    guard JarvisOrologio.paroleVere(t), !riservato || JarvisOrologio.chiamaJarvis(t) else { livelloUltimaFrase = nil; canale.consegna(TrascrittoOrologio(testo: nil, errore: nil, vuoto: true)); canale.presa.chiudi(); return .silenzio }
                    canale.silenzioso = false
                }
                imparaVoce(t)                                          // build 30: parole vere → la sua voce abituale
                canale.consegna(TrascrittoOrologio(testo: t, errore: nil, vuoto: false))
                if canale.soloTesto { canale.presa.chiudi(); return .soloTesto }
                guard accettaUnico(t, canale: canale) else { canale.presa.chiudi(); return .lascia(t) }
            default:
                break
            }
        }
        return .errore("La risposta si è interrotta a metà, Sir. Riprovi.")
    }

    // MARK: Idea D (25 ott): la frase in audio insieme alla richiesta della risposta

    /// Le orecchie in cloud della strada di prima (la funzione jarvis-ascolto).
    static var indirizzoAscolto: String {
        let base = ImpostazioniOrologio.indirizzo
        return base.hasSuffix("/jarvis") ? base + "-ascolto" : base.replacingOccurrences(of: "/jarvis", with: "/jarvis-ascolto")
    }

    /// Il cervello si sveglia (la prima domanda non paga l'avvio) e dice se sa fare il giro unico.
    nonisolated static func riscalda(token: String, indirizzo: String) async {
        guard !token.isEmpty, let url = URL(string: indirizzo) else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 10
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(token, forHTTPHeaderField: "x-jarvis-token")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["sveglia": true])
        guard let (d, r) = try? await URLSession.shared.data(for: req), (r as? HTTPURLResponse)?.statusCode == 200,
              let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] else { return }
        UserDefaults.standard.set(o["giro_unico"] as? Bool ?? false, forKey: "giroUnicoCervello")
    }

    /// La cronologia che `chiedi` manderebbe, senza la domanda nuova: il cervello la aggiunge con la nota, uguale.
    private func storiaSenzaDomanda(prima: String?) -> [[String: String]] {
        var base = storia
        if base.last?["role"] == "user", prima == nil { base.removeLast() }
        base.append(["role": "user", "content": ""])
        base = Array(base.suffix(20))                    // 12 nov: come `chiedi` (20 battute)
        while base.first?["role"] == "assistant" { base.removeFirst() }
        base.removeLast()
        return base
    }

    /// La frase trascritta va al cervello così com'è (come `dopoTrascrizione` → `chiedi(testo, aVoce: true)`)? Non se è un
    /// comando dell'orologio, una frase dell'iPhone, l'interprete, «piano»/«voce normale», un ordine di silenzio o solo «aspetta».
    private func eDomandaSemplice(_ testo: String) -> Bool {
        guard !testo.isEmpty else { return false }
        if let d = ComandoDedicato.riconosci(testo), d != .salvaLuogo { return false }
        // 22 dic (debug): le chiamate non erano qui: col giro unico «chiamami alle 8» dal polso andava al cervello e non si programmava
        if ChiamateAVoce.capisci(FineFrase.ultimaIntenzione(testo), consuma: false) != nil { return false }
        if JarvisOrologio.fraseDellIPhone(testo) != nil { return false }
        var comando = FineFrase.comandoComposto(testo) ? nil : ComandoVocale.riconosci(testo)
        if case .rapido(let a)? = comando {
            switch a {
            case .diario, .confidente: return false
            case .cucina, .riunione, .video, .occhiFlash, .indiceFoto: comando = nil
            }
        }
        if case .apri(_)? = comando { return false }
        if case .pagina? = comando { return false }                 // MARK X: Studio e Social
        if RegiaPolso.condivisa.tastoDetto(testo) != nil { return false }   // 12.0 (10): i tasti della musica (12.0 (12): anche dopo un'interruzione)
        if case .interprete(let codice)? = comando,
           ComandoVocale.lingueAVoce.first(where: { $0.codice == codice })?.parole.first != nil { return false }
        if Dialogo.volume(testo).cambio != nil { return false }
        if Self.eSoloSilenzio(testo) || Seguito.soloAspetta(testo) { return false }
        return true
    }

    /// Idea D: la frase arrivata con «trascritto» è una domanda normale: la si accetta come farebbe `chiedi(testo, aVoce: true)`,
    /// ma senza un'altra richiesta, perché la risposta sta già arrivando in questa. Falso: si chiude e si fa come prima.
    private func accettaUnico(_ testo: String, canale: CanaleUnico) -> Bool {
        // 12.0 (10): un richiamo dopo il silenzio («ci sei?») o «dicevi?» si fa in `chiedi`, che sa cosa farne (con o senza nome)
        let richiamo = fraseTaciutaValida() != nil && FineFrase.richiamoDopoSilenzio(testo) != nil
        let riprende = ripresaValida().map { FineFrase.chiedeDiContinuare(testo, dopoDomanda: $0.suDomanda, libera: canale.presaInAttesa) } ?? false
        if richiamo || riprende { liberaProssima = canale.presaInAttesa; return false }
        guard fase == .elaboro, eDomandaSemplice(testo) else { return false }
        let prima = Date().timeIntervalSince(quandoDaUnire) < Dialogo.validitaInterruzione ? daUnire : nil
        guard prima == canale.prima else { return false }   // nel frattempo è cambiata la domanda interrotta: la strada di prima
        sospesa = nil
        riascolta = false
        dopoAspetta = .no
        daUnire = nil
        zittisci()
        // 12 nov (A1): la frase rimasta a metà e il suo seguito sono una domanda sola (il cervello l'ha già ricevuta così)
        let completa = (fraseIncompletaValida.map { $0 + " " } ?? "") + testo
        fraseIncompleta = nil
        schermoPrima = (domanda: domanda, risposta: risposta, immagini: immagini)   // 12 nov (P5)
        dialogoSegna(testo)                                      // 13.0: la fretta delle frasi secche, niente congedo in arrivo
        domanda = completa
        risposta = ""
        rispostaGrezza = ""
        immagini = []
        stato = nil
        fase = .elaboro
        rispostaInStoria = false
        if storia.last?["role"] == "user", prima == nil { storia.removeLast() }
        storia.append(JarvisOrologio.battuta("user", prima.map { JarvisOrologio.notaInterruzione($0) + completa } ?? completa))
        inCorso = testo
        storia = Array(storia.suffix(20))
        while storia.first?["role"] == "assistant" { storia.removeFirst() }
        domandaAVoce = true
        iniziaFlussoVoce()
        return true
    }

    /// Idea B (25 ott): la stessa frase l'ha sentita anche un altro dispositivo e risponde lui: l'orologio tace e torna in attesa.
    private func doppione() {
        guard !Task.isCancelled else { return }
        inCorso = nil
        compito = nil
        stato = nil
        if storia.last?["role"] == "user" { storia.removeLast() }   // la domanda la tiene chi risponde
        domanda = ""
        risposta = ""
        rispostaGrezza = ""
        riascolta = false
        zittisci()
        fase = .attesa
    }

    private func fallisci(_ messaggio: String) {
        guard !Task.isCancelled else { return }   // fermato o sostituito da una nuova domanda: non tocca nulla
        inCorso = nil
        compito = nil
        stato = nil
        // Decisione 38a (24 ott), come sull'iPhone (`concludiConErrore`): l'errore arriva a risposta già cominciata. Il pezzo
        // già arrivato resta a schermo e in cronologia con l'errore sotto; le frasi intere già in coda si dicono fino in fondo,
        // la frase rimasta a metà no, e poi JARVIS dice l'errore. Prima `parla` zittiva tutto: il pezzo spariva sotto l'errore
        // e JARVIS si interrompeva a metà frase.
        let parziale = risposta.trimmingCharacters(in: .whitespacesAndNewlines)   // già senza i toni della voce
        guard !parziale.isEmpty else {
            if storia.last?["role"] == "user" { storia.removeLast() }   // la domanda senza risposta non resta in cronologia
            risposta = messaggio
            flussoAperto = false
            parla(messaggio)
            return
        }
        risposta = parziale + "\n\n" + messaggio
        rispostaGrezza = ""
        if storia.last?["role"] == "user" { storia.append(JarvisOrologio.battuta("assistant", risposta)) }
        rispostaInStoria = false                       // un errore non è una risposta da completare (sull'iPhone idTurno = nil)
        if giaParlato {
            bufferFrase = ""                           // la frase rimasta a metà non si dice: si passa all'errore
            accodaFrase(messaggio)                     // dopo le frasi già in coda, nella stessa voce a frasi (la coda la legge
            flussoAperto = false                       // `leggiCoda`, che finita la coda torna in attesa come a fine risposta)
        } else {
            flussoAperto = false
            parla(messaggio)                           // nessuna frase ancora partita: si dice solo l'errore
        }
    }

    // MARK: Voce: prima quella di JARVIS dal cloud, se non arriva la voce dell'orologio

    private func parla(_ testo: String) {
        zittisci()
        turnoVoce += 1
        let mio = turnoVoce
        fase = .parlo
        Task {
            let token = PortachiaviOrologio.leggi()
            let audio = await JarvisOrologio.scaricaVoce(testo, token: token, indirizzo: ImpostazioniOrologio.indirizzo)
            guard mio == turnoVoce, fase == .parlo else { return }   // nel frattempo interrotto o nuova domanda
            attivaAudio()
            if let audio, let p = try? AVAudioPlayer(data: audio) {
                p.delegate = self
                lettore = p
                p.volume = volumeVoce
                Volume.segui(p)
                if p.play() { avviaMonitor(); ecoMonitor += " " + testo; return }
                lettore = nil
            }
            let pulita = TagVoce.togli(testo)                             // la voce dell'orologio non sa dire i toni
            if pulita.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { voceFinita(); return }
            let u = AVSpeechUtterance(string: pulita)
            u.voice = AVSpeechSynthesisVoice(language: "it-IT")
            u.rate = AVSpeechUtteranceDefaultSpeechRate * 1.03
        u.volume = volumeVoce
            sintesi.speak(u)
            avviaMonitor()
            ecoMonitor += " " + testo
        }
    }

    private func zittisci() {
        ascoltaDopoNotifica = false                  // 15.0 (16): un'altra voce o un'interruzione: niente ascolto da solo
        turnoVoce += 1
        lettoreCoda?.cancel()
        lettoreCoda = nil
        for v in codaVoce { v.audio.cancel() }
        codaVoce.removeAll()
        bufferFrase = ""
        giaParlato = false
        flussoAperto = false
        fraseInVoce = false
        orecchioSospeso = false
        fineFrase?.resume()
        fineFrase = nil
        fermaMonitor()                       // 13 nov: toglie anche la voce abbassata e l'attesa
        lettore?.stop()
        lettore = nil
        sintesi.stopSpeaking(at: .immediate)
        sintesiInciso.stopSpeaking(at: .immediate)
        if fase == .parlo { fase = .attesa }
    }

    fileprivate func voceFinita() {
        if let c = fineFrase { fineFrase = nil; c.resume(); return }   // modalità a frasi: passa alla prossima
        guard fase == .parlo else { return }
        inCorso = nil                                  // detta tutta: da qui una frase nuova è una domanda nuova
        fermaMonitor()
        lettore = nil
        fase = .attesa
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        if dopoAspetta == .miDica {                    // detto «Mi dica, Sir»: lo ascolto, con 5 secondi per cominciare
            Task {
                try? await Task.sleep(for: .milliseconds(250))     // la coda della voce non entra nel microfono
                if fase == .attesa { await ascolta(limiteInizio: Dialogo.silenzioDopoAspetta, aspetta: .miDica) }
            }
            return
        }
        if ascoltaDopoNotifica {                       // 15.0 (16) · issue 42: detta la notifica, ascolta la risposta
            ascoltaDopoNotifica = false
            Task {
                try? await Task.sleep(for: .milliseconds(250))     // la coda della voce non entra nel microfono
                if fase == .attesa { await ascolta() }
            }
            return
        }
        dopoRisposta()
    }

    /// «Aspetta» e poi silenzio (deciso dal signore, 24 ott): «Mi dica, Sir», poi lo ascolta. Come sull'iPhone.
    private func miDica() {
        dopoAspetta = .miDica
        riascolta = false
        parla(Dialogo.miDica)
    }

    // MARK: Voce a frasi

    private func iniziaFlussoVoce() {
        attaccoRipresa = nil                             // 12.0 (10)
        bufferFrase = ""
        giaParlato = false
        flussoAperto = true
        dettoFinora = ""
        frasiVoce = []
    }

    /// Ogni pezzo di testo in arrivo: appena c'è una frase completa (almeno 20 caratteri), parte la sua voce.
    private func accodaPezzo(_ pezzo: String) {
        guard flussoAperto else { return }
        bufferFrase += pezzo
        while let fine = JarvisOrologio.fineDiFrase(in: bufferFrase) {
            let frase = String(bufferFrase[..<fine]).trimmingCharacters(in: .whitespacesAndNewlines)
            bufferFrase = String(bufferFrase[fine...])
            if !frase.isEmpty { accodaFrase(frase) }
        }
    }

    nonisolated private static func fineDiFrase(in testo: String) -> String.Index? {
        var i = testo.startIndex
        while i < testo.endIndex {
            let c = testo[i]
            let dopo = testo.index(after: i)
            if ".!?\n".contains(c), testo.distance(from: testo.startIndex, to: i) >= 20,
               dopo < testo.endIndex, testo[dopo] == " " || testo[dopo] == "\n" || c == "\n" {
                return dopo
            }
            i = dopo
        }
        return nil
    }

    private func accodaFrase(_ frase: String) {
        let token = PortachiaviOrologio.leggi()
        let indirizzo = ImpostazioniOrologio.indirizzo
        // punto 4 (24 ott): le ultime due frasi già dette della risposta, così l'intonazione continua come sull'iPhone
        let p = frasiVoce.suffix(2).joined(separator: " ")
        let prima: String? = p.isEmpty ? nil : String(p.suffix(300))
        frasiVoce.append(frase)
        let audio = Task { await JarvisOrologio.scaricaVoce(frase, token: token, indirizzo: indirizzo, prima: prima) }   // si scarica subito, in parallelo
        codaVoce.append((frase, audio))
        if !giaParlato {
            giaParlato = true
            turnoVoce += 1
            fase = .parlo
            attivaAudio()
        }
        if lettoreCoda == nil {
            let mio = turnoVoce
            lettoreCoda = Task { await self.leggiCoda(turno: mio) }
        }
    }

    /// La risposta è finita: quello che resta nel buffer diventa l'ultima frase.
    private func chiudiFlussoVoce() {
        let resto = bufferFrase.trimmingCharacters(in: .whitespacesAndNewlines)
        bufferFrase = ""
        if !resto.isEmpty { accodaFrase(resto) }
        flussoAperto = false
        if lettoreCoda == nil && codaVoce.isEmpty { voceFinita() }
    }

    /// Punto 1 (24 ott, approvato): il cervello si ferma per usare uno strumento (evento `stato` o `client`): la frase già
    /// scritta («Guardo.», «Ascolto.», «Un attimo, controllo.») si dice subito, come sull'iPhone, anche se è più corta dei
    /// 20 caratteri della voce a frasi. Prima restava ferma e usciva attaccata alla risposta dopo lo strumento.
    /// Solo una frase finita (punto, ! ? … :); `tutto`: anche un pezzo senza punto (prima di Shazam, come l'iPhone).
    private func diciPrimaDelloStrumento(tutto: Bool = false) {
        guard flussoAperto else { return }
        let resto = bufferFrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let ultimo = resto.last, tutto || ".!?…:".contains(ultimo) else { return }
        bufferFrase = ""
        accodaFrase(resto)
    }

    /// Prima di Shazam, come sull'iPhone (`aspettaFineVoce`): finisce di dire la frase già partita («Ascolto.») e poi tace,
    /// con l'orecchio spento. Shazam non deve sentire JARVIS, e la musica della stanza non deve sembrare il signore che
    /// parla sopra: prima, con l'orecchio acceso durante il riconoscimento, la musica fermava la risposta e Shazam si perdeva.
    private func aspettaFineVoce() async {
        diciPrimaDelloStrumento(tutto: true)
        orecchioSospeso = true
        riprendiVoce()                       // 13 nov: se si era fermato per lui («sì»), riparte: la frase deve finire, non restare sospesa
        fermaMonitor()
        for _ in 0..<80 where fraseInVoce || !codaVoce.isEmpty {        // al massimo 8 secondi
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard !Task.isCancelled else { return }          // fermato nel frattempo: la fase è già di chi è venuto dopo
        if fase == .parlo { fase = .elaboro }            // mentre ascolta la musica il reattore pensa (come sull'iPhone)
    }

    private func leggiCoda(turno mio: Int) async {
        while mio == turnoVoce {
            if codaVoce.isEmpty {
                if !flussoAperto { break }                       // finito di scrivere e di dire
                try? await Task.sleep(for: .milliseconds(80))   // aspetta la prossima frase
                continue
            }
            let (frase, scarico) = codaVoce.removeFirst()
            fraseInVoce = true                         // si scarica o si sta dicendo (Shazam aspetta che finisca)
            defer { if mio == turnoVoce { fraseInVoce = false } }
            let audio = await scarico.value
            guard mio == turnoVoce else { return }
            // 13 nov: JARVIS è fermo ad aspettare il signore: la frase dopo parte solo quando riprende (o finisce qui se è un'interruzione)
            while fermoDa != nil, mio == turnoVoce { try? await Task.sleep(for: .milliseconds(50)) }
            guard mio == turnoVoce else { return }
            if sintesiInciso.isSpeaking { sintesiInciso.stopSpeaking(at: .immediate) }   // arriva la risposta: l'avviso tace
            var partito = false
            if let audio, let p = try? AVAudioPlayer(data: audio) {
                p.delegate = self
                lettore = p
                p.volume = volumeVoce
                Volume.segui(p)
                partito = p.play()
            }
            if !partito {
                let pulita = TagVoce.togli(frase)                             // la voce dell'orologio non sa dire i toni
                if pulita.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { continue }   // solo un tono: niente da dire
                let u = AVSpeechUtterance(string: pulita)
                u.voice = AVSpeechSynthesisVoice(language: "it-IT")
                u.rate = AVSpeechUtteranceDefaultSpeechRate * 1.03
        u.volume = volumeVoce
                sintesi.speak(u)
            }
            avviaMonitor()
            ecoMonitor += " " + frase                  // se il signore interrompe, queste parole sono nella registrazione
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in fineFrase = c }
            if mio == turnoVoce, frase != attaccoRipresa { dettoFinora += " " + frase }   // detta fino in fondo (interrotta: turnoVoce è già cambiato)
        }
        guard mio == turnoVoce else { return }
        inCorso = nil                                  // risposta letta tutta (a frasi): da qui una frase nuova è una domanda nuova
        lettoreCoda = nil
        lettore = nil
        if fase == .parlo {
            fermaMonitor()
            fase = .attesa
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            dopoRisposta()
        }
    }

    private var conOrecchio: Bool {
        ImpostazioniOrologio.interruzioneVocale && AVAudioApplication.shared.recordPermission == .granted
    }

    private func attivaAudio() {
        if aggiuntaMuta { concludiMuta(spegniAudio: false) } else { chiudiAggiunta(spegniAudio: false) }   // JARVIS risponde: l'aggiunta in corso si valuta, l'attesa finisce
        let s = AVAudioSession.sharedInstance()
        if conOrecchio {
            try? s.setCategory(.playAndRecord, mode: .default)      // altoparlante e microfono insieme: parla e intanto ascolta
        } else {
            try? s.setCategory(.playback, mode: .spokenAudio)
        }
        try? s.setActive(true)
    }

    // MARK: Orecchio mentre parla: se il signore inizia a parlare, JARVIS tace e si mette in ascolto

    /// Il primo secondo serve a misurare quanto forte l'orologio sente sé stesso (poi il riferimento segue gli ultimi 3 secondi della
    /// sua voce); da lì in poi, un volume nettamente più alto per oltre mezzo secondo è la voce del signore. L'altoparlante è a un paio
    /// di centimetri dal microfono e l'orologio non cancella l'eco: al polso la sua voce deve essere più forte di quella di JARVIS.
    private func avviaMonitor() {
        guard conOrecchio, fase == .parlo, monitor == nil, !orecchioSospeso else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("orecchio.m4a")
        try? FileManager.default.removeItem(at: url)
        // M7: la stessa qualità dell'ascolto normale: se il signore interrompe, la sua frase si trascrive da questo file
        let impostazioni: [String: Any] = [AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: 16_000,
                                           AVNumberOfChannelsKey: 1, AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue]
        guard let r = try? AVAudioRecorder(url: url, settings: impostazioni) else { return }
        r.isMeteringEnabled = true
        guard r.record() else { return }
        monitor = r
        ecoMonitor = ""
        inizioParlato = Date()
        ecoSentita = []
        fondoPolso = 0
        colpiVoce = 0
        dimenticaPausaVoce()
        timerMonitor = Timer.vivo(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.controllaInterruzione() }
        }
    }

    private func fermaMonitor() {
        timerMonitor?.invalidate()
        timerMonitor = nil
        monitor?.stop()
        monitor = nil
        dimenticaPausaVoce()
    }

    private func controllaInterruzione() {
        guard fase == .parlo, let r = monitor else { fermaMonitor(); return }
        r.updateMeters()
        let livello = r.averagePower(forChannel: 0)
        // 14 nov (il signore: «ogni rumore lo ferma: si deve fermare solo per una voce umana che dice parole»). Al polso watchOS non ha
        // il riconoscimento delle parole dal vivo: le parole arrivano solo dalla trascrizione, a frase registrata (e se non ce ne sono
        // JARVIS riprende da dov'era). Qui si scartano almeno i suoni secchi: in un colpo sul tavolo, una porta, le dita che battono
        // tutta l'energia sta in un attimo e il picco supera la media di oltre 20 dB; la voce è continua (picco 8–15 dB sopra)
        let secco = r.peakPower(forChannel: 0) - livello > 20
        fondoPolso = min(fondoPolso, livello)
        // JARVIS sta suonando adesso (non fermo per il signore): solo allora il microfono dice quanto forte si sente lui
        let soloJarvis = fermoDa == nil && (lettore?.isPlaying == true || (sintesi.isSpeaking && !sintesi.isPaused))
        // taratura: nel primo secondo si misura quanto forte l'orologio sente JARVIS (così sento lui, non il signore)
        if Date().timeIntervalSince(inizioParlato) < 1.2 {
            if soloJarvis && !secco { segnaEco(livello) }      // 14 nov: un colpo non è la sua eco
            return
        }
        // 13 nov (prova dei tre punti, il signore: «fallo»): il riferimento è il più forte degli ultimi 3 secondi della sua voce in cui
        // si sentiva solo lui. Prima era il più forte del primo secondo, fisso: se il signore parlava proprio lì, la soglia restava alta
        // fino in fondo alla risposta e non lo si fermava più con la voce. Ora quel secondo esce dal conto dopo 3 secondi di JARVIS
        let eco = ecoSentita.max() ?? -160
        let soglia: Float
        if fermoDa != nil {
            // JARVIS è fermo ad aspettarlo: niente eco da superare, basta la sua voce sopra la stanza (prima doveva superare la voce
            // piena di JARVIS anche a JARVIS zitto, e l'interruzione non arrivava: dopo la pausa riprendeva)
            soglia = max(fondoPolso + 12, -50)
        } else {
            soglia = max(eco + 8, -38)
        }
        if secco {
            // un colpo: non conta né come voce né come silenzio (se il signore sta parlando, la sua voce continua a contare)
        } else if livello > soglia {
            colpiVoce += 1
            silenziVoce = 0
        } else {
            colpiVoce = 0
            silenziVoce += 1
            if soloJarvis { segnaEco(livello) }
        }
        if colpiVoce >= 3 { interrottoAVoce(); return }                          // oltre mezzo secondo: è lui
        // 14 nov: niente più voce abbassata. Dopo 0,4 s di voce continua JARVIS si ferma (sfumatura minima) e aspetta; se il signore
        // tace (0,4 s) o dopo 2,5 s fermo, riprende da dove era
        if colpiVoce == 2 { esitaVoce() }
        else if silenziVoce >= 2 || (fermoDa.map { Date().timeIntervalSince($0) > 2.5 } ?? false) { riprendiVoce() }
    }

    /// 13 nov: un controllo in cui si sentiva solo JARVIS a voce piena; se ne tengono gli ultimi 15 (3 secondi della sua voce).
    private func segnaEco(_ livello: Float) {
        ecoSentita.append(livello)
        if ecoSentita.count > 15 { ecoSentita.removeFirst(ecoSentita.count - 15) }
    }

    /// 14 nov: si ferma a metà frase, con una sfumatura minima (60 ms) e non più in dissolvenza.
    private func esitaVoce() {
        guard fermoDa == nil else { return }
        fermoDa = Date()
        // prova dei tre punti: si ferma solo la frase che sta suonando. Fra due frasi `lettore` è ancora quella appena finita, e
        // riprendendo ripartiva da capo: JARVIS ripeteva la frase (e la sua fine faceva saltare quella dopo)
        if let p = lettore, p.isPlaying {
            fraseInPausa = p
            p.setVolume(0, fadeDuration: 0.06)
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(70))
                guard let self, self.fermoDa != nil else { return }
                self.fraseInPausa?.pause()
            }
        }
        if sintesi.isSpeaking, !sintesi.isPaused { sintesi.pauseSpeaking(at: .word) }
    }

    /// 14 nov: riprende da dove era, con la voce piena in 80 ms (prima tornava su in tre decimi di secondo).
    private func riprendiVoce() {
        guard fermoDa != nil else { return }
        fermoDa = nil
        if let p = fraseInPausa, p === lettore {
            p.volume = 0
            p.play()
            p.setVolume(volumeVoce, fadeDuration: 0.08)
            Volume.segui(p)                          // il reattore torna a seguire la voce
        }
        fraseInPausa = nil
        if sintesi.isPaused { sintesi.continueSpeaking() }
        silenziVoce = 0
    }

    private func dimenticaPausaVoce() {
        fermoDa = nil
        fraseInPausa = nil
        silenziVoce = 0
    }

    private func interrottoAVoce() {
        // difetto 3: prima di segnare il taglio si ricorda la risposta com'era, per riprenderla se non era lui a parlare
        let completa: String? = rispostaInStoria && storia.last?["role"] == "assistant" ? storia.last?["content"] : nil
        sospesa = inCorso.map { RispostaSospesa(domanda: $0, completa: completa, detto: dettoFinora, storia: storia) }
        segnaInterruzione()
        inCorso = nil
        // M7: la frase del signore è già nella registrazione dell'orecchio (insieme alla voce di JARVIS, che poi si toglie):
        // si continua da lì, così le parole con cui l'ha interrotto non vanno perse. Prima il microfono ripartiva da capo
        // e il signore doveva ripetere la frase.
        let preso = monitor
        let eco = ecoMonitor
        timerMonitor?.invalidate()
        timerMonitor = nil
        monitor = nil                        // così zittisci() non lo ferma
        zittisci()
        compito?.cancel()
        compito = nil
        fase = .attesa
        stato = "La ascolto, Sir…"
        if let preso, preso.isRecording { continuaAscolto(preso, eco: eco) } else { Task { await self.ascolta() } }
    }

    nonisolated static func scaricaVoce(_ testo: String, token: String, indirizzo: String, prima: String? = nil) async -> Data? {
        guard !token.isEmpty, let url = URL(string: indirizzo) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 10
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(token, forHTTPHeaderField: "x-jarvis-token")
        var corpo: [String: Any] = ["voce": testo]
        if let prima, !prima.isEmpty { corpo["prima"] = prima }       // punto 4: l'intonazione continua dalla frase prima
        req.httpBody = try? JSONSerialization.data(withJSONObject: corpo)
        guard let (d, r) = try? await URLSession.shared.data(for: req),
              let http = r as? HTTPURLResponse, http.statusCode == 200,
              (http.value(forHTTPHeaderField: "Content-Type") ?? "").contains("audio"), !d.isEmpty else { return nil }
        return d
    }
}

extension JarvisOrologio: AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully ok: Bool) {
        Task { @MainActor in self.voceFinita() }
    }
    nonisolated func audioPlayerDecodeErrorDidOccur(_ p: AVAudioPlayer, error: (any Error)?) {
        Task { @MainActor in self.voceFinita() }
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in self.voceFinita() }
    }
}

/// Una frase registrata sull'orologio, trascritta in cloud (M7: la trascrizione si può aspettare da due punti).
nonisolated struct TrascrittoOrologio: Sendable { let testo: String?; let errore: String?; let vuoto: Bool }

/// Idea D (25 ott): la frase partita col giro unico. La sua trascrizione arriva dentro la risposta del cervello: qui la
/// aspetta chi ne ha bisogno (l'aggiunta dei 2 secondi), e qui c'è la presa per chiudere la richiesta.
@MainActor
final class CanaleUnico {
    private(set) var esito: TrascrittoOrologio?
    private var attese: [CheckedContinuation<TrascrittoOrologio, Never>] = []
    /// La domanda interrotta quando la frase è partita (la sua nota va davanti alla frase).
    var prima: String?
    /// Il signore ha aggiunto subito un'altra frase: questa serve solo come testo, la risposta non si aspetta.
    var soloTesto = false
    /// 26 ott sera: la frase è partita da sola in attesa: niente bip né scritte finché la trascrizione non ha parole vere.
    var silenzioso = false
    /// 12.0 (10): la frase è stata presa in attesa, senza tocco (resta vero anche quando `silenzioso` si spegne).
    var presaInAttesa = false
    let presa = PresaRete()

    func attendi() async -> TrascrittoOrologio {
        if let esito { return esito }
        return await withCheckedContinuation { (c: CheckedContinuation<TrascrittoOrologio, Never>) in attese.append(c) }
    }

    /// La trascrizione (la prima che arriva vale; le altre si ignorano).
    func consegna(_ e: TrascrittoOrologio) {
        guard esito == nil else { return }
        esito = e
        let chi = attese
        attese = []
        for c in chi { c.resume(returning: e) }
    }
}

/// Un'immagine sull'orologio: dal web (url) oppure una miniatura arrivata dall'iPhone (dati).
nonisolated struct FotoOrologio: Identifiable, Hashable, Sendable {
    let id = UUID()
    var url: String? = nil
    var grande: String? = nil
    var dati: Data? = nil
    var pagina: String? = nil
    var titolo: String? = nil
}

/// 13 nov (briefing già pronto, come RaccoltaBriefing sull'iPhone): lavori in parallelo con un tetto di tempo; allo scadere si tiene
/// quello che è pronto, il resto finisce per conto suo.
@MainActor
final class RaccoltaBriefingPolso {
    private(set) var dati: [String: String] = [:]
    private var inCorso = 0

    func aggiungi(_ chiave: String, _ lavoro: @escaping @MainActor () async -> String?) {
        inCorso += 1
        Task { @MainActor in
            if let valore = await lavoro(), !valore.isEmpty { self.dati[chiave] = valore }
            self.inCorso -= 1
        }
    }

    func attendi(fino secondi: Double) async -> [String: String] {
        let inizio = Date()
        while inCorso > 0, Date().timeIntervalSince(inizio) < secondi { try? await Task.sleep(for: .milliseconds(30)) }
        return dati
    }
}
