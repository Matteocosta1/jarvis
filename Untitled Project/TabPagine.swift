#if os(iOS)
import SwiftUI
import UIKit
import Combine
import CoreGraphics
import Network
import CoreTelephony
import WatchConnectivity
import QuartzCore

// MARK: - 13.7 · PAGINE, LA TAB BASSA
// Il signore (21 nov): «una tab piccolina come quella in alto a destra, in basso a sinistra accanto a IN ATTESA, che non copra niente,
// con dentro le pagine olografiche», «che le puoi scorrere come le canzoni… tipo dischi», «all'avvio si forma in contemporanea con il
// caricamento delle icone di SISTEMI, dentro un caricamento velocissimo di tutte le icone come uno sfoglio, poi sparisce; si richiama
// con lo swipe verso destra», «in alto, con ora e batteria, l'Apple Watch connesso, la sua batteria, la rete». Scelte del signore:
// LUNGA (00:20), i tasti ALTA da 11 punti (00:49), piccola anche lei con «k/N» (00:27), trasparenza 55 % piccola e 60 % aperta, chiusa
// con lo swipe anche da piccola (01:04). Tutto come il mockup «JARVIS Approvato» (RIEPILOGO). 22 nov 02:0x, il signore: tutto in
// questa build. 23 nov (il signore: «fai le 38 miniature, le prendi dalle sezioni vere, uguali al mockup»): la miniatura di ogni
// pagina è quella fissa della sua sezione (Assets «Miniatura-<nome>», le stesse del mockup): niente più foto delle pagine.

/// La batteria dell'Apple Watch, mandata dall'app del polso (PonteOrologio.mandaBatteria) quando si sveglia o cambia.
@MainActor
final class StatoPolso: ObservableObject {
    static let condiviso = StatoPolso()
    @Published private(set) var batteria: Int?
    @Published private(set) var carica = false
    private(set) var quando = Date.distantPast
    /// 14.0 (34): il battito misurato adesso dall'orologio («MISURA ADESSO» del Cuore), o perché non c'è.
    @Published private(set) var battito: Int?
    @Published private(set) var battitoQuando: Date?
    @Published private(set) var erroreBattito: String?

    /// Dal ponte con l'orologio (fuori dal main actor): si prendono solo i numeri, poi si passa al main actor.
    nonisolated static func ricevi(_ m: [String: Any]) {
        if let v = m["polso_battito"] as? Double {
            let t = (m["quando"] as? Double).map { Date(timeIntervalSince1970: $0) } ?? Date()
            let bpm = Int(v.rounded())
            Task { @MainActor in StatoPolso.condiviso.misurato(bpm, nil, t) }
            return
        }
        if let e = m["polso_battito_errore"] as? String {
            let t = (m["quando"] as? Double).map { Date(timeIntervalSince1970: $0) } ?? Date()
            Task { @MainActor in StatoPolso.condiviso.misurato(nil, e, t) }
            return
        }
        guard let b = m["polso_batteria"] as? Int else { return }
        let c = m["polso_carica"] as? Bool ?? false
        let t = (m["quando"] as? Double).map { Date(timeIntervalSince1970: $0) } ?? Date()
        Task { @MainActor in StatoPolso.condiviso.aggiorna(b, c, t) }
    }

    private func misurato(_ bpm: Int?, _ errore: String?, _ t: Date) {
        if let bpm { battito = bpm }
        erroreBattito = errore
        battitoQuando = t
    }

    private func aggiorna(_ b: Int, _ c: Bool, _ t: Date) {
        guard t >= quando else { return }                     // una notizia vecchia arrivata in coda dopo una nuova: no
        batteria = b
        carica = c
        quando = t
    }

    /// L'orologio c'è: abbinato, con l'app di JARVIS, e raggiungibile adesso o sentito da meno di mezz'ora.
    var collegato: Bool {
        guard WCSession.isSupported() else { return false }
        let s = WCSession.default
        guard s.activationState == .activated, s.isPaired, s.isWatchAppInstalled else { return false }
        return s.isReachable || Date().timeIntervalSince(quando) < 1800
    }
}

/// La rete come la sa l'iPhone (NWPathMonitor e il tipo di rete dati): Wi-Fi, 5G / 4G / 3G, oppure nessuna. Le tacche del segnale
/// no: iOS non le dà alle app.
@MainActor
final class ReteTab: ObservableObject {
    static let condivisa = ReteTab()
    enum Tipo: Equatable { case wifi, dati(String), nessuna }
    @Published private(set) var tipo: Tipo = .wifi
    private let monitor = NWPathMonitor()
    private let telefonia = CTTelephonyNetworkInfo()
    private var avviata = false

    func avvia() {
        guard !avviata else { return }
        avviata = true
        monitor.pathUpdateHandler = ReteTab.gestore(self)
        monitor.start(queue: DispatchQueue(label: "jarvis.rete.tab"))
    }

    /// Il gestore gira sulla coda della rete: legge solo il percorso e passa al main actor.
    nonisolated private static func gestore(_ rete: ReteTab) -> @Sendable (NWPath) -> Void {
        { percorso in
            let su = percorso.status == .satisfied
            let wifi = percorso.usesInterfaceType(.wifi) || percorso.usesInterfaceType(.wiredEthernet)
            Task { @MainActor in rete.aggiorna(su: su, wifi: wifi) }
        }
    }

    private func aggiorna(su: Bool, wifi: Bool) {
        if !su { tipo = .nessuna; return }
        if wifi { tipo = .wifi; return }
        let r = telefonia.serviceCurrentRadioAccessTechnology?.values.first ?? ""
        if r == CTRadioAccessTechnologyNR || r == CTRadioAccessTechnologyNRNSA { tipo = .dati("5G") }
        else if r == CTRadioAccessTechnologyLTE { tipo = .dati("4G") }
        else if r.isEmpty { tipo = .dati("DATI") }
        else if r == CTRadioAccessTechnologyEdge || r == CTRadioAccessTechnologyGPRS { tipo = .dati("2G") }
        else { tipo = .dati("3G") }
    }
}

/// Lo stato della tab: se c'è, piccola o aperta, fissata, l'avvio, le carte, le miniature. Le misure della schermata le scrive
/// ContentView (coordinate della finestra): da lì si calcola il posto, come `zona()` del mockup.
@MainActor
final class Pagine: ObservableObject {
    static let condivisa = Pagine()

    // la tab
    @Published private(set) var su = false {
        // 15.0 (4): aperta, parte il conto dei 10 secondi (e la misura della tab che esce); chiusa, il conto si ferma
        didSet {
            guard su != oldValue else { return }
            if su { programmaNascondi(); if avvio == nil { Fotogrammi.condiviso.tab("bassa") } } else { annullaNascondi() }
        }
    }
    @Published private(set) var piccola = false
    /// 5 dic · ZOOM A DUE DITA (il signore, 05:14: «anche su quella bassa ha senso, così scelgo meglio le pagine da chiudere, e il
    /// Cover Flow è più visibile e cool»; 06:20: «si ingrandisce un po', il giusto»): la misura della tab (1 la sua, fino a 1,5); resta
    /// finché lui non la cambia.
    @Published var scala: CGFloat = 1

    /// La misura grande che resta tutta nello schermo (cresce dall'angolo in alto a sinistra: a destra e in basso c'è il limite).
    var zoomMassimo: CGFloat {
        let q = posto()
        let w = FasciaAlta.finestra?.bounds.width ?? 390, h = FasciaAlta.finestra?.bounds.height ?? 844
        guard q.width > 0, q.height > 0 else { return 1 }
        return min(ZoomTab.grande, max(1, min((w - q.minX - 10) / q.width, (h - q.minY - 90) / q.height)))
    }

    /// 5 dic · per la voce («pagina dopo», «apri questa pagina», «chiudi questa pagina»): le pagine nell'ordine delle carte, l'ultima
    /// stata davanti e come aprirne o chiuderne una. Li mette lo strato (StratoPagine).
    var ordine: [UUID] = []
    var indiceUltima = 0
    var apriPagina: ((UUID) -> Void)?
    var chiudiPagina: ((UUID) -> Void)?
    /// 14.0 (31) · le sezioni che stanno nella 3V: restano aperte, ma la loro carta non è qui (una sezione sta in un posto solo).
    @Published var in3V: Set<UUID> = []
    /// La misura di una carta nella finestra (anche con la tab pizzicata): l'ologramma del ritorno è grande così.
    var misuraCarta = CGSize(width: 52, height: 70)
    /// 14.0 (31) · il ritorno dalla 3V: la tab bassa si accende (1 la presa, 2 l'ologramma sopra, 3 il lampo dell'arrivo, 0 spenta).
    @Published var bersaglio = 0 {
        didSet { if bersaglio != oldValue, bersaglio != 0 { programmaNascondi() } }   // 15.0 (4): una carta che arriva conta
    }
    /// La carta al centro adesso.
    private var alCentro: Int? {
        guard su, avvio == nil, !ordine.isEmpty else { return nil }
        return max(0, min(ordine.count - 1, Int(offAdesso(Date()).rounded())))
    }

    /// «Pagina dopo» / «pagina prima»: la carta accanto al centro, con lo scatto della ruota. Falso se non c'è.
    @discardableResult
    func sposta(_ passo: Int) -> Bool {
        guard let k = alCentro else { return false }
        let a = k + passo
        guard ordine.indices.contains(a) else { return false }
        stringi(false)
        vaiA(a, totale: ordine.count)
        return true
    }

    /// 14.0 (30) · «lanciala nella tab» (il signore, 17:41: «lo mettiamo anche vocale perché siamo dei pazzi»): la pagina al centro
    /// vola nella 3V come lanciata col dito (LibroPagine la prende e la lancia). Falso: niente da lanciare (piccola, vuota, l'avvio).
    @Published private(set) var lancioVoce = 0
    func lancia() -> Bool {
        guard su, avvio == nil, !piccola, alCentro != nil, !Trascina.condiviso.attiva else { return false }
        lancioVoce += 1
        return true
    }

    /// 14.0 (31) · «su il meteo»: la carta della sezione va al centro (lo scatto della ruota; piccola, la tab si riapre) e appena
    /// arrivata vola nella 3V. Falso: la sezione non è tra le carte.
    func lancia(id: UUID) -> Bool {
        guard su, avvio == nil, let i = ordine.firstIndex(of: id), !Trascina.condiviso.attiva else { return false }
        var attesa = 0.0
        if piccola { stringi(false); attesa = 0.35 }
        let ora = offAdesso(Date())
        if abs(ora - Double(i)) > 0.01 {
            vaiA(i, totale: ordine.count)
            attesa = max(attesa, min(0.52, 0.22 + 0.09 * abs(Double(i) - ora)))
        }
        guard attesa > 0 else { return lancia() }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(attesa + 0.05))
            if !self.lancia() { Suoni.errore() }
        }
        return true
    }

    /// «Apri questa pagina»: quella al centro, come un tocco su di lei.
    @discardableResult
    func apriAlCentro() -> Bool {
        guard let k = alCentro, let apriP = apriPagina else { return false }
        let id = ordine[k]
        chiudi(muto: true)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(120))
            apriP(id)
        }
        return true
    }

    /// «Chiudi questa pagina»: quella al centro se ne va (la sezione si chiude), le altre si stringono.
    @discardableResult
    func chiudiAlCentro() -> Bool {
        guard let k = alCentro, let chiudiP = chiudiPagina else { return false }
        let n = ordine.count
        Suoni.filoVia()
        chiudiP(ordine[k])
        vaiA(min(k, max(0, n - 2)), totale: max(1, n - 1))
        return true
    }

    /// «Pagine grandi», «pagine normali»: la stessa molla del pizzico.
    func zoom(_ grande: Bool) {
        let m: CGFloat = grande ? min(ZoomTab.grande, zoomMassimo) : 1
        withAnimation(ZoomTab.molla) { scala = m }
        ZoomTab.tocca(false)
    }
    @Published private(set) var fissa = false {
        didSet { if fissa != oldValue { if fissa { annullaNascondi() } else { programmaNascondi() } } }   // 15.0 (4)
    }
    /// 14.0 (29): il dito è appoggiato su una carta: lì la pressione lunga aggancia la carta (ologramma) e non fissa la tab; tenuta
    /// ferma e lasciata, la tab si fissa all'alzarsi del dito (Trascina).
    var ditoSuCarta = false
    @Published private(set) var nataDa = Date()
    /// Si sta chiudendo: chiusa da lui o da sola (15.0 (8): tutte e due scivolano dritte oltre il bordo sinistro).
    enum Chiusura: Equatable { case via, muto }
    @Published private(set) var chiusura: Chiusura?
    /// L'avvio: le icone di tutte le sezioni che scorrono come dischi, da «interface» a «operational».
    struct Avvio: Equatable {
        let nomi: [String]
        let icone: [String]
        let da: Date
        let durata: Double
        var pronte = false
    }
    @Published private(set) var avvio: Avvio?

    // le carte (Cover Flow): `off` è la carta al centro (anche a metà fra due)
    @Published var off: Double = 0
    struct Corsa: Equatable { let da: Double, a: Double, inizio: Date, durata: Double }
    @Published private(set) var corsa: Corsa?
    /// 23 nov (il signore, 05:30: «prendi le miniature, fai le 38 miniature, le prendi dalle sezioni vere… e ogni volta che c'è
    /// una sezione, c'è aperto Mail, lì ci va la miniatura di Mail»): le carte dell'avvio, già decodificate fuori dal thread principale
    /// prima di «interface» (lo sfoglio velocissimo non perde fotogrammi); finito l'avvio non restano in memoria.
    @Published private(set) var miniAvvio: [String: UIImage] = [:]
    /// Quale preparazione delle miniature dell'avvio vale (una più vecchia non le tocca).
    private var giroMini = 0

    // le misure della schermata (coordinate della finestra), scritte da ContentView
    var anello: (rett: CGRect, angoli: [Double], raggio: CGFloat, lato: CGFloat)?
    var fase: CGRect = .zero
    var tele: CGRect = .zero
    var sugg: CGRect = .zero
    var chatAlto: CGFloat?
    /// 13.9 (19) · issue 24: dove finisce la chat e se la tastiera è aperta (allora la tab si apre sopra la chat, in alto a sinistra).
    var chatBasso: CGFloat?
    var tastiera = false { didSet { if tastiera != oldValue { tastieraCambiata = Date() } } }
    /// 13.9 (25) (il signore, 29 nov 00:33: «la tab bassa aperta in tastiera è diversa da quella aperta in home: voglio siano
    /// identiche»): UNA misura sola, quella della schermata principale presa solo a schermata ferma (tastiera chiusa da almeno
    /// 1 s: mai durante lo scorrimento della tastiera e del reattore). Con la tastiera la tab, grande o piccola, ha esattamente questa misura.
    /// Prima (13.9 (20)–(24)) la grande prendeva la più grande mai vista (cresceva soltanto: un calcolo di passaggio la gonfiava
    /// per sempre) e la piccola un'altra misura salvata anche durante il passaggio. Ricordata anche fra un avvio e l'altro.
    private var misuraCasa: CGSize? = {
        let w = UserDefaults.standard.double(forKey: "tabBassaCasaW"), h = UserDefaults.standard.double(forKey: "tabBassaCasaH")
        return w > 0 && h > 0 ? CGSize(width: w, height: h) : nil
    }()
    private var tastieraCambiata = Date.distantPast
    /// Dove sta la tab adesso e dove i suoi tre tasti (un tocco fuori la rimpicciolisce; sui tasti fanno solo il loro).
    var rett: CGRect = .zero
    var rettTasti: CGRect = .zero
    private var zonaPiccola: CGRect?
    private var suTasti = false
    private(set) var fissataAlle = Date.distantPast
    private var giro = 0

    static let altaPiccola: CGFloat = 72
    /// 13.8 (4): la tab non è mai più stretta della sua riga di stato (misurata dalla tab: cresce soltanto, così non si muove).
    @Published private(set) var rigaMin: CGFloat = 0

    /// La riga di stato alla sua misura naturale `w`: la tab le lascia sempre posto (10 a sinistra e 8 a destra; la riga ne esce 3 a
    /// sinistra e 1 a destra, così i tasti stanno a 7 punti dal bordo come l'ora, 14.0 (35)).
    func misuraRiga(_ w: CGFloat) {
        let serve = (w - 4 + 18 + 1).rounded(.up)
        if serve > rigaMin { rigaMin = serve }
    }
    /// Metà della riga di telemetria più lunga (21 lettere × 6,8 punti).
    static let mezzaTelemetria: CGFloat = 21 * 6.8 / 2

    private init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        // le foto delle pagine delle build di prima (Caches/PagineFoto): non servono più, via dal telefono
        Task.detached(priority: .background) { Pagine.togliFotoVecchie() }
    }

    // MARK: il posto

    /// La tasca in basso a sinistra fra la colonna di icone di sinistra (sopra), la riga «Mi parli…» (sotto) e IN ATTESA (a destra):
    /// LUNGA con i tasti ALTA (parte 30 punti più su), larga fino alle scritte, alta al massimo 164.
    func zona() -> CGRect {
        let S: CGFloat = 10
        // 13.9 (19) · ISSUE 24 (il signore, 28 nov: «con la tastiera la tab alta la posso aprire, la bassa no: voglio poterla aprire»).
        // 13.9 (20) (il signore, 04:59–05:10: «si apre sopra quella alta», «tutte e due grandi si toccano», «l'esatta misura di quando
        // la tastiera è chiusa, punto»): con la tastiera la tab ha ESATTAMENTE la misura che ha a tastiera chiusa (l'ultima misurata
        // lì) e sta in basso a sinistra, appoggiata al fondo della chat. FILO non cambia. Come il mockup (Telefono v19)
        if tastiera, let a = chatAlto {
            let m = misuraCasa ?? CGSize(width: max(90, rigaMin, 212), height: 134 + 30)
            let fondo = chatBasso ?? (a + 200)
            return CGRect(x: S, y: (fondo - m.height).rounded(), width: max(m.width, rigaMin), height: m.height)
        }
        // 13.8 (il signore, 22 nov: «la tab bassa si muove a caso»): la riga sotto lo stato (TelemetriaHUD) cambia ogni 2,5 s e
        // ha lunghezze diverse; la tab la seguiva e si allargava e stringeva. Ora si ferma prima della più lunga (MEMORIA SINCRONIZZATA
        // / ELABORAZIONE IN CORSO, 21 lettere da 6,8 punti: monospaziato 8 punti con tracking 2), centrata dove sta la riga: non si muove più
        var sinistre: [CGFloat] = []
        if fase.width > 0 && fase.height > 0 { sinistre.append(fase.midX - 10 * 11.2 / 2) }   // anche lo stato: il più lungo (LA ASCOLTO)
        if tele.width > 0 && tele.height > 0 { sinistre.append(tele.midX - Pagine.mezzaTelemetria) }
        let destra = min(S + 212, (sinistre.min().map { $0 - 6 } ?? S + 140) + 8)
        var giu: CGFloat = chatAlto.map { $0 - 6 } ?? 600
        if sugg.width > 0 { giu = min(giu, sugg.minY - 5) }   // 13.8: sempre (una frase corta non la fa più allungare)
        var colonna: [CGFloat] = []
        if let a = anello, a.lato > 0 {
            let s = a.rett.height / a.lato, mezzo = 19 * s
            for ang in a.angoli {
                let x = a.rett.midX + s * a.raggio * CGFloat(cos(ang)), y = a.rett.midY + s * a.raggio * CGFloat(sin(ang))
                if x - mezzo < S + 60 && y + mezzo < giu { colonna.append(y + mezzo) }
            }
        }
        let alto = (colonna.max().map { $0 + 4 } ?? giu - 112) - 10 - 30
        let h = min(134 + 30, giu - alto)
        let z = CGRect(x: S, y: alto.rounded(), width: max(90, rigaMin, (destra - S).rounded()), height: max(Pagine.altaPiccola, h.rounded()))
        // 13.9 (25): la misura per la tastiera si prende solo a schermata ferma (tastiera chiusa da 1 s, stato o telemetria
        // al loro posto): mentre la tastiera si chiude la chat è ancora in alto e il calcolo di passaggio è sbagliato
        if !tastiera, !sinistre.isEmpty, chatAlto != nil, Date().timeIntervalSince(tastieraCambiata) > 1, misuraCasa != z.size {
            misuraCasa = z.size
            UserDefaults.standard.set(Double(z.width), forKey: "tabBassaCasaW")
            UserDefaults.standard.set(Double(z.height), forKey: "tabBassaCasaH")
        }
        return z
    }

    /// Dove sta adesso: piccola, lo stesso inizio e alta 72 (misurata a tab aperta e tenuta, così non salta dietro alle icone).
    func posto() -> CGRect {
        let z = zona()
        // 13.9 (20): con la tastiera anche la piccola sta appoggiata al fondo della chat
        // 13.9 (25): la piccola è sempre larga esattamente come la grande dello stesso momento (con la tastiera: la misura di casa)
        if piccola, tastiera {
            return CGRect(x: z.minX, y: z.maxY - Pagine.altaPiccola, width: z.width, height: Pagine.altaPiccola)
        }
        if piccola {
            let zp = zonaPiccola ?? CGRect(x: z.minX, y: z.minY, width: z.width, height: Pagine.altaPiccola)
            return CGRect(x: zp.minX, y: zp.minY, width: max(z.width, rigaMin), height: zp.height)   // revisione 13.8 (6): i tasti dentro
        }
        return z
    }

    // MARK: aprire e chiudere

    /// Richiamata dal bordo sinistro (lo swipe verso destra): nasce come FILO, dall'angolo in alto a sinistra, col suono della tab.
    func apri(davanti: Int) {
        guard !su, avvio == nil else { return }
        giro += 1
        piccola = false
        fissa = false
        chiusura = nil
        corsa = nil
        off = Double(max(0, davanti))
        nataDa = Date()
        su = true
        PalcoIcone.attuale?.ruotaAPosto()
        Suoni.filo()
    }

    /// Chiusa da lui (swipe, tasto, a voce) o da sola (una sezione davanti, l'avvio finito): 15.0 (8) intera e piena scivola dritta
    /// oltre il bordo sinistro (ChiusuraPagine), 0,16 s, poi non c'è più.
    func chiudi(muto: Bool) {
        guard su, chiusura == nil else { return }
        annullaNascondi()
        if avvio == nil { Fotogrammi.condiviso.tab("bassa-via") }              // la fine dell'avvio non è una tab che rientra
        giro += 1
        let mio = giro, gm = giroMini
        if !muto { Suoni.tabVia() }                                       // 15.0 (4): il suono della tab che va via
        // 15.0 (8): scivola dritta fuori dallo schermo, intera (TempiTab.curvaVia, 0,16 s)
        withAnimation(TempiTab.curvaVia) { chiusura = muto ? .muto : .via }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int(TempiTab.via * 1000) + 10))
            guard mio == self.giro else { return }
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                self.su = false
                self.chiusura = nil
                if self.avvio != nil { self.liberaMiniAvvio(gm) }   // finito l'avvio (anche interrotto), le sue miniature via dalla memoria
                self.avvio = nil
                self.avvioSpegne = nil
                self.piccola = false
                self.fissa = false
                self.corsa = nil
                self.zonaPiccola = nil
            }
        }
    }

    /// Piccola (una riga con le icone delle pagine aperte) o aperta (le pagine a dischi), morbida.
    func stringi(_ si: Bool) {
        guard su, avvio == nil, chiusura == nil, piccola != si else { return }
        if si {
            let z = zona()
            zonaPiccola = CGRect(x: z.minX, y: z.minY, width: z.width, height: Pagine.altaPiccola)
        }
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.25)) { piccola = si }
    }

    /// 13.9 (23): la tastiera si apre o si chiude con la tab aperta: resta aperta; la piccola rimisura il suo posto (con la tastiera sta
    /// sul fondo della chat, senza al posto di sempre), appena la chat si è fermata.
    func cambiaTastiera() {
        guard su, piccola else { return }
        zonaPiccola = nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            guard self.su, self.piccola, self.zonaPiccola == nil else { return }
            let z = self.zona()
            self.zonaPiccola = CGRect(x: z.minX, y: z.minY, width: z.width, height: Pagine.altaPiccola)
        }
    }

    /// Tenuta premuta: si fissa ◆ (allora non si stringe più) o si sgancia, come la tab alta.
    func fissaOSgancia() {
        guard su, avvio == nil, !suTasti else { return }
        fissa.toggle()
        fissataAlle = Date()
        Aptica.tabFissa(fissa)
        if fissa { stringi(false) }
    }

    /// Un dito sullo schermo (TocchiSchermo, coordinate della finestra): segna se è sui tre tasti della tab. 14.0 (26), 8 dic (il
    /// signore, 03:21: «toccare fuori dalla tab non la rimpicciolisce più, e nemmeno quella bassa»): il dito fuori non la stringe
    /// più; piccola solo col tasto «riduci».
    func toccoSchermo(_ p: CGPoint) {
        suTasti = rettTasti.width > 0 && TastiTab.Oltre.bassa.attorno(rettTasti).contains(p)
        if su, rett.contains(p) { ditoSopra = true; annullaNascondi() }        // 15.0 (4): col dito sopra non si nasconde
    }

    // MARK: 15.0 (4) · i 10 secondi (il signore, 11 dic 10:30: «anche la tab bassa può sparire dopo 10 secondi come l'altra, se non
    // la fisso io»). Come la tab alta: 10 secondi dall'ultima cosa (aperta, il dito che si alza dalla tab, una carta che arriva o
    // ci passa sopra), poi rientra da sola (15.0 (8): scivola dritta oltre il bordo). Aspetta finché il dito è sopra, una carta è in mano o si pizzica;
    // fissata (la puntina) resta. Si richiama col bordo sinistro, come sempre.
    // Esempio: aperta alle 10:00:00, toccata fino alle 10:00:04: alle 10:00:14 se ne va; fissata alle 10:00:06 resta.

    static let resta: Double = 10
    private var nascondi: Task<Void, Never>?
    /// Il dito è appoggiato sulla tab (TocchiSchermo).
    private var ditoSopra = false

    /// Il dito si alza dallo schermo: se era sulla tab, ricominciano i 10 secondi.
    func ditoAlzato() {
        guard ditoSopra else { return }
        ditoSopra = false
        programmaNascondi()
    }

    func programmaNascondi() {
        nascondi?.cancel()
        nascondi = nil
        guard su, !fissa else { return }
        nascondi = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Pagine.resta))
            guard !Task.isCancelled else { return }
            self?.nascondiDaSola()
        }
    }

    private func annullaNascondi() {
        nascondi?.cancel()
        nascondi = nil
    }

    private func nascondiDaSola() {
        nascondi = nil
        guard su, !fissa, chiusura == nil else { return }
        // MARK XVI: da parte (un cerchio aperto, la ruota in mano) il tempo non corre: riparte quando torna
        if ditoSopra || TabDaParte.condivise.bassa > 0.5 || TabDaParte.condivise.viaBassa > 0.5 || avvio != nil || bersaglio != 0 || Trascina.condiviso.attiva || ZoomTab.tocchiFermi {
            programmaNascondi()
            return
        }
        chiudi(muto: true)
    }

    /// La fascia invisibile sul bordo sinistro, alta quanto la tab: lo swipe verso destra la richiama.
    /// 15.0 (4) (il signore, 11 dic 10:31: «ampliare ancora di qualche punto»): 38 punti e 12 in più sopra e sotto. 15.0 (5)
    /// (12:12: «devi allargare la zona di aggancio da dove la posso far nascere… allargala»): 64 punti dal bordo e 40 in più sopra e
    /// sotto la tab. Prende solo lo swipe verso destra: i tocchi (le icone dell'anello, la chat) passano come sempre.
    func fascia(_ z: CGRect) -> CGRect { CGRect(x: 0, y: z.minY - 40, width: 64, height: z.height + 80) }

    // MARK: le carte

    /// La carta `meta` al centro, con la curva del mockup (ease-out cubica, 0,22–0,52 s secondo la distanza).
    func vaiA(_ meta: Int, totale: Int) {
        guard totale > 0 else { return }
        let a = Double(max(0, min(totale - 1, meta)))
        let ora = offAdesso(Date())
        let durata = min(0.52, 0.22 + 0.09 * abs(a - ora))
        corsa = Corsa(da: ora, a: a, inizio: Date(), durata: durata)
        off = ora
        let c = corsa
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(durata))
            if self.corsa == c { self.off = a; self.corsa = nil }
        }
    }

    /// Dove sono le carte adesso: durante la corsa a metà strada, durante l'avvio sullo sfoglio veloce.
    func offAdesso(_ ora: Date) -> Double {
        if let a = avvio {
            let u = min(1, max(0, ora.timeIntervalSince(a.da) / a.durata))
            let e = u < 0.5 ? 2 * u * u : 1 - pow(-2 * u + 2, 2) / 2
            return Double(max(0, a.nomi.count - 1)) * e
        }
        guard let c = corsa else { return off }
        let u = min(1, max(0, ora.timeIntervalSince(c.inizio) / c.durata))
        return c.da + (c.a - c.da) * (1 - pow(1 - u, 3))
    }

    /// Il dito muove le carte: la corsa si ferma dove sono.
    func ferma(_ ora: Date) {
        if corsa != nil { off = offAdesso(ora); corsa = nil }
    }

    // MARK: l'avvio

    /// ALL'AVVIO, insieme agli ologrammi delle icone in alto, sui tempi veri della voce (VOCE_AVVIO). MARK XVI (il signore, 23 dic 05:11:
    /// «devono uscire nello stesso istante e andarsene nello stesso istante»): su «Importing» la tab si forma con l'anello degli ologrammi,
    /// dentro scorrono velocissime come dischi tutte le icone delle sezioni; con OPERATIVI si ferma su PRONTE; poi si spengono insieme,
    /// tremolando uguale (0,34 s). Nessun suono in più (c'è la traccia).
    /// `vivo`: l'avvio olografico c'è ancora (se la voce è stata interrotta, la tab non si forma o si richiude).
    func avvio(zero: Date, nomi: [String], icone: [String], vivo: @escaping () -> Bool) {
        guard !nomi.isEmpty else { return }
        if su { chiudi(muto: true) }                          // (aumenta già il giro: qui non si tocca, se no la chiusura resterebbe a metà)
        let mio = giro
        let nasce = AvvioOlo.importing, posate = AvvioOlo.posate, operational = AvvioOlo.operational, spegni = AvvioOlo.spegni
        let gm = preparaMiniAvvio(nomi)                       // pronte molto prima di «Importing» (10,02 s)
        Task { @MainActor in
            // 2 gen 2027 (fluidità): mezzo secondo prima di «Importing» la tab è già costruita, trasparente e ferma sulla prima carta: in quell'istante, con gli
            // ologrammi in alto, si deve solo accendere. Prima si costruiva tutta lì (cornice, carte, miniature) e i primi fotogrammi si perdevano
            try? await Task.sleep(for: .seconds(max(0, zero.timeIntervalSinceNow + nasce - 0.5)))
            guard mio == self.giro, vivo(), !self.su else { self.liberaMiniAvvio(gm); return }
            self.avvioSpegne = nil
            self.piccola = false
            self.fissa = false
            self.chiusura = nil
            self.avvio = Avvio(nomi: nomi, icone: icone, da: zero.addingTimeInterval(nasce), durata: max(0.8, posate - nasce - 0.1))
            try? await Task.sleep(for: .seconds(max(0, zero.timeIntervalSinceNow + nasce)))
            guard mio == self.giro, vivo(), !self.su else { self.avvio = nil; self.liberaMiniAvvio(gm); return }
            self.nataDa = Date()
            self.su = true
            self.giro += 1
            let suo = self.giro
            try? await Task.sleep(for: .seconds(max(0, zero.timeIntervalSinceNow + operational)))
            guard suo == self.giro else { return }
            withAnimation(.linear(duration: 0.26)) { self.avvio?.pronte = true }
            try? await Task.sleep(for: .seconds(max(0, zero.timeIntervalSinceNow + spegni)))
            guard suo == self.giro else { return }
            self.avvioSpegne = zero.addingTimeInterval(spegni)
            try? await Task.sleep(for: .seconds(max(0, zero.timeIntervalSinceNow + AvvioOlo.fine)))
            guard suo == self.giro else { return }
            self.spentaDopoAvvio(gm)
        }
    }

    /// MARK XVI: da quando la tab dell'avvio si spegne tremolando, insieme agli ologrammi in alto (nil: accesa).
    @Published private(set) var avvioSpegne: Date?

    /// Spenta: via di colpo (non si vede già più), e le miniature dell'avvio fuori dalla memoria.
    private func spentaDopoAvvio(_ gm: Int) {
        giro += 1
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            su = false
            chiusura = nil
            liberaMiniAvvio(gm)
            avvio = nil
            piccola = false
            fissa = false
            corsa = nil
            zonaPiccola = nil
            avvioSpegne = nil
        }
    }

    /// L'avvio olografico si è spento prima (la voce sfumata): la tab dell'avvio si richiude subito.
    func interrompiAvvio() {
        giro += 1
        guard avvio != nil, su, chiusura == nil else { return }
        let mio = giro, gm = giroMini
        avvioSpegne = Date()                                              // MARK XVI: tremolando, come gli ologrammi in alto
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(AvvioOlo.fine - AvvioOlo.spegni + 0.02))
            guard mio == self.giro else { return }
            self.spentaDopoAvvio(gm)
        }
    }

    // MARK: le miniature

    /// 23 nov (il signore: «36»): le carte che scorrono all'avvio, le stesse del mockup e nello stesso ordine (ICONE del mockup):
    /// le sezioni della corona e di INTELLIGENCE più Musica, quelle di SISTEMI, Studio, Travel e Social. All'avvio le carte si guardano
    /// soltanto (non si toccano): Travel ha la sua carta anche se nell'app si apre da Satellite. 15.0 (16) (il signore, 13 dic: «sì
    /// certo»): 37, col Workshop (nato il 12 dic) prima di Studio, con la sua miniatura. 25 dic (il signore: «Si fallo ora»): 38, con
    /// Obiettivi (nata il 21 dic) per ultima, dopo Social, con la sua miniatura.
    static let carteAvvio: [String] = [
        "Musica", "Diario", "Confidente", "Vitals", "Sonno", "Cuore", "Trainer", "Briefing", "Meteo", "Email", "Messaggi", "Spesa",
        "Occhi", "Cucina", "Scanner", "Shazam", "Foto", "Ricordi", "Interprete", "Browser", "Serata", "Telefono", "Bea", "Sentinella",
        "Profiler", "LiDAR", "Wiretap", "Satellite", "GitHub", "Supabase", "Archivio", "Costi", "EDITH", "Workshop", "Studio", "Travel",
        "Social", "Obiettivi",
    ]
    /// I simboli delle carte dell'avvio che non sono sulla corona (gli stessi delle pagine aperte, `iconaDiRiserva`).
    static let iconeAvvio: [String: String] = [
        "Musica": "vinile", "GitHub": "logo:github-logo", "Supabase": "logo:supabase-logo", "Archivio": "archivio", "Costi": "costi",
        "EDITH": "eyeglasses", "Studio": "studio", "Travel": "safari", "Social": "social", "Workshop": "bacchetta",
        "Obiettivi": "obiettivi",
    ]

    /// Il nome della miniatura fissa di una sezione nelle Assets: «Miniatura-email», «Miniatura-lidar»…
    nonisolated static func nomeMiniatura(_ sezione: String) -> String { "Miniatura-" + sezione.lowercased() }

    /// La miniatura di una sezione aperta: la sua (gli Occhi aperti per la cucina hanno quella di Cucina).
    static func miniatura(_ v: PilaSezioni.Voce) -> UIImage? {
        UIImage(named: nomeMiniatura(v.nomeVisto))
    }

    /// Le miniature delle carte dell'avvio, lette e decodificate fuori dal thread principale. Restituisce il suo giro.
    private func preparaMiniAvvio(_ nomi: [String]) -> Int {
        giroMini += 1
        let suo = giroMini
        Task {
            let pronte = await Task.detached(priority: .userInitiated) { () -> [String: UIImage] in
                var r: [String: UIImage] = [:]
                for n in nomi {
                    guard let img = UIImage(named: Pagine.nomeMiniatura(n)) else { continue }
                    r[n] = img.preparingForDisplay() ?? img
                }
                return r
            }.value
            guard suo == self.giroMini else { return }
            self.miniAvvio = pronte
        }
        return suo
    }

    /// Le miniature dell'avvio non servono più: via dalla memoria (se nel frattempo non ne è partito un altro).
    private func liberaMiniAvvio(_ suo: Int) {
        guard suo == giroMini else { return }
        giroMini += 1
        miniAvvio = [:]
    }

    /// Le foto delle pagine delle build di prima (fino alla 13.8 (9)): via dal telefono, una volta.
    nonisolated private static func togliFotoVecchie() {
        guard let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return }
        let cartella = cache.appendingPathComponent("PagineFoto", isDirectory: true)
        guard FileManager.default.fileExists(atPath: cartella.path) else { return }
        try? FileManager.default.removeItem(at: cartella)
    }

    /// Se sono rimaste meno pagine, le carte non restano oltre l'ultima.
    func tieni(_ ids: Set<UUID>) {
        guard avvio == nil else { return }
        let ultima = Double(max(0, ids.count - 1))
        if offAdesso(Date()) > ultima { corsa = nil; off = ultima }
    }
}

/// Lo strato della tab sopra la schermata di JARVIS (sotto il menu SISTEMI, la tendina e le sezioni), con la fascia invisibile del
/// bordo sinistro che la richiama.
struct StratoPagine: View {
    @ObservedObject private var p = Pagine.condivisa
    // 5 dic · ZOOM A DUE DITA (come la tab alta): la misura sotto le dita (nil: niente pizzico), da dove riparte, il limite toccato
    @State private var viva: CGFloat?
    @State private var appoggio: (scala: CGFloat, mag: CGFloat) = (1, 1)
    @State private var limiteZoom = 0
    /// 07:42: questo pizzico è cominciato sulla tab piccola o senza pagine: fino a dita alzate non fa niente.
    @State private var pizzicoNo = false
    @GestureState private var pizzica = false
    @State private var lampoZoom: Double = 0
    let voci: [PilaSezioni.Voce]
    let icone: [String: String]
    /// L'ultima sezione stata davanti (quella al centro quando la tab si apre).
    let ultima: UUID?
    /// Una sezione è davanti: la fascia è spenta (14.0 (36): la tab bassa, se c'è, resta sopra la sezione).
    let sezioneDavanti: Bool
    /// 14.0 (31): quale sezione è davanti (venuta davanti, la sua scheda lascia la 3V).
    let davanti: UUID?
    /// La tendina aperta: la fascia è spenta. La tastiera (13.9 (19), issue 24): la tab aperta si richiude, poi si richiama sopra la chat.
    let tastiera: Bool
    let tendina: Bool
    /// MARK XVI: si legge quello che sente o che dice: la tab sale di 12 punti.
    var parla = false
    let apri: (UUID) -> Void
    let chiudi: (UUID) -> Void

    /// 14.0 (36) (il video delle 04:28: con la tab bassa aperta uno scatto di ~50 ms ogni secondo): il posto si ricontrolla ancora ogni
    /// secondo (come il mockup), ma la tab si ridisegna solo se è cambiato. Prima tutta la tab (carte, miniature, cornice) si
    /// ricostruiva ogni secondo anche ferma.
    @State private var ultimoPosto: CGRect = .zero
    @State private var giroPosto = 0
    /// 15.0 (5) (il signore, 12:32: «fa che non succeda… più è fluida e leggera e adatta all'hardware e al software, e meno succede»):
    /// la tab, costruita la prima volta (all'avvio), resta pronta in memoria, nascosta e ferma (la cornice non si ridisegna). Uscire è
    /// solo mostrarla e farla nascere: prima ogni uscita la costruiva da capo (cornice, carte, miniature) e il primo istante si
    /// fermava (3–9 fotogrammi persi, buchi fino a 65 ms nella 15.0 (4)); ogni rientro la smontava.
    @State private var pronta = false

    var body: some View { let _ = RegistaTocco.conta("StratoPagine");
            GeometryReader { geo in
                let _ = giroPosto                                       // il ricontrollo del posto ridisegna solo quando serve
                let o = geo.frame(in: .global).origin
                let q = p.posto()
                ZStack(alignment: .topLeading) {
                    Color.clear
                    if p.su || pronta || p.avvio != nil {
                        let misura = zoomPossibile ? (viva ?? p.scala) : 1
                        TabPagineVista(p: p, voci: visibili, icone: icone, apri: apri, chiudi: chiudi, nascosta: !p.su)
                            .frame(width: q.width, height: q.height)
                            // MARK XVI: BIOMETRICS o INTELLIGENCE aperti: diventa una riga, poi torna. La ruota in mano: sparisce, poi torna
                            .modifier(SeBanco(si: RegistaTocco.tieni(5), m: BassaDaParte(ferma: sezioneDavanti || tastiera || p.avvio != nil || !p.su, parla: parla, icone: iconeVicine, quante: visibili.count)))
                            .modifier(SeBanco(si: RegistaTocco.tieni(16), m: RettBanco(p: p)))
                            // 5 dic: lo zoom a due dita, dall'angolo in alto a sinistra (come la tab alta dal suo)
                            .modifier(SeBanco(si: RegistaTocco.tieni(1), m: LampoBanco(l: lampoZoom)))
                            .modifier(SeBanco(si: RegistaTocco.tieni(2), m: ScalaBanco(s: misura)))
                            .modifier(SeBanco(si: RegistaTocco.tieni(7), m: PizzicoBanco()))
                            .offset(x: q.minX - o.x, y: q.minY - o.y)
                            .modifier(SeBanco(si: RegistaTocco.tieni(10), m: MossaBanco(q: q)))
                            // 15.0 (5): pronta e nascosta. 2 gen 2027 (fluidità): nel mezzo secondo prima di nascere all'avvio è già disegnata, invisibile
                            .modifier(SeBanco(si: RegistaTocco.tieni(6), m: LuceBanco(o: p.su ? 1 : (p.avvio != nil ? .quasiNiente : 0))))
                            .modifier(SeBanco(si: RegistaTocco.tieni(15), m: DitoBanco(si: p.su)))
                            .zIndex(1)
                    }
                    // 15.0 (3) (il signore, 11 dic 02:28: «quando faccio lo swipe da sinistra verso destra mi si apre la tab bassa… si prende
                    // male Bordi», scelta «giro solo tra le sezioni»): con una sezione davanti la fascia è spenta e tutto il bordo sinistro
                    // torna indietro nel giro delle sezioni (dal 10 dic 10:47 lì apriva la tab bassa). Da JARVIS la fascia c'è come sempre
                    if !p.su && !tendina && p.avvio == nil && !sezioneDavanti {          // 13.9 (19) · issue 24: anche con la tastiera
                        let f = p.fascia(p.zona())
                        FasciaPagine(totale: visibili.count, ultima: visibili.firstIndex { $0.id == ultima } ?? max(0, visibili.count - 1), rett: f)
                            .frame(width: f.width, height: f.height)
                            .offset(x: f.minX - o.x, y: f.minY - o.y)
                    }
                }
            }
        .ignoresSafeArea()
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                let q = p.posto()
                if q != ultimoPosto { ultimoPosto = q; giroPosto &+= 1; diciPosto() }
            }
        }
        // MARK XVI: il palco e la tab alta sanno dov'è
        .seCambia(Posto(su: p.su && p.avvio == nil && !sezioneDavanti, piccola: p.piccola, tastiera: tastiera), initial: true) { _, _ in diciPosto() }
        // 14.0 (36) (il signore, 10 dic: «quando apro una sezione e torno indietro la tab bassa sparisce… le tab devono sempre rimanere,
        // sono io che gestisco le tab»): con una sezione davanti la tab bassa non si chiude più da sola (sta sopra la sezione, come la 3V)
        .seCambia(tastiera, initial: true) { prima, si in
            // 13.9 (23) (il signore, 08:48: «apro entrambe le tab, passo alla tastiera: quella piccola viene chiusa, voglio che rimanga
            // aperta»): la tab aperta resta aperta, grande o piccola com'era, e scivola al suo posto con la tastiera (sul fondo della
            // chat) e di nuovo al suo posto di sempre quando la tastiera si chiude
            p.tastiera = si
            if prima != si { p.cambiaTastiera() }
        }
        .seCambia(Set(visibili.map(\.id))) { _, ids in p.tieni(ids) }
        // 14.0 (31): una sezione chiusa (anche a voce, «chiudi il meteo») o venuta davanti («apri il meteo») lascia la 3V
        .seCambia(Set(voci.map(\.id))) { _, ids in
            Trascina.condiviso.allinea(aperte: ids, davanti: davanti)
            MiniSezioni.condivise.tieniSolo(Set(voci.map { Regia.chiave($0.nomeVisto) }))   // 14.0 (36): via le schede delle chiuse
        }
        .seCambia(davanti) { _, d in Trascina.condiviso.allinea(aperte: Set(voci.map(\.id)), davanti: d) }
        // 5 dic: quello che serve alla voce (l'ordine delle carte, l'ultima davanti, aprire e chiudere)
        .seCambia(visibili.map(\.id), initial: true) { _, ids in
            p.ordine = ids
            p.indiceUltima = ids.firstIndex { $0 == ultima } ?? max(0, ids.count - 1)
        }
        .seCambia(ultima, initial: true) { _, u in p.indiceUltima = p.ordine.firstIndex { $0 == u } ?? max(0, p.ordine.count - 1) }
        .onAppear {
            p.apriPagina = apri
            p.chiudiPagina = chiudi
        }
        .seCambia(p.su, initial: true) { _, su in if su { pronta = true } }   // 15.0 (5): costruita una volta, poi resta pronta
        .seCambia(pizzica) { _, si in
            ZoomTab.pizzico(si)                                           // intanto i tocchi non aprono e non chiudono pagine
            if si { if zoomPossibile { ZoomTab.tocca(true) } }
            else { pizzicoNo = false; if viva != nil { posaZoom() } }    // interrotto: resta dov'è
        }
    }

    private struct Posto: Equatable { let su: Bool, piccola: Bool, tastiera: Bool }
    private func diciPosto() {
        PostoBassa.condiviso.metti(p.su && p.avvio == nil && !sezioneDavanti ? p.posto().minY + 24 : nil)
        PalcoIcone.attuale?.sveglia(per: 0.8)
    }

    /// Le tre pagine attorno a quella al centro (per la riga di quando si fa da parte).
    private var iconeVicine: [String] {
        let v = visibili
        guard !v.isEmpty else { return [] }
        let k = max(0, min(v.count - 1, Int(p.offAdesso(Date()).rounded())))
        return [k - 1, k, k + 1].filter { v.indices.contains($0) }.map { icone[v[$0].nomeVisto] ?? v[$0].sezione.iconaDiRiserva }
    }

    /// Le dita: la misura nuova (ferma ai limiti); arrivata a un limite, il colpo e un lampo (come la tab alta).
    /// 07:42 (il signore): si ingrandisce solo aperta con le miniature del Cover Flow; piccola o senza pagine resta com'è.
    private var zoomPossibile: Bool { p.su && !p.piccola && p.avvio == nil && !visibili.isEmpty }

    /// 14.0 (31): le carte della tab bassa, cioè le sezioni aperte che non stanno nella 3V.
    private var visibili: [PilaSezioni.Voce] { p.in3V.isEmpty ? voci : voci.filter { !p.in3V.contains($0.id) } }

    private func seguiZoom(_ mag: CGFloat) {
        let massimo = p.zoomMassimo
        if viva == nil {
            guard !pizzicoNo else { return }
            guard zoomPossibile else { pizzicoNo = true; return }
            appoggio = (p.scala, mag)
            limiteZoom = ZoomTab.limite(p.scala, massimo: massimo)
        }
        var a = appoggio
        let s = ZoomTab.segui(&a, mag: mag, massimo: massimo, prima: viva ?? p.scala)
        appoggio = a
        viva = s
        let l = ZoomTab.limite(s, massimo: massimo)
        guard l != limiteZoom else { return }
        limiteZoom = l
        if l != 0 {
            ZoomTab.tocca(false)
            lampoZoom = 0.35
            withAnimation(.easeOut(duration: 0.42)) { lampoZoom = 0 }
        }
    }

    /// Lasciata: resta dove l'ha lasciata il dito (a un soffio da un limite, sul limite, con la molla).
    private func posaZoom() {
        let m = ZoomTab.posa(viva ?? p.scala, massimo: p.zoomMassimo)
        withAnimation(ZoomTab.molla) {
            p.scala = m
            viva = nil
        }
    }
}

/// La fascia invisibile sul bordo sinistro (30 punti, alta quanto la tab): lo swipe verso destra la richiama (un tocco solo no).
private struct FasciaPagine: View {
    let totale: Int
    let ultima: Int
    /// Dove sta (coordinate dello schermo).
    let rett: CGRect
    var body: some View { let _ = RegistaTocco.conta("FasciaPagine");
        // 15.0 (1) · MARK XV (il signore, 11:30: sì alla correzione delle fasce): la fascia non prende più i tocchi della sezione
        // sotto; lo swipe verso destra lo prende la finestra (GestoFascia.pagine), solo se parte qui dentro, come il bordo di iOS
        Color.clear
            .allowsHitTesting(false)
            .seCambia(rett, initial: true) { _, _ in
                GestoFascia.pagine.rett = rett
                GestoFascia.pagine.installa()
            }
            .seCambia(totale * 10_000 + ultima, initial: true) { _, _ in
                let (n, u) = (totale, ultima)
                GestoFascia.pagine.apri = { Pagine.condivisa.apri(davanti: min(u, max(0, n - 1))) }
            }
            .onDisappear { GestoFascia.pagine.rett = .zero }
            .accessibilityElement()
            .accessibilityLabel("PAGINE")
            .accessibilityHint("Mostra le pagine aperte")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { Pagine.condivisa.apri(davanti: min(ultima, max(0, totale - 1))) }
    }
}

/// 14.0 (36) (il signore, 10 dic: «le tab devono essere un po' più veloci nell'apparire e nello scomparire… così sono lente»): i tempi
/// delle due tab, uguali per tutte e due (erano 0,30 s la nascita e 0,24 s l'uscita). I suoni restano quelli.
enum TempiTab {
    static let nascita: Double = 0.2
    /// 15.0 (8) (il signore, 11 dic 16:53–18:41: «la fai rientrare dritta… come esce, entra… super fluida, super velocissima»,
    /// scelta DRITTA sul mockup): il rientro non si chiude più (la nascita all'indietro della 15.0 (5)–(7) schiacciava la tab in una
    /// riga: «sembra che vada a sbattere e poi torni su»). Intera e piena, scivola dritta fuori dal suo bordo (la alta a destra, la
    /// bassa a sinistra), da dove l'ha lasciata il dito, in 0,16 s con la curva della nascita: parte subito, finisce morbida.
    static let via: Double = 0.16
    static let curvaVia: Animation = .timingCurve(0.2, 0.8, 0.2, 1, duration: via)
    /// 15.0 (8): oltre la sua larghezza, quanto scivola ancora per uscire tutta: il margine dal bordo e il bagliore della cornice.
    static let oltre: CGFloat = 34                                       // 10 di margine, 12 del bagliore (CorniceFilo.sporge), 12 di scorta
}

extension PilaSezioni.Voce {
    /// 14.0 (36): il nome che si vede (carta, scheda nella 3V, comandi a voce). Gli Occhi aperti per la cucina sono «Cucina»: prima la
    /// carta diceva OCCHI, la sezione dava i dati come «Cucina» e la scheda nella 3V restava vuota (il video delle 04:35).
    var nomeVisto: String { sezione == .occhi && occhiata?.cucina == true ? "Cucina" : sezione.nome }
}

/// La tab: la cornice di FILO specchiata, la riga di stato, le pagine a dischi (piccola: le loro icone), il piede col nome.
private struct TabPagineVista: View {
    @ObservedObject var p: Pagine
    @ObservedObject private var polso = StatoPolso.condiviso
    @ObservedObject private var rete = ReteTab.condivisa
    let voci: [PilaSezioni.Voce]
    let icone: [String: String]
    let apri: (UUID) -> Void
    let chiudi: (UUID) -> Void
    /// 15.0 (5): pronta in memoria ma nascosta: ferma (la cornice non si ridisegna) e pronta a nascere.
    var nascosta = false
    @State private var nascita: Double = 0
    @State private var tremolio: Double = 1                               // 15.0 (4): accese subito (prima tremolavano 0,36 s)
    @ObservedObject private var calore = CaloreVetro.condiviso          // 13.9 (18) · issue 22
    /// 13.9 (22): dove stanno le carte nella tab (lì lo swipe lo decidono le carte: lento scorre, deciso chiude)
    @State private var rettLibro: CGRect = .zero
    /// 15.0 (3) (il signore, 11 dic 02:27–02:28: «lo swipe per chiudere la tab bassa mi sfugge… quella alta è già buona, quella bassa
    /// è lenta»): come la tab alta, la tab segue il dito verso sinistra e sfuma; lasciata oltre la soglia finisce di andare via da lì.
    @State private var viaDito: CGFloat = 0
    /// 15.0 (5) (il video delle 12:09: chiusa col dito, la tab tornava un attimo al suo posto e poi andava via: un saltino): dove
    /// l'ha lasciata il dito quando parte il rientro. Il rientro parte da lì e non dipende più dal dito.
    @State private var viaChiusa: CGFloat = 0
    /// 14.0 (31) · il ritorno: la luce della cornice (da, a, quando, quanto dura), come la 3V all'andata.
    @State private var luceBersaglio: (da: Double, a: Double, t0: Date, dura: Double) = (da: 0, a: 0, t0: .distantPast, dura: 0.18)
    private static func luce(_ l: (da: Double, a: Double, t0: Date, dura: Double), _ ora: Date) -> Double {
        l.da + (l.a - l.da) * Olo.liscia(min(1, max(0, ora.timeIntervalSince(l.t0) / l.dura)))
    }
    /// 2 gen 2027 (fluidità): accesa la cornice non si muove più niente: smette di ridisegnarsi 120 volte al secondo, come quella della tab alta. Si sveglia quando
    /// nasce e quando cambia la luce della carta in mano.
    @State private var quieta = false
    private struct Momento: Equatable { let nata: Date, bersaglio: Int, nascosta: Bool }

    var body: some View { let _ = RegistaTocco.conta("TabPagineVista");
        let piccola = p.piccola
        ZStack(alignment: .topLeading) {
            // il vetro: sfocatura, fondo scuro (aperta 50 %, piccola 45 %), luce olografica, poi la cornice
            // 13.8 (4) (il signore, 12:22: «come nello swipe»): la sfocatura senza la tinta di iOS, il fondo delle pagine olografiche
            // (aperta 50 %, piccola 45 %), sopra la luce ciano, il bagliore e le righe; poi la cornice
            if RegistaTocco.tieni(18) {
            Rectangle()
                .fill(CaloreVetro.fondo(calore.caldo ? 1 : 0).opacity(piccola ? TintaTab.vetroPiccola : TintaTab.vetroAperta))
                .padding(EdgeInsets(top: 24, leading: 4, bottom: 3, trailing: 4))
                .animation(.easeOut(duration: 0.3), value: piccola)
                .animation(.easeInOut(duration: 0.9), value: calore.caldo)       // 13.9 (18) · issue 22: si scalda con lo sfondo
                .modifier(CuraBanco())
            }
            if RegistaTocco.tieni(17) {
            LuceOlografica()
                .padding(EdgeInsets(top: 24, leading: 4, bottom: 3, trailing: 4))
                .modifier(CuraBanco())
            }
            TimelineView(.animation(minimumInterval: nil, paused: nascosta || quieta)) { tl in   // 15.0 (5): nascosta, ferma
                let ora: Date = quieta ? .distantFuture : tl.date                                // quieta: tutto arrivato
                let t = ora.timeIntervalSince(p.nataDa)
                let bersaglio = Self.luce(luceBersaglio, ora)
                // 23 nov: la tela sporge 12 punti per lato (il bagliore del punto di luce non si taglia), come FILO
                Canvas(rendersAsynchronously: false) { gc, size in RegistaTocco.tela("TabPagine:958");
                    gc.translateBy(x: CorniceFilo.sporge, y: CorniceFilo.sporge)
                    CorniceFilo.disegna(&gc, CorniceFilo.dentro(size), t: t, fondo: 0, specchio: true, bersaglio: bersaglio)
                }
                .padding(-CorniceFilo.sporge)
            }
            .allowsHitTesting(false)
            .modifier(CuraBanco())
            VStack(spacing: 0) {
                rigaStato.modifier(CuraBanco())
                if !piccola {
                    LibroPagine(p: p, voci: voci, icone: icone, apri: apri, chiudi: chiudi,
                                trascinaTab: { dx in trascinaDaCarte(dx) }, lasciaTab: { dx, vx in lasciaDaCarte(dx, vx) })
                        .padding(.top, 2)
                        .padding(.horizontal, -4)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("tabPagine")) } action: { rettLibro = $0 }
                        .modifier(SeBanco(si: RegistaTocco.tieni(9), m: TremolioLibro(p: tremolio)))
                        .modifier(SeBanco(si: RegistaTocco.cura == 3, m: GruppoBanco()))
                }
                piede.modifier(CuraBanco())
            }
            .padding(EdgeInsets(top: 24, leading: 10, bottom: 6, trailing: 8))
        }
        .modifier(SeBanco(si: RegistaTocco.cura == 4, m: GruppoBanco()))
        .modifier(SeBanco(si: RegistaTocco.tieni(14), m: SpazioBanco()))
        .modifier(SeBanco(si: RegistaTocco.tieni(11), m: DitaBanco()))
        .modifier(SeBanco(si: RegistaTocco.tieni(15), m: DitoBanco(si: p.avvio == nil && p.chiusura == nil)))
        .compitoPer(Momento(nata: p.nataDa, bersaglio: p.bersaglio, nascosta: nascosta)) {
            quieta = false
            try? await Task.sleep(for: .milliseconds(p.avvio != nil ? 250 : 1100))      // all'avvio la cornice si accende in un decimo e non cambia più
            if !Task.isCancelled { quieta = true }
        }
        .seCambia(p.bersaglio, initial: true) { _, n in
            let ora = Date()
            luceBersaglio = n == 3 ? (da: 1.6, a: 0, t0: ora, dura: 0.5)
                                   : (da: Self.luce(luceBersaglio, ora), a: n == 2 ? 1 : (n == 1 ? 0.45 : 0), t0: ora, dura: 0.18)
        }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minX } action: { RegistaTocco.posto("bassa", $0) }
        .modifier(SeBanco(si: RegistaTocco.tieni(12), m: ViaBanco(x: p.chiusura == nil ? viaDito : viaChiusa)))
        // 15.0 (6) (il signore, 13:49: «sembra che si sdoppi»): segue il dito piena, come quando esce (prima sfumava col dito)
        .modifier(SeBanco(si: RegistaTocco.tieni(4), m: NascitaPagine(fase: p.avvio == nil ? nascita : 1)))
        .modifier(SeBanco(si: RegistaTocco.tieni(3), m: TremolioAvvio(nata: p.avvio == nil ? nil : p.nataDa, spenta: p.avvioSpegne)))
        .modifier(SeBanco(si: RegistaTocco.tieni(8), m: ChiusuraPagine(p: p.chiusura == nil ? 0 : 1, fuori: fuoriPagine)))
        .coordinateSpace(.named("tabFerma"))
        .seCambia(p.chiusura == nil) { _, aperta in if aperta { viaDito = 0; viaChiusa = 0 } }   // 15.0 (3): riaperta mentre andava via
        .onAppear {
            ReteTab.condivisa.avvia()
            if !nascosta { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: TempiTab.nascita)) { nascita = 1 } }
            // 15.0 (4) (il signore, 11 dic 10:32–10:33: «non troppi sfarfallii, non troppi salterelli… pam, pam, veloci, rapidi,
            // retroilluminati»): le carte arrivano accese insieme alla tab, senza tremolio
        }
        // 15.0 (5): nascosta riparte da zero (invisibile); mostrata nasce, dal suo angolo, come la prima volta
        .seCambia(nascosta) { _, n in
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                nascita = 0
                if !n { viaDito = 0; viaChiusa = 0 }
            }
            if !n { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: TempiTab.nascita)) { nascita = 1 } }
        }
        .modifier(SeBanco(si: RegistaTocco.tieni(13), m: VoceBanco()))
    }

    /// 15.0 (8): quanto scivola a sinistra per uscire tutta dallo schermo: fin oltre il bordo il suo lato destro (`p.rett`, dove sta
    /// adesso, zoom compreso), più il bagliore della cornice. Mai misurata ancora: abbastanza per qualsiasi schermo.
    private var fuoriPagine: CGFloat { p.rett.maxX > 0 ? p.rett.maxX + TempiTab.oltre : 480 }

    // MARK: la riga di stato: l'ora, la batteria dell'iPhone, l'orologio con la sua batteria, la rete, i tre tasti

    private var rigaStato: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tl in
            contenutoRiga(tl.date, misura: false)
                .lineLimit(1)
                // 13.8 (4) (il signore, 12:40: «il bottone sborda dalla tab»): la stessa riga alla sua misura naturale, invisibile: la tab
                // non diventa mai più stretta di così (cresce soltanto, quindi non si muove). Sull'iPhone grande non cambia niente.
                .background(alignment: .leading) {
                    if RegistaTocco.tieni(19) { contenutoRiga(tl.date, misura: true)
                        .fixedSize()
                        .hidden()
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { w in p.misuraRiga(w) } }
                }
        }
        .frame(height: 20)
        .padding(.top, 1)
        // 14.0 (35) (il signore, 10 dic 01:33: «la freccina va a toccare il bordo»): i tasti a 7 punti dal bordo destro, come l'ora dal sinistro
        .padding(EdgeInsets(top: 0, leading: -3, bottom: 0, trailing: -1))
        .contentShape(Rectangle())
        // lo swipe verso sinistra dalla testata la manda via: lo prende la tab intera (fuori dalle carte), che segue il dito (15.0 (3))
    }

    /// La riga: l'ora, la batteria dell'iPhone, l'orologio con la sua batteria, la rete, i tre tasti. `misura`: la copia invisibile
    /// che misura quanto è lunga (i suoi tasti non fanno niente e non dicono dove stanno).
    private func contenutoRiga(_ adesso: Date, misura: Bool) -> some View {
        // 13.8 (4): fra un pezzo e l'altro almeno 1 punto (prima 1,5): sull'iPhone grande gli spazi sono più larghi e non cambia niente
        HStack(spacing: 0) {
            Text(TabPagineVista.formatoOra.string(from: adesso))
                .font(Self.carattereRiga(.bold)).tracking(0.3)
                .monospacedDigit()
                .foregroundStyle(Olo.ciano)
                .shadow(color: Olo.azzurro.opacity(0.95), radius: 3)
            // 14.0 (30): la tab fissata non sta più qui (spingeva la riga: il «saltino» del video delle 17:12), ma accanto al nome in basso
            Spacer(minLength: 1)
            // 14.0 (35) (il signore: «l'iPhone dovrebbe essere uguale all'Apple Watch»): l'orologio staccato non si spegne più a metà,
            // lo dice il «—» al posto del numero; icona e numero a 1,5 punti, come per l'iPhone
            HStack(spacing: 1.5) {
                GlifoTab(disegno: .telefono).frame(width: Self.altezzaGlifo * 8 / 14, height: Self.altezzaGlifo)
                batteria(TabPagineVista.batteriaTelefono, carica: TabPagineVista.telefonoInCarica)
            }
            Spacer(minLength: 1)
            HStack(spacing: 1.5) {
                GlifoTab(disegno: .orologio).frame(width: Self.altezzaGlifo * 10 / 14, height: Self.altezzaGlifo)
                if polso.collegato, let b = polso.batteria { batteria(b, carica: polso.carica) } else { testoStato("—") }
            }
            Spacer(minLength: 1)
            Group {
                switch rete.tipo {
                case .wifi: GlifoTab(disegno: .onde).frame(width: Self.altezzaGlifo * 14 / 10, height: Self.altezzaGlifo)
                case .dati(let t): Text(t).font(Self.carattereRiga(.bold)).tracking(0.3)
                case .nessuna: Text("OFFLINE").font(Self.carattereRiga(.bold)).tracking(0.3)
                }
            }
            .foregroundStyle(Olo.ciano)
            .opacity(rete.tipo == .nessuna ? 0.4 : 1)
            Spacer(minLength: 1)
            TastiTab(lato: 11, spazio: 5.5, oltre: .bassa, chiudi: {
                p.chiudi(muto: false)
            }, riduci: {
                p.stringi(true)
            }, apri: {
                p.stringi(false)
            })
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { r in if !misura { p.rettTasti = r } }
        }
    }

    private func batteria(_ b: Int, carica: Bool) -> some View {
        HStack(spacing: 1) {
            // 13.8 (il signore: «le icone di carica devono essere ciano»): il simbolo, non l'emoji (iOS la fa sempre gialla).
            // 14.0 (35) (il signore: «equilibrato all'altezza degli altri caratteri»): alto quanto le icone, al centro della riga
            if carica {
                Image(systemName: "bolt.fill").resizable().scaledToFit()
                    .frame(width: Self.altezzaGlifo * 0.62, height: Self.altezzaGlifo)
                    .foregroundStyle(TintaTab.chiaro)
            }
            testoStato("\(b)%")
        }
    }

    private func testoStato(_ s: String) -> some View {
        Text(s)
            .font(Self.carattereRiga(.semibold)).tracking(0.3)
            .monospacedDigit()
            .foregroundStyle(Olo.ciano)
    }

    /// 14.0 (35) (il signore, 10 dic 01:33: «tutti i caratteri della stessa famiglia e della stessa dimensione»): tutta la riga in
    /// SF Mono 6,5; in grassetto l'ora e la rete, i numeri semibold. Le icone (iPhone, orologio, rete, carica) alte 5,5.
    private static func carattereRiga(_ peso: Font.Weight) -> Font { .system(size: 6.5, weight: peso, design: .monospaced) }
    private static let altezzaGlifo: CGFloat = 5.5

    private static var batteriaTelefono: Int {
        let l = UIDevice.current.batteryLevel
        return l < 0 ? 100 : Int((l * 100).rounded())
    }

    private static var telefonoInCarica: Bool {
        let s = UIDevice.current.batteryState
        return s == .charging || s == .full
    }

    private static let formatoOra: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    // MARK: il piede: «k/N» e il nome della pagina al centro (piccola: le icone delle pagine aperte e «k/N»)

    private var piede: some View {
        TimelineView(.animation(minimumInterval: nil, paused: p.avvio == nil && p.corsa == nil)) { tl in
            let n = p.avvio?.nomi.count ?? voci.count
            let k = max(0, min(n - 1, Int(p.offAdesso(tl.date).rounded())))
            HStack(spacing: 6) {
                if p.piccola {
                    HStack(spacing: 6) {
                        ForEach(Array(voci.enumerated()), id: \.element.id) { i, v in
                            GlifoSezione(icona: icone[v.nomeVisto] ?? v.sezione.iconaDiRiserva, lato: 12)
                                .foregroundStyle(i == k ? TintaTab.chiaro : Olo.ciano)
                                .shadow(color: Olo.azzurro.opacity(0.95), radius: 2)
                                .frame(width: 14, height: 14)
                        }
                        Text(n > 0 ? "\(k + 1)/\(n)" : "0/0")
                            .font(.system(size: 6.5, weight: .bold, design: .monospaced)).tracking(1)
                            .foregroundStyle(Olo.ciano.opacity(0.62))
                            .padding(.leading, 2)
                        if p.fissa { Puntina(lato: 7) }                    // 14.0 (30): fissata
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .clipped()
                } else {
                    let pronte = p.avvio?.pronte == true
                    let nome: String = pronte ? "" : (p.avvio.map { a in a.nomi.indices.contains(k) ? a.nomi[k] : "" }
                                                        ?? (voci.indices.contains(k) ? voci[k].nomeVisto : "NESSUNA"))
                    HStack(spacing: 6) {
                        Text(pronte ? "PRONTE" : (n > 0 ? "\(k + 1)/\(n)" : "0"))
                            .foregroundStyle(Olo.ciano.opacity(0.62))
                        Text(nome.uppercased())
                            .foregroundStyle(TintaTab.chiaro)
                            .shadow(color: Olo.azzurro.opacity(0.9), radius: 3)
                            .truncationMode(.tail)
                        if p.fissa { Puntina(lato: 7) }                    // 14.0 (30): fissata, accanto al nome (come nella 3V)
                    }
                    .font(.system(size: 6.5, weight: .bold, design: .monospaced)).tracking(1)
                    .monospacedDigit()
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(height: 18)
        .padding(.top, 1)
        .padding(.trailing, -3)
        .contentShape(Rectangle())
        // lo swipe verso sinistra dal piede la manda via: lo prende la tab intera (fuori dalle carte), che segue il dito (15.0 (3))
        // 27 dic: piccola, la riga delle icone ha lo stesso gesto della tab. Senza, un dito appoggiato lì andava al tasto più vicino della riga sopra:
        // dalla metà destra, invece di riaprirsi, la tab si chiudeva (o restava piccola)
        .gesture(ditoPiccola, including: p.piccola ? .all : .subviews)
    }

    // MARK: i gesti della tab

    /// Il dito sulla tab piccola: la porta con sé a sinistra; alzato fermo la riapre.
    private var ditoPiccola: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("tabFerma"))
            .onChanged { v in if p.piccola { segui(v) } }
            .onEnded { v in finePiccola(v) }
    }

    /// Deciso: orizzontale (1,8 volte il verticale), lungo (50) o corto e svelto (24, 400 punti al secondo).
    private static func deciso(_ v: DragGesture.Value) -> Bool {
        let dx = abs(v.translation.width), dy = abs(v.translation.height)
        return dx > dy * 1.2 && (dx > 50 || (dx > 24 && abs(v.velocity.width) > 400))      // 15.0 (5): 1,2 (era 1,8): il pollice fa l'arco
    }

    /// 15.0 (3): il dito verso sinistra, chiaramente orizzontale, si porta dietro la tab (col pizzico no).
    /// 15.0 (4) (il signore, 11 dic 10:31: «l'aggancio sia immediato nell'uscita e nell'entrata»): appena il dito è andato deciso
    /// (50 punti, orizzontale) la tab va via subito, senza aspettare che si alzi; il colpo veloce col dito alzato resta com'era.
    private func segui(_ v: DragGesture.Value) {
        let dx = v.translation.width, dy = abs(v.translation.height)
        guard p.chiusura == nil else { return }                                // 15.0 (4): va già via da dove l'ha lasciata il dito
        RegistaTocco.posto("dito", dx)
        guard !ZoomTab.tocchiFermi, dx < 0, -dx > dy * 1.2 else { if viaDito != 0 { viaDito = 0 }; return }   // 15.0 (5): 1,2 (era 1,8)
        viaDito = dx
        if -dx > 50, !(p.piccola && Date().timeIntervalSince(p.fissataAlle) <= 0.8) { rientra() }
    }

    /// 15.0 (5): il rientro chiesto dal dito: la posizione si congela e la tab rientra da lì (15.0 (8): scivolando dritta).
    private func rientra() {
        guard p.chiusura == nil else { return }
        viaChiusa = viaDito
        p.chiudi(muto: false)
    }

    /// 15.0 (5) (il signore, 12:10: «in tutti i punti»): dalle carte, quando sono già finite da quel lato (l'ultima al centro, o una
    /// sola), il dito che va a sinistra si porta dietro la tab come dai bordi: deciso (50 punti) rientra subito.
    private func trascinaDaCarte(_ dx: CGFloat) {
        guard p.chiusura == nil else { return }
        RegistaTocco.posto("dito", dx)
        viaDito = min(0, dx)
        if -dx > 50 { rientra() }
    }

    /// Il dito si alza dalle carte con la tab in mano: il colpo veloce la manda via, altrimenti torna al suo posto.
    private func lasciaDaCarte(_ dx: CGFloat, _ vx: CGFloat) {
        guard p.chiusura == nil else { return }
        if dx < -24 && vx < -400 { rientra(); return }
        if viaDito != 0 { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.2)) { viaDito = 0 } }
    }

    /// Lasciata: via se il dito è andato deciso a sinistra (50 punti, o 24 svelti, o lanciata), altrimenti torna al suo posto.
    private func lascia(_ v: DragGesture.Value) -> Bool {
        if p.chiusura != nil { return true }                                    // 15.0 (4): è già andata mentre il dito si muoveva
        let dx = v.translation.width, dy = abs(v.translation.height)
        let lanciata = dx < -24 && v.predictedEndTranslation.width < -170
        if dx < 0, -dx > dy * 1.2, TabPagineVista.deciso(v) || lanciata, !ZoomTab.tocchiFermi {
            rientra()                                                     // la chiusura parte da dove l'ha lasciata il dito
            return true
        }
        if viaDito != 0 { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.2)) { viaDito = 0 } }
        return false
    }

    private func fineTesta(_ v: DragGesture.Value) {
        guard !p.piccola else { return }
        // 5 dic (video delle 08:32: pizzicando la tab grande, il dito che va a sinistra la mandava via): col pizzico non chiude
        _ = lascia(v)
    }

    private func finePiccola(_ v: DragGesture.Value) {
        guard Date().timeIntervalSince(p.fissataAlle) > 0.8 else { viaDito = 0; return }   // la pressione lunga ha appena fissato
        guard !ZoomTab.tocchiFermi else { viaDito = 0; return }              // 5 dic: il dito che si alza dal pizzico non fa niente
        if lascia(v) { return }
        if abs(v.translation.width) < 10, abs(v.translation.height) < 10 { p.stringi(false) }
    }
}

/// MARK XVI: la tab dell'avvio si accende e si spegne con lo stesso tremolio degli ologrammi in alto (AvvioOlo), nello stesso istante.
private struct TremolioAvvio: ViewModifier {
    let nata: Date?
    let spenta: Date?

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: nil, paused: nata == nil || ferma)) { tl in
            content.opacity(quanto(tl.date))
        }
    }
    private var ferma: Bool { spenta == nil && Date().timeIntervalSince(nata ?? .distantPast) > 0.6 }
    private func quanto(_ ora: Date) -> Double {
        guard let nata else { return 1 }
        if let spenta { return AvvioOlo.spento(AvvioOlo.spegni + ora.timeIntervalSince(spenta)) }
        return max(.quasiNiente, AvvioOlo.accendi(ora.timeIntervalSince(nata) / AvvioOlo.accensioneAnello).opacita)     // mai zero: si rifarebbe tutta
    }
}

/// Le pagine a dischi (Cover Flow): la carta al centro guarda lui, le altre ai lati girate di 62° e impilate. Il dito sceglie la
/// direzione dopo 6 punti e non la cambia più: di lato scorrono i dischi (lasciati vanno per inerzia e si fermano su uno); verso
/// l'alto la pagina sotto il dito sale con lui, sfuma e si rimpicciolisce: lasciata oltre metà altezza (o con un colpo svelto) vola
/// via e si chiude, come le app nel multitasking di iOS, altrimenti torna giù. Un tocco: su una pagina di lato la porta al centro,
/// su quella al centro la apre. Qui la tab non si chiude mai.
private struct LibroPagine: View {
    @ObservedObject var p: Pagine
    let voci: [PilaSezioni.Voce]
    let icone: [String: String]
    let apri: (UUID) -> Void
    let chiudi: (UUID) -> Void
    /// 15.0 (5): il dito che va a sinistra quando le carte sono già finite porta la tab (e quando si alza la lascia).
    var trascinaTab: (CGFloat) -> Void = { _ in }
    var lasciaTab: (CGFloat, CGFloat) -> Void = { _, _ in }

    private enum Asse { case nessuno, lato, su, giu }
    /// 15.0 (5): questo trascinamento ha preso la tab (le carte restano ferme).
    @State private var tabInMano = false
    @State private var asse: Asse = .nessuno
    @State private var off0: Double = 0
    @State private var cartaSu: Int?
    @State private var alzata: CGFloat = 0
    @State private var vola: Int?
    @State private var ultimoScatto = -1
    /// 23 nov: quando il dito si è appoggiato (lo swipe veloce verso sinistra chiude la tab).
    @State private var appoggio: Date?
    /// 5 dic: questo trascinamento è diventato un pizzico (due dita): fino a dita alzate non fa niente.
    @State private var pizzicato = false
    /// 14.0 (29) · IL TRASCINAMENTO: la carta tenuta ferma 0,45 s diventa ologramma (Trascina); dove sta il libro nella finestra
    /// (per portare il dito nelle coordinate della finestra, anche con la tab ingrandita); la carta in mano.
    @State private var presaTask: Task<Void, Never>?
    @State private var presaID: UUID?
    @State private var rettGlobale: CGRect = .zero
    /// 26 dic: dove comincia il libro dentro la tab: il dito arriva misurato dal posto della tab («tabFerma»), le carte si cercano nel libro.
    @State private var origine: CGPoint = .zero
    private func nelLibro(_ q: CGPoint) -> CGPoint { CGPoint(x: q.x - origine.x, y: q.y - origine.y) }
    @ObservedObject private var trascina = Trascina.condiviso

    /// 25 dic: le carte da disegnare, cioè quelle che si vedono. Oltre 3,2 posti dal centro una carta è trasparente: all'avvio, a ogni
    /// fotogramma, se ne muovevano 37 per vederne 7. La figura è la stessa (quelle fra 3,2 e 3,4 sono pronte, ancora invisibili).
    nonisolated static func visibili(_ off: Double, _ n: Int) -> Range<Int> {
        let da = max(0, min(n, Int((off - 3.4).rounded(.up))))
        return da..<max(da, min(n, Int((off + 3.4).rounded(.down)) + 1))
    }
    /// Una carta che si vede (`i`) e il posto in cui sta. 2 gen 2027 (fluidità): all'avvio scorrono 38 carte in cinque secondi su otto posti fissi, e una carta
    /// uscita di vista diventa la prossima: prima se ne buttava una e se ne costruiva un'altra ogni 70 millesimi. Con le pagine vere ogni carta resta la sua.
    private struct InVista: Identifiable { let i: Int, id: Int }
    private static func inVista(_ off: Double, _ n: Int, avvio: Bool) -> [InVista] {
        var v: [InVista] = []
        for i in visibili(off, n) { v.append(InVista(i: i, id: avvio ? i % 8 : i)) }
        return v
    }

    var body: some View { let _ = RegistaTocco.conta("Asse");
        GeometryReader { g in
            let W = Double(g.size.width), H = Double(g.size.height)
            let CH = max(26, min(88, H - 8)), CW = (CH * 0.74).rounded()
            TimelineView(.animation(minimumInterval: nil, paused: p.avvio == nil && p.corsa == nil && vola == nil)) { tl in
                let off = p.offAdesso(tl.date)
                let avvio = p.avvio
                let n = avvio?.nomi.count ?? voci.count
                ZStack(alignment: .topLeading) {
                    // il piano di luce su cui scorrono
                    LinearGradient(stops: [.init(color: TintaTab.chiaro.opacity(0), location: 0), .init(color: TintaTab.chiaro.opacity(0.8), location: 0.3),
                                           .init(color: TintaTab.chiaro.opacity(0.8), location: 0.7), .init(color: TintaTab.chiaro.opacity(0), location: 1)],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: max(0, W - 16), height: 1)
                        .shadow(color: Olo.azzurro, radius: 3)
                        .offset(x: 8, y: H - 3)
                        .zIndex(400)
                    if n == 0 {
                        Text("NESSUNA\nPAGINA")
                            .font(.system(size: 6.5, weight: .bold, design: .monospaced)).tracking(1.2)
                            .lineSpacing(3.5)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Olo.ciano.opacity(0.45))
                            .frame(width: W, height: H)
                    }
                    ForEach(Self.inVista(off, n, avvio: avvio != nil)) { c in
                        carta(c.i, off: off, avvio: avvio, W: W, CW: CW, CH: CH)
                    }
                }
                .frame(width: W, height: H, alignment: .topLeading)
                .onChange(of: Int(off.rounded())) { _, k in scatto(k, n) }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("tabFerma"))
                    .onChanged { v in segue(v, W: W, CW: CW, CH: CH) }
                    .onEnded { v in fine(v, W: W, CW: CW, CH: CH) }
            )
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { r in
                rettGlobale = r
                let k = Double(r.width) / max(1, W)                       // 14.0 (31): la carta com'è adesso (anche pizzicata)
                p.misuraCarta = CGSize(width: CW * k, height: CH * k)
            }
            .onGeometryChange(for: CGPoint.self) { $0.frame(in: .named("tabPagine")).origin } action: { origine = $0 }
            .onChange(of: p.lancioVoce) { _, _ in lanciaAlCentro(W: W, CW: CW, CH: CH) }
        }
        .frame(minHeight: 30)
        .mask(Rectangle().padding(.top, -90))                         // in alto la pagina tirata su esce e sfuma; ai lati e sotto resta dentro
    }

    /// La carta `i`, con la carta `off` al centro.
    private func carta(_ i: Int, off: Double, avvio: Pagine.Avvio?, W: Double, CW: Double, CH: Double) -> some View {
        let d = Double(i) - off, ad = abs(d)
        // 23 nov: ogni carta ha la miniatura fissa della sua sezione, all'avvio e da aperta (le lontane, invisibili, no)
        let foto: UIImage? = {
            guard ad <= 3.4 else { return nil }
            if let a = avvio {
                guard a.nomi.indices.contains(i) else { return nil }
                return p.miniAvvio[a.nomi[i]]
            }
            return voci.indices.contains(i) ? Pagine.miniatura(voci[i]) : nil
        }()
        let icona: String = avvio.map { $0.icone[i] } ?? (icone[voci[i].nomeVisto] ?? voci[i].sezione.iconaDiRiserva)
        let inMano: Bool = avvio == nil && voci.indices.contains(i) && trascina.fantasma == voci[i].id   // 14.0 (29)
        return CartaPagina(foto: foto, icona: icona, cur: ad < 0.5, lum: 1.15 - 0.45 * min(1, ad))
            .frame(width: CW, height: CH)
            .opacity(inMano ? 0.16 : 1)                    // 14.0 (29): la carta in mano resta come un'ombra
            .modifier(CoverFlow(d: d, cw: CW, ch: CH))
            .modifier(Alza(dy: cartaSu == i ? alzata : 0, ch: CH, via: vola == i))
            .opacity(ad > 3.2 ? 0 : min(1, 3.6 - ad))
            .opacity(avvio?.pronte == true ? 0 : 1)
            .brightness(avvio?.pronte == true ? 0.5 : 0)
            .offset(x: W / 2 - CW / 2, y: 3)
            .zIndex(200 - (ad * 10).rounded())
    }

    /// 14.0 (29): fra 0,45 s (14.0 (30): 0,35), se il dito è ancora fermo sulla carta, la carta si aggancia.
    private func programmaPresa(_ i: Int, W: Double, CW: Double, CH: Double, dito: CGPoint) {
        presaTask?.cancel()
        presaTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))                  // 14.0 (30): 0,35 s (il signore, 17:27)
            guard !Task.isCancelled, asse == .nessuno, !pizzicato, !ZoomTab.tocchiFermi, p.avvio == nil, vola == nil, appoggio != nil,
                  voci.indices.contains(i) else { return }
            prendi(i, W: W, CW: CW, CH: CH, dito: dito)
        }
    }

    /// La carta `i` diventa ologramma: grande quanto si vede (con la tab ingrandita, ingrandita), dove si vede, sotto il dito.
    private func prendi(_ i: Int, W: Double, CW: Double, CH: Double, dito: CGPoint) {
        let off = p.offAdesso(Date())
        let d = Double(i) - off, ad = abs(d), a = min(1, ad), sg: Double = d < 0 ? -1 : (d > 0 ? 1 : 0)
        let px = sg * (a * CW * 0.64 + max(0, ad - 1) * CW * 0.26), z = -a * 22 - max(0, ad - 1) * 4, k = 150 / (150 - z)
        let s = Double(rettGlobale.width) / max(1, W)
        let centro = CGPoint(x: Double(rettGlobale.minX) + (W / 2 + px * k) * s, y: Double(rettGlobale.minY) + (3 + CH / 2) * s)
        let v = voci[i]
        presaID = v.id
        Trascina.condiviso.prendi(voce: v.id, nome: v.nomeVisto, immagine: Pagine.miniatura(v), centro: centro,
                                  misura: CGSize(width: CW * s, height: CH * s), dito: globale(dito, W: W), indice: i, totale: voci.count,
                                  chiudi: chiudi)
    }

    /// 14.0 (30) · «lanciala nella tab»: la carta al centro si aggancia (si vede il lampo) e parte verso la 3V, come lanciata col dito.
    private func lanciaAlCentro(W: Double, CW: Double, CH: Double) {
        guard p.avvio == nil, vola == nil, presaID == nil, !voci.isEmpty else { return }
        let i = max(0, min(voci.count - 1, Int(p.offAdesso(Date()).rounded())))
        prendi(i, W: W, CW: CW, CH: CH, dito: CGPoint(x: W / 2, y: 3 + CH / 2))
        presaID = nil                                                     // nessun dito: la carta è della voce
        Trascina.condiviso.lanciaVerso3V()
    }

    /// Un punto del libro nelle coordinate della finestra.
    private func globale(_ q: CGPoint, W: Double) -> CGPoint {
        let k = rettGlobale.width / max(1, CGFloat(W))
        return CGPoint(x: rettGlobale.minX + q.x * k, y: rettGlobale.minY + q.y * k)
    }

    /// Lo scatto della click wheel quando una carta passa al centro (mai durante l'avvio: c'è la traccia).
    private func scatto(_ k: Int, _ n: Int) {
        guard p.avvio == nil, k != ultimoScatto, k >= 0, k < n else { ultimoScatto = k; return }
        ultimoScatto = k
        Suoni.scattoRuota()
    }

    /// La carta sotto il dito (la più in alto fra quelle che lo contengono), con la stessa prospettiva delle carte.
    private func cartaSotto(_ x: Double, W: Double, CW: Double) -> Int? {
        let off = p.offAdesso(Date())
        var meglio: (i: Int, z: Double)?
        for i in voci.indices {
            let d = Double(i) - off, ad = abs(d), a = min(1, ad), sg: Double = d < 0 ? -1 : (d > 0 ? 1 : 0)
            let px = sg * (a * CW * 0.64 + max(0, ad - 1) * CW * 0.26), z = -a * 22 - max(0, ad - 1) * 4
            let k = 150 / (150 - z), centro = W / 2 + px * k, mezzo = CW / 2 * cos(a * 62 * .pi / 180) * k
            if abs(x - centro) <= max(6, mezzo), meglio.map({ 200 - ad * 10 > $0.z }) ?? true { meglio = (i, 200 - ad * 10) }
        }
        return meglio?.i
    }

    private func segue(_ v: DragGesture.Value, W: Double, CW: Double, CH: Double) {
        guard p.avvio == nil, vola == nil, !voci.isEmpty else { return }
        // 14.0 (29): la carta in mano segue il dito (uno a uno, nella finestra); col pizzico torna alla sua carta
        if presaID != nil {
            if ZoomTab.tocchiFermi { Trascina.condiviso.annulla(); presaID = nil; return }
            Trascina.condiviso.segui(globale(nelLibro(v.location), W: W))
            return
        }
        // appoggiato su una carta: se resta fermo 0,45 s la carta si aggancia (la pressione lunga della tab non fissa)
        if appoggio == nil {
            let carta = cartaSotto(Double(nelLibro(v.startLocation).x), W: W, CW: CW)
            p.ditoSuCarta = carta != nil
            if let i = carta { programmaPresa(i, W: W, CW: CW, CH: CH, dito: nelLibro(v.startLocation)) }
        }
        // 5 dic (il signore, 06:23: «trova i conflitti coi comandi touch»): col pizzico il dito non fa scorrere le carte e non alza una
        // pagina (lasciata andrebbe via e si chiuderebbe): quello che aveva cominciato torna com'era
        if ZoomTab.tocchiFermi || pizzicato {
            if !pizzicato {
                pizzicato = true
                if asse == .lato { p.off = off0 }
                if alzata != 0 { withAnimation(.spring(duration: 0.26, bounce: 0.35)) { alzata = 0 } }
                cartaSu = nil
            }
            return
        }
        if appoggio == nil { appoggio = Date() }
        let dx = Double(v.translation.width), dy = Double(v.translation.height)
        if asse == .nessuno {
            guard hypot(dx, dy) >= 6 else { return }
            p.ferma(Date())
            off0 = p.off
            let carta = cartaSotto(Double(nelLibro(v.startLocation).x), W: W, CW: CW)
            asse = abs(dx) >= abs(dy) ? .lato : (dy < 0 && carta != nil ? .su : .giu)
            cartaSu = asse == .su ? carta : nil
        }
        switch asse {
        case .lato:
            let n = Double(voci.count - 1)
            // 15.0 (5) (il signore, 12:10: «agganciarla subito in tutti i punti della tab bassa»): le carte già finite da quel lato
            // (l'ultima al centro, o una sola) e il dito va a sinistra: niente elastico, il dito si porta dietro la tab
            if off0 >= n - 0.01, dx < 0, -dx > abs(dy) * 1.2 {
                if !tabInMano { tabInMano = true; p.off = off0 }
                trascinaTab(CGFloat(dx))
                return
            }
            if tabInMano { tabInMano = false; trascinaTab(0) }
            let o = off0 - dx / 18
            p.off = o < 0 ? o * 0.35 : (o > n ? n + (o - n) * 0.35 : o)
        case .su:
            alzata = CGFloat(min(0, dy))
        default:
            break
        }
    }

    private func fine(_ v: DragGesture.Value, W: Double, CW: Double, CH: Double) {
        let partito = appoggio
        let eraPizzico = pizzicato || ZoomTab.tocchiFermi
        defer { asse = .nessuno; appoggio = nil; pizzicato = false; tabInMano = false }
        presaTask?.cancel()
        presaTask = nil
        p.ditoSuCarta = false
        if tabInMano, presaID == nil {                                    // 15.0 (5): il dito aveva la tab: decide la tab
            lasciaTab(v.translation.width, v.velocity.width)
            return
        }
        if presaID != nil {                                               // 14.0 (29): la carta in mano
            presaID = nil
            let k = rettGlobale.width / max(1, CGFloat(W))
            Trascina.condiviso.lascia(dito: globale(nelLibro(v.location), W: W), velocita: CGSize(width: v.velocity.width * k, height: v.velocity.height * k))
            alzata = 0
            cartaSu = nil
            return
        }
        if eraPizzico {                                                   // col pizzico: niente tocco, niente chiusura, carte ferme
            if asse == .lato { p.vaiA(Int(off0.rounded()), totale: voci.count) }
            alzata = 0
            cartaSu = nil
            return
        }
        guard p.avvio == nil, vola == nil, !voci.isEmpty else { return }
        let n = voci.count
        switch asse {
        case .lato:
            // 23 nov (scelta del signore: «swipe veloce chiude»): il colpo veloce verso sinistra (orizzontale, almeno 40 punti, oltre
            // 0,6 punti al millisecondo dall'appoggio) chiude la tab anche da aperta, dalle carte; il dito lento le fa scorrere
            let dx = Double(v.translation.width), dy = abs(Double(v.translation.height))
            let ms = max(1, Date().timeIntervalSince(partito ?? Date()) * 1000)
            // 13.9 (22) (il signore, 06:40: «ovunque, anche sulle carte»): basta uno swipe normale e deciso verso sinistra (40 punti,
            // 0,35 punti al millisecondo dall'appoggio, o lasciato andare a 500 punti al secondo); il dito lento le fa scorrere
            // 14.0 (44) (il signore, 10 dic 10:19, «concordo»: girando veloce il cover flow la tab si chiudeva): come Apple, sulle carte
            // il colpo veloce fa girare le carte; chiude la tab solo se le carte erano già finite da quel lato (l'ultima al centro)
            let allaFine = off0 >= Double(n - 1) - 0.01
            if allaFine, dx < -40, -dx > dy * 1.8, -dx / ms > 0.35 || v.velocity.width < -500 {
                p.chiudi(muto: false)
                return
            }
            let lancio = -Double(v.velocity.width) / 1000 * 9                   // inerzia: più veloce, più carte
            p.vaiA(Int((p.off + lancio).rounded()), totale: n)
        case .su:
            guard let i = cartaSu, voci.indices.contains(i) else { alzata = 0; cartaSu = nil; return }
            let dy = Double(v.translation.height)
            if -dy > CH * 0.5 || v.velocity.height < -500 {
                // via: vola in alto e si chiude
                let id = voci[i].id
                Suoni.filoVia()
                withAnimation(.timingCurve(0.3, 0, 0.8, 0.6, duration: 0.2)) { vola = i }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(210))
                    chiudi(id)
                    var t = Transaction()
                    t.disablesAnimations = true
                    withTransaction(t) { vola = nil; alzata = 0; cartaSu = nil }
                    p.vaiA(min(i, max(0, n - 2)), totale: max(1, n - 1))
                }
            } else {
                withAnimation(.spring(duration: 0.26, bounce: 0.35)) { alzata = 0 }
                Task { @MainActor in try? await Task.sleep(for: .milliseconds(270)); if alzata == 0 { cartaSu = nil } }
            }
        case .giu:
            break
        case .nessuno:
            // un tocco: di lato la porta al centro, al centro la apre
            guard Date().timeIntervalSince(p.fissataAlle) > 0.8 else { return }   // la pressione lunga ha appena fissato
            guard let i = cartaSotto(Double(nelLibro(v.startLocation).x), W: W, CW: CW), voci.indices.contains(i) else { return }
            if i != Int(p.offAdesso(Date()).rounded()) { p.vaiA(i, totale: n); return }
            // 14.0 (36) (il signore: «quando apro le schede dalla tab, la tab piccola si chiude sempre, e invece deve rimanere aperta
            // come quella grande»): la sezione si apre e la tab bassa resta dov'è
            apri(voci[i].id)
        }
    }
}

/// Una carta: la foto della pagina (velata di ciano, con un riflesso) e sopra la sua icona.
private struct CartaPagina: View {
    let foto: UIImage?
    let icona: String
    let cur: Bool
    let lum: Double

    var body: some View { let _ = RegistaTocco.conta("CartaPagina");
        let forma = RoundedRectangle(cornerRadius: 4)
        // 13.8 (4) (il signore, 22 nov 12:12, con la foto di una pagina olografica sopra JARVIS: «le carte vanno rese trasparenti
        // olografiche, più luminose quando selezionate; trasparenze vere»): la carta non ha più il fondo pieno né il nero dei lati:
        // è la pagina vera in versione olografica (la foto, la tinta ciano leggera, le righe), e attraverso si vede quello che c'è
        // dietro. Al centro, selezionata: la pagina quasi piena, più luminosa, il bordo acceso. Ai lati: più tenue e trasparente.
        // L'icona della sezione resta solo su una carta senza miniatura.
        ZStack {
            // 12:06 («alcune pagine non sono uguali di altezza»): la carta è sempre CW × CH, la foto non le dà mai la sua misura
            Color(red: 3 / 255, green: 13 / 255, blue: 16 / 255).opacity(cur ? 0.22 : 0.32)
                .overlay(alignment: .top) {
                    if let foto {
                        Image(uiImage: foto)
                            .resizable()
                            .scaledToFill()
                            .opacity(cur ? 0.92 : 0.5)
                    }
                }
                .clipped()
            Olo.azzurro.blendMode(.color).opacity(cur ? 0.3 : 0.5)
            VeloCarta()
            if foto == nil {
                GlifoSezione(icona: icona, lato: 13)
                    .foregroundStyle(Olo.ciano)
                    .shadow(color: Olo.azzurro, radius: 2)
            }
        }
        .compositingGroup()                                        // la tinta colora la pagina, non quello che c'è dietro
        .brightness(cur ? 0.12 : 0)
        .opacity(cur ? 1 : max(0.35, lum))                         // ai lati più tenue (prima un velo nero: la carta diventava piena)
        .clipShape(forma)
        .overlay(forma.strokeBorder(Olo.ciano.opacity(cur ? 0.8 : 0.3), lineWidth: 1))
        .overlay { if cur { forma.stroke(Olo.azzurro.opacity(0.22), lineWidth: 6).blur(radius: 5).clipShape(forma) } }
        .shadow(color: Olo.azzurro.opacity(cur ? 0.45 : 0), radius: 6)
    }
}

/// Il velo della miniatura: un riflesso in diagonale (23 nov, il signore: «senza righine orizzontali»: niente più righe di scansione, come il mockup).
/// 2 gen 2027 (fluidità): è sempre lo stesso, quindi si disegna una volta alla misura della carta aperta e si mostra come figura. Da disegno vivo ogni carta che
/// arrivava chiedeva una superficie nuova alla scheda grafica, e lo schermo si fermava ad aspettarla.
private struct VeloCarta: View {
    var body: some View { let _ = RegistaTocco.conta("VeloCarta");
        if let f = Self.figura { Image(decorative: f, scale: CGFloat(Self.punti)).resizable().allowsHitTesting(false) }
    }

    private static let punti = 3
    private static let figura: CGImage? = {
        let w = 65, h = 88                                         // CW × CH della tab aperta: le altre misure hanno le stesse proporzioni
        let (r, g, b): (CGFloat, CGFloat, CGFloat) = (72 / 255, 226 / 255, 232 / 255)                                     // Olo.azzurro
        let luce: [CGFloat] = [r, g, b, 0.2, r, g, b, 0, r, g, b, 0, r, g, b, 0.12]
        guard let spazio = CGColorSpace(name: CGColorSpace.sRGB),
              let sfuma = CGGradient(colorSpace: spazio, colorComponents: luce, locations: [0, 0.38, 0.7, 1], count: 4),
              let c = CGContext(data: nil, width: w * punti, height: h * punti, bitsPerComponent: 8, bytesPerRow: 0, space: spazio,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.translateBy(x: 0, y: CGFloat(h * punti))
        c.scaleBy(x: CGFloat(punti), y: -CGFloat(punti))                                                                  // dall'alto, come SwiftUI
        let W = Double(w), H = Double(h), a = 120.0 * .pi / 180, dx = sin(a), dy = -cos(a), l = abs(W * dx) + abs(H * dy)
        c.drawLinearGradient(sfuma, start: CGPoint(x: W / 2 - dx * l / 2, y: H / 2 - dy * l / 2), end: CGPoint(x: W / 2 + dx * l / 2, y: H / 2 + dy * l / 2),
                             options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        return c.makeImage()
    }()
}

/// Il Cover Flow del mockup: la carta `d` posti dal centro si sposta di lato, va indietro e gira di 62° attorno al suo asse, con la
/// prospettiva di 150 punti centrata sul libro (come `perspective: 150px` e `rotateY` del mockup).
nonisolated private struct CoverFlow: GeometryEffect {
    let d: Double
    let cw: Double
    let ch: Double

    var animatableData: EmptyAnimatableData {
        get { EmptyAnimatableData() }
        set {}
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let ad = abs(d), a = min(1, ad), sg: Double = d < 0 ? -1 : (d > 0 ? 1 : 0)
        let x = sg * (a * cw * 0.64 + max(0, ad - 1) * cw * 0.26)
        let rot = -sg * a * 62 * .pi / 180
        let z = -a * 22 - max(0, ad - 1) * 4
        let mx = Double(size.width) / 2, my = Double(size.height) / 2
        // dal centro della carta: gira, va di lato e indietro; poi la prospettiva (l'occhio a 150 punti), e di nuovo al suo posto
        var m = CATransform3DMakeTranslation(-mx, -my, 0)
        m = CATransform3DConcat(m, CATransform3DMakeRotation(rot, 0, 1, 0))
        m = CATransform3DConcat(m, CATransform3DMakeTranslation(x, 0, z))
        var prospettiva = CATransform3DIdentity
        prospettiva.m34 = -1 / 150
        m = CATransform3DConcat(m, prospettiva)
        m = CATransform3DConcat(m, CATransform3DMakeTranslation(mx, my, 0))
        return ProjectionTransform(m)
    }
}

/// La pagina tirata su col dito (sale, si rimpicciolisce, sfuma) o che vola via verso l'alto, chiusa.
private struct Alza: ViewModifier {
    let dy: CGFloat
    let ch: Double
    let via: Bool
    func body(content: Content) -> some View {
        let u = min(1, max(0, Double(-dy) / (ch * 1.1)))
        content
            .scaleEffect(via ? 0.82 : 1 - 0.18 * u)
            .offset(y: via ? -ch * 1.6 : dy)
            .opacity(via ? 0 : 1 - 0.75 * u)
            .brightness(via ? 0.5 : 0)
    }
}

/// La nascita, come FILO ma dall'angolo in alto a sinistra: una riga che si allunga e poi si apre (scale .2,.04 → 1,.04 → 1,1).
private struct NascitaPagine: ViewModifier, Animatable {
    var fase: Double
    nonisolated var animatableData: Double {
        get { fase }
        set { fase = newValue }
    }
    func body(content: Content) -> some View {
        let p = fase
        let sx = p < 0.45 ? 0.2 + 0.8 * p / 0.45 : 1
        let sy = p < 0.45 ? 0.04 : 0.04 + 0.96 * (p - 0.45) / 0.55
        return content
            .scaleEffect(x: sx, y: sy, anchor: .topLeading)
            .opacity(p < 0.45 ? p / 0.45 : 1)
    }
}

/// Le carte si accendono tremolando dopo la nascita (0,36 s, dopo 0,17 s), con un lampo che si spegne (le tappe del mockup).
private struct TremolioLibro: ViewModifier, Animatable {
    var p: Double
    nonisolated var animatableData: Double {
        get { p }
        set { p = newValue }
    }
    func body(content: Content) -> some View {
        let u = min(1, max(0, p))
        let tappe: [(Double, Double)] = [(0, 0), (0.25, 0.8), (0.4, 0.2), (0.55, 0.95), (0.7, 0.5), (1, 1)]
        var o = 1.0
        if u < 1 {
            o = 0
            for k in 1..<tappe.count where u <= tappe[k].0 {
                o = tappe[k - 1].1 + (tappe[k].1 - tappe[k - 1].1) * (u - tappe[k - 1].0) / (tappe[k].0 - tappe[k - 1].0)
                break
            }
        }
        return content
            .opacity(o)
            .brightness(u < 1 ? 0.6 * (1 - u) : 0)
    }
}

/// 15.0 (8) (il signore, 11 dic 16:55: «la fai rientrare dritta… non la fai chiudere»): il rientro scivola dritto a sinistra, intero
/// e pieno, fino a uscire tutto dallo schermo (`fuori` punti), da dove l'ha lasciata il dito. Uguale per tutte le chiusure (col
/// dito, la X, a voce, da sola). Prima (15.0 (5)–(7)): la nascita al contrario, che la schiacciava in una riga di luce. `p` va da 0
/// a 1 nei 0,16 s del rientro (TempiTab.curvaVia).
private struct ChiusuraPagine: ViewModifier, Animatable {
    var p: Double
    let fuori: CGFloat
    nonisolated var animatableData: Double {
        get { p }
        set { p = newValue }
    }
    func body(content: Content) -> some View {
        content.offset(x: -fuori * CGFloat(min(1, max(0, p))))
    }
}

/// Il simbolo di una sezione, come sulla corona (IconaPila, senza la cornice), grande `lato`.
struct GlifoSezione: View {
    let icona: String
    let lato: CGFloat
    var body: some View { let _ = RegistaTocco.conta("GlifoSezione");
        Group {
            switch icona {
            case "profiler": IconaProfiler().scaleEffect(lato / 15)
            case "satellite": IconaSatellite(lato: lato)
            case "social": IconaSocial().scaleEffect(lato / 15)
            case "studio": IconaStudio(pieno: true).frame(width: lato, height: lato)
            case "vinile": IconaVinile().frame(width: lato, height: lato)
            case "bacchetta": IconaBacchetta().frame(width: lato, height: lato)      // 15.0 (16) (debug): il Workshop (prima: nessun simbolo)
            case "obiettivi": IconaObiettivi().frame(width: lato, height: lato)       // 15.0 (35): Obiettivi
            case "archivio": IconaArchivio().frame(width: 22, height: 22).scaleEffect(lato / 22)
            case "costi":
                if UIImage(named: "langfuse-logo") != nil {
                    Image("langfuse-logo").resizable().renderingMode(.template).scaledToFit().frame(width: lato, height: lato)
                } else {
                    Image(systemName: "gauge.with.dots.needle.33percent").font(.system(size: lato * 0.95))
                }
            default:
                if icona.hasPrefix("logo:") {
                    Image(String(icona.dropFirst(5))).resizable().renderingMode(.template).scaledToFit().frame(width: lato, height: lato)
                } else {
                    Image(systemName: icona).font(.system(size: lato * 0.95))
                }
            }
        }
        .symbolRenderingMode(.monochrome)
        .frame(width: lato, height: lato)
        .accessibilityHidden(true)
    }
}

/// I simboli piccoli della riga di stato (come il mockup): il telefono, l'orologio, le onde del Wi-Fi.
private struct GlifoTab: View {
    enum Disegno { case telefono, orologio, onde }
    let disegno: Disegno
    var body: some View { let _ = RegistaTocco.conta("Disegno");
        Canvas { gc, size in RegistaTocco.tela("TabPagine:1829");
            let (vw, vh): (Double, Double) = disegno == .telefono ? (8, 14) : (disegno == .orologio ? (10, 14) : (14, 10))
            let k = min(Double(size.width) / vw, Double(size.height) / vh)
            var g = gc
            g.scaleBy(x: k, y: k)
            let colore = GraphicsContext.Shading.color(Olo.ciano)
            switch disegno {
            case .telefono:
                g.stroke(Path(roundedRect: CGRect(x: 1, y: 0.8, width: 6, height: 12.4), cornerRadius: 1.6), with: colore, lineWidth: 1.1)
                var p = Path(); p.move(to: CGPoint(x: 3, y: 2.4)); p.addLine(to: CGPoint(x: 5, y: 2.4))
                g.stroke(p, with: colore, style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
            case .orologio:
                g.stroke(Path(roundedRect: CGRect(x: 1.5, y: 3, width: 7, height: 8), cornerRadius: 2), with: colore, lineWidth: 1.1)
                var p = Path()
                p.move(to: CGPoint(x: 3.2, y: 3)); p.addLine(to: CGPoint(x: 3.6, y: 0.8)); p.addLine(to: CGPoint(x: 6.4, y: 0.8)); p.addLine(to: CGPoint(x: 6.8, y: 3))
                p.move(to: CGPoint(x: 3.2, y: 11)); p.addLine(to: CGPoint(x: 3.6, y: 13.2)); p.addLine(to: CGPoint(x: 6.4, y: 13.2)); p.addLine(to: CGPoint(x: 6.8, y: 11))
                g.stroke(p, with: colore, lineWidth: 0.9)
            case .onde:
                var p = Path()
                for (r, y, meta) in [(8.6, 3.6, 6.0), (5.6, 5.8, 4.0), (2.6, 8.0, 2.0)] as [(Double, Double, Double)] {
                    // un arco da (7 − meta, y) a (7 + meta, y) che sale, come «a r r 0 0 1» del mockup
                    let cy = y + sqrt(max(0, r * r - meta * meta))
                    let a0 = atan2(y - cy, (7 - meta) - 7), a1 = atan2(y - cy, (7 + meta) - 7)
                    p.move(to: CGPoint(x: 7 - meta, y: y))
                    p.addArc(center: CGPoint(x: 7, y: cy), radius: r, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false)
                }
                g.stroke(p, with: colore, style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            }
        }
        .shadow(color: Olo.azzurro.opacity(0.8), radius: 1.5)
        .accessibilityHidden(true)
    }
}
/// Banco (solo ramo del robot): un effetto messo o tolto.
struct SeBanco<M: ViewModifier>: ViewModifier {
    let si: Bool
    let m: M
    @ViewBuilder func body(content: Content) -> some View { if si { content.modifier(m) } else { content } }
}
private struct GruppoBanco: ViewModifier { func body(content: Content) -> some View { content.geometryGroup() } }
/// Una cura sui pezzi fermi: 1 geometryGroup, 2 compositingGroup, 5 drawingGroup.
private struct CuraBanco: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        switch RegistaTocco.cura {
        case 1: content.geometryGroup()
        case 2: content.compositingGroup()
        case 5: content.drawingGroup()
        default: content
        }
    }
}
private struct LampoBanco: ViewModifier { let l: Double; func body(content: Content) -> some View { content.brightness(l) } }
private struct ScalaBanco: ViewModifier { let s: CGFloat; func body(content: Content) -> some View { content.scaleEffect(s, anchor: .topLeading) } }
private struct LuceBanco: ViewModifier { let o: Double; func body(content: Content) -> some View { content.opacity(o) } }
private struct ViaBanco: ViewModifier { let x: CGFloat; func body(content: Content) -> some View { content.offset(x: x) } }
private struct DitoBanco: ViewModifier { let si: Bool; func body(content: Content) -> some View { content.allowsHitTesting(si).accessibilityHidden(!si) } }
private struct VoceBanco: ViewModifier { func body(content: Content) -> some View { content.accessibilityElement(children: .contain).accessibilityLabel("PAGINE") } }
private struct MossaBanco: ViewModifier { let q: CGRect; func body(content: Content) -> some View { content.animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.25), value: q) } }
private struct SpazioBanco: ViewModifier { func body(content: Content) -> some View { content.contentShape(Rectangle()).coordinateSpace(.named("tabPagine")) } }
private struct RettBanco: ViewModifier { let p: Pagine; func body(content: Content) -> some View { content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { p.rett = $0 } } }
private struct PizzicoBanco: ViewModifier { func body(content: Content) -> some View { content.simultaneousGesture(MagnifyGesture(minimumScaleDelta: 0.01).onEnded { _ in }) } }
private struct DitaBanco: ViewModifier {
    func body(content: Content) -> some View {
        content
            .gesture(DragGesture(minimumDistance: 10).onEnded { _ in }, including: .subviews)
            .simultaneousGesture(DragGesture(minimumDistance: 10, coordinateSpace: .named("tabFerma")).onEnded { _ in })
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.45, maximumDistance: 10).onEnded { _ in })
    }
}
#endif
