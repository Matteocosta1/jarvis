import Foundation

// ── le finte: fotocamera, microfono, audio e voce coi loro tempi (in millisecondi)
enum Tempi { nonisolated(unsafe) static var camera = 60, traduzione = 60, voce = 60, parlato = 60 }
//«VALOREDETTO»
/// Numeri a caso sempre uguali per lo stesso seme.
struct Caso { var seme: UInt64; mutating func fino(_ n: Int) -> Int { seme = seme &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return Int((seme >> 33) % UInt64(n)) } }
/// Una vista con `seCambia`: il `body` gira a ogni valore; l'azione dell'`.onChange` solo se il valore è cambiato, e a volte SwiftUI la salta.
@MainActor final class VistaFinta {
    let pari = ValoreDetto<Int?>(), iniziale: Bool; var detti: [(Int?, Int?)] = [], ora: Int?, primo: Int?, cambi = 0, nata = false
    init(iniziale: Bool) { self.iniziale = iniziale }
    func mostra(_ v: Int?, salta: Bool) {
        let prima = ora; ora = v; let azione = { (a: Int?, b: Int?) in self.detti.append((a, b)) }
        pari.visto(v, iniziale: iniziale, azione: azione)
        if !nata { nata = true; primo = v; if iniziale { pari.dillo(v, primo: true, azione) }; return }
        guard prima != v else { return }
        cambi += 1; if !salta { pari.dillo(v, azione) }
    }
    func sparisce() { pari.ferma() }
}
@MainActor enum Diario { static var fatti: [String] = []; static func scrivi(_ s: String) { fatti.append(s) } }
func ms(_ n: Int) async { try? await Task.sleep(nanoseconds: UInt64(n) * 1_000_000) }

struct CGImage: Sendable {}
enum MediaType { case video }
enum AVCaptureDevice { nonisolated(unsafe) static var permesso = true; static func requestAccess(for: MediaType) async -> Bool { await ms(2); return permesso } }
@MainActor final class UIApplication { static let shared = UIApplication(); var isIdleTimerDisabled = false }
final class ProcessInfo: @unchecked Sendable {
    static let processInfo = ProcessInfo()
    let isiOSAppOnMac = false
    enum ThermalState { case nominal }
    let thermalState = ThermalState.nominal
    static let thermalStateDidChangeNotification = Notification.Name("calore")
    struct ActivityOptions: OptionSet { let rawValue: Int; static let idleSystemSleepDisabled = Self(rawValue: 1), idleDisplaySleepDisabled = Self(rawValue: 2), userInitiated = Self(rawValue: 4) }
    func beginActivity(options: ActivityOptions, reason: String) -> any NSObjectProtocol { NSObject() }
    func endActivity(_ a: any NSObjectProtocol) {}
}
final class AVAudioSession: @unchecked Sendable {
    enum Category { case playAndRecord, record, playback, ambient }
    enum Mode { case `default`, measurement, spokenAudio }
    struct CategoryOptions: OptionSet { let rawValue: Int; static let defaultToSpeaker = Self(rawValue: 1), duckOthers = Self(rawValue: 2), mixWithOthers = Self(rawValue: 4), allowBluetoothA2DP = Self(rawValue: 8) }
    struct SetActiveOptions: OptionSet { let rawValue: Int; static let notifyOthersOnDeactivation = Self(rawValue: 1) }
    nonisolated(unsafe) static let unica = AVAudioSession()
    static func sharedInstance() -> AVAudioSession { unica }
    var category = Category.ambient, accesa = false, spegnimenti = 0
    func setCategory(_ c: Category, mode: Mode, options: CategoryOptions = []) throws { category = c }
    func setActive(_ si: Bool, options: SetActiveOptions = []) throws { if !si { spegnimenti += 1 }; accesa = si }
}
@MainActor final class Jarvis { static var attivo: Jarvis? = Jarvis(); var richiamoAcceso = false; static func voceScelta() -> Int? { nil } }
enum Impostazioni { static let voceCloud = true, indirizzo = "https://prova.it", idVoceCloud = "x" }
enum Portachiavi { static func leggi() -> String { "" } }
@MainActor enum Suoni { static func errore() {}; static func ascolto() {} }
enum VoceCloud { static func scarica(_ t: String, id: String, url: URL, token: String) async -> (Data?, String?) { await ms(Tempi.voce); return (Data(t.utf8), nil) } }
@MainActor protocol SentePlayer: AnyObject { func finita() }
@MainActor final class AVAudioPlayer {
    let testo: String; weak var delegate: (any SentePlayer)?; private(set) var isPlaying = false
    init(data: Data) throws { testo = String(decoding: data, as: UTF8.self) }
    @discardableResult func play() -> Bool {
        isPlaying = true; Diario.scrivi("parla: " + testo)
        Task { @MainActor in await ms(Tempi.parlato); if self.isPlaying { self.isPlaying = false; self.delegate?.finita() } }
        return true
    }
    func stop() { isPlaying = false }
}
final class AVSpeechUtterance { init(string: String) {}; var voice: Int?; var rate = 0.0 }
let AVSpeechUtteranceDefaultSpeechRate = 0.5
func AVSpeechSynthesisVoice(language: String) -> Int? { nil }
final class Sintesi { enum Quando { case immediate }; var isSpeaking = false; func stopSpeaking(at: Quando) {}; func speak(_ u: AVSpeechUtterance) {} }

// ── la Sentinella
enum PonteSentinella { static func inviaStato(attiva: Bool) {} }
final class MotoreSentinella: @unchecked Sendable {
    private let coda = DispatchQueue(label: "sentinella"); private let chiave = NSLock(); private var _accesa = false
    var accesa: Bool { chiave.lock(); defer { chiave.unlock() }; return _accesa }
    private func metti(_ si: Bool) { chiave.lock(); _accesa = si; chiave.unlock() }
    nonisolated(unsafe) static var risponde = true
    func avvia(quadro: @escaping @Sendable (CGImage, Bool) -> Void, analisi: @escaping @Sendable ([Sentinella.Bersaglio], Data?) -> Void, pronto: @escaping @Sendable (Bool) -> Void) {
        coda.async { usleep(UInt32(Tempi.camera * 1000)); self.metti(Self.risponde); pronto(Self.risponde) }
    }
    func ferma() { coda.async { self.metti(false) } }
    func mostraImmagine(_ si: Bool) {}
    func adattaAlCalore(_ s: ProcessInfo.ThermalState) {}
}
@MainActor final class Sentinella {
    static var condiviso = Sentinella()
    struct Bersaglio: Sendable {}
    final class Strato { var contents: Any? }; final class Vista { let layer = Strato() }
    var attiva = false, problema: String?, presenzaPrima = false, fermaDa: Date?, fermaAvvisata = false, inVista = false, violato = false, bersagli: [Bersaglio] = []
    var restaSveglio: (any NSObjectProtocol)?, calore: (any NSObjectProtocol)?, sorveglianza: Task<Void, Never>?, schermo: Vista?
    let motore = MotoreSentinella()
    func sorveglia() {}
    func nuovoQuadro(_ i: CGImage, notte: Bool) {}
    func nuovaAnalisi(_ b: [Bersaglio], foto: Data?) {}
//«SENTINELLA»
}

// ── l'orecchio dei comandi delle sezioni
@MainActor enum MicrofonoSezioni {
    static var dentro = Set<ObjectIdentifier>()
    static func entra(_ o: AnyObject) { dentro.insert(ObjectIdentifier(o)) }
    static func esce(_ o: AnyObject) { dentro.remove(ObjectIdentifier(o)) }
    static var occupato: Bool { !dentro.isEmpty }
}
@MainActor final class Contenitore { struct Voce { let id: UUID }; var voci: [Voce] = [] }
@MainActor final class Regia { static let condivisa = Regia(); var pila: Contenitore? = Contenitore() }
@MainActor final class OrecchioComandi {
    var comando: ((Int) -> Void)?
    func sorveglia() {}; func smettiDiSorvegliare() {}; func accendi() {}; func spegni() {}
//«ORECCHIO»
}

// ── l'Interprete
struct Lingua { let nome: String, codice: String, locale: String; static let italiano = Lingua(nome: "Italiano", codice: "it", locale: "it-IT") }
struct ComandoVocale { enum Dentro { case interprete }; static func riconosci(_ t: String, serveJarvis: Bool, dentro: Dentro) -> ComandoVocale? { nil } }
final class Ingresso { func outputFormat(forBus: Int) -> Int { 0 }; func removeTap(onBus: Int) {} }
final class MotoreAudio { var isRunning = false; let inputNode = Ingresso(); func prepare() {}; func start() throws { isRunning = true }; func stop() { isRunning = false } }
final class SFSpeechRecognizer: @unchecked Sendable {
    enum Stato { case authorized, denied }
    let isAvailable = true
    static func requestAuthorization(_ b: @escaping @Sendable (Stato) -> Void) { DispatchQueue.global().asyncAfter(deadline: .now() + 0.004) { b(.authorized) } }
}
final class SFSpeechAudioBufferRecognitionRequest { var shouldReportPartialResults = false; func endAudio() {} }
final class SFSpeechRecognitionTask { func cancel() {}; func finish() {} }
final class Orologio { func invalidate() {} }
enum Timer { @MainActor static func vivo(withTimeInterval: Double, repeats: Bool, _ b: @escaping @Sendable (Int) -> Void) -> Orologio { Orologio() } }
@MainActor final class MotoreInterprete: SentePlayer {
    enum Lato { case io, altro }
    enum FaseI { case attesa, ascolto, traduco, parlo }
    struct Scambio { let chi: Lato; let originale: String; var tradotto: String; let ora: String }
    var fase = FaseI.attesa { didSet { if fase == .ascolto { Diario.scrivi("ascolta: " + (lato == .io ? "io" : "altro")) } } }
    var lato = Lato.io, scambi: [Scambio] = [], parziale = "", stato = "", automatico = true
    var suComando: ((ComandoVocale) -> Void)?
    let motore = MotoreAudio(); var riconoscitore: SFSpeechRecognizer?
    static func riconoscitore(_ l: String) -> SFSpeechRecognizer? { SFSpeechRecognizer() }
    static func collega(_ i: Ingresso, formato: Int, a: SFSpeechAudioBufferRecognitionRequest) {}
    static func riconosci(_ r: SFSpeechRecognizer, _ q: SFSpeechAudioBufferRecognitionRequest, esito: @escaping @Sendable (String?, Bool, Bool) -> Void) -> SFSpeechRecognitionTask { SFSpeechRecognitionTask() }
    static func traduci(_ t: String, da: String, a: String) async -> String? { await ms(Tempi.traduzione); return t == "errore" ? nil : "tradotto " + t }
    var richiesta: SFSpeechAudioBufferRecognitionRequest?, compito: SFSpeechRecognitionTask?, timer: Orologio?, turno = 0
    var lingua = Lingua(nome: "Inglese", codice: "en", locale: "en-GB"), lettore: AVAudioPlayer?
    let sintesi = Sintesi(); var attesaVoce: CheckedContinuation<Void, Never>?
    func finita() { rilasciaVoce() }
    /// Il signore parla e la frase finisce.
    func sente(_ t: String) { aggiorna(t, finale: true, errore: false, turno: turno) }
//«INTERPRETE»
}

// ── il Wiretap e DETTA
@MainActor enum WiretapAperto { static var inRegistrazione = false; static func microfono(_ si: Bool) { inRegistrazione = si } }
@MainActor final class Fotogrammi { static let condiviso = Fotogrammi(); func segna(_ s: String) {} }
final class Presa { @discardableResult func metti(_ r: SFSpeechAudioBufferRecognitionRequest?) -> SFSpeechAudioBufferRecognitionRequest? { nil } }
@MainActor final class Wiretap {
    var attivo = false, problema: String?, ripartenzeFallite = 0, confermato: [String] = [], parziale = "", inizio: Date?, fine: Date?, inPausa = false, pausaDa: Date?, pause = 0.0, livello: Float = 0, turno = 0
    let motore = MotoreAudio(), presa = Presa(); var compito: SFSpeechRecognitionTask?; let riconoscitore: SFSpeechRecognizer? = SFSpeechRecognizer()
    func accendiMicrofono(categoria: Bool) throws { try motore.start() }
    func sorveglia() {}; func smettiDiSorvegliare() {}; func nuovaFrase() {}
//«WIRETAP»
}

// ── il Trainer
final class CameraPosa { var esito: ((Int) -> Void)?, esitoOlo: ((Int) -> Void)?; var accesa = false; func ferma() { accesa = false } }
@MainActor final class MotoreAllenatore {
    enum Giunto { case busto, ologramma }
    let camera = CameraPosa(); var avviato = false, inizioSerie = Date(), commento = "", giunto = Giunto.busto, voceInCorso = false, ascoltoComandi = false
    var lettore: AVAudioPlayer?; let sintesi = Sintesi()
    func ricevi(_ p: Int) {}; func riceviOlo(_ s: Int) {}
    func configura(frontale: Bool) { camera.accesa = true }
//«TRAINER»
}
// ── Shazam: l'ascolto (ShazamKit finto: risponde dopo 60 ms, o quando lo si ferma)
enum AVAudioApplication { static func requestRecordPermission() async -> Bool { await ms(4); return true } }
struct Voce: Sendable { var title: String?, artist: String?, subtitle: String?, appleMusicURL: URL?, webURL: URL?, artworkURL: URL?, genres: [String] = [], appleMusicID: String? }
struct Trovato: Sendable { let mediaItems: [Voce] }
enum SHSession { enum Result: Sendable { case match(Trovato), noMatch(Int), error(NSError, Int) } }
let SHErrorDomain = "sh"; enum SHError { enum Code: Int { case matchAttemptFailed = 202 } }
final class SHManagedSession: @unchecked Sendable {
    nonisolated(unsafe) static var aperte = 0
    private let chiave = NSLock(); private var ferma = false
    init() { Self.aperte += 1 }
    private var fermata: Bool { chiave.lock(); defer { chiave.unlock() }; return ferma }
    func prepare() async { await ms(15) }
    func result() async -> SHSession.Result { for _ in 0..<20 { if fermata { return .noMatch(0) }; await ms(3) }; return .match(Trovato(mediaItems: [Voce(title: "Popstar", artist: "Sfera")])) }
    func cancel() { chiave.lock(); if !ferma { ferma = true; Self.aperte -= 1 }; chiave.unlock() }
}
final class UnaVolta: @unchecked Sendable { private let l = NSLock(); private var u = false; func prendi() -> Bool { l.lock(); defer { l.unlock() }; if u { return false }; u = true; return true } }
enum Musica {
    struct Brano: Sendable { let titolo: String, artista: String, album: String?, appleMusic: URL?, web: URL?, copertina: URL?, generi: [String], appleMusicID: String? }
    enum Esito: Sendable { case trovato(Brano), nessuno, errore(String) }
//«RICONOSCI»
}
@MainActor enum AscoltoShazam {
//«SHAZAM»
}

// ── la musica
protocol PlayableMusicItem {}
struct Brano: PlayableMusicItem { let nome: String }
struct MusicRecentlyPlayedRequest<T> { struct Risposta { let items: [Brano] }; var limit = 0; init() {}; func response() async throws -> Risposta { Risposta(items: [Brano(nome: "recente")]) } }
typealias Song = Brano
enum ChiamataJarvis { nonisolated(unsafe) static var attiva = false }
enum CatalogoMusica { static let senzaPermesso = "permesso", nonRisponde = "no"; static func autorizzato() async -> Bool { await ms(2); return true } }
@MainActor final class ApplicationMusicPlayer {
    struct Queue { var entries: [Brano]; init(for b: [Brano]) { entries = b }; init<T: PlayableMusicItem>(for b: [T], startingAt: T?) { entries = b.compactMap { $0 as? Brano } } }
    var queue = Queue(for: [Brano]()) { didSet { isPreparedToPlay = false } }
    var isPreparedToPlay = false, suona = false
    func prepareToPlay() async throws { await ms(Tempi.camera); isPreparedToPlay = true }
    func play() async throws { await ms(20); suona = true; Diario.scrivi("suona " + (queue.entries.first?.nome ?? "")) }
    func pause() { suona = false }
    func stop() { suona = false }
}
@MainActor final class LettoreMusica {
    let lettore = ApplicationMusicPlayer(); var fermataDaJarvis = false, fermataDa: Date?, errore: String?, codaMessa = false
    var suona: Bool { lettore.suona }
    func aggiorna() {}
    static func preparaAudio() {}
//«MUSICA»
}

// ── le prove
@main struct Prove {
    nonisolated(unsafe) static var giuste = 0, male = 0
    static func ok(_ c: Bool, _ cosa: String) { if c { giuste += 1 } else { male += 1; print("✗ " + cosa) } }
    @MainActor static func main() async {
        let s = AVAudioSession.sharedInstance()
        // 1 · la Sentinella chiusa in ogni momento mentre la fotocamera parte
        for d in stride(from: 0, through: 120, by: 6) {
            Sentinella.condiviso = Sentinella(); let t = Sentinella.condiviso
            let a = Task { @MainActor in await t.avvia() }
            await ms(d); t.ferma(); let r = await a.value; await ms(20)
            ok(!t.attiva && !t.motore.accesa && !UIApplication.shared.isIdleTimerDisabled, "Sentinella chiusa dopo \(d) ms: resta accesa")
            ok(r == false || d > 40, "Sentinella chiusa dopo \(d) ms: dice d'essere accesa"); ok(t.problema == nil, "Sentinella chiusa dopo \(d) ms: dà un errore")
            // chiusa e riaperta al volo: alla fine è accesa, una volta sola
            let b = Task { @MainActor in await t.avvia() }; await ms(d / 2); t.ferma(); await ms(3); let c = Task { @MainActor in await t.avvia() }
            _ = await b.value; let u = await c.value; await ms(20)
            ok(u && t.attiva && t.motore.accesa, "Sentinella riaperta al volo (\(d / 2) ms): non si accende"); t.ferma(); await ms(5)
            ok(!t.attiva && !t.motore.accesa, "Sentinella riaperta e chiusa: resta accesa")
        }
        MotoreSentinella.risponde = false; Sentinella.condiviso = Sentinella(); let rotta = await Sentinella.condiviso.avvia(); MotoreSentinella.risponde = true
        ok(!rotta && Sentinella.condiviso.problema != nil, "Sentinella senza fotocamera: lo deve dire")
        // 2 · l'orecchio delle sezioni: dietro non si accende, nemmeno se l'accensione era in attesa
        for d in stride(from: 0, through: 60, by: 10) {
            let o = OrecchioComandi(); let a = Task { @MainActor in await ms(30); o.avvia() }
            await ms(d); o.vaDietro(); await a.value
            ok(!MicrofonoSezioni.occupato, "Orecchio: sezione dietro dopo \(d) ms, il microfono resta suo"); o.tornaDavanti(); o.avvia()
            ok(MicrofonoSezioni.occupato, "Orecchio: tornata davanti non ascolta"); o.ferma(); ok(!MicrofonoSezioni.occupato, "Orecchio: fermato, il microfono resta suo")
        }
        // 2 bis · la sezione chiusa resta viva finché non è scesa (`.onDisappear` arriva dopo): il suo avvio, rimasto in attesa, non accende più il microfono
        let pila = Regia.condivisa.pila!
        for d in [0, 5, 10, 60, 75] { for tornata in [false, true] {
            let id = UUID(), prima = UUID(); pila.voci = [.init(id: prima), .init(id: id)]
            let o = OrecchioComandi(); o.sezione = id; o.comando = { _ in }; if tornata { o.vaDietro(); o.tornaDavanti() }
            let a = Task { @MainActor in await ms(35); o.avvia() }
            await ms(d); pila.voci.removeAll { $0.id == id }; await a.value; await ms(3)
            ok(MicrofonoSezioni.occupato == (d > 35), "Orecchio: sezione chiusa dopo \(d) ms (tornata: \(tornata)), microfono \(MicrofonoSezioni.occupato)")
            // riaperta subito: è un'altra, la sua orecchia sente
            let nuova = UUID(), n = OrecchioComandi(); pila.voci.append(.init(id: nuova)); n.sezione = nuova; n.avvia(); ok(n.attivo, "Orecchio: la sezione riaperta non ascolta"); n.congeda()
            o.congeda(); ok(!MicrofonoSezioni.occupato && o.comando == nil, "Orecchio: sezione chiusa, il microfono o la sezione restano lì"); o.avvia(); ok(!MicrofonoSezioni.occupato, "Orecchio: congedato si riaccende")
        } }
        pila.voci = []; let sciolto = OrecchioComandi(); sciolto.avvia(); ok(sciolto.attivo, "Orecchio fuori dal contenitore: non ascolta"); sciolto.congeda()
        // 3 · l'Interprete: chiuso senza lingua non tocca l'audio del «Jarvis» in attesa
        Jarvis.attivo!.richiamoAcceso = true; try? s.setActive(true); s.spegnimenti = 0
        let vuoto = MotoreInterprete(); vuoto.ferma(); vuoto.ferma()
        ok(s.spegnimenti == 0 && s.accesa, "Interprete chiuso senza lingua: spegne l'audio e JARVIS resta sordo"); Jarvis.attivo!.richiamoAcceso = false
        // una frase tradotta, detta e poi il turno dell'altro: come sempre
        Diario.fatti = []; let giusto = MotoreInterprete(); giusto.ascolta(.io, lingua: giusto.lingua); giusto.sente("ciao"); await ms(260)
        ok(Diario.fatti == ["ascolta: io", "parla: tradotto ciao", "ascolta: altro"], "Interprete, il giro normale: \(Diario.fatti)"); giusto.ferma()
        ok(!s.accesa && giusto.fase == .attesa, "Interprete fermato: l'audio resta preso"); s.spegnimenti = 0; giusto.ferma(); ok(s.spegnimenti == 0, "Interprete fermato due volte: spegne due volte")
        // chiuso in ogni momento: dopo, né voce né microfono
        for d in stride(from: 0, through: 230, by: 7) {
            let m = MotoreInterprete(); m.ascolta(.io, lingua: m.lingua); m.sente("ciao"); await ms(d); m.ferma(); Diario.fatti = []; await ms(260)
            ok(Diario.fatti.isEmpty && m.fase == .attesa && !m.motore.isRunning, "Interprete chiuso dopo \(d) ms: \(Diario.fatti) \(m.fase)")
            ok(m.attesaVoce == nil, "Interprete chiuso dopo \(d) ms: la voce resta appesa"); ok(!s.accesa, "Interprete chiuso dopo \(d) ms: l'audio resta preso")
            if d > 80 { ok(m.scambi.first?.tradotto == "tradotto ciao", "Interprete chiuso dopo \(d) ms: la traduzione si perde") }
        }
        for frase in ["annuncia", "ripeti"] { for d in stride(from: 0, through: 110, by: 10) {
            let m = MotoreInterprete(); m.scambi = [.init(chi: .io, originale: "a", tradotto: "b", ora: "")]
            if frase == "annuncia" { m.annuncia("Inglese, Sir.") } else { m.ripeti(m.lingua) }
            await ms(d); m.ferma(); Diario.fatti = []; await ms(140); ok(Diario.fatti.isEmpty && m.fase == .attesa, "Interprete, \(frase) e chiuso dopo \(d) ms: \(Diario.fatti)")
        } }
        let sbagliato = MotoreInterprete(); sbagliato.ascolta(.io, lingua: sbagliato.lingua); sbagliato.sente("errore"); await ms(100)
        ok(sbagliato.scambi.first?.tradotto == "(traduzione non riuscita)" && sbagliato.fase == .attesa, "Interprete senza cervello: non lo dice"); sbagliato.ferma()
        // 4 · il Trainer: chiuso mentre la voce arriva non parla; riaperto sì
        for d in stride(from: 0, through: 60, by: 10) {
            let t = MotoreAllenatore(); await t.avvia(); let p = Task { @MainActor in await t.parla("Schiena allineata.") }
            await ms(d); t.ferma(); Diario.fatti = []; await p.value; await ms(70); ok(Diario.fatti.isEmpty && !t.camera.accesa, "Trainer chiuso dopo \(d) ms: \(Diario.fatti)")
            await t.avvia(); await t.parla("Eccomi."); ok(Diario.fatti == ["parla: Eccomi."] && t.camera.accesa, "Trainer riaperto: \(Diario.fatti)"); t.ferma()
        }
        // 5 · Shazam finito: l'audio si spegne, tranne se è del «Jarvis» in attesa o di una sezione
        for (richiamo, sezione) in [(false, false), (true, false), (false, true)] {
            let o = OrecchioComandi(); if sezione { o.avvia() }
            Jarvis.attivo!.richiamoAcceso = richiamo; try? s.setCategory(.playAndRecord, mode: .default, options: []); try? s.setActive(true); s.spegnimenti = 0
            await AscoltoShazam.chiudiMicrofono(); ok((s.spegnimenti == 1) == (!richiamo && !sezione), "Shazam finito (Jarvis \(richiamo), sezione \(sezione)): spegnimenti \(s.spegnimenti)"); o.ferma()
        }
        // …e fermata (FERMA, o la sezione chiusa) in ogni momento: torna subito, niente canzone, nessun ascolto lasciato aperto
        for d in stride(from: 3, through: 113, by: 5) {
            let t0 = Date(); let a = Task { () -> String in switch await Musica.riconosci(secondi: 12) { case .trovato(let b): return b.titolo; case .nessuno: return "-"; case .errore(let e): return e } }
            await ms(d); let gia = Date().timeIntervalSince(t0) > 0.075; Musica.ferma(); let t1 = Date(); let r = await a.value
            ok(r == "-" || (gia && r == "Popstar"), "Shazam fermata dopo \(d) ms: \(r)"); ok(Date().timeIntervalSince(t1) < 0.06, "Shazam fermata dopo \(d) ms: continua per \(Int(Date().timeIntervalSince(t1) * 1000)) ms")
            await ms(5); ok(SHManagedSession.aperte == 0, "Shazam fermata dopo \(d) ms: \(SHManagedSession.aperte) ascolti aperti")
        }
        if case .trovato(let b) = await Musica.riconosci(secondi: 12) { ok(b.titolo == "Popstar", "Shazam: \(b.titolo)") } else { ok(false, "Shazam non riconosce più") }
        Jarvis.attivo!.richiamoAcceso = false
        // 6 · la musica: un brano scelto e Musica chiusa (o in pausa) in ogni momento mentre parte: non suona; scelto un altro, suona quello
        for d in stride(from: 0, through: 120, by: 6) { for modo in ["chiusa", "pausa"] {
            let l = LettoreMusica(); let m = Task { @MainActor in await l.metti([Brano(nome: "uno")], da: nil) }; await ms(d)
            if modo == "chiusa" { l.ferma() } else { l.pausa() }
            await m.value; await ms(5); ok(!l.suona, "Musica, \(modo) dopo \(d) ms: parte lo stesso")
            await l.play(); ok(l.suona, "Musica, \(modo) e poi play: non suona"); l.ferma()
            let a = Task { @MainActor in await l.metti([Brano(nome: "uno")], da: nil) }; await ms(d); l.ferma(); await ms(3)
            let b = Task { @MainActor in await l.metti([Brano(nome: "due")], da: nil) }; await a.value; await b.value; await ms(5)
            ok(l.suona && l.lettore.queue.entries.first?.nome == "due", "Musica chiusa dopo \(d) ms e un altro brano: suona \(l.suona) \(l.lettore.queue.entries.first?.nome ?? "")"); l.ferma()
        } }
        // 7 · DETTA fermato in ogni momento mentre parte: microfono a JARVIS e audio spento; col Wiretap che registra dietro, a lui non succede niente
        for conWiretap in [false, true] { for d in stride(from: 0, through: 330, by: 15) {
            let w = Wiretap(); if conWiretap { await w.avvia(); ok(w.attivo && WiretapAperto.inRegistrazione && s.accesa, "Wiretap: non parte") }
            s.spegnimenti = 0; let dettato = Wiretap(); let a = Task { @MainActor in await dettato.avvia() }; await ms(d); dettato.ferma(); await a.value; await ms(2)
            ok(!dettato.attivo && !dettato.motore.isRunning, "DETTA fermato dopo \(d) ms: ascolta lo stesso")
            ok(WiretapAperto.inRegistrazione == conWiretap && UIApplication.shared.isIdleTimerDisabled == conWiretap, "DETTA fermato dopo \(d) ms (Wiretap \(conWiretap)): il microfono resta a chi non deve")
            if conWiretap {
                ok(w.attivo && s.accesa && s.spegnimenti == 0, "DETTA fermato dopo \(d) ms: spegne il Wiretap che registra"); w.ferma()
                ok(!WiretapAperto.inRegistrazione && !s.accesa && !UIApplication.shared.isIdleTimerDisabled, "Wiretap fermato: il microfono resta suo")
            } else if d > 300 { ok(!s.accesa, "DETTA fermato: l'audio resta preso") }
        } }
        do { let lasciato = Wiretap(); await lasciato.avvia() }                     // una pagina sparita senza fermarlo: non blocca gli altri
        let dopo = Wiretap(); await dopo.avvia(); dopo.ferma(); ok(!WiretapAperto.inRegistrazione && !s.accesa, "DETTA: uno sparito tiene il microfono per sempre")
        // 8 · `seCambia`: SwiftUI salta le azioni a caso (il `body` gira lo stesso). Alla fine è detto l'ultimo valore, ogni azione riparte da dove era arrivata
        // quella prima, nessuna due volte; niente saltato = uguale a `.onChange`; sparita la vista, più niente
        await withTaskGroup(of: Void.self) { g in
            for seme in 0..<400 { g.addTask { @MainActor in
                var caso = Caso(seme: UInt64(seme) &* 7_919 &+ 3); let salti = [0, 25, 60, 100][seme % 4], v = VistaFinta(iniziale: seme % 3 == 0), via = seme % 10 == 9
                for _ in 0..<(3 + caso.fino(9)) { v.mostra(caso.fino(4) == 0 ? nil : caso.fino(3), salta: caso.fino(100) < salti); await ms(caso.fino(5) == 0 ? 140 + caso.fino(260) : caso.fino(12)) }
                let erano = v.detti.count; if via { v.sparisce() }
                await ms(520); let d = v.detti, chi = "seCambia, storia \(seme) (saltate \(salti) su 100)"
                if via { ok(d.count == erano, chi + ": dice ancora a vista sparita"); return }
                let ultimo: Int? = d.isEmpty ? v.primo : d[d.count - 1].1
                ok(ultimo == v.ora, chi + ": resta indietro, \(String(describing: d.last)) e adesso è \(String(describing: v.ora))")
                ok(zip(d, d.dropFirst()).allSatisfy { $0.1 == $1.0 } && d.dropFirst(seme % 3 == 0 ? 1 : 0).allSatisfy { $0.0 != $0.1 }, chi + ": salta un passo o si ripete, \(d)")
                if salti == 0 { ok(d.count == v.cambi + (seme % 3 == 0 ? 1 : 0), chi + ": \(d.count) azioni per \(v.cambi) cambi") }
            } }
        }
        let l = LettoreMusica(); await l.playPausa(); ok(l.suona, "Musica, play con la coda vuota: non riparte dai recenti"); await l.playPausa(); ok(!l.suona, "Musica, pausa: suona ancora")
        print(male == 0 ? "TUTTE VERDI \(giuste)" : "ROSSE \(male) su \(giuste + male)")
    }
}
