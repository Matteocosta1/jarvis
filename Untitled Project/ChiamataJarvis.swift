#if os(iOS)
import AVFoundation
import CallKit
import Combine
import CoreLocation
import PushKit
import SwiftUI
import UIKit
import UserNotifications

// MARK: - 16.0 (35) · MARK XVI: JARVIS CHE CHIAMA AL TELEFONO
//
// Il signore, 21 dic: «prepariamo la mark XVI ed aggiungiamo Jarvis che chiama al telefono»; scelte: chiamata dall'app (modo A),
// quando glielo chiede («Jarvis, chiamami alle 8»), al posto del briefing del mattino e per le cose urgenti (Tocco d'aiuto di Bea,
// buone nuove degli Obiettivi, pioggia prima di uscire); se non risponde la notifica di sempre; al polso solo la notifica. Mockup
// MARK XVI approvato («ok confermo»), con le due proposte: Bea chiamata e notifica insieme; 15 secondi di silenzio, «A dopo, Sir.»
// e JARVIS chiude.
//
// Come funziona: jarvis-app (ch_chiama) manda una spinta VoIP (PushKit, la stessa chiave Apple delle notifiche); l'iPhone la riceve
// anche con JARVIS chiuso e squilla come una telefonata (CallKit: la schermata è quella di iOS). Bloccato: al polso arriva subito la
// notifica. Risposto: l'audio è della telefonata (voce in cornetta), JARVIS dice il messaggio e poi ascolta; il dialogo è quello di
// sempre (il cervello, i comandi). «Grazie, Jarvis, a dopo» o 15 secondi senza parole: «A dopo, Sir.» e chiude. Non risposto in 30
// secondi o rifiutato: la notifica di sempre (stesso testo, stesso tocco). Sul Mac niente chiamate (squilla l'iPhone).

/// Quello che arriva con la chiamata (jarvis-app, `ch_chiama`): cosa dice JARVIS rispondendo, la notifica di sempre, cosa aprire dopo.
nonisolated struct DatiChiamata: Sendable {
    let id: Int
    let tipo: String          // richiesta, prova, briefing, bea, obiettivi, pioggia
    let detto: String
    let titolo: String
    let testo: String
    let azione: String        // il tocco della notifica: leggi, briefing, radar, bea_sos
    let notificaGia: Bool     // Bea: la notifica è già partita dal server
    let obiettivo: Int
    let lat: Double?
    let lon: Double?
    let prova: Bool
    let sosId: Int

    init?(_ p: [AnyHashable: Any]) {
        guard let c = p["jarvis_chiamata"] as? [String: Any] else { return nil }
        let x = c["extra"] as? [String: Any] ?? [:]
        id = (c["id"] as? NSNumber)?.intValue ?? 0
        tipo = c["tipo"] as? String ?? ""
        detto = c["detto"] as? String ?? ""
        titolo = c["titolo"] as? String ?? "JARVIS"
        testo = c["testo"] as? String ?? ""
        azione = c["azione"] as? String ?? "leggi"
        notificaGia = c["notifica_gia"] as? Bool ?? false
        obiettivo = (x["jarvis_obiettivo"] as? NSNumber)?.intValue ?? 0
        lat = (x["lat"] as? NSNumber)?.doubleValue
        lon = (x["lon"] as? NSNumber)?.doubleValue
        prova = x["prova"] as? Bool ?? false
        sosId = (x["sos_id"] as? NSNumber)?.intValue ?? 0
    }

    /// Le chiavi della notifica di sempre (le stesse del server): toccata fa quello che fa sempre (legge, briefing, Meteo, obiettivo).
    var infoNotifica: [AnyHashable: Any] {
        var i: [AnyHashable: Any] = ["jarvis_azione": azione, "jarvis_testo": testo]
        if obiettivo > 0 { i["jarvis_obiettivo"] = obiettivo }
        if let lat, let lon { i["lat"] = lat; i["lon"] = lon }
        if azione == "bea_sos" { i["prova"] = prova; i["sos_id"] = sosId }
        return i
    }
}

@MainActor
final class ChiamataJarvis: NSObject {
    static let condivisa = ChiamataJarvis()

    /// Vero dalla risposta alla fine della telefonata: l'audio è della chiamata (JARVIS non lo cambia né lo spegne, non accende il
    /// «Jarvis» in attesa, non prende iniziative) e dopo ogni frase ascolta.
    static var attiva: Bool { condivisa.risposto }
    /// L'audio della telefonata è acceso (da `didActivate` a `didDeactivate` di CallKit).
    private(set) static var audioAcceso = false
    /// Il silenzio dopo cui JARVIS saluta e chiude (proposta approvata nel mockup).
    static let silenzioMassimo: Double = 15

    private var registro: PKPushRegistry?
    private var provider: CXProvider?
    private var corrente: (uuid: UUID, dati: DatiChiamata)?
    private var risposto = false
    private var parlato = false
    private var haParlato = false          // la voce è partita davvero (fase PARLO almeno una volta)
    private var salutando = false
    private var muto = false
    private var notificaMessa = false
    private var faseVista: Fase = .attesa
    private var ultimaAttivita = Date()
    private var motore: Jarvis?
    private var scadenza: Task<Void, Never>?
    private var controllo: Task<Void, Never>?
    private var guardia: Task<Void, Never>?
    private var via: Task<String?, Never>?
    /// Il Tocco d'aiuto di Bea arrivato con JARVIS aperto mentre squillava la sua chiamata: l'allarme si apre a chiamata finita.
    private var beaDopo: (lat: Double?, lon: Double?, prova: Bool, id: Int)?
    private static var beaGiaDetta = false

    /// All'avvio (anche quando iOS apre JARVIS da chiuso per una chiamata): CallKit e PushKit. Sul Mac no.
    func avvia() {
        guard !ProcessInfo.processInfo.isiOSAppOnMac, registro == nil else { return }
        let c = CXProviderConfiguration()
        c.supportsVideo = false
        c.maximumCallGroups = 1
        c.maximumCallsPerCallGroup = 1
        c.supportedHandleTypes = [.generic]
        c.includesCallsInRecents = false
        let p = CXProvider(configuration: c)
        p.setDelegate(self, queue: nil)                 // nil: la coda principale
        provider = p
        let r = PKPushRegistry(queue: .main)
        r.delegate = self
        r.desiredPushTypes = [.voIP]
        registro = r
    }

    /// Il gettone VoIP di adesso (per rimandarlo se il server non ce l'ha: «Prova la chiamata»).
    func gettoneVoip() -> String? {
        registro?.pushToken(for: .voIP).map { $0.map { String(format: "%02x", $0) }.joined() }
    }

    /// Il gettone VoIP a jarvis-app (una volta ogni tre giorni, o quando cambia), come il gettone delle notifiche.
    static func registra(_ token: String) async {
        let difese = UserDefaults.standard
        if difese.string(forKey: "voipToken") == token, let quando = difese.object(forKey: "voipRegistrato") as? Date,
           Date().timeIntervalSince(quando) < 3 * 86400 { return }
        guard !Portachiavi.leggi().isEmpty,
              let o = await OfficinaApp.condivisa.chiamaApp(["azione": "ch_registra", "token": token, "dispositivo": Impostazioni.dispositivo], attesa: 15),
              o["ok"] as? Bool == true else { return }
        difese.set(token, forKey: "voipToken")
        difese.set(Date(), forKey: "voipRegistrato")
    }

    // MARK: lo squillo

    /// La spinta VoIP. Apple vuole la chiamata segnalata SUBITO, prima di uscire da qui, qualunque cosa contenga.
    fileprivate func arriva(_ d: DatiChiamata?) {
        guard let provider else { return }
        let uuid = UUID()
        let u = CXCallUpdate()
        u.remoteHandle = CXHandle(type: .generic, value: "JARVIS")
        u.localizedCallerName = "JARVIS"
        u.hasVideo = false
        u.supportsHolding = false
        u.supportsGrouping = false
        u.supportsUngrouping = false
        u.supportsDTMF = false
        // una seconda chiamata mentre ce n'è già una, una spinta senza dati, o il microfono è di una sezione (il Wiretap che registra,
        // l'orecchio di Interprete, Trainer, Sentinella, Profiler, Scanner: rispondere glielo toglierebbe): segnalata a iOS e chiusa
        // subito, e al suo posto la notifica di sempre (per Bea c'è già quella del server)
        guard let d, corrente == nil, !MicrofonoSezioni.occupato else {
            provider.reportNewIncomingCall(with: uuid, update: u) { @Sendable _ in
                Task { @MainActor in ChiamataJarvis.condivisa.provider?.reportCall(with: uuid, endedAt: Date(), reason: .failed) }
            }
            if let d {
                stato(d.id, "persa")                       // al server: la notifica di riserva dei 25 secondi non serve
                if !d.notificaGia { ChiamataJarvis.notifica(d) }
            }
            return
        }
        corrente = (uuid, d)
        risposto = false
        parlato = false
        haParlato = false
        salutando = false
        muto = false
        notificaMessa = false
        provider.reportNewIncomingCall(with: uuid, update: u) { @Sendable errore in
            let fallita = errore != nil
            Task { @MainActor in ChiamataJarvis.condivisa.segnalata(uuid, fallita: fallita) }
        }
        stato(d.id, "squilla")
        // bloccato: al polso arriva subito la notifica (il signore: «solo notifica al polso»); in mano la vede se non risponde
        if !UIApplication.shared.isProtectedDataAvailable, !d.notificaGia {
            notificaMessa = true
            ChiamataJarvis.notifica(d)
        }
        scadenza = Task { [weak self] in
            try? await Task.sleep(for: .seconds(30))
            guard !Task.isCancelled else { return }
            self?.nonRisponde(uuid)
        }
    }

    /// iOS non l'ha fatta squillare (Non disturbare, Full Immersion…): la notifica di sempre.
    private func segnalata(_ uuid: UUID, fallita: Bool) {
        guard fallita, let c = corrente, c.uuid == uuid else { return }
        scadenza?.cancel()
        persa()
    }

    private func nonRisponde(_ uuid: UUID) {
        guard let c = corrente, c.uuid == uuid, !risposto else { return }
        provider?.reportCall(with: uuid, endedAt: Date(), reason: .unanswered)
        persa()
    }

    /// Non risposta o rifiutata: la notifica di sempre (se non è già arrivata, bloccato, o dal server per Bea).
    private func persa() {
        guard let c = corrente else { return }
        let d = c.dati
        stato(d.id, "persa")
        let mettere = !notificaMessa && !d.notificaGia
        pulisci()
        if mettere { ChiamataJarvis.notifica(d) }
        apriBeaDopo(detta: false)
    }

    // MARK: la telefonata

    /// Ha risposto (dalla schermata bloccata, dal riquadro, dall'auricolare): JARVIS lascia tutto e la voce è della chiamata.
    fileprivate func risponde(_ uuid: UUID) {
        guard let c = corrente, c.uuid == uuid, !risposto else { return }
        scadenza?.cancel()
        risposto = true
        ultimaAttivita = Date()
        faseVista = .attesa
        Suoni.sfumaAvvio()
        let j = Jarvis.unico()                             // JARVIS aperto da iOS per la chiamata: la crea adesso
        motore = j
        j.preparaChiamata()
        stato(c.dati.id, "risposta")
        if notificaMessa { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [ChiamataJarvis.identificativo(c.dati.id)]) }
        via = viaDiBea(c.dati)
        // l'audio lo accende CallKit (`didActivate`): se non arriva in 2 secondi, JARVIS parla lo stesso
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            self?.audioPronto()
        }
        guardia = Task { [weak self] in                    // rete di sicurezza: una telefonata dura al massimo 10 minuti
            try? await Task.sleep(for: .seconds(600))
            guard !Task.isCancelled else { return }
            self?.riattacca()
        }
    }

    /// L'audio della chiamata è acceso: JARVIS dice il messaggio (per Bea con la via, se l'iPhone la trova in tempo).
    fileprivate func audioPronto() {
        guard risposto, !parlato, let c = corrente else { return }
        parlato = true
        let attesaVia = via
        Task { [weak self] in
            var frase = c.dati.detto
            if let v = await attesaVia?.value { frase = "Sir, Bea ha chiesto aiuto adesso: è in \(v). La chiami subito." }
            guard let self, self.risposto, self.corrente?.uuid == c.uuid else { return }
            self.ultimaAttivita = Date()
            self.motore?.parlaInChiamata(frase.isEmpty ? "Sono JARVIS, Sir." : frase)
            // la voce non parte (né cloud né iPhone): dopo 8 secondi si va avanti lo stesso, ascolto e poi congedo
            try? await Task.sleep(for: .seconds(8))
            if self.risposto, !self.haParlato, self.corrente?.uuid == c.uuid { self.inAttesa() }
        }
    }

    /// Bea: la via dalla posizione (sull'iPhone, gratis), al massimo 2,5 secondi; se no la frase senza via.
    private func viaDiBea(_ d: DatiChiamata) -> Task<String?, Never>? {
        guard d.tipo == "bea", !d.prova, let lat = d.lat, let lon = d.lon else { return nil }
        let geo = Task { () -> String? in
            guard let p = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: lat, longitude: lon)).first else { return nil }
            let v = [p.thoroughfare, p.subThoroughfare].compactMap { $0 }.joined(separator: " ")
            return v.isEmpty ? nil : v
        }
        return Task { () -> String? in
            let limite = Task { try? await Task.sleep(for: .milliseconds(2500)); geo.cancel() }
            let v = await geo.value
            limite.cancel()
            return v
        }
    }

    /// La fase di JARVIS durante la telefonata (da `Jarvis.fase`): finita una frase JARVIS ascolta; 15 secondi senza parole, saluta.
    func faseCambiata(_ f: Fase) {
        guard risposto else { return }
        let prima = faseVista
        faseVista = f
        if f == .parlo { haParlato = true }
        if f == .parlo || f == .elaboro || prima == .parlo || prima == .elaboro { ultimaAttivita = Date() }
        controllo?.cancel()
        guard f == .attesa else { return }
        controllo = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            self?.inAttesa()
        }
    }

    private func inAttesa() {
        guard risposto, parlato, let j = motore, j.fase == .attesa else { return }
        if salutando { riattacca(); return }
        if muto { return }
        let passati = Date().timeIntervalSince(ultimaAttivita)
        if passati >= ChiamataJarvis.silenzioMassimo - 0.5 { saluta(); return }
        j.ascoltaInChiamata(silenzio: ChiamataJarvis.silenzioMassimo - passati)
        // l'ascolto non è partito (il microfono occupato un attimo): si riguarda fra 2 secondi, fino al congedo
        controllo = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.inAttesa()
        }
    }

    /// «Grazie, Jarvis, a dopo» (o il silenzio): «A dopo, Sir.» e chiude.
    func saluta() {
        guard risposto, !salutando, let j = motore else { return }
        salutando = true
        controllo?.cancel()
        j.parlaInChiamata("A dopo, Sir.")
        Task { [weak self] in                               // la voce non parte: si chiude lo stesso
            try? await Task.sleep(for: .seconds(6))
            if self?.salutando == true { self?.riattacca() }
        }
    }

    /// JARVIS chiude (per iOS: ha chiuso l'altro).
    func riattacca() {
        guard let c = corrente else { return }
        provider?.reportCall(with: c.uuid, endedAt: Date(), reason: .remoteEnded)
        finita()
    }

    /// Ha chiuso lui (o ha rifiutato prima di rispondere).
    fileprivate func chiusaDaLui(_ uuid: UUID) {
        guard let c = corrente, c.uuid == uuid else { return }
        if risposto { finita() } else { scadenza?.cancel(); persa() }
    }

    fileprivate func muta(_ uuid: UUID, _ zitto: Bool) {
        guard let c = corrente, c.uuid == uuid, risposto else { return }
        muto = zitto
        if zitto { motore?.fermaAscoltoChiamata() } else { ultimaAttivita = Date(); inAttesa() }
    }

    /// La telefonata risposta è finita: JARVIS torna quello di sempre; come il mockup, la pioggia apre il Meteo e la buona nuova la
    /// pagina dell'obiettivo.
    private func finita() {
        guard let c = corrente else { return }
        let d = c.dati
        pulisci()
        motore?.fineChiamata()
        motore = nil
        if d.azione == "radar" { Comandi.condiviso.richiesta = .radar }
        else if d.obiettivo > 0 {
            RegistroObiettivi.condiviso.daAprire = d.obiettivo
            Comandi.condiviso.richiesta = .obiettivo("")         // vuoto: la pagina e basta (l'ha già sentita al telefono)
        }
        apriBeaDopo(detta: true)
    }

    private func pulisci() {
        corrente = nil
        risposto = false
        parlato = false
        haParlato = false
        salutando = false
        muto = false
        scadenza?.cancel()
        controllo?.cancel()
        guardia?.cancel()
        via?.cancel()
        via = nil
    }

    // MARK: Bea con JARVIS aperto

    /// Il Tocco d'aiuto di Bea arriva con JARVIS aperto mentre la sua chiamata squilla o è in corso: niente allarme sopra la chiamata,
    /// si apre a chiamata finita. Falso: nessuna chiamata per Bea, l'allarme parte subito come sempre.
    func rimandaBea(lat: Double?, lon: Double?, prova: Bool, id: Int) -> Bool {
        guard let c = corrente, c.dati.tipo == "bea" else { return false }
        beaDopo = (lat, lon, prova, id)
        return true
    }

    private func apriBeaDopo(detta: Bool) {
        guard let b = beaDopo else { return }
        beaDopo = nil
        ChiamataJarvis.beaGiaDetta = detta
        Comandi.condiviso.richiesta = .beaSOS(lat: b.lat, lon: b.lon, prova: b.prova, id: b.id)
    }

    /// L'allarme di Bea dopo una chiamata risposta: JARVIS l'ha già detto al telefono, non lo ripete (una volta sola).
    static func prendiBeaDetta() -> Bool {
        defer { beaGiaDetta = false }
        return beaGiaDetta
    }

    // MARK: notifica e registro

    static func identificativo(_ id: Int) -> String { "jarvis-chiamata-\(id)" }

    /// La notifica di sempre (stesso titolo, testo e tocco di quella del server).
    static func notifica(_ d: DatiChiamata) {
        let c = UNMutableNotificationContent()
        c.title = d.titolo
        c.body = d.testo
        c.sound = .default
        c.userInfo = d.infoNotifica
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: identificativo(d.id), content: c, trigger: nil))
    }

    /// A jarvis-app: squilla, risposta, persa (il registro delle chiamate; «squilla» ferma la notifica di riserva del server).
    private func stato(_ id: Int, _ s: String) {
        guard id > 0 else { return }
        Task { _ = await OfficinaApp.condivisa.chiamaApp(["azione": "ch_stato", "id": id, "stato": s], attesa: 15) }
    }
}

// MARK: PushKit e CallKit (chiamati sulla coda principale)

extension ChiamataJarvis: PKPushRegistryDelegate {
    nonisolated func pushRegistry(_ registry: PKPushRegistry, didUpdate pushCredentials: PKPushCredentials, for type: PKPushType) {
        let token = pushCredentials.token.map { String(format: "%02x", $0) }.joined()
        Task { @MainActor in await ChiamataJarvis.registra(token) }
    }

    nonisolated func pushRegistry(_ registry: PKPushRegistry, didReceiveIncomingPushWith payload: PKPushPayload, for type: PKPushType,
                                  completion: @escaping () -> Void) {
        let d = DatiChiamata(payload.dictionaryPayload)
        MainActor.assumeIsolated { self.arriva(d) }       // la coda è quella principale: segnalata prima di uscire, come vuole Apple
        completion()
    }

    nonisolated func pushRegistry(_ registry: PKPushRegistry, didInvalidatePushTokenFor type: PKPushType) {}
}

extension ChiamataJarvis: CXProviderDelegate {
    nonisolated func providerDidReset(_ provider: CXProvider) {
        MainActor.assumeIsolated {
            ChiamataJarvis.audioAcceso = false               // iOS ha chiuso tutto (e l'audio della chiamata) senza `didDeactivate`
            if let c = self.corrente { self.chiusaDaLui(c.uuid) }
        }
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXAnswerCallAction) {
        // l'audio della telefonata: la voce in cornetta (l'altoparlante lo sceglie lui dal tasto di iOS), o nelle cuffie Bluetooth
        // (AirPods) come una telefonata vera: 0x4 è «allowBluetooth» (in iOS 26 «allowBluetoothHFP»: il valore è lo stesso, il nome
        // cambia, così non c'è nessun avviso di nome superato). Lo accende CallKit
        try? AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .voiceChat, options: [AVAudioSession.CategoryOptions(rawValue: 0x4)])
        let id = action.callUUID
        MainActor.assumeIsolated { self.risponde(id) }
        action.fulfill()
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXEndCallAction) {
        let id = action.callUUID
        MainActor.assumeIsolated { self.chiusaDaLui(id) }
        action.fulfill()
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXSetMutedCallAction) {
        let id = action.callUUID, zitto = action.isMuted
        MainActor.assumeIsolated { self.muta(id, zitto) }
        action.fulfill()
    }

    nonisolated func provider(_ provider: CXProvider, didActivate audioSession: AVAudioSession) {
        MainActor.assumeIsolated {
            ChiamataJarvis.audioAcceso = true
            self.audioPronto()
        }
    }

    nonisolated func provider(_ provider: CXProvider, didDeactivate audioSession: AVAudioSession) {
        MainActor.assumeIsolated {
            ChiamataJarvis.audioAcceso = false
            // telefonata finita: l'audio torna quello dell'attesa (altoparlante, insieme alle altre app), non la cornetta della chiamata,
            // così la musica che riparte e la voce di JARVIS non escono dall'auricolare
            guard self.corrente == nil, !MicrofonoSezioni.occupato else { return }
            try? AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP])
        }
    }
}

// MARK: Impostazioni › CHIAMATE (come il mockup MARK XVI)

/// Le quattro voci (sul server: jarvis_chiamate_voci) e le chiamate in programma.
@MainActor
final class VociChiamate: ObservableObject {
    static let condivise = VociChiamate()

    struct Voce: Identifiable { let id: String; let nome: String }
    struct Programmata: Identifiable, Equatable { let id: Int; let quando: Date; let motivo: String }

    static let elenco: [Voce] = [Voce(id: "briefing", nome: "Briefing del mattino"), Voce(id: "bea", nome: "Tocco d'aiuto di Bea"),
                                 Voce(id: "obiettivi", nome: "Buone nuove degli Obiettivi"), Voce(id: "pioggia", nome: "Pioggia prima di uscire")]

    @Published private(set) var accese: [String: Bool] = ["briefing": true, "bea": true, "obiettivi": true, "pioggia": true]
    @Published private(set) var programmate: [Programmata] = []
    /// 25 dic (debug): le chiamate in programma sono arrivate almeno una volta. Senza rete il pannello diceva «nessuna» senza saperlo.
    @Published private(set) var lette = false
    @Published private(set) var errore: String?

    func carica() async {
        guard let o = await OfficinaApp.condivisa.chiamaApp(["azione": "ch_voci"], attesa: 15) else { errore = "Non raggiungo il server, Sir."; return }
        leggi(o)
    }

    private func leggi(_ o: [String: Any]) {
        if let v = o["voci"] as? [String: Any] {
            var nuove = accese
            for (k, x) in v { if let b = x as? Bool { nuove[k] = b } }
            if nuove != accese { accese = nuove }
        }
        if let p = o["programmate"] as? [[String: Any]] {
            let nuove: [Programmata] = p.compactMap { r in
                guard let id = (r["id"] as? NSNumber)?.intValue, let q = ComandoChiamata.data(r["quando"]) else { return nil }
                return Programmata(id: id, quando: q, motivo: r["motivo"] as? String ?? "")
            }
            if nuove != programmate { programmate = nuove }
            if !lette { lette = true }
        }
        if errore != nil { errore = nil }
    }

    func cambia(_ voce: String, _ accesa: Bool) {
        accese[voce] = accesa
        Task {
            if let o = await OfficinaApp.condivisa.chiamaApp(["azione": "ch_voce", "voce": voce, "accesa": accesa], attesa: 15), o["voci"] != nil { leggi(o) }
            else { accese[voce] = !accesa; errore = "Non ci sono riuscito, Sir: non raggiungo il server." }
        }
    }

    func annulla(_ id: Int) async {
        if let o = await OfficinaApp.condivisa.chiamaApp(["azione": "ch_annulla", "id": id], attesa: 15), o["programmate"] != nil { leggi(o) }
        else { errore = "Non ci sono riuscito, Sir: non raggiungo il server." }
    }

    /// «Prova la chiamata»: il server la fa partire fra 5 secondi. 16.0 (35) (debug): se il server non ha ancora il gettone di questo
    /// iPhone (registrazione non arrivata) la prova non parte (prima arrivava la notifica «non ha risposto»): il gettone si rimanda
    /// subito e si riprova una volta; se ancora niente, lo dice. Vero = squilla fra 5 secondi.
    func prova() async -> Bool {
        for giro in 0..<2 {
            guard let o = await OfficinaApp.condivisa.chiamaApp(["azione": "ch_prova"], attesa: 15) else {
                errore = "Non ci sono riuscito, Sir: non raggiungo il server."
                return false
            }
            if ((o["iphone"] as? NSNumber)?.intValue ?? 1) > 0 {
                if errore != nil { errore = nil }
                return true
            }
            guard giro == 0, let t = ChiamataJarvis.condivisa.gettoneVoip() else { break }
            UserDefaults.standard.removeObject(forKey: "voipRegistrato")
            await ChiamataJarvis.registra(t)
        }
        errore = "Questo iPhone non è ancora registrato per le chiamate, Sir: chiuda JARVIS, lo riapra e riprovi."
        return false
    }

    /// «Oggi 16:55 · la riunione», «Domani 8:00», «Lunedì 9:30».
    static func riga(_ c: Programmata, adesso: Date = Date()) -> String {
        let cal = Calendar.current
        let giorni = cal.dateComponents([.day], from: cal.startOfDay(for: adesso), to: cal.startOfDay(for: c.quando)).day ?? 0
        let nomi = ["Domenica", "Lunedì", "Martedì", "Mercoledì", "Giovedì", "Venerdì", "Sabato"]
        let giorno = giorni == 0 ? "Oggi" : giorni == 1 ? "Domani" : nomi[(cal.component(.weekday, from: c.quando) + 6) % 7]
        return "\(giorno) \(ComandoChiamata.oraDetta(c.quando))" + (c.motivo.isEmpty ? "" : " · \(c.motivo)")
    }
}

struct SezioneChiamate: View {
    @ObservedObject private var voci = VociChiamate.condivise
    @State private var inProva = false

    var body: some View {
        Section {
            ForEach(VociChiamate.elenco) { v in
                Toggle(v.nome, isOn: Binding(get: { voci.accese[v.id] ?? true }, set: { voci.cambia(v.id, $0) }))
            }
            if voci.programmate.isEmpty {
                LabeledContent("In programma", value: voci.lette ? "nessuna" : "—")
            } else {
                ForEach(voci.programmate) { c in
                    HStack(spacing: 10) {
                        Text(VociChiamate.riga(c)).lineLimit(2)
                        Spacer(minLength: 8)
                        Button("Annulla") { Task { await voci.annulla(c.id) } }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .tint(Color.ciano)
                    }
                }
            }
            Button(inProva ? "Squilla fra 5 secondi: blocchi pure l'iPhone" : "Prova la chiamata") {
                inProva = true
                Task {
                    if await voci.prova() { try? await Task.sleep(for: .seconds(5)) }
                    inProva = false
                }
            }
            .disabled(inProva)
            if let e = voci.errore { Text(e).font(.footnote).foregroundStyle(.orange) }
        } header: { Text("Chiamate") } footer: {
            Text("Quando glielo chiede («Jarvis, chiamami alle 8») e per le voci accese qui, l'iPhone squilla come una telefonata. Se non risponde arriva la notifica di sempre; al polso solo la notifica.")
        }
        .task { await voci.carica() }
    }
}
#endif
