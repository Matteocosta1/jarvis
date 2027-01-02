import Foundation
import Combine
import AVFoundation
import Speech
import Security
import CryptoKit
import UIKit

// MARK: - Modello

struct Messaggio: Identifiable, Codable, Equatable {
    var id = UUID()
    let ruolo: String          // "user" oppure "assistant"
    var testo: String
    var azioni: [String] = []
    var data = Date()
    var conFoto = false
    var nFoto: Int? = nil             // 27 nov · FOTO INSIEME: quante foto ha mandato insieme (nil: una sola o nessuna)
    var video: String? = nil          // 4 dic · VIDEO: la durata del video mandato con questo messaggio («0:42»)
    var fotoVideo: String? = nil      // 4 dic · VIDEO: foto e video di Occhi partiti insieme («2 foto e 1 video»)
    var immagini: [Immagine]? = nil   // galleria sotto la risposta (web, Discogs, Shazam, foto del signore)
    var aggiunta: Bool? = nil         // il signore completa la richiesta precedente («Jarvis, aspetta, ascoltami…»)
    var seguito: Bool? = nil          // riprende il discorso poco dopo: forse completa il pensiero di prima, decide il cervello
    var interruzione: String? = nil   // l'ha interrotto mentre rispondeva a questa domanda: decide il cervello se la completa o è nuova
    /// Risposta interrotta: le frasi che JARVIS aveva detto per intero quando il signore l'ha fermato (vuoto: non aveva ancora
    /// cominciato). Nil: risposta detta tutta. Serve al cervello per riprendere dal punto giusto con «continua» (revisione del dialogo, 24 ott).
    var detto: String? = nil
    /// 7 nov (il signore): quello che va al cervello ma non si vede in chat (il Confidente: lo stato fisico di oggi). Prima la riga
    /// «[Stato fisico di oggi: …]» compariva nel messaggio del signore.
    var nascosto: String? = nil
    /// 13.9 (22): le FOTO di Occhi mandate con questa domanda (in chat la loro pila sotto il testo, finché sono sul telefono).
    var fotoOcchi: [UUID]? = nil
    /// 13.9 (28): le foto scelte dalla libreria e mandate con questo messaggio (FotoOcchi, stato `chat`): in chat la pila, un tocco le rivede.
    var fotoChat: [UUID]? = nil
    /// 13.9 (16) · tolto dallo schermo con lo swipe (il signore, 28 nov: «solo esteticamente»): in chat non si vede più, ma il
    /// cervello lo legge ancora come prima (finestra, filo e cache restano uguali). «Pulisci» lo cancella con tutto il resto.
    var tolto: Bool? = nil
    /// 6 dic · FILE (issue 37): la chat di WhatsApp, il PDF o il testo mandati con questa domanda. In chat il chip sotto il testo;
    /// al cervello il testo intero per 30 minuti (Jarvis.perCervello), poi solo il nome.
    var allegatoFile: FileAllegato? = nil

    /// Come il messaggio viene ricordato al cervello nei turni successivi (solo testo).
    var testoPerCervello: String {
        if ruolo == "assistant", let detto { return Dialogo.rispostaInterrotta(testo, detto: detto) }
        let completo = nascosto.map { "\(testo)\n\($0)" } ?? testo
        let base = conFoto ? "\(fotoVideo.map { "(il signore ha mandato \($0))" } ?? video.map { "(il signore ha mandato un video di \($0))" } ?? "(il signore ha mandato una foto)") \(completo)" : completo
        if aggiunta == true { return "(aggiunta alla mia richiesta precedente, considerala insieme a quella) \(base)" }
        if let q = interruzione {
            return "(ti ho interrotto mentre rispondevi a «\(q)». Se questa frase completa, corregge o aggiunge qualcosa a quella richiesta, rispondi tenendo conto di tutte e due insieme; se è una domanda nuova, rispondi solo a questa, senza riprendere la risposta interrotta) \(base)"
        }
        if seguito == true {
            return "(riprendo il discorso: se questo completa o aggiunge qualcosa a quello che ti ho detto prima, rispondi tenendo conto di entrambe le cose; se è un argomento nuovo, rispondi solo a questo) \(base)"
        }
        return base
    }
}

enum Fase: String {
    case attesa = "IN ATTESA"
    case ascolto = "LA ASCOLTO"
    case elaboro = "ELABORO"
    case parlo = "PARLO"
}

enum Impostazioni {
    static let indirizzoPredefinito = "https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis"
    static var indirizzo: String { UserDefaults.standard.string(forKey: "indirizzo") ?? indirizzoPredefinito }
    static var voce: String { UserDefaults.standard.string(forKey: "voce") ?? "" }
    static var muto: Bool { UserDefaults.standard.bool(forKey: "muto") }
    /// Voce di JARVIS in cloud (ElevenLabs, tramite il cervello). Se non risponde, ripiega sulla voce dell'iPhone.
    static var voceCloud: Bool { UserDefaults.standard.bool(forKey: "voceCloud") }
    static var idVoceCloud: String { UserDefaults.standard.string(forKey: "idVoceCloud") ?? "" }
    /// Mentre JARVIS parla, l'iPhone ascolta: «Jarvis», «basta», «aspetta» lo interrompono.
    static var interruzioneVocale: Bool { UserDefaults.standard.object(forKey: "interruzioneVocale") as? Bool ?? true }
    /// In attesa, con l'app aperta, basta dire «Jarvis» per parlargli: niente tocco.
    static var richiamo: Bool { UserDefaults.standard.object(forKey: "richiamo") as? Bool ?? true }
    /// In attesa risponde a qualsiasi frase del signore, senza bisogno di «Jarvis» (spento: solo «Jarvis», «ehi», «bro»…).
    /// Difetto 7 (controllo del 25 ott): vale anche sul Mac e parte acceso anche lì. Prima sul Mac partiva spento ma non contava:
    /// il Mac rispondeva comunque a qualsiasi frase. Acceso di partenza, oggi non cambia niente; spento, il Mac vuole «Jarvis».
    static var ascoltoSempre: Bool { UserDefaults.standard.object(forKey: "ascoltoSempre") as? Bool ?? true }
    /// La stessa app gira anche sul Mac (chip Apple): il cervello lo sa e risponde da Mac.
    nonisolated static var dispositivo: String { ProcessInfo.processInfo.isiOSAppOnMac ? "mac" : "iphone" }
    /// Idea B (25 ott): un numero per questa installazione (iPhone e Mac hanno ognuno il suo), così il cervello capisce quando
    /// due dispositivi gli mandano la stessa frase e fa rispondere uno solo.
    static var idDispositivo: String {
        if let id = UserDefaults.standard.string(forKey: "idDispositivoJarvis"), !id.isEmpty { return id }
        let nuovo = UUID().uuidString
        UserDefaults.standard.set(nuovo, forKey: "idDispositivoJarvis")
        return nuovo
    }
}

// MARK: - Portachiavi (la parola d'ordine non sta in chiaro)

enum Portachiavi {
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

enum ErroreJarvis: LocalizedError {
    case indirizzo
    nonisolated var errorDescription: String? { "L'indirizzo nelle impostazioni non è valido." }
}

// MARK: - Idea D (25 ott): sul Mac la frase va al cervello come audio insieme alla richiesta della risposta

/// Una frase del Mac partita col giro unico: l'audio, da dove viene, la nota che il cervello le mette davanti e la presa per
/// chiudere la richiesta all'istante se la frase trascritta è un comando dell'app.
@MainActor
final class GiroUnicoMac {
    enum Origine { case ascolto(turno: Int), stanza(inizio: Date) }
    let audio: Data
    let origine: Origine
    let prefisso: String
    let fine: Date
    let presa = PresaRete()
    var gestito = false                   // «trascritto» già arrivato (un nuovo tentativo dopo la linea caduta lo ripete)
    private var fatto: (() -> Void)?      // l'attesa del Mac può mandare la frase che aspettava

    init(audio: Data, origine: Origine, prefisso: String, fine: Date, fatto: (() -> Void)?) {
        self.audio = audio; self.origine = origine; self.prefisso = prefisso; self.fine = fine; self.fatto = fatto
    }

    /// La frase è passata (accettata o rimandata alla strada di prima): l'attesa può andare avanti. Una volta sola.
    func libera() {
        let f = fatto
        fatto = nil
        f?()
    }
}

// MARK: - JARVIS

@MainActor
final class Jarvis: NSObject, ObservableObject {
    @Published var messaggi: [Messaggio] = []
    @Published var chiudiChiesto = 0              // «Jarvis, chiudi» / «torna»: la schermata principale chiude quello che è aperto (un conto, come `repartiChiesti`)
    @Published var micOccupato = false            // una schermata usa il microfono per conto suo (La mia voce): il richiamo tace
    /// La frase detta dentro Occhi o Cucina: parte con la foto scattata a voce.
    private var domandaOcchi: String?
    @Published var svuotaChiesto = false          // «Nuova conversazione» dalle Impostazioni: la schermata principale svuota la chat con l'animazione
    /// 24 ott: il signore ha spento il microfono con un tocco sul reattore (in attesa). Finché non lo ritocca JARVIS non sente
    /// nulla: niente «Jarvis», niente battiti, niente «Ascolto sempre», niente ascolto automatico. Riaprendo l'app riparte acceso.
    @Published var micSpento = false {
        didSet { if micSpento != oldValue { aggiornaRichiamo() } }
    }
    /// La scritta della fase sotto il reattore: in attesa col microfono spento, «MICROFONO SPENTO».
    /// 9 nov (logica approvata dal signore): IN ATTESA (ascolta tutto), RISERVATO (solo «Jarvis»: scelto col tocco o con la musica),
    /// SPENTO (sordo: pressione lunga sul reattore).
    var etichettaFase: String {
        guard fase == .attesa else { return fase.rawValue }
        if micSpento { return "SPENTO" }
        return riservato || musicaSuona ? "RISERVATO" : fase.rawValue
    }
    /// 9 nov: RISERVATO scelto a mano (tocco sul reattore in attesa): sente solo «Jarvis», niente frasi, conversazioni, TV, battiti.
    @Published var riservato = false {
        didSet { if riservato != oldValue { aggiornaRichiamo() } }
    }
    /// La pressione lunga col dito: il dito che si alza subito dopo non è un tocco. 13.7 (debug): prima valeva solo 0,8 s dalla
    /// pressione, e tenendo il dito giù più di 1,4 s in tutto il rilascio arrivava come tocco e riaccendeva il microfono appena
    /// spento. Ora vale per il rilascio che segue (al massimo 3 s), e lo prende una volta sola.
    private var rilascioDaIgnorare: Date?
    /// 9 nov: pressione lunga sul reattore (o «Jarvis, spegni il microfono»): SPENTO, sordo davvero. Un tocco lo riaccende.
    /// `daDito`: dalla pressione lunga (col dito già spento conta comunque: il rilascio non deve riaccenderlo).
    func spegniMicrofono(daDito: Bool = false) {
        if daDito { rilascioDaIgnorare = Date() }
        guard !micSpento else { return }
        Aptica.tocca(.heavy)
        Suoni.microfonoSpento()
        riservato = false
        micSpento = true
    }
    /// 9 nov (il signore: «mentre suona la canzone dico Jarvis, la musica si abbassa, ci parlo, risponde, e dopo uno o due secondi
    /// la musica risfuma verso l'alto»): mentre suona la musica (Apple Music, Spotify… o il player di Shazam) l'orecchio dell'attesa
    /// sente solo «Jarvis» (niente frasi senza nome, niente battiti di mani, niente orecchio mentre parla): prima sentiva la canzone
    /// (la voce del cantante, i colpi di batteria come battiti) e rispondeva da solo. Detto «Jarvis»: la musica si abbassa (l'ascolto
    /// ha .duckOthers), JARVIS ascolta e risponde; un secondo e mezzo dopo la risposta la musica risale. Anche il tocco sul reattore.
    @Published private(set) var musicaSuona = false {
        didSet {
            guard musicaSuona != oldValue else { return }
            aggiornaRichiamo()
        }
    }
    private var guardiaMusica: Task<Void, Never>?
    private var silenzioMusica = 0              // secondi di fila senza musica: fra due canzoni l'orecchio non si riaccende per un attimo

    /// Guarda una volta al secondo se suona musica (costa niente: legge solo lo stato dell'audio).
    private func seguiMusica() {
        guardiaMusica?.cancel()
        guardiaMusica = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                self?.leggiMusica()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func leggiMusica() {
        // 9 nov: quattro letture insieme (una sola non bastava sul telefono): l'app Musica (anche dalla sezione Musica e da Shazam),
        // il player di Shazam dentro JARVIS (anteprima e video), e l'audio delle altre app (Spotify, un video)
        let sessione = AVAudioSession.sharedInstance()
        let altre: Bool = sessione.isOtherAudioPlaying || sessione.secondaryAudioShouldBeSilencedHint
        // 9 nov sera (il signore: «il disco gira sempre anche se la musica è spenta»): lo stato del lettore si leggeva solo a sezione
        // aperta; ora anche qui, una volta al secondo, così il disco nel Dock si ferma quando la musica si ferma (anche dall'isola)
        let lettore = LettoreMusica.condiviso
        lettore.aggiorna()
        let suona: Bool = altre || lettore.suona || lettore.fermataDaJarvis || AscoltoShazam.condiviso.suonaOra
        riprendiSeDimenticata(lettore)
        // 15.0 (19) (debug della fluidità): si scrive solo quando cambia. Ogni scrittura di un @Published avvisa tutte le schermate che
        // guardano JARVIS, anche col valore uguale (il didSet fermava solo gli effetti): la schermata principale si ricalcolava
        // una volta al secondo, sempre, con la musica e senza
        if suona { silenzioMusica = 0; if !musicaSuona { musicaSuona = true }; return }
        silenzioMusica += 1
        if silenzioMusica >= 2, musicaSuona { musicaSuona = false }
    }

    /// 26 nov (il signore: «gli dicevo metti un po' di musica, lui andava in riservato e la musica si bloccava»): la musica messa
    /// in pausa per «Jarvis» ripartiva con un tentativo solo, 1,5 s dopo la risposta; se in quell'attimo JARVIS non era libero
    /// (parlava ancora, una frase in coda, un ascolto) il tentativo saltava e nessuno lo rifaceva: musica ferma e RISERVATO acceso
    /// (la pausa di JARVIS conta come musica che suona). Ora, una volta al secondo: se la pausa di JARVIS c'è ancora e JARVIS è
    /// libero da almeno 2 s (e la pausa è di almeno 2 s fa), la musica riparte. La regola resta quella: pausa con «Jarvis», ripresa
    /// dopo la risposta.
    private var attesaDa = Date()
    private func riprendiSeDimenticata(_ lettore: LettoreMusica) {
        guard lettore.fermataDaJarvis, fase == .attesa, inCoda.isEmpty, !richiamo.sveglio, !inBenvenuto, !ChiamataJarvis.attiva else { return }   // 16.0 (35): riparte a telefonata finita
        let ora = Date()
        let da: Date = max(attesaDa, lettore.fermataDa ?? .distantPast)
        guard ora.timeIntervalSince(da) >= 2 else { return }
        Task { @MainActor in await lettore.riprendiDopoJarvis() }
    }

    @Published var fase: Fase = .attesa {
        didSet {
            guard fase != oldValue else { return }
            if fase == .attesa { attesaDa = Date() }                       // 26 nov (musica ferma): da quando è libero
            AmbienteSonoro.condiviso.jarvisSuona(avvioInCorso || (Jarvis.usaAscoltoCloud && fase == .parlo))   // la musica d'avvio (e sul Mac la sua voce) non è «confusione»
            BattitoMani.jarvisParla(Jarvis.usaAscoltoCloud && fase == .parlo)   // Mac: la sua voce rientra dal microfono dell'attesa, non sono battiti
            AmbienteSonoro.condiviso.segnaParla(fase == .parlo)   // 2 dic: solo misura (la «folla» sentita mentre parla JARVIS?)
            EcoMac.condivisa.jarvisParla(Jarvis.usaAscoltoCloud && fase == .parlo)   // difetto 2: quello che sente mentre parla può essere eco
            aggiornaRichiamo()
            if dialogoFuori || IsolaJarvis.voceAccesa { aggiornaIsolaVoce() }   // 12 nov: l'isola VOCE segue il dialogo fuori dall'app
            if fase == .ascolto || fase == .parlo { Suoni.sfumaAvvio() }   // 12.0 (14): se ascolta o parla, la voce dell'avvio sfuma
            if fase == .attesa { Iniziativa.condivisa.pausa() }            // 14 nov: una pausa nel dialogo: l'iniziativa può parlare
            Filo.condiviso.jarvisParla(fase == .parlo)                     // 14 nov: la tab non sparisce mentre JARVIS parla
            Volume.voce.ascolto(fase == .ascolto)                          // 13.8 (3): il richiamo e l'orecchio misurano la voce solo ascoltando
            ChiamataJarvis.condivisa.faseCambiata(fase)                    // 16.0 (35): al telefono, finita una frase ascolta; 15 s zitto, saluta
        }
    }
    @Published var parziale = ""
    @Published var stato: String?          // es. «cerco sul web»
    @Published var avviso: String?
    @Published var foto: Data?             // foto in attesa di essere mandata col prossimo messaggio
    @Published var fotoInsieme: [Data] = []   // 27 nov · FOTO INSIEME: da 2 a 6 foto scelte dalla libreria, in attesa del prossimo messaggio
    private var fotoGiro: [Data] = []      // fotogrammi di un giro con gli occhi, in attesa del prossimo messaggio
    /// 4 dic · VIDEO: il video scelto (dalla libreria o registrato con Occhi). `videoAttivo` da quando è scelto; la copertina e la
    /// durata arrivano subito, `videoPronto` (fotogrammi e parlato) dopo qualche secondo; `videoAltre`: c'erano anche foto, restano fuori.
    @Published var videoAttivo = false
    @Published var videoCopertina: Data?
    @Published var videoSecondi: Double = 0
    @Published var videoPronto: VideoBreve.Letto?
    @Published var videoAltre = false
    private var compitoVideo: Task<Void, Never>?
    private var allegato: String?          // un testo lungo (la trascrizione del Wiretap) che parte col prossimo messaggio
    /// 6 dic · FILE (issue 37): il file scelto (dall'app File o arrivato con «Apri con JARVIS»): `fileInLettura` mentre il telefono lo
    /// apre («Apro la chat…»), poi `filePronto`, che parte col prossimo messaggio (scritto o detto), come la foto pronta.
    @Published var filePronto: FileAllegato?
    @Published var fileInLettura: String?
    @Published var siglaInLettura = "TXT"
    private var compitoFile: Task<Void, Never>?
    /// Comando vocale: la schermata apre questo reparto. 1 gen 2027 (il robot): la schermata guarda il conto delle richieste. Prima guardava il reparto e
    /// lo azzerava: con due comandi nello stesso fotogramma (lo schermo fermo un attimo) SwiftUI saltava il secondo, che restava lì: la sezione non si
    /// apriva, e poi nemmeno richiedendola.
    var repartoRichiesto: Reparto? { didSet { if repartoRichiesto != nil { repartiChiesti += 1 } } }
    @Published private(set) var repartiChiesti = 0
    var guidaTraccia = false                     // build 22: Ricordi › TRACCIA si apre con la Guida (fotocamera) accesa
    var salvaTraccia = false                     // build 22: Ricordi › TRACCIA salva subito il posto dove si trova («ricorda questo luogo»)
    var richiestaTraccia = false                 // 4 nov (strada B): chiesto TRACCIA a voce («traccia», «portami al», «ricorda questo luogo»):
                                                 // con Ricordi già aperto, si fa sul posto (ContentView.richiestaSulPosto)
    @Published var azioneLidar: ComandoVocale.AzioneLidar?   // comando vocale dentro LiDAR: lo esegue la sua schermata
    var lidarAperto = false                      // LiDAR aperto: valgono anche i suoi comandi («salva», «fine scansione»…)
    var sezioneAperta: Reparto?                  // la scheda aperta sopra la schermata principale: valgono anche i suoi tasti a voce
    @Published var diagnosiMac = ""             // Mac: la riga di controllo del microfono in attesa
    private var fraseAVoce = ""            // l'ultima frase detta a voce, in viaggio verso il cervello
    /// La risposta come arriva dal cervello, toni compresi («[whispers]»): serve alla voce; in chat e in cronologia va senza (TagVoce).
    private var testiGrezzi: [UUID: String] = [:]
    /// Sul Mac l'ascolto non usa il riconoscimento di Apple: registra e trascrive in cloud (AscoltoCloud.swift).
    nonisolated static var usaAscoltoCloud: Bool { ProcessInfo.processInfo.isiOSAppOnMac }
    private let registratore = RegistratoreVoce()
    /// Sul Mac, in attesa: battiti di mani e frasi trascritte in cloud, al posto del richiamo di Apple.
    private lazy var attesaMac: AttesaMac = {
        let a = AttesaMac(motore: motore)          // un solo motore audio sul Mac, quello che funziona già per il tocco
        a.applauso = { [weak self, weak a] in a?.segnaBattiti(); self?.applaudito() }
        a.diagnosi = { [weak self] riga in self?.diagnosiMac = riga }
        a.frase = { [weak self] testo, inizio, fine in self?.fraseSentitaMac(testo, inizio: inizio, fine: fine) ?? false }
        a.giroUnico = { [weak self] audio, inizio, eco, fatto in   // idea D: la frase in un giro solo, se si può
            self?.partiGiroUnico(audio, origine: .stanza(inizio: inizio), fine: eco.fine, fatto: fatto) ?? false
        }
        return a
    }()
    /// Sul Mac, subito dopo una risposta: per qualche secondo si può continuare a parlare senza dire «Jarvis».
    private var liberoMacFinoA = Date.distantPast
    /// Mac: ciò che JARVIS ha appena detto, per riconoscere la propria voce che rientra dal microfono (l'eco).
    private var dettoMac = ""
    private var dettoMacFino = Date.distantPast
    private var ascoltoCloud = false       // sta registrando una frase da trascrivere in cloud
    private var ultimaFraseAVoce = ""      // la frase della domanda in corso (vuota se scritta)
    /// Idea B (25 ott): quando il signore ha smesso di dire la frase che sta per partire (per l'arbitro del cervello).
    private var fineFraseVoce: Date?
    @Published var pagina: PaginaWeb?      // pagina aperta nel browser interno
    @Published var occhi: Occhiata? { didSet { if (occhi == nil) != (oldValue == nil) { aggiornaRichiamo() } } }   // fotocamera aperta (occhi di JARVIS)
    @Published var interprete: Lingua?     // modalità interprete aperta
    @Published var documento: DocumentoJarvis?   // 26 nov · DOCUMENTI: l'anteprima del documento preparato (Documenti.swift)
    @Published var allenatore = false      // modalità allenatore aperta
    private var attesaOcchi: CheckedContinuation<[Data], Never>?
    /// 14.0 (18): il video da 10 secondi chiesto da JARVIS, finché gli Occhi non lo consegnano (nil: chiusi o non riuscito).
    private var attesaRec: CheckedContinuation<URL?, Never>?

    let strumenti = Strumenti()

    private let riconoscitore = SFSpeechRecognizer(locale: Locale(identifier: "it-IT"))
    private var motore = AVAudioEngine()
    private var richiesta: SFSpeechAudioBufferRecognitionRequest?
    private var compito: SFSpeechRecognitionTask?
    private var timerSilenzio: Timer?
    private var normaSilenzio = ""                  // 14 nov: le parole su cui corre la pausa di fine frase…
    private var silenzioArmato = Date.distantPast   // …e da quando
    private var timerTetto: Timer?
    private var baseAscolto = ""           // quanto detto prima che il riconoscimento ripartisse da capo
    private var precedenteAscolto = ""
    private var ultimoParzialeAscolto = Date.distantPast         // la frase dura al massimo un minuto (limite del riconoscimento vocale di Apple)
    private var turnoAscolto = 0           // ogni ascolto ha il suo numero: i callback di un ascolto vecchio vengono ignorati
    /// 11 nov (analisi del dialogo): quante volte, in questo ascolto, il riconoscimento è ripartito senza chiudere la frase.
    /// Prima un «frase finita» o un errore del riconoscimento di Apple mandava subito quello che c'era (anche tre parole).
    private var riavviiAscolto = 0
    /// 11 nov: i callback di un riconoscimento sostituito (ripartito) non contano più
    private var generazioneRic = 0
    /// 11 nov («ascoltami», regola del signore): in questo ascolto JARVIS aspetta 3,5 s di silenzio e lo lascia parlare fino a 90 s
    private var ascoltoLungo = false
    private var ascoltoLungoProssimo = false
    /// 11 nov: quando è arrivata l'ultima parola nuova (il suono da solo, senza parole, non tiene aperto l'ascolto all'infinito)
    private var ultimaParolaAscolto = Date.distantPast
    /// 11 nov (#16): il dialogo continua fuori dall'app; quando finisce il microfono si spegne
    /// Pubblicati: la schermata (ContentView) li legge per tenere acceso il microfono fuori dall'app finché il dialogo continua.
    @Published private(set) var dialogoFuori = false
    private var chiusuraFuori: Task<Void, Never>?
    /// 16.0 (35): tornato nell'app durante la telefonata (il rientro di sempre si fa a telefonata finita)
    private var rientroInChiamata = false
    /// 13.9 (22): le FOTO di Occhi che partono adesso, da legare al messaggio che parte con loro.
    private var fotoOcchiDaLegare: [UUID]?
    /// 13.9 (22) (il signore, 07:09: «dall'icona mi parla mentre sono dentro Occhi, non me la manda in chat»): il prossimo messaggio
    /// e la sua risposta restano fuori dallo schermo della chat (come lo swipe: il cervello li legge, «cosa vedevi prima?» funziona).
    private var prossimaNascosta = false
    /// 13.9 (21): fuori dall'app, da quando l'ascolto è fermo (nessuna parola nuova) e su quale frase: dopo 30 s si chiude da solo.
    private var ascoltoFermoDa: Date?
    private var ascoltoFermoSu = ""
    @Published private(set) var micChiusoFuori = false   // dialogo finito fuori dall'app: microfono spento finché non torna nell'app
    /// 11 nov · risposta anticipata: la risposta preparata durante la pausa del signore (nil: nessuna)
    private var anticipo: Anticipo?
    private var timerAnticipo: Timer?
    private var normaProgrammata = ""        // 14 nov: le parole su cui corre il conto della risposta anticipata
    private var anticipiTurno = 0                  // al massimo 3 per frase (ogni tentativo buttato costa circa un centesimo)
    private var anticipiButtati = 0
    private var anticipoSpentoFino = Date.distantPast   // il cervello ha detto «no_anticipo» (interruttore d'emergenza): 10 minuti senza
    /// 12 nov (A1): il cervello ha detto che il signore non aveva finito («[aspetto]») su questa frase: se la manda di nuovo uguale
    /// (ha taciuto), parte con `dopo_aspetto` e il cervello risponde comunque
    private var aspettoSu: String?
    /// 12 nov (A1): pausa minima di fine frase di questo ascolto (la risposta anticipata ha detto che il signore non aveva finito)
    private var pausaMinimaAscolto = 0.0
    /// 12 nov (A3): quando il signore ha cominciato a parlare in questo ascolto, e la riga su come ha parlato (per il cervello)
    private var inizioParlato: Date?
    private var voceCome: String?
    /// 12 nov (P1): il signore ha detto «ho capito» mentre JARVIS parlava: finita la frase in corso, JARVIS si ferma
    private var fermaDopoFrase = false
    /// 12 nov (P1): la frase della risposta che sta suonando adesso; se è una domanda, «sì» detto sopra è la risposta del signore
    private var fraseInVoce: String?
    private var assensoInDomanda: (testo: String, quando: Date)?
    /// 12 nov (P5): la frase che sta per partire l'ha presa l'ascolto libero, senza «Jarvis» (se non era per lui, il cervello tace)
    private var fraseLibera = false
    /// 12.0 (10): la frase su cui JARVIS ha appena taciuto (credeva che il signore parlasse con qualcun altro). Per 8 secondi
    /// (deciso dal signore) «Jarvis?», «ci sei?», «dico a te» vogliono dire che era per lui e JARVIS risponde a quella.
    private struct FraseTaciuta { let testo: String; let seguito: Bool; let interruzione: String?; let nascosto: String?; let quando: Date }
    private var fraseTaciuta: FraseTaciuta?
    /// 12.0 (10): il prossimo turno è un recupero: «nome» (l'ha detto chiaro, col nome o toccando: era per JARVIS) o «libero» (ha
    /// insistito senza il nome: forse parlava ancora con l'altra persona, decide il cervello). `baseRecupero`: la frase taciuta.
    private var recuperoProssimo: String?
    private var baseRecupero: String?
    /// 12.0 (10): la risposta interrotta era arrivata tutta (con «dicevi?» si riprende qui, dal punto esatto, senza il cervello) e
    /// JARVIS si era fermato su una sua domanda (allora «vai», «prego» sono la risposta, non un «continua»)
    private var interrottaCompleta = false
    private var interrottaSuDomanda = false
    /// 12.0 (10): quando è finita l'ultima risposta detta e quando ha cominciato a parlare il signore nella frase che sta per partire
    /// (al cervello va quanto tempo è passato: una frase detta a pochi secondi dalla risposta è quasi sempre per JARVIS)
    private var fineUltimaRisposta: Date?
    private var inizioUltimaFrase: Date?
    /// 12.0 (10): lavori della regia che aspettano la fine della voce di JARVIS (si apre una sezione col microfono o la fotocamera)
    private var lavoriDopoVoce: [@MainActor () -> Void] = []
    /// 16.0 (35): le sezioni col microfono o la fotocamera chieste al telefono, aperte a telefonata finita
    private var lavoriDopoChiamata: [@MainActor () -> Void] = []
    /// 13.1 (2) · FUORI DALL'APP (FuoriApp.swift): l'istanza viva, per il tasto Azione da bloccato (l'intent non vede la schermata).
    static weak var attivo: Jarvis?
    /// 16.0 (35): l'istanza unica. La crea la schermata all'avvio (JarvisApp); con JARVIS aperto da iOS per una chiamata (app chiusa,
    /// nessuna schermata) la crea la chiamata, e la schermata, aprendosi, trova la stessa.
    static func unico() -> Jarvis {
        if let j = attivo { return j }
        let j = Jarvis()
        tenuto = j
        return j
    }
    private static var tenuto: Jarvis?
    /// 13.1 (2): il sì è arrivato dal polso col telefono in tasca: la risposta va all'orologio, scritta, e il telefono tace.
    var tacePerPolso = false
    /// 13.1 (2): il cervello sta rispondendo a un sì dato dal polso: a fine turno la risposta va all'orologio.
    private var attesaPolso = false
    /// 13.1 (2): la ripresa («dove eravamo rimasti») e il filo dell'altro dispositivo, riaprendo JARVIS.
    private var compitoRipresa: Task<Void, Never>?
    /// 13.2 (debug): la ripresa sta guardando (anche in rete) se c'è qualcosa da dire, e quando l'ha detta: le abitudini aspettano
    /// e, se la ripresa ha parlato, quella volta tacciono (due frasi di fila all'apertura erano troppe).
    private var ripresaInCorso = false
    private var ultimaRipresa = Date.distantPast
    /// 12 nov (P3): com'è finita la voce nell'ultima frase (va nei tempi del turno, per regolare le soglie sui dati veri)
    private var ultimaIntonazione: Intonazione.Giudizio?
    /// 12 nov (B4): la frase d'attesa preparata dal cervello per questa risposta (al posto di quella a caso)
    private var ponteDelCervello: String?
    /// 11 nov · dove comincia la finestra della conversazione mandata al cervello (scorre a scatti di 20 battute)
    private var inizioFinestra: UUID?
    /// 11 nov · i tempi del turno, misurati qui (vanno al cervello con la richiesta dopo)
    private var motivoChiusura = ""
    /// 13 nov (punto 3): come si è chiusa l'ultima frase: «pausa» (il signore ha taciuto) o «tetto» (niente parole nuove ma il
    /// microfono sentiva ancora qualcosa); va nei tempi del turno («fine_da»).
    private var chiusaDa = ""
    private var misura: [String: Any] = [:]
    private let creatoIl = Date()          // 13 nov: quando si è aperta l'app (i tempi del briefing dalla notifica, ad app chiusa)
    private var misuraDa: Date?
    private var misuraTurno: UUID?
    private var tempiDaMandare: [String: Any]?

    private let sintesi = AVSpeechSynthesizer()
    private var bufferVoce = ""
    private var inCoda: Set<ObjectIdentifier> = []   // frasi consegnate alla sintesi e non ancora finite
    /// Le frasi della risposta in voce: a quale risposta appartengono e il loro testo (il ponte e gli annunci non ci sono).
    private var frasiRisposta: [ObjectIdentifier: (id: UUID, frase: String)] = [:]
    /// Quello che il signore ha sentito davvero della risposta in corso: solo le frasi finite (revisione del dialogo, H2).
    private var dettoRisposta: (id: UUID, testo: String)?
    private var frasiVive: [ObjectIdentifier: AVSpeechUtterance] = [:]   // tenute in vita finché il delegato risponde (id mai riciclati)
    private var flussoFinito = true
    private var rispostaIniziata = false     // la voce ha già cominciato a dire la risposta in corso
    /// Le frasi della risposta in corso già mandate alla voce (24 ott, punto 4): le ultime vanno a ElevenLabs come «prima»,
    /// così ogni frase continua l'intonazione di quella prima e la risposta suona come un discorso unico.
    private var frasiVoce: [String] = []
    private var compitoRete: Task<Void, Never>?
    private let cloud = VoceCloud()
    private var vocePerCloud = false    // decisa a inizio discorso: tutte le frasi passano dalla stessa voce, in ordine
    private let richiamo = Richiamo()   // in attesa: «Jarvis, …» e lui ascolta, senza toccare
    /// 1 gen 2027: il «Jarvis» in attesa ha il microfono: una sezione che finisce col suo non spegne l'audio dell'iPhone, lo lascerebbe sordo.
    var richiamoAcceso: Bool { Jarvis.usaAscoltoCloud ? attesaMac.attivo : richiamo.attivo }
    private var avvioRichiamo: Task<Void, Never>?
    /// La schermata principale è in primo piano, senza fotocamera, interprete o altre schede aperte (lo decide ContentView).
    /// Qualcosa è aperto sopra la schermata principale (lo dice ContentView): prima di aprire Occhi si chiude.
    var schermataAperta = false
    /// Il Tocco d'aiuto di Bea (emergenza) è aperto: niente lo copre, nemmeno Occhi.
    var soccorsoAperto = false
    var richiamoConsentito = false { didSet { if richiamoConsentito != oldValue { aggiornaRichiamo() } } }
    /// Durante la sequenza d'avvio il microfono resta spento: aprirlo cambia l'audio dell'iPhone e la musica uscirebbe bassa.
    /// 13 nov: pubblicato, perché la riga sotto il reattore dice cosa succede durante l'avvio (ContentView, `suggerimento`).
    @Published var avvioInCorso = true {
        didSet {
            guard avvioInCorso != oldValue else { return }
            AmbienteSonoro.condiviso.jarvisSuona(avvioInCorso || (Jarvis.usaAscoltoCloud && fase == .parlo))   // la musica d'avvio non è «confusione»
            aggiornaRichiamo()
            if !avvioInCorso { riprendiSeServe() }   // 13.1 (2): JARVIS appena aperto: «dove eravamo rimasti» (FuoriApp.swift)
        }
    }
    private let orecchio = Orecchio()   // ascolta mentre JARVIS parla: «Jarvis», «basta»… lo interrompono
    private var compitoPonte: Task<Void, Never>?   // la frase «ponte» se il cervello tarda a rispondere
    private var ultimoPonte = Date.distantPast     // quando ha detto l'ultima frase ponte
    private var rispostaInterrotta: UUID?          // la risposta che il signore ha appena interrotto (per unire l'aggiunta)
    private var idTurno: UUID?                     // la risposta in preparazione o detta adesso: solo questa si può interrompere per unire
    private var domandaInterrotta: String?         // il testo della domanda interrotta (la risposta vuota sparisce subito, la domanda no)
    private var quandoInterrotto: Date?
    private var ultimoInvio = Date.distantPast
    /// La memoria visiva di JARVIS: l'ultima foto (o il giro) che ha visto e il messaggio a cui appartiene.
    /// La storia mandata al cervello è solo testo; senza questo, se il signore interrompe la descrizione, la foto
    /// sparisce. Così riparte al suo posto nella conversazione, e grazie alla cache del cervello costa circa
    /// un decimo di una foto nuova finché se ne parla. Resta finché arriva una foto nuova, per 10 minuti di silenzio.
    private var fotoRecenti: [Data] = []
    /// 14.0 (2), 4 dic (il signore: «in Studio e in Social è più lento a rispondere»): le foto rimesse nella storia viaggiavano a
    /// grandezza piena a ogni risposta finché se ne parlava (prima parola in 1,4 s di mediana invece di 0,8). Lui le ha già viste e
    /// descritte: per il seguito ne basta una copia più piccola (lato lungo 640 pixel, circa un quarto). Fatte una volta sola per foto.
    private var fotoRecentiLeggere: [Data] = []
    private var fotoRecentiLeggereDi: [Data] = []
    private var idFotoRecente: UUID?
    /// 14.0 (3): il turno che porta la schermata di Studio, Social o Browser (id della risposta, nome della sezione)
    private var schermataTurno: (id: UUID, sezione: String)?
    private var quandoFotoRecenti = Date.distantPast       // quando è partita l'ultima richiesta al cervello
    private var aggiuntaInArrivo = false           // ha detto solo «aspetta, ascoltami»: la prossima frase completa la richiesta

    /// Frasi brevi dette subito se il cervello non ha ancora iniziato a parlare dopo un secondo: la risposta sembra istantanea.
    /// 12 nov (piano del dialogo): tolte le frasi che non stanno bene su qualunque domanda («Ottima domanda», «Ah, bella questa»,
    /// «Ah, interessante»…: su una brutta notizia stonavano) e meno «Sir». Quando la risposta tarda davvero (Opus) la frase la
    /// prepara il cervello sulla richiesta (`ponteDelCervello`); queste restano di riserva.
    static let ponti = [
        "Vediamo, Sir.", "Un attimo, Sir.", "Ci penso.", "Subito, Sir.", "Mi dia un istante.",
        "Un momento, Sir.", "Me ne occupo.", "Controllo subito.", "Lasci fare a me.", "Ci siamo quasi.",
        "Ricevuto, Sir.", "Ci guardo.", "Verifico, Sir.", "Con piacere.", "Mi metto all'opera.",
        "Sto raccogliendo i dati.", "Un istante soltanto.", "Lo trovo subito.", "Certamente, Sir.",
        "Lasci che ci pensi.", "Consulto i miei archivi.", "Ho capito, un momento.", "Ci sto lavorando.",
        "Faccio due conti.", "Arrivo, Sir.", "Elaboro.", "Un secondo e ci sono.",
        "Sto incrociando i dati.", "Mmh, vediamo un po'.", "Giusto, verifico.", "Mi lasci controllare.", "Recupero le informazioni.",
        "Ricevuto, ci penso io.", "Subito, controllo.", "Un attimo che guardo.", "Bene, vediamo cosa trovo.",
        "Ci rifletto un istante.", "Lo metto subito a fuoco.", "Dunque, vediamo.", "Sto mettendo insieme i pezzi.",
        "Ho quasi tutto.", "Un istante, sto verificando.", "Analizzo.",
    ]
    /// Quanto ci mette di solito il cervello a dire la prima parola (media mobile, in secondi): decide quale riempitivo usare.
    private var latenzaMedia: Double = UserDefaults.standard.object(forKey: "latenzaMedia") as? Double ?? 1.5
    private var inizioTurno: Date?
    private static var ultimoPonte = ""
    /// Una frase a caso, mai la stessa due volte di fila.
    static func ponteCasuale() -> String {
        let scelta = ponti.filter { $0 != ultimoPonte }.randomElement() ?? "Un attimo, Sir."
        ultimoPonte = scelta
        return scelta
    }

    override init() {
        super.init()
        AmbienteSonoro.condiviso.jarvisSuona(true)   // si apre con la musica d'avvio: non è «confusione»
        sintesi.delegate = self
        seguiMusica()                                // 9 nov: con la musica l'orecchio dell'attesa sente solo «Jarvis»
        Task { await Jarvis.riscalda() }                                 // il cervello si sveglia mentre il signore guarda lo schermo
        // le frasi ponte sono già pronte in cache, a costo zero; 14 nov: anche le riprese brevi («Dicevo…»), che devono partire all'istante
        if Impostazioni.voceCloud { cloud.prepara(Jarvis.ponti + [Dialogo.miDica] + Battute.ripreseBrevi) }
        // 14 nov (il signore: «si è fermato anche col plim della carica»): il plim lo suona iOS e la cancellazione dell'eco non lo conosce.
        // Attaccando o staccando il cavo, per un secondo l'orecchio che lo ascolta mentre parla non conta niente
        UIDevice.current.isBatteryMonitoringEnabled = true
        NotificationCenter.default.addObserver(forName: UIDevice.batteryStateDidChangeNotification, object: nil, queue: .main) { _ in
            SopraLaVoce.condivisa.ignora(per: 1.2)
            // 14.0 (36) (il signore, 10 dic: «quando lo metto in carica la notifica se ne va dalla tab»): subito, non al controllo del minuto
            Task { @MainActor in
                let s = UIDevice.current.batteryState
                if s == .charging || s == .full { _ = Filo.condiviso.togli("iniz:batteria") }
            }
        }
        cloud.finita = { [weak self] chiave in self?.fraseFinita(chiave, detta: true) }   // il cloud avvisa solo le frasi suonate fino in fondo
        Jarvis.preparaVoce()                                                             // 1 gen: la voce dell'iPhone, chiesta da dietro
        MeteoQui.scalda()                                                                // 1 gen: e Apple Meteo
        NotificationCenter.default.addObserver(forName: AVSpeechSynthesizer.availableVoicesDidChangeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in Jarvis.vociCambiate() }                                 // scaricata (o tolta) una voce da Impostazioni di iOS
        }
        // 13.9 (3): il Wiretap prende il microfono, JARVIS glielo lascia subito; lasciato, il «Jarvis» in attesa torna (se può).
        // 14.0 (31): il Wiretap lo prende solo quando registra (REC), non quando è soltanto aperto
        WiretapAperto.quandoSiApre = { [weak self] in self?.cediMicrofonoAlWiretap() }
        WiretapAperto.quandoSiChiude = { [weak self] in
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(300))      // l'audio del Wiretap si è spento
                if self?.avviso?.hasPrefix("Il microfono è del Wiretap") == true { self?.avviso = nil }   // 13.9 (4)
                self?.aggiornaRichiamo()
            }
        }
        orecchio.interrotto = { [weak self] resto in self?.interrottoAVoce(resto) }
        orecchio.zittisci = { [weak self] in self?.zittisciPerAscolto() }
        orecchio.capito = { [weak self] in self?.chiusuraGentile() }               // 12 nov (P1): «ho capito» mentre parla
        orecchio.domandaInCorso = { [weak self] in self?.fraseInVoce?.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("?") ?? false }
        orecchio.rispostaAllaDomanda = { [weak self] t in self?.assensoInDomanda = (testo: t, quando: Date()) }
        orecchio.esita = { [weak self] in self?.esitaVoce() }                      // 14 nov: una sua parola vera → si ferma e ascolta
        orecchio.riprendi = { [weak self] attacco in self?.riprendiVoce(attacco: attacco) }   // …era un attimo → riprende da dov'era
        richiamo.pausaMinima = { [weak self] resto in self?.pausaMinimaPer(resto) ?? 0 }   // 12 nov (errore 3)
        richiamo.recuperoPronto = { [weak self] in                                     // 12.0 (10): «Jarvis?» dopo un silenzio
            guard let t = self?.fraseTaciuta else { return false }
            return Date().timeIntervalSince(t.quando) < FineFrase.memoriaSilenzio + 2
        }
        richiamo.sveglia = { [weak self] in self?.richiamato() }
        richiamo.testo = { [weak self] t in if self?.fase == .ascolto { self?.parziale = t; self?.programmaAnticipo(t); self?.preparaSalute(t) } }
        richiamo.consegna = { [weak self] frase in self?.motivoChiusura = "richiamo"; self?.fraseRichiamo(frase) }
        cloud.iniziaFrase = { [weak self] chiave in self?.suonoIniziato(chiave) }   // 11 nov: il primo suono della risposta (i tempi)
        richiamo.applauso = { [weak self] in self?.applaudito() }
        IsolaJarvis.fineDialogo = { [weak self] in self?.fineDialogoFuori() }   // 12 nov: «Fine» sull'isola VOCE
        IsolaJarvis.attesaScaduta = { [weak self] forza in self?.attesaScadutaIsola(forza: forza) ?? true }   // 13.9 (22): 30 s in attesa, l'isola va via
        richiamo.inRisposta = { [weak self] in self?.fase == .elaboro && self?.idTurno != nil }   // idea C: una risposta in preparazione
        strumenti.apriOcchi = { [weak self] automatico, video, zoom, frontale in
            guard let self else { return [] }
            return await self.apriOcchi(automatico: automatico, video: video, zoom: CGFloat(zoom), frontale: frontale)
        }
        strumenti.registraOcchi = { [weak self] zoom in                                       // 14.0 (18): «guarda» con registra
            guard let self else { return nil }
            return await self.registraVideo(secondi: 10, zoom: CGFloat(zoom))
        }
        strumenti.apriPagina = { [weak self] url in self?.pagina = PaginaWeb(url: url) }
        strumenti.domandaOcchi = { [weak self] in self?.prendiDomandaOcchi() }
        strumenti.apriOcchiManuali = { [weak self] frontale in self?.guardaManuale(aVoce: true, frontale: frontale) }   // 13.9 (20–22): «apri gli occhi» → a mano, le foto si scelgono
        // 13.9 (22) (il signore, 28 nov 06:54: «faccio tre foto, ne scelgo due, una la scarto: le due vanno a JARVIS e lui me le legge»):
        // negli Occhi manuali (che restano aperti) ogni scatto diventa una FOTO da scegliere, e a JARVIS non va subito. Le foto non
        // scartate partono tutte insieme, in un solo messaggio (in chat la loro pila): quando in FOTO sono state scelte tutte, quando gli
        // Occhi si chiudono, o subito se lo scatto porta una domanda («scatta, cos'è?»)
        // 07:01 (il signore: «il miglior compromesso»): aperti dall'icona invece ogni scatto va a JARVIS subito, e lui dice cos'è (lo
        // scatto dopo lo interrompe); la scelta in FOTO è la stessa. Alla chiusura degli Occhi le foto non scartate vanno nell'Archivio
        // 5 dic (il signore, 03:13: «tocchi qualcosa e Jarvis subito parla… sarebbe bello che parlasse se uno decide di mettere in
        // archivio; se si scarta è inutile che parla, mi fa solo spendere soldi»; scelte delle 03:20): ogni scatto, giro e video è
        // solo una carta in FOTO e JARVIS sta zitto (costo 0). Parla soltanto quando una carta va nell'Archivio (la guarda e dice
        // cos'è: la sua frase è la descrizione nell'Archivio; una carta alla volta, senza interrompersi) o quando lo scatto porta una
        // domanda («scatta, cos'è?»). Le carte non scelte restano in FOTO anche quando gli Occhi si chiudono.
        OcchiAperti.consegna = { [weak self] dati in
            guard let self, !dati.isEmpty else { return }
            let id = FotoOcchi.condivise.aggiungi(dati)
            if let detta = self.prendiDomandaOcchi(), let id { self.mandaFotoOcchi(detta, nascosta: self.occhi?.aVoce != true, soli: [id]) }
        }
        FotoOcchi.condivise.guardaPrima = { [weak self] id in self?.guardaEArchivia(id) }
        OcchiAperti.consegnaVideo = { [weak self] url in self?.ricevutoVideoOcchi(url) }   // 4 dic · VIDEO: REC tenuto premuto
        OcchiAperti.consegnaRec = { [weak self] url in self?.finitoRec(url) }                 // 14.0 (18): il video da 10 s per «guarda»
        // 13.9 (22): nell'Archivio la foto porta come descrizione la prima frase di quello che ha detto JARVIS guardandola
        FotoOcchi.condivise.descrizione = { [weak self] id in self?.descrizioneFotoOcchi(id) }
        // 13.9 (21–22): con gli Occhi aperti che aspettano lo scatto a voce, «scatta» (e «salvala», «scartala») vale anche senza «Jarvis»
        richiamo.occhiAspettano = { [weak self] in
            // 5 dic: anche con FOTO aperto (dagli Occhi o dalla chat) o col visore a tutto schermo davanti
            (self?.occhi != nil && OcchiAperti.scatta != nil) || FotoOcchi.condivise.flusso != nil || VistaImmagini.aVoce != nil
        }
        // 12.0 (10): la regia (Regia.swift): il sì delle conferme lo controlla l'app sull'ultima frase del signore; le sezioni col
        // microfono o la fotocamera aperte dal cervello si aprono quando JARVIS ha finito di parlare
        Regia.condivisa.ultimaFrase = { [weak self] in
            self?.messaggi.last(where: { $0.ruolo == "user" }).map { (testo: $0.testo, quando: $0.data) }
        }
        Regia.condivisa.dopoLaVoce = { [weak self] lavoro in self?.dopoLaVoce(lavoro) }
        Regia.condivisa.rigaVecchia = { [weak self] in Schermo.perCervello(sezione: self?.sezioneAperta) }   // 14 nov: «schermo» e «mano»
        // 12.0 (16): il dialogo. Le frasi dell'app lasciano aperto il seguito («sì», «leggimi quello di Bea» senza «Jarvis»); il
        // congedo («Will that be all, Sir?») solo a cosa vera finita, quando il signore tace
        Insieme.condiviso.parla = { [weak self] frase in self?.annunciaConSeguito(frase) }
        Congedo.condiviso.chiedi = { [weak self] frase in self?.annunciaConSeguito(frase) }
        Congedo.condiviso.inAttesa = { [weak self] in self?.fase == .attesa && self?.inCoda.isEmpty == true && !ChiamataJarvis.attiva }   // 16.0 (35): al telefono il congedo è «A dopo, Sir.»
        Congedo.condiviso.ultimaFrase = { [weak self] in
            guard let self else { return .distantPast }
            return max(self.inizioUltimaFrase ?? .distantPast, self.messaggi.last(where: { $0.ruolo == "user" })?.data ?? .distantPast)
        }
        OcchiAperti.parla = { [weak self] frase in self?.annuncia(frase) }   // build 23: la voce dagli Occhi («Ecco cosa ho trovato, Sir.»)
        OcchiAperti.racconta = { [weak self] frase in self?.annunciaConSeguito(frase) }      // 29 dic · CIELO: «quanto è lontana?» subito dopo vale senza «Jarvis»
        // 14 nov · L'INIZIATIVA (Iniziativa.swift): gli impegni e i messaggi detti prima che li chieda, solo quando non disturba
        Iniziativa.condivisa.parla = { [weak self] frase in self?.annunciaConSeguito(frase) }
        Iniziativa.condivisa.libero = { [weak self] urgente in self?.puoDireDaSolo(urgente: urgente) ?? false }
        Iniziativa.condivisa.aspettaSi = { Insieme.condiviso.aspettaIlSi || Regia.condivisa.aspettaIlSi || ManiJarvis.aspettaIlSi || Piano.condiviso.passoInAttesa != nil }   // 14 nov; 13.2: anche il piano
        Iniziativa.condivisa.inConversazione = { [weak self] in
            guard let self else { return false }
            return self.fase != .attesa || !self.inCoda.isEmpty || self.richiamo.sveglio || Date() < self.richiamo.seguitoFinoA
        }
        Iniziativa.condivisa.avvia()
        // 13.1 (2) · FUORI DALL'APP (FuoriApp.swift): il sì dal polso, il filo col Mac, il tasto Azione da bloccato
        Jarvis.attivo = self
        SiPolso.condiviso.ultimaDomanda = { [weak self] in self.flatMap { SiInAttesa.domanda(in: $0.messaggi) } }
        SiPolso.condiviso.esegui = { [weak self] si, cosa in await self?.rispondiDalPolso(si: si, cosa: cosa) }
        SiPolso.condiviso.dialogoFuori = { [weak self] in self?.dialogoFuori ?? false }
        SiPolso.condiviso.avvia()
        FiloCondiviso.condiviso.battute = { [weak self] in self?.messaggi ?? [] }
        FiloCondiviso.condiviso.riservato = { [weak self] in self?.riservato ?? false }
        ComandiIsola.ascoltaFuori = { [weak self] in self?.ascoltaDaFuori() ?? false }
        ComandiIsola.wiretapRegistra = { WiretapAperto.aperto }        // 13.9 (4): il tasto Azione col Wiretap aperto
        // mentre la tastiera è aperta il battito di mani non conta (i click dei tasti lo ingannerebbero)
        NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { _ in
            BattitoMani.tastieraAperta(true)
        }
        NotificationCenter.default.addObserver(forName: UIResponder.keyboardDidHideNotification, object: nil, queue: .main) { _ in
            BattitoMani.tastieraAperta(false)
        }
        // una telefonata, Siri, un allarme si prendono l'audio: JARVIS si ferma come se l'avesse interrotto il signore
        // (dopo, «dicevi?» riprende da lì) e a chiamata finita il «Jarvis» in attesa torna ad ascoltare
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            let tipo = (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init(rawValue:))
            guard let tipo else { return }
            Task { @MainActor [weak self] in self?.audioInterrotto(iniziato: tipo == .began) }
        }
        carica()
        FotoOcchi.condivise.tieni(Set(messaggi.flatMap { ($0.fotoOcchi ?? []) + ($0.fotoChat ?? []) }))   // 13.9 (22): sul telefono restano le FOTO ancora in chat (e quelle da scegliere)
        FotoOcchi.condivise.copiaRimaste()           // 5 dic: le carte salvate rimaste a metà (app chiusa mentre JARVIS le guardava)
    }

    /// L'audio dell'iPhone è stato preso da altro (telefonata, Siri, allarme) o restituito.
    private func audioInterrotto(iniziato: Bool) {
        if ChiamataJarvis.attiva { return }      // 16.0 (35): l'audio è della telefonata di JARVIS (la chiude CallKit, non questo)
        if iniziato {
            switch fase {
            case .parlo, .elaboro: segnaInterruzione(); interrompi()
            case .ascolto: fermaAscolto(invia: false)
            case .attesa: break
            }
            // il microfono dell'attesa si è spento: va riacceso da capo a chiamata finita, non lasciato acceso ma «sordo»
            if Jarvis.usaAscoltoCloud { attesaMac.ferma() } else { richiamo.ferma() }
        } else {
            aggiornaRichiamo()
        }
    }

    // MARK: Interazione

    func toccaReattore() {
        // 9 nov: il dito alzato dopo la pressione lunga non è un tocco (13.7: anche se è rimasto giù a lungo)
        if let r = rilascioDaIgnorare {
            rilascioDaIgnorare = nil
            if Date().timeIntervalSince(r) < 3 { return }
        }
        fermaBenvenuto()
        Aptica.tocca(.medium)
        Suoni.tocco()
        // 13 nov (avvio SFUMATA): durante la sequenza d'avvio il microfono è chiuso (aperto, sentirebbe la voce di JARVIS II). Il tocco
        // vuol dire «voglio parlare»: la voce sfuma appena icone e chat sono finite (mai sopra i click) e JARVIS ascolta col bip, come
        // al tocco di sempre (ContentView, fine di `accendi`). Prima il tocco passava a RISERVATO e la voce andava avanti fino in fondo.
        if avvioInCorso, fase == .attesa {
            micSpento = false
            ascoltoDaAvvio = true
            Suoni.sfumaAvvio()
            return
        }
        switch fase {
        case .attesa:
            // 9 nov (logica approvata dal signore): SPENTO → il tocco lo riaccende e ascolta subito; con la musica il tocco ascolta
            // subito (la musica si abbassa); altrimenti il tocco passa fra IN ATTESA e RISERVATO (solo «Jarvis»)
            if micSpento { micSpento = false; Task { await avviaAscolto(bip: true) } }
            else if musicaSuona { LettoreMusica.condiviso.fermaPerJarvis(); Task { await avviaAscolto(bip: true) } }   // 9 nov sera: pausa, non sfuma
            else { riservato.toggle() }
        case .ascolto:
            if ascoltoCloud { chiudiAscoltoCloud(turno: turnoAscolto) } else { fermaAscolto(invia: true, toccato: true) }   // Mac: toccato = ho finito
        case .parlo, .elaboro:
            // 12 nov (il signore: «se clicco sul reattore mentre parla lo devo spegnere»): il tocco lo zittisce e basta, e JARVIS
            // torna in attesa nello stato di prima (IN ATTESA o RISERVATO). Prima il tocco lo zittiva e lo metteva in ascolto: se
            // aveva sentito per sbaglio, ripartiva da capo. La domanda interrotta resta: la frase dopo può completarla (come sempre)
            segnaInterruzione()
            ascoltaDopo = false             // dopo il tocco il microfono non si riapre da solo
            interrompi()
        }
    }

    /// `bip`: il «parli adesso» del tocco sul reattore (il tocco durante l'avvio ascolta a sequenza finita, col suo bip).
    func ascoltaSubito(bip: Bool = false) {
        guard fase == .attesa else { return }
        // 13.9 (4): il microfono è del Wiretap (aperto, anche dietro): lo dice invece di restare zitto
        if WiretapAperto.inRegistrazione { avviso = "Il microfono è del Wiretap che registra, Sir."; return }   // 14.0 (31): solo mentre registra
        Task { await avviaAscolto(bip: bip) }
    }

    /// 13 nov: il signore ha toccato il reattore durante la sequenza d'avvio: a sequenza finita JARVIS lo ascolta (ContentView).
    private(set) var ascoltoDaAvvio = false
    /// La richiesta del tocco durante l'avvio, una volta sola (ContentView, a sequenza finita).
    func prendiAscoltoDaAvvio() -> Bool {
        defer { ascoltoDaAvvio = false }
        return ascoltoDaAvvio
    }

    // MARK: 14 nov · il signore gli parla sopra (il signore: «una persona interrotta si zittisce e ascolta: la voce non scende come un
    // computer, un minimo di sfumatura sì»)

    /// Una sua parola vera, detta con la sua voce: JARVIS si ferma a metà frase (sfumatura minima, 60 ms) e lo ascolta.
    private func esitaVoce() {
        guard fase == .parlo else { return }
        cloud.esita()
        if sintesi.isSpeaking, !sintesi.isPaused { sintesi.pauseSpeaking(at: .word) }
    }

    /// Era un attimo («ma…» e poi niente, un «sì»): riprende dall'inizio della parola su cui si era fermato. `attacco`: si era fermato
    /// davvero (almeno mezzo secondo), quindi a volte riparte con «Dicevo…» (il signore: «sì, questo va bene ed è umano»).
    private func riprendiVoce(attacco: Bool = false) {
        let a = attacco && fase == .parlo && vocePerCloud ? Battute.ripresaBreve() : nil
        if let a { orecchio.testoDetto += " " + a }       // la sua eco non è il signore
        cloud.riprendi(attacco: a)
        if sintesi.isPaused { sintesi.continueSpeaking() }
    }

    /// Il signore ha iniziato a parlare mentre JARVIS parlava: JARVIS tace all'istante e resta in ascolto
    /// (l'orecchio continua a raccogliere la frase e la consegna a `interrottoAVoce` quando è finita).
    private func zittisciPerAscolto() {
        Posizione.scalda()                  // difetto 5: gli parla sopra, la frase nuova partirà fra poco: il GPS si sveglia ora
        segnaInterruzione()                 // prima di cambiare fase: serve per legare quello che sta per dire alla domanda di prima
        ascoltaDopo = false                 // gli ha parlato sopra («Mi dica, Sir», la domanda del diario): sta già ascoltando
        compitoPonte?.cancel()
        compitoRete?.cancel()
        compitoRete = nil
        chiudiOcchiNonManuali()             // 13.9 (22): gli Occhi manuali restano aperti
        sintesi.stopSpeaking(at: .immediate)
        cloud.ferma()
        bufferVoce = ""
        inCoda.removeAll()
        frasiRisposta.removeAll()
        flussoFinito = true
        stato = "La ascolto, Sir…"
        strumenti.annullaInSospeso()
        orecchio.testoDetto = ""
        fase = .ascolto
        Aptica.tocca(.light)
    }

    /// Il signore ha detto «Jarvis», «basta», «aspetta»… mentre JARVIS parlava, oppure ha finito la frase con cui l'ha interrotto.
    private func interrottoAVoce(_ resto: String) {
        fineFraseVoce = Date()              // idea B: la frase con cui l'ha interrotto è appena finita
        segnaInterruzione()
        interrompi()
        fase = .attesa
        stato = nil
        Aptica.tocca(.light)
        if Jarvis.eSoloSilenzio(resto) { aggiuntaInArrivo = false; dopoAspetta = .no; return }   // «muto», «basta», «Jarvis, zitto»: resta in attesa
        let (pulito, chiedeAggiunta) = Jarvis.togliRichiamo(resto)
        if chiedeAggiunta { aggiuntaInArrivo = true }
        if !pulito.isEmpty, eseguiComando(pulito) { aggiuntaInArrivo = false; return }   // solo «aspetta»: niente comando, riascolta
        if !pulito.isEmpty {
            Task { await instrada(resto) }    // ha detto cosa vuole: «Jarvis, che ore sono», «aspetta, e anche…»
        } else if chiedeAggiunta {
            if Jarvis.usaAscoltoCloud {
                // Mac: la frase «Jarvis, aspetta» arriva appena trascritta, senza i 5 secondi dell'orecchio dell'iPhone. Come in
                // attesa (instrada): lo ascolta per il resto dei 5 secondi e solo se tace «Mi dica, Sir» (decisione del signore, 24 ott)
                aggiuntaInArrivo = true
                dopoAspetta = .aspetta
                if resto.lowercased().contains("ascolt") { ascoltoLungoProssimo = true }
                Task { await avviaAscolto(silenzio: max(1.5, Dialogo.silenzioDopoAspetta - Jarvis.pausaFineFrase(resto))) }
                return
            }
            // «aspetta, ascoltami» e poi silenzio: l'orecchio ha già aspettato i 5 secondi (decisione del signore, 24 ott)
            miDica()
        } else {
            aggiuntaInArrivo = false          // «basta», «zitto», «stop»: tace e torna in attesa, come una persona
        }
    }

    /// «Aspetta» e poi silenzio (deciso dal signore, 24 ott): dopo 5 secondi JARVIS dice «Mi dica, Sir» e lo ascolta,
    /// senza bip, come dopo la domanda del diario. Se tace ancora, torna in attesa in silenzio: non lo ripete.
    /// 12 nov (P6): `fraseAMeta`, il cervello ha detto che la frase era rimasta a metà: se tace, JARVIS chiede il pezzo che manca.
    private enum DopoAspetta { case no, aspetta, miDica, fraseAMeta }
    private var dopoAspetta = DopoAspetta.no

    private func miDica() {
        dopoAspetta = .miDica
        if Impostazioni.muto { Task { await avviaAscolto() }; return }   // modalità muta: niente voce, ascolta e basta
        ascoltaDopo = true                       // finita la frase, il microfono si apre da solo
        annuncia(Dialogo.miDica)
    }

    /// 22 dic (debug; il signore: «tutto deve funzionare in modo omogeneo sia con comandi vocali che testuali»): i comandi dell'app
    /// («apri il meteo», «chiamami alle 8», «fissa la tab») valgono anche scritti, come detti. Prima andavano al cervello: più lenti,
    /// a pagamento, e «chiamami alle 8» lui non lo sa fare. Con una foto o un file da mandare è un messaggio. Vero: fatto.
    func comandoScritto(_ testo: String) -> Bool {
        let scritta = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        let volume = Dialogo.volume(scritta)
        if volume.cambio != nil, !volume.resto.isEmpty { return false }      // «Piano di lavoro…» scritto è un testo, non «parla piano»
        guard !scritta.isEmpty, fase == .attesa, foto == nil, fotoInsieme.isEmpty, fotoGiro.isEmpty, allegato == nil, filePronto == nil,
              fileInLettura == nil, eseguiComando(scritta) else { return false }
        Congedo.condiviso.zitto()
        return true
    }

    #if DEBUG
    /// Solo per il robot (claude/tocco-dopo): una frase detta, per la strada vera. Chi l'ha presa: «app» (un comando o la regia) o «cervello».
    func provaFrase(_ testo: String) async -> String {
        let prima = messaggi.filter { $0.ruolo == "user" }.count
        if eseguiComando(testo) { return "app" }
        await instrada(testo)
        return messaggi.filter { $0.ruolo == "user" }.count > prima ? "cervello" : "app"
    }
    #endif

    /// Un messaggio scritto (Invia): se JARVIS stava pensando o rispondendo, vale come un'interruzione a voce (23 ott, chiesto dal signore):
    /// il cervello vede la domanda interrotta e decide se è il seguito o una domanda nuova, come nel dialogo a voce.
    func inviaScritto(_ testo: String) async {
        // 12.0 (16): anche scritta, una frase del dialogo («rispondile che…», «mostrami il meteo», «sì») la fa subito l'app
        let scritta = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        if !scritta.isEmpty, fase == .attesa, filePronto == nil, fileInLettura == nil, let battuta = await Regia.condivisa.subito(scritta) {
            Congedo.condiviso.zitto()
            messaggi.append(Messaggio(ruolo: "user", testo: scritta))
            salva()
            Aptica.comandoFatto()                                        // 14 nov: dal motore, mai sopra il tocco della tab
            if !battuta.isEmpty { annunciaConSeguito(battuta) }
            return
        }
        segnaInterruzione()                          // solo se c'è una risposta vera in corso (pensa o parla); altrimenti non fa niente
        if let q = interruzioneValida(), !testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            await invia(testo, interrottoSu: q)
        } else {
            await invia(testo)
        }
    }

    /// La domanda interrotta, se l'interruzione vale ancora: due minuti (deciso dal signore, 24 ott). Scaduta, sparisce
    /// e quello che il signore dice dopo è una domanda nuova (prima restava per sempre).
    private func interruzioneValida() -> String? {
        guard rispostaInterrotta != nil, let q = domandaInterrotta else { return nil }
        guard let quando = quandoInterrotto, Date().timeIntervalSince(quando) < Dialogo.validitaInterruzione else {
            rispostaInterrotta = nil; quandoInterrotto = nil; domandaInterrotta = nil
            return nil
        }
        return q
    }

    /// Ricorda quale risposta il signore sta interrompendo: se poi aggiunge qualcosa, va unito alla domanda di prima.
    private func segnaInterruzione() {
        // solo la risposta a una domanda in corso: non un annuncio di sezione, una notifica letta o una frase del Diario
        guard fase == .parlo || fase == .elaboro, let ultimo = messaggi.last, ultimo.ruolo == "assistant", ultimo.id == idTurno else { return }
        rispostaInterrotta = ultimo.id
        quandoInterrotto = Date()
        // 12.0 (10): arrivata tutta? (allora «dicevi?» la riprende qui) e si era fermato su una sua domanda?
        interrottaCompleta = flussoFinito
        let ultimaDetta = dettoRisposta.map { $0.id == ultimo.id ? TagVoce.togli($0.testo) : "" } ?? ""
        interrottaSuDomanda = (fraseInVoce ?? "").trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("?")
            || ultimaDetta.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("?")
        if let i = messaggi.lastIndex(where: { $0.id == ultimo.id }) {
            if i > 0, messaggi[i - 1].ruolo == "user" { domandaInterrotta = messaggi[i - 1].testo }
            // H2: nella conversazione resta il punto esatto in cui l'ha fermato (le frasi finite di dire, non tutto il testo
            // arrivato dal cervello, che arriva in pochi secondi mentre la voce ci mette molto di più)
            if let d = dettoRisposta, d.id == ultimo.id { messaggi[i].detto = d.testo } else { messaggi[i].detto = "" }
            salva()
        }
    }

    /// «Muto», «stop», «basta», «zitto», «Jarvis, basta», «stai zitto», «fermati»: la frase è solo un ordine di silenzio.
    /// Serve quando il signore parla con qualcun altro: JARVIS tace, non risponde e torna in attesa.
    nonisolated static func eSoloSilenzio(_ frase: String) -> Bool {
        let parole = frase.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        guard !parole.isEmpty, parole.count <= 6 else { return false }
        let silenzio: Set<String> = ["muto", "muta", "zitto", "zitta", "basta", "stop", "fermati", "fermo", "silenzio", "taci", "shh", "sst"]
        let contorno: Set<String> = ["ok", "okay", "ehi", "hey", "dai", "adesso", "ora", "per", "favore", "stai", "sta", "fai", "e", "ho", "detto",
                                     "grazie", "va", "bene", "così", "cosi", "un", "attimo", "aspetta", "mettiti", "in", "attesa", "the", "please"]
        guard parole.contains(where: { silenzio.contains($0) }) else { return false }
        return parole.allSatisfy { p in silenzio.contains(p) || contorno.contains(p) || Richiamo.nomi.contains(where: { p.hasPrefix($0) }) }
    }

    /// Tace, non risponde e torna in attesa (ordine di silenzio).
    private func mettiInAttesa() {
        segnaInterruzione()
        interrompi()
        fase = .attesa
        stato = nil
        parziale = ""
        aggiuntaInArrivo = false
        dopoAspetta = .no
        ascoltaDopo = false                  // «muto»: niente microfono che si riapre da solo
        Aptica.tocca(.light)
    }

    /// 13.9 (19) · issue 23: le parole che negli Occhi fanno partire la foto.
    nonisolated private static let paroleScatto = #"(?i)\b(scatta(la|mi)?|scatto|scatti|fotografa(la|mi)?|fa(i|mmi) (una|la) foto)\b"#

    /// 13.9 (19) · issue 23: negli Occhi il signore chiede la foto («scatta», «scattala», «fotografa», «fai una foto»).
    nonisolated static func chiedeScatto(_ frase: String) -> Bool {
        frase.range(of: paroleScatto, options: .regularExpression) != nil
    }

    /// 13.9 (22) · FOTO: «salvala», «archiviala», «mettila in archivio», «salva la foto» → -1 (su, archivio); «scartala», «buttala»,
    /// «scarta la foto» → +1 (giù, scarta). Solo la frase intera (al più «Sir» in fondo): «salvala nelle note» non lo è.
    /// 07:05 (il signore: «con una foto selezionata, Jarvis salva, archivia, Jarvis elimina»): anche «salva», «archivia», «elimina»,
    /// «cancella», «scarta» da soli, ma quelli solo con FOTO o gli Occhi aperti (`azioneFotoSecca`).
    nonisolated static func azioneFotoSecca(_ frase: String) -> Int? {
        let t = frase.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it_IT"))
            .replacingOccurrences(of: #"[^a-z ]"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+(sir|jarvis)\s*$"#, with: "", options: .regularExpression)
            .split(separator: " ").joined(separator: " ")
        if ["salva", "archivia", "salvalo", "archivialo"].contains(t) { return -1 }
        if ["elimina", "cancella", "scarta", "eliminala", "cancellala", "butta", "eliminalo", "cancellalo"].contains(t) { return 1 }
        return nil
    }

    nonisolated static func azioneFoto(_ frase: String) -> Int? {
        let t = frase.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it_IT"))
            .replacingOccurrences(of: #"[^a-z' ]"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+(sir|jarvis)\s*$"#, with: "", options: .regularExpression)
            .split(separator: " ").joined(separator: " ")
        if t.range(of: #"^(salvala|archiviala|mettila in archivio|salva (la|questa) foto|archivia (la|questa) foto)$"#, options: .regularExpression) != nil { return -1 }
        if t.range(of: #"^(scartala|buttala|scarta (la|questa) foto|butta (la|questa) foto)$"#, options: .regularExpression) != nil { return 1 }
        // 4 dic · VIDEO: anche al maschile («salvalo», «scartalo») e col video
        if t.range(of: #"^(salvalo|archivialo|mettilo in archivio|salva (il|questo) video|archivia (il|questo) video)$"#, options: .regularExpression) != nil { return -1 }
        if t.range(of: #"^(scartalo|buttalo|scarta (il|questo) video|butta (il|questo) video)$"#, options: .regularExpression) != nil { return 1 }
        // 5 dic (il signore: «metti più comandi vocali»)
        if t.range(of: #"^(tienilo|tienila|lo tengo|la tengo|questo lo tengo|questa la tengo|salvalo nell'archivio|salvala nell'archivio|mettilo nell'archivio|mettila nell'archivio|salva il video|salva la foto)$"#, options: .regularExpression) != nil { return -1 }
        if t.range(of: #"^(buttalo via|buttala via|lo scarto|la scarto|scarta il video|scarta la foto|non lo voglio|non la voglio|via questo|via questa)$"#, options: .regularExpression) != nil { return 1 }
        return nil
    }

    /// 4 dic · VIDEO (il signore: «ogni azione tramite comandi vocali»): in FOTO «il prossimo», «quello prima», «fammelo vedere»,
    /// «fermalo»; con gli Occhi aperti «fammi vedere le foto». Solo la frase intera (al più «Sir» in fondo).
    nonisolated enum AzioneFlusso { case prossimo, precedente, mostra, ferma, apri }
    nonisolated static func azioneFlusso(_ frase: String) -> AzioneFlusso? {
        let t = frase.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it_IT"))
            .replacingOccurrences(of: #"[^a-z ]"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+(sir|jarvis)\s*$"#, with: "", options: .regularExpression)
            .split(separator: " ").joined(separator: " ")
        // 5 dic (il signore: «metti più comandi vocali»): più frasi per ognuna («il video dopo», «mostramelo», «chiudi il video»…)
        if t.range(of: #"^(il prossimo|la prossima|prossimo|prossima|il successivo|la successiva|quello dopo|quella dopo|avanti|vai avanti|il prossimo video|la prossima foto|il video dopo|la foto dopo|vai al prossimo|vai alla prossima|passa al prossimo|passa alla prossima|un altro|un'altra|un altra|successivo|successiva)$"#, options: .regularExpression) != nil { return .prossimo }
        if t.range(of: #"^(quello prima|quella prima|il precedente|la precedente|torna indietro|indietro|il video prima|la foto prima|il video di prima|la foto di prima|torna a quello prima|torna a quella prima|vai indietro|precedente)$"#, options: .regularExpression) != nil { return .precedente }
        if t.range(of: #"^(fammelo vedere|fammela vedere|fai partire il video|fallo partire|riproducilo|aprilo|aprila|guardalo|fammelo vedere grande|fammela vedere grande|mostramelo|mostramela|aprilo grande|aprila grande|guardiamolo|vediamolo|vediamola|fammi vedere il video|fai partire|parti col video)$"#, options: .regularExpression) != nil { return .mostra }
        if t.range(of: #"^(fermalo|fermala|ferma il video|chiudilo|chiudila|chiudi il video|chiudi la foto|esci dal video|torna alle foto|torna alle carte|basta video)$"#, options: .regularExpression) != nil { return .ferma }
        if t.range(of: #"^(fammi vedere le foto|apri le foto|fammi vedere i video|apri foto|le foto|mostrami le foto|mostrami i video|apri i video|i video|le foto e i video|fammi vedere foto e video|vediamo le foto|vediamo i video|fammi vedere cosa ho fatto)$"#, options: .regularExpression) != nil { return .apri }
        return nil
    }

    private func eseguiFlusso(_ a: AzioneFlusso) -> Bool {
        if let v = VistaImmagini.aVoce, v(a) { return true }          // 5 dic: il visore a tutto schermo (Foto, chat) davanti
        let f = FotoOcchi.condivise
        switch a {
        // 5 dic: con FOTO aperto la frase è sua anche quando non si può andare oltre (la prima, l'ultima): un suono, niente cervello
        case .prossimo: guard let m = f.muovi else { return false }; if !m(1) { Suoni.errore() }; return true
        case .precedente: guard let m = f.muovi else { return false }; if !m(-1) { Suoni.errore() }; return true
        case .mostra: return f.mostraGrande?(true) ?? false
        case .ferma: return f.mostraGrande?(false) ?? false
        case .apri: return occhi != nil ? (OcchiAperti.apriFoto?() ?? false) : false
        }
    }

    /// 13.9 (22) · FOTO: la foto al centro di FOTO (o l'ultima da scegliere) va nell'Archivio (-1) o si scarta (+1); vero se l'ha fatto
    /// (o se ha detto che non c'è nessuna foto). Falso: non si sta parlando di foto, la frase va al cervello.
    private func comandoFoto(_ verso: Int, maschile: Bool = false) -> Bool {
        // 5 dic: nel visore a tutto schermo (galleria, chat) «tienilo» e «buttalo via» non valgono (quello è già nel rullino): un
        // suono, e mai sulle carte degli Occhi rimaste dietro
        if VistaImmagini.aVoce != nil { Suoni.errore(); return true }
        let f = FotoOcchi.condivise
        let delleFoto = occhi != nil || f.flusso != nil || messaggi.last(where: { $0.ruolo == "user" })?.fotoOcchi != nil
        guard delleFoto else { return false }
        Aptica.tocca(.medium)
        if f.flusso?(verso) == true {
            // 4 dic · VIDEO: «salvalo», «scartalo», «il video» al maschile
            annuncia(verso < 0 ? (maschile ? "Archiviato, Sir." : "Archiviata, Sir.") : (maschile ? "Scartato, Sir." : "Scartata, Sir."))
            return true
        }
        guard let s = f.inAttesa.last else {
            annuncia(verso < 0 ? "Non c'è nessuna foto da archiviare, Sir." : "Non c'è nessuna foto da scartare, Sir.")
            return true
        }
        if verso < 0 { f.archivia(s.id) } else { f.scarta(s.id) }
        let m = s.eVideo
        annuncia(verso < 0 ? (m ? "Archiviato, Sir." : "Archiviata, Sir.") : (m ? "Scartato, Sir." : "Scartata, Sir."))
        return true
    }

    /// 4 dic · VIDEO: la frase parla di un video o è al maschile («salvalo», «scartalo»).
    nonisolated static func fotoAlMaschile(_ frase: String) -> Bool {
        frase.lowercased().range(of: #"\b(salvalo|archivialo|scartalo|buttalo|eliminalo|cancellalo|mettilo|tienilo|lo tengo|lo scarto|lo voglio|via questo)\b|video"#, options: .regularExpression) != nil
    }

    /// 13.9 (22): la frase chiede cosa c'è davanti adesso («cosa vedi?», «che vedi», «cosa sto guardando?», «cos'è questo?», «dimmi
    /// cosa vedi»): ci vuole una foto nuova. Non «cos'è quello a destra?» (parla della foto di prima).
    nonisolated static func chiedeVista(_ frase: String) -> Bool {
        let t = " " + frase.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it_IT"))
            .replacingOccurrences(of: #"[^a-z ]"#, with: " ", options: .regularExpression)
            .split(separator: " ").joined(separator: " ") + " "
        guard t.split(separator: " ").count <= 7 else { return false }
        return [" cosa vedi ", " che vedi ", " che cosa vedi ", " cosa stai vedendo ", " cosa sto guardando ", " che sto guardando ",
                " cos e questo ", " cos e questa ", " che cos e questo ", " che cos e questa ", " cosa c e qui ", " cosa c e davanti "]
            .contains { t.contains($0) }
    }

    /// 1 gen 2027: con gli Occhi aperti «leggi questo», «cosa c'è scritto qui?» sono per quello che ha davanti: leggeva l'ultimo messaggio
    /// arrivato, o rispondeva senza guardare. Solo queste frasi, intere.
    nonisolated static func chiedeLettura(_ frase: String) -> Bool {
        let t = togliRichiamo(frase).0.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it_IT"))
            .replacingOccurrences(of: #"[^a-z ]"#, with: " ", options: .regularExpression).split(separator: " ").joined(separator: " ")
        return ["leggi questo", "leggimi questo", "leggi qui", "leggimi qui", "cosa c e scritto", "cosa c e scritto qui", "che c e scritto", "che c e scritto qui",
                "che cosa c e scritto", "che cosa c e scritto qui", "leggi cosa c e scritto", "leggimi cosa c e scritto", "dimmi cosa c e scritto"].contains(t)
    }

    /// 14.0 (3): con Studio, Social o Browser davanti e una frase su quello che c'è sullo schermo, il turno parte con la schermata.
    private func schermataServe(_ frase: String) -> Bool {
        guard Regia.condivisa.pila?.voceDavanti?.sezione.paginaWeb == true else { return false }
        return Jarvis.parlaDelloSchermo(frase)
    }

    /// 14.0 (3): la frase parla di quello che c'è sullo schermo (si chiede solo con Studio, Social o Browser davanti).
    nonisolated static func parlaDelloSchermo(_ frase: String) -> Bool {
        let t = " " + frase.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it_IT"))
            .replacingOccurrences(of: #"[^a-z ]"#, with: " ", options: .regularExpression)
            .split(separator: " ").joined(separator: " ") + " "
        let chiavi: [String] = [" foto ", " immagine ", " schermo ", " schermata ", " pezzo ", " banco ", " disegno ", " sagoma ", " scultura ",
                                " rilievo ", " ologramma ", " oggetto ", " modello ",
                                " vedi ", " vede ", " guarda ", " guardi ", " guardare ", " vedere ", " questo qui ", " questa qui ",
                                " cosa ne pensi ", " che ne pensi ", " come ti sembra ", " ti piace ", " e venuto ", " e venuta ",
                                " aiutami ", " mi aiuti ", " aiutarmi ", " come faccio ", " cosa cambio ", " cosa devo ", " come miglioro "]
        return chiavi.contains { t.contains($0) }
    }

    /// 13.9 (19) · issue 23: la domanda sulla foto, senza la parola dello scatto («scatta, che cos'è?» → «che cos'è?»).
    nonisolated static func senzaScatta(_ frase: String) -> String {
        frase.replacingOccurrences(of: paroleScatto + #"[\s,.!;:]*"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,.!;:…-"))
    }

    /// Parole di richiamo all'inizio della frase: «Jarvis», «aspetta», «ascoltami»…
    /// Restituisce la frase senza richiamo e se il signore sta chiaramente completando la richiesta di prima.
    nonisolated static func togliRichiamo(_ frase: String) -> (String, Bool) {
        let richiami = ["jarvis", "giarvis", "ehi", "hey", "bro", "fratello", "frate", "socio", "amico", "capo", "aspetta", "aspetti", "ascoltami", "mi ascolti", "ascolta", "un attimo",
                        "un momento", "un secondo", "fermati", "senti", "scusa", "no", "ah", "ok", "allora"]
        let segnaliAggiunta = ["aspetta", "aspetti", "ascoltami", "mi ascolti", "ascolta", "un attimo", "un momento", "un secondo"]
        let attacchi = ["aggiungo", "volevo aggiungere", "dimenticavo", "e poi", "inoltre", "anche", "e anche"]   // «un'altra cosa» è una domanda nuova (Seguito)
        var t = frase.trimmingCharacters(in: .whitespacesAndNewlines)
        var aggiunta = false
        var cambiato = true
        while cambiato {
            cambiato = false
            t = t.trimmingCharacters(in: CharacterSet(charactersIn: " ,.!?;:…-"))
            let basso = t.lowercased()
            for r in richiami where basso.hasPrefix(r) {
                let dopo = basso.dropFirst(r.count)
                guard dopo.isEmpty || !(dopo.first!.isLetter) else { continue }   // «ascoltami» non è «ascolta» + «mi»
                if segnaliAggiunta.contains(r) { aggiunta = true }
                t = String(t.dropFirst(r.count))
                cambiato = true
                break
            }
        }
        let basso = t.lowercased()
        if attacchi.contains(where: { basso.hasPrefix($0 + " ") || basso == $0 }) { aggiunta = true }
        return (t, aggiunta)
    }

    /// 12 nov (A1, piano del dialogo approvato dal signore): il cervello dice che il signore non aveva finito («Gli ho detto»,
    /// «ci sono ancora delle…»). Come una persona, JARVIS non risponde: la risposta vuota sparisce, la domanda resta, e lo
    /// riascolta in silenzio. Quello che dice adesso è il seguito di quella frase (come dopo «aspetta»).
    /// 12 nov (P6, revisione del dialogo): se tace, non più «Mi dica, Sir» 5 secondi dopo: verso i 3 secondi dalla sua ultima
    /// parola (come quando lo dice la risposta anticipata) JARVIS chiede il pezzo che manca, sul punto («Cosa gli ha detto?»), già
    /// preparato mentre aspettava. «Mi dica, Sir» resta per «aspetta» e silenzio.
    private func aspettoDalCervello(id: UUID) {
        idTurno = nil
        compitoPonte?.cancel()
        compitoPonte = nil
        compitoRete = nil
        flussoFinito = true
        testiGrezzi[id] = nil
        stato = nil
        if let i = messaggi.firstIndex(where: { $0.id == id }), messaggi[i].testo.isEmpty { messaggi.remove(at: i); salva() }
        aspettoSu = messaggi.last(where: { $0.ruolo == "user" }).map { Jarvis.normaAnticipo($0.testo) }
        aggiuntaInArrivo = true
        dopoAspetta = .fraseAMeta
        let resta = max(1.2, 3.0 - (misuraDa.map { Date().timeIntervalSince($0) } ?? 1.5))   // ~3 s dalla sua ultima parola
        switch fase {
        case .ascolto:
            return                                   // ha già ripreso a parlare: lo sta ascoltando
        case .parlo:
            ascoltaDopo = true                       // stava dicendo la frase d'attesa: finita quella, il microfono si riapre
        case .elaboro, .attesa:
            fase = .attesa
            if richiamo.sveglio { return }           // il «Jarvis» in attesa sta già raccogliendo le sue parole
            Task {
                await avviaAscolto(silenzio: resta)
                preparaDomandaSulPunto()             // dopo: l'ascolto che parte butta le risposte anticipate di prima
            }
        }
    }

    /// 12 nov (P6): la frase era rimasta a metà («Gli ho detto che…») e il signore tace. Come una persona, JARVIS chiede il pezzo
    /// che manca, sul punto («Cosa gli ha detto?»): la frase riparte uguale e il cervello sa che lui si è fermato lì (dopo_aspetto).
    /// La domanda è quasi sempre già pronta: preparata mentre lui taceva (`preparaDomandaSulPunto`), parte appena scade il silenzio.
    private func rispondiAFraseAMeta() {
        dopoAspetta = .no
        aggiuntaInArrivo = false
        guard let i = messaggi.lastIndex(where: { $0.ruolo == "user" }), i == messaggi.count - 1 else { scartaAnticipo(); return }
        let u = messaggi[i]
        messaggi.remove(at: i)
        salva()
        aspettoSu = Jarvis.normaAnticipo(u.testo)
        fraseAVoce = u.testo                         // è una frase detta a voce: il cervello la tratta come tale
        fineFraseVoce = Date()                       // i tempi del turno contano da adesso, non dal silenzio voluto
        Task { await invia(u.testo, comeAggiunta: u.aggiunta == true, comeSeguito: u.seguito == true, interrottoSu: u.interruzione,
                           nascosto: u.nascosto, ripetuta: true) }
    }

    /// 12 nov (P6): mentre JARVIS aspetta in silenzio che il signore continui la frase rimasta a metà, la domanda sul punto si prepara
    /// già (risposta anticipata con `dopo_aspetto`): se lui tace, parte allo scadere senza un altro giro dal cervello; se riprende a
    /// parlare, si butta. La frase resta in chat: per il cervello si manda senza di lei, com'è la conversazione quando parte davvero.
    private func preparaDomandaSulPunto() {
        guard anticipoAcceso, fase == .ascolto, dopoAspetta == .fraseAMeta, let u = messaggi.last, u.ruolo == "user",
              u.interruzione == nil, u.aggiunta != true, u.nascosto == nil else { return }
        var m = Messaggio(ruolo: "user", testo: u.testo)
        if u.seguito == true { m.seguito = true }
        lanciaAnticipo(m, dopoAspetto: true, senza: u.id)
    }

    /// 12 nov (P5): la frase presa dall'ascolto libero non era per JARVIS (parlava con un'altra persona, al telefono, alla TV). Come
    /// una persona, JARVIS non dice niente: la frase e la risposta vuota spariscono dalla chat e torna in attesa, in silenzio.
    /// 12.0 (10): la frase resta in memoria per 8 secondi (deciso dal signore): se lui la rivendica («Jarvis?», «ci sei?», «dico a
    /// te»), JARVIS risponde a quella. Intanto l'ascolto senza «Jarvis» prende anche i richiami (`recuperoFinoA`).
    private func silenzioDalCervello(id: UUID) {
        if let i = messaggi.firstIndex(where: { $0.id == id }), i > 0, messaggi[i - 1].ruolo == "user" {
            let u = messaggi[i - 1]
            fraseTaciuta = FraseTaciuta(testo: baseRecupero ?? u.testo, seguito: u.seguito == true, interruzione: u.interruzione,
                                        nascosto: u.nascosto, quando: Date())
            richiamo.recuperoFinoA = Date().addingTimeInterval(FineFrase.memoriaSilenzio)
        }
        baseRecupero = nil
        concludiDoppione(id: id)
        aggiuntaInArrivo = false
        dopoAspetta = .no
    }

    /// 12.0 (10): la frase taciuta, se il signore ha cominciato a parlare entro 8 secondi dal silenzio di JARVIS.
    private func fraseTaciutaValida() -> FraseTaciuta? {
        guard let t = fraseTaciuta else { return nil }
        let inizio = inizioUltimaFrase ?? Date()
        guard inizio.timeIntervalSince(t.quando) < FineFrase.memoriaSilenzio, Date().timeIntervalSince(t.quando) < 60 else {
            fraseTaciuta = nil
            return nil
        }
        return t
    }

    /// 12.0 (10): un lavoro della regia che deve aspettare la fine della voce di JARVIS (Shazam, l'Interprete, la Sentinella non
    /// devono sentirla); se JARVIS non sta parlando né pensando, parte subito.
    private func dopoLaVoce(_ lavoro: @escaping @MainActor () -> Void) {
        // 16.0 (35): al telefono una sezione col microfono o la fotocamera (Wiretap, Occhi, Shazam…) si prenderebbe l'audio della
        // chiamata: si apre a telefonata finita, come l'allarme di Bea
        if ChiamataJarvis.attiva { lavoriDopoChiamata.append(lavoro); return }
        if fase == .parlo || fase == .elaboro { lavoriDopoVoce.append(lavoro) } else { lavoro() }
    }

    /// 12.0 (10): il signore dice che la frase su cui JARVIS ha taciuto era per lui. `certo`: l'ha detto col nome o toccando il
    /// reattore: JARVIS risponde a quella (col parere, se l'ha chiesto: «tu che ne pensi?»). Senza il nome («ci sei?» preso
    /// dall'ascolto libero) poteva parlare ancora con l'altra persona: la frase di prima e il richiamo vanno insieme al cervello,
    /// che decide (e tace di nuovo se non era per lui).
    private func recupera(_ t: FraseTaciuta, frase: String, parere: String, certo: Bool) {
        fraseTaciuta = nil
        richiamo.recuperoFinoA = .distantPast
        let testo: String
        if certo { testo = parere.isEmpty ? t.testo : t.testo + " … " + parere } else { testo = t.testo + " … " + frase }
        baseRecupero = certo ? nil : t.testo
        recuperoProssimo = certo ? "nome" : "libero"
        fraseLibera = !certo
        fraseAVoce = testo
        fineFraseVoce = Date()
        Aptica.tocca(.soft)
        Task { await invia(testo, comeSeguito: t.seguito, interrottoSu: t.interruzione, nascosto: t.nascosto, ripetuta: true) }
    }

    /// 12.0 (10): «dicevi?», «continua pure», «scusa, vai avanti», «dove eri rimasto?»: il signore l'aveva interrotto e adesso vuole
    /// che JARVIS finisca la SUA frase (deciso dal signore). Se la risposta era arrivata tutta, JARVIS la riprende da qui, subito e
    /// dal punto esatto (dopo una pausa lunga con un «dicevo…» davanti, come una persona); se no, la frase va al cervello con la
    /// risposta interrotta e il cervello continua da lì (come prima). Falso: non è una ripresa.
    private func riprendiSeChiesto(_ frase: String) -> Bool {
        // 12.0 (12) · errore 2: con la musica in coda e la Musica davanti (o la canzone che suona, o ferma mentre JARVIS parlava),
        // «avanti», «indietro», «play» sono i tasti della musica; per la sua frase restano «dicevi?», «continua»
        let l = LettoreMusica.condiviso
        if l.voce != nil, Regia.eTastoMusica(frase), Regia.condivisa.davantiNome == "Musica" || musicaSuona || l.fermataDaJarvis { return false }
        guard rispostaInterrotta != nil, !BrowserVoce.aperto, interruzioneValida() != nil,
              FineFrase.chiedeDiContinuare(frase, dopoDomanda: interrottaSuDomanda, libera: fraseLibera) else { return false }
        guard interrottaCompleta, let id = rispostaInterrotta, let i = messaggi.lastIndex(where: { $0.id == id }), i == messaggi.count - 1,
              let resto = FineFrase.restoDaDire(messaggi[i].testo, detto: messaggi[i].detto ?? "") else { return false }
        let pausa = quandoInterrotto.map { Date().timeIntervalSince($0) } ?? 0
        chiudiInterruzione()
        fraseLibera = false
        fraseAVoce = ""
        if resto.isEmpty { annuncia(Battute.avevoFinito()); return true }
        let giaDetto = messaggi[i].detto ?? ""
        messaggi[i].detto = nil                    // il signore la sente fino in fondo: nella conversazione torna intera
        salva()
        interrompi()
        idTurno = id
        dettoRisposta = (id, giaDetto)             // se la interrompe di nuovo, il punto si segna giusto
        rispostaIniziata = true
        frasiVoce = []
        flussoFinito = false
        if pausa > 4, let attacco = Battute.dicevo() { dici(attacco) }   // «Dicevo…»: non fa parte della risposta
        accodaVoce(resto + " ", di: id)
        accodaVoce("", forza: true, di: id)
        flussoFinito = true
        if inCoda.isEmpty { fineParlato() }
        return true
    }

    /// 12 nov (P1): «ho capito», «sì sì sì», «ok grazie» mentre JARVIS parla. Come una persona finisce la frase che sta dicendo e si
    /// ferma: il resto della risposta non arriva più e non si dice (in chat resta quello che è arrivato, e il cervello sa fin dove l'ha
    /// sentita). Se in quel momento non sta dicendo una frase della risposta (aspetta il resto dal cervello, o sta dicendo la frase
    /// d'attesa), si ferma subito, come col tocco sul reattore.
    private func chiusuraGentile() {
        guard fase == .parlo || fase == .elaboro, idTurno != nil else { return }
        compitoRete?.cancel()
        compitoRete = nil
        compitoPonte?.cancel()
        bufferVoce = ""                              // la frase a metà nel buffer non parte
        if frasiRisposta.isEmpty { segnaInterruzione(); ascoltaDopo = false; interrompi(); return }
        fermaDopoFrase = true
    }

    /// 12 nov (errore 3): la pausa minima per la frase che il richiamo sta raccogliendo: 3 s se è quella su cui il cervello ha detto
    /// «aspetto» (con parole nuove si torna alla pausa normale).
    private func pausaMinimaPer(_ resto: String) -> Double {
        guard pausaMinimaAscolto > 0, let s = aspettoSu else { return 0 }
        if Jarvis.normaAnticipo(Jarvis.fraseAnticipabile(resto)) == s { return pausaMinimaAscolto }
        pausaMinimaAscolto = 0
        return 0
    }

    /// 12 nov (A3, P2, P3): una frase detta a voce è finita (ascolto o richiamo). Come ha parlato rispetto al suo solito (velocità,
    /// forza, esitazioni) e cosa ha sentito il classificatore dei suoni (una risata, un sospiro, un sussurro) → `voceCome` per il
    /// cervello; il suo solito impara; il sussurro accende la risposta sottovoce; l'intonazione finale va nei tempi del turno.
    private func chiudiFraseDetta(testo: String, inizio: Date?, fine: Date) {
        inizioUltimaFrase = inizio ?? fine               // 12.0 (10): per il recupero (8 s) e per «dopo_risposta_s»
        let secondi = inizio.map { max(0, fine.timeIntervalSince($0)) } ?? 0
        let forza = VoceAttiva.condivisa.forzaMedia
        let segnali = segnaliFrase(inizio: inizio ?? fine, secondi: secondi)
        voceCome = ComeParla.condiviso.riga(testo: testo, secondi: secondi, forzaDb: forza, segnali: segnali.note)
        Battute.sentito(voceCome)                         // 12.0 (12) · B5: le battute di JARVIS seguono come sta (ride, sospira, va di fretta)
        if secondi > 0 { ComeParla.condiviso.impara(testo: testo, secondi: secondi, forzaDb: forza) }
        if segnali.sussurra { Jarvis.sussurroFino = Date().addingTimeInterval(120) }
        else if Date() < Jarvis.sussurroFino { Jarvis.sussurroFino = .distantPast }
        // com'era finita la voce quando ha smesso di parlare (adesso, dopo la pausa, sarebbe sempre «incerta»)
        ultimaIntonazione = Intonazione.condivisa.giudizio(ora: Jarvis.ultimaVoceSentita() + 0.1)
    }

    /// L'istante (orologio di sistema) dell'ultima voce sentita dal microfono; adesso se non l'ha mai sentita.
    nonisolated private static func ultimaVoceSentita() -> TimeInterval {
        let silenzio = VoceAttiva.condivisa.silenzioPerFineFrase      // 13 nov: la voce viva, non il rumore della stanza
        return ProcessInfo.processInfo.systemUptime - (silenzio < 30 ? silenzio : 0)
    }

    /// 12 nov (P2): risate, sospiri e sussurro della frase cominciata a `inizio`. Il sussurro vale solo se la voce non aveva altezza
    /// (si sussurra senza voce): una voce lontana o bassa, che il classificatore può scambiare per un sussurro, non lo è, e JARVIS non
    /// risponde sottovoce per sbaglio.
    private func segnaliFrase(inizio: Date, secondi: Double) -> (note: [String], sussurra: Bool) {
        let s = AmbienteSonoro.condiviso.segnaliVoce(inizio: inizio)
        guard s.sussurra else { return s }
        let sonore = Intonazione.condivisa.misure(ultimi: max(1, secondi) + 0.5, ora: Jarvis.ultimaVoceSentita() + 0.1).count
        if sonore < 8 { return (note: s.note + ["sussurra"], sussurra: true) }
        return (note: s.note, sussurra: false)
    }

    /// Decide se la frase è una domanda nuova o il completamento della precedente, e la manda al cervello.
    private func instrada(_ fraseIntera: String) async {
        defer { scartaAnticipo() }              // 11 nov: una risposta anticipata non adottata (comando, «aspetta», muto…) si butta
        let frase = sottovoce(fraseIntera)
        if frase.isEmpty { return }
        if Jarvis.eSoloSilenzio(frase) { mettiInAttesa(); return }   // stava parlando con qualcun altro: «Jarvis, muto»
        // 12.0 (10): «Jarvis?», «ci sei?», «dico a te» entro 8 secondi dalla frase su cui ha taciuto: era per lui
        if let t = fraseTaciutaValida(), let parere = FineFrase.richiamoDopoSilenzio(frase) {
            recupera(t, frase: frase, parere: parere, certo: !fraseLibera || FineFrase.haNome(fraseIntera))
            return
        }
        // 12.0 (10): «dicevi?», «continua pure», «scusa, vai avanti»: JARVIS finisce la sua frase, dal punto esatto
        if riprendiSeChiesto(frase) { return }
        // nel Confidente con la conversazione incollata: la frase è la domanda su quella conversazione («ho esagerato io?»)
        if let domanda = ConfidenteAperto.domanda, domanda(Jarvis.togliRichiamo(frase).0) { return }
        // dentro Occhi o Cucina: la frase fa scattare la foto e parte insieme a lei («Jarvis, guarda là in fondo»)
        // 13.9 (19) · ISSUE 23 (il signore, 28 nov 04:25: «sia io che gli dia come comando vocale scatta, non che qualsiasi parola lo
        // faccia scattare»): negli Occhi la foto parte solo con «scatta» (e con «fotografa», «fai una foto»); il resto della frase è
        // la domanda sulla foto. Le altre frasi vanno a JARVIS come sempre, senza foto. La Cucina resta com'era.
        // 13.9 (22) (il signore, 28 nov 08:44: «cosa vedi dice sempre la stessa cosa»): con gli Occhi manuali aperti anche «cosa vedi?»,
        // «cosa sto guardando?», «cos'è questo?» scattano e partono con la foto nuova (prima andavano al cervello senza foto, e lui
        // rispondeva sulla foto di prima)
        // 29 dic · CIELO: col cielo acceso «cosa sto guardando?» e «cos'è quella?» sono per lui: dice cosa ha agganciato, senza foto
        let vista = !(occhi?.cucina ?? true) && !ComandoCielo.acceso && (Jarvis.chiedeVista(frase) || Jarvis.chiedeLettura(frase))
        if let o = occhi, let scatta = OcchiAperti.scatta, o.cucina || Jarvis.chiedeScatto(frase) || vista {
            let detta = Jarvis.togliRichiamo(frase).0
            let domanda = o.cucina || vista && !Jarvis.chiedeScatto(frase) ? detta : Jarvis.senzaScatta(detta)
            domandaOcchi = domanda.isEmpty ? nil : domanda
            if !scatta() { domandaOcchi = nil }          // lo scatto non è partito: la frase non resta in giro
            return
        }
        // 13.9 (22) · FOTO (il signore, 28 nov 06:04–06:14): «salvala» la mette nell'Archivio (cartella occhi), «scartala» la toglie.
        // Con FOTO aperto vale per la foto al centro (con lo stesso volo dello swipe), se no per l'ultima scattata. Solo quando si sta
        // parlando delle foto (Occhi aperti, FOTO aperto, o l'ultima domanda era una foto di Occhi): se no la frase va al cervello
        let fraseFoto = Jarvis.togliRichiamo(frase).0
        if let verso = Jarvis.azioneFoto(fraseFoto), comandoFoto(verso, maschile: Jarvis.fotoAlMaschile(fraseFoto)) { return }
        if let verso = Jarvis.azioneFotoSecca(fraseFoto), occhi != nil || FotoOcchi.condivise.flusso != nil,
           comandoFoto(verso, maschile: Jarvis.fotoAlMaschile(fraseFoto)) { return }
        if let a = Jarvis.azioneFlusso(fraseFoto), eseguiFlusso(a) { return }                  // 4 dic · VIDEO: FOTO a voce
        fraseAVoce = ""
        let (pulito, chiede) = Jarvis.togliRichiamo(frase)
        if chiede && pulito.isEmpty {                 // solo «aspetta, ascoltami»: lo riascolto, la frase vera arriva adesso
            aggiuntaInArrivo = true
            dopoAspetta = .aspetta
            if frase.lowercased().contains("ascolt") { ascoltoLungoProssimo = true }   // 11 nov: «ascoltami» = lo lascio finire
            // se tace: «Mi dica, Sir» 5 secondi dopo che ha smesso di parlare (la pausa di fine frase è già passata)
            await avviaAscolto(silenzio: max(1.5, Dialogo.silenzioDopoAspetta - Jarvis.pausaFineFrase(frase)))
            return
        }
        // 12.0 (10): le azioni più usate della sezione davanti («aggiungi il latte» con la Spesa davanti) partono subito, senza il
        // cervello, con la battuta di JARVIS
        Congedo.condiviso.zitto()                                         // 12.0 (16): ha parlato lui, niente congedo in arrivo
        if !pulito.isEmpty { Battute.ritmo(pulito, dopoRisposta: FineFrase.dopoRisposta(fine: fineUltimaRisposta, inizio: inizioUltimaFrase)) }
        let inizioComando = Date()
        if !pulito.isEmpty, filePronto == nil, fileInLettura == nil, var battuta = await Regia.condivisa.subito(pulito) {
            // 13.1 (2): col telefono bloccato (tasto Azione) la sezione si apre, ma lui non la vede: lo dice
            if !Jarvis.usaAscoltoCloud, UIApplication.shared.applicationState == .background, Regia.condivisa.apertaAlle >= inizioComando { battuta = "La trova aperta appena sblocca, Sir." }
            chiudiInterruzione()
            fraseAVoce = ""
            Aptica.comandoFatto()                                        // 14 nov: dal motore, mai sopra il tocco della tab
            // 12.0 (16): anche dopo una frase dell'app il seguito vale senza «Jarvis» (il dialogo continua)
            if !battuta.isEmpty { annunciaConSeguito(battuta) } else { richiamo.seguitoFinoA = Date().addingTimeInterval(Dialogo.finestraSeguito); fineUltimaRisposta = Date() }
            return
        }
        let riprende = chiede || aggiuntaInArrivo           // «aspetta…» detto adesso o un attimo fa
        aggiuntaInArrivo = false
        dopoAspetta = .no
        let interrottoSu = interruzioneValida()             // l'interruzione vale due minuti (deciso dal signore, 24 ott)
        defer { rispostaInterrotta = nil; quandoInterrotto = nil; domandaInterrotta = nil }
        // Come in una conversazione vera, decide il cervello (22 ott, chiesto dal signore): niente frasi incollate a forza.
        // L'aveva interrotto (tocco, «Jarvis», voce sopra, anche solo «muto»): il cervello vede la domanda interrotta,
        // la risposta tagliata e la frase nuova, e capisce lui se è il seguito (risponde a tutto insieme) o una domanda nuova.
        if let q = interrottoSu {
            let detta = pulito.isEmpty ? frase : pulito         // anche solo «no», «ok»: va con la sua domanda interrotta
            fraseAVoce = detta
            await invia(detta, interrottoSu: q)
            return
        }
        // non interrotto: se riprende il discorso («aspetta…», «ascoltami…», entro un minuto dall'ultima domanda)
        // la frase va come possibile seguito, e anche qui decide il cervello se completa quella di prima o è nuova
        let ultimaDomanda = messaggi.last(where: { $0.ruolo == "user" })
        let vicino = ultimaDomanda.map { Date().timeIntervalSince($0.data) < (riprende ? 300 : 60) } ?? false
        fraseAVoce = pulito.isEmpty ? frase : pulito   // solo una frase nuova e intera: se era un comando storpiato, si impara
        // 12.0 (12) · errore 1: «riprendo il discorso» solo se la frase è ellittica («e sabato?», «anche a lui») o se ha detto
        // «aspetta» (stamattina ogni frase entro un minuto era «seguito» e il cervello mescolava la musica col muro dell'ufficio)
        await invia(pulito.isEmpty ? frase : pulito, comeSeguito: vicino && (riprende || FineFrase.fraseEllittica(pulito.isEmpty ? frase : pulito)))
    }

    // MARK: Richiamo («Jarvis» in attesa)

    /// Acceso solo in attesa, con l'app in primo piano e nulla aperto sopra; spento in ogni altro momento.
    /// In attesa e mentre pensa (prima che inizi a parlare): «Jarvis» lo chiama o lo ferma. Mentre parla c'è l'orecchio.
    private var richiamoServe: Bool {
        !inBenvenuto && !avvioInCorso && !micSpento && !micChiusoFuori && Impostazioni.richiamo && richiamoConsentito
            && !ChiamataJarvis.attiva                   // 16.0 (35): al telefono il microfono è dell'ascolto della chiamata
            && (fase == .attesa || (fase == .elaboro && !orecchio.attivo))
            && !(occhi != nil && fase == .elaboro)      // Occhi aperti dal cervello, che aspetta la foto: lì non si interrompe
    }

    private func aggiornaRichiamo() {
        if WiretapAperto.inRegistrazione {                      // 13.9 (3): il microfono è del Wiretap, nemmeno il «Jarvis» in attesa (14.0 (31): solo mentre registra)
            avvioRichiamo?.cancel()
            if Jarvis.usaAscoltoCloud { attesaMac.ferma() } else { richiamo.ferma() }
            return
        }
        if Jarvis.usaAscoltoCloud {                      // Mac: l'attesa la fa AttesaMac (battiti e frasi in cloud)
            avvioRichiamo?.cancel()
            // sul Mac sente anche mentre JARVIS parla o pensa (come l'orecchio dell'iPhone): così gli si parla sopra
            let serve = !inBenvenuto && !avvioInCorso && !micSpento && !musicaSuona && !riservato && Impostazioni.richiamo && richiamoConsentito && fase != .ascolto
                && !(occhi != nil && fase == .elaboro)          // Occhi aperti dal cervello, che aspetta la foto: lì non si interrompe
            guard serve else { attesaMac.ferma(); return }
            guard !attesaMac.attivo else { return }
            avvioRichiamo = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(500))       // dopo che la voce di JARVIS ha liberato l'audio
                guard let self, !Task.isCancelled, !self.inBenvenuto, self.fase != .ascolto else { return }
                self.attesaMac.avvia()
            }
            return
        }
        if richiamo.sveglio { return }                   // sta raccogliendo la frase dopo «Jarvis»: non lo tocco
        richiamo.soloNome = musicaSuona || riservato     // 9 nov: RISERVATO (a mano o con la musica): solo «Jarvis»
        avvioRichiamo?.cancel()
        guard richiamoServe else { richiamo.ferma(); restituisciMusica(); return }
        guard !richiamo.attivo else { return }
        // in attesa un attimo di respiro (il microfono di quando parlava si libera); mentre pensa, subito.
        // M6: prima erano 450 ms, per lasciar finire il segnale «pronto», che col richiamo acceso non suona mai: intanto
        // un «Perché?» detto appena JARVIS aveva finito cadeva nel vuoto
        restituisciMusica()                              // 9 nov: tornato in attesa con la musica, fra 1,5 s la musica risale
        // 9 nov: con la musica, finita la risposta l'orecchio riparte dopo che la musica è risalita (1,5 s, come vuole il signore)
        let ritardo = fase == .attesa ? (musicaSuona ? 1700 : 150) : 100
        avvioRichiamo = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(ritardo))
            guard let self, !Task.isCancelled, self.richiamoServe else { return }
            // 9 nov sera: con la musica, prima di riaccendere il «Jarvis» la musica dev'essere tornata su
            if self.musicaSuona, self.fase == .attesa { await self.rilasciaMusica() }
            guard !Task.isCancelled, self.richiamoServe, !self.richiamo.attivo else { return }
            self.richiamo.avvia()
        }
    }

    /// 9 nov: con la musica, tornato in attesa (anche da un ascolto senza frase) l'audio si restituisce:
    /// la musica abbassata dall'ascolto torna al suo volume. Un attimo dopo, così una domanda appena partita non la rialza.
    private func restituisciMusica() {
        guard musicaSuona, fase == .attesa, !Jarvis.usaAscoltoCloud, !ChiamataJarvis.attiva else { return }   // 16.0 (35): al telefono la musica resta ferma
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1500))
            // 9 nov sera: la musica del lettore dentro JARVIS, messa in pausa per ascoltare, riparte da dove era
            if let self, self.fase == .attesa, self.inCoda.isEmpty, LettoreMusica.condiviso.fermataDaJarvis, !ChiamataJarvis.attiva {
                await LettoreMusica.condiviso.riprendiDopoJarvis()
                return
            }
            guard let self, self.musicaSuona, self.fase == .attesa, self.inCoda.isEmpty, !self.inBenvenuto, !self.richiamo.attivo,
                  !AscoltoShazam.condiviso.suonaDentro else { return }   // la canzone di Shazam suona dentro JARVIS: l'audio resta acceso
            await self.rilasciaMusica()
        }
    }

    /// 9 nov sera (il signore: «dopo la risposta di Jarvis la musica non torna»): la musica abbassata torna su solo quando l'audio di
    /// JARVIS si spegne davvero. A volte iOS dice «occupato» (un suono che finisce, il microfono che si libera) e prima non si
    /// riprovava: la musica restava bassa. Ora: niente più «abbassa gli altri», poi si spegne, riprovando fino a 6 volte (2 s).
    func rilasciaMusica() async {
        let sessione = AVAudioSession.sharedInstance()
        for _ in 0..<6 {
            guard !MicrofonoSezioni.occupato, !ChiamataJarvis.attiva else { return }   // 13.9 (3–4): l'audio è del Wiretap o di una sezione (16.0 (35): o della telefonata)
            guard fase == .attesa, inCoda.isEmpty, !richiamo.attivo, !AscoltoShazam.condiviso.suonaDentro,
                  !LettoreMusica.condiviso.suona, !LettoreMusica.condiviso.fermataDaJarvis else { return }   // la musica è nostra: l'audio resta
            try? sessione.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP])
            do { try sessione.setActive(false, options: .notifyOthersOnDeactivation); return } catch {
                try? await Task.sleep(for: .milliseconds(330))
            }
        }
    }

    /// Ha sentito «Jarvis»: reattore in ascolto, il richiamo continua a raccogliere la frase.
    private func richiamato() {
        anticipiTurno = 0                                // 11 nov: una frase nuova dopo «Jarvis»: fino a 3 risposte anticipate
        pausaMinimaAscolto = 0                           // 12 nov (errore 3): la pausa lunga valeva per la frase di prima
        scartaAnticipo()
        Posizione.scalda()                               // difetto 5: il GPS si sveglia mentre il signore dice la frase
        // 9 nov: con la musica il microfono dell'attesa non abbassa la canzone: detto «Jarvis», si passa all'ascolto vero, che la
        // abbassa (.duckOthers); il bip dice di parlare. Sul Mac l'attesa con la musica è spenta come prima.
        if musicaSuona, !Jarvis.usaAscoltoCloud {
            if fase == .elaboro { segnaInterruzione(); interrompi() }
            richiamo.ferma()
            LettoreMusica.condiviso.fermaPerJarvis()     // 9 nov sera: il lettore dentro JARVIS non si abbassa: pausa, riparte dopo
            Task {
                await avviaAscolto(bip: true)
                if fase == .attesa { aggiornaRichiamo() }   // l'ascolto non è partito: il «Jarvis» in attesa torna acceso
            }
            return
        }
        if fase == .elaboro {                            // stava pensando: lo fermo, come un'interruzione
            segnaInterruzione()
            interrompi()
        }
        if Jarvis.usaAscoltoCloud {
            // sul Mac la frase dopo «Jarvis» la registra JARVIS e la trascrive in cloud: si parte dagli ultimi 2 secondi
            // già sentiti (dentro c'è «Jarvis» e l'inizio della domanda; il nome poi si toglie da solo)
            avviso = nil
            parziale = ""
            Task { await avviaAscolto(dalNome: true) }
            return
        }
        avviso = nil
        parziale = ""
        stato = nil
        fase = .ascolto
        // chiamato a voce: niente bip, come una persona che si gira ad ascoltare (vibrazione leggera e reattore acceso)
        Aptica.tocca(.soft)
    }

    /// Il rito di Tony: due battiti di mani + «Wake up, daddy's home», in qualsiasi ordine, a meno di 8 secondi l'uno dall'altra.
    /// Arrivati tutti e due: i Clash per qualche secondo, poi il saluto. Da soli: i battiti danno il segnale «pronto» e aspettano
    /// la frase (che passa anche senza «Jarvis»); la frase aspetta i battiti e, se non arrivano, il rito parte lo stesso.
    /// 14 nov (il signore: «a volte mentre ascolto la musica da Apple Music o da Spotify… o della musica che sto sentendo da fuori
    /// nella vita vera… Trrrr, parte il cazzo di avvio»): i colpi di batteria di una canzone sembrano battiti di mani, e da soli,
    /// dopo 4 secondi, facevano partire il rito (i Clash, o il suono d'avvio se l'anteprima non arriva). Ora i battiti da soli non
    /// fanno partire più niente: aspettano la frase di Tony per 8 secondi, e solo la frase fa partire il rito. Con JARVIS dietro
    /// (il dialogo che continua fuori dall'app) i battiti non contano affatto.
    private var inBenvenuto = false
    private var ultimiBattiti = Date.distantPast
    private var ultimaFraseTony = Date.distantPast
    private static let finestraRito: TimeInterval = 8

    private var compitoBenvenuto: Task<Void, Never>?
    private var attesaBattiti: Task<Void, Never>?

    /// Due battiti di mani.
    private func applaudito() {
        guard fase == .attesa, !inBenvenuto, !musicaSuona, !riservato else { return }   // 9 nov: con la musica (e in RISERVATO) niente battiti
        guard UIApplication.shared.applicationState == .active else { return }          // 14 nov: con JARVIS dietro i battiti non contano
        if Date().timeIntervalSince(ultimaFraseTony) < Jarvis.finestraRito { benvenuto(); return }
        ultimiBattiti = Date()
        Aptica.tocca(.medium)
        Suoni.pronto()                               // «pronto»: ora la frase
        mostraRito("👏👏  Sì, Sir?")
        // 14 nov: niente più rito da solo dopo 4 secondi (una canzone lo faceva partire): i battiti aspettano la frase di Tony
        // per 8 secondi (finestraRito); se non arriva, non succede altro
        attesaBattiti?.cancel()
    }

    /// Una riga sullo schermo per qualche secondo: così si vede che JARVIS ha sentito (battiti o frase).
    private func mostraRito(_ testo: String) {
        stato = testo
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            if self?.stato == testo { self?.stato = nil }
        }
    }

    /// «Wake up, daddy's home».
    private func fraseDiTony() {
        guard !inBenvenuto else { return }
        // i battiti si sentono solo con il richiamo acceso: senza, basta la frase
        let maniAccese = Impostazioni.richiamo && (UserDefaults.standard.object(forKey: "battitoMani") as? Bool ?? true)
        if !maniAccese || Date().timeIntervalSince(ultimiBattiti) < Jarvis.finestraRito { benvenuto(); return }
        ultimaFraseTony = Date()                     // aspetto i battiti…
        Aptica.tocca(.light)
        Suoni.pronto()
        mostraRito("Daddy's home… 👏👏?")
        attesaBattiti?.cancel()
        attesaBattiti = Task { [weak self] in       // …ma se non arrivano, il rito parte lo stesso: la frase non va mai persa
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, let self, self.ultimaFraseTony != .distantPast else { return }
            self.benvenuto()
        }
    }

    /// Il rito è completo: i Clash, poi il saluto.
    private func benvenuto() {
        guard fase == .attesa, !inBenvenuto else { return }
        attesaBattiti?.cancel()
        ultimiBattiti = .distantPast
        ultimaFraseTony = .distantPast
        inBenvenuto = true
        aggiornaRichiamo()                           // mentre suona la musica non ascolta: le parole del pezzo non sono domande
        Aptica.tocca(.heavy)
        compitoBenvenuto = Task {
            _ = await Benvenuto.suona()
            guard !Task.isCancelled, inBenvenuto else { return }   // interrotto: ci ha già pensato fermaBenvenuto()
            inBenvenuto = false
            compitoBenvenuto = nil
            if fase == .attesa { leggi(Benvenuto.saluto()) }        // finito il saluto torna in attesa e il richiamo riparte da solo
            try? await Task.sleep(for: .seconds(1))
            if fase == .attesa { aggiornaRichiamo() } // modalità silenziosa: nessuna voce, il richiamo va riacceso a mano
        }
    }

    /// 14 nov · L'INIZIATIVA: JARVIS può dire una cosa da sé adesso, senza disturbare: app davanti, in attesa e zitto, nessuna voce
    /// intorno da 4 secondi, niente avvio né rito, niente sezioni col microfono o la fotocamera, microfono acceso, voce accesa, nessuna
    /// missione in corso. Non urgente: anche niente RISERVATO, seguito chiuso, la sua ultima risposta finita da almeno 5 secondi e il
    /// dito lontano dallo schermo da 6 (con una sezione davanti e con la musica sì: il signore, 14 nov).
    private func puoDireDaSolo(urgente: Bool) -> Bool {
        guard UIApplication.shared.applicationState == .active, fase == .attesa, !avvioInCorso, !inBenvenuto, inCoda.isEmpty, !ChiamataJarvis.attiva,
              !richiamo.sveglio, !micSpento, !micOccupato, !Impostazioni.muto, richiamoConsentito, occhi == nil,
              Date().timeIntervalSince(richiamo.ultimaVoce) > 4 else { return false }
        // 14 nov (il signore: «deve parlare anche quando l'app è aperta e non sto facendo niente… vabbè, ci sta durante la missione»):
        // mai durante la missione; per il resto anche con una sezione davanti e con la musica, se lui non parla e non tocca lo schermo
        guard !Piano.condiviso.inCorso else { return false }
        if urgente { return true }
        return !riservato && Date() >= richiamo.seguitoFinoA
            && Date().timeIntervalSince(fineUltimaRisposta ?? .distantPast) > 5
            && Date().timeIntervalSince(TocchiSchermo.ultimoTocco) > 6
    }

    /// Il rito si ferma subito (tocco sul reattore, una domanda, un avviso): musica spenta, niente saluto.
    private func fermaBenvenuto() {
        attesaBattiti?.cancel()
        guard inBenvenuto else { return }
        compitoBenvenuto?.cancel()
        compitoBenvenuto = nil
        Benvenuto.ferma()
        inBenvenuto = false
        aggiornaRichiamo()
    }

    /// La frase dopo «Jarvis» è finita: comando, domanda, oppure (solo «Jarvis») l'ascolto normale.
    private func fraseRichiamo(_ frase: String) {
        guard fase == .ascolto, !ascoltoCloud else { return }   // sul Mac la frase la sta già registrando l'ascolto in cloud
        fineFraseVoce = richiamo.ultimaVoce                     // idea B: l'ultima parola sentita
        chiusaDa = richiamo.chiusaDa                            // 13 nov (punto 3): pausa vera o tetto
        richiamo.chiusaDa = ""
        parziale = ""
        fase = .attesa
        let testo = frase.trimmingCharacters(in: .whitespacesAndNewlines)
        inizioUltimaFrase = richiamo.inizioFrase
        if testo.isEmpty {                              // ha detto solo «Jarvis» e poi nulla: torno in attesa
            scartaAnticipo()
            // 12.0 (10): ma subito dopo una frase su cui ha taciuto, «Jarvis?» vuol dire «era per te»: risponde a quella
            if let t = fraseTaciutaValida() { fraseLibera = false; recupera(t, frase: "", parere: "", certo: true) }
            return
        }
        // 12.0 (10): presa senza «Jarvis» solo perché sembrava un richiamo dopo il silenzio («allora…»), e non lo era: niente
        if richiamo.perRecupero, FineFrase.richiamoDopoSilenzio(testo) == nil { scartaAnticipo(); return }
        if foto == nil, eseguiComando(testo) { scartaAnticipo(); return }
        // 12 nov (errore 3): anche dopo «Jarvis…» il «come parla»; P5: la frase presa senza il nome (ascolto libero, seguito)
        let inizio = richiamo.inizioFrase
        chiudiFraseDetta(testo: testo, inizio: inizio, fine: inizio.map { $0.addingTimeInterval(richiamo.durataFrase) } ?? Date())
        fraseLibera = !richiamo.conNome
        Task { await instrada(testo) }
    }

    // MARK: Comandi vocali

    // MARK: Sottovoce («Jarvis, piano, …»)

    /// «Piano, …» / «sottovoce»: JARVIS risponde sottovoce (in chiesa, in riunione, con qualcuno che dorme…) per 10 minuti,
    /// e ogni «piano» li rinnova. «Voce normale» (o «parla normale», «alza la voce») torna come prima.
    /// Revisione del dialogo (24 ott, M1): quando una parola è l'ordine e quando no lo decide `Dialogo.volume`, uguale sull'orologio
    /// («qual è il piano per stasera?» e «ma è una voce normale?» sono domande, non ordini).
    private static var sottovoceFino = Date.distantPast
    /// 12 nov (P2): il signore sussurra: JARVIS risponde sottovoce finché lui sussurra (torna normale alla prima frase detta a voce piena)
    static var sussurroFino = Date.distantPast
    static var volumeVoce: Float { Date() < sottovoceFino || Date() < sussurroFino ? 0.05 : 1 }   // sottovoce: appena udibile, da vicino

    /// Toglie «piano» dalla frase (e accende il sottovoce) o riconosce «voce normale»; restituisce il resto della frase.
    private func sottovoce(_ frase: String) -> String {
        let (resto, cambio) = Dialogo.volume(frase)
        switch cambio {
        case .normale?:
            Jarvis.sottovoceFino = .distantPast
            stato = nil
            Aptica.tocca(.medium)
            return ""
        case .sottovoce?:
            Jarvis.sottovoceFino = Date().addingTimeInterval(600)
            Aptica.tocca(.soft)
            if resto.isEmpty { stato = "🤫 Sottovoce"; return "" }
            return resto
        case nil:
            return frase
        }
    }

    /// Se la frase è un comando («attiva la Sentinella», «apri il Wiretap», «fai un giro»), apre il reparto e risponde vero.
    @discardableResult
    func eseguiComando(_ fraseIntera: String) -> Bool {
        // niente detto (silenzio): non è un comando. Prima risultava «fatto» e, dopo un «aspetta» seguito dal silenzio,
        // l'attesa dell'aggiunta non si chiudeva mai (revisione del dialogo, M5)
        guard !fraseIntera.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        let fatto = eseguiComandoLocale(fraseIntera)
        // un comando eseguito (sezione, LiDAR, Interprete, tasto di una scheda, Browser, rito…) è un'azione nuova:
        // la domanda interrotta prima non si porta dietro
        if fatto, !fraseIntera.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { chiudiInterruzione() }
        return fatto
    }

    /// «Spegni il microfono» (anche per `comandoLocale`).
    private static func chiedeMicrofonoSpento(_ frase: String) -> Bool {
        let ordine = frase.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " ,.!?;:"))
        return ["spegni il microfono", "spegni microfono", "microfono spento", "chiudi il microfono"].contains(ordine)
    }

    /// Qualcosa aspetta il sì del signore: un messaggio o una chiamata preparati, un invio o un tasto lasciati in sospeso dal cervello, un
    /// passo del piano.
    private var aspettaUnSi: Bool {
        Insieme.condiviso.aspettaIlSi || Regia.condivisa.aspettaIlSi || ManiJarvis.aspettaIlSi || Piano.condiviso.passoInAttesa != nil
    }

    /// 1 gen 2027: la frase è il sì (o il no) a quello che aspetta, o a quello che JARVIS ha appena proposto («La solita playlist?»).
    private func siOppureNo(_ frase: String, aspettaSi: Bool) -> Bool {
        (aspettaSi && (Regia.eAssenso(frase) || Regia.eAnnulla(frase))) || (Regia.condivisa.propostaFresca && Regia.eAssenso(frase))
    }

    private func eseguiComandoLocale(_ fraseIntera: String) -> Bool {
        // 12.0 (12) · B3: cambiare idea mentre parla, vale l'ultima intenzione («apri il meteo, anzi la spesa» apre la spesa);
        // «…anzi lascia stare» non apre niente (la frase va avanti e la regia risponde «lasciamo stare»)
        let ripensata = FineFrase.ultimaIntenzione(fraseIntera)
        if ripensata.isEmpty { return false }
        if Pronunce.modalitaDelCervello(ripensata) { return false }   // 13.9 (29): le modalità del cervello vanno a lui
        let frase = sottovoce(ripensata)
        if frase.isEmpty { return true }                    // solo «sbatti» o «voce normale»: fatto
        // 16.0 (35) · MARK XVI: al telefono «grazie, Jarvis, a dopo» chiude («A dopo, Sir.»); ovunque «Jarvis, chiamami alle 8 per la
        // riunione», «chiamami tra un minuto», «annulla la chiamata delle 8»: le programma jarvis-app, gratis, senza cervello
        if ChiamataJarvis.attiva, ComandoChiamata.congedo(frase) { ChiamataJarvis.condivisa.saluta(); return true }
        // «annulla la chiamata» senza l'ora mentre JARVIS aspetta un sì (una telefonata da fare, un passo del piano) è per quello: va avanti
        let aspettaSi = aspettaUnSi
        // 26 dic: dopo «Cosa le scrivo, Sir?» «chiamami alle 8» è il messaggio
        if !Insieme.condiviso.aspettaIlTesto, let c = ChiamateAVoce.capisci(frase, consuma: true), !(aspettaSi && c == .annulla(ora: nil, minuti: nil)) {
            Aptica.tocca(.medium)
            Task { @MainActor [weak self] in
                let detta = await ChiamateAVoce.esegui(c) { await OfficinaApp.condivisa.chiamaApp($0, attesa: 15) }
                self?.annunciaConSeguito(detta)
            }
            return true
        }
        // 1 gen 2027: con qualcosa che aspetta il sì un «sì, mandala», un «va bene» o un «annulla» sono per quello, non per la sezione davanti:
        // con la Spesa aperta «sì, mandala» mandava la lista su WhatsApp, e il messaggio preparato restava lì
        if siOppureNo(frase, aspettaSi: aspettaSi) { return false }
        // 5 dic (il signore: «comandi che non creano conflitti»): con FOTO, il visore o gli Occhi davanti le loro frasi vengono prima
        // dei comandi generali: «indietro» è quello prima (non chiude), «chiudilo» e «chiudi la foto» chiudono il video o il visore (non
        // la sezione), «fammi vedere le foto» negli Occhi apre FOTO (non la galleria). Senza niente davanti eseguiFlusso è falso.
        if let a = Jarvis.azioneFlusso(Jarvis.togliRichiamo(frase).0), eseguiFlusso(a) { return true }
        // 5 dic: le tab a voce. 14.0 (30): la mappa approvata (ComandoTab), tutta qui, senza cervello. «Chiudi la tab» con tutte e due
        // aperte: «Sir, quale tab?», e la risposta («la bassa», «l'alta», «tutte e due») entro 12 secondi chiude quella
        let detta = Jarvis.togliRichiamo(frase).0
        let filo = Filo.condiviso
        if let fino = filo.chiedeQualeFino, let attesa = filo.inAttesaDiQuale {
            filo.chiedeQualeFino = nil
            filo.inAttesaDiQuale = nil
            if Date() < fino, let q = ComandoTab.rispostaQuale(detta) { _ = filo.comando(attesa.per(q)); return true }
        }
        if let c = ComandoTab.riconosci(detta) {
            // 14.0 (31): con tutte e due le tab aperte, ogni comando senza «quale» chiede (il signore, 19:33)
            if c.senzaQuale, filo.aperta, Pagine.condivisa.su {
                filo.chiedeQualeFino = Date().addingTimeInterval(12)
                filo.inAttesaDiQuale = c
                annunciaConSeguito("Sir, quale tab?")
                return true
            }
            if filo.comando(c) { return true }
        }
        // 14.0 (34): la frase di un tasto delle schede nella 3V (ASCOLTA, REC, TI PENSO…), solo con la sua scheda sullo schermo
        if MiniSezioni.condivise.aVoce(detta) { return true }
        if Benvenuto.eFraseDiTony(frase) { fraseDiTony(); return true }
        // 9 nov (logica approvata dal signore): «spegni il microfono» = SPENTO (come la pressione lunga sul reattore)
        if Jarvis.chiedeMicrofonoSpento(frase) {
            spegniMicrofono()
            annuncia("Microfono spento, Sir. Un tocco sul reattore e torno ad ascoltarla.")
            return true
        }
        // build 22: i comandi a frase esatta («protocollo notte», «radar pioggia»…): subito, senza cervello, prima delle storpiature
        if let d = ComandoDedicato.riconosci(frase) {
            // build 23: dentro LiDAR «mostrami la stanza in 3D» è il 3D di LiDAR (come «mostrami il 3D»), non SATELLITE
            // che chiude LiDAR e va a cercare un luogo chiamato «Stanza»
            if lidarAperto, case .satellite(.mostra(_)) = d {
                Aptica.tocca(.medium)
                azioneLidar = .tre
                return true
            }
            eseguiDedicato(d)
            return true
        }
        // 22 dic (debug): la frase che la sezione davanti ha scritta uguale è sua. Prima la prendevano i comandi generali: «raggi X» nello
        // Studio apriva gli Occhi, «su WhatsApp» nei Messaggi li riapriva, «apri la mail di Marco» nella Posta apriva l'app Mail di Apple,
        // «che tempo fa?» nel Meteo lo chiudeva e chiedeva al cervello, «indietro» con la musica in coda chiudeva la Musica
        if occhi == nil, !lidarAperto, Regia.condivisa.davantiHaSua(detta, musica: musicaSuona) { return false }
        // nel lavoro insieme (un post) «torna indietro» è la versione di prima: chiudeva la sezione davanti e la versione restava
        if Sessione.condivisa.aperta, [nil, "Social"].contains(Regia.condivisa.davantiNome),
           ["torna indietro", "indietro"].contains(Regia.paroleComando(detta).joined(separator: " ")) { return false }
        // MARK XVI: muoversi nell'interfaccia («apri i cerchi», «apri Perception», «solo il reattore»…): la stessa scala delle dita, senza cervello
        if let c = ComandoPalco.riconosci(detta), PalcoIcone.attuale?.comando(c) == true {
            Aptica.tocca(.medium)
            return true
        }
        // build 23: gli Occhi alla Stark («mostra le etichette», «scansione olografica», «cerca questo sul web»…), a frase esatta
        if !lidarAperto, let o = ComandoOcchi.riconosci(frase) { eseguiOcchi(o); return true }   // dentro LiDAR no: lì la fotocamera è sua
        // 16 dic: la frase lunga che finisce con l'ordine dei raggi X («… ok, apri visione raggi X»); con Studio davanti no: lì «raggi X»
        // può essere la vista del banco e decide il cervello
        if !lidarAperto, Regia.condivisa.davantiNome != "Studio", let o = ComandoOcchi.raggiXInFondo(frase) { eseguiOcchi(o); return true }
        // 15.0 (16): col Workshop davanti «apri» + il nome intero di un progetto è quel progetto (lo apre la regia, Workshop › apri),
        // anche se il nome contiene una sezione: «apri Rinomina foto» non apre la Foto. Gli altri «apri…» restano quelli di sempre
        if Regia.condivisa.davantiNome == "Workshop", OfficinaApp.condivisa.nomeDetto(frase) { return false }
        // le storpiature già imparate (Storpiature.swift): «backup daddy» è il rito, «apri il diavolo» è il diario…
        if let imparato = Storpiature.cerca(frase) {
            if imparato == "rito" { fraseDiTony(); return true }
            if let r = Reparto(rawValue: imparato) { apriReparto(r); return true }
        }
        if BrowserVoce.aperto, BrowserVoce.comando(Jarvis.togliRichiamo(frase).0) { return true }   // nel Browser: «scrivi …», «invia»
        if LidarAperta.aperta, LidarAperta.eRifai(frase) {                // in LiDAR: «rifai la scansione»
            Aptica.tocca(.medium)
            NotificationCenter.default.post(name: .jarvisRifaiLidar, object: nil)
            return true
        }
        let dentro: Reparto? = occhi != nil ? .occhi : (lidarAperto ? .lidar : sezioneAperta)
        // 12.0 (10): «apri la spesa e aggiungi il latte» va al cervello, che fa i due passi con la regia
        switch FineFrase.comandoComposto(frase) ? nil : ComandoVocale.riconosci(frase, dentro: dentro) {
        case .apri(let reparto)?:
            // 1 gen 2027: «apri la rubrica» da fuori apre il Telefono sulla rubrica (era la tastiera)
            if reparto == .telefono, let p = VistaTelefono.paginaDetta(frase) { VistaTelefono.richiesta = (p, Date()) }
            apriReparto(reparto)
            return true
        case .torna?:
            // 5 dic: con gli Occhi che registrano, «basta» ferma il video (se non registrano, tutto come prima)
            if occhi != nil, Jarvis.eSoloSilenzio(frase), let c = OcchiAperti.comando, c(.occhiStop) { return true }
            if Jarvis.eSoloSilenzio(frase) { return false }          // «basta», «stop»: restano un ordine di silenzio
            // 5 dic: col visore a tutto schermo davanti, «chiudi» chiude il visore (non la sezione sotto)
            if let v = VistaImmagini.aVoce, v(.ferma) { return true }
            // MARK XVI: le foto della chat o la mail della 3V aperte sopra a tutto: «chiudi» chiude loro
            if PalcoIcone.sottoUnFoglio {
                PalcoIcone.chiudiFogli()
                Aptica.tocca(.medium)
                return true
            }
            // 15.0 (16): con un progetto del Workshop aperto si torna al Workshop (come «‹ Workshop»); «torna alla home» chiude tutto
            // 15.0 (35): lo stesso con la pagina di un obiettivo aperta: si torna agli Obiettivi (come «‹ Obiettivi»)
            let tutto = ["home", "schermata", "inizio", "tutto"].contains { frase.lowercased().contains($0) }
            if !tutto, let t = AppAperta.torna ?? PaginaObiettivo.torna {
                t()
                Aptica.tocca(.medium)
                return true
            }
            // MARK XVI: niente davanti e i cerchi in scena: «chiudi», «indietro» scendono un gradino della scala («torna alla home» fino alle icone)
            if PalcoIcone.attuale?.unPassoIndietro(tutto: tutto) == true {
                Aptica.tocca(.medium)
                return true
            }
            chiudiInterruzione()
            Aptica.tocca(.medium)
            chiudiChiesto += 1
            return true
        case .lidar(let azione)?:
            Aptica.tocca(.medium)
            if case .modo(let chiave, let nome) = azione, !lidarAperto, let m = ModoLidar(rawValue: chiave) {   // LiDAR 23: «metro laser» da fuori apre LiDAR già sul modo
                LidarAperta.richiesta = (m, nome, true)
                // 4 nov (strada B): la frase del modo la dice LiDAR quando il modo parte (VistaLidar.avviaModo): appena aperto, o
                // già aperto dietro dopo «SALVARE LA SCANSIONE?» se c'è una scansione da salvare
                apriReparto(.lidar, annuncia: false)
                return true
            }
            azioneLidar = azione
            return true
        case .pagina(let sezione, let voce, let scheda)?:     // MARK X: STUDIO e SOCIAL, la pagina del mockup
            apriPagina(sezione, voce: voce, scheda: scheda)
            return true
        case .interprete(let codice)? where !lidarAperto:
            apriInterprete(codice)
            return true
        case .rapido(let azione)?:
            rapido(azione)
            return true
        case let c? where c.navigaSezioni:         // MARK XI: «sezioni aperte», «quella di prima», «chiudi il meteo»… (ContentView)
            chiudiInterruzione()
            ComandiSezioni.invia(c)
            return true
        case .domanda(let testo)?:                 // dentro una scheda, come il suo tasto «Chieda a JARVIS»: chiude e chiede
            chiudiChiesto += 1
            Task { try? await Task.sleep(for: .milliseconds(350)); await invia(testo) }
            return true
        case .scheda(let azione)?:
            Aptica.tocca(.medium)
            switch azione {
            case .occhiGiro:
                if let giro = OcchiAperti.giro, giro() { return true }
                return false                              // il giro non può partire: la frase resta allo scatto di sempre
            case .occhiGira, .occhiZoomAvanti, .occhiZoomIndietro, .occhiZoomNormale:
                // 15.0 (23): col giro anche il lato detto («guardami» = davanti, «fotocamera dietro» = dietro), solo per questo comando
                OcchiAperti.versoGiro = azione == .occhiGira ? OcchiAperti.verso(frase) : nil
                defer { OcchiAperti.versoGiro = nil }
                if let c = OcchiAperti.comando, c(azione) { return true }
                return true                               // fotocamera occupata un attimo: niente scatto per sbaglio
            case .occhiVideo, .occhiStop, .occhiFlashSi, .occhiFlashNo, .occhiVideoFlash:   // 4 dic · VIDEO: se non vale (niente da fermare…) la frase va avanti
                if let c = OcchiAperti.comando, c(azione) { return true }
                return false
            case .apriMail:
                if let u = URL(string: "message://") { UIApplication.shared.open(u) }
            default:
                NotificationCenter.default.post(name: .jarvisAzioneScheda, object: nil, userInfo: ["azione": azione])
            }
            return true
        default:
            return false
        }
    }

    /// Build 22: un comando a frase esatta apre la sua sezione, già sul pannello giusto.
    private func eseguiDedicato(_ d: ComandoDedicato) {
        switch d {
        case .protocollo(let p):
            Protocolli.condiviso.richiedi(p)     // la tendina PROTOCOLLI scende e lo avvia, come il tasto «Avvia» (ContentView)
        case .traccia: guidaTraccia = false; salvaTraccia = false; richiestaTraccia = true; apriReparto(.ricordi)   // Ricordi su TRACCIA, con la bussola
        case .guida: guidaTraccia = true; salvaTraccia = false; richiestaTraccia = true; apriReparto(.ricordi)      // TRACCIA con la Guida già accesa
        case .salvaLuogo: guidaTraccia = false; salvaTraccia = true; richiestaTraccia = true; apriReparto(.ricordi) // TRACCIA salva il posto dove si trova
        case .radar: apriReparto(.meteo)          // RADAR è in testa al Meteo
        case .priorita: apriReparto(.email)       // PRIORITÀ è in testa all'Email
        case .organismo: apriReparto(.vitals)
        case .ologramma:                          // build 23: il Trainer già sull'Ologramma (a mano si apre sul Busto)
            let giaAperto = allenatore            // il Trainer era già aperto: passa all'Ologramma e basta
            MotoreAllenatore.ologrammaRichiesto = true
            NotificationCenter.default.post(name: .jarvisOlogramma, object: nil)
            if giaAperto {
                // decisione 28: «modalità ologramma» detto dentro il Trainer risponde «Ologramma, Sir.» (non «Personal trainer pronto»)
                apriReparto(.allenatore, annuncia: false)
                flussoFinito = true               // una frase sola: finita quella, JARVIS torna in attesa (come gli annunci)
                accodaVoce("Ologramma, Sir.", forza: true)
            } else {
                apriReparto(.allenatore)
            }
        case .allenamento:                        // «allenati allo specchio»: il Trainer, come il mockup 23
            apriReparto(.allenatore)
        case .satellite(let a):                   // build 23: SATELLITE si apre e fa la sua cosa (guida, naviga, ricognizione, 3D)
            RichiestaSatellite.condivisa.azione = a
            apriReparto(.satellite)
        case .fermaGuida:                         // build 23: la GUIDA di SATELLITE si ferma, anche a Satellite chiuso
            Aptica.tocca(.medium)
            let c_era = MotoreGuida.condiviso.attiva
            MotoreGuida.condiviso.ferma()
            annuncia(c_era ? "Guida fermata, Sir." : "Non c'è nessuna guida in corso, Sir.")
        }
    }

    /// Build 23: un comando degli Occhi. Aperti (manuali) agisce lì e JARVIS dice la sua frase; chiusi, si aprono già così.
    /// `parla`: false quando il comando arriva dal cervello (strumento «raggi_x»), che ha già risposto: niente seconda frase.
    private func eseguiOcchi(_ c: ComandoOcchi, parla: Bool = true) {
        chiudiInterruzione()
        Aptica.tocca(.medium)
        if case .raggiX(let p) = c {                               // 15.0 (23) · X-RAY: la frase la sceglie chi li accende
            if occhi != nil, let f = OcchiAperti.raggiX, let frase = f(p) { if parla { annuncia(frase) }; return }
            if p == "OFF" { if parla { annuncia("I raggi X sono già spenti, Sir.") }; return }
            if !SupportoRaggiX.almenoUno { if parla { annuncia("Su questo dispositivo i raggi X non ci sono, Sir.") }; return }
            if !parla { guardaManuale(iniziale: c, aVoce: true); return }
        }
        if occhi != nil, let f = OcchiAperti.stark, f(c) {
            if let r = c.risposta { annuncia(r) }
            return
        }
        if case .aereo("AEREO_OFF", _) = c {                     // MARK X: a Occhi chiusi non c'è niente da spegnere
            annuncia("La ricerca degli aerei è già spenta, Sir.")
            return
        }
        if case .cielo(.spegni, _) = c {                         // 29 dic · CIELO: lo stesso
            annuncia("Il cielo è già chiuso, Sir.")
            return
        }
        if let r = c.risposta ?? c.annuncioApertura ?? Reparto.occhi.annuncio { annuncia(r) }
        guardaManuale(iniziale: c, aVoce: true)
    }

    /// «Traduci in inglese»: l'Interprete si apre già sulla lingua, senza passare dalla scelta.
    func apriInterprete(_ codice: String) {
        guard !lidarAperto, let l = Lingua.trova(codice) else { return }   // sopra LiDAR non si apre un'altra schermata
        Aptica.tocca(.medium)
        interrompi()
        interprete = l
    }

    @Published var riunioneSubito = false     // «registra la riunione»: il Wiretap parte già registrando

    /// I comandi rapidi: come toccare la sezione e poi il suo tasto principale.
    /// Un comando (sezione, «chiudi», comando rapido): è un'azione nuova, la domanda interrotta prima non si porta dietro.
    private func chiudiInterruzione() {
        rispostaInterrotta = nil
        quandoInterrotto = nil
        domandaInterrotta = nil
        aggiuntaInArrivo = false
        dopoAspetta = .no
    }

    private func rapido(_ a: ComandoVocale.AzioneRapida) {
        chiudiInterruzione()
        Aptica.tocca(.medium)
        switch a {
        case .diario: chiediDiario("Diario, Sir. Mi racconti com'è andata oggi: la ascolto.")            // come «A voce» nel Diario
        case .confidente: chiediDiario("Modalità confidente. Mi racconti pure, Sir: la ascolto.")        // come «A voce» nel Confidente
        case .cucina: guardaCucina()
        case .riunione: riunioneSubito = true; repartoRichiesto = .wiretap
        case .video(let flash): videoAVoce(flash: flash)
        case .occhiFlash: OcchiAperti.flashSubito = true; guardaManuale(aVoce: true)
        case .indiceFoto: annuncia(fraseIndice())
        }
    }

    /// 5 dic · RICERCA: «a che punto è l'indice?»: il modello, l'indice nuovo, il rullino letto (lo sa il telefono, niente cervello).
    private func fraseIndice() -> String {
        let c = AvanzamentoFoto.condiviso.clip
        let n = { (x: Int) -> String in FotoLocali.cifre(x) }
        switch c.fase {
        case .scarico: return "Sto scaricando il modello per la ricerca, Sir: \(Int(c.scaricatiMB)) MB su \(Int(IndiceClip.totaleMB))."
        case .compilo: return "Il modello è arrivato, Sir: lo sto preparando."
        case .indice:
            let p = c.totale > 0 ? c.fatte * 100 / c.totale : 0
            return "Indice a \(n(c.fatte)) su \(n(c.totale)), Sir: \(p) per cento."
        case .completo: return "Rullino letto tutto, Sir: \(n(c.totale - c.video)) foto e \(n(c.video)) video."
        case .senzaRete:
            Task { await IndiceClip.condiviso.avvia() }
            return "Il modello per la ricerca non è ancora arrivato, Sir: riprovo adesso a scaricarlo."
        case .fermo:
            Task { await IndiceClip.condiviso.avvia() }
            return "Parto adesso con l'indice del rullino, Sir."
        }
    }

    /// 4 dic · VIDEO a voce («registra un video» dalla schermata principale): si aprono gli Occhi manuali e la registrazione parte da
    /// sola appena la fotocamera è pronta; si ferma con un tocco su REC, con «stop» o a 30 secondi. 5 dic: detto col flash, col FLASH acceso.
    func videoAVoce(flash: Bool = false) {
        OcchiAperti.videoSubito = true
        OcchiAperti.flashSubito = flash
        guardaManuale(aVoce: true)
    }

    /// Una frase breve di JARVIS per un comando (le misure di LiDAR): detta quella, torna in attesa.
    func annuncia(_ frase: String) {
        flussoFinito = true
        accodaVoce(frase, forza: true)
    }

    /// 12.0 (16): una frase dell'app nel dialogo (Insieme, il congedo, la battuta di un comando): finita la frase, per qualche
    /// secondo il seguito vale senza «Jarvis» («sì», «leggimi quello di Bea»…), come dopo una risposta del cervello.
    func annunciaConSeguito(_ frase: String) {
        seguitoDopoAnnuncio = true
        annuncia(frase)
        // 22 dic (debug): in Silenzioso (solo testo) le frasi dell'app non si dicevano e non si vedevano da nessuna parte («La chiamo
        // domani alle 8:00, Sir.»): si leggono sotto il reattore, dove c'è lo stato, il tempo di leggerle
        guard Impostazioni.muto, !ChiamataJarvis.attiva, !tacePerPolso else { return }
        let scritta = TagVoce.togli(frase).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !scritta.isEmpty else { return }
        stato = scritta
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(max(4, Double(scritta.count) * 0.07)))
            if let self, self.stato == scritta { self.stato = nil }
        }
    }
    private var seguitoDopoAnnuncio = false

    /// MARK X: STUDIO e SOCIAL, la pagina del mockup («crea una piastra…», «apri Instagram»). `parla`: JARVIS dice la sua frase;
    /// no quando la frase arriva dal microfono del Wiretap (4 nov: la sua voce finirebbe nella registrazione).
    func apriPagina(_ sezione: String, voce: String?, scheda: String?, parla: Bool = true) {
        chiudiInterruzione()
        Aptica.tocca(.medium)
        var a = AperturaPagina(sezione: sezione, voce: voce, scheda: scheda)
        if sezione == "Studio", let v = voce, v.contains("plastico") || v.contains("nello studio") {   // la sala vera, non quella d'esempio
            let p = PaginaMarkX.plasticoDaArchivio(PaginaMarkX.tipoPlastico(v))
            if parla { annuncia(p.frase) }
            guard let json = p.json else { return }
            a = AperturaPagina(sezione: "Studio", lidar: json)
        } else if parla {
            annuncia(PaginaMarkX.annuncio(a))
        }
        // 4 nov · MARK XI: niente più «chiudi» prima (chiudeva la sezione davanti, Occhi compresi): Studio o Social salgono
        // e quella davanti va dietro da sola, viva, come nel mockup (ContentView, .jarvisApriPagina)
        PaginaMarkX.apri(a)
    }

    /// Apre un reparto o una scheda; `annuncia`: dice la sua frase (non serve quando l'ha già detto il cervello).
    private func apriReparto(_ reparto: Reparto, annuncia: Bool = true) {
        chiudiInterruzione()
        if reparto == .scanner && LidarAperta.aperta { return }      // dentro LiDAR «scansione» è la stanza, mai lo Scanner
        Aptica.tocca(.medium)
        if annuncia, let a = reparto.annuncio {
            flussoFinito = true                     // una frase sola: finita quella, JARVIS torna in attesa
            accodaVoce(a, forza: true)
        }
        repartoRichiesto = reparto
    }

    /// Il giro con gli occhi chiesto a voce: 5 secondi, 4 fotogrammi, poi JARVIS dice cosa ha visto.
    func giroAVoce() {
        Task {
            let dati = await apriOcchi(automatico: true, video: true)
            guard !dati.isEmpty else { return }
            preparaFoto(dati)
            await invia("Cosa vedi in questo giro?")
        }
    }

    // MARK: Occhi

    /// Apre la fotocamera e aspetta le foto: una, o i 4 fotogrammi del giro (vuoto se il signore chiude).
    /// `frontale` (15.0 (23), issue 47): si aprono già sulla fotocamera frontale («guardami», «fai un selfie»).
    func apriOcchi(automatico: Bool, video: Bool = false, cucina: Bool = false, zoom: CGFloat = 1, iniziale: ComandoOcchi? = nil, aVoce: Bool = false,
                   frontale: Bool = false) async -> [Data] {
        // LiDAR sta scansionando: la foto viene dalla sua fotocamera, senza aprire Occhi né fermare la scansione
        if let scatta = OcchiLidar.scatta { return scatta().map { [$0] } ?? [] }   // niente fotogramma: nessuna foto, ma la scansione resta
        if soccorsoAperto { return [] }               // il Tocco d'aiuto di Bea è aperto: non si copre mai
        // 4 nov · MARK XI: la sezione davanti non si chiude più prima («cosa vedi?» dal Meteo chiudeva il Meteo): gli Occhi salgono
        // e lei va dietro da sola, viva, come nel mockup. Quello che sta sopra a tutto (la pagina web, il menu SISTEMI) lo chiude
        // la schermata principale (ContentView, liberaSopra).
        occhiChiusi([])                        // se ne era rimasta aperta una, si chiude
        return await withCheckedContinuation { (c: CheckedContinuation<[Data], Never>) in
            attesaOcchi = c
            var o = Occhiata(automatico: automatico, video: video, cucina: cucina, zoom: zoom)
            o.aVoce = aVoce                    // 13.9 (22): aperti a voce, le foto si scelgono e partono insieme
            o.frontale = frontale              // 15.0 (23) (issue 47): già sul selfie
            switch iniziale {                  // build 23: aperti a voce, acceso solo quello che chiede
            case .etichette(true)?: o.eti = true
            case .ologramma(true)?: o.olo = true
            case .aggancia?: o.olo = true; o.aggancia = true
            case .studio?: o.manda = "studio"          // MARK X: a fuoco e parte da sola verso lo Studio
            case .social?: o.manda = "social"
            case .aereo(let p, let f)?: o.aereo = (p: p, frase: f)     // MARK X · AEREO: aperti, cercano e agganciano
            case .raggiX(let p)?: o.raggiX = p == "SELFIE" ? .selfie : .corpo   // 15.0 (23) · X-RAY: aperti coi raggi X già accesi (30: di base CORPO)
            case .cielo(let q, let f)?: o.cielo = (c: q, frase: f)              // 29 dic · CIELO: aperti col cielo, poi rispondono
            default: break
            }
            occhi = o
        }
    }

    /// 13.9 (22): le FOTO di Occhi non scartate e non ancora mandate partono adesso a JARVIS, in un solo messaggio (una come foto,
    /// più d'una come FOTO INSIEME, al massimo 6), con la frase detta o «Cosa vedi?». Il messaggio in chat porta la loro pila.
    /// 5 dic: `soli`: solo queste carte (lo scatto con la domanda, la carta appena salvata), non tutte quelle in attesa.
    private func mandaFotoOcchi(_ domanda: String?, nascosta: Bool = false, soli: Set<UUID>? = nil) {
        let m = FotoOcchi.condivise.prendiDaMandare(massimo: 8, soli: soli)
        let dati = m.dati
        guard !dati.isEmpty else { return }
        fotoOcchiDaLegare = m.ids
        prossimaNascosta = nascosta
        togliVideo()
        // 4 dic · VIDEO: un video da solo parte come un giro (fotogrammi di una scena) con la sua nota; con foto o altri video come
        // foto diverse, con la nota che dice quali immagini sono di un video
        notaVideoOcchi = m.nota
        etichettaOcchi = m.etichetta
        durataVideoOcchi = m.durata
        if m.soloVideo { foto = nil; fotoInsieme = []; fotoGiro = dati }
        else if dati.count > 1 { fotoGiro = []; foto = nil; fotoInsieme = dati } else { fotoGiro = []; fotoInsieme = []; foto = dati[0] }
        let d = domanda ?? (m.soloVideo ? "Cosa succede in questo video?" : m.nota != nil ? "Cosa vedi in queste foto e nel video?"
                            : dati.count > 1 ? "Cosa vedi in queste foto?" : "Cosa vedi?")
        Task { await invia(d) }
    }
    /// 4 dic · VIDEO: la nota, l'etichetta in chat («2 foto e 1 video») e la durata del video di Occhi che parte col prossimo invio.
    private var notaVideoOcchi: String?
    private var etichettaOcchi: String?
    private var durataVideoOcchi: String?

    /// 5 dic: le carte salvate (su, o «salvala») che JARVIS non ha ancora visto: una alla volta, quando ha finito di parlare,
    /// la guarda e dice cos'è; poi la carta va nell'Archivio con la sua prima frase come descrizione.
    private var codaArchivioOcchi: [UUID] = []
    private var codaArchivioInCorso = false

    private func guardaEArchivia(_ id: UUID) {
        codaArchivioOcchi.append(id)
        guard !codaArchivioInCorso else { return }
        codaArchivioInCorso = true
        Task { @MainActor [weak self] in
            while true {
                guard let self else { return }
                guard !self.codaArchivioOcchi.isEmpty else { self.codaArchivioInCorso = false; return }
                let prossima = self.codaArchivioOcchi.removeFirst()
                await self.aspettaCheTaccia()                      // finisce la frase della carta di prima: nessuna interruzione
                self.mandaFotoOcchi(nil, nascosta: self.occhi?.aVoce != true, soli: [prossima])
                try? await Task.sleep(for: .milliseconds(1500))    // il messaggio è partito: JARVIS pensa, poi parla
                await self.aspettaCheTaccia()
                try? await Task.sleep(for: .milliseconds(300))
                FotoOcchi.condivise.copiaInArchivio(prossima)
            }
        }
    }

    /// Finché JARVIS pensa o parla (al massimo 40 secondi).
    private func aspettaCheTaccia() async {
        for _ in 0..<80 {
            if fase == .attesa || fase == .ascolto { return }
            try? await Task.sleep(for: .milliseconds(500))
        }
    }

    /// 13.9 (22) (il signore, 07:01: «quelle salvate vanno sia in chat sia in archivio, sotto dettatura di Jarvis»): gli Occhi si sono
    /// chiusi: le FOTO non scartate e non ancora scelte vanno nell'Archivio. Si aspetta che JARVIS abbia risposto (al massimo 40
    /// secondi), così la descrizione è la sua prima frase.
    private func archiviaFotoOcchi() {
        guard !FotoOcchi.condivise.inAttesa.isEmpty else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1500))      // il messaggio con le foto è partito: JARVIS pensa, poi parla
            for _ in 0..<80 {
                guard let self else { return }
                if self.fase == .attesa || self.fase == .ascolto { break }
                try? await Task.sleep(for: .milliseconds(500))
            }
            try? await Task.sleep(for: .milliseconds(300))
            FotoOcchi.condivise.archiviaTutte()
        }
    }

    /// 13.9 (22): gli Occhi manuali (dall'icona o «apri gli occhi») restano aperti anche se JARVIS viene interrotto o gli si parla
    /// sopra: si chiudono solo con la X o con «chiudi». Gli altri (aperti dal cervello, che aspetta la foto; la Cucina) si chiudono.
    private func chiudiOcchiNonManuali() {
        if let o = occhi, !o.automatico, !o.cucina, !o.video { return }
        occhiChiusi([])
    }

    /// Le foto scelte dal signore partono col prossimo messaggio: una come foto, più d'una come giro.
    private func preparaFoto(_ dati: [Data]) {
        fotoInsieme = []                   // 27 nov: le foto degli occhi prendono il posto di quelle scelte insieme dalla libreria
        if dati.count > 1 { fotoGiro = dati } else { foto = dati.first }
    }

    /// La fotocamera si è chiusa: consegna le foto a chi le aspettava.
    /// La frase detta dentro Occhi, se c'è (e la consuma).
    func prendiDomandaOcchi() -> String? {
        defer { domandaOcchi = nil }
        guard let d = domandaOcchi, !d.isEmpty else { return nil }
        return d
    }

    func occhiChiusi(_ dati: [Data]) {
        if occhi != nil { occhi = nil }
        if let r = attesaRec { attesaRec = nil; r.resume(returning: nil) }   // 14.0 (18): chiusi prima della fine del video
        guard let c = attesaOcchi else { return }
        attesaOcchi = nil
        c.resume(returning: dati)
    }

    /// 14.0 (18), 6 dic (il signore: «guarda che film sto guardando, fai un video così capisci… il rec da 10 secondi con comando
    /// vocale»): il video vero chiesto dal cervello («guarda» con registra). Gli Occhi si aprono, registrano `secondi` con l'audio e si
    /// fermano da soli («stop» li ferma prima); il video diventa fotogrammi (dove la scena cambia) e parlato trascritto sul telefono
    /// (VideoBreve), poi il file si cancella. Nil se il signore chiude gli Occhi o il video non riesce.
    func registraVideo(secondi: Double, zoom: CGFloat) async -> VideoBreve.Letto? {
        if OcchiLidar.scatta != nil || soccorsoAperto { return nil }     // LiDAR o il Tocco d'aiuto di Bea davanti: niente Occhi
        occhiChiusi([])                                                  // se ne era rimasta aperta una, si chiude
        let url: URL? = await withCheckedContinuation { (c: CheckedContinuation<URL?, Never>) in
            attesaRec = c
            var o = Occhiata(automatico: true, zoom: zoom)
            o.rec = secondi
            occhi = o
        }
        guard let url else { return nil }
        let letto = await VideoBreve.leggi(url)
        try? FileManager.default.removeItem(at: url)
        return letto
    }

    private func finitoRec(_ url: URL?) {
        guard let c = attesaRec else { if let url { try? FileManager.default.removeItem(at: url) }; return }
        attesaRec = nil
        c.resume(returning: url)
    }

    /// Icona 👁️: mirino con il tasto, poi JARVIS guarda la foto (comodo per le copertine).
    /// `iniziale`: aperti a voce con un comando degli Occhi (build 23).
    func guardaManuale(iniziale: ComandoOcchi? = nil, aVoce: Bool = false, frontale: Bool = false) {
        Task {
            let dati = await apriOcchi(automatico: false, iniziale: iniziale, aVoce: aVoce, frontale: frontale)
            let detta = prendiDomandaOcchi()
            // 13.9 (22): gli Occhi si sono chiusi: le FOTO non scartate e non ancora mandate partono adesso, tutte insieme, e quelle non
            // scartate vanno nell'Archivio (con la frase di JARVIS, appena ha risposto)
            guard !dati.isEmpty else { return }                  // 5 dic: le carte non scelte restano in FOTO, JARVIS zitto
            preparaFoto(dati)
            await invia(detta ?? (dati.count > 1 ? "Cosa vedi in questo giro?" : "Cosa vedi?"))
        }
    }

    /// MARK XI: gli Occhi tornano davanti dalle sezioni aperte (erano dietro, in pausa): la stessa inquadratura (le stesse
    /// impostazioni) e JARVIS riaspetta la foto, come quando li si apre dall'icona.
    func riprendiOcchi(_ o: Occhiata) {
        occhiChiusi([])
        Task {
            let dati = await withCheckedContinuation { (c: CheckedContinuation<[Data], Never>) in
                attesaOcchi = c
                occhi = o
            }
            let detta = prendiDomandaOcchi()
            guard !dati.isEmpty else { return }                  // 5 dic: come guardaManuale (le carte restano in FOTO)
            preparaFoto(dati)
            if o.cucina {
                await invia(detta.map { "Cucina: \($0)" } ?? "Cosa cucino stasera con quello che vedi? Proponimi due o tre piatti e dimmi se manca qualcosa da mettere nella lista della spesa.")
            } else {
                await invia(detta ?? (dati.count > 1 ? "Cosa vedi in questo giro?" : "Cosa vedi?"))
            }
        }
    }

    /// «Ehi Siri, Jarvis guarda»: scatta da sola e chiede cosa c'è davanti.
    func guardaAutomatico() {
        Task {
            let dati = await apriOcchi(automatico: true)
            guard !dati.isEmpty else { return }
            preparaFoto(dati)
            await invia("Cosa sto guardando?")
        }
    }

    /// Icona Cucina: inquadra frigo o dispensa (scatto manuale), JARVIS propone cosa cucinare e cosa manca.
    func guardaCucina() {
        Task {
            let dati = await apriOcchi(automatico: false, cucina: true)
            let detta = prendiDomandaOcchi()
            guard !dati.isEmpty else { return }
            preparaFoto(dati)
            if let detta { await invia("Cucina: \(detta)"); return }      // la domanda detta a voce mentre inquadrava
            switch UserDefaults.standard.integer(forKey: "cucinaModo") {
            case 1: await invia("Cucina: che piatto è questo? Dimmi come si chiama, da dove viene e la ricetta in breve, con le dosi per due.")
            case 2: await invia("Cucina: stima i valori di questo piatto o prodotto: calorie, proteine, carboidrati e grassi per porzione, dicendo che è una stima a occhio.")
            default: await invia("Cosa cucino stasera con quello che vedi? Proponimi due o tre piatti e dimmi se manca qualcosa da mettere nella lista della spesa.")
            }
        }
    }

    /// INTELLIGENCE · Wiretap: la trascrizione va al cervello (anche lunga) e JARVIS ne fa il verbale.
    func verbaleWiretap(_ trascrizione: String, minuti: Int) {
        let t = trascrizione.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        allegato = t
        Task { await invia("Wiretap: il verbale della registrazione (\(minuti) min).") }
    }

    /// INTELLIGENCE · Profiler: la foto di una persona (o i fotogrammi di un giro) e, se il signore lo dice, chi è.
    func profila(_ dati: [Data], nome: String) {
        guard !dati.isEmpty else { return }
        preparaFoto(dati)
        let n = nome.trimmingCharacters(in: .whitespacesAndNewlines)
        Task { await invia(n.isEmpty ? "Modalità Profiler: fammi la scheda di questa persona." : "Modalità Profiler: questo è \(n). Fammi la scheda.") }
    }

    /// La domanda del diario della sera: JARVIS la dice e subito dopo ascolta la risposta.
    private var ascoltaDopo = false
    func chiediDiario(_ domanda: String) {
        ascoltaDopo = true
        leggi(domanda)
    }

    /// 15.0 (16) · issue 42 (il signore, 13 dic: «clicco sulla notifica, si apre l'applicazione, lui a voce mi ripete la notifica e
    /// interagiamo»): la notifica toccata si scrive in chat e si dice, poi il microfono si apre da solo, come la domanda del diario.
    /// La risposta va al cervello, che la notifica la vede come sua battuta di prima.
    func leggiEAscolta(_ testo: String) {
        ascoltaDopo = true
        leggi(testo)
    }

    // MARK: 16.0 (35) · MARK XVI: la telefonata di JARVIS (ChiamataJarvis.swift)

    /// Ha risposto: JARVIS tace, smette di ascoltare e spegne il «Jarvis» in attesa e l'orecchio. L'audio è della chiamata.
    func preparaChiamata() {
        tacePerPolso = false                          // al telefono JARVIS parla (anche se l'ultimo sì era arrivato dal polso)
        Congedo.condiviso.chiuso()                    // niente «Will that be all, Sir?» in arrivo (al telefono il congedo è «A dopo, Sir.»)
        LettoreMusica.condiviso.fermaPerJarvis()      // la musica di JARVIS si ferma per la telefonata e riparte dopo (riprendiSeDimenticata)
        interrompi()
        if fase == .ascolto { fermaAscolto(invia: false) }
        avvioRichiamo?.cancel()
        richiamo.ferma()
        orecchio.ferma()
        orecchio.testoDetto = ""
        chiusuraFuori?.cancel()
        dialogoFuori = false
    }

    /// Una frase al telefono (il messaggio, «A dopo, Sir.»): in chat e a voce, subito (con JARVIS aperto da iOS per la chiamata non
    /// c'è la sequenza d'avvio da aspettare). Finita la frase ascolta la telefonata (ChiamataJarvis.faseCambiata).
    func parlaInChiamata(_ testo: String) {
        if fase == .ascolto { fermaAscolto(invia: false) }
        leggiAdesso(testo)
    }

    /// Al telefono, dopo una frase: l'ascolto di sempre, con il tempo che resta prima del congedo per cominciare a parlare.
    func ascoltaInChiamata(silenzio: Double) {
        guard fase == .attesa, ChiamataJarvis.attiva else { return }
        Task { await avviaAscolto(silenzio: max(3, silenzio)) }
    }

    /// Muto dal tasto di iOS: l'ascolto in corso si butta.
    func fermaAscoltoChiamata() {
        if fase == .ascolto { fermaAscolto(invia: false) }
    }

    /// La telefonata è finita: JARVIS tace e torna quello di sempre; il «Jarvis» in attesa riparte quando CallKit ha lasciato l'audio.
    func fineChiamata() {
        interrompi()
        if fase == .ascolto { fermaAscolto(invia: false) }
        Congedo.condiviso.chiuso()                    // un congedo armato durante la telefonata non parte dopo (a voce, dall'altoparlante)
        orecchio.ferma()
        richiamo.seguitoFinoA = .distantPast
        let davanti = UIApplication.shared.applicationState == .active
        if !davanti {
            // dietro (risposta dalla schermata bloccata): il microfono resta spento, come a fine dialogo fuori dall'app (la schermata,
            // avvisata da `dialogoFuori`, toglie il permesso al «Jarvis» in attesa); tornando in JARVIS riparte come sempre
            rientroInChiamata = false
            chiusuraFuori?.cancel()
            dialogoFuori = false
            richiamo.ferma()
            IsolaJarvis.fineVoce()
        }
        // quando CallKit ha lasciato l'audio (al massimo 2 s): le sezioni chieste al telefono; davanti il «Jarvis» in attesa riparte e,
        // se era rientrato nell'app durante la telefonata, adesso il rientro di sempre (iniziativa, microfono chiuso fuori, isola)
        let lavori = lavoriDopoChiamata
        lavoriDopoChiamata.removeAll()
        Task { @MainActor [weak self] in
            var giri = 0
            while ChiamataJarvis.audioAcceso, giri < 40 { try? await Task.sleep(for: .milliseconds(50)); giri += 1 }
            try? await Task.sleep(for: .milliseconds(150))
            guard let self, !ChiamataJarvis.attiva else { return }
            for lavoro in lavori { lavoro() }
            guard davanti, UIApplication.shared.applicationState == .active else { return }
            if self.rientroInChiamata {
                // il rientro di `tornaDavanti`, senza la ripresa del discorso né le abitudini: ha appena salutato al telefono
                self.rientroInChiamata = false
                self.tacePerPolso = false
                AperturaFuori.riprendi()                    // WhatsApp, Mappe, il messaggio chiesto al telefono
                SiPolso.condiviso.controlla()
                IsolaJarvis.fineVoce()
                if self.micChiusoFuori { self.micChiusoFuori = false }
                Iniziativa.condivisa.avvia()
            }
            self.aggiornaRichiamo()
        }
    }

    /// Una notifica di JARVIS (briefing, avviso) da mettere in chat e dire ad alta voce, senza passare dal cervello.
    func leggi(_ testo: String) {
        // 13 nov (prova dei tre punti): una notifica toccata ad app chiusa arriva mentre suona la sequenza d'avvio. Come la risposta del
        // briefing, la lettura parte a sequenza finita (al massimo 8 s): prima andava sopra la musica e, col «Jarvis» spento, la fine
        // dell'avvio le spegneva l'audio a metà frase. Vale per gli avvisi, la domanda del diario della sera e il Tocco d'aiuto di Bea
        // (la sua schermata d'allarme si apre subito: aspetta solo la voce)
        guard avvioInCorso, !ChiamataJarvis.attiva else { leggiAdesso(testo); return }   // 16.0 (35): al telefono subito
        Suoni.sfumaAvvio()                  // 12.0 (14): la voce dell'avvio (JARVIS II) sfuma a icone finite, poi la lettura
        Task { @MainActor [weak self] in
            // 13 nov: la richiesta vale dal primo istante (`Suoni.apriAvvio`): l'avvio finisce a icone e chat finite (~4,5 s).
            // Il tetto è oltre la voce intera (16,6 s): la lettura non parte mai sopra la voce dell'avvio
            let inizio = Date()
            while self?.avvioInCorso == true, Date().timeIntervalSince(inizio) < 20 { try? await Task.sleep(for: .milliseconds(50)) }
            self?.leggiAdesso(testo)
        }
    }

    private func leggiAdesso(_ testo: String) {
        let t = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        let mostrato = TagVoce.togli(t).trimmingCharacters(in: .whitespacesAndNewlines)   // i toni della voce non si vedono
        // 14.0 (36) (la foto delle 04:35: «Diario, Sir. Mi racconti…» due volte in chat): la stessa lettura chiesta due volte di fila
        // (tasto e voce insieme) si dice e si scrive una volta sola; la prima continua
        if let u = messaggi.last, u.ruolo == "assistant", u.testo == mostrato, Date().timeIntervalSince(u.data) < 8 { return }
        idTurno = nil                            // una lettura (notifiche, briefing) non è la risposta a una domanda
        interrompi()
        if !mostrato.isEmpty { messaggi.append(Messaggio(ruolo: "assistant", testo: mostrato)) }
        salva()
        flussoFinito = true
        accodaVoce(t, forza: true)
    }

    /// 13.9 (3): si apre il Wiretap: JARVIS lascia subito il microfono (l'ascolto in corso si butta, senza mandare niente),
    /// il «Jarvis» in attesa e l'orecchio si spengono. La voce, se stava parlando, finisce la frase sull'audio del Wiretap.
    func cediMicrofonoAlWiretap() {
        if fase == .ascolto { fermaAscolto(invia: false) }   // torna in attesa da sé
        orecchio.ferma()
        aggiornaRichiamo()
    }

    func interrompi() {
        idTurno = nil                       // la risposta è fermata: un annuncio o un errore detti dopo non sono più «la risposta»
        fermaDopoFrase = false
        fraseInVoce = nil
        assensoInDomanda = nil
        fermaBenvenuto()
        liberoMacFinoA = .distantPast
        compitoRete?.cancel()
        compitoRete = nil
        compitoPonte?.cancel()
        compitoPonte = nil
        chiudiOcchiNonManuali()            // interrotto mentre guardava: la fotocamera si chiude (13.9 (22): non gli Occhi manuali)
        orecchio.ferma()
        orecchio.testoDetto = ""
        sintesi.stopSpeaking(at: .immediate)
        cloud.ferma()
        bufferVoce = ""
        inCoda.removeAll()                  // i didCancel in arrivo per queste frasi verranno ignorati
        frasiRisposta.removeAll()
        flussoFinito = true
        stato = nil
        strumenti.annullaInSospeso()        // interrotto: niente chiamate/app aperte più tardi a sorpresa
        lavoriDopoVoce.removeAll()          // 12.0 (10): né sezioni della regia aperte dopo
        if fase != .ascolto { fase = .attesa }
    }

    /// `ripetuta`: la stessa frase rimandata da JARVIS (P6, la domanda sul punto): non è una frase nuova, il suo ritmo non cambia.
    func invia(_ testoGrezzo: String, unisciA: UUID? = nil, comeAggiunta: Bool = false, comeSeguito: Bool = false, interrottoSu: String? = nil,
               nascosto: String? = nil, ripetuta: Bool = false) async {
        rispostaInterrotta = nil                      // una domanda è partita (anche scritta): l'interruzione di prima è chiusa
        quandoInterrotto = nil
        domandaInterrotta = nil
        aggiuntaInArrivo = false
        dopoAspetta = .no
        ultimaFraseAVoce = fraseAVoce                 // vuota se la domanda è scritta: si imparano solo le frasi dette a voce
        fraseAVoce = ""
        // 5 dic: la frase va agli strumenti (le foto nella tab solo se la chiede: «…aprimela nella tab»); da qui «aprila» e «la
        // seconda» senza «foto» non sono più per le foto della tab (potrebbero voler dire altro)
        strumenti.fraseInCorso = testoGrezzo
        Filo.condiviso.nuovaRichiesta()
        // idea A e B (25 ott): la frase detta a voce lo dice al cervello (sforzo di Opus, un solo JARVIS risponde)
        let fineVoce: Date? = ultimaFraseAVoce.isEmpty ? nil : (fineFraseVoce ?? Date())
        fineFraseVoce = nil
        // 12 nov (A1): la stessa frase su cui il cervello aveva detto «aspetto», e il signore non ha aggiunto altro
        let dopoAspetto = aspettoSu != nil && aspettoSu == Jarvis.normaAnticipo(testoGrezzo)
        aspettoSu = nil
        let comeParla = fineVoce == nil ? nil : voceCome      // A3: solo per le frasi dette a voce
        voceCome = nil
        // 12 nov (P5): presa senza «Jarvis» dall'ascolto libero. 12.0 (10): un'aggiunta (il seguito della frase appena detta, che
        // si unisce a lei) non lo è mai: la frase di prima era per JARVIS, e il cervello non deve poter tacere su un pezzo di frase
        let libera = fraseLibera && fineVoce != nil && unisciA == nil && !comeAggiunta
        fraseLibera = false
        ponteDelCervello = nil
        // 12.0 (10): recupero dopo un silenzio sbagliato (lo dice al cervello); una domanda nuova chiude la frase taciuta
        let recupero = recuperoProssimo
        recuperoProssimo = nil
        if recupero == nil { fraseTaciuta = nil; baseRecupero = nil; richiamo.recuperoFinoA = .distantPast }
        let inizioFrase: Date? = fineVoce == nil ? nil : inizioUltimaFrase
        // 11 nov: il ritmo del signore. Ha ripreso a parlare subito dopo che la frase era stata chiusa (aggiunta): era stato tagliato,
        // la prossima volta JARVIS aspetta un po' di più; una frase detta e chiusa bene riporta piano ai tempi normali
        if fineVoce != nil, !ripetuta { if unisciA != nil || comeAggiunta { RitmoSignore.condiviso.ripresa() } else { RitmoSignore.condiviso.fraseChiusaBene() } }
        var testo = testoGrezzo.trimmingCharacters(in: .whitespacesAndNewlines)
        // 14.0 (3), 4 dic (il signore: «gli ho mandato la foto e non la vede: il parlare con Studio va rivisto»): la foto caricata nel
        // banco di Studio resta nella pagina, e il cervello non vedeva niente. Con Studio, Social o Browser davanti, se la frase parla di
        // quello che c'è sullo schermo, al cervello va quello che vede lui: la schermata (solo in quei turni)
        let vuoleSchermo: Bool = foto == nil && fotoGiro.isEmpty && fotoInsieme.isEmpty && videoPronto == nil && filePronto == nil && schermataServe(testo)
        let schermata: Data? = vuoleSchermo ? SchermoVisto.istantanea() : nil
        let sezioneSchermata: String = Regia.condivisa.pila?.voceDavanti?.sezione.nome ?? "Studio"
        let foto0 = foto                          // la foto vera del signore (nil se c'è solo la schermata)
        let fotoDaMandare = foto ?? schermata
        let videoDaMandare = videoPronto          // 4 dic · VIDEO: i suoi fotogrammi partono come quelli di un giro, con la nota
        let notaVideo = videoDaMandare?.nota ?? notaVideoOcchi
        let etichettaFoto = videoDaMandare == nil ? etichettaOcchi : nil
        let durataVideo = videoDaMandare?.durata ?? durataVideoOcchi
        notaVideoOcchi = nil; etichettaOcchi = nil; durataVideoOcchi = nil
        let giroDaMandare = videoDaMandare?.fotogrammi ?? fotoGiro
        let insiemeDaMandare = videoDaMandare == nil ? fotoInsieme : []       // 27 nov · FOTO INSIEME
        let fileDaMandare = filePronto            // 6 dic · FILE: la chat, il PDF o il testo pronti sopra il campo
        // 14.0 (18): le foto più recenti della chat (nel testo «<foto N>») vanno al cervello con la domanda, se non ci sono altre foto
        let fotoDelFile: [Data] = fotoDaMandare == nil && giroDaMandare.isEmpty && insiemeDaMandare.isEmpty
            ? (fileDaMandare.map { ArchivioAllegati.foto($0.id) } ?? []) : []
        let legaFoto = fotoOcchiDaLegare          // 13.9 (22): la FOTO di Occhi che va sotto questa domanda in chat
        fotoOcchiDaLegare = nil
        let nascosta = prossimaNascosta           // 13.9 (22): dagli Occhi aperti dall'icona: domanda e risposta non vanno in chat
        prossimaNascosta = false
        if testo.isEmpty && fotoDaMandare == nil && giroDaMandare.isEmpty && insiemeDaMandare.isEmpty && fileDaMandare == nil { fase = .attesa; return }
        if testo.isEmpty { testo = fileDaMandare?.domanda ?? (durataVideo != nil ? "Cosa succede in questo video?" : "Che cos'è?") }
        if fileDaMandare != nil { filePronto = nil }      // parte con questa domanda: il suo testo resta nell'archivio
        if videoDaMandare != nil { togliVideo() }
        foto = nil
        fotoGiro = []
        fotoInsieme = []
        let allegatoDaMandare = allegato
        allegato = nil
        interrompi()
        avviso = nil

        if let unisciA, let i = messaggi.lastIndex(where: { $0.id == unisciA }) {
            // «…e anche X»: la domanda di prima si allunga, la risposta interrotta viene tolta
            messaggi[i].testo += " … " + testo
            if messaggi[i].allegatoFile == nil, let fileDaMandare { messaggi[i].allegatoFile = fileDaMandare }
            messaggi.removeSubrange((i + 1)...)
        } else {
            var m = Messaggio(ruolo: "user", testo: testo, conFoto: foto0 != nil || !giroDaMandare.isEmpty || !insiemeDaMandare.isEmpty)
            if !insiemeDaMandare.isEmpty { m.nFoto = insiemeDaMandare.count }
            if let durataVideo, etichettaFoto == nil { m.video = durataVideo }
            if let etichettaFoto { m.fotoVideo = etichettaFoto; m.nFoto = nil }
            if let legaFoto, fotoDaMandare != nil || !giroDaMandare.isEmpty || !insiemeDaMandare.isEmpty { m.fotoOcchi = legaFoto }
            // 13.9 (28): le foto della libreria (non di Occhi) restano sul telefono, legate al messaggio, per rivederle in chat
            else if legaFoto == nil, !nascosta, schermata == nil {
                let dallaLibreria = !insiemeDaMandare.isEmpty ? insiemeDaMandare : videoDaMandare?.copertina.map { [$0] } ?? fotoDaMandare.map { [$0] } ?? []
                if !dallaLibreria.isEmpty {
                    let ids = FotoOcchi.condivise.aggiungiChat(dallaLibreria)
                    if !ids.isEmpty { m.fotoChat = ids }
                }
            }
            if nascosta { m.tolto = true }
            // foto nuova: diventa quella di cui si parla, legata a questo messaggio
            if let f = fotoDaMandare { fotoRecenti = [f]; idFotoRecente = m.id; quandoFotoRecenti = Date() }
            else if !giroDaMandare.isEmpty { fotoRecenti = notaVideo != nil ? VideoBreve.perStoria(giroDaMandare) : giroDaMandare; idFotoRecente = m.id; quandoFotoRecenti = Date() }
            else if !insiemeDaMandare.isEmpty { fotoRecenti = notaVideo != nil ? Array(insiemeDaMandare.prefix(6)) : insiemeDaMandare; idFotoRecente = m.id; quandoFotoRecenti = Date() }
            if comeAggiunta { m.aggiunta = true } else if let q = interrottoSu { m.interruzione = q } else if comeSeguito { m.seguito = true }
            if let n = nascosto?.trimmingCharacters(in: .whitespacesAndNewlines), !n.isEmpty { m.nascosto = n }
            if let fileDaMandare { m.allegatoFile = fileDaMandare }
            // 11 nov · risposta anticipata: la frase è proprio quella su cui JARVIS stava già preparando la risposta? Allora si
            // adotta quella (è già pronta o quasi) invece di farne un'altra
            if let a = anticipo, !a.adottato, fotoDaMandare == nil, giroDaMandare.isEmpty, insiemeDaMandare.isEmpty, allegatoDaMandare == nil, fileDaMandare == nil, a.vale(per: m, dopo: messaggi.last?.id) {
                adotta(a, fineVoce: fineVoce, libera: libera)
                return
            }
            messaggi.append(m)
        }
        scartaAnticipo()
        let recenti = finestraCervello()
        let storia: [[String: Any]] = recenti.map(Jarvis.perCervello)
        // la foto vista prima torna al suo posto nella storia (non per la domanda che la porta già con sé)
        var fotoStoria: (Int, [Data])?
        // 13.9 (22): «cosa vedi?» chiede una foto nuova: la foto di prima non torna (se no il cervello risponde su quella)
        if fotoDaMandare == nil, giroDaMandare.isEmpty, insiemeDaMandare.isEmpty, !Jarvis.chiedeVista(testo), let idF = idFotoRecente, !fotoRecenti.isEmpty,
           Date().timeIntervalSince(quandoFotoRecenti) < 600,
           let k = recenti.firstIndex(where: { $0.id == idF }), k < recenti.count - 1 {
            fotoStoria = (k, fotoLeggerePerStoria())
            quandoFotoRecenti = Date()          // finché se ne parla, la tiene davanti
        }
        var risposta = Messaggio(ruolo: "assistant", testo: "")
        if nascosta { risposta.tolto = true }     // 13.9 (22): la dice negli Occhi, in chat non si vede (il cervello la ricorda)
        messaggi.append(risposta)
        idTurno = risposta.id
        salva()
        iniziaMisura(id: risposta.id, fineVoce: fineVoce, anticipo: "nessuno")
        // 13 nov (prova del briefing): anche il briefing chiesto senza voce (notifica delle 9, «Briefing a voce») ha i suoi tempi
        if fineVoce == nil, testo.lowercased().contains("il briefing per favore") { misuraBriefing(id: risposta.id) }

        ultimoInvio = Date()
        rispostaIniziata = false
        frasiVoce = []
        dettoRisposta = (risposta.id, "")
        richiamo.liberoFinoA = Date().addingTimeInterval(Dialogo.finestraAggiunta)   // nei primi 2 secondi può continuare a parlare senza dire «Jarvis»
        richiamo.seguitoFinoA = .distantPast
        fase = .elaboro
        flussoFinito = false
        let fotoDaRimettere = fotoStoria
        schermataTurno = schermata == nil ? nil : (id: risposta.id, sezione: sezioneSchermata)
        let immaginiTurno: [Data] = !insiemeDaMandare.isEmpty ? insiemeDaMandare : !giroDaMandare.isEmpty ? giroDaMandare : fotoDelFile
        compitoRete = Task { await self.turno(storia: storia, foto: fotoDaMandare, giro: immaginiTurno, insieme: !insiemeDaMandare.isEmpty,
                                              fotoChat: !fotoDelFile.isEmpty, video: notaVideo, allegato: allegatoDaMandare,
                                              fotoStoria: fotoDaRimettere, id: risposta.id, fineVoce: fineVoce,
                                              dopoAspetto: dopoAspetto, comeParla: comeParla, libera: libera,
                                              recupero: recupero, inizioFrase: inizioFrase) }
        // interrotto e subito un'aggiunta: una persona risponde e basta, non riempie di nuovo il vuoto; P5: una frase presa senza
        // «Jarvis» forse non era per lui: niente frase d'attesa prima di saperlo; P6: la domanda sul punto si fa e basta;
        // 12.0 (10): nemmeno nel recupero (la risposta comincia lei, con le scuse)
        let appenaRiempito = Date().timeIntervalSince(ultimoPonte) < 20
        if unisciA == nil && !comeAggiunta && !appenaRiempito && !libera && !dopoAspetto && recupero == nil { armaPonte(id: risposta.id, testo: testo) }
        else { compitoPonte?.cancel(); inizioTurno = Date() }
    }

    /// Se il cervello non ha ancora detto nulla, JARVIS riempie l'attesa con una frase breve.
    /// Decisione del signore (24 ott, H3): il riempitivo parte solo dopo i 2 secondi in cui JARVIS ascolta ancora un'aggiunta.
    /// Prima partiva dopo 0,4–1 s: la voce spegneva quell'ascolto e la seconda frase detta subito («…e anche domani») si perdeva.
    private func armaPonte(id: UUID, testo: String) {
        compitoPonte?.cancel()
        inizioTurno = Date()
        guard !Impostazioni.muto || ChiamataJarvis.attiva, !tacePerPolso, testo.count > 6 else { return }      // «pausa», «avanti»: rispondono già in un lampo (16.0 (35): al telefono parla anche in Silenzioso)
        let finestra = max(0, richiamo.liberoFinoA.timeIntervalSinceNow)
        compitoPonte = Task { @MainActor [weak self] in
            // niente «mh» o mezze parole (suonano come un balbettio): solo frasi intere, e solo se serve davvero
            try? await Task.sleep(for: .milliseconds(Int(finestra * 1000) + 100))
            // 13 nov: l'app si è appena aperta (notifica delle 9) e la sequenza d'avvio riempie già l'attesa: la frase ponte ci finirebbe
            // sopra. A sequenza finita la risposta, se è arrivata, parte subito; la frase d'attesa solo se dopo un secondo non c'è ancora
            var dopoAvvio = false
            if self?.avvioInCorso == true { Suoni.sfumaAvvio() }   // 12.0 (14): la voce dell'avvio sfuma, la risposta non aspetta 16 s
            // 16.0 (35): al telefono non si aspetta l'avvio (con JARVIS aperto da iOS per la chiamata l'avvio non c'è: resterebbe 20 s)
            while !Task.isCancelled, self?.avvioInCorso == true, !ChiamataJarvis.attiva { dopoAvvio = true; try? await Task.sleep(for: .milliseconds(100)) }
            if dopoAvvio { try? await Task.sleep(for: .seconds(1)) }
            // il signore sta parlando proprio adesso (l'ascolto lo sente, anche se non è per me): non gli parlo sopra
            var giri = 0
            while giri < 10, !Task.isCancelled, Date().timeIntervalSince(self?.richiamo.ultimaVoce ?? .distantPast) < 0.6 {
                try? await Task.sleep(for: .milliseconds(300))
                giri += 1
            }
            guard let self, !Task.isCancelled, self.attesaVuota(id) else { return }
            self.ultimoPonte = Date()
            if self.misuraTurno == id, let da = self.misuraDa { self.misura["ms_ponte"] = Int(Date().timeIntervalSince(da) * 1000) }   // 13 nov
            // 12 nov (B4): la frase del cervello che riprende la richiesta, se è arrivata; se no, una di riserva
            let frase = self.ponteDelCervello ?? Jarvis.ponteCasuale()
            self.ponteDelCervello = nil
            self.dici(frase)
        }
    }

    /// Il cervello non ha ancora detto nulla e JARVIS sta zitto: c'è un vuoto da riempire.
    private func attesaVuota(_ id: UUID) -> Bool {
        fase == .elaboro && inCoda.isEmpty && bufferVoce.isEmpty && (messaggi.first(where: { $0.id == id })?.testo.isEmpty ?? false)
    }

    /// Una chiamata leggera al cervello all'avvio: Supabase si sveglia ora e la prima domanda non paga l'avvio a freddo.
    static func riscalda() async {
        guard let url = URL(string: Impostazioni.indirizzo) else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 10
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(Portachiavi.leggi(), forHTTPHeaderField: "x-jarvis-token")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["sveglia": true])
        // il cervello dice anche qual è la voce predefinita: se cambia, le frasi in cache si rifanno con la voce nuova
        if let (d, _) = try? await URLSession.shared.data(for: req),
           let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] {
            if let voce = o["voce"] as? String, !voce.isEmpty { UserDefaults.standard.set(voce, forKey: "vocePredefinitaCloud") }
            if let parole = o["parole"] as? [String] { UserDefaults.standard.set(parole, forKey: "paroleRiconoscimento") }   // 12 nov (A4)
            // idea D (25 ott): il cervello sa ricevere la frase come audio insieme alla richiesta della risposta (Mac)
            UserDefaults.standard.set(o["giro_unico"] as? Bool ?? false, forKey: "giroUnicoCervello")
        }
    }

    /// 13.9 (16): toglie un messaggio solo dallo schermo (lo swipe verso sinistra in chat). Al cervello non cambia niente.
    func togliDalloSchermo(_ id: UUID) {
        guard let k = messaggi.firstIndex(where: { $0.id == id }) else { return }
        messaggi[k].tolto = true
        salva()
    }

    func nuovaConversazione() {
        interrompi()
        scartaAnticipo()
        fraseTaciuta = nil                           // 12.0 (10)
        baseRecupero = nil
        inizioFinestra = nil
        messaggi.removeAll()
        fotoRecenti = []
        idFotoRecente = nil
        FotoOcchi.condivise.tieni([])                // 13.9 (22): le foto già archiviate escono dalla chat; quelle da scegliere restano
        salva()
    }

    /// 13.9 (22): la prima frase della risposta di JARVIS alla domanda con quella FOTO (per l'Archivio), al massimo 160 caratteri.
    private func descrizioneFotoOcchi(_ id: UUID) -> String? {
        guard let i = messaggi.firstIndex(where: { $0.fotoOcchi?.contains(id) == true }),
              let r = messaggi[(i + 1)...].first(where: { $0.ruolo == "assistant" && !$0.testo.isEmpty }) else { return nil }
        let t = r.testo.replacingOccurrences(of: #"\[[^\]]*\]\s*"#, with: "", options: .regularExpression)   // i tag della voce ([slightly warm])
        let frase = t.split(whereSeparator: { ".!?\n".contains($0) }).first.map(String.init) ?? t
        let pulita = frase.trimmingCharacters(in: .whitespacesAndNewlines)
        return pulita.isEmpty ? nil : String(pulita.prefix(160))
    }

    // MARK: Un turno di dialogo con il cervello (streaming + strumenti del telefono)

    /// `lascia` e `ripiega`: idea D, il giro unico si ferma dopo la trascrizione (frase da fare come prima, trascrizione fallita).
    fileprivate enum Esito { case fine(String, [String]), client([String: Any]), errore(String), doppione, lascia(String), ripiega,
                         sospeso([String: Any]), noAnticipo, aspetto, silenzio }

    private func turno(storia: [[String: Any]], foto: Data?, giro: [Data] = [], insieme: Bool = false, fotoChat: Bool = false, video: String? = nil, allegato: String? = nil,
                       fotoStoria: (Int, [Data])? = nil, id: UUID, fineVoce: Date? = nil, unico: GiroUnicoMac? = nil,
                       primo: Esito? = nil, dopoAspetto: Bool = false, comeParla: String? = nil, libera: Bool = false,
                       recupero: String? = nil, inizioFrase: Date? = nil) async {
        defer { unico?.libera() }          // idea D: l'attesa del Mac può mandare la frase dopo, qualunque cosa succeda qui
        defer { Piano.condiviso.turnoFinito() }   // 14 nov: un piano interrotto o fermo non resta sullo schermo
        defer { fineTurnoFuori(id: id) }          // 13.1 (2): la risposta a un sì dal polso va all'orologio; il filo col Mac
        var corpo: [String: Any] = ["messaggi": storia, "dispositivo": Impostazioni.dispositivo, "strumenti_client": Strumenti.nomi,
                                    "strumenti_client_def": Regia.definizioni]     // 12.0 (10): la regia
        if let unico {
            // idea D: la frase come audio; il cervello la trascrive, la mette dopo la cronologia con la nota e risponde
            corpo["audio_domanda"] = unico.audio.base64EncodedString()
            corpo["formato_audio"] = "wav"
            corpo["prefisso_domanda"] = unico.prefisso
        }
        if let fineVoce {
            // idea A: detta a voce (Opus risponde più svelto); idea B: se un altro dispositivo ha sentito la stessa frase,
            // il cervello fa rispondere uno solo e all'altro manda «doppione»
            corpo["a_voce"] = true
            corpo["arbitro"] = ["id": Impostazioni.idDispositivo, "fine": Int(fineVoce.timeIntervalSince1970 * 1000)] as [String: Any]
            // 12 nov (A1): l'app sa ascoltare ancora se il cervello dice che il signore non ha finito; A3: come ha parlato
            corpo["capisce_aspetto"] = true
            if dopoAspetto { corpo["dopo_aspetto"] = true }
            if let comeParla { corpo["voce_come"] = comeParla }
            // 12 nov (P5): l'app sa tacere se la frase non era per JARVIS; la frase è stata presa senza «Jarvis»
            corpo["capisce_silenzio"] = true
            if libera { corpo["ascolto_libero"] = true }
            // 12.0 (10): quanti secondi dalla fine della sua ultima risposta all'inizio di questa frase (il seguito è quasi sempre
            // per lui) e il recupero dopo un silenzio sbagliato («nome»: era per lui, non tacere; «libero»: ha insistito, decidi)
            if libera, let s = FineFrase.dopoRisposta(fine: fineUltimaRisposta, inizio: inizioFrase) { corpo["dopo_risposta_s"] = s }
            if let recupero { corpo["recupero"] = recupero }
        }
        corpo["ponte_contesto"] = true      // 12 nov (B4): con Opus il cervello prepara la frase d'attesa sulla richiesta
        if let fs = fotoStoria {      // la foto di poco fa, rimessa al suo posto nella conversazione
            corpo["foto_storia"] = ["indice": fs.0, "immagini": fs.1.map { $0.base64EncodedString() }] as [String: Any]
        }
        if let foto { corpo["immagine"] = foto.base64EncodedString() }
        if !giro.isEmpty { corpo["immagini"] = giro.map { $0.base64EncodedString() } }   // i fotogrammi del giro, in ordine
        if insieme { corpo["foto_insieme"] = true }   // 27 nov · FOTO INSIEME: non è un giro, sono foto diverse scelte dal signore
        if fotoChat { corpo["foto_chat"] = true }     // 14.0 (18): le foto più recenti della chat allegata («<foto N>» nel testo)
        if let video { corpo["video"] = video }       // 4 dic · VIDEO: i fotogrammi sono di un video (durata, istanti, parlato)
        if let allegato { corpo["allegato"] = allegato }                                  // la trascrizione del Wiretap
        // 8 nov notte: la sezione aperta e cosa mostra (campi scritti, voce aperta, risultati): JARVIS vede quello che vede lui.
        // 12.0 (10): il catalogo della regia (davanti, dietro, azioni, cosa si apre, cosa è appena successo)
        var schermo: String = Regia.condivisa.catalogo(rigaVecchia: Schermo.perCervello(sezione: sezioneAperta))
        // 14.0 (3): l'immagine di questo turno è la schermata, non una foto mandata da lui. In testa: il cervello taglia la riga a 6000 caratteri
        if let st = schermataTurno, st.id == id {
            schermo = "IMMAGINE DI QUESTO TURNO: la schermata di \(st.sezione) presa adesso dall'app, cioè quello che il signore ha davanti (non una foto mandata da lui): guardala e rispondi su quella · " + schermo
        }
        corpo["schermo"] = schermo
        // 13 nov (il signore: «A», il briefing già pronto): la richiesta del briefing (notifica delle 9, «Briefing a voce», a voce) porta
        // con sé il calendario di oggi e la salute, letti adesso e insieme (al massimo 0,8 s) mentre il GPS cerca la posizione: il
        // cervello ha già pronto il resto e risponde in un passaggio solo, senza tornare qui a chiederli (prima 17–34 secondi prima
        // della prima parola). Prova dei tre punti: prima si leggevano dopo il GPS, fino a 0,8 s in più prima di partire
        let raccoltaBriefing: Task<[String: String], Never>?
        if Jarvis.eBriefing(storia) { raccoltaBriefing = Task { await self.datiBriefing() } } else { raccoltaBriefing = nil }
        let inizioGps = Date()
        let posizione = await Posizione.attuale()          // dove si trova il signore: serve alla seconda memoria
        if misuraTurno == id { misura["ms_gps"] = Int(Date().timeIntervalSince(inizioGps) * 1000) }
        if let posizione { corpo["posizione"] = posizione }
        // 13 nov (12.0 (17)): la Salute letta mentre parlava (o adesso, per una domanda scritta) va con la domanda
        if raccoltaBriefing == nil {
            if storia.last?["role"] as? String == "user", let ultima = storia.last?["content"] as? String { preparaSalute(ultima) }
            if let salute = await SalutePronta.perDomanda(attesa: 0.5) { corpo["salute_pronta"] = salute }
        }
        if let raccoltaBriefing {
            corpo["briefing"] = true
            corpo["briefing_telefono"] = await raccoltaBriefing.value
            if misuraTurno == id { misura["ms_dati"] = Int(Date().timeIntervalSince(inizioGps) * 1000) }
        }
        // 11 nov: i tempi del turno di prima (solo se questa richiesta parte davvero: con l'anticipo adottato è già fatta)
        if primo == nil {
            var t = tempiDaMandare ?? [:]
            tempiDaMandare = nil
            // 14.0 (16): il registro delle iniziative (consigli detti, solo scritti, reazioni, punteggi) va al cervello coi tempi del turno
            if let r = Iniziativa.condivisa.registroDaMandare() { t["iniziative"] = r; if t["esito"] == nil { t["esito"] = "iniziative" } }
            if !t.isEmpty { corpo["tempi_app"] = t }
        }
        // iOS ci lascia finire la risposta anche se lo schermo si spegne o il signore cambia app per un momento
        let sfondo = UIApplication.shared.beginBackgroundTask(withName: "jarvis-risposta") { }
        defer { if sfondo != .invalid { UIApplication.shared.endBackgroundTask(sfondo) } }
        do {
            var pronto = primo                 // 11 nov: l'esito della risposta anticipata adottata (la sua richiesta è già fatta)
            // 14 nov (più passi senza guida): fino a 16 giri col telefono in una risposta (prima 6): un piano intero (leggere,
            // scrivere, segnare, controllare) ci sta; resta il tocco sul reattore per fermarlo
            for _ in 0..<16 {
                // ogni passo ha un suo numero: se la linea cade e si riprova, il cervello riconosce la stessa richiesta e non ripete le azioni
                let esito: Esito
                if let p = pronto { esito = p; pronto = nil }
                else { esito = try await flussoConRitentativi(corpo, id: id, richiesta: UUID().uuidString, unico: unico) }
                try Task.checkCancellation()
                switch esito {
                case .noAnticipo:
                    // la risposta anticipata non c'era (interruttore d'emergenza): la domanda parte adesso, come prima
                    anticipoSpentoFino = Date().addingTimeInterval(600)
                    corpo["anticipo"] = nil
                    pronto = nil
                    continue
                case .sospeso(let e):
                    // 11 nov: l'anticipo si era fermato davanti a uno strumento; il signore ha finito: gli strumenti partono adesso
                    let continua: [String: Any] = ["lavoro": e["lavoro"] ?? [Any](), "modello": e["modello"] ?? "", "azioni": e["azioni"] ?? [Any](),
                                                   "detto": e["detto"] ?? "", "esegui": true]
                    corpo = ["messaggi": [Any](), "dispositivo": Impostazioni.dispositivo, "strumenti_client": Strumenti.nomi,
                             "strumenti_client_def": Regia.definizioni, "continua": continua]
                    if let posizione { corpo["posizione"] = posizione }
                    if let salute = await SalutePronta.perDomanda(attesa: 0.5) { corpo["salute_pronta"] = salute }   // 13 nov (12.0 (17))
                case .fine(let testo, let azioni):
                    concludi(id: id, testo: testo, azioni: azioni)
                    return
                case .aspetto:
                    aspettoDalCervello(id: id)      // 12 nov (A1): il signore non aveva finito: JARVIS lo riascolta in silenzio
                    return
                case .silenzio:
                    silenzioDalCervello(id: id)     // 12 nov (P5): la frase non era per JARVIS: non dice niente
                    return
                case .errore(let msg):
                    idTurno = nil                   // un messaggio d'errore non è una risposta da completare
                    concludiConErrore(id: id, msg)
                    return
                case .doppione:
                    concludiDoppione(id: id)        // idea B: risponde un altro dispositivo
                    return
                case .lascia(let testo):
                    // idea D: la frase trascritta non è una domanda da mandare così (un comando, «muto», l'eco…): la richiesta è
                    // già chiusa, e con il testo si fa esattamente come prima
                    if let unico { await lasciaGiroUnico(unico, testo: testo, errore: nil) }
                    return
                case .ripiega:
                    // idea D: il cervello non è riuscito a trascrivere: la trascrizione di prima, poi come prima
                    if let unico {
                        let (testo, errore) = await RegistratoreVoce.trascrivi(unico.audio, token: Portachiavi.leggi(), indirizzo: Impostazioni.indirizzo)
                        await lasciaGiroUnico(unico, testo: testo ?? "", errore: errore)
                    }
                    return
                case .client(let e):
                    let richieste = e["richieste"] as? [[String: Any]] ?? []
                    var risultati = e["risultati_server"] as? [[String: Any]] ?? []
                    for q in richieste {
                        try Task.checkCancellation()
                        let nome = q["name"] as? String ?? ""
                        if nome == "riconosci_musica" { await aspettaFineVoce() }   // Shazam non deve sentire JARVIS
                        // 14.0 (18): nemmeno il video da 10 secondi (l'audio diventa testo: dentro ci sarebbe la sua voce)
                        if nome == "guarda", (q["input"] as? [String: Any])?["registra"] as? Bool == true { await aspettaFineVoce() }
                        try Task.checkCancellation()
                        stato = Strumenti.descrizione(nome)
                        let (contenuto, errore) = await strumenti.esegui(nome, q["input"] as? [String: Any] ?? [:])
                        aggiungiImmagini(strumenti.prendiImmagini(), id: id)
                        var esito: [String: Any] = ["tool_use_id": q["id"] as? String ?? "", "content": contenuto, "is_error": errore]
                        let viste = strumenti.prendiFotoOcchi()
                        if !viste.isEmpty {
                            fotoRecenti = VideoBreve.perStoria(viste)   // la foto scattata con «guarda» (di un video del rullino: 4 fotogrammi)
                            quandoFotoRecenti = Date()          // legata alla domanda che l'ha fatta scattare
                            if let i = messaggi.firstIndex(where: { $0.id == id }), i > 0, messaggi[i - 1].ruolo == "user" {
                                idFotoRecente = messaggi[i - 1].id
                            }
                            // il cervello riceve la foto (o i fotogrammi del giro) insieme al risultato di «guarda»
                            esito["immagini"] = viste.map { $0.base64EncodedString() }
                            segnaFoto(id: id)
                        }
                        risultati.append(esito)
                    }
                    try Task.checkCancellation()
                    let lavoro: Any = e["lavoro"] ?? [Any]()
                    let modello: Any = e["modello"] ?? ""
                    let azioniFatte: Any = e["azioni"] ?? [Any]()
                    let detto: Any = e["detto"] ?? ""
                    let continua: [String: Any] = ["lavoro": lavoro, "risultati": risultati,
                                                   "modello": modello, "azioni": azioniFatte, "detto": detto]
                    corpo = ["messaggi": [Any](), "dispositivo": Impostazioni.dispositivo, "strumenti_client": Strumenti.nomi,
                             "strumenti_client_def": Regia.definizioni, "continua": continua]
                    if let posizione { corpo["posizione"] = posizione }
                    if let salute = await SalutePronta.perDomanda(attesa: 0) { corpo["salute_pronta"] = salute }   // 13 nov (12.0 (17))
                }
            }
            idTurno = nil
            concludi(id: id, testo: "Sir, mi sono perso in troppi passaggi. Riformuli pure.", azioni: [])
        } catch is CancellationError {
            rimuoviSeVuoto(id)              // interrotto dal signore: niente da dire
        } catch let e as URLError where e.code == .cancelled {
            rimuoviSeVuoto(id)
        } catch {
            Suoni.errore()
            idTurno = nil
            concludiConErrore(id: id, Jarvis.spiegaErroreRete(error))
        }
    }

    /// Un errore arrivato quando una parte della risposta c'era già (e magari l'aveva già detta): quella parte resta in chat
    /// e JARVIS dice l'errore a voce. Prima la risposta a metà spariva sotto l'errore e JARVIS taceva di colpo (revisione del dialogo).
    private func concludiConErrore(id: UUID, _ msg: String) {
        let parziale = messaggi.first(where: { $0.id == id })?.testo.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !parziale.isEmpty else { concludi(id: id, testo: msg, azioni: []); return }
        testiGrezzi[id] = nil
        bufferVoce = ""                                   // la frase rimasta a metà non si dice: si passa all'errore
        if let i = messaggi.firstIndex(where: { $0.id == id }) { messaggi[i].testo = parziale + "\n\n" + msg }
        salva()
        stato = nil
        accodaVoce(msg, forza: true)
        flussoFinito = true
        compitoRete = nil
        if inCoda.isEmpty { fineParlato() }
    }

    /// Gli errori di rete che meritano un secondo tentativo: linea caduta, tempo scaduto, niente campo.
    nonisolated private static func lineaCaduta(_ e: URLError) -> Bool {
        [.networkConnectionLost, .timedOut, .notConnectedToInternet, .cannotConnectToHost, .cannotFindHost,
         .dnsLookupFailed, .secureConnectionFailed, .resourceUnavailable].contains(e.code)
    }

    /// Al posto del messaggio inglese di iOS, una frase in italiano.
    nonisolated private static func spiegaErroreRete(_ e: Error) -> String {
        guard let u = e as? URLError else { return "Non riesco a raggiungere il mio cervello, Sir. Riprovi tra un momento." }   // 15.0 (19): niente testo di sistema
        switch u.code {
        case .networkConnectionLost: return "Il server è irraggiungibile, Sir: ho insistito quattro volte, la linea non ha collaborato. Mi conceda un momento e me lo richieda."
        case .timedOut: return "Il mio cervello non ha risposto in tempo, Sir, nemmeno al quarto tentativo. La linea è lenta: riprovi tra poco."
        case .notConnectedToInternet: return "Siamo senza rete, Sir. Appena torna il campo sono di nuovo operativo."
        case .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed: return "Non raggiungo il mio cervello, Sir: la rete c'è ma non mi fa passare. Riprovi tra un momento."
        default: return "Un intoppo di rete, Sir. Riprovi tra un momento."   // 15.0 (19): senza il codice numerico
        }
    }

    /// Se la linea cade (o scade il tempo), riprova da sola fino a quattro volte (pause di 1, 2 e 4 secondi), con lo stesso
    /// numero di richiesta. Al secondo inciampo JARVIS lo dice a voce, così il signore non parla con un muro.
    private func flussoConRitentativi(_ corpo: [String: Any], id: UUID, richiesta: String, unico: GiroUnicoMac? = nil) async throws -> Esito {
        var tentativo = 0
        while true {
            do {
                return try await flusso(corpo, id: id, richiesta: richiesta, unico: unico)
            } catch let e as URLError where Jarvis.lineaCaduta(e) && tentativo < 3 {
                tentativo += 1
                azzeraTesto(id)                       // quello arrivato a metà si butta: la risposta ricomincia intera
                switch tentativo {
                case 1: stato = "Connessione persa, riprovo…"
                case 2:
                    stato = "La linea fa i capricci, insisto…"
                    if !avvioInCorso || ChiamataJarvis.attiva {   // 13 nov: non sopra la sequenza d'avvio (app appena aperta): lì basta la scritta (16.0 (35): al telefono sì)
                        accodaVoce("Un attimo, Sir: la linea fa i capricci. Insisto.")
                        accodaVoce("", forza: true)
                    }
                default: stato = "Ultimo tentativo…"
                }
                try await Task.sleep(for: .seconds(Double(1 << (tentativo - 1))))   // 1, 2, 4 secondi
            }
        }
    }

    /// 13 nov: aspetta che finisca la sequenza d'avvio (interrompibile come il resto del turno). La voce sfuma a icone finite, quindi
    /// l'attesa è di pochi secondi; il tetto (20 s) è oltre la voce intera: la risposta non parte mai sopra la voce dell'avvio.
    private func attendiFineAvvio(id: UUID) async throws {
        guard avvioInCorso, !ChiamataJarvis.attiva else { return }   // 16.0 (35): al telefono la risposta non aspetta l'avvio (vedi armaPonte)
        Suoni.sfumaAvvio()                  // 12.0 (14): la voce dell'avvio sfuma a icone finite
        let inizio = Date()
        while avvioInCorso, Date().timeIntervalSince(inizio) < 20 { try await Task.sleep(for: .milliseconds(30)) }
        if misuraTurno == id { misura["ms_avvio"] = Int(Date().timeIntervalSince(inizio) * 1000) }
    }

    private func azzeraTesto(_ id: UUID) {
        if let i = messaggi.firstIndex(where: { $0.id == id }) { messaggi[i].testo = "" }
        testiGrezzi[id] = nil
        bufferVoce = ""
    }

    private func flusso(_ corpo: [String: Any], id: UUID, richiesta: String, unico: GiroUnicoMac? = nil, deposito: Anticipo? = nil) async throws -> Esito {
        guard let url = URL(string: Impostazioni.indirizzo) else { throw ErroreJarvis.indirizzo }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 120
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(Portachiavi.leggi(), forHTTPHeaderField: "x-jarvis-token")
        req.setValue(richiesta, forHTTPHeaderField: "x-richiesta")
        req.httpBody = try JSONSerialization.data(withJSONObject: corpo)

        let (righe, resp) = try await URLSession.shared.bytes(for: req, delegate: unico?.presa)
        // 13 nov (prova del briefing dalla notifica delle 9): con l'app appena aperta la sequenza d'avvio suona ancora (musica, chat che
        // si stampa). La richiesta è già partita e il cervello intanto risponde; la risposta si legge, e si dice, a sequenza finita.
        // Prima la voce partiva sopra la musica e, col «Jarvis» spento, la fine dell'avvio le spegneva l'audio a metà frase
        if deposito == nil { try await attendiFineAvvio(id: id) }
        let codice = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if let unico, !unico.gestito, codice != 200 { unico.presa.chiudi(); return .ripiega }   // idea D: la strada di prima
        if codice == 401 { return .errore("La parola d'ordine non coincide, Sir. La controlli nelle impostazioni.") }
        guard codice == 200 else { return .errore("Il mio cervello ha avuto un intoppo, Sir. Riprovi tra un momento.") }   // 15.0 (20): senza il codice

        for try await riga in righe.lines {
            try Task.checkCancellation()        // interrotto: le righe già arrivate non vanno più lette né dette
            guard let dati = riga.data(using: .utf8),
                  let e = (try? JSONSerialization.jsonObject(with: dati)) as? [String: Any],
                  let tipo = e["t"] as? String else { continue }
            switch tipo {
            case "testo":
                // 11 nov: una risposta anticipata non ancora adottata resta da parte (il signore potrebbe non aver finito)
                if let pezzo = e["d"] as? String {
                    if let d = deposito, !d.adottato { d.eventi.append(.testo(pezzo)); preparaVoce(d, finita: false) } else { aggiungi(pezzo, id: id) }
                }
            case "stato":
                if let d = deposito, !d.adottato { d.eventi.append(.stato(e["d"] as? String)) } else { stato = e["d"] as? String }
            case "immagini":
                if let d = deposito, !d.adottato { d.eventi.append(.immagini(e["d"])) } else { aggiungiImmagini(Immagine.daJSON(e["d"]), id: id) }
            case "sospeso":
                return .sospeso(e)
            case "no_anticipo":
                return .noAnticipo
            case "aspetto":
                return .aspetto                 // 12 nov (A1): il cervello dice che il signore non ha finito di parlare
            case "silenzio":
                return .silenzio                // 12 nov (P5): la frase presa dall'ascolto libero non era per JARVIS
            case "ponte":
                // 12 nov (B4, P4): la frase d'attesa sulla richiesta. Nella risposta anticipata resta da parte: vale se la si adotta
                if let f = e["d"] as? String, !f.isEmpty {
                    if let d = deposito, !d.adottato { d.ponte = f } else { ponteDelCervello = f }
                }
            case "fine":
                if let d = deposito, let l = e["lavoro"] { d.lavoroFine = l }    // 11 nov: solo nella risposta anticipata
                if let d = deposito, !d.adottato { preparaVoce(d, finita: true) }
                return .fine(e["testo"] as? String ?? "", e["azioni"] as? [String] ?? [])
            case "client":
                return .client(e)
            case "errore":
                return .errore(e["d"] as? String ?? "Un intoppo tecnico, Sir.")
            case "doppione":
                return .doppione
            case "trascritto":
                // idea D: la frase detta, trascritta dal cervello dentro questa stessa richiesta
                guard let unico, !unico.gestito else { break }       // un nuovo tentativo dopo la linea caduta: già fatto
                unico.gestito = true
                let t = (e["d"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if t.isEmpty, e["errore"] != nil { unico.presa.chiudi(); return .ripiega }
                guard accettaGiroUnico(unico, testo: t, id: id) else { unico.presa.chiudi(); return .lascia(t) }
                unico.libera()                                        // accettata: l'attesa del Mac va avanti
            default:
                break
            }
        }
        return .errore("La risposta si è interrotta a metà, Sir. Riprovi.")
    }

    /// Idea B (25 ott): la stessa frase l'ha sentita anche un altro dispositivo (iPhone e Mac, orologio e Mac) e risponde lui.
    /// Questo JARVIS tace e torna in attesa: la domanda e la risposta vuota spariscono da qui (le vede l'altro).
    private func concludiDoppione(id: UUID) {
        idTurno = nil
        compitoPonte?.cancel()
        compitoPonte = nil
        compitoRete = nil
        flussoFinito = true
        testiGrezzi[id] = nil
        if let i = messaggi.firstIndex(where: { $0.id == id }) {
            let domanda: Int? = i > 0 && messaggi[i - 1].ruolo == "user" ? i - 1 : nil
            messaggi.remove(at: i)
            if let d = domanda { messaggi.remove(at: d) }
        }
        salva()
        stato = nil
        if inCoda.isEmpty, fase != .ascolto { fase = .attesa }   // se stava dicendo il riempitivo, lo finisce e poi torna in attesa
    }

    // MARK: Idea D (25 ott): sul Mac la frase in un giro solo

    /// Prova della 27: il giro unico sul Mac è spento (vedi `partiGiroUnico`). Orologio e iPhone non cambiano.
    private static let giroUnicoMac = false

    /// Fa partire la frase del Mac come audio dentro la richiesta della risposta. Falso: non si può (cervello di prima, una
    /// foto in giro, Occhi o LiDAR aperti…) e si fa come prima, trascrizione e poi risposta.
    /// Prova della 27 sul Mac (25 ott): spento (`giroUnicoMac`). Quando l'app chiude la richiesta (eco, comando, «Jarvis» da solo,
    /// interruttore…) il cervello non se ne accorge in tempo e risponde lo stesso: un turno fantasma e, con la strada di prima, due
    /// risposte alla stessa frase. Sul Mac la frase torna a fare due giri: prima il testo e i controlli dell'app, poi la risposta.
    private func partiGiroUnico(_ audio: Data, origine: GiroUnicoMac.Origine, fine: Date, fatto: (() -> Void)?) -> Bool {
        guard Jarvis.giroUnicoMac else { return false }
        guard Jarvis.usaAscoltoCloud, UserDefaults.standard.bool(forKey: "giroUnicoCervello"), !micSpento,
              foto == nil, fotoGiro.isEmpty, fotoInsieme.isEmpty, allegato == nil, occhi == nil, !lidarAperto, !LidarAperta.aperta, !BrowserVoce.aperto,
              ConfidenteAperto.domanda == nil, audio.count > 1_000 else { return false }
        if case .stanza = origine { guard fase == .attesa else { return false } } else { guard fase == .elaboro else { return false } }
        // la foto vista poco fa tornerebbe nella cronologia (foto_storia): lì la strada di prima, che la sa rimettere al suo posto
        if idFotoRecente != nil, !fotoRecenti.isEmpty, Date().timeIntervalSince(quandoFotoRecenti) < 600 { return false }
        // la nota che `invia` metterebbe davanti a una frase normale detta adesso: la mette il cervello, uguale
        var m = Messaggio(ruolo: "user", testo: "")
        if let q = interruzioneValida() { m.interruzione = q }
        else if let u = messaggi.last(where: { $0.ruolo == "user" }), Date().timeIntervalSince(u.data) < (aggiuntaInArrivo ? 300 : 60) { m.seguito = true }
        // la cronologia che `invia` manderebbe, senza la domanda nuova (le ultime 19 più quella fanno le sue 20)
        let storia: [[String: Any]] = finestraCervello().map(Jarvis.perCervello)
        let giro = GiroUnicoMac(audio: audio, origine: origine, prefisso: m.testoPerCervello, fine: fine, fatto: fatto)
        let id = UUID()
        compitoRete?.cancel()
        compitoRete = Task { await self.turno(storia: storia, foto: nil, id: id, fineVoce: fine, unico: giro) }
        return true
    }

    /// La frase che è arrivata con «trascritto» è una domanda normale, con la stessa nota che il cervello le ha messo davanti?
    /// Allora si accoglie come farebbero `instrada` e `invia`, senza un'altra richiesta: la risposta sta già arrivando in questa.
    private func accettaGiroUnico(_ giro: GiroUnicoMac, testo: String, id: UUID) -> Bool {
        guard !testo.isEmpty, !micSpento, foto == nil, fotoGiro.isEmpty, fotoInsieme.isEmpty, allegato == nil else { return false }
        var frase = testo
        switch giro.origine {
        case .ascolto(let t):
            guard fase == .elaboro, !ascoltoCloud, turnoAscolto == t else { return false }
        case .stanza:
            // come `fraseSentitaMac` in attesa, senza fare niente: nessuna eco, folla, ordine di silenzio, interruttore, nome da solo
            guard fase == .attesa else { return false }
            if Date() > dettoMacFino { dettoMac = "" }
            guard Dialogo.togliEcoAiBordi(testo, detto: dettoMac) == testo, !Jarvis.eEco(testo, detto: dettoMac) else { return false }
            if AmbienteSonoro.condiviso.affollato {
                let basso = testo.lowercased()
                guard Richiamo.nomi.contains(where: { basso.contains($0) }) || Benvenuto.eFraseDiTony(testo) else { return false }
            }
            guard !Jarvis.eSoloSilenzio(testo) else { return false }
            let conNome = Richiamo.dopoRichiamo(testo) != nil
            let dopo = Richiamo.dopoRichiamo(testo) ?? testo
            if !Impostazioni.ascoltoSempre, !conNome, !Benvenuto.eFraseDiTony(testo) {
                guard Date() < liberoMacFinoA || Date() < richiamo.liberoFinoA else { return false }
            }
            guard !(conNome && dopo.isEmpty) else { return false }
            frase = dopo
        }
        // come `eseguiComando` (nessun comando dell'app) e `instrada` (domanda nuova, interrotta o seguito)
        guard !comandoLocale(frase), !frase.isEmpty, !Jarvis.eSoloSilenzio(frase) else { return false }
        let (pulito, chiede) = Jarvis.togliRichiamo(frase)
        guard !(chiede && pulito.isEmpty) else { return false }
        let detta = pulito.isEmpty ? frase : pulito
        let riprende = chiede || aggiuntaInArrivo
        var m = Messaggio(ruolo: "user", testo: "")
        let interrottoSu = interruzioneValida()
        if let q = interrottoSu { m.interruzione = q }
        else if let u = messaggi.last(where: { $0.ruolo == "user" }), Date().timeIntervalSince(u.data) < (riprende ? 300 : 60) { m.seguito = true }
        guard m.testoPerCervello == giro.prefisso else { return false }   // cambiata nel frattempo: la strada di prima
        // accolta: quello che fanno `fraseSentitaMac`, `instrada` e `invia`, tranne la richiesta (è già questa)
        if case .ascolto = giro.origine, stato == "Un attimo, Sir" { stato = nil }
        liberoMacFinoA = .distantPast
        avviso = nil
        parziale = ""
        fermaBenvenuto()
        compitoPonte?.cancel()
        rispostaInterrotta = nil
        quandoInterrotto = nil
        domandaInterrotta = nil
        aggiuntaInArrivo = false
        dopoAspetta = .no
        ultimaFraseAVoce = detta
        fraseAVoce = ""
        fineFraseVoce = nil
        m.testo = detta
        messaggi.append(m)
        messaggi.append(Messaggio(id: id, ruolo: "assistant", testo: ""))
        idTurno = id
        salva()
        ultimoInvio = Date()
        rispostaIniziata = false
        frasiVoce = []
        dettoRisposta = (id, "")
        richiamo.liberoFinoA = Date().addingTimeInterval(Dialogo.finestraAggiunta)
        richiamo.seguitoFinoA = .distantPast
        bufferVoce = ""
        fase = .elaboro
        flussoFinito = false
        if Date().timeIntervalSince(ultimoPonte) < 20 { compitoPonte?.cancel(); inizioTurno = Date() } else { armaPonte(id: id, testo: detta) }
        return true
    }

    /// Idea D: la frase sarebbe un comando dell'app (`eseguiComandoLocale`)? Lo stesso riconoscimento, senza eseguire niente.
    /// Nel dubbio vero: si fa come prima.
    private func comandoLocale(_ frase: String) -> Bool {
        if Pronunce.modalitaDelCervello(frase) { return false }     // 13.9 (29): le modalità del cervello sono sue
        // 1 gen 2027: il sì a quello che aspetta (come in eseguiComandoLocale): lo fa la regia, o il cervello
        if siOppureNo(FineFrase.ultimaIntenzione(frase), aspettaSi: aspettaUnSi) { return Regia.condivisa.forseLocale(frase) }
        if Dialogo.volume(frase).cambio != nil || Benvenuto.eFraseDiTony(frase) || Jarvis.chiedeMicrofonoSpento(frase) { return true }
        if ComandoDedicato.riconosci(frase) != nil || ComandoOcchi.riconosci(frase) != nil || Storpiature.cerca(frase) != nil { return true }
        if BrowserVoce.aperto || LidarAperta.aperta || lidarAperto { return true }
        let dentro: Reparto? = occhi != nil ? .occhi : (lidarAperto ? .lidar : sezioneAperta)
        // 12.0 (12) · B1: anche quello che la regia fa da sola (niente risposta anticipata del cervello: sarebbe buttata)
        if Regia.condivisa.forseLocale(frase) { return true }
        // 14.0 (30): i comandi delle tab li fa l'app (prima partiva comunque la risposta anticipata del cervello, pagata e buttata:
        // test delle 17:05, tre chiamate), e così la risposta a «Sir, quale tab?»
        let detta = Jarvis.togliRichiamo(frase).0
        if ComandoTab.riconosci(detta) != nil { return true }
        if ComandoPalco.riconosci(detta) != nil { return true }                  // MARK XVI: icone e cerchi, anche questi li fa l'app
        // 22 dic (debug): le chiamate («chiamami alle 8») le fa l'app senza cervello, e non erano qui: a ogni «chiamami…» partiva
        // comunque la risposta anticipata del cervello, pagata e buttata
        if ChiamateAVoce.capisci(FineFrase.ultimaIntenzione(frase), consuma: false) != nil || (ChiamataJarvis.attiva && ComandoChiamata.congedo(frase)) { return true }
        if MiniSezioni.condivise.riconosce(detta) { return true }                 // 14.0 (34): i tasti delle schede nella 3V
        if let fino = Filo.condiviso.chiedeQualeFino, Date() < fino, ComandoTab.rispostaQuale(detta) != nil { return true }
        let ripensata = FineFrase.ultimaIntenzione(frase)
        return !ripensata.isEmpty && !FineFrase.comandoComposto(ripensata) && ComandoVocale.riconosci(ripensata, dentro: dentro) != nil
    }

    /// Idea D: la frase del giro unico si fa come prima, con il testo già trascritto (la richiesta è già chiusa).
    private func lasciaGiroUnico(_ giro: GiroUnicoMac, testo grezzo: String, errore: String?) async {
        let testo = grezzo.trimmingCharacters(in: .whitespacesAndNewlines)
        switch giro.origine {
        case .ascolto(let t):
            // come `chiudiAscoltoCloud` dopo la trascrizione
            guard fase == .elaboro, !ascoltoCloud, turnoAscolto == t else { return }   // interrotto nel frattempo
            if stato == "Un attimo, Sir" { stato = nil }
            fase = .attesa
            fineFraseVoce = giro.fine
            guard !testo.isEmpty else { avviso = errore ?? "Non ho capito, Sir. Riprovi."; return }
            if foto == nil, eseguiComando(testo) { return }
            if foto == nil { await instrada(testo) } else { await invia(testo) }
        case .stanza(let inizio):
            // come l'attesa del Mac dopo la trascrizione
            guard attesaMac.inAscolto, !testo.isEmpty else { return }
            fraseSentitaMac(testo, inizio: inizio, fine: giro.fine)
        }
    }

    /// Nella chat, la domanda che ha fatto aprire gli occhi prende l'icona 📷.
    private func segnaFoto(id: UUID) {
        guard let i = messaggi.firstIndex(where: { $0.id == id }), i > 0, messaggi[i - 1].ruolo == "user" else { return }
        messaggi[i - 1].conFoto = true
        salva()
    }

    private func rimuoviSeVuoto(_ id: UUID) {
        if let i = messaggi.firstIndex(where: { $0.id == id }), messaggi[i].testo.isEmpty { messaggi.remove(at: i) }
        testiGrezzi[id] = nil
        salva()
    }

    private func aggiungiImmagini(_ nuove: [Immagine], id: UUID) {
        guard !nuove.isEmpty, let i = messaggi.firstIndex(where: { $0.id == id }) else { return }
        var tutte = messaggi[i].immagini ?? []
        for n in nuove where !tutte.contains(where: { $0.id == n.id }) { tutte.append(n) }
        messaggi[i].immagini = Array(tutte.prefix(40))
        salva()
        // 14.0 (23) (il signore, 18:38: «me le metti sulla TAB»): le immagini del web e di Discogs pronte per la tab, come le foto.
        // 14.0 (25), 8 dic (il signore, 02:11: «una ricerca di immagini apre la tab da sola, ok»): quelle di una ricerca sul web vanno
        // subito nella tab; Discogs, il meteo, i ricordi, Instagram e Shazam solo se la frase dice «tab»
        let frase = strumenti.fraseInCorso
        let nonRicerca: Set<String> = ["Discogs", "Apple Meteo", "Seconda memoria", "Cronologia delle foto", "Instagram @kingrusto", "Shazam",
                                       "Le sue foto"]
        let dalWeb = tutte.filter { $0.locale == nil && !nonRicerca.contains($0.fonte ?? "") }
        if !dalWeb.isEmpty {
            Filo.condiviso.ricordaImmagini(dalWeb, nellaTab: true, etichetta: frase)
        } else {
            Filo.condiviso.ricordaImmagini(tutte, nellaTab: Strumenti.vuoleLaTab(frase), etichetta: frase)
        }
    }

    /// Prima di ascoltare la musica: finisce di dire la frase in corso («Ascolto.») e poi tace.
    private func aspettaFineVoce() async {
        riprendiVoce()                      // 13 nov: se si era fermato per lui («sì»), riparte: la frase deve finire, non restare sospesa
        orecchio.ferma()
        accodaVoce("", forza: true)
        for _ in 0..<80 where !inCoda.isEmpty {
            try? await Task.sleep(for: .milliseconds(100))
        }
        if !inCoda.isEmpty {
            sintesi.stopSpeaking(at: .immediate)
            cloud.ferma()
            inCoda.removeAll()
        }
        if fase == .parlo { fase = .elaboro }
    }

    private func aggiungi(_ pezzo: String, id: UUID) {
        compitoPonte?.cancel()
        if let t0 = inizioTurno {                       // prima parola arrivata: aggiorno la media dei tempi del cervello
            let dt = Date().timeIntervalSince(t0)
            latenzaMedia = latenzaMedia * 0.7 + min(dt, 8) * 0.3
            UserDefaults.standard.set(latenzaMedia, forKey: "latenzaMedia")
            inizioTurno = nil
        }
        if let i = messaggi.firstIndex(where: { $0.id == id }) {
            let grezzo = (testiGrezzi[id] ?? messaggi[i].testo) + pezzo
            testiGrezzi[id] = grezzo
            messaggi[i].testo = TagVoce.togli(grezzo, inCorso: true)     // in chat senza i toni della voce
        }
        stato = nil
        if misuraTurno == id { TempiVoce.segna("ms_parola") }             // 13.9 (26)
        accodaVoce(pezzo, di: id)                                         // la voce li riceve tutti
    }

    private func concludi(id: UUID, testo: String, azioni: [String]) {
        Filo.condiviso.risposta(testo, azioni: azioni, domanda: messaggi.last(where: { $0.ruolo == "user" })?.testo)   // 12.0 (16): il filo
        let giaDetto = testiGrezzi[id] ?? messaggi.first(where: { $0.id == id })?.testo ?? ""
        testiGrezzi[id] = nil
        if let i = messaggi.firstIndex(where: { $0.id == id }) {
            messaggi[i].testo = TagVoce.togli(testo)                      // chat e cronologia senza i toni della voce
            messaggi[i].azioni = azioni
        }
        salva()
        stato = nil
        // se il testo finale non è stato letto in streaming (es. un errore), lo leggo ora
        let diRisposta: UUID? = idTurno == id ? id : nil       // un errore non è la risposta: non conta come «detto»
        if giaDetto.isEmpty { accodaVoce(testo, di: diRisposta) }
        accodaVoce("", forza: true, di: diRisposta)
        flussoFinito = true
        compitoRete = nil
        Aptica.esito(.success)
        if inCoda.isEmpty { fineParlato() }
    }

    // MARK: Voce in streaming: legge frase per frase mentre il resto arriva

    /// `di`: la risposta a cui appartiene il testo (per sapere cosa il signore ha sentito davvero se la interrompe).
    private func accodaVoce(_ pezzo: String, forza: Bool = false, di risposta: UUID? = nil) {
        bufferVoce += pezzo
        // 13.1 (2): il sì dal polso, telefono in tasca. 16.0 (35): al telefono JARVIS parla anche in Silenzioso (solo testo): ha risposto
        // lui, e la voce è in cornetta
        guard !Impostazioni.muto || ChiamataJarvis.attiva, !tacePerPolso else { bufferVoce = ""; return }
        if forza {
            let resto = bufferVoce.trimmingCharacters(in: .whitespacesAndNewlines)
            bufferVoce = ""
            if Jarvis.haParole(resto) { dici(resto, di: risposta) }   // 13 nov (punto 4): un tono rimasto da solo in fondo non si dice
            return
        }
        // taglio all'ultima fine di frase seguita da uno spazio (così «10.500» non si spezza)
        let caratteri = Array(bufferVoce)
        var taglio: Int?
        for k in caratteri.indices.dropLast() where ".!?…;:\n".contains(caratteri[k]) && caratteri[k + 1].isWhitespace {
            taglio = k + 1
        }
        // inizio della risposta: se la prima frase è lunga, parto già alla prima virgola, così la voce attacca prima
        if taglio == nil, !rispostaIniziata, caratteri.count >= 28,
           let v = caratteri.indices.dropLast().last(where: { caratteri[$0] == "," && caratteri[$0 + 1].isWhitespace }), v >= 12 {
            taglio = v + 1
        }
        guard let t = taglio else { return }
        let frase = String(caratteri[..<t]).trimmingCharacters(in: .whitespacesAndNewlines)
        // 13 nov (punto 4): solo un tono («[laughs]» su una riga da solo): resta in attesa e parte con la frase che segue
        // («[laughs] Questa è buona, Sir.»), come una risata vera che porta dentro la frase
        guard Jarvis.haParole(frase) else { return }
        rispostaIniziata = true
        bufferVoce = String(caratteri[t...])
        dici(frase, di: risposta)
    }

    /// 13 nov (briefing già pronto): l'ultima domanda è la richiesta del briefing («Buongiorno Jarvis, il briefing per favore.»: la
    /// mandano la notifica delle 9, il tasto «Briefing a voce» e i comandi a voce del briefing).
    static func eBriefing(_ storia: [[String: Any]]) -> Bool {
        guard let ultima = storia.last, ultima["role"] as? String == "user", let testo = ultima["content"] as? String else { return false }
        return testo.lowercased().contains("il briefing per favore")
    }

    /// 13 nov: calendario di oggi e salute per il briefing, letti insieme; quello che non è pronto in 0,8 s resta fuori (il cervello
    /// non lo nomina). Senza permesso o con un errore la voce manca, mai un ritardo.
    private func datiBriefing() async -> [String: String] {
        let raccolta = RaccoltaBriefing()
        raccolta.aggiungi("calendario") {
            let (testo, errore) = await self.strumenti.esegui("calendario_leggi", [:])
            return errore ? nil : testo
        }
        raccolta.aggiungi("salute") {
            let (testo, errore) = await Benessere.riepilogo(giorni: 2)
            return errore ? nil : testo
        }
        return await raccolta.attendi(fino: 0.8)
    }

    /// 13 nov (punto 4): nel testo c'è almeno una parola da dire, oltre ai toni della voce e alla punteggiatura.
    nonisolated static func haParole(_ testo: String) -> Bool {
        TagVoce.togli(testo).unicodeScalars.contains { CharacterSet.alphanumerics.contains($0) }
    }

    private func dici(_ frase: String, di risposta: UUID? = nil) {
        guard fase != .ascolto else { return }   // mai prendersi l'audio mentre il signore parla
        // 13 nov (punto 4): una frase fatta solo di toni («[laughs]») non si dice da sola: ElevenLabs la rifiuta (testo vuoto) e
        // la risata si perdeva con un attimo di vuoto. accodaVoce la lega alla frase dopo; qui la rete di sicurezza
        guard Jarvis.haParole(frase) else { return }
        // sul Mac niente orecchio mentre parla: è un secondo microfono (con il riconoscimento di Apple) che lascia muto quello
        // dell'attesa; lì per fermarlo basta toccare il reattore
        let conOrecchio = Impostazioni.interruzioneVocale && !Impostazioni.muto && !Jarvis.usaAscoltoCloud && !musicaSuona   // 9 nov: la canzone lo interromperebbe
            && !MicrofonoSezioni.occupato       // 13.9 (3–4): il microfono è del Wiretap o di una sezione
            && !ChiamataJarvis.attiva           // 16.0 (35): al telefono niente orecchio sopra la voce
        if inCoda.isEmpty {
            TempiVoce.segna("ms_testo")                // 22 dic: misura, la frase c'è (da qui a «ms_frase» si prepara l'audio)
            let sessione = AVAudioSession.sharedInstance()
            if ChiamataJarvis.attiva {
                // 16.0 (35): la telefonata di JARVIS: l'audio l'ha acceso CallKit (voce in cornetta). JARVIS parla su quello, senza
                // cambiarlo né spegnerlo
            } else if Jarvis.usaAscoltoCloud {
                // Mac: stessa impostazione dell'attesa, così il microfono resta acceso e gli si può parlare sopra
                // (si tocca solo se è diversa: ogni cambio fermerebbe il microfono per un attimo)
                if sessione.category != .playAndRecord || !sessione.categoryOptions.contains(.mixWithOthers) {
                    try? sessione.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .defaultToSpeaker])
                }
            } else if MicrofonoSezioni.occupato {
                // 13.9 (3): il Wiretap registra con l'audio che suona e registra insieme: JARVIS parla su quello, senza cambiarlo né
                // spegnerlo (ogni cambio fermava il microfono del Wiretap)
            } else {
                // 13.8 (4) (issue #18: «la musica non si abbassa quando JARVIS risponde a un messaggio scritto, a volte sì a volte
                // no»): scrivendo, mentre JARVIS pensa resta acceso il «Jarvis» in attesa, che tiene l'audio attivo SENZA abbassare
                // la musica. «Abbassa gli altri» iOS lo applica solo quando l'audio si accende: cambiato con l'audio già acceso non
                // abbassa niente. Succedeva quando il richiamo era già ripartito (a volte non ancora: per questo era a intermittenza).
                // Ora: se la musica suona e l'audio non la stava già abbassando, il richiamo si ferma (mentre parla non serve) e
                // l'audio si spegne e si riaccende, così iOS la abbassa davvero.
                // 14.0 (6), 4 dic (il signore: «con Mappe davanti JARVIS diventa muto»): con l'app dietro iOS non lascia riaccendere
                // l'audio spento (col microfono non lo lascia ripartire) e la voce non usciva, con la tab che diceva «parla». Dietro:
                // niente spegni-riaccendi e niente cambio d'impostazione; JARVIS parla sull'audio già acceso (l'altra app non si abbassa)
                let dietro: Bool = UIApplication.shared.applicationState != .active
                let daRiaccendere = !dietro && !sessione.categoryOptions.contains(.duckOthers) && sessione.isOtherAudioPlaying
                if daRiaccendere {
                    richiamo.ferma()
                    try? sessione.setActive(false)
                }
                if dietro {
                    // l'impostazione dell'attesa (altoparlante e microfono, insieme alle altre app) sa già far parlare JARVIS
                } else if conOrecchio {
                    // altoparlante e microfono insieme: JARVIS parla e intanto sente se il signore lo chiama
                    try? sessione.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .duckOthers])
                } else {
                    try? sessione.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
                }
            }
            do {
                try sessione.setActive(true)
            } catch where !Jarvis.usaAscoltoCloud && !MicrofonoSezioni.occupato && !ChiamataJarvis.attiva {   // il Mac, il microfono del Wiretap e la telefonata non si toccano
                // 14.0 (6): iOS l'ha rifiutato (succede con l'app dietro): JARVIS parla solo dall'altoparlante, insieme alle altre app,
                // così almeno si sente; il microfono torna quando il signore rientra nell'app. Nei tempi del turno resta scritto
                let codice: Int = (error as NSError).code
                try? sessione.setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers])
                let ripreso: Bool = (try? sessione.setActive(true)) != nil
                if misuraTurno != nil { misura["audio"] = (ripreso ? "ripiego " : "muto ") + String(codice) }
            } catch {
                // Mac e Wiretap: come prima, si va avanti con l'audio com'è
            }
            // la scelta si fa solo qui, quando nessuna delle due voci sta parlando: così non si accavallano
            vocePerCloud = Impostazioni.voceCloud && cloud.disponibile
            // l'orecchio sta per accendere il microfono con la cancellazione d'eco: l'audio dell'iPhone si riassesta
            // per un istante e le prime sillabe andrebbero perse (succede con le frasi già pronte in cache, che partono subito)
            if conOrecchio && !orecchio.attivo { cloud.partiDopo(0.3) }
        }
        // i toni («[whispers]») li sa dire solo la voce di JARVIS dal cloud: la voce dell'iPhone li salta
        let detta = vocePerCloud ? frase : TagVoce.togli(frase)
        if detta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return }
        // 2 dic (1 dic 05:17, il signore: «hai ripetuto la frase due volte»): la stessa frase appena messa in coda per questa risposta
        // non si ridice. Il controllo sta qui, prima di qualsiasi cambio di stato; il segno resta nei tempi del turno per trovarne la causa
        if vocePerCloud, risposta != nil, detta.count >= 12, frasiVoce.last == detta {
            TempiVoce.segna("ms_voce_doppia")
            return
        }
        if vocePerCloud, detta.contains("[laughs]") { AmbienteSonoro.condiviso.jarvisRide(per: 6) }   // 12 nov (P2): è la sua risata
        let u = AVSpeechUtterance(string: detta)
        u.voice = Jarvis.voceScelta()
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 1.03
        u.volume = Jarvis.volumeVoce                   // «sbatti»: sottovoce
        let chiave = ObjectIdentifier(u)
        if let risposta, risposta == misuraTurno { TempiVoce.primaFrase(chiave) }   // 13.9 (26)
        inCoda.insert(chiave)
        frasiVive[chiave] = u
        if let risposta { frasiRisposta[chiave] = (risposta, frase) }
        fase = .parlo
        orecchio.testoDetto += " " + frase          // così l'orecchio riconosce la propria eco
        if Jarvis.usaAscoltoCloud { dettoMac += " " + frase; dettoMacFino = Date().addingTimeInterval(30) }
        orecchio.soloParoleDOrdine = riservato         // 12 nov: in RISERVATO solo «Jarvis», «basta», «aspetta»… lo fermano
        let accendiOrecchio = conOrecchio && !micSpento && !orecchio.attivo   // microfono spento a mano: non ascolta nemmeno mentre parla
        if vocePerCloud {
            // solo le frasi della risposta portano il loro «prima» (le ultime due, fino a 300 caratteri); frasi ponte e annunci no
            var prima: String?
            if risposta != nil {
                let p = frasiVoce.suffix(2).joined(separator: " ")
                if !p.isEmpty { prima = String(p.suffix(300)) }
                frasiVoce.append(detta)
            }
            cloud.accoda(u, prima: prima)   // voce di JARVIS dal cloud; se fallisce, legge questa stessa frase con la voce dell'iPhone
        }
        // 22 dic: dopo la richiesta della voce (parte da sola, senza aspettarlo) e prima che suoni: la frase comincia quando si torna qui
        if accendiOrecchio { orecchio.avvia(); TempiVoce.segna("ms_orecchio", per: chiave) }
        if !vocePerCloud { sintesi.speak(u) }
    }

    /// Per «Prova la voce» nelle impostazioni.
    func parla(_ testo: String) async {
        interrompi()
        accodaVoce(testo, forza: true)
    }

    /// `detta`: la frase è arrivata fino in fondo (falso: fermata a metà).
    fileprivate func fraseFinita(_ chiave: ObjectIdentifier, detta: Bool) {
        frasiVive[chiave] = nil
        let diRisposta = frasiRisposta.removeValue(forKey: chiave)
        guard inCoda.remove(chiave) != nil else { return }   // frase di un discorso già interrotto
        // H2: il signore l'ha sentita tutta; se poi interrompe, il cervello sa che questa c'era
        if detta, let r = diRisposta {
            if let d = dettoRisposta, d.id == r.id { dettoRisposta = (d.id, d.testo + " " + r.frase) } else { dettoRisposta = (r.id, r.frase) }
        }
        fraseInVoce = nil
        // 12 nov (P1): aveva detto «ho capito» mentre JARVIS parlava: finita questa frase si ferma, come col tocco sul reattore
        if fermaDopoFrase, detta, diRisposta != nil {
            fermaDopoFrase = false
            segnaInterruzione()
            ascoltaDopo = false
            interrompi()
            return
        }
        // 12 nov (P1): aveva detto «sì», «va bene» mentre JARVIS faceva questa domanda: finita la domanda, quella è la sua risposta.
        // Se dopo la domanda c'era ancora altro, si ferma qui (il cervello sa fin dove l'ha sentito); poi la sua frase parte come detta
        if detta, diRisposta != nil, let a = assensoInDomanda, Date().timeIntervalSince(a.quando) < 20 {
            assensoInDomanda = nil
            if !inCoda.isEmpty || !flussoFinito { segnaInterruzione(); ascoltaDopo = false; interrompi() } else { fineParlato() }
            fraseAVoce = a.testo
            fineFraseVoce = Date()                   // i tempi del turno contano da quando la domanda è finita
            Task { await instrada(a.testo) }
            return
        }
        guard inCoda.isEmpty else { return }
        if flussoFinito { fineParlato() } else if fase == .parlo { fase = .elaboro }   // detto tutto, il resto è in arrivo
    }

    private func fineParlato() {
        let eraRisposta = flussoFinito && idTurno != nil   // la risposta a una domanda (non un annuncio, una notifica, un errore)
        let conSeguito = seguitoDopoAnnuncio && flussoFinito   // 12.0 (16): una frase del dialogo detta dall'app
        if flussoFinito { seguitoDopoAnnuncio = false }
        if flussoFinito { idTurno = nil }        // risposta detta tutta: da qui in poi una frase nuova è una domanda nuova
        orecchio.ferma()
        orecchio.testoDetto = ""
        let lavori = lavoriDopoVoce              // 12.0 (10): la regia aspettava la fine della voce
        lavoriDopoVoce.removeAll()
        guard fase != .ascolto else { return }   // il signore l'ha interrotto e sta già parlando
        // M6: finita la risposta, per qualche secondo il seguito vale anche senza «Jarvis» («Perché?», «E domani?»)
        if eraRisposta || conSeguito { richiamo.seguitoFinoA = Date().addingTimeInterval(Dialogo.finestraSeguito); fineUltimaRisposta = Date() }
        fase = .attesa
        // 11 nov (#16): fuori dall'app il dialogo resta aperto per il seguito; se per 8 secondi non dice nulla, è finito
        if dialogoFuori { chiudiDialogoFuori(fra: 8) }
        let pronto = !Impostazioni.richiamo
        if pronto { Suoni.pronto() }                // col richiamo a voce si chiude come una persona: in silenzio
        Task { @MainActor [weak self] in
            // il segnale di fine deve finire prima di restituire l'audio alle altre app; senza segnale (M6) si restituisce
            // subito, prima che il «Jarvis» in attesa riparta (150 ms): così la musica torna al suo volume e il microfono è pronto
            if pronto { try? await Task.sleep(for: .milliseconds(400)) }
            if self?.musicaSuona == true { try? await Task.sleep(for: .milliseconds(1500)) }   // 9 nov: la musica risale dopo 1,5 s
            // i Clash non si spengono; sul Mac il microfono dell'attesa sta già ripartendo: l'audio resta acceso;
            // se il «Jarvis» in attesa è già ripartito l'audio è suo (spegnerlo qui gli fermerebbe il microfono)
            guard let self, self.fase == .attesa, self.inCoda.isEmpty, !self.inBenvenuto, !Jarvis.usaAscoltoCloud,
                  !self.richiamo.attivo, !AscoltoShazam.condiviso.suonaDentro,   // 9 nov: né la canzone di Shazam
                  !MicrofonoSezioni.occupato, !ChiamataJarvis.attiva else { return }  // 13.9 (3–4): né il microfono del Wiretap o di una sezione (16.0 (35): né la telefonata)
            if self.musicaSuona { await self.rilasciaMusica() } else if !LettoreMusica.condiviso.suona {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
        if Jarvis.usaAscoltoCloud { liberoMacFinoA = Date().addingTimeInterval(8) }   // Mac: per 8 secondi il seguito va senza «Jarvis»
        strumenti.apriInSospeso()    // WhatsApp, Mappe, telefono: si aprono quando JARVIS ha finito di parlare
        for l in lavori { l() }      // 12.0 (10): le sezioni della regia col microfono o la fotocamera
        if let l = strumenti.interpreteDaAprire {   // «traduci in spagnolo»: l'interprete parte appena ha finito la frase
            strumenti.interpreteDaAprire = nil
            interprete = l
        }
        if let d = strumenti.documentoDaAprire {    // 26 nov · DOCUMENTI: l'anteprima a pagina piena, appena ha detto i conti
            strumenti.documentoDaAprire = nil
            documento = d
        }
        if ascoltaDopo {             // diario della sera: finita la domanda, il microfono si apre da solo
            ascoltaDopo = false
            Task { await avviaAscolto() }
        }
        if strumenti.pulireChat {    // «cancella la conversazione»: dopo aver risposto, schermo pulito
            strumenti.pulireChat = false
            nuovaConversazione()
        }
        if let p = strumenti.raggiXDaEseguire {    // 16 dic: gli X-RAY chiesti al cervello (strumento «raggi_x»): lui ha già risposto
            strumenti.raggiXDaEseguire = nil
            if !lidarAperto { eseguiOcchi(.raggiX(p), parla: false) }
        }
        if let c = strumenti.comandoDaEseguire {   // il cervello ha capito un comando storpiato: lo eseguo e lo imparo
            strumenti.comandoDaEseguire = nil
            // i comandi a frase esatta della build 22 non si imparano mai come storpiature
            if !ultimaFraseAVoce.isEmpty, ComandoDedicato.riconosci(ultimaFraseAVoce) == nil, ComandoOcchi.riconosci(ultimaFraseAVoce) == nil { Storpiature.impara(ultimaFraseAVoce, comando: c) }
            if c == "rito" { benvenuto() } else if let r = Reparto(rawValue: c) { apriReparto(r, annuncia: false) }
        }
    }

    /// L'elenco lo dà un servizio di iOS, e può metterci: si chiede sempre da dietro (`vociPronte`).
    nonisolated private static func vociItaliane() -> [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("it") }
            .sorted { ($0.quality.rawValue, $0.name) > ($1.quality.rawValue, $1.name) }
    }
    nonisolated private struct VociLette: @unchecked Sendable { let elenco: [AVSpeechSynthesisVoice] }
    nonisolated private struct VoceLetta: @unchecked Sendable { let chiesta: String; let voce: AVSpeechSynthesisVoice? }

    /// 2 gen 2027 (il robot, iOS 27): iOS 27 tiene fermo il filo che gli chiede le voci finché non gliele dà un lavoro suo, che gira sui pochi fili in comune di
    /// Swift (un iPhone appena nato ci ha messo anche dodici minuti). Chieste da quei fili, all'avvio e a ogni apertura di Impostazioni, potevano fermarli tutti:
    /// lo schermo si muoveva, ma JARVIS non ascoltava e non rispondeva più. Ora le voci hanno un filo loro, una domanda per volta, e chi aspetta non ferma nessuno.
    nonisolated static let filoVoci = DispatchQueue(label: "it.discosizer.jarvis.voci", qos: .userInitiated)
    nonisolated private static func daiVoci<T: Sendable>(_ domanda: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { (c: CheckedContinuation<T, Never>) in filoVoci.async { c.resume(returning: domanda()) } }
    }

    /// Le voci italiane, per Impostazioni.
    static func vociPronte() async -> [AVSpeechSynthesisVoice] {
        await daiVoci { VociLette(elenco: Jarvis.vociItaliane()) }.elenco
    }

    /// 1 gen 2027 (il robot, iOS 27): su un iPhone appena nato iOS ci ha messo più di un minuto a dare le voci, e JARVIS le chiedeva sul filo principale a
    /// ogni frase, anche quando parla la voce del cloud. Ora si chiedono da dietro: all'avvio, quando lui ne sceglie un'altra, quando iOS ne scarica una.
    private static var vocePronta: VoceLetta?
    private static var voceInArrivo: String?
    static func preparaVoce(daCapo: Bool = false) {
        let chiesta = Impostazioni.voce
        guard daCapo || voceInArrivo != chiesta else { return }
        voceInArrivo = chiesta
        let t0 = CACurrentMediaTime()
        RegistaTocco.condiviso.segna("V", "voci chieste")                                 // banco
        Task {
            let v = await daiVoci {
                VoceLetta(chiesta: chiesta, voce: AVSpeechSynthesisVoice(identifier: chiesta) ?? Jarvis.vociItaliane().first ?? AVSpeechSynthesisVoice(language: "it-IT"))
            }
            vocePronta = v
            vociLette = Date()
            RegistaTocco.condiviso.segna("V", "voci arrivate in \(Int((CACurrentMediaTime() - t0) * 1000)) ms")      // banco
            if voceInArrivo == chiesta { voceInArrivo = nil }
        }
    }
    /// iOS può dire «le voci sono cambiate» anche per la nostra stessa richiesta: entro mezzo minuto dall'ultima non si richiede (se no non finirebbe mai).
    private static var vociLette = Date.distantPast
    private static func vociCambiate() {
        RegistaTocco.condiviso.segna("V", "iOS: le voci sono cambiate")                   // banco
        guard voceInArrivo == nil, Date().timeIntervalSince(vociLette) > 30 else { return }
        preparaVoce(daCapo: true)
    }
    /// La voce dell'iPhone scelta in Impostazioni. Nei primi istanti, prima che iOS risponda, nil: parla quella di iOS nella sua lingua.
    static func voceScelta() -> AVSpeechSynthesisVoice? {
        if vocePronta?.chiesta != Impostazioni.voce { preparaVoce() }
        return vocePronta?.voce
    }

    // MARK: Foto

    func impostaFoto(_ immagine: UIImage) {
        togliVideo()
        togliFile()
        fotoInsieme = []
        foto = Jarvis.riduci(immagine)
    }

    /// 27 nov · FOTO INSIEME: le foto scelte dalla libreria (al massimo 6). Una sola resta la «foto pronta» di sempre.
    func impostaFoto(_ immagini: [UIImage]) {
        togliVideo()
        togliFile()
        let dati: [Data] = immagini.prefix(6).compactMap { Jarvis.riduci($0) }
        if dati.count > 1 { foto = nil; fotoInsieme = dati } else { fotoInsieme = []; foto = dati.first }
    }

    /// 4 dic · VIDEO: il video scelto dalla libreria (file temporaneo). Subito la copertina e la durata sopra il campo, poi i fotogrammi
    /// e il parlato (VideoBreve, sul telefono); il file temporaneo si cancella appena letto.
    func impostaVideo(_ url: URL, conAltre: Bool) {
        togliVideo()
        togliFile()
        foto = nil
        fotoInsieme = []
        videoAttivo = true
        videoAltre = conAltre
        compitoVideo = Task { [weak self] in
            if let c = await VideoBreve.copertina(url) {
                guard let self, !Task.isCancelled else { try? FileManager.default.removeItem(at: url); return }
                self.videoCopertina = c.0
                self.videoSecondi = c.1
            }
            let letto = await VideoBreve.leggi(url)
            try? FileManager.default.removeItem(at: url)
            guard let self, !Task.isCancelled else { return }
            if let letto {
                self.videoPronto = letto
                self.videoSecondi = letto.secondi
                if self.videoCopertina == nil { self.videoCopertina = letto.copertina }
            } else {
                self.togliVideo()
                self.annuncia("Questo video non riesco ad aprirlo, Sir.")
            }
        }
    }

    /// 6 dic · FILE: legge il file fuori dal thread principale; pronto, resta sopra il campo finché il signore chiede o lo toglie.
    func impostaFile(_ url: URL) {
        togliFile()
        togliVideo()
        foto = nil
        fotoInsieme = []
        siglaInLettura = LettoreFile.sigla(url)
        fileInLettura = LettoreFile.lettura(url)
        compitoFile = Task { [weak self] in
            // 14.0 (18): con i media (zip «con media») il telefono trascrive i vocali e guarda foto e video: la frase lo dice
            let esito = await LettoreFile.leggiTutto(url) { [weak self] frase in
                Task { @MainActor [weak self] in if self?.fileInLettura != nil { self?.fileInLettura = frase } }
            }
            guard let self, !Task.isCancelled else { return }
            self.fileInLettura = nil
            switch esito {
            case .success(let (file, testo, foto)):
                ArchivioAllegati.salva(file.id, testo)
                if !foto.isEmpty { ArchivioAllegati.salvaFoto(file.id, foto) }
                self.filePronto = file
            case .failure(let guasto):
                self.annuncia(guasto.testo)
            }
        }
    }

    func togliFile() {
        compitoFile?.cancel()
        compitoFile = nil
        fileInLettura = nil
        if let f = filePronto { ArchivioAllegati.cancella(f.id) }     // mai mandato: il suo testo non serve più
        filePronto = nil
    }

    func togliVideo() {
        compitoVideo?.cancel()
        compitoVideo = nil
        videoAttivo = false
        videoCopertina = nil
        videoSecondi = 0
        videoPronto = nil
        videoAltre = false
    }

    /// 4 dic · VIDEO da Occhi (pagina «JARVIS · Video» v3, approvata alle 23:58): il video registrato tenendo premuto REC (o a voce)
    /// diventa una carta in FOTO come le foto (su = Archivio e rullino, giù = scarta) e a JARVIS va con le regole delle foto: aperti
    /// dall'icona subito (la risposta negli Occhi), aperti a voce con le altre quando ha scelto, o con la domanda detta.
    private func ricevutoVideoOcchi(_ url: URL) {
        Task { [weak self] in
            let letto = await VideoBreve.leggi(url)
            guard let self else { try? FileManager.default.removeItem(at: url); return }
            guard let letto, let id = FotoOcchi.condivise.aggiungiVideo(url, letto: letto) else {
                try? FileManager.default.removeItem(at: url)
                self.annuncia("Il video non sono riuscito a guardarlo, Sir.")
                return
            }
            // 5 dic: come gli scatti: una carta in FOTO, JARVIS parla solo con una domanda detta o quando lo si salva
            if let detta = self.prendiDomandaOcchi() { self.mandaFotoOcchi(detta, nascosta: self.occhi?.aVoce != true, soli: [id]) }
        }
    }

    /// Toglie una delle foto scelte insieme; se ne resta una sola, torna la «foto pronta» di sempre.
    func togliFoto(_ k: Int) {
        guard fotoInsieme.indices.contains(k) else { return }
        fotoInsieme.remove(at: k)
        if fotoInsieme.count == 1 { foto = fotoInsieme[0]; fotoInsieme = [] }
    }

    /// 14.0 (2): le foto di poco fa, rimesse nella storia, nella copia piccola (fatta una volta sola per ogni foto nuova).
    private func fotoLeggerePerStoria() -> [Data] {
        if fotoRecentiLeggereDi != fotoRecenti {
            fotoRecentiLeggere = fotoRecenti.map { Jarvis.leggera($0) ?? $0 }
            fotoRecentiLeggereDi = fotoRecenti
        }
        return fotoRecentiLeggere
    }

    /// 14.0 (2): la copia piccola di una foto già vista: lato lungo al massimo 640 pixel, JPEG al 70%. Se è già piccola resta com'è.
    static func leggera(_ dati: Data) -> Data? {
        guard let immagine = UIImage(data: dati) else { return nil }
        let lato: CGFloat = 640
        let lungo: CGFloat = max(immagine.size.width * immagine.scale, immagine.size.height * immagine.scale)
        guard lungo > lato else { return dati }
        let scala: CGFloat = lato / lungo
        let misura = CGSize(width: (immagine.size.width * immagine.scale * scala).rounded(), height: (immagine.size.height * immagine.scale * scala).rounded())
        let formato = UIGraphicsImageRendererFormat.default()
        formato.scale = 1
        let ridotta = UIGraphicsImageRenderer(size: misura, format: formato).image { _ in immagine.draw(in: CGRect(origin: .zero, size: misura)) }
        return ridotta.jpegData(compressionQuality: 0.7)
    }

    /// La foto pronta per il cervello: lato lungo al massimo 1280 pixel, JPEG al 70%.
    static func riduci(_ immagine: UIImage) -> Data? {
        let lato: CGFloat = 1280
        let scala = min(1, lato / max(immagine.size.width, immagine.size.height))
        let misura = CGSize(width: immagine.size.width * scala, height: immagine.size.height * scala)
        let formato = UIGraphicsImageRendererFormat.default()
        formato.scale = 1                   // pixel veri, non punti ×3: la foto resta sotto i limiti del cervello
        let ridotta = UIGraphicsImageRenderer(size: misura, format: formato).image { _ in immagine.draw(in: CGRect(origin: .zero, size: misura)) }
        return ridotta.jpegData(compressionQuality: 0.7)
    }

    // MARK: Ascolto

    /// `bip`: il suono di ascolto solo quando il signore tocca il reattore; a voce si ascolta in silenzio, come una persona.
    /// `silenzio`: quanto aspettare che cominci a parlare (dopo «aspetta» meno: la pausa di fine frase è già passata).
    /// Nil: il solito (5 secondi sull'iPhone, 7 sul Mac, dove la frase si registra e si trascrive in cloud).
    private func avviaAscolto(bip: Bool = false, tentativo: Int = 0, dalNome: Bool = false, silenzio: Double? = nil) async {
        avviso = nil
        guard fase == .attesa, !micSpento || ChiamataJarvis.attiva else { return }   // microfono spento a mano: nessun ascolto finché non ritocca (16.0 (35): al telefono risponde e parla)
        guard !WiretapAperto.inRegistrazione else { return }          // 13.9 (3): il microfono è del Wiretap che registra (anche il seguito, il diario…)
        guard await Jarvis.chiediPermessi() else {
            avviso = "Servono microfono e riconoscimento vocale: li attivi in Impostazioni › Jarvis."
            return
        }
        guard fase == .attesa else { return }   // nel frattempo è partito un altro ascolto (doppio tocco)
        Posizione.scalda()                      // difetto 5: il GPS si sveglia mentre il signore parla, la domanda non lo aspetta
        avvioRichiamo?.cancel()
        richiamo.ferma()                        // il microfono passa all'ascolto normale
        if Jarvis.usaAscoltoCloud {
            attesaMac.ferma()
            liberoMacFinoA = .distantPast
            // chiamato per nome: gli ultimi 3 secondi già sentiti (dentro c'è «Jarvis» e l'inizio della domanda), presi solo adesso
            // che il richiamo è spento, così non si perde niente di ciò che ha detto nel frattempo
            avviaAscoltoCloud(bip: bip, precarica: dalNome ? RegistroMicrofono.condiviso.ultimi(3) : [], attesa: silenzio)
            return
        }
        guard let riconoscitore, riconoscitore.isAvailable else {
            // pochi tentativi: senza rete sul Mac il riconoscimento non torna da solo, inutile far aspettare
            if tentativo < 3, await riprovaAscolto(bip: bip, tentativo: tentativo) { return }
            aggiornaRichiamo()                  // il «Jarvis» in attesa torna acceso
            avviso = "Il riconoscimento vocale non è disponibile in questo momento."
            return
        }
        do {
            let sessione = AVAudioSession.sharedInstance()
            if !ChiamataJarvis.attiva {                            // 16.0 (35): al telefono l'audio è della chiamata (CallKit): si ascolta su quello
                do {
                    try sessione.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .duckOthers])
                } catch {
                    try sessione.setCategory(.playAndRecord)           // sul Mac alcune opzioni dell'iPhone non valgono: si va sul semplice
                }
                try sessione.setActive(true, options: .notifyOthersOnDeactivation)
            }

            let r = Jarvis.nuovaRichiestaAscolto()
            richiesta = r
            // iPhone: un motore nuovo, creato ora che l'audio permette il microfono (come nel richiamo); sul Mac resta quello dell'attesa
            if !Jarvis.usaAscoltoCloud && !motore.isRunning { motore = AVAudioEngine() }
            try Jarvis.collegaMicrofono(motore.inputNode, a: r)
            motore.prepare()
            try motore.start()

            parziale = ""
            baseAscolto = ""
            precedenteAscolto = ""
            ultimoParzialeAscolto = .distantPast
            normaSilenzio = ""                         // 14 nov: la pausa di fine frase conta da capo
            fase = .ascolto
            if bip { Suoni.ascolto() } else { Aptica.tocca(.soft) }
            turnoAscolto += 1
            let mio = turnoAscolto
            riavviiAscolto = 0
            anticipiTurno = 0
            scartaAnticipo()
            generazioneRic += 1
            let g = generazioneRic
            pausaMinimaAscolto = 0                     // 12 nov (A1)
            inizioParlato = nil                        // 12 nov (A3)
            voceCome = nil
            fraseLibera = false                        // 12 nov (P5): questa frase è chiesta (tocco, «Mi dica», risposta a una domanda)
            ascoltoLungo = ascoltoLungoProssimo        // «ascoltami» detto da solo: l'ascolto che parte adesso è quello lungo
            ascoltoLungoProssimo = false
            ultimaParolaAscolto = Date()
            VoceAttiva.condivisa.azzera()
            compito = Jarvis.avviaRiconoscimento(riconoscitore, r) { [weak self] testo, finale, errore in
                Task { @MainActor [weak self] in self?.aggiorna(testo: testo, finale: finale, errore: errore, ascolto: mio, generazione: g) }
            }
            armaSilenzio(secondi: silenzio ?? 5)   // tempo per iniziare a parlare
            // 9 nov sera: con la musica (anche abbassata) il riconoscimento sente le parole della canzone e il silenzio non arriva
            // mai: la musica restava bassa a lungo. Con la musica l'ascolto dura al massimo 10 secondi, poi manda quello che ha.
            if musicaSuona, !ChiamataJarvis.attiva {   // 16.0 (35): al telefono la musica è in pausa: l'ascolto è quello di sempre
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .seconds(10))
                    guard let self, self.turnoAscolto == mio, self.fase == .ascolto else { return }
                    self.motivoChiusura = "musica"
                    self.fermaAscolto(invia: !self.parziale.isEmpty)
                }
            }
        } catch {
            fermaAscolto(invia: false)
            if await riprovaAscolto(bip: bip, tentativo: tentativo) { return }
            aggiornaRichiamo()                  // il «Jarvis» in attesa torna acceso
            avviso = "Il microfono non è disponibile, Sir: riprovi tra un momento."   // 15.0 (19): niente testo di sistema a schermo
        }
    }

    // MARK: Ascolto in cloud (Mac)

    /// La frase sentita è quasi tutta fatta di parole che JARVIS ha appena detto? Allora è la sua voce (eco), non il signore.
    nonisolated static func eEco(_ sentito: String, detto: String) -> Bool {
        func parole(_ t: String) -> [String] {
            t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased()
                .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        }
        let s = parole(sentito), d = Set(parole(detto))
        guard !s.isEmpty, !d.isEmpty else { return false }
        if s.contains(where: { parola in Richiamo.nomi.contains(where: { parola.hasPrefix($0) }) }) { return false }   // «Jarvis…» è sempre il signore
        let comuni = s.filter { d.contains($0) }.count
        return Double(comuni) / Double(s.count) >= 0.6
    }

    /// Mac: una frase sentita in attesa (già trascritta). La prende se c'è «Jarvis», se è la frase di Tony,
    /// o se arriva subito dopo una risposta (il seguito del discorso); il resto della stanza non è per lui.
    /// Restituisce vero se era soltanto l'eco della voce di JARVIS (difetto 2: non conta nel tetto delle trascrizioni).
    @discardableResult
    private func fraseSentitaMac(_ sentito: String, inizio: Date, fine: Date = Date()) -> Bool {
        guard fase == .attesa || fase == .elaboro || fase == .parlo else { return false }
        fineFraseVoce = fine                                               // idea B: quando il signore ha smesso di parlare
        if Date() > dettoMacFino { dettoMac = "" }
        // difetto 2 (controllo del 25 ott), come sull'orologio: il pezzo di audio contiene anche la voce di JARVIS, prima e dopo
        // le parole del signore. Si tolgono le sue parole in testa e in coda e resta solo il signore: «basta», «muto», «aspetta»
        // detti sopra di lui non finiscono più buttati come eco, e una domanda detta sopra non arriva mescolata alle sue parole
        // prova della 27: una sua frase ripresa parola per parola è eco anche con dentro «basta» o «aspetta» (prima lo fermava e
        // diventava una domanda: JARVIS rispondeva a se stesso); anche una sua frase rimasta in mezzo (almeno quattro parole) si toglie
        if Dialogo.eFraseDiJarvis(sentito, detto: dettoMac) { return true }
        let testo = Dialogo.togliEcoDentro(Dialogo.togliEcoAiBordi(sentito, detto: dettoMac), detto: dettoMac)
        if testo.isEmpty { return true }                                   // era tutta la sua voce
        if testo == sentito {
            // nessun pezzo della sua voce ai bordi: come prima, quasi tutte parole sue = eco. Mai però con una sua parola d'ordine
            if Jarvis.eEco(testo, detto: dettoMac), !Jarvis.haParolaDOrdine(testo) { return true }
        } else if Jarvis.eResiduoDiEco(testo, detto: dettoMac) {
            return true                                                    // un pezzetto della sua voce rimasto in mezzo («Sir»)
        }
        // musica, TV o gente intorno: vale solo una frase col suo nome (o la frase di Tony); il resto della stanza non è per lui
        if AmbienteSonoro.condiviso.affollato {
            let basso = testo.lowercased()
            guard Richiamo.nomi.contains(where: { basso.contains($0) }) || Benvenuto.eFraseDiTony(testo) else { return false }
        }
        // «Jarvis…», ma anche «ehi», «senti», «ascolta», «bro»: si toglie il richiamo e resta il resto
        let conNome = Richiamo.dopoRichiamo(testo) != nil
        let dopo = Richiamo.dopoRichiamo(testo) ?? testo
        // «Jarvis, muto», «basta», «stop»: tace e resta in attesa. Prova della 27: vale anche se prima di «Jarvis» c'è altro
        // («…no no, Jarvis muto»), perché sul Mac il pezzo contiene spesso anche la voce di JARVIS
        if Jarvis.eSoloSilenzio(testo) || (conNome && Jarvis.eSoloSilenzio(dopo)) {
            if fase != .attesa { mettiInAttesa() }
            return false
        }
        if fase == .parlo {                                                // gli parla sopra: tace subito e ascolta, come sull'iPhone
            // come l'orecchio dell'iPhone: sopra la sua voce serve una parola d'ordine o almeno due parole. Una parola sola
            // (la sua voce o un rumore capiti male dalla trascrizione) non lo ferma
            let quante = testo.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).count
            guard quante >= 2 || conNome || Jarvis.haParolaDOrdine(testo) else { return false }
            interrottoAVoce(testo)
            return false
        }
        // difetto 7 (controllo del 25 ott): l'interruttore «Risponde a qualsiasi frase» vale anche sul Mac, come sull'iPhone.
        // Spento: in attesa e mentre pensa serve «Jarvis» (o «ehi», «bro»…) o la frase di Tony, tranne nel seguito subito dopo una
        // risposta (8 secondi) e nei 2 secondi dell'aggiunta dopo la domanda. Acceso (di partenza): come prima, qualsiasi frase
        if !Impostazioni.ascoltoSempre, !conNome, !Benvenuto.eFraseDiTony(testo) {
            let adesso = Date()
            guard adesso < liberoMacFinoA || adesso < richiamo.liberoFinoA else { return false }
        }
        liberoMacFinoA = .distantPast
        if fase == .elaboro { segnaInterruzione(); interrompi() }   // stava pensando: lo fermo, come sull'iPhone
        avviso = nil
        parziale = ""
        if conNome && dopo.isEmpty { Task { await avviaAscolto(bip: true) }; return false }   // solo «Jarvis»: apro il microfono
        // «piano»/«voce normale» per primo: cambia solo il volume, non è né il rito né una domanda
        let senzaSottovoce = sottovoce(dopo)
        if senzaSottovoce.isEmpty { return false }                        // solo «piano» o «voce normale»: fatto, niente rito
        if Benvenuto.eFraseDiTony(senzaSottovoce) { fraseDiTony(); return false }
        if foto == nil, eseguiComando(senzaSottovoce) { return false }
        fraseLibera = !conNome                                            // 12 nov (P5): presa senza «Jarvis»
        Task { await instrada(senzaSottovoce) }
        return false
    }

    /// C'è una parola con cui il signore ferma o chiama JARVIS («basta», «muto», «aspetta», «Jarvis»…): mai eco (difetto 2).
    nonisolated static func haParolaDOrdine(_ frase: String) -> Bool {
        let parole = frase.lowercased().split(whereSeparator: { !$0.isLetter && $0 != "'" }).map(String.init)
        let ordini: Set<String> = ["muto", "muta", "zitto", "zitta", "basta", "stop", "fermati", "fermo", "silenzio", "taci",
                                   "aspetta", "aspetti", "ascoltami"]
        return parole.contains { p in ordini.contains(p) || Richiamo.nomi.contains(where: { p.hasPrefix($0) }) }
    }

    /// Difetto 2: tolta l'eco ai bordi resta una o due parole che JARVIS ha appena detto (non un suo ordine): è eco anche quello.
    nonisolated static func eResiduoDiEco(_ resto: String, detto: String) -> Bool {
        func parole(_ t: String) -> [String] {
            t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased()
                .split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "'" }).map(String.init)
        }
        let r = parole(resto), d = Set(parole(detto))
        guard !r.isEmpty, r.count <= 2, !haParolaDOrdine(resto) else { return false }
        return r.allSatisfy { d.contains($0) }
    }

    /// Registra la frase; quando il signore ha finito (o tocca il reattore) la trascrive in cloud e la manda come sull'iPhone.
    /// `attesa`: quanto aspettare che cominci a parlare (nil: i soliti 7 secondi; dopo «aspetta» meno).
    private func avviaAscoltoCloud(bip: Bool, precarica: [Float], attesa: Double? = nil) {
        do {
            let sessione = AVAudioSession.sharedInstance()
            do {
                // mixWithOthers: la musica e le altre app restano al loro volume mentre JARVIS ascolta
                try sessione.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .defaultToSpeaker])
            } catch {
                try sessione.setCategory(.playAndRecord, options: [.mixWithOthers])
            }
            try sessione.setActive(true, options: .notifyOthersOnDeactivation)
            registratore.azzera(attesa: attesa ?? 7)
            registratore.precarica(precarica)
            turnoAscolto += 1
            let mio = turnoAscolto
            registratore.quandoFinito = { [weak self] in
                Task { @MainActor [weak self] in self?.chiudiAscoltoCloud(turno: mio) }
            }
            try Jarvis.collegaRegistratore(motore.inputNode, registratore)
            motore.prepare()
            try motore.start()
            parziale = ""
            ascoltoCloud = true
            fase = .ascolto
            stato = "La ascolto, Sir"
            Task { [weak self] in                     // paracadute: se il Mac smette di mandare audio (cuffie collegate…) non resta appeso
                try? await Task.sleep(for: .seconds(32))
                self?.chiudiAscoltoCloud(turno: mio)
            }
            if bip { Suoni.ascolto() } else { Aptica.tocca(.soft) }
        } catch {
            fermaAscolto(invia: false)
            aggiornaRichiamo()
            avviso = "Il microfono non è disponibile, Sir: riprovi tra un momento."   // 15.0 (19): niente testo di sistema a schermo
        }
    }

    /// La frase è finita: microfono spento, trascrizione in cloud, poi comando o domanda come sempre.
    private func chiudiAscoltoCloud(turno: Int) {
        guard ascoltoCloud, fase == .ascolto, turno == turnoAscolto else { return }
        ascoltoCloud = false
        if motore.isRunning { motore.stop() }
        motore.inputNode.removeTap(onBus: 0)
        guard registratore.haParlato else {            // non ha detto niente: torna in attesa, in silenzio
            stato = nil
            fase = .attesa
            if dopoAspetta == .aspetta { miDica() } else if dopoAspetta == .fraseAMeta { rispondiAFraseAMeta() }
            else { aggiuntaInArrivo = false; dopoAspetta = .no }   // come sull'iPhone
            return
        }
        let registratore = self.registratore
        let fineVoce = Date().addingTimeInterval(-0.9)   // idea B: il registratore chiude dopo 0,9 s di silenzio
        stato = "Un attimo, Sir"
        fase = .elaboro
        Task { [weak self] in
            let audio = await Task.detached { registratore.wav() }.value      // il file si prepara fuori dal thread principale
            // idea D: la frase va al cervello insieme alla richiesta della risposta (un giro solo), se il cervello lo sa fare
            if let me = self, me.fase == .elaboro, !me.ascoltoCloud, me.turnoAscolto == turno,
               me.partiGiroUnico(audio, origine: .ascolto(turno: turno), fine: fineVoce, fatto: nil) { return }
            let (testo, errore) = await RegistratoreVoce.trascrivi(audio, token: Portachiavi.leggi(), indirizzo: Impostazioni.indirizzo)
            guard let self, self.fase == .elaboro, !self.ascoltoCloud, self.turnoAscolto == turno else { return }   // interrotto nel frattempo
            if self.stato == "Un attimo, Sir" { self.stato = nil }
            self.fase = .attesa
            self.fineFraseVoce = fineVoce
            guard let testo, !testo.isEmpty else {
                self.avviso = errore ?? "Non ho capito, Sir. Riprovi."
                return
            }
            if self.foto == nil, self.eseguiComando(testo) { return }
            if self.foto == nil { await self.instrada(testo) } else { await self.invia(testo) }
        }
    }

    nonisolated private static func collegaRegistratore(_ input: AVAudioInputNode, _ registratore: RegistratoreVoce) throws {
        let formato = input.outputFormat(forBus: 0)
        guard formato.sampleRate > 0, formato.channelCount > 0 else {
            throw NSError(domain: "Jarvis", code: 1, userInfo: [NSLocalizedDescriptionKey: "nessun ingresso audio valido."])
        }
        input.removeTap(onBus: 0)
        try? input.setVoiceProcessingEnabled(false)          // niente «modalità chiamata»: non abbassa le altre app
        input.installTap(onBus: 0, bufferSize: 1024, format: formato) { buffer, _ in
            registratore.analizza(buffer)
            Volume.voce.misura(buffer)          // il reattore si gonfia con la voce
        }
    }

    /// Aperto da Siri («Ehi Siri, parla con Jarvis»): per un paio di secondi il microfono è ancora di Siri.
    /// Invece di arrendersi subito, JARVIS aspetta un attimo e riprova (fino a circa 6 secondi), poi ascolta.
    private func riprovaAscolto(bip: Bool, tentativo: Int) async -> Bool {
        guard tentativo < 10, fase == .attesa else { return false }
        stato = "Un attimo, Sir"
        try? await Task.sleep(for: .milliseconds(600))
        guard fase == .attesa, !Task.isCancelled else { return true }   // nel frattempo è successo altro: niente avviso
        if stato == "Un attimo, Sir" { stato = nil }
        await avviaAscolto(bip: bip, tentativo: tentativo + 1)
        return true
    }

    private func aggiorna(testo: String?, finale: Bool, errore: Bool, ascolto: Int, generazione: Int) {
        guard fase == .ascolto, ascolto == turnoAscolto, generazione == generazioneRic else { return }
        if let testo, !testo.isEmpty {
            let adesso = Date()
            if testo != precedenteAscolto { ultimaParolaAscolto = adesso }
            if Richiamo.pezzoNuovo(precedente: precedenteAscolto, nuovo: testo, pausa: adesso.timeIntervalSince(ultimoParzialeAscolto)) {
                baseAscolto = parziale                 // il riconoscimento è ripartito da capo: non perdo l'inizio della frase
            }
            precedenteAscolto = testo
            ultimoParzialeAscolto = adesso
            parziale = [baseAscolto, testo].filter { !$0.isEmpty }.joined(separator: " ")
            if inizioParlato == nil { inizioParlato = adesso }                    // 12 nov (A3)
            // 12 nov (A1): la pausa lunga chiesta dalla risposta anticipata vale finché la frase è quella; parole nuove, si riparte
            if pausaMinimaAscolto > 0, Jarvis.normaAnticipo(Jarvis.fraseAnticipabile(parziale)) != aspettoSu { pausaMinimaAscolto = 0 }
            // 11 nov: «ascoltami», «fammi finire» dentro la frase: da qui aspetta come vuole il signore (3,5 s, fino a 90 s)
            if !ascoltoLungo, Jarvis.chiedeAscoltoLungo(parziale) { ascoltoLungo = true; timerTetto?.invalidate(); timerTetto = nil }
            // 14 nov: un ritocco del riconoscimento (punteggiatura, maiuscole) non fa ripartire da capo la pausa di fine frase: con le
            // stesse parole conta da quando erano arrivate (la chiusura vera la decide comunque il silenzio della sua voce)
            let norma = Jarvis.normaAnticipo(parziale)
            if norma == normaSilenzio, timerSilenzio?.isValid == true {
                armaSilenzio(secondi: pausaAscolto(parziale), giaPassati: Date().timeIntervalSince(silenzioArmato))
            } else {
                normaSilenzio = norma
                silenzioArmato = Date()
                armaSilenzio(secondi: pausaAscolto(parziale))
            }
            programmaAnticipo(parziale)                // 11 nov: la risposta si prepara durante la pausa
            preparaSalute(parziale)                    // 13 nov (12.0 (17)): se parla di salute, Salute si legge adesso
            // 27 nov (il signore: «allunghiamolo, se faccio un discorso lungo non voglio che venga tagliato»): alle 22:24 un discorso
            // su FRIDAY tagliato a metà parola dal tetto di un minuto. Ora 3 minuti (5 con «ascoltami»): la frase la chiude il silenzio
            // vero, il tetto resta solo come sicurezza se il microfono restasse aperto per sbaglio
            if timerTetto == nil {                     // il signore ha iniziato a parlare: può andare avanti fino a 3 minuti (5 con «ascoltami»)
                let mio = turnoAscolto
                timerTetto = Timer.vivo(withTimeInterval: ascoltoLungo ? 300 : 180, repeats: false) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self, self.turnoAscolto == mio else { return }
                        self.motivoChiusura = "tetto"
                        self.fermaAscolto(invia: true)
                    }
                }
            }
        }
        if finale || errore {
            // 11 nov (il signore: «dico tre parole e già risponde»): il riconoscimento di Apple chiude un pezzo («finito» o errore)
            // anche quando il signore sta solo pensando. Con delle parole già sentite si riparte senza chiudere, come fa già il
            // richiamo dopo «Jarvis»: la frase la chiude solo il silenzio vero (parole E voce).
            if !parziale.isEmpty, riavviiAscolto < 30, riavviaRiconoscimento(ascolto: ascolto) { return }   // 27 nov: 30 (era 6), per i discorsi lunghi
            motivoChiusura = errore ? "errore" : "finale"
            fermaAscolto(invia: true)
        }
    }

    /// 11 nov: la richiesta del riconoscimento dell'ascolto (la stessa all'avvio e quando riparte senza chiudere).
    nonisolated private static func nuovaRichiestaAscolto() -> SFSpeechAudioBufferRecognitionRequest {
        let r = SFSpeechAudioBufferRecognitionRequest()
        r.shouldReportPartialResults = true
        r.addsPunctuation = true                 // il «?» aiuta a capire quando la domanda è finita
        // 12 nov (A4): anche i nomi delle sue persone e dei suoi progetti, imparati dal cervello (arrivano con la sveglia)
        let imparate = UserDefaults.standard.stringArray(forKey: "paroleRiconoscimento") ?? []
        r.contextualStrings = Array((["Discosizer", "Jarvis", "Discogs", "Resident Advisor", "SumUp", "EDITH", "mi ricevi"] + imparate).prefix(100))
        return r
    }

    /// 11 nov: il riconoscimento ha chiuso il suo pezzo ma il signore non ha finito: si tiene quanto detto e si riapre, con il
    /// microfono che non si ferma mai (cambia solo il trascrittore). Falso: non si può, e la frase si manda come prima.
    private func riavviaRiconoscimento(ascolto mio: Int) -> Bool {
        guard fase == .ascolto, mio == turnoAscolto, !Jarvis.usaAscoltoCloud, motore.isRunning,
              let riconoscitore, riconoscitore.isAvailable else { return false }
        riavviiAscolto += 1
        generazioneRic += 1
        let g = generazioneRic
        richiesta?.endAudio()
        compito?.cancel()
        let r = Jarvis.nuovaRichiestaAscolto()
        do { try Jarvis.collegaMicrofono(motore.inputNode, a: r) } catch { return false }
        richiesta = r
        baseAscolto = parziale
        precedenteAscolto = ""
        compito = Jarvis.avviaRiconoscimento(riconoscitore, r) { [weak self] testo, finale, errore in
            Task { @MainActor [weak self] in self?.aggiorna(testo: testo, finale: finale, errore: errore, ascolto: mio, generazione: g) }
        }
        armaSilenzio(secondi: pausaAscolto(parziale))
        return true
    }

    /// 11 nov: la pausa di fine frase di questo ascolto: quella della frase, almeno 3,5 s con «ascoltami», e un po' più lunga
    /// se il signore di recente riprendeva spesso a parlare subito dopo l'invio (il suo ritmo, imparato da `RitmoSignore`).
    /// 12 nov (A2, P3): chi dice «ehm», «cioè» o ripete le parole piccole sta cercando le parole (un po' più di pazienza); la voce che
    /// scende in fondo dice che ha finito (si risponde prima), quella sospesa che vuole continuare (un po' di più). Vedi `FineFrase.conVoce`.
    private func pausaAscolto(_ testo: String) -> Double {
        let base = FineFrase.conVoce(lessicale: Jarvis.pausaFineFrase(testo), ritmo: RitmoSignore.condiviso.fattore,
                                     esitazioni: FineFrase.esitazioni(testo), fine: Intonazione.condivisa.giudizio().fine)
        return max(ascoltoLungo ? max(base, 3.5) : base, pausaMinimaAscolto)
    }

    /// 11 nov: il signore chiede di essere lasciato finire («ascoltami», «fammi finire», «lasciami parlare»…).
    nonisolated static func chiedeAscoltoLungo(_ testo: String) -> Bool {
        let t = " " + testo.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased()
            .components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }.joined(separator: " ") + " "
        return [" ascoltami ", " fammi finire ", " lasciami finire ", " fammi parlare ", " lasciami parlare ", " non interrompermi ",
                " aspetta che finisco ", " ascoltami bene "].contains { t.contains($0) }
    }

    /// Quanto silenzio aspettare prima di considerare finita la frase, come farebbe una persona che ascolta (le regole stanno in
    /// `FineFrase.pausa`, nel file del dialogo vivo: le prova da sole il controllo di compilazione). 12 nov (errore 1): via la regola
    /// della parola ripetuta in fondo («sì sì», «no no», «ok ok» aspettavano 2,4 s invece di 0,6).
    nonisolated static func pausaFineFrase(_ testo: String) -> Double { FineFrase.pausa(testo, nomi: Richiamo.nomi) }

    /// `giaPassati`: il silenzio già trascorso (12 nov, errore 4: la pausa lunga del «aspetto» conta dall'ultima voce sentita).
    private func armaSilenzio(secondi: Double, giaPassati: Double = 0) {
        timerSilenzio?.invalidate()
        let mio = turnoAscolto
        timerSilenzio = Timer.vivo(withTimeInterval: max(0.25, secondi - giaPassati), repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.turnoAscolto == mio, self.fase == .ascolto else { return }
                // 11 nov (analisi del dialogo): il silenzio si decideva solo dalle parole trascritte. In una sessione lunga il
                // riconoscimento le consegna a scatti e una pausa finta chiudeva la frase. Ora conta anche il suono: se il microfono
                // sente ancora la voce del signore, si aspetta ancora.
                // 13 nov (punto 3): la voce è quella viva (non il rumore della stanza), e senza parole nuove il tetto è di 3,5 s (o la
                // pausa della frase più 2 s), non più 6: oltre, quello che il microfono sente non è lui che parla
                let quieto = VoceAttiva.condivisa.silenzioPerFineFrase
                let senzaParole = Date().timeIntervalSince(self.ultimaParolaAscolto)
                let tetto = max(3.5, secondi + 2)
                if quieto + 0.05 < secondi, senzaParole < tetto {
                    self.armaSilenzio(secondi: max(0.25, min(secondi - quieto, tetto - senzaParole)))
                    return
                }
                self.chiusaDa = quieto + 0.05 < secondi ? "tetto" : "pausa"
                self.motivoChiusura = "silenzio"
                self.fermaAscolto(invia: true)
            }
        }
    }

    /// `toccato`: il signore ha toccato il reattore per chiudere (non è il silenzio a chiudere l'ascolto).
    /// 25 ott (deciso dal signore): l'app va in sottofondo. Quello che stava sentendo si butta, non va al cervello, e le frasi
    /// lasciate a metà non si legano più a niente: tornando nell'app JARVIS riparte pulito e non risponde a frasi vecchie
    /// (prima, per esempio, rispondeva a quello che dicevano gli amici mentre lui scansionava con LiDAR).
    func vaInSottofondo() {
        Iniziativa.condivisa.ferma()                    // 14 nov: con JARVIS dietro gli impegni diventano notifiche all'ora di uscire
        // 13.1 (2) (FuoriApp.swift): quello che aspetta il sì si salva per la ripresa; l'orologio sa che il telefono è in tasca; il
        // filo va su Supabase per il Mac (iOS concede qualche secondo)
        compitoRipresa?.cancel()
        Ripresa.salva(domanda: SiInAttesa.domanda(in: messaggi))
        SiPolso.condiviso.controlla()
        let compitoFilo = CompitoSfondo()
        compitoFilo.id = UIApplication.shared.beginBackgroundTask(withName: "jarvis-filo") { compitoFilo.chiudi() }
        Task { @MainActor in
            await FiloCondiviso.condiviso.salva()
            compitoFilo.chiudi()
        }
        // 11 nov (#16, il signore: «se esco da JARVIS mentre parla non lo sento… vorrei che continuasse a parlare e ad ascoltare, e
        // appena capisce che il dialogo è finito richiuda il microfono»): con un dialogo in corso (JARVIS parla, pensa, lo ascolta,
        // o ha appena risposto) il dialogo continua fuori dall'app. Finito il dialogo, `chiudiDialogoFuori` spegne il microfono.
        // Senza dialogo in corso resta la regola del 25 ott: quello che stava sentendo si butta.
        if ChiamataJarvis.attiva { return }   // 16.0 (35): al telefono il dialogo continua sulla chiamata (la chiude lui o JARVIS)
        if dialogoPuoContinuareFuori {
            dialogoFuori = true
            chiudiDialogoFuori(fra: 8)       // finché il dialogo è vivo si riguarda ogni 8 s; finita la risposta riparte da capo
            return
        }
        // 9 nov sera (il signore: «come Apple Music»): in background (Home, altra app, schermo bloccato) la musica continua; la
        // musica è del lettore dentro JARVIS, quindi chiudendo JARVIS finisce da sola. «Chiudi» sulla sezione la ferma.
        IsolaJarvis.fineVoce()                         // 12 nov: accesa mentre l'app usciva, ma il dialogo non continua: si spegne
        if richiamo.sveglio { richiamo.ferma() }       // la frase dopo «Jarvis» a metà: buttata (il richiamo si riaccende da solo)
        // difetto 6 (controllo del 25 ott): gli stava parlando sopra e l'orecchio raccoglieva la frase. Anche quella si butta:
        // prima l'orecchio restava acceso e al ritorno (o alla chiusura del riconoscimento) la consegnava al cervello
        if orecchio.raccoglie {
            orecchio.ferma()
            orecchio.testoDetto = ""
        }
        if fase == .ascolto {
            if ascoltoCloud {                          // Mac: la registrazione da trascrivere non parte più
                ascoltoCloud = false
                turnoAscolto += 1
                if motore.isRunning { motore.stop() }
                motore.inputNode.removeTap(onBus: 0)
                stato = nil
                fase = .attesa
            } else {
                fermaAscolto(invia: false)
            }
        }
        parziale = ""
        chiudiInterruzione()
    }

    /// 11 nov (#16): il dialogo fuori dall'app è finito (nessuna frase per `secondi` dopo la risposta): il microfono si spegne e
    /// l'audio torna libero (sparisce il pallino arancione). Si riaccende tornando nell'app.
    func chiudiDialogoFuori(fra secondi: Double) {
        chiusuraFuori?.cancel()
        chiusuraFuori = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(secondi))
            guard let self, !Task.isCancelled, self.dialogoFuori, UIApplication.shared.applicationState != .active else { return }
            // revisione 11 nov: il dialogo è ancora vivo (lo ascolta, pensa, parla): si riguarda fra poco. Prima qui si usciva e
            // basta, e se l'ascolto finiva senza frase (silenzio) nessuno richiudeva più il microfono
            // 13.9 (21) (il signore: «dopo un po' che non lo cago si chiude da sola»): fuori dall'app l'ascolto che non sente parole
            // nuove per 30 s si chiude da solo, come «Fine» sull'isola (prima restava aperto fino al tetto dei 3 minuti)
            let inAscolto = self.fase == .ascolto || (self.fase == .attesa && self.richiamo.sveglio)
            if inAscolto {
                if self.ascoltoFermoDa == nil || self.ascoltoFermoSu != self.parziale {
                    self.ascoltoFermoDa = Date(); self.ascoltoFermoSu = self.parziale
                } else if let da = self.ascoltoFermoDa, Date().timeIntervalSince(da) >= 30 {
                    self.ascoltoFermoDa = nil
                    self.fineDialogoFuori()
                    return
                }
            } else {
                self.ascoltoFermoDa = nil
            }
            guard self.fase == .attesa, !self.richiamo.sveglio, self.inCoda.isEmpty else { self.chiudiDialogoFuori(fra: secondi); return }
            self.spegniMicFuori()
        }
    }

    /// 13.9 (22) (il signore, 28 nov 06:36): l'isola è su IN ATTESA da 30 secondi e lui non dice niente: si chiude da sola, come
    /// «Fine». Con l'app dietro si spegne anche il microfono (il dialogo fuori è finito); dentro l'app resta tutto com'è (l'isola lì
    /// non si vede). Falso: proprio adesso sta dicendo la frase dopo «Jarvis» (si riguarda fra poco).
    private func attesaScadutaIsola(forza: Bool = false) -> Bool {
        if !forza {
            guard fase == .attesa else { return false }                   // non è più in attesa: niente chiusura
            guard inCoda.isEmpty else { return false }                      // sta ancora per dire qualcosa
            if richiamo.sveglio, VoceAttiva.condivisa.silenzioPerFineFrase < 4 { return false }
        } else if fase != .attesa {
            return false                                                    // 13.9 (27): sta parlando con lui: il dialogo non si tocca
        }
        guard UIApplication.shared.applicationState != .active else { return true }
        if richiamo.sveglio { richiamo.ferma() }
        richiamo.seguitoFinoA = .distantPast
        if dialogoFuori { spegniMicFuori() }
        return true
    }

    /// Il dialogo fuori dall'app è finito: microfono spento, audio libero (se non suona musica), isola VOCE chiusa.
    private func spegniMicFuori() {
        chiusuraFuori?.cancel()
        dialogoFuori = false
        micChiusoFuori = true
        richiamo.ferma()
        orecchio.ferma()
        if !LettoreMusica.condiviso.suona, !LettoreMusica.condiviso.fermataDaJarvis, !AscoltoShazam.condiviso.suonaDentro,
           !MicrofonoSezioni.occupato, !ChiamataJarvis.attiva {              // 13.9 (3–4): il Wiretap registra anche fuori dall'app (16.0 (35): e la telefonata)
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        IsolaJarvis.fineVoce()
    }

    /// 12 nov · «Fine» sull'isola VOCE: il dialogo finisce subito (JARVIS tace, l'ascolto si butta) e il microfono si spegne.
    func fineDialogoFuori() {
        guard dialogoFuori || IsolaJarvis.voceAccesa else { return }
        interrompi()
        if fase == .ascolto { fermaAscolto(invia: false) }
        if richiamo.sveglio { richiamo.ferma() }
        richiamo.seguitoFinoA = .distantPast
        if UIApplication.shared.applicationState == .active { dialogoFuori = false; IsolaJarvis.fineVoce() } else { spegniMicFuori() }
    }

    /// 12 nov · l'isola VOCE (mockup approvato, build 32): la fase come sotto il reattore e la riga di quello che sente o risponde.
    /// iOS la lascia accendere solo con l'app ancora davanti: la schermata la chiama mentre l'app esce, poi si aggiorna da sola.
    func aggiornaIsolaVoce() {
        guard !Jarvis.usaAscoltoCloud else { return }
        let riga: String
        switch fase {
        case .ascolto: riga = parziale.isEmpty ? "La ascolto, Sir." : "«\(parziale)»"
        case .elaboro: riga = messaggi.last(where: { $0.ruolo == "user" }).map { "«\($0.testo)»" } ?? "…"
        case .parlo: riga = messaggi.last(where: { $0.ruolo == "assistant" && !$0.testo.isEmpty })?.testo ?? "…"
        case .attesa: riga = "Mi dica pure, Sir: la ascolto."
        }
        IsolaJarvis.voce(fase: fase.rawValue, riga: String(riga.prefix(160)))
    }

    /// 11 nov (#16): c'è un dialogo che può continuare fuori dall'app (JARVIS ascolta, pensa o parla, o ha appena risposto e il
    /// seguito vale ancora). La schermata lo usa per non spegnere il «Jarvis» quando l'app va dietro (revisione 11 nov: prima il
    /// microfono dell'attesa si spegneva comunque appena l'app usciva dal primo piano, e il seguito fuori dall'app non si sentiva).
    var dialogoPuoContinuareFuori: Bool {
        !Jarvis.usaAscoltoCloud && !micSpento && !micChiusoFuori
            && (dialogoFuori || fase != .attesa || richiamo.sveglio || Date() < richiamo.seguitoFinoA)
    }

    /// 11 nov (#16): di nuovo nell'app: il dialogo torna quello di sempre e il microfono dell'attesa si riaccende.
    func tornaDavanti() {
        chiusuraFuori?.cancel()
        dialogoFuori = false
        if ChiamataJarvis.attiva { rientroInChiamata = true; return }   // 16.0 (35): davanti durante la telefonata: si parla al telefono; il resto a telefonata finita (fineChiamata)
        tacePerPolso = false                            // 13.1 (2): di nuovo in mano, JARVIS parla
        AperturaFuori.riprendi()                        // 13.1 (2): WhatsApp, Mappe, il messaggio rimasto allo sblocco
        SiPolso.condiviso.controlla()                   // 13.1 (2): il telefono è in mano: l'orologio non bussa più
        riprendiSeServe()                               // 13.1 (2): «dove eravamo rimasti»
        IsolaJarvis.fineVoce()                          // 12 nov: dentro JARVIS l'isola VOCE non serve
        if micChiusoFuori { micChiusoFuori = false; aggiornaRichiamo() }
        Iniziativa.condivisa.avvia()                    // 14 nov: l'iniziativa riparte (le notifiche degli impegni le sostituisce la voce)
        proponiAbitudine()                              // 12.0 (12) · B6
    }

    /// 12.0 (12) · B6: rientrato in JARVIS, se a quest'ora di solito fa una cosa (apre la spesa, mette Sfera) JARVIS la propone,
    /// una volta sola: «Le metto Sfera Ebbasta, come al solito?». Un sì la fa subito (Regia.proposta). Solo se è tutto calmo:
    /// in attesa, niente sezioni davanti, niente musica, non in RISERVATO, voce accesa, non di notte (Abitudini).
    private func proponiAbitudine() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            // 13.2 (debug): prima la ripresa («dove eravamo rimasti»); se ha parlato, la proposta questa volta non si fa
            var giri = 0
            while self?.ripresaInCorso == true, giri < 40 { try? await Task.sleep(for: .milliseconds(200)); giri += 1 }
            if let r = self?.ultimaRipresa, Date().timeIntervalSince(r) < 30 { return }
            // 13 nov (prova dei tre punti): non durante la sequenza d'avvio (app appena aperta): finirebbe sopra la musica
            guard let self, self.fase == .attesa, !self.avvioInCorso, !self.inBenvenuto, !self.musicaSuona, !self.riservato, !self.micSpento, !Impostazioni.muto,
                  !Iniziativa.condivisa.tace,                   // 14 nov: «non ora», «basta iniziative» valgono anche per le proposte
                  Iniziativa.condivisa.aVoce(.abitudini),       // 14.0 (16): sotto la soglia del punteggio le abitudini tacciono
                  UIApplication.shared.applicationState == .active, Regia.condivisa.davantiNome == nil, Regia.condivisa.proposta == nil,
                  let p = Abitudini.previsione() else { return }
            let frase: String
            let fai: @MainActor () async -> String?
            if p.tipo == "sezione" {
                frase = Battute.propostaSezione(Abitudini.detta(p.cosa))
                let nome = p.cosa
                fai = { await Regia.condivisa.apriDaFuori(nome) }
            } else {
                frase = Battute.propostaMusica(p.cosa)
                let cosa = p.tipo == "playlist" ? "playlist " + p.cosa : p.cosa
                fai = {
                    guard let e = await LettoreMusica.condiviso.mettiDetto(cosa) else { return "Non la trovo più, Sir." }
                    if let errore = e.errore { return errore }
                    return Battute.musicaMetti(e.nome ?? p.cosa)
                }
            }
            Abitudini.proposta(p)
            Regia.condivisa.proposta = (frase, Date(), fai)
            Regia.condivisa.evento("proposto: \(frase)")
            self.annuncia(frase)
            Iniziativa.condivisa.detto(.abitudini)      // 14.0 (16): la prima frase dopo decide il punteggio
        }
    }

    private func fermaAscolto(invia: Bool, toccato: Bool = false) {
        guard fase == .ascolto || !invia else { return }
        ascoltoCloud = false
        if richiamo.sveglio { richiamo.ferma() }       // toccato mentre il richiamo raccoglieva la frase: la mando così
        timerSilenzio?.invalidate()
        timerSilenzio = nil
        timerTetto?.invalidate()
        timerTetto = nil
        generazioneRic += 1                            // 11 nov: i callback in ritardo del riconoscimento non riaprono niente
        ascoltoLungo = false
        if motore.isRunning { motore.stop() }
        motore.inputNode.removeTap(onBus: 0)
        richiesta?.endAudio()
        compito?.cancel()
        richiesta = nil
        compito = nil
        let testo = parziale
        // 12 nov (A3, P2, P3): come ha parlato in questa frase rispetto al suo solito; risate, sospiri, sussurri; intonazione finale
        if invia, !testo.isEmpty, ultimoParzialeAscolto != .distantPast {
            chiudiFraseDetta(testo: testo, inizio: inizioParlato, fine: ultimoParzialeAscolto)
        }
        inizioParlato = nil
        parziale = ""
        fase = .attesa
        fineFraseVoce = ultimoParzialeAscolto == .distantPast ? Date() : ultimoParzialeAscolto   // idea B: l'ultima parola sentita
        if toccato { motivoChiusura = "tocco" } else if motivoChiusura.isEmpty { motivoChiusura = "altro" }
        timerAnticipo?.invalidate()
        // 11 nov: una risposta anticipata che nessuno adotta (era un comando, «aspetta», niente da mandare) si butta fra poco
        if invia { Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            if let self, let a = self.anticipo, !a.adottato { self.scartaAnticipo() }
        } } else { scartaAnticipo() }
        if invia, foto == nil, eseguiComando(testo) { scartaAnticipo(); return }       // «attiva la Sentinella»: lo apro io, niente cervello
        if invia, !testo.isEmpty || foto != nil {
            if foto == nil { Task { await self.instrada(testo) } } else { Task { await self.invia(testo) } }
        } else if invia, !toccato, dopoAspetta == .aspetta {
            miDica()                                 // «aspetta» e poi silenzio per 5 secondi: «Mi dica, Sir» (deciso dal signore)
        } else if invia, !toccato, dopoAspetta == .fraseAMeta {
            rispondiAFraseAMeta()                    // 12 nov (P6): frase a metà e silenzio: JARVIS chiede il pezzo che manca
        } else {
            aggiuntaInArrivo = false                 // non ha detto niente (anche dopo «Mi dica»): torna in attesa, in silenzio
            dopoAspetta = .no
        }
    }

    // MARK: Memoria locale della conversazione

    private func salva() {
        if let d = try? JSONEncoder().encode(Array(messaggi.suffix(60))) {
            UserDefaults.standard.set(d, forKey: "messaggi")
        }
    }

    private func carica() {
        if let d = UserDefaults.standard.data(forKey: "messaggi"),
           let m = try? JSONDecoder().decode([Messaggio].self, from: d) { messaggi = m.filter { !$0.testo.isEmpty } }
        ArchivioAllegati.pulisci(tenendo: Set(messaggi.compactMap { $0.allegatoFile?.id }))   // 6 dic · FILE
    }

    // MARK: Ponti fuori dal thread principale
    // I callback audio arrivano su altri thread: queste funzioni non sono legate al MainActor.

    nonisolated private static func chiediPermessi() async -> Bool {
        let parlato = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { @Sendable stato in c.resume(returning: stato == .authorized) }
        }
        let microfono = await AVAudioApplication.requestRecordPermission()
        return (parlato || usaAscoltoCloud) && microfono   // sul Mac si trascrive in cloud: basta il microfono
    }

    nonisolated private static func collegaMicrofono(_ input: AVAudioInputNode, a r: SFSpeechAudioBufferRecognitionRequest) throws {
        let formato = input.outputFormat(forBus: 0)
        guard formato.sampleRate > 0, formato.channelCount > 0 else {
            throw NSError(domain: "Jarvis", code: 1, userInfo: [NSLocalizedDescriptionKey: "nessun ingresso audio valido."])
        }
        input.removeTap(onBus: 0)
        nonisolated(unsafe) let richiesta = r
        // 12 nov (P2): anche qui il classificatore dei suoni (risate, sospiri, sussurri del signore; folla, musica, TV)
        let ambiente = AmbienteSonoro.condiviso.nuovaAnalisi(formato: formato)
        input.installTap(onBus: 0, bufferSize: 1024, format: formato) { buffer, quando in
            richiesta.append(buffer)
            Volume.voce.misura(buffer)          // il reattore si gonfia con la voce
            VoceAttiva.condivisa.misura(buffer) // 11 nov: c'è ancora la voce del signore? (la fine frase non dipende solo dalle parole)
            ambiente?.analizza(buffer, posizione: quando.sampleTime)
        }
    }

    nonisolated private static func avviaRiconoscimento(
        _ ric: SFSpeechRecognizer,
        _ r: SFSpeechAudioBufferRecognitionRequest,
        risultato: @escaping @Sendable (String?, Bool, Bool) -> Void
    ) -> SFSpeechRecognitionTask {
        ric.recognitionTask(with: r) { ris, err in
            risultato(ris?.bestTranscription.formattedString, ris?.isFinal ?? false, err != nil)
        }
    }
}

extension Jarvis: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didStart u: AVSpeechUtterance) {
        let chiave = ObjectIdentifier(u)
        Task { @MainActor in self.suonoIniziato(chiave) }      // 11 nov: il primo suono della risposta (voce dell'iPhone)
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        let chiave = ObjectIdentifier(u)
        Task { @MainActor in self.fraseFinita(chiave, detta: true) }
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        let chiave = ObjectIdentifier(u)
        Task { @MainActor in self.fraseFinita(chiave, detta: false) }
    }
}

// MARK: - Voce di JARVIS dal cloud (ElevenLabs tramite il cervello)
// Ogni frase si scarica appena arriva (in parallelo) e si ascolta in ordine. Se una frase non arriva,
// la legge la voce dell'iPhone: JARVIS non resta mai muto.

nonisolated struct VoceRemota: Identifiable, Decodable, Hashable, Sendable {
    let id: String
    let nome: String
    let descrizione: String?
    /// Come si legge in IMPOSTAZIONI: il nome, e la descrizione se c'è.
    var scritta: String {
        if let d = descrizione, !d.isEmpty { return "\(nome) · \(d)" }
        return nome
    }
}

@MainActor
final class VoceCloud: NSObject {
    var finita: ((ObjectIdentifier) -> Void)?
    /// 11 nov: una frase comincia a suonare adesso (per i tempi del turno)
    var iniziaFrase: ((ObjectIdentifier) -> Void)?

    /// L'audio di una frase: intero (dalla cache, o mp3 della voce di riserva) oppure in arrivo a pezzi (streaming).
    private enum Sorgente { case intero(Data), flusso(AudioInArrivo) }
    private struct Pezzo { let frase: AVSpeechUtterance; let audio: Task<Sorgente?, Never> }
    private var flussi: [AudioInArrivo] = []      // gli streaming ancora in corso (da fermare se il signore interrompe)
    private var motore: AVAudioEngine?             // la voce in streaming suona da qui
    private var nodo: AVAudioPlayerNode?
    private var formatoNodo: AVAudioFormat?
    private var spegniMotore: Task<Void, Never>?
    private var coda: [Pezzo] = []
    private var generazione = 0              // cambia a ogni interruzione: i lavori vecchi si fermano da soli
    private var inCorso = false
    private var sospesaFino = Date.distantPast
    private var lettore: AVAudioPlayer?
    private let riserva = AVSpeechSynthesizer()
    private var attesa: CheckedContinuation<Bool, Never>?
    private var attuale: ObjectIdentifier?   // il suono (mp3 o frase di riserva) che sta andando adesso
    private var inDownload = 0               // frasi in scaricamento in questo momento
    private var inFila = 0                   // 22 dic: frasi che aspettano il loro posto (chi arriva dopo non le scavalca)

    private var prontoDa = Date.distantPast   // prima di allora non parte nessun suono (l'audio si sta riassestando)

    // MARK: 14 nov · il signore gli parla sopra (il signore: «una persona interrotta si zittisce e ascolta, con un minimo di sfumatura;
    // farla scendere quasi in dissolvenza non è umano»): JARVIS si ferma in 60 ms e aspetta; se era un attimo riprende dall'inizio della
    // parola su cui si era fermato, con la voce piena in 80 ms, e a volte con «Dicevo…» prima. Prima la voce scendeva al 40% e poi
    // risaliva in tre decimi di secondo, ripartendo a metà sillaba
    private enum Esitazione { case no, ferma, attacco }
    private var esitazione: Esitazione = .no
    private var rampa: Task<Void, Never>?
    private var pausa: Task<Void, Never>?              // la pausa vera, a sfumatura finita
    private var ripresa: Task<Void, Never>?            // «Dicevo…», poi la frase
    private var guardia: Task<Void, Never>?            // se nessuno decide (l'orecchio si è spento), dopo 4 s riprende da solo
    private var lettoreAttacco: AVAudioPlayer?
    private var fermaDa: Date?                 // da quando è fermo ad aspettare
    private var fermoTotale: TimeInterval = 0  // quanto è stato fermo in tutto (la fine di una frase in streaming non si anticipa)
    private var datiLettore: Data?             // l'audio della frase già pronta che sta suonando (per ripartire dall'inizio della parola)
    private var chiaveInSuono: ObjectIdentifier?   // 13.9 (26): la frase che sta per suonare (per i tempi della prima frase)
    private var flussoAttivo = false           // una frase in streaming suona nel motore: la ripresa la fa `suonaFlusso`
    private var riavvolgi: Bool?               // ripresa chiesta a `suonaFlusso` (true: dall'ultima pausa della frase, dopo «Dicevo…»)
    private static let sfumaFerma = 0.06
    private static let sfumaRiprende = 0.08
    private var volumeAdesso: Float { esitazione == .no ? Jarvis.volumeVoce : 0 }
    private var fermoFinora: TimeInterval { fermoTotale + (fermaDa.map { Date().timeIntervalSince($0) } ?? 0) }

    /// Si ferma a metà frase: la voce sfuma in 60 ms (niente «click», niente dissolvenza da computer) e si ferma lì. Lo streaming
    /// continua ad arrivare e resta in fila.
    func esita() {
        switch esitazione {
        case .ferma: return
        case .attacco:                                       // stava dicendo «Dicevo…»: si ferma anche quello
            ripresa?.cancel(); ripresa = nil
            lettoreAttacco?.stop(); lettoreAttacco = nil
            esitazione = .ferma
        case .no:
            esitazione = .ferma
            fermaDa = Date()
            portaVolume(0, in: VoceCloud.sfumaFerma)
            if riserva.isSpeaking, !riserva.isPaused { riserva.pauseSpeaking(at: .word) }
            pausa?.cancel()
            pausa = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(Int(VoceCloud.sfumaFerma * 1000) + 10))
                guard !Task.isCancelled, let self, self.esitazione != .no else { return }
                self.nodo?.pause()
                self.lettore?.pause()
            }
        }
        // l'orecchio decide entro 2,8 s (riprende o lo ascolta); se non decide nessuno, JARVIS non resta mai muto a metà frase
        guardia?.cancel()
        guardia = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, let self, self.esitazione == .ferma else { return }
            self.riprendi()
        }
    }

    /// Riprende dall'inizio della parola su cui si era fermato, con la voce piena in 80 ms. Con `attacco` («Dicevo…», già pronto in
    /// cache: niente attese) prima quello, poi la frase dall'ultima pausa, come chi ritrova il filo.
    func riprendi(attacco: String? = nil) {
        guard esitazione == .ferma else { return }
        pausa?.cancel()
        pausa = nil
        if let attacco, let dati = CacheVoce.leggi(attacco, id: Impostazioni.idVoceCloud), let p = try? AVAudioPlayer(data: dati) {
            esitazione = .attacco
            p.volume = Jarvis.volumeVoce
            lettoreAttacco = p
            Volume.segui(p)
            EcoMac.segui(p)
            if p.play() {
                let dura = p.duration
                ripresa?.cancel()
                ripresa = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(Int(dura * 1000) + 60))
                    guard !Task.isCancelled, let self, self.esitazione == .attacco else { return }
                    self.lettoreAttacco = nil
                    self.riparti(lungo: true)
                }
                return
            }
            lettoreAttacco = nil
        }
        riparti(lungo: false)
    }

    /// La frase riparte: dall'inizio della parola (`lungo`: dall'ultima pausa della frase, dopo «Dicevo…»).
    private func riparti(lungo: Bool) {
        guardia?.cancel()
        guardia = nil
        if let d = fermaDa { fermoTotale += Date().timeIntervalSince(d) }
        fermaDa = nil
        esitazione = .no
        if flussoAttivo { riavvolgi = lungo }                // la frase in streaming la riprende `suonaFlusso`, che sa cosa è già suonato
        if let p = lettore {
            if let dati = datiLettore, let da = VoceCloud.puntoDiRipresa(wav: dati, secondi: p.currentTime, lungo: lungo) { p.currentTime = da }
            p.volume = 0
            p.play()
            p.setVolume(Jarvis.volumeVoce, fadeDuration: VoceCloud.sfumaRiprende)
            Volume.segui(p)                                  // il reattore torna a seguire la voce
            EcoMac.segui(p)
        }
        if riserva.isPaused { riserva.continueSpeaking() }
    }

    /// Il volume della voce che sta suonando, a passi di 10 ms (il lettore delle frasi pronte lo fa da sé).
    private func portaVolume(_ v: Float, in secondi: Double) {
        rampa?.cancel()
        lettore?.setVolume(v, fadeDuration: secondi)
        guard let partenza = nodo?.volume else { return }
        let passi = max(1, Int((secondi / 0.01).rounded()))
        rampa = Task { @MainActor [weak self] in
            for k in 1...passi {
                guard !Task.isCancelled, let n = self?.nodo else { return }
                n.volume = partenza + (v - partenza) * Float(k) / Float(passi)
                try? await Task.sleep(for: .milliseconds(10))
            }
        }
    }

    /// JARVIS tace o ha finito: niente pausa né ripresa rimaste in sospeso.
    private func dimenticaEsitazione() {
        rampa?.cancel()
        rampa = nil
        pausa?.cancel()
        pausa = nil
        ripresa?.cancel()
        ripresa = nil
        guardia?.cancel()
        guardia = nil
        lettoreAttacco?.stop()
        lettoreAttacco = nil
        riavvolgi = nil
        esitazione = .no
        if let d = fermaDa { fermoTotale += Date().timeIntervalSince(d) }
        fermaDa = nil
    }

    /// 14 nov: da dove riprendere una frase fermata al campione `campione` (PCM 16 bit, a partire dal byte `da`). Senza «Dicevo…»:
    /// dall'inizio della parola, cioè il tratto silenzioso più recente dell'ultimo mezzo secondo (fra due parole la voce cala). Con
    /// «Dicevo…» (`lungo`): dall'ultima pausa vera della frase (una virgola, un respiro: almeno 0,12 s di silenzio negli ultimi 2,5 s),
    /// o da capo se la frase è appena cominciata.
    nonisolated static func puntoDiRipresa(pcm: Data, da inizioByte: Int = 0, campione: Int, hz: Double, lungo: Bool) -> Int {
        let tot = max(0, (pcm.count - inizioByte) / 2)
        let fino = min(max(0, campione), tot)
        let passo = max(1, Int(hz * 0.01))                   // tratti da 10 ms
        guard fino > passo * 6 else { return 0 }
        let da = max(0, fino - Int(hz * (lungo ? 2.5 : 0.6)))
        var livelli: [Float] = []
        livelli.reserveCapacity((fino - da) / passo + 1)
        pcm.withUnsafeBytes { raw in
            var k = da
            while k + passo <= fino {
                var somma: Float = 0
                for i in k..<(k + passo) {
                    let v = Float(Int16(littleEndian: raw.loadUnaligned(fromByteOffset: inizioByte + i * 2, as: Int16.self))) / 32768
                    somma += v * v
                }
                livelli.append(10 * log10(max(somma / Float(passo), 1e-10)))
                k += passo
            }
        }
        guard livelli.count >= 6 else { return max(0, fino - Int(hz * 0.2)) }
        let ordinati = livelli.sorted()
        let voce = ordinati[min(ordinati.count - 1, Int(Float(ordinati.count) * 0.9))]   // il livello della voce in questo tratto
        let margine = Int(hz * 0.03)
        if lungo {
            // l'ultima pausa vera prima del taglio (12 tratti di fila 25 dB sotto la voce): si riparte dove ricomincia la voce
            var fila = 0
            var j = livelli.count - 6                        // le ultime parole no: almeno 50 ms prima del taglio
            while j >= 0 {
                if livelli[j] < voce - 25 { fila += 1 } else {
                    if fila >= 12 { return max(0, da + (j + 1 + fila) * passo - margine) }
                    fila = 0
                }
                j -= 1
            }
            if fila >= 12 { return max(0, da + fila * passo - margine) }
            if da == 0 { return 0 }                         // la frase è appena cominciata: da capo
        }
        // l'inizio della parola: il tratto più recente fra 0,6 e 0,04 s prima del taglio che sta 18 dB sotto la voce; se la voce non
        // cala mai abbastanza, il tratto più basso
        let fine = livelli.count - 4
        let inizio = max(0, livelli.count - 60)
        guard fine > inizio else { return max(0, fino - Int(hz * 0.2)) }
        if let j = stride(from: fine - 1, through: inizio, by: -1).first(where: { livelli[$0] < voce - 18 }) {
            return da + j * passo
        }
        let j = (inizio..<fine).min { livelli[$0] < livelli[$1] } ?? inizio
        return da + j * passo
    }

    /// Lo stesso, per una frase già pronta in cache (WAV a 16 bit mono, come la salva `AudioInArrivo`); nil se non è un WAV così.
    nonisolated static func puntoDiRipresa(wav: Data, secondi: TimeInterval, lungo: Bool) -> TimeInterval? {
        guard wav.count > 44 else { return nil }
        let intestazione: (riff: UInt32, wave: UInt32, canali: UInt16, hz: UInt32, bit: UInt16, dati: UInt32) = wav.withUnsafeBytes { r in
            (riff: r.loadUnaligned(fromByteOffset: 0, as: UInt32.self), wave: r.loadUnaligned(fromByteOffset: 8, as: UInt32.self),
             canali: UInt16(littleEndian: r.loadUnaligned(fromByteOffset: 22, as: UInt16.self)),
             hz: UInt32(littleEndian: r.loadUnaligned(fromByteOffset: 24, as: UInt32.self)),
             bit: UInt16(littleEndian: r.loadUnaligned(fromByteOffset: 34, as: UInt16.self)),
             dati: r.loadUnaligned(fromByteOffset: 36, as: UInt32.self))
        }
        // «RIFF», «WAVE», «data» come byte (little endian: 0x46464952, 0x45564157, 0x61746164)
        guard intestazione.riff == 0x4646_4952, intestazione.wave == 0x4556_4157, intestazione.dati == 0x6174_6164,
              intestazione.canali == 1, intestazione.bit == 16, intestazione.hz > 0 else { return nil }
        let hz = Double(intestazione.hz)
        let c = puntoDiRipresa(pcm: wav, da: 44, campione: Int(secondi * hz), hz: hz, lungo: lungo)
        return Double(c) / hz
    }

    /// La prossima frase parte non prima di fra `secondi`.
    func partiDopo(_ secondi: TimeInterval) { prontoDa = Date().addingTimeInterval(secondi) }

    /// Falso per qualche minuto se il cervello dice che la voce cloud non è configurata.
    var disponibile: Bool { Date() >= sospesaFino }

    /// 2 dic: l'avviso di iOS quando cambia l'uscita audio (cuffie infilate o tolte)
    private var osservaUscita: NSObjectProtocol?
    /// 2 dic: l'uscita è cambiata mentre una frase suonava: `suonaFlusso` riaccende il motore sull'uscita nuova
    private var uscitaCambiata = false

    override init() {
        super.init()
        riserva.delegate = self
        // 2 dic (il signore: «se stacco le cuffie la voce continua ad andare in cuffia, se le infilo mentre parli non ci vai»): il
        // motore della voce restava agganciato all'uscita di prima finché non si riaccendeva da solo. Ora, quando iOS cambia uscita
        // per delle cuffie infilate o tolte, la frase che suona riparte dall'inizio della parola sull'uscita nuova; fra una frase e
        // l'altra il motore si spegne e la frase dopo lo riaccende già sull'uscita giusta
        osservaUscita = NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] n in
            let motivo = (n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
            guard motivo == .newDeviceAvailable || motivo == .oldDeviceUnavailable else { return }
            let io = self
            Task { @MainActor in io?.cambiaUscita() }
        }
    }

    /// 2 dic: cuffie infilate o tolte. Mentre una frase suona in streaming la riprende dall'inizio della parola sull'uscita nuova
    /// (la ripresa di quando il signore gli parla sopra, `riavvolgi`); altrimenti spegne il motore, che la frase dopo riaccende.
    private func cambiaUscita() {
        TempiVoce.segna("ms_uscita_cambiata")
        guard let m = motore else { return }
        if flussoAttivo {
            uscitaCambiata = true
            if riavvolgi == nil { riavvolgi = false }
        } else if m.isRunning {
            m.stop()
        }
    }

    /// 12 nov (E1): le frasi della risposta anticipata in preparazione (testo → scaricamento in corso).
    private var preparazioni: [String: Task<Void, Never>] = [:]

    /// 12 nov (E1): scarica in sottofondo la voce di una frase e la mette in cache, senza suonarla.
    func preparaUna(_ testo: String) {
        let id = Impostazioni.idVoceCloud
        let token = Portachiavi.leggi()
        guard preparazioni[testo] == nil, CacheVoce.leggi(testo, id: id) == nil,
              let url = URL(string: Impostazioni.indirizzo), !token.isEmpty else { return }
        let scarico = Task { () async -> Void in
            let (dati, _) = await VoceCloud.scarica(testo, id: id, url: url, token: token)
            if let dati { CacheVoce.salva(dati, testo: testo, id: id) }
        }
        preparazioni[testo] = scarico
        Task { [weak self] in
            await scarico.value
            try? await Task.sleep(for: .seconds(20))
            self?.preparazioni[testo] = nil
        }
    }

    /// La richiesta della voce di una frase, in streaming: la voce comincia mentre ElevenLabs sta ancora generando il resto della frase.
    private func chiediVoce(_ testo: String, id: String, url: URL, token: String, prima: String?, per k: ObjectIdentifier) -> AudioInArrivo {
        inDownload += 1
        TempiVoce.segna("ms_voce_chiesta", per: k)
        let a = VoceCloud.avviaFlusso(testo, id: id, url: url, token: token, prima: prima)
        flussi.append(a)
        Task { @MainActor [weak self] in
            await a.attendiFine()
            guard let self else { return }
            self.inDownload -= 1
            self.flussi.removeAll { $0 === a }
            if let codice = a.codiceErrore, codice == 503 || codice == 401 { self.sospesaFino = Date().addingTimeInterval(300) }
            if prima == nil, let d = a.perCache() { CacheVoce.salva(d, testo: testo, id: id) }   // la prossima volta parte dalla cache
        }
        return a
    }

    /// `prima`: le frasi già dette della stessa risposta (punto 4). Con `prima` la frase non passa dalla cache:
    /// l'intonazione dipende da quello che la precede, quindi la cache resta per le frasi dette da sole.
    func accoda(_ u: AVSpeechUtterance, prima: String? = nil) {
        let testo = u.speechString
        let token = Portachiavi.leggi()
        let id = Impostazioni.idVoceCloud
        let url = URL(string: Impostazioni.indirizzo)
        let k = ObjectIdentifier(u)                                    // 13.9 (26): per i tempi della prima frase
        // 22 dic (debug, 192 risposte misurate): la richiesta della voce partiva solo dopo l'accensione del microfono con cui JARVIS sente
        // se lui gli parla sopra (0,4 s col thread principale fermo, a ogni risposta). Se la frase non è già pronta (in preparazione o in
        // cache) e c'è posto, parte adesso, e la voce arriva mentre il microfono si accende
        let inPreparazione = prima == nil && preparazioni[testo] != nil
        let inCache: Data? = prima == nil && !inPreparazione ? CacheVoce.leggi(testo, id: id) : nil
        var subito: AudioInArrivo?
        if let url, !inPreparazione, inCache == nil, inDownload < 2, inFila == 0 {
            subito = chiediVoce(testo, id: id, url: url, token: token, prima: prima, per: k)
        }
        let avviato = subito, inAttesa = subito == nil && inCache == nil
        if inAttesa { inFila += 1 }
        let audio = Task { [weak self] () async -> Sorgente? in
            guard let self else { return nil }
            var inFilaQui = inAttesa
            defer { if inFilaQui { self.inFila -= 1 } }
            guard let url else { return nil }
            TempiVoce.segna("ms_voce_coda", per: k)
            if let inCache { TempiVoce.segna("ms_voce_cache", per: k); return .intero(inCache) }
            let a: AudioInArrivo
            if let avviato { a = avviato } else {
                // 12 nov (E1): la prima frase della risposta anticipata si stava già preparando: si aspetta quella, non se ne chiede un'altra
                if prima == nil, let inArrivo = self.preparazioni[testo] { await inArrivo.value; TempiVoce.segna("ms_voce_preparata", per: k) }
                // le frasi già dette una volta sono in cache: partono subito, senza rete e senza consumare credito
                if prima == nil, let pronta = CacheVoce.leggi(testo, id: id) { TempiVoce.segna("ms_voce_cache", per: k); return .intero(pronta) }
                // al massimo 2 frasi scaricate insieme: ElevenLabs ne accetta poche in parallelo,
                // e se si esagera alcune frasi tornano con la voce dell'iPhone (voce che cambia a metà)
                while self.inDownload >= 2 && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(60)) }
                if Task.isCancelled { return nil }
                a = self.chiediVoce(testo, id: id, url: url, token: token, prima: prima, per: k)
                inFilaQui = false
                self.inFila -= 1
            }
            let inizioVoce = await a.attendiInizio()
            TempiVoce.segna("ms_voce_risposta", per: k)
            switch inizioVoce {
            case .pcm: return .flusso(a)
            case .intero:
                await a.attendiFine()
                if Task.isCancelled { return nil }
                return a.riuscito ? .intero(a.tutto) : nil
            default: return nil
            }
        }
        coda.append(Pezzo(frase: u, audio: audio))
        if !inCorso {
            inCorso = true
            let g = generazione
            Task { await self.ciclo(g) }
        }
    }

    /// Scarica in sottofondo le frasi fisse non ancora in cache (frasi ponte, annunci): la prima volta che servono sono già pronte.
    func prepara(_ frasi: [String]) {
        let token = Portachiavi.leggi()
        let id = Impostazioni.idVoceCloud
        guard let url = URL(string: Impostazioni.indirizzo), !token.isEmpty else { return }
        let mancanti = frasi.filter { CacheVoce.leggi($0, id: id) == nil }
        guard !mancanti.isEmpty else { return }
        Task.detached(priority: .utility) {
            for f in mancanti {
                let (dati, _) = await VoceCloud.scarica(f, id: id, url: url, token: token)
                if let dati { CacheVoce.salva(dati, testo: f, id: id) }
                try? await Task.sleep(for: .milliseconds(400))   // una alla volta, senza intralciare la voce vera
            }
        }
    }

    func ferma() {
        generazione += 1
        dimenticaEsitazione()                        // 13 nov
        flussoAttivo = false                         // 14 nov: la frase in streaming di prima non c'è più
        coda.forEach { $0.audio.cancel() }
        coda.removeAll()
        flussi.forEach { $0.annulla() }
        nodo?.stop()
        lettore?.stop()
        lettore = nil
        riserva.stopSpeaking(at: .immediate)
        rilascia(false)
        inCorso = false
    }

    private func ciclo(_ g: Int) async {
        while g == generazione, !coda.isEmpty {
            let p = coda.removeFirst()
            let sorgente = await p.audio.value
            guard g == generazione else { return }
            let manca = prontoDa.timeIntervalSinceNow
            if manca > 0 { try? await Task.sleep(for: .milliseconds(Int(manca * 1000))) }
            // 13 nov: fermo ad aspettare il signore (fra una frase e l'altra): la frase dopo parte solo quando riprende
            while g == generazione, esitazione != .no { try? await Task.sleep(for: .milliseconds(30)) }
            guard g == generazione else { return }
            chiaveInSuono = ObjectIdentifier(p.frase)                // 13.9 (26)
            TempiVoce.segna("ms_voce_pronta", per: chiaveInSuono)
            iniziaFrase?(ObjectIdentifier(p.frase))
            var detta = false
            switch sorgente {
            case .intero(let dati)?: detta = await suona(dati)
            case .flusso(let a)?: detta = await suonaFlusso(a, g)
            case nil: break
            }
            guard g == generazione else { return }
            if !detta {
                _ = await leggiConRiserva(p.frase)
                guard g == generazione else { return }
            }
            finita?(ObjectIdentifier(p.frase))
        }
        if g == generazione {
            inCorso = false
            dimenticaEsitazione()                    // 13 nov: la prossima risposta parte con la voce piena
            // finito di parlare: fra poco si spegne anche il motore dello streaming (l'audio torna libero)
            spegniMotore?.cancel()
            spegniMotore = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(2))
                guard let self, !Task.isCancelled, !self.inCorso else { return }
                self.nodo?.stop()
                self.motore?.stop()
            }
        }
    }

    /// Prepara (o riprende) il motore che suona l'audio in streaming.
    private func preparaMotore(_ frequenza: Double) -> (AVAudioEngine, AVAudioPlayerNode, AVAudioFormat)? {
        spegniMotore?.cancel()
        guard let formato = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: frequenza, channels: 1, interleaved: false) else { return nil }
        if motore == nil || formatoNodo?.sampleRate != frequenza {
            motore?.stop()
            let m = AVAudioEngine()
            let n = AVAudioPlayerNode()
            m.attach(n)
            m.connect(n, to: m.mainMixerNode, format: formato)
            VoceCloud.seguiVolume(m)
            motore = m; nodo = n; formatoNodo = formato
        }
        guard let m = motore, let n = nodo else { return nil }
        if !m.isRunning {
            m.prepare()
            guard (try? m.start()) != nil else { return nil }
        }
        n.volume = volumeAdesso                        // «sbatti»: sottovoce; 14 nov: zero se è fermo per il signore
        if !n.isPlaying, esitazione == .no { n.play() }
        return (m, n, formato)
    }

    /// Suona una frase mentre arriva: parte appena c'è un filo di anticipo (0,2 s) e continua finché ElevenLabs la finisce.
    private func suonaFlusso(_ a: AudioInArrivo, _ g: Int) async -> Bool {
        guard case .pcm(let frequenza) = a.stato else { return false }
        let anticipo = Int(frequenza * 2 * 0.2)               // byte: 16 bit per campione
        let limite = Date().addingTimeInterval(10)
        while g == generazione, !a.finito, a.quanti < anticipo, Date() < limite {
            try? await Task.sleep(for: .milliseconds(20))
        }
        guard g == generazione else { return true }
        guard a.quanti >= 2, let pronto = preparaMotore(frequenza) else { return false }
        TempiVoce.segna("ms_suono_vero", per: chiaveInSuono)       // 13.9 (26): il motore suona (il primo pezzo segue subito)
        if UIApplication.shared.applicationState != .active { TempiVoce.segna("ms_voce_fuori") }   // 2 dic: misura, parla fuori dall'app
        let (m, n, formato) = pronto
        flussoAttivo = true
        defer { if g == generazione { flussoAttivo = false } }
        var suonati = Contatore()
        var fatti: [Int] = [0]                                // 14 nov: campioni programmati fino a ogni pezzo (quanto è già suonato)
        var letti = 0, programmati = 0
        var campioni = 0
        var inizio = Date()
        var fermoPrima = fermoFinora                          // 13 nov: il tempo fermo ad aspettare non conta per la fine della frase
        var ripartenze = 0
        var riparte = false
        while g == generazione {
            // 14 nov: si era fermato per il signore e ora riprende. Quello che restava in fila si toglie e la frase si riprogramma
            // dall'inizio della parola su cui si era fermato (o dall'ultima pausa, dopo «Dicevo…»): la voce torna in 80 ms
            if let lungo = riavvolgi, esitazione == .no {
                riavvolgi = nil
                let suonato = fatti[min(suonati.valore, fatti.count - 1)]
                let da = VoceCloud.puntoDiRipresa(pcm: a.tutto, campione: suonato, hz: frequenza, lungo: lungo)
                // 2 dic: cuffie infilate o tolte: il motore si spegne qui (il punto di ripresa è già preso) e si riaccende più sotto,
                // agganciato all'uscita nuova
                if uscitaCambiata { uscitaCambiata = false; m.stop() }
                n.stop()                                       // i pezzi in fila si tolgono (i loro avvisi vanno al contatore vecchio)
                suonati = Contatore()
                fatti = [0]
                programmati = 0
                campioni = 0
                letti = da * 2
                inizio = Date()
                fermoPrima = fermoFinora
                riparte = true
            }
            let (nuovi, finito) = a.leggi(da: letti)
            let utili = nuovi.count & ~1
            if utili > 0, let b = VoceCloud.buffer(nuovi.prefix(utili), formato) {
                VoceCloud.programma(n, b, suonati)
                programmati += 1
                campioni += Int(b.frameLength)
                fatti.append(campioni)
                letti += utili
            }
            if riparte, m.isRunning {
                riparte = false
                n.volume = 0
                n.play()
                portaVolume(Jarvis.volumeVoce, in: VoceCloud.sfumaRiprende)
            }
            if !m.isRunning {                                   // l'audio dell'iPhone si è riassestato: riparto
                // 11 nov (#16, JARVIS muto uscendo dall'app mentre parla): iOS può fermare il motore della voce quando l'audio si
                // riorganizza (uscita dall'app, cuffie, il microfono dell'orecchio). Prima si riprovava senza riattivare l'audio e,
                // se non ripartiva, la frase restava muta fino in fondo. Ora: audio riattivato, motore riacceso; se proprio non
                // riparte, la frase la dice la voce dell'iPhone (JARVIS non resta mai muto)
                TempiVoce.segna("ms_motore_ripartito")         // 2 dic: misura (voce sparita uscendo dall'app, cuffie)
                try? AVAudioSession.sharedInstance().setActive(true)
                m.prepare()
                if (try? m.start()) != nil { if esitazione == .no { n.play() } } else {
                    ripartenze += 1
                    if ripartenze >= 3 { return false }
                }
            }
            if finito && a.quanti - letti < 2 {
                // tutto programmato: aspetto che finisca di suonare (con un tetto, se l'audio si fosse inceppato)
                let durata = Double(campioni) / frequenza
                if suonati.valore >= programmati || Date().timeIntervalSince(inizio) - (fermoFinora - fermoPrima) > durata + 1.5 { break }
            }
            try? await Task.sleep(for: .milliseconds(25))
        }
        return true
    }

    nonisolated private static func seguiVolume(_ m: AVAudioEngine) {
        m.mainMixerNode.installTap(onBus: 0, bufferSize: 1024, format: nil) { b, _ in
            Volume.voce.misura(b)                       // il reattore segue la voce
            // difetto 2: sul Mac quanto forte esce, per riconoscere la sua eco; 13 nov (punto 1): anche sull'iPhone, per sentire
            // quando il signore gli parla sopra (la sua voce sopra quella che esce, non sopra un valore fisso)
            EcoMac.condivisa.misura(b)
        }
    }

    nonisolated private static func programma(_ n: AVAudioPlayerNode, _ b: AVAudioPCMBuffer, _ c: Contatore) {
        n.scheduleBuffer(b, completionCallbackType: .dataPlayedBack) { _ in c.aggiungi() }
    }

    /// PCM 16 bit little-endian → campioni float per il motore audio.
    nonisolated private static func buffer(_ d: Data, _ formato: AVAudioFormat) -> AVAudioPCMBuffer? {
        let quanti = d.count / 2
        guard quanti > 0, let b = AVAudioPCMBuffer(pcmFormat: formato, frameCapacity: AVAudioFrameCount(quanti)),
              let dst = b.floatChannelData?[0] else { return nil }
        b.frameLength = AVAudioFrameCount(quanti)
        d.withUnsafeBytes { raw in
            for i in 0..<quanti { dst[i] = Float(Int16(littleEndian: raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self))) / 32768 }
        }
        return b
    }

    /// Avvia lo streaming di una frase: la richiesta parte subito, l'audio si accumula in `AudioInArrivo` mentre arriva.
    nonisolated static func avviaFlusso(_ testo: String, id: String, url: URL, token: String, prima: String? = nil) -> AudioInArrivo {
        let a = AudioInArrivo()
        let lavoro = Task.detached(priority: .userInitiated) {
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.timeoutInterval = 15
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue(token, forHTTPHeaderField: "x-jarvis-token")
            var corpo: [String: Any] = ["voce": testo, "flusso": true]
            if !id.isEmpty { corpo["id_voce"] = id }
            if let prima, !prima.isEmpty { corpo["prima"] = prima }   // punto 4: l'intonazione continua dalla frase prima
            req.httpBody = try? JSONSerialization.data(withJSONObject: corpo)
            do {
                let (byte, r) = try await URLSession.shared.bytes(for: req)
                let http = r as? HTTPURLResponse
                let codice = http?.statusCode ?? 0
                let tipo = http?.value(forHTTPHeaderField: "Content-Type") ?? ""
                guard codice == 200, tipo.contains("audio") else { a.inizia(.errore(codice)); a.chiudi(ok: false); return }
                if tipo.contains("pcm") {
                    let frequenza = tipo.range(of: #"rate=(\d+)"#, options: .regularExpression)
                        .flatMap { Double(tipo[$0].dropFirst(5)) } ?? 24_000
                    a.inizia(.pcm(frequenza))
                } else {
                    a.inizia(.intero)                        // voce di riserva (mp3): arriva intera
                }
                var pezzo = Data()
                pezzo.reserveCapacity(4800)
                for try await x in byte {
                    pezzo.append(x)
                    if pezzo.count >= 4800 { a.aggiungi(pezzo); pezzo.removeAll(keepingCapacity: true) }   // 0,1 s di voce
                }
                if !pezzo.isEmpty { a.aggiungi(pezzo) }
                a.chiudi(ok: true)
            } catch {
                a.inizia(.errore(0))
                a.chiudi(ok: false)
            }
        }
        a.lavoro = lavoro
        return a
    }

    private func suona(_ dati: Data) async -> Bool {
        guard let p = try? AVAudioPlayer(data: dati) else { return false }
        p.delegate = self
        p.volume = volumeAdesso                        // sottovoce anche per le frasi già pronte
        lettore = p
        datiLettore = dati                              // 14 nov: per ripartire dall'inizio della parola se lui lo ferma
        Volume.segui(p)
        EcoMac.segui(p)                                 // difetto 2 (Mac) e 13 nov punto 1 (iPhone): quanto forte esce la sua voce
        return await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            attesa = c
            attuale = ObjectIdentifier(p)
            if !p.play() { rilascia(false) } else { TempiVoce.segna("ms_suono_vero", per: chiaveInSuono) }   // 13.9 (26)
        }
    }

    private func leggiConRiserva(_ u: AVSpeechUtterance) async -> Bool {
        // la voce dell'iPhone non sa dire i toni («[whispers]»): li salta
        let pulita = TagVoce.togli(u.speechString)
        if pulita.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        let frase: AVSpeechUtterance
        if pulita == u.speechString { frase = u } else {
            frase = AVSpeechUtterance(string: pulita)
            frase.voice = u.voice
            frase.rate = u.rate
            frase.volume = u.volume
        }
        return await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            attesa = c
            attuale = ObjectIdentifier(frase)
            riserva.speak(frase)
        }
    }

    fileprivate func chiudi(_ id: ObjectIdentifier, _ ok: Bool) {
        guard id == attuale else { return }  // segnale di un suono già interrotto
        rilascia(ok)
    }

    private func rilascia(_ ok: Bool) {
        let c = attesa
        attesa = nil
        attuale = nil
        lettore = nil
        datiLettore = nil
        c?.resume(returning: ok)
    }

    nonisolated static func scarica(_ testo: String, id: String, url: URL, token: String) async -> (Data?, Int) {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15                 // il cervello può riprovare con ElevenLabs: diamogli tempo
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(token, forHTTPHeaderField: "x-jarvis-token")
        var corpo: [String: Any] = ["voce": testo]
        if !id.isEmpty { corpo["id_voce"] = id }
        req.httpBody = try? JSONSerialization.data(withJSONObject: corpo)
        do {
            let (d, r) = try await URLSession.shared.data(for: req)
            let http = r as? HTTPURLResponse
            let codice = http?.statusCode ?? 0
            let tipo = http?.value(forHTTPHeaderField: "Content-Type") ?? ""
            return (codice == 200 && tipo.contains("audio") && !d.isEmpty) ? (d, 200) : (nil, codice)
        } catch {
            return (nil, 0)
        }
    }

    /// Le voci dell'account ElevenLabs, per sceglierle nelle impostazioni. nil = voce cloud non configurata o non raggiungibile.
    static func elencoVoci() async -> [VoceRemota]? {
        guard let url = URL(string: Impostazioni.indirizzo) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(Portachiavi.leggi(), forHTTPHeaderField: "x-jarvis-token")
        req.httpBody = Data(#"{"voci":true}"#.utf8)
        struct Risposta: Decodable { let attiva: Bool; let voci: [VoceRemota] }
        guard let (d, _) = try? await URLSession.shared.data(for: req),
              let r = try? JSONDecoder().decode(Risposta.self, from: d), r.attiva else { return nil }
        return r.voci
    }
}

/// L'audio di una frase in streaming: cresce mentre arriva; chi suona lo legge a pezzi.
nonisolated final class AudioInArrivo: @unchecked Sendable {
    enum Stato { case attesa, pcm(Double), intero, errore(Int) }
    private let lock = NSLock()
    private var _stato = Stato.attesa
    private var dati = Data()
    private var _finito = false
    private var _riuscito = false
    private var _lavoro: Task<Void, Never>?

    var lavoro: Task<Void, Never>? {
        get { lock.lock(); defer { lock.unlock() }; return _lavoro }
        set { lock.lock(); _lavoro = newValue; lock.unlock() }
    }
    var stato: Stato { lock.lock(); defer { lock.unlock() }; return _stato }
    var finito: Bool { lock.lock(); defer { lock.unlock() }; return _finito }
    var riuscito: Bool { lock.lock(); defer { lock.unlock() }; return _riuscito }
    var quanti: Int { lock.lock(); defer { lock.unlock() }; return dati.count }
    var tutto: Data { lock.lock(); defer { lock.unlock() }; return dati }
    var codiceErrore: Int? { if case .errore(let c) = stato { return c }; return nil }

    func inizia(_ s: Stato) {
        lock.lock()
        if case .attesa = _stato { _stato = s }
        lock.unlock()
    }
    func aggiungi(_ d: Data) { lock.lock(); dati.append(d); lock.unlock() }
    func chiudi(ok: Bool) {
        lock.lock()
        if case .attesa = _stato { _stato = .errore(0) }
        _riuscito = ok && !dati.isEmpty
        _finito = true
        lock.unlock()
    }
    func annulla() { lavoro?.cancel() }

    /// I byte arrivati dopo `da`, e se la frase è finita.
    func leggi(da: Int) -> (Data, Bool) {
        lock.lock(); defer { lock.unlock() }
        return (da < dati.count ? dati.subdata(in: da..<dati.count) : Data(), _finito)
    }

    func attendiInizio() async -> Stato {
        while true {
            let s = stato
            if case .attesa = s, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(15)); continue }
            return s
        }
    }

    func attendiFine() async {
        while !finito && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(50)) }
    }

    /// Da salvare in cache, se è arrivata tutta: il PCM diventa un WAV (lo legge AVAudioPlayer come gli mp3).
    func perCache() -> Data? {
        guard riuscito else { return nil }
        switch stato {
        case .intero: return tutto
        case .pcm(let f): return AudioInArrivo.wav(tutto, frequenza: Int(f))
        default: return nil
        }
    }

    static func wav(_ pcm: Data, frequenza: Int) -> Data {
        var d = Data()
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        d.append(contentsOf: Array("RIFF".utf8)); u32(UInt32(36 + pcm.count))
        d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1)
        u32(UInt32(frequenza)); u32(UInt32(frequenza * 2)); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(UInt32(pcm.count))
        d.append(pcm)
        return d
    }
}

/// Un contatore da usare dal thread audio.
nonisolated final class Contatore: @unchecked Sendable {
    private let lock = NSLock()
    private var n = 0
    func aggiungi() { lock.lock(); n += 1; lock.unlock() }
    var valore: Int { lock.lock(); defer { lock.unlock() }; return n }
}

/// La cache delle frasi già pronunciate: un file audio per frase (e per voce), nella cartella Caches dell'app.
/// Le frasi che JARVIS ripete (ponti, conferme, annunci) partono all'istante; iOS può svuotare la cartella se serve spazio.
nonisolated enum CacheVoce {
    private static let cartella: URL? = {
        guard let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let c = base.appendingPathComponent("voce-jarvis", isDirectory: true)
        try? FileManager.default.createDirectory(at: c, withIntermediateDirectories: true)
        return c
    }()
    private static let massimoFile = 400

    private static func file(_ testo: String, id: String) -> URL? {
        // «vocePredefinitaCloud» arriva dal cervello all'avvio: voce, e con il modello fisso «voce·modello» (24 ott). Entra nella
        // chiave anche quando il signore ha scelto una voce, così al cambio di modello (v4 Turbo) le frasi si rifanno con la voce nuova
        let predefinita = UserDefaults.standard.string(forKey: "vocePredefinitaCloud") ?? ""
        let voce = id.isEmpty ? predefinita : "\(id)|\(predefinita)"
        let chiave = "\(voce)|\(testo.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())"
        let hash = SHA256.hash(data: Data(chiave.utf8)).map { String(format: "%02x", $0) }.joined()
        return cartella?.appendingPathComponent(hash + ".mp3")
    }

    static func leggi(_ testo: String, id: String) -> Data? {
        guard let f = file(testo, id: id), let d = try? Data(contentsOf: f), d.count > 200 else { return nil }
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: f.path)   // usata ora: resta tra le recenti
        return d
    }

    static func salva(_ dati: Data, testo: String, id: String) {
        guard let f = file(testo, id: id), testo.count <= 300 else { return }   // le frasi lunghe non si ripetono mai uguali
        try? dati.write(to: f, options: .atomic)
        potatura()
    }

    /// Se i file sono troppi, via i meno usati di recente.
    private static func potatura() {
        guard let c = cartella,
              let elenco = try? FileManager.default.contentsOfDirectory(at: c, includingPropertiesForKeys: [.contentModificationDateKey]),
              elenco.count > massimoFile else { return }
        let ordinati = elenco.sorted {
            let a = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let b = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return a < b
        }
        for f in ordinati.prefix(elenco.count - massimoFile) { try? FileManager.default.removeItem(at: f) }
    }
}

extension VoceCloud: AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully ok: Bool) {
        let id = ObjectIdentifier(p)
        Task { @MainActor in self.chiudi(id, ok) }
    }
    nonisolated func audioPlayerDecodeErrorDidOccur(_ p: AVAudioPlayer, error: (any Error)?) {
        let id = ObjectIdentifier(p)
        Task { @MainActor in self.chiudi(id, false) }
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        let id = ObjectIdentifier(u)
        Task { @MainActor in self.chiudi(id, true) }
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        let id = ObjectIdentifier(u)
        Task { @MainActor in self.chiudi(id, true) }
    }
}

// MARK: - 11 nov · Risposta anticipata, finestra della conversazione, tempi del turno (analisi del dialogo, approvata dal signore)

extension Jarvis {

    /// La risposta preparata durante la pausa del signore. I pezzi arrivano e restano da parte finché il signore non ha davvero
    /// finito (allora si adotta e si dicono subito); se riprende a parlare, si butta e il cervello si ferma (linea chiusa).
    final class Anticipo {
        enum Evento { case testo(String), stato(String?), immagini(Any?) }
        let messaggio: Messaggio                 // la frase del signore come l'ha vista il cervello
        let ultimoPrima: UUID?                    // l'ultimo messaggio della chat quando è partito
        let idRisposta = UUID()
        var eventi: [Evento] = []
        var adottato = false
        var compito: Task<Void, Never>?
        var lavoroFine: Any?                       // il lavoro del cervello a risposta finita (per i ricordi, se si adotta)
        var voceFatta = false                      // 12 nov (E1): l'audio della prima frase è già in preparazione
        var ponte: String?                         // 12 nov (P4): la frase d'attesa preparata dal cervello per questa risposta
        var dopoAspetto = false                    // 12 nov (P6): chiede il pezzo che manca (o risponde): niente frase d'attesa
        fileprivate var esito: Esito?
        private var finito = false
        private var attese: [CheckedContinuation<Void, Never>] = []

        init(messaggio: Messaggio, ultimoPrima: UUID?) {
            self.messaggio = messaggio
            self.ultimoPrima = ultimoPrima
        }

        /// È la stessa frase, detta nello stesso punto della conversazione e con le stesse note?
        func vale(per m: Messaggio, dopo ultimo: UUID?) -> Bool {
            Jarvis.normaAnticipo(m.testo) == Jarvis.normaAnticipo(messaggio.testo) && m.seguito == messaggio.seguito
                && m.interruzione == nil && m.aggiunta != true && m.nascosto == nil && ultimo == ultimoPrima
        }

        fileprivate func chiudi(_ e: Esito?) {
            esito = e
            finito = true
            attese.forEach { $0.resume() }
            attese.removeAll()
        }

        /// L'esito della sua richiesta (nil: non è arrivata in fondo).
        fileprivate func esitoFinale() async -> Esito? {
            if !finito { await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in attese.append(c) } }
            return esito
        }
    }

    /// La frase come si confronta: minuscole, senza punteggiatura né spazi doppi («Che ore sono?» = «che ore sono»).
    nonisolated static func normaAnticipo(_ t: String) -> String {
        t.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// Acceso? (iPhone; sul Mac la frase si trascrive in cloud a frase finita: lì non serve). Spento per 10 minuti se il cervello
    /// ha risposto «no_anticipo» (il suo interruttore d'emergenza, ANTICIPO=off).
    private var anticipoAcceso: Bool {
        !Jarvis.usaAscoltoCloud && !Impostazioni.muto && Date() >= anticipoSpentoFino
            && UserDefaults.standard.object(forKey: "rispostaAnticipata") as? Bool ?? true
    }

    /// A ogni parola nuova: fra 0,35 s di silenzio (parole e voce) si prova a preparare la risposta. Se il signore ha ripreso a
    /// parlare e la frase è cambiata, la risposta preparata prima si butta.
    /// 14 nov (tempi del 13 nov: la risposta anticipata partiva 1,2–1,6 s dopo la fine della sua voce, quindi il primo suono arrivava
    /// dopo 2,5–3,8 s): il riconoscimento ritocca la trascrizione anche quando lui ha già smesso (punteggiatura, maiuscole) e ogni ritocco
    /// faceva ripartire il conto da capo. Ora, se le parole sono le stesse, il conto non riparte; e il conto è di 0,35 s (prima 0,45):
    /// il silenzio vero lo controlla comunque `provaAnticipo`.
    fileprivate func programmaAnticipo(_ testo: String) {
        let norma = Jarvis.normaAnticipo(Jarvis.fraseAnticipabile(testo))
        if norma == normaProgrammata, timerAnticipo?.isValid == true { return }
        normaProgrammata = norma
        timerAnticipo?.invalidate()
        guard anticipoAcceso, fase == .ascolto, !(richiamo.sveglio && richiamo.perRecupero) else { return }   // 12.0 (10)
        // 12 nov: il confronto con la frase come la vede il cervello (senza «allora», «senti», «ok» davanti): prima «allora gli ho detto
        // che» non era mai uguale a «gli ho detto che» e la risposta anticipata si buttava a ogni parola, anche quella di riserva
        if let a = anticipo, !a.adottato, Jarvis.normaAnticipo(a.messaggio.testo) != norma { scartaAnticipo() }
        let t = testo
        timerAnticipo = Timer.vivo(withTimeInterval: 0.35, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in self?.provaAnticipo(t) }
        }
    }

    private func provaAnticipo(_ t: String) {
        guard fase == .ascolto, anticipo == nil, anticipiTurno < 3, Jarvis.normaAnticipo(parziale) == Jarvis.normaAnticipo(t) else { return }
        // la voce si sente ancora (le parole trascritte arrivano in ritardo): si riprova fra un attimo
        if VoceAttiva.condivisa.silenzioPerFineFrase < 0.3 {     // 13 nov: la voce viva (col rumore l'anticipo non partiva mai)
            timerAnticipo = Timer.vivo(withTimeInterval: 0.2, repeats: false) { [weak self] _ in
                Task { @MainActor [weak self] in self?.provaAnticipo(t) }
            }
            return
        }
        guard let m = messaggioAnticipabile(t) else { return }
        // 12 nov (errore 4): sulla frase su cui il cervello ha già detto «aspetto» non si rifà la risposta normale (poteva dire di nuovo
        // «aspetto», venire adottata e finire in 8 secondi di silenzio e un «Mi dica»): si fa quella di riserva, che sa dove si è fermato
        lanciaAnticipo(m, dopoAspetto: aspettoSu != nil && aspettoSu == Jarvis.normaAnticipo(m.testo))
    }

    /// La richiesta della risposta anticipata. `dopoAspetto`: la frase è quella su cui il cervello ha detto «aspetto» (errore 4):
    /// il cervello risponde comunque, o chiede il pezzo che manca (P6). `senza`: la frase è ancora in chat (P6, aspettando che
    /// continui) ma partirà dopo esserne tolta: la conversazione per il cervello e il punto in cui si adotta sono quelli di allora.
    private func lanciaAnticipo(_ m: Messaggio, dopoAspetto: Bool, senza: UUID? = nil) {
        // 14.0 (3): la frase sullo schermo di Studio, Social o Browser parte solo con `invia`, insieme alla schermata: una risposta
        // anticipata senza l'immagine verrebbe buttata (una chiamata pagata per niente)
        if schermataServe(m.testo) { return }
        // 2 dic (il signore: «la fluidità e la dinamicità prima di tutto»): con una foto ancora «in discorso» (ultimi 10 minuti) la
        // richiesta anticipata porta anche lei la foto di poco fa al suo posto nella conversazione (foto_storia), come `invia`.
        // Prima (27 nov, issue 21) l'anticipo restava spento 10 minuti dopo ogni foto: 1 dic, voce dopo 3,4 s invece di 0,8.
        // «Cosa vedi?» vuole una foto nuova: lì, come prima, la frase parte solo con `invia`
        let vista = finestraCervello().filter { $0.id != senza }
        var fotoStoria: (Int, [Data])?
        if let idF = idFotoRecente, !fotoRecenti.isEmpty, Date().timeIntervalSince(quandoFotoRecenti) < 600 {
            if Jarvis.chiedeVista(m.testo) { return }
            if let k = vista.firstIndex(where: { $0.id == idF }) {
                fotoStoria = (k, fotoLeggerePerStoria())
                quandoFotoRecenti = Date()          // finché se ne parla, la tiene davanti (come `invia`)
            }
        }
        anticipiTurno += 1
        var ultimoPrima = messaggi.last?.id
        if let s = senza, let i = messaggi.firstIndex(where: { $0.id == s }) { ultimoPrima = i > 0 ? messaggi[i - 1].id : nil }
        let a = Anticipo(messaggio: m, ultimoPrima: ultimoPrima)
        a.dopoAspetto = dopoAspetto
        anticipo = a
        var storia: [[String: Any]] = vista.map(Jarvis.perCervello)
        storia.append(Jarvis.perCervello(m))
        // 12 nov (P4, P5): anche qui la frase d'attesa sulla richiesta e il silenzio se la frase non era per JARVIS
        var corpo: [String: Any] = ["messaggi": storia, "dispositivo": Impostazioni.dispositivo, "strumenti_client": Strumenti.nomi,
                                    "strumenti_client_def": Regia.definizioni,                       // 12.0 (10): la regia
                                    "a_voce": true, "anticipo": true, "capisce_silenzio": true, "ponte_contesto": true]
        if dopoAspetto { corpo["dopo_aspetto"] = true } else { corpo["capisce_aspetto"] = true }   // 12 nov (A1)
        if let fs = fotoStoria {      // 2 dic: la foto di poco fa, al suo posto nella conversazione (come `invia`)
            corpo["foto_storia"] = ["indice": fs.0, "immagini": fs.1.map { $0.base64EncodedString() }] as [String: Any]
        }
        if richiamo.sveglio && !richiamo.conNome {
            corpo["ascolto_libero"] = true
            if let s = FineFrase.dopoRisposta(fine: fineUltimaRisposta, inizio: richiamo.inizioFrase) { corpo["dopo_risposta_s"] = s }   // 12.0 (10)
        }
        // 12 nov (A3): come sta parlando finora (senza aggiornare il suo solito: la frase non è ancora chiusa)
        let inizio: Date? = richiamo.sveglio ? richiamo.inizioFrase : inizioParlato
        let ultima: Date? = richiamo.sveglio ? richiamo.inizioFrase.map { $0.addingTimeInterval(richiamo.durataFrase) } : ultimoParzialeAscolto
        if let t0 = inizio, let t1 = ultima {
            let secondi = max(0, t1.timeIntervalSince(t0))
            if let riga = ComeParla.condiviso.riga(testo: m.testo, secondi: secondi, forzaDb: VoceAttiva.condivisa.forzaMedia,
                                                    segnali: segnaliFrase(inizio: t0, secondi: secondi).note) { corpo["voce_come"] = riga }
        }
        // revisione 11 nov: come il turno normale, anche l'anticipo passa dall'arbitro (se la stessa frase l'ha sentita l'orologio,
        // risponde uno solo). La fine della frase è adesso: il signore ha appena smesso di parlare
        corpo["arbitro"] = ["id": Impostazioni.idDispositivo, "fine": Int64(Date().timeIntervalSince1970 * 1000)] as [String: Any]
        corpo["schermo"] = Regia.condivisa.catalogo(rigaVecchia: Schermo.perCervello(sezione: sezioneAperta))   // 12.0 (10)
        let base = corpo
        a.compito = Task { [weak self] in
            guard let self else { return }
            var c = base
            if let posizione = await Posizione.attuale() { c["posizione"] = posizione }
            // 13 nov (12.0 (17)): la Salute letta mentre parlava, se la frase l'ha chiesta (al massimo mezzo secondo di attesa)
            if let salute = await SalutePronta.perDomanda(attesa: 0.5) { c["salute_pronta"] = salute }
            do {
                let e = try await self.flusso(c, id: a.idRisposta, richiesta: UUID().uuidString, deposito: a)
                a.chiudi(e)
                if case .aspetto = e { self.anticipoAspetta(a) }     // 12 nov (A1): non ha finito, si aspetta di più
            } catch {
                a.chiudi(nil)
            }
        }
    }

    /// La frase andrebbe al cervello come una domanda normale (non un comando dell'app, non «aspetta», non un'interruzione,
    /// niente foto)? Allora ecco il messaggio come lo manderebbe `instrada` (con la nota del seguito se serve). Nil: niente anticipo.
    private func messaggioAnticipabile(_ t: String) -> Messaggio? {
        let frase = t.trimmingCharacters(in: .whitespacesAndNewlines)
        guard frase.count >= 6, Dialogo.volume(frase).cambio == nil, !Jarvis.eSoloSilenzio(frase), !Seguito.soloAspetta(frase) else { return nil }
        guard ConfidenteAperto.domanda == nil, occhi == nil, foto == nil, fotoGiro.isEmpty, fotoInsieme.isEmpty, allegato == nil, !lidarAperto,
              !LidarAperta.aperta, !BrowserVoce.aperto, !micSpento else { return nil }
        let (_, chiede) = Jarvis.togliRichiamo(frase)
        guard !chiede, !aggiuntaInArrivo, dopoAspetta == .no, interruzioneValida() == nil else { return nil }
        let detta = Jarvis.fraseAnticipabile(frase)
        guard Jarvis.normaAnticipo(detta).split(separator: " ").count >= 2, !comandoLocale(frase), !comandoLocale(detta) else { return nil }
        var m = Messaggio(ruolo: "user", testo: detta)
        if let u = messaggi.last(where: { $0.ruolo == "user" }), Date().timeIntervalSince(u.data) < 60, FineFrase.fraseEllittica(detta) { m.seguito = true }   // 12.0 (12)
        return m
    }

    /// 13 nov (12.0 (17), proposta approvata dal signore): mentre il signore parla, se la frase parla di salute (o JARVIS ne stava
    /// parlando, o ha appena chiesto il diario della sera) Salute si legge subito: la domanda parte già con i dati e il cervello non
    /// torna a chiederli (13 nov: 8,2 e 6,1 secondi dalla fine della frase al primo suono). Si chiama a ogni parola: costa niente.
    fileprivate func preparaSalute(_ t: String) {
        if ArgomentoSalute.parla(t) || discorsoSullaSalute { SalutePronta.prepara() }
    }

    /// L'ultima risposta di JARVIS (degli ultimi 10 minuti) parlava di salute, o era la domanda del diario della sera.
    private var discorsoSullaSalute: Bool {
        guard let u = messaggi.last(where: { $0.ruolo == "assistant" && !$0.testo.isEmpty }), Date().timeIntervalSince(u.data) < 600 else { return false }
        return u.testo.hasPrefix("Diario") || ArgomentoSalute.parla(u.testo)
    }

    /// La frase come la manderebbe `instrada` (senza «Jarvis», «aspetta», «allora» davanti): la stessa per l'anticipo e per l'attesa.
    nonisolated static func fraseAnticipabile(_ t: String) -> String {
        let frase = t.trimmingCharacters(in: .whitespacesAndNewlines)
        let pulito = Jarvis.togliRichiamo(frase).0
        return pulito.isEmpty ? frase : pulito
    }

    /// 12 nov (A1): la risposta anticipata dice che il signore non ha finito («[aspetto]»): non si adotta, e la pausa di fine frase
    /// di questo ascolto diventa di almeno 3 secondi finché la frase resta quella. Se poi tace, la frase parte con `dopo_aspetto`.
    /// 12 nov (revisione del dialogo): errore 3, dopo «Jarvis…» la frase la raccoglie il richiamo, che ha la sua chiusura: la pausa
    /// nuova vale anche lì; errore 4, i 3 secondi contano dall'ultima voce sentita (non da adesso: il giudizio arriva ~1,5 s dopo) e la
    /// risposta per quella frase si prepara subito, sapendo che si è fermato lì: se tace, parte allo scadere senza altra attesa.
    fileprivate func anticipoAspetta(_ a: Anticipo) {
        guard anticipo === a, !a.adottato, fase == .ascolto else { return }
        anticipo = nil
        anticipiButtati += 1
        aspettoSu = Jarvis.normaAnticipo(a.messaggio.testo)
        pausaMinimaAscolto = 3
        if richiamo.sveglio { richiamo.riarmaChiusura() }
        else { armaSilenzio(secondi: pausaAscolto(parziale), giaPassati: min(VoceAttiva.condivisa.silenzioPerFineFrase, 3)) }
        if anticipiTurno < 3, anticipoAcceso { lanciaAnticipo(a.messaggio, dopoAspetto: true) }
    }

    /// 12 nov (E1): appena la risposta anticipata ha la sua prima frase, la voce di quella frase si prepara in sottofondo (senza
    /// suonare): se il signore ha davvero finito, JARVIS parla subito, senza aspettare la voce dal cloud. Il taglio è lo stesso di
    /// `accodaVoce`, così la frase si ritrova uguale nella cache.
    fileprivate func preparaVoce(_ a: Anticipo, finita: Bool) {
        guard !a.voceFatta, Impostazioni.voceCloud, !Impostazioni.muto, cloud.disponibile else { return }
        let pezzi: [String] = a.eventi.compactMap { ev -> String? in
            if case .testo(let t) = ev { return t }
            return nil
        }
        guard let frase = Jarvis.primaFraseVoce(pezzi, finita: finita) else { return }
        a.voceFatta = true
        cloud.preparaUna(frase)
    }

    /// La prima frase che `accodaVoce` manderebbe alla voce con questi pezzi di testo (stesse regole di taglio).
    nonisolated static func primaFraseVoce(_ pezzi: [String], finita: Bool) -> String? {
        var buffer = ""
        for p in pezzi {
            buffer += p
            let c = Array(buffer)
            var taglio: Int?
            for k in c.indices.dropLast() where ".!?…;:\n".contains(c[k]) && c[k + 1].isWhitespace { taglio = k + 1 }
            if taglio == nil, c.count >= 28,
               let v = c.indices.dropLast().last(where: { c[$0] == "," && c[$0 + 1].isWhitespace }), v >= 12 { taglio = v + 1 }
            if let t = taglio {
                let f = String(c[..<t]).trimmingCharacters(in: .whitespacesAndNewlines)
                return f.isEmpty ? nil : f
            }
        }
        guard finita else { return nil }
        let f = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        return f.isEmpty ? nil : f
    }

    /// La risposta preparata non serve più (il signore ha continuato, ha cambiato frase, era un comando): si chiude la linea e il
    /// cervello si ferma.
    fileprivate func scartaAnticipo() {
        timerAnticipo?.invalidate()
        guard let a = anticipo, !a.adottato else { anticipo = nil; return }
        a.compito?.cancel()
        anticipo = nil
        anticipiButtati += 1
    }

    /// Il signore ha finito ed era proprio la frase anticipata: la risposta (già pronta, o in arrivo) diventa quella vera.
    fileprivate func adotta(_ a: Anticipo, fineVoce: Date?, libera: Bool = false) {
        timerAnticipo?.invalidate()
        a.adottato = true
        anticipo = nil
        messaggi.append(a.messaggio)
        let risposta = Messaggio(id: a.idRisposta, ruolo: "assistant", testo: "")
        messaggi.append(risposta)
        idTurno = risposta.id
        salva()
        iniziaMisura(id: risposta.id, fineVoce: fineVoce, anticipo: "adottato")
        ultimoInvio = Date()
        rispostaIniziata = false
        frasiVoce = []
        dettoRisposta = (risposta.id, "")
        richiamo.liberoFinoA = Date().addingTimeInterval(Dialogo.finestraAggiunta)   // nei primi 2 secondi può ancora aggiungere
        richiamo.seguitoFinoA = .distantPast
        fase = .elaboro
        flussoFinito = false
        // quello che è già arrivato, nell'ordine: la voce parte subito
        let arrivati = a.eventi
        a.eventi.removeAll()
        for ev in arrivati {
            switch ev {
            case .testo(let pezzo): aggiungi(pezzo, id: risposta.id)
            case .stato(let s): stato = s
            case .immagini(let d): aggiungiImmagini(Immagine.daJSON(d), id: risposta.id)
            }
        }
        let rete = a.compito
        compitoRete = Task { [weak self] in
            let esito = await withTaskCancellationHandler { await a.esitoFinale() } onCancel: { rete?.cancel() }
            guard let self, !Task.isCancelled else { return }
            if let esito, !Jarvis.eNoAnticipo(esito) {
                // finita durante la pausa: il cervello aveva rimandato i ricordi e la giornata; adottata, li fa adesso
                if case .fine(let testo, _) = esito, let lavoro = a.lavoroFine {
                    Task { _ = await VistaVitals.chiama(["anticipo_adottato": ["lavoro": lavoro, "testo": testo] as [String: Any],
                                                         "dispositivo": Impostazioni.dispositivo], attesa: 30) }
                }
                await self.turno(storia: [], foto: nil, id: risposta.id, fineVoce: fineVoce, primo: esito)
            } else {
                // la richiesta anticipata non è arrivata in fondo (rete, interruttore): la domanda riparte come sempre
                if case .noAnticipo? = esito { self.anticipoSpentoFino = Date().addingTimeInterval(600) }
                self.azzeraTesto(risposta.id)
                let storia = self.finestraCervello().filter { $0.id != risposta.id && !$0.testo.isEmpty }.map(Jarvis.perCervello)
                await self.turno(storia: storia, foto: nil, id: risposta.id, fineVoce: fineVoce)
            }
        }
        if let p = a.ponte { ponteDelCervello = p }        // 12 nov (P4): la frase d'attesa che il cervello ha preparato per lei
        // come in `invia`: niente frase d'attesa per la domanda sul punto (P6) né per una frase presa senza «Jarvis» (P5)
        if arrivati.isEmpty, !a.dopoAspetto, !libera, Date().timeIntervalSince(ultimoPonte) >= 20 { armaPonte(id: risposta.id, testo: a.messaggio.testo) }
        else { compitoPonte?.cancel(); inizioTurno = Date() }
    }

    fileprivate static func eNoAnticipo(_ e: Esito) -> Bool {
        if case .noAnticipo = e { return true }
        return false
    }

    // MARK: La finestra della conversazione

    /// Le battute che vanno al cervello: da 20 a 40, e la finestra scorre a scatti di 20 (quando supera le 40, le 20 più vecchie
    /// escono e le riassume il cervello). Così la parte vecchia resta identica da un turno all'altro e il cervello la rilegge dalla
    /// cache: più veloce e più economico man mano che la conversazione cresce.
    fileprivate func finestraCervello() -> [Messaggio] {
        let validi = messaggi.filter { !$0.testo.isEmpty }
        guard !validi.isEmpty else { inizioFinestra = nil; return [] }
        var k = inizioFinestra.flatMap { id in validi.firstIndex { $0.id == id } } ?? max(0, validi.count - 20)
        if validi.count - k > 40 { k = validi.count - 20 }
        inizioFinestra = validi[k].id
        return Array(validi[k...])
    }

    /// Una battuta come la riceve il cervello, con il momento in cui è stata detta (giorno e ora per il cervello).
    fileprivate static func perCervello(_ m: Messaggio) -> [String: Any] {
        var contenuto = m.testoPerCervello
        // 6 dic · FILE (issue 37): il file dopo la domanda, fra «[Allegato …]» e «[Fine allegato]» (il cervello 267 lo riconosce),
        // intero per 30 minuti (le domande dopo lo rileggono dalla cache), poi solo il nome: lo stesso che fa il cervello
        if let f = m.allegatoFile {
            if Date().timeIntervalSince(m.data) < ArchivioAllegati.vivo, let t = ArchivioAllegati.testo(f.id) {
                contenuto += "\n\(f.intestazione)\n\(t)\n[Fine allegato]"
            } else {
                contenuto += " [allegato «\(f.titolo)»]"
            }
        }
        return ["role": m.ruolo, "content": contenuto, "quando": Int((m.data.timeIntervalSince1970 * 1000).rounded())]
    }

    // MARK: I tempi del turno

    /// Comincia la misura di un turno detto a voce: da quando il signore ha smesso di parlare al primo suono della risposta.
    fileprivate func iniziaMisura(id: UUID, fineVoce: Date?, anticipo esitoAnticipo: String) {
        guard let fineVoce else { misuraDa = nil; misuraTurno = nil; return }
        // 13.9 (26): i passi della voce del turno di prima vanno con i suoi tempi; da qui si misurano quelli di questo
        let vecchi = TempiVoce.parti()
        if var t = tempiDaMandare, !vecchi.isEmpty { for (nome, ms) in vecchi where t[nome] == nil { t[nome] = ms }; tempiDaMandare = t }
        misuraDa = fineVoce
        misuraTurno = id
        misura = ["esito": "voce", "chiusura": motivoChiusura.isEmpty ? "altro" : motivoChiusura, "riavvii": riavviiAscolto,
                  "ritmo": (RitmoSignore.condiviso.fattore * 100).rounded() / 100, "termico": ProcessInfo.processInfo.thermalState.rawValue,
                  "battute": finestraCervello().count, "anticipo": esitoAnticipo, "buttati": anticipiButtati]
        // 12 nov (P3): com'era finita la voce (scende, sospesa, incerta), per regolare le soglie dell'intonazione sui dati veri
        if let g = ultimaIntonazione {
            misura["into"] = g.fine.rawValue; misura["into_liv"] = g.livello; misura["into_pend"] = g.pendenza; misura["into_punti"] = g.punti
        }
        ultimaIntonazione = nil
        // 12.0 (11): se nell'ultimo minuto ha parlato sopra JARVIS senza fermarlo, il perché (eco, segnale, folla, orologio, riservato)
        if let sc = orecchio.ultimoScarto, Date().timeIntervalSince(sc.quando) < 60 { misura["orecchio"] = sc.motivo }
        // 13 nov (punto 2): ogni tentativo di parlargli sopra degli ultimi 3 minuti, fermato o no, con le parole sentite
        let sopra = orecchio.tentativiPerMisura()
        if !sopra.isEmpty { misura["sopra"] = sopra }
        // 13 nov (prova dei tre punti): le volte che la voce di JARVIS è scesa o si è fermata per lui, e com'è finita
        let esitazioni = orecchio.esitazioniPerMisura()
        if !esitazioni.isEmpty { misura["esitazioni"] = esitazioni }
        // 13 nov (punto 3): come si è chiusa la frase (pausa vera o tetto senza parole nuove) e il rumore della stanza
        if !chiusaDa.isEmpty { misura["fine_da"] = chiusaDa }
        chiusaDa = ""
        if let f = VoceAttiva.condivisa.fondoDb { misura["fondo_db"] = f }
        // 2 dic (issue 26, «ogni macchina che passa devo dire Jarvis»): l'ultimo suono che ha fatto credere «gente intorno»
        if let folla = AmbienteSonoro.condiviso.ultimaConfusionePerMisura() { misura["folla"] = folla }
        anticipiButtati = 0
        motivoChiusura = ""
    }

    /// 13 nov (prova del briefing): i tempi del briefing chiesto senza voce (notifica delle 9, «Briefing a voce»): dal tocco al primo
    /// suono della risposta; se l'app si è appena aperta, dall'apertura (c'è di mezzo la sequenza d'avvio). Vanno al cervello col
    /// turno dopo, come quelli delle frasi dette (esito «briefing»).
    fileprivate func misuraBriefing(id: UUID) {
        let freddo = avvioInCorso
        misuraDa = freddo ? creatoIl : Date()
        misuraTurno = id
        misura = ["esito": "briefing", "freddo": freddo]
    }

    /// Una frase di JARVIS comincia a suonare: se è la prima della risposta misurata, il tempo è fatto (va col turno dopo).
    fileprivate func suonoIniziato(_ chiave: ObjectIdentifier) {
        fraseInVoce = frasiRisposta[chiave]?.frase          // 12 nov (P1): se è una domanda, «sì» detto sopra è la risposta
        orecchio.fraseOra = fraseInVoce ?? ""               // 13 nov (punto 2): per il registro dei tentativi di interromperlo
        // 14 nov (scelta del signore: «si accende la riga che dice»): la frase che comincia adesso, per la tab
        Filo.condiviso.voceIniziata(frasiVive[chiave]?.speechString ?? fraseInVoce ?? "")
        guard let da = misuraDa, let t = misuraTurno, frasiRisposta[chiave]?.id == t else { return }
        misura["ms_primo_suono"] = Int(Date().timeIntervalSince(da) * 1000)
        misura["ms_totale"] = Int(Date().timeIntervalSince(ultimoInvio) * 1000)
        tempiDaMandare = misura
        misuraDa = nil
        misuraTurno = nil
    }
}

/// 13 nov (briefing già pronto): lavori in parallelo con un tetto di tempo. Allo scadere si tiene quello che è pronto; il resto finisce
/// per conto suo e non serve più.
@MainActor
final class RaccoltaBriefing {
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

// MARK: - 18 nov · 13.1 (2) · FUORI DALL'APP (FuoriApp.swift; mockup FUORI approvato dal signore)

extension Jarvis {
    /// Il sì (o il no) toccato sull'orologio o sulla notifica vale come detto a voce. Col telefono in tasca la risposta va
    /// all'orologio, scritta, e il telefono tace. Restituisce la battuta dell'app (nil: risponde il cervello, al polso a fine turno).
    func rispondiDalPolso(si: Bool, cosa: InAttesa) async -> String? {
        let frase = si ? "Sì" : (cosa.tipo == "piano" ? "Lascia stare" : "No")
        // JARVIS sta ancora facendo la domanda: si aspetta che finisca (al massimo 10 secondi), come un «sì» detto sopra la domanda
        var giri = 0
        while fase != .attesa, giri < 50 { try? await Task.sleep(for: .milliseconds(200)); giri += 1 }
        if fase != .attesa { interrompi() }
        let fuori = UIApplication.shared.applicationState == .background && !dialogoFuori
        tacePerPolso = fuori
        if let battuta = await Regia.condivisa.subito(frase) {
            Congedo.condiviso.zitto()
            messaggi.append(Messaggio(ruolo: "user", testo: frase))
            salva()
            if !battuta.isEmpty { annunciaConSeguito(battuta) }
            tacePerPolso = false
            return battuta.isEmpty ? "Fatto, Sir." : battuta
        }
        attesaPolso = true
        // rete di sicurezza: se il turno del cervello non parte (o non finisce), fra 90 secondi JARVIS torna a parlare
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(90))
            guard let self, self.attesaPolso else { return }
            self.attesaPolso = false
            self.tacePerPolso = false
            if !AperturaFuori.davanti { Ripresa.aggiorna(domanda: SiInAttesa.domanda(in: self.messaggi)) }   // 13.4: com'è rimasto
        }
        await invia(frase)
        return nil
    }

    /// A fine turno: la risposta a un sì dato dal polso va all'orologio; il filo col Mac si aggiorna.
    func fineTurnoFuori(id: UUID) {
        FiloCondiviso.condiviso.cambiato()
        // 13.4: un turno finito con JARVIS dietro (il sì dal polso, il tasto Azione) può aver chiuso o cambiato quello che aspettava il
        // sì: la ripresa salvata si rifà su com'è adesso
        if !AperturaFuori.davanti { Ripresa.aggiorna(domanda: SiInAttesa.domanda(in: messaggi)) }
        guard attesaPolso else { return }
        attesaPolso = false
        tacePerPolso = false
        SiPolso.condiviso.fatto(messaggi.first(where: { $0.id == id })?.testo ?? "")
    }

    /// Il tasto Azione col telefono bloccato (AscoltaDaBloccato, iOS 18): JARVIS ascolta senza aprirsi, con l'isola VOCE già
    /// approvata (Apri e Fine) e il pallino arancione di iOS. Il dialogo fuori dall'app è quello di sempre (#16): finito, il
    /// microfono si spegne da solo. Falso: non può (Mac, microfono spento a mano).
    func ascoltaDaFuori() -> Bool {
        guard !Jarvis.usaAscoltoCloud, !micSpento, !WiretapAperto.inRegistrazione else { return false }
        tacePerPolso = false                           // gli parla lui: JARVIS risponde a voce
        attesaPolso = false
        if UIApplication.shared.applicationState != .background {
            if fase != .attesa { interrompi() }
            ascoltaSubito(bip: true)
            return true
        }
        IsolaJarvis.voce(fase: Fase.ascolto.rawValue, riga: "La ascolto, Sir.")   // iOS vuole l'attività accesa subito
        dialogoFuori = true
        micChiusoFuori = false
        if fase != .attesa { interrompi() }
        Task { await avviaAscolto(bip: true) }
        chiudiDialogoFuori(fra: 8)
        return true
    }

    /// JARVIS appena aperto (o tornato davanti): se qualcosa era rimasto in sospeso qui, o sull'altro dispositivo, lo dice una
    /// volta sola, appena è libero. Niente in sospeso: silenzio.
    func riprendiSeServe() {
        compitoRipresa?.cancel()
        compitoRipresa = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            var giri = 0
            while !Task.isCancelled, giri < 100, self?.avvioInCorso == true { try? await Task.sleep(for: .milliseconds(300)); giri += 1 }
            guard let self, !Task.isCancelled, !self.avvioInCorso, UIApplication.shared.applicationState == .active else { return }
            self.ripresaInCorso = true
            defer { self.ripresaInCorso = false }
            let qui = Ripresa.prendi()
            let ultimaQui = self.messaggi.last(where: { !$0.testo.isEmpty })?.data ?? .distantPast
            let la = await FiloCondiviso.condiviso.leggi(dopo: max(ultimaQui, qui?.uscito ?? .distantPast))
            guard qui != nil || la != nil else { return }
            giri = 0
            while !Task.isCancelled, giri < 50, !(self.fase == .attesa && self.inCoda.isEmpty) { try? await Task.sleep(for: .milliseconds(200)); giri += 1 }
            // 13.4 (il signore: «ESEGUI», con qualsiasi sezione aperta; dopo «non ora» la dice lo stesso): non sopra la musica, non in
            // RISERVATO («niente frasi»), non con una sezione davanti né col Wiretap che registra dietro (la voce finirebbe nel verbale).
            // In quei casi aspetta: la dice alla prossima apertura
            let calmo = !self.musicaSuona && !self.riservato && Regia.condivisa.davantiNome == nil && WiretapAperto.chiudi == nil
            guard !Task.isCancelled, calmo, self.fase == .attesa, self.inCoda.isEmpty, UIApplication.shared.applicationState == .active else {
                if let qui, !Task.isCancelled { Ripresa.rimetti(qui) }   // occupato (gli sta già parlando): la dice la prossima volta
                return
            }
            if let la { self.riprendiDa(la) } else if let qui { self.riprendiQui(qui) }
        }
    }

    /// «Sir, riprendo la serata di sabato. Scrivo a Cristina che mancano gin, tonica e lime?» · «Riprendo da dove eravamo. A Bea:
    /// «Arrivo alle nove.» Lo mando, Sir?»
    private func riprendiQui(_ s: Ripresa.Salvata) {
        var frase: String?
        if let p = s.piano {
            Piano.condiviso.ripristina(p)
            frase = "Sir, riprendo \(Jarvis.titoloDetto(p.titolo))." + (s.domanda.map { " " + $0 } ?? " Lo faccio?")
        } else if let a = s.attesa, let q = Insieme.condiviso.riprendi(tipo: a.tipo, chi: a.chi, numero: a.numero, testo: a.testo, whatsapp: a.whatsapp) {
            frase = "Riprendo da dove eravamo. " + q
        }
        if let frase { dillaRipresa(frase) }
    }

    /// Il filo dell'altro dispositivo: le sue battute entrano in chat (stesso filo), poi la domanda rimasta a metà.
    private func riprendiDa(_ la: FiloCondiviso.Altro) {
        FiloCondiviso.condiviso.segnaPreso(la)
        let ultimaQui = messaggi.last(where: { !$0.testo.isEmpty })?.data ?? .distantPast
        var nuove = 0
        for b in la.stato.battute where b.d > ultimaQui && (b.r == "user" || b.r == "assistant") && !b.t.isEmpty {
            var m = Messaggio(ruolo: b.r, testo: b.t)
            m.data = b.d
            messaggi.append(m)
            nuove += 1
        }
        if nuove > 0 {
            salva()
            // 13.2 (debug): il discorso è andato avanti di là: quello che qui aspettava il sì non vale più (niente doppi invii)
            Insieme.condiviso.dimenticaAttesa()
            Piano.condiviso.ferma()
            Ripresa.dimentica()
        }
        let mac = la.dispositivo == "mac"
        var frase: String?
        if let p = la.stato.piano {
            Piano.condiviso.ripristina(p)
            frase = "\(mac ? "Dal Mac" : "Dal telefono") riprendo \(Jarvis.titoloDetto(p.titolo)), Sir." + (la.stato.domanda.map { " " + $0 } ?? " Lo faccio?")
        } else if let a = la.stato.attesa, let q = Insieme.condiviso.riprendi(tipo: a.tipo, chi: a.chi, numero: a.numero, testo: a.testo, whatsapp: a.whatsapp) {
            frase = "Dicevamo \(mac ? "sul Mac" : "sul telefono"). " + q
        } else if let d = la.stato.domanda, Date().timeIntervalSince(la.aggiornato) < 900 {
            frase = "Dicevamo \(mac ? "sul Mac" : "sul telefono"), Sir. " + d
        }
        Regia.condivisa.evento("filo \(mac ? "dal Mac" : "dal telefono"): \(nuove) battute")
        if let frase { dillaRipresa(frase) }
    }

    /// «la serata di sabato»; senza titolo «da dove eravamo»; un titolo che non è un nome comune fra le virgolette.
    private static func titoloDetto(_ titolo: String) -> String {
        let t = titolo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return "da dove eravamo" }
        let a = Iniziativa.articolato(t)
        return a.hasPrefix("in agenda") ? "«\(t)»" : a
    }

    /// La frase della ripresa: in chat (il cervello la vede al sì) e a voce, col seguito aperto («sì» senza «Jarvis»).
    private func dillaRipresa(_ frase: String) {
        Regia.condivisa.proposta = nil                 // il «sì» che segue è per la ripresa, non per «la solita playlist?»
        ultimaRipresa = Date()
        messaggi.append(Messaggio(ruolo: "assistant", testo: frase))
        salva()
        Regia.condivisa.evento("ripresa: \(frase.prefix(90))")
        annunciaConSeguito(frase)
    }
}
