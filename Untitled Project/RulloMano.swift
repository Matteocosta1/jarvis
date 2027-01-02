#if os(iOS)
import Combine
import Foundation
import QuartzCore
import SwiftUI
import UIKit

// MARK: - MARK XVI · IL RULLO È UN MENU (2 gen 2027)
// Il signore: «rullo così non ha senso, deve poter essere cliccabile e mandare alla sezione scelta… anche rullo deve essere un menu a tutti gli effetti, quindi
// devo poterlo sia agganciare per farlo roteare che poter cliccarci sopra». Aperto il rullo:
//  · il dito che scorre sul vetro lo gira: la superficie resta sotto il dito, le icone in alto si ingrandiscono insieme a lui, un click per nome; lasciato,
//    prosegue col suo slancio e si ferma su un nome; oltre i due capi tira come un elastico;
//  · il tocco su un nome lo porta davanti e apre la sua sezione.
// Numeri identici al mockup (rulloPresa).

/// I nomi sul bordo del rullo: mezza larghezza di ognuno e dove sta il suo centro (punti).
nonisolated struct FilaRullo {
    static let raggio: Double = 86
    let m: [Double], pos: [Double]

    init(_ nomi: [String]) {
        var mezze: [Double] = [], centri: [Double] = []
        for nome in nomi {
            let mezza: Double = (Double(nome.count) * 8 - 2.2) / 2 + 13
            if let prima = centri.last, let larga = mezze.last { centri.append(prima + larga + mezza) } else { centri.append(0) }
            mezze.append(mezza)
        }
        m = mezze
        pos = centri
    }

    /// Dove si è sul bordo, arrivati al nome `u` (con la virgola fra due); oltre i due capi si prosegue dritti, per il filo elastico.
    func qui(_ u: Double) -> Double {
        guard pos.count > 1 else { return 0 }
        let i = max(0, min(pos.count - 2, Int(u.rounded(.down))))
        return pos[i] + (pos[i + 1] - pos[i]) * (u - Double(i))
    }
    /// Il contrario: a che nome si è, in quel punto del bordo.
    func u(_ q: Double) -> Double {
        guard pos.count > 1 else { return 0 }
        var i = 0
        while i < pos.count - 2, q >= pos[i + 1] { i += 1 }
        return Double(i) + (q - pos[i]) / (pos[i + 1] - pos[i])
    }
    func vicino(_ q: Double) -> Int {
        var k = 0
        for i in pos.indices where abs(pos[i] - q) < abs(pos[k] - q) { k = i }
        return k
    }
    /// Il nome che sta in quel punto del bordo.
    func nome(_ q: Double) -> Int? { pos.indices.first { abs(q - pos[$0]) <= m[$0] } }
    /// Oltre il primo e l'ultimo nome la fascia tira: al massimo 34 punti, sempre più dura.
    func elastico(_ q: Double) -> Double {
        guard let a = pos.first, let b = pos.last else { return q }
        if q < a { return a - 34 * (1 - exp((q - a) / 90)) }
        if q > b { return b + 34 * (1 - exp((b - q) / 90)) }
        return q
    }
    /// Dove sta, sul bordo del cilindro, il punto sotto il dito (`d` punti dal centro). Da sette decimi del raggio in là si prosegue dritti: ai lati l'arco
    /// correrebbe troppo.
    static func arco(_ d: Double) -> Double {
        let l = raggio * 0.7, s = max(-l, min(l, d))
        return raggio * asin(s / raggio) + (d - s) * 1.4
    }
}

/// Il movimento del rullo: un orologio a 120 Hz che lavora solo mentre il rullo gira, si apre o si chiude; fermo il dito, si ferma anche lui.
final class MotoreRullo: NSObject, ObservableObject {
    @Published private(set) var battito = 0
    private(set) var al: Double = 0
    private(set) var u: Double?
    /// Il nome sotto il dito, e quanto è acceso.
    private(set) var premuto: Int?
    private(set) var accende: Double = 0
    let fila: FilaRullo
    /// Le icone in alto: si ingrandiscono dove è arrivato il rullo.
    weak var dock: LenteDock?
    /// Il nome scelto col tocco (il suo posto nella fila).
    var apri: (Int) -> Void = { _ in }

    private var meta: Double = 0
    private var attivo = false
    private var orologio: CADisplayLink?
    private var prima: Double = 0

    /// Il dito sul rullo: dove si è appoggiato, da che punto del bordo è partito, dov'è adesso.
    private struct Mano {
        var x0: Double, y0: Double, arco0: Double, q0: Double, q: Double
        var va = false                                                   // sta girando (da 6 punti in su)
        var fermato: Bool                                                // l'ha preso al volo, o il dito è scivolato in su o in giù: lasciandolo non si apre niente
        var storia: [(ora: Double, q: Double)]
    }
    /// Lasciato: la molla che lo porta a fermarsi su un nome, senza rimbalzi.
    private struct Lancio { var q: Double, v: Double, k: Int, apre: Bool }
    private var mano: Mano?
    private var lancio: Lancio?

    init(_ nomi: [String]) { fila = FilaRullo(nomi) }

    /// Il rullo è aperto: si può prendere.
    var aperto: Bool { attivo }
    /// Un dito (o il suo slancio) lo sta muovendo.
    var inMano: Bool { mano != nil || lancio != nil }

    /// Il dito (o il puntatore) è sulle icone, in `x`, con le icone in `centri`; nil: il rullo si richiude dov'è.
    func segui(_ x: CGFloat?, centri: [CGFloat]) {
        attivo = x != nil && centri.count > 1
        mano = nil                                                       // le icone comandano: il dito che era sul rullo non conta più
        if attivo || lancio?.apre != true { lancio = nil }               // il nome scelto finisce di arrivare davanti mentre il rullo si spegne
        if attivo, let x, let primo = centri.first, let ultimo = centri.last {
            var v = 0.0
            if x >= ultimo { v = Double(centri.count - 1) } else if x > primo {
                for i in 0..<(centri.count - 1) where x >= centri[i] && x < centri[i + 1] {
                    v = Double(i) + Double((x - centri[i]) / (centri[i + 1] - centri[i]))
                }
            }
            // il nome resta fermo sull'icona e scatta fra due
            let r = v.rounded(), f = v - r
            meta = r + (f < 0 ? -1 : 1) * pow(abs(f) * 2, 2.6) / 2
        }
        guard attivo || al > 0 else { return }
        avvia()
    }

    private func avvia() {
        guard orologio == nil else { return }
        Fotogrammi.condiviso.palco("palco-rullo")                        // dall'apertura alla chiusura, un movimento solo
        let l = CADisplayLink(target: self, selector: #selector(scandisci(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        orologio = l
        prima = 0
    }

    func ferma() {
        orologio?.invalidate()
        orologio = nil
        al = 0
        u = nil
        mano = nil
        lancio = nil
        premuto = nil
        accende = 0
        Fotogrammi.condiviso.palco(nil)
    }

    // MARK: il dito

    /// Il dito si appoggia a `x` punti dal centro del rullo; `ora`: l'istante del tocco.
    func giu(_ x: Double, _ y: Double, ora: Double) {
        guard attivo, mano == nil else { return }
        let q = lancio?.q ?? fila.qui(u ?? meta), preso = abs(lancio?.v ?? 0) > 30
        lancio = nil
        dock?.prendi()
        mano = Mano(x0: x, y0: y, arco0: FilaRullo.arco(x), q0: q, q: q, fermato: preso, storia: [(ora: ora, q: q)])
        premuto = preso ? nil : fila.nome(q + FilaRullo.arco(x))
        avvia()
    }

    func muove(_ x: Double, _ y: Double, ora: Double) {
        guard var m = mano else { return }
        if !m.va {
            if abs(x - m.x0) < 6 {
                if abs(y - m.y0) > 14 { m.fermato = true; premuto = nil; mano = m }
                return
            }
            m.va = true
            premuto = nil
            m.arco0 = FilaRullo.arco(x)                                  // comincia da qui: nessun saltino
        }
        m.q = fila.elastico(m.q0 - (FilaRullo.arco(x) - m.arco0))
        m.storia.append((ora: ora, q: m.q))
        while m.storia.count > 2, ora - m.storia[0].ora > 0.09 { m.storia.removeFirst() }
        mano = m
    }

    /// Il dito si alza (o iOS se lo prende: `perso`, e allora non si apre niente).
    func su(ora: Double, perso: Bool = false) {
        guard let m = mano else { return }
        mano = nil
        guard m.va else {
            guard !perso, !m.fermato, let k = premuto else {
                premuto = nil
                lancio = Lancio(q: m.q, v: 0, k: fila.vicino(m.q), apre: false)
                return
            }
            lancio = Lancio(q: m.q, v: 0, k: k, apre: true)
            // il nome arriva davanti e la sezione si apre: subito se c'era già, se no dopo i 90 millesimi che gli servono
            guard abs(m.q - fila.pos[k]) > 12 else { apri(k); return }
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(90))
                self?.apri(k)
            }
            return
        }
        // la velocità degli ultimi 90 millesimi, con l'ora del dito
        let passato = m.storia.first.map { ora - $0.ora } ?? 0, da = m.storia.first?.q ?? m.q
        let v = perso || passato < 0.008 ? 0 : max(-2600, min(2600, (m.q - da) / max(passato, 0.016)))
        lancio = Lancio(q: m.q, v: v, k: fila.vicino(m.q + v * 0.17), apre: false)
    }

    // MARK: il tempo

    private func corri(_ dt: Double) -> Double {
        guard var l = lancio, l.k < fila.pos.count else { lancio = nil; return u ?? meta }
        let w: Double = l.apre ? 30 : 15, a = fila.pos[l.k], passi = max(1, Int((dt / 0.004).rounded(.up))), h = dt / Double(passi)
        for _ in 0..<passi {
            l.v += (-w * w * (l.q - a) - 2 * w * l.v) * h
            l.q += l.v * h
        }
        guard abs(l.q - a) < 0.25, abs(l.v) < 4 else { lancio = l; return fila.u(l.q) }
        lancio = nil
        meta = Double(l.k)
        if attivo {                                                      // posato: le icone restano grandi 2,5 s, come dopo il dito su di loro
            if !l.apre { seguiIcone(meta) }
            dock?.trattieni()
        }
        return meta
    }

    /// Le icone in alto seguono il rullo (e danno il click a ogni nome che passa).
    private func seguiIcone(_ q: Double) {
        guard let dock else { return }
        let c = dock.fila
        guard c.count > 1 else { return }
        let v = max(0, min(Double(c.count - 1), q)), i = min(c.count - 2, Int(v.rounded(.down)))
        dock.girato(c[i] + (c[i + 1] - c[i]) * CGFloat(v - Double(i)))
    }

    @objc private func scandisci(_ l: CADisplayLink) {
        let ora = l.targetTimestamp, dt = prima == 0 ? 1.0 / 120 : min(0.05, max(0.001, ora - prima))
        prima = ora
        let fine: Double = attivo ? 1 : 0, alPrima = al, uPrima = u, lucePrima = accende
        al += (fine - al) * (1 - exp(-dt / (attivo ? 0.045 : 0.07)))
        if abs(fine - al) < 0.002 { al = fine }
        var qui = u ?? meta
        if let m = mano {
            qui = fila.u(m.q)
            if m.va { seguiIcone(qui) }
        } else if let giro = lancio {
            qui = corri(dt)
            if lancio != nil, !giro.apre { seguiIcone(qui) }
        } else {
            qui += (meta - qui) * (1 - exp(-dt / 0.032))
            if abs(meta - qui) < 0.0008 { qui = meta }
        }
        let tocca = mano.map { !$0.va && !$0.fermato } ?? (lancio?.apre == true)
        accende += ((tocca && premuto != nil ? 1 : 0) - accende) * (1 - exp(-dt / 0.04))
        if !tocca, accende < 0.02 { accende = 0; premuto = nil }
        if !attivo && al < 0.01 {
            ferma()
        } else {
            u = qui
            if mano == nil, lancio == nil, al == fine, qui == meta, accende == 0 { orologio?.invalidate(); orologio = nil }
        }
        if al != alPrima || u != uPrima || accende != lucePrima { battito &+= 1 }
    }
}

/// La mano sul rullo: la zona del vetro. Chiuso il rullo non c'è (il dito va a quello che sta sotto).
final class ManoRullo: UIView {
    /// Quella della schermata: le dita della finestra (il palco, i bordi) le chiedono se il punto è suo.
    private(set) static weak var attuale: ManoRullo?
    /// Da dove comincia e quanto è alta la zona, nel disegno del rullo: il vetro e pochi punti in più. Sopra ci sono le icone ingrandite, sotto PERCEPTION.
    static let zona = CGRect(x: -(FilaRullo.raggio + 4), y: 9, width: 2 * (FilaRullo.raggio + 4), height: 38)

    private let motore: MotoreRullo
    private var dito: UITouch?

    init(_ motore: MotoreRullo) {
        self.motore = motore
        super.init(frame: .zero)
        isMultipleTouchEnabled = false
        isAccessibilityElement = false
        backgroundColor = .clear
        ManoRullo.attuale = self
        if ProcessInfo.processInfo.isiOSAppOnMac || RegistaTocco.fintoMac { addGestureRecognizer(UIHoverGestureRecognizer(target: self, action: #selector(passa(_:)))) }
    }
    required init?(coder: NSCoder) { return nil }

    /// Il punto (finestra) è sul rullo aperto: il dito è suo, non delle icone lì sotto né dei bordi.
    static func prende(_ p: CGPoint) -> Bool {
        guard let m = attuale, m.motore.aperto else { return false }
        return m.bounds.contains(m.convert(p, from: nil))
    }

    override func point(inside p: CGPoint, with event: UIEvent?) -> Bool { motore.aperto && bounds.contains(p) }

    private func dove(_ t: UITouch) -> (x: Double, y: Double) {
        let p = t.location(in: self)
        return (x: Double(p.x - bounds.midX), y: Double(p.y))
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard dito == nil, let t = touches.first else { return }
        dito = t
        let p = dove(t)
        motore.giu(p.x, p.y, ora: t.timestamp)
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = dito, touches.contains(t) else { return }
        let p = dove(t)
        motore.muove(p.x, p.y, ora: t.timestamp)
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = dito, touches.contains(t) else { return }
        dito = nil
        motore.su(ora: t.timestamp)
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = dito, touches.contains(t) else { return }
        dito = nil
        motore.su(ora: t.timestamp, perso: true)
    }

    /// Sul Mac: il puntatore passa dalle icone al rullo e tutto resta aperto finché c'è sopra.
    @objc private func passa(_ g: UIHoverGestureRecognizer) {
        switch g.state {
        case .began, .changed: if motore.aperto { motore.dock?.prendi() }
        case .ended, .cancelled, .failed: if motore.aperto, !motore.inMano { motore.dock?.esce() }
        default: break
        }
    }
}

struct PresaRullo: UIViewRepresentable {
    let motore: MotoreRullo
    func makeUIView(context: Context) -> ManoRullo { ManoRullo(motore) }
    func updateUIView(_ v: ManoRullo, context: Context) {}
}
#endif
