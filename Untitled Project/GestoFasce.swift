import Foundation
import SwiftUI
import UIKit
import QuartzCore

// MARK: - Quanto si è spostato il dito

/// 26 e 27 dic (il robot sugli iPhone virtuali, iOS 18.6 e 27.2). `translation` non conta i primi 10 punti, quelli che servono a iOS per riconoscere lo
/// swipe, e su iOS 27 da lì riparte da zero. Se iOS lo riconosce proprio a 10 punti, e più il dito è calmo più capita, quando chiede se può cominciare
/// `translation` è zero: lo swipe veniva rifiutato (la tab che non esce, la sezione che non cambia «al primo colpo»). Qui si conta sempre da dove il
/// dito si è appoggiato (lo segna `shouldReceive`, al primo dito): uguale dappertutto.
extension UIPanGestureRecognizer {
    func spostamento(da partenza: CGPoint, in v: UIView?) -> CGPoint {
        let p = location(in: v)
        return CGPoint(x: p.x - partenza.x, y: p.y - partenza.y)
    }
    /// Da che parte va il dito quando iOS chiede se lo swipe può cominciare.
    func direzione(da partenza: CGPoint, in v: UIView?) -> CGPoint {
        let s = spostamento(da: partenza, in: v)
        return s == .zero ? velocity(in: v) : s
    }
}

// MARK: - Lo swipe di lato dentro una pagina che scorre

/// 31 dic e 1 gen (il robot, iOS 27): con `DragGesture` sulle righe (il Workshop, i messaggi della chat) un colpo svelto in su o in giù non faceva scorrere la
/// pagina. Se il dito passa la distanza minima in un fotogramma solo, il gesto di SwiftUI parte insieme allo scorrimento e iOS annulla quest'ultimo. Questo è
/// uno swipe di iOS che in verticale non comincia mai. Si usa dopo iOS 18: lì, provato con gli stessi colpi, non succede e resta `DragGesture`. Nella chat no, anche
/// su iOS 18: col gesto di SwiftUI, scorrendo di lato le foto di una risposta, se ne andava il messaggio.
///
/// Lo swipe verso sinistra di una riga dentro una pagina che scorre. `muove`: di quanto il dito è a sinistra di dove si è appoggiato; `fine`: alzato,
/// lo spostamento intero (nil se iOS l'ha interrotto).
@available(iOS 18.0, *)
struct SwipeSinistra: UIGestureRecognizerRepresentable {
    let attivo: Bool
    let muove: (CGFloat) -> Void
    let fine: (CGPoint?) -> Void

    func makeUIGestureRecognizer(context: Context) -> DitoDiLato { DitoDiLato() }
    func updateUIGestureRecognizer(_ g: DitoDiLato, context: Context) {
        if g.isEnabled != attivo { g.isEnabled = attivo }
    }
    func handleUIGestureRecognizerAction(_ g: DitoDiLato, context: Context) {
        let s = g.spostamento(da: g.partenza, in: nil)
        switch g.state {
        case .began, .changed: muove(s.x)
        case .ended: fine(s)
        case .cancelled, .failed: fine(nil)
        default: break
        }
    }
}

/// 1 gen (FILO, la mappa del Satellite, gli ologrammi): lo stesso swipe verso destra o da tutt'e due le parti. `verso`: -1 a sinistra, 1 a destra, 0 tutt'e
/// due; `rapporto`: quante volte più di lato che in su o in giù; `fine`: lo spostamento (nil se iOS l'ha interrotto) e la velocità, in punti al secondo.
@available(iOS 18.0, *)
struct SwipeDiLato: UIGestureRecognizerRepresentable {
    let verso: CGFloat
    let rapporto: CGFloat
    let muove: (CGPoint) -> Void
    let fine: (CGPoint?, CGPoint) -> Void

    func makeUIGestureRecognizer(context: Context) -> DitoDiLato { DitoDiLato(verso: verso, rapporto: rapporto) }
    func handleUIGestureRecognizerAction(_ g: DitoDiLato, context: Context) {
        let s = g.spostamento(da: g.partenza, in: nil)
        switch g.state {
        case .began, .changed: muove(s)
        case .ended: fine(s, g.velocity(in: nil))
        case .cancelled, .failed: fine(nil, .zero)
        default: break
        }
    }
}

/// Banco (solo il robot): quale dei due gesti provare. Di suo quello dell'app.
enum ProvaGesti {
    static var forza: Bool?
    static var nuovi: Bool { if let f = forza { return f }; if #available(iOS 26.0, *) { return true }; return false }
}

/// Un trascinamento di lato dentro una pagina che scorre: fino a iOS 18 quello di sempre, dopo lo swipe di iOS (`SwipeDiLato`).
struct TrascinaDiLato<Sempre: Gesture>: ViewModifier {
    let verso: CGFloat
    let rapporto: CGFloat
    let diSempre: Sempre
    let muove: (CGPoint) -> Void
    let fine: (CGPoint?, CGPoint) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *), ProvaGesti.nuovi {
            content.gesture(SwipeDiLato(verso: verso, rapporto: rapporto, muove: muove, fine: fine))
        } else {
            content.simultaneousGesture(diSempre)
        }
    }
}

/// Comincia solo se il dito va dalla sua parte (di suo a sinistra), almeno `rapporto` volte più che in su o in giù (contato da dove si è appoggiato:
/// `direzione`, qui sopra). Con gli altri gesti convive.
final class DitoDiLato: UIPanGestureRecognizer, UIGestureRecognizerDelegate {
    private(set) var partenza = CGPoint.zero
    private var appoggiato = false
    private weak var sotto: UIView?
    private let verso: CGFloat
    private let rapporto: CGFloat

    init(verso: CGFloat = -1, rapporto: CGFloat = 2) {
        self.verso = verso
        self.rapporto = rapporto
        super.init(target: nil, action: nil)
        maximumNumberOfTouches = 1
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if !appoggiato, let t = touches.first { appoggiato = true; partenza = t.location(in: nil); sotto = t.view }       // conta il primo dito
        super.touchesBegan(touches, with: event)
    }
    override func reset() {
        super.reset()
        appoggiato = false
    }

    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        let d = direzione(da: partenza, in: nil)
        guard verso == 0 || d.x * verso > 0, abs(d.x) > abs(d.y) * rapporto else { return false }
        // sotto il dito c'è qualcosa che scorre di lato (le foto di una risposta): lo swipe è suo
        var v = sotto
        while let q = v {
            if let s = q as? UIScrollView, s.contentSize.width > s.bounds.width + 1 { return false }
            v = q.superview
        }
        return true
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith altro: UIGestureRecognizer) -> Bool { true }
}

// MARK: - Il dito su un ologramma dentro una pagina che scorre

/// 1 gen (il robot, iOS 27): con `DragGesture` da zero punti un colpo svelto partito dall'ologramma (Email, Messaggi, Bea…) non faceva scorrere la pagina.
/// Qui il dito che va in su o in giù si tira fuori subito; di lato, dopo 7 punti, gira l'ologramma; alzato senza muoversi è un tocco. Sono le soglie di
/// `ManoOlo.muove`, che sente il dito dal primo contatto come prima (appoggiato ferma lo slancio).
final class DitoOlo: UIGestureRecognizer, UIGestureRecognizerDelegate {
    /// Il dito, dal primo contatto e a ogni movimento: dove si è appoggiato e dov'è (finestra).
    var segue: (CGPoint, CGPoint) -> Void = { _, _ in }
    /// Il dito non è più dell'ologramma: la pagina scorre, o lo ha preso un altro gesto.
    var perso: () -> Void = {}
    private(set) var partenza = CGPoint.zero
    private(set) var punto = CGPoint.zero
    private var dito: ObjectIdentifier?

    init() {
        super.init(target: nil, action: nil)
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard dito == nil, let t = touches.first else { return }                            // conta il primo dito
        dito = ObjectIdentifier(t)
        partenza = t.location(in: nil)
        punto = partenza
        perso()                                                                             // se quello di prima è rimasto a metà, si riparte da capo
        segue(partenza, punto)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let t = touches.first(where: { ObjectIdentifier($0) == dito }) else { return }
        punto = t.location(in: nil)
        segue(partenza, punto)
        if state == .began || state == .changed { state = .changed; return }
        let x = abs(punto.x - partenza.x), y = abs(punto.y - partenza.y)
        if x > 7, x > y { state = .began } else if y > 7 { state = .failed }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let t = touches.first(where: { ObjectIdentifier($0) == dito }) else { return }
        punto = t.location(in: nil)
        let mosso: Bool = state == .began || state == .changed
        guard mosso || hypot(punto.x - partenza.x, punto.y - partenza.y) < 10 else { state = .failed; return }
        dito = nil
        state = .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        guard touches.contains(where: { ObjectIdentifier($0) == dito }) else { return }
        state = state == .possible ? .failed : .cancelled
    }

    override func reset() {
        super.reset()
        if dito != nil { dito = nil; perso() }
    }

    /// Dov'è il dito, anche appena alzato (iOS lo chiede per dire il punto del tocco).
    override func location(in v: UIView?) -> CGPoint { v?.convert(punto, from: nil) ?? punto }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith altro: UIGestureRecognizer) -> Bool { true }
}

@available(iOS 18.0, *)
struct ToccaOlo: UIGestureRecognizerRepresentable {
    let segue: (CGPoint, CGPoint) -> Void
    let perso: () -> Void
    /// Alzato: dove si era appoggiato, dov'è (finestra) e dov'è dentro l'ologramma.
    let alzato: (CGPoint, CGPoint, CGPoint) -> Void

    func makeUIGestureRecognizer(context: Context) -> DitoOlo {
        let g = DitoOlo()
        g.segue = segue
        g.perso = perso
        return g
    }
    func updateUIGestureRecognizer(_ g: DitoOlo, context: Context) {
        g.segue = segue
        g.perso = perso
    }
    func handleUIGestureRecognizerAction(_ g: DitoOlo, context: Context) {
        if g.state == .ended { alzato(g.partenza, g.punto, context.converter.localLocation) }
    }
}

// MARK: - Le fasce delle tab

/// 15.0 (1) · MARK XV (il signore, 10 dic 11:30: sì alla correzione delle fasce). Le due fasce invisibili che richiamano le tab (la 3V
/// sul bordo destro, PAGINE sul bordo sinistro) restano dove sono e larghe 30 punti, sopra le sezioni come ha scelto il signore; ma
/// ora, come il bordo di iOS, prendono solo lo swipe. Un tocco, lo scorrere in su e in giù e i tasti della sezione sotto passano come
/// se la fascia non ci fosse. Nella 44 la fascia era una vista sopra la sezione e si prendeva anche i tocchi: l'ultimo centimetro a
/// destra di una riga in alto, le iniziali dei contatti in basso a sinistra.
/// Il riconoscitore sta sulla finestra, come quello di «su dal basso» (GestoBassoSezioni), e sente solo i tocchi che partono nella
/// fascia. Sul Mac e con il trackpad dell'iPad, due dita sulla fascia fanno come prima.
final class GestoFascia: NSObject, UIGestureRecognizerDelegate {
    /// La 3V (bordo destro, swipe verso sinistra) e PAGINE (bordo sinistro, swipe verso destra).
    static let filo = GestoFascia(verso: -1)
    static let pagine = GestoFascia(verso: 1)

    /// Dove sta la fascia (coordinate della finestra); vuota = non c'è.
    var rett: CGRect = .zero
    /// 15.0 (3) (il signore, 11 dic 02:28: «se puoi ingrandire un po' la zona… anche giù… senza che dai noia agli altri touch»): la 3V,
    /// sotto la fascia, una striscia più stretta lungo il bordo (dove parte il pollice dalla cornice del telefono), solo da JARVIS:
    /// con una sezione davanti lì il bordo destro gira le sezioni. Si calcola al tocco (l'anello può misurarsi dopo la fascia).
    private var sotto: CGRect { verso < 0 ? GestoFascia.sotto(rett) : .zero }

    /// La striscia: 20 punti lungo il bordo (15.0 (4), prima 14), fino in fondo all'anello delle icone, o fin sopra la prima icona che la toccherebbe
    /// (anche con la ruota girata). Esempio, iPhone 15 Pro: l'anello arriva a 375,5 punti, la striscia comincia a 379: scende per
    /// circa 250 punti in più. La prende solo lo swipe verso sinistra; i tocchi passano.
    private static let stretta: CGFloat = 20                           // 15.0 (4) (il signore, 10:31: «ampliare di qualche punto»): era 14
    private static func sotto(_ fascia: CGRect) -> CGRect {
        guard fascia.height > 0, let a = Pagine.condivisa.anello, a.lato > 0, a.rett.height > 0 else { return .zero }
        let schermo = FasciaAlta.finestra?.bounds.width ?? 390
        let s = a.rett.height / a.lato, mezzo = 19 * s, raggio = s * a.raggio
        let bordo = schermo - stretta - 2                                  // le icone non devono arrivare qui
        var giu = a.rett.midY + raggio                                     // al massimo fino in fondo all'anello
        if raggio > 0, a.rett.midX + raggio + mezzo > bordo {
            let c = max(-1, min(1, (bordo - mezzo - a.rett.midX) / raggio))
            giu = a.rett.midY - raggio * sqrt(max(0, 1 - c * c)) - mezzo - 4
        }
        guard giu > fascia.maxY + 8 else { return .zero }
        return CGRect(x: schermo - stretta, y: fascia.maxY, width: stretta, height: giu - fascia.maxY)
    }
    /// La fascia c'è ma è spenta (FILO da parte: menu SISTEMI o tendina PROTOCOLLI aperti).
    var spenta = false
    /// PAGINE: apre la tab bassa sulla pagina giusta (la mette la fascia, che sa quante pagine ci sono e qual è l'ultima).
    var apri: (() -> Void)?

    /// -1 verso sinistra, 1 verso destra.
    let verso: CGFloat
    private weak var finestra: UIWindow?
    private var dito: UIPanGestureRecognizer?
    private var trackpad: UIPanGestureRecognizer?
    /// Lo swipe di adesso ha già richiamato la sua tab (una volta sola per gesto; 15.0 (4): anche PAGINE).
    private var fatto = false
    /// Dove si è appoggiato il dito di questo swipe (finestra).
    private var partenza = CGPoint.zero

    init(verso: CGFloat) {
        self.verso = verso
    }

    /// Sta aspettando la finestra (all'avvio può non esserci ancora): riprova fra mezzo secondo.
    private var aspetta = false

    func installa() {
        guard dito == nil else { return }
        guard let w = FasciaAlta.finestra else {
            guard !aspetta else { return }
            aspetta = true
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(500))
                self?.aspetta = false
                self?.installa()
            }
            return
        }
        let r = UIPanGestureRecognizer(target: self, action: #selector(scorre(_:)))
        r.maximumNumberOfTouches = 1
        r.delegate = self
        w.addGestureRecognizer(r)
        dito = r
        if verso < 0 {                                                // il trackpad solo per la 3V, com'era
            let t = UIPanGestureRecognizer(target: self, action: #selector(scorreTrackpad(_:)))
            t.allowedScrollTypesMask = .continuous
            t.allowedTouchTypes = []
            t.delegate = self
            w.addGestureRecognizer(t)
            trackpad = t
        }
        finestra = w
    }

    private var accesa: Bool {
        guard let w = finestra, w.rootViewController?.presentedViewController == nil else { return false }
        // 26 dic: con una sezione davanti PAGINE è spenta (scelta dell'11 dic 02:28, «giro solo tra le sezioni»). La sua vista però se ne va solo a fine
        // animazione, fino a 0,6 s dopo: chi sfogliava le sezioni in fretta dal bordo sinistro si ritrovava la tab invece della sezione prima
        if verso > 0, Regia.condivisa.pila?.davanti != nil { return false }
        return !spenta && rett.width > 0 && rett.height > 0 && !PalcoIcone.sottoUnFoglio
    }

    @objc private func scorre(_ r: UIPanGestureRecognizer) {
        let t = r.spostamento(da: partenza, in: finestra), v = r.velocity(in: finestra)
        if RegistaTocco.acceso { RegistaTocco.condiviso.segna("G", "fascia \(Int(verso)) stato \(r.state.rawValue) t \(t) v \(v) fatto \(fatto)") }
        switch r.state {
        case .began, .changed:
            if PalcoIcone.attuale?.alLavoroColDito == true { fatto = true; return }     // MARK XVI: è arrivato il secondo dito, è un pizzico
            if verso < 0 { seguiFilo(t) } else { seguiPagine(t) }
        case .ended:
            if verso < 0 { fineFilo(t, v) } else { finePagine(t, v) }
        case .cancelled, .failed:
            fatto = false
        default:
            break
        }
    }

    /// La 3V: parte appena il dito va a sinistra di 22 punti, anche un po' in diagonale (come la fascia di prima).
    private func seguiFilo(_ t: CGPoint) {
        guard !fatto, t.x < -22, -t.x > abs(t.y) * 0.7 else { return }    // 26 dic: la stessa pendenza con cui il gesto parte (prima 45°: fra 45° e 55° lo prendeva senza aprire)
        fatto = true
        // la vibrazione la dà il suono della tab (Suoni.filo → Aptica.tabArriva), nello stesso istante
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: TempiTab.nascita)) { _ = Filo.condiviso.richiama() }
    }

    /// La 3V: un colpo svelto più corto vale lo stesso (dove arriverebbe il dito lanciato: oltre 70 punti).
    private func fineFilo(_ t: CGPoint, _ v: CGPoint) {
        defer { fatto = false }
        guard !fatto, t.x + v.x * 0.2 < -70, -t.x > abs(t.y) * 0.7 else { return }
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: TempiTab.nascita)) { _ = Filo.condiviso.richiama() }
    }

    /// PAGINE (15.0 (4), il signore, 11 dic 10:23–10:31: «la bassa si aggancia ancora malissimo… l'aggancio sia immediato
    /// nell'uscita»): parte appena il dito va a destra di 22 punti, come la 3V. Prima si apriva solo col dito alzato.
    private func seguiPagine(_ t: CGPoint) {
        guard !fatto, t.x > 22, t.x > abs(t.y) * 0.7 else { return }      // 15.0 (5): anche un po' storto (il pollice)
        fatto = true
        apri?()
    }

    /// MARK XVI: il dito partito in `da` (finestra) sta andando verso una tab da una delle due fasce: è uno swipe, la ruota non lo prende.
    static func versoUnaTab(da: CGPoint, _ dx: CGFloat, _ dy: CGFloat) -> Bool {
        [filo, pagine].contains { $0.accesa && $0.dentro(da) && dx * $0.verso > 0 && abs(dx) > abs(dy) * 0.7 }
    }

    /// PAGINE: col dito alzato, se non è già uscita mentre si muoveva: verso destra, deciso (50 punti, o 24 svelti).
    private func finePagine(_ t: CGPoint, _ v: CGPoint) {
        defer { fatto = false }
        guard !fatto else { return }
        let dx = t.x, dy = abs(t.y)
        let deciso = abs(dx) > dy * 1.8 && (abs(dx) > 50 || (abs(dx) > 24 && abs(v.x) > 400))
        if dx > 0, deciso { apri?() }
    }

    /// Due dita sul trackpad (Mac, iPad con la tastiera), verso sinistra: la 3V, come prima.
    @objc private func scorreTrackpad(_ r: UIPanGestureRecognizer) {
        guard r.state == .ended else { return }
        let t = r.translation(in: finestra)
        guard abs(t.x) > abs(t.y) * 1.5, t.x < -40 else { return }
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: TempiTab.nascita)) { _ = Filo.condiviso.richiama() }
    }

    /// Solo i tocchi che partono nella fascia, con la fascia accesa e nessuna schermata di iOS sopra.
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive tocco: UITouch) -> Bool {
        if RegistaTocco.acceso, g === dito { RegistaTocco.condiviso.segna("G", "fascia \(Int(verso)) riceve? accesa \(accesa) spenta \(spenta) rett \(rett) dito \(tocco.location(in: finestra)) dentro \(dentro(tocco.location(in: finestra))) foglio \(PalcoIcone.sottoUnFoglio) stato \(g.state.rawValue)") }
        guard g === dito, accesa, let w = finestra else { return false }
        let p = tocco.location(in: w)
        guard dentro(p), PalcoIcone.attuale?.sulCerchioAperto(p) != true else { return false }   // MARK XVI: BIOMETRICS aperto arriva al bordo: lì il dito gira la sua ruota
        if ManoRullo.prende(p) { return false }                       // 2 gen 2027: il rullo arriva al bordo destro: il dito lo gira, la 3V non esce
        if g.numberOfTouches == 0 { partenza = p }
        return true
    }

    /// Nella fascia, o nella striscia sotto (solo con JARVIS davanti, nessuna sezione).
    private func dentro(_ q: CGPoint) -> Bool {
        rett.contains(q) || (sotto.contains(q) && Regia.condivisa.pila?.davanti == nil)
    }

    /// Il dito: solo verso la tab (più di lato che in su o in giù). Il trackpad: solo con il puntatore sulla fascia.
    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard let p = g as? UIPanGestureRecognizer, let w = finestra else { return false }
        if p === trackpad { return accesa && dentro(p.location(in: w)) }
        // MARK XVI: le dita stanno già facendo qualcosa sul palco (un pizzico, una ruota che gira, anche dentro un cerchio al bordo): è loro
        if PalcoIcone.attuale?.alLavoroColDito == true { return false }
        let t = p.direzione(da: partenza, in: w)
        if RegistaTocco.acceso { RegistaTocco.condiviso.segna("G", "fascia \(Int(verso)) comincia? t \(t) translation \(p.translation(in: w)) v \(p.velocity(in: w)) lavoro \(PalcoIcone.attuale?.alLavoroColDito ?? false)") }
        // 15.0 (5) (il signore, 12:10: «non l'aggancio mai al primo colpo»): il pollice fa l'arco, lo swipe parte un po' storto:
        // basta che vada più di lato che in su o giù per 0,7 (circa 55°; prima 45°)
        return t.x * verso > 0 && abs(t.x) > abs(t.y) * 0.7
    }

    /// Nella fascia lo scorrimento e i gesti della sezione aspettano: se lo swipe va verso la tab è della tab, altrimenti partono
    /// subito. I tocchi no: un tasto nella fascia si preme come sempre.
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy altro: UIGestureRecognizer) -> Bool {
        g === dito && !(altro is UITapGestureRecognizer) && !(altro is UILongPressGestureRecognizer)
    }

    /// Il trackpad lavora insieme agli altri gesti (com'era).
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith altro: UIGestureRecognizer) -> Bool {
        g === trackpad
    }
}

// MARK: - La misura dei fotogrammi

/// 15.0 (1) · MARK XV (il signore, 10 dic 11:30: sì al pezzo 1 della fluidità): prima di toccare la grafica si misura. A ogni
/// movimento delle pagine (su dal basso, PILA, bordi, aggancio nel reattore) un orologio a 120 Hz conta i fotogrammi che arrivano
/// e quelli persi, e il buco più lungo; finito il movimento, una riga nel database (tabella jarvis_fotogrammi, funzione
/// jarvis-fotogrammi). Misura il lavoro dell'app (quello che fa aspettare lo schermo); niente crediti API.
/// Esempio: una PILA di 1,2 s a 120 Hz sono 144 fotogrammi; se ne arrivano 130, 14 sono persi.
final class Fotogrammi: NSObject {
    static let condiviso = Fotogrammi()

    private var orologio: CADisplayLink?
    private var nome: String?
    private var sezioni = 0
    private var inizio: CFTimeInterval = 0
    private var ultimo: CFTimeInterval = 0
    private var visti = 0
    private var persi = 0
    private var buco: CFTimeInterval = 0
    private var passo: CFTimeInterval = 1.0 / 120
    private var righe: [[String: Any]] = []
    private var invio: Task<Void, Never>?

    private override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(uscita), name: UIApplication.willResignActiveNotification, object: nil)
    }

    /// 23 dic (MARK XVI): il signore esce dall'app a metà di un movimento (la ruota resta viva 3 secondi): quella misura si butta. Al ritorno tutta la
    /// pausa contava come fotogrammi persi. Quelle già finite partono lo stesso.
    @objc private func uscita() {
        orologio?.invalidate()
        orologio = nil
        nome = nil
        if !righe.isEmpty { programma() }
    }

    /// Il movimento delle pagine è cambiato (nil = fermo).
    func movimento(_ m: String?, sezioni n: Int) {
        guard m != nome else { return }
        chiudi()
        guard let m else { return }
        nome = m
        sezioni = n
        inizio = 0
        ultimo = 0
        visti = 0
        persi = 0
        buco = 0
        let l = CADisplayLink(target: self, selector: #selector(scatta(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        orologio = l
    }

    @objc private func scatta(_ l: CADisplayLink) {
        let atteso = max(1.0 / 125, l.targetTimestamp - l.timestamp)   // quanto dura un fotogramma adesso (120 Hz: 8,3 ms)
        if ultimo > 0 {
            let dt = l.timestamp - ultimo
            let mancati = Int((dt / atteso).rounded()) - 1
            if mancati > 0 { persi += mancati }
            buco = max(buco, dt)
        } else {
            inizio = l.timestamp
        }
        ultimo = l.timestamp
        passo = atteso
        visti += 1
    }

    private func chiudi() {
        orologio?.invalidate()
        orologio = nil
        guard let m = nome else { return }
        nome = nil
        guard visti > 2 else { return }
        righe.append(["movimento": m,
                      "durata_ms": Int(((ultimo - inizio) * 1000).rounded()),
                      "fotogrammi": visti,
                      "persi": persi,
                      "buco_max_ms": Int((buco * 1000).rounded()),
                      "hz": Int((1 / passo).rounded()),
                      "sezioni": sezioni])
        if righe.count > 200 { righe.removeFirst(righe.count - 200) }
        programma()
    }

    /// 15.0 (4) (il signore, 11 dic 10:23: «le tab non sono fluide»): una tab che esce o rientra («alta», «alta-via», «bassa»,
    /// «bassa-via») si misura per `durata` secondi, quanto la sua animazione con un margine. Un movimento delle pagine in corso ha
    /// la precedenza (la tab non lo interrompe). Esempio: la tab bassa che esce in 0,2 s a 120 Hz sono circa 42 fotogrammi in 0,35 s.
    func tab(_ m: String, per durata: Double = 0.35) {
        if let n = nome, !n.hasPrefix("alta"), !n.hasPrefix("bassa") { return }
        movimento(m, sezioni: 0)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(durata))
            guard let self, self.nome == m else { return }
            self.movimento(nil, sezioni: 0)
        }
    }

    /// MARK XVI: i movimenti della schermata nuova («palco-icone», «palco-cerchi», «palco-cerchio», «palco-ruota», «palco-rullo»); nil: fermi.
    /// Una pagina o una tab già in misura ha la precedenza.
    func palco(_ m: String?) {
        if let n = nome, !n.hasPrefix("palco") { return }
        movimento(m, sezioni: 0)
    }

    /// 2 gen 2027: la prima riga e il suo pacco si provano all'accensione, da dietro. Il primo pezzo dell'avvio si chiude mentre la chat si carica: la misura non deve
    /// fermare quello che misura.
    nonisolated static func scalda() {
        Task.detached(priority: .utility) {
            let prova: [[String: Any]] = [["movimento": "", "durata_ms": 0]]
            _ = try? JSONSerialization.data(withJSONObject: ["righe": prova])
        }
    }

    /// 2 gen 2027 (il signore: «un avvio fluidissimo che non perde frame»): i pezzi dell'avvio («avvio-corona», «avvio-chat», «avvio-ologrammi»); nil: finito. Un
    /// movimento delle pagine ha la precedenza.
    func avvio(_ m: String?) {
        if let n = nome, !n.hasPrefix("avvio"), !n.hasPrefix("palco") { return }
        movimento(m, sezioni: 0)
    }

    /// 15.0 (4) (il signore, 11 dic 10:23: il Wiretap era ripartito da solo dopo SCARTA): un fatto senza fotogrammi, una riga col solo
    /// nome nella stessa spedizione. Oggi: da dove parte ogni REC del Wiretap («rec-tasto», «rec-scheda», «rec-nuova», «rec-voce»).
    func segna(_ evento: String) {
        righe.append(["movimento": evento, "durata_ms": 0, "fotogrammi": 0, "persi": 0, "buco_max_ms": 0, "hz": 0, "sezioni": 0])
        if righe.count > 200 { righe.removeFirst(righe.count - 200) }
        programma()
    }

    /// 15.0 (24) (il signore, 15 dic 21:40: pezzo 1 della fluidità degli X-RAY): una riga già misurata altrove, nella stessa
    /// spedizione. Gli X-RAY contano da sé, a 60 Hz (la loro vista 3D e la fotocamera di ARKit, non lo schermo a 120).
    /// 15.0 (33): `sezioni` porta un numero in più (la lettura della profondità, il calore del telefono).
    func riga(_ movimento: String, durata: Double, fotogrammi: Int, persi: Int, buco: Double, hz: Int, sezioni: Int = 0) {
        righe.append(["movimento": movimento, "durata_ms": Int((durata * 1000).rounded()), "fotogrammi": fotogrammi, "persi": persi,
                      "buco_max_ms": Int((buco * 1000).rounded()), "hz": hz, "sezioni": sezioni])
        if righe.count > 200 { righe.removeFirst(righe.count - 200) }
        programma()
    }

    /// Le righe partono insieme, 4 secondi dopo l'ultimo movimento (mai durante un gesto).
    private func programma() {
        invio?.cancel()
        invio = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, let self, self.nome == nil, !self.righe.isEmpty else { return }
            let pacco = self.righe
            self.righe = []
            let arrivate = await Fotogrammi.manda(pacco)
            if !arrivate { self.righe = pacco + self.righe }               // non arrivate: ripartono la prossima volta
        }
    }

    private static func manda(_ righe: [[String: Any]]) async -> Bool {
        let base = Impostazioni.indirizzo.replacingOccurrences(of: "/functions/v1/jarvis", with: "/functions/v1/jarvis-fotogrammi")
        guard let url = URL(string: base) else { return false }
        let info = Bundle.main.infoDictionary
        let build = "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
        let dispositivo = ProcessInfo.processInfo.isiOSAppOnMac ? "mac" : "iphone"
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(Portachiavi.leggi(), forHTTPHeaderField: "x-jarvis-token")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["build": build, "dispositivo": dispositivo, "righe": righe])
        guard let r = try? await URLSession.shared.data(for: req) else { return false }
        return (r.1 as? HTTPURLResponse)?.statusCode == 200
    }
}
