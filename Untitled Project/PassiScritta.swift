import Foundation

/// I passi della scritta dell'avvio (NOMI, scelta dal signore il 27 dic sul mockup «JARVIS Avvio»), uguali su iPhone, orologio e mockup
/// (`SCRITTA`): quanto è accesa ogni lettera (`a`) e quanta luce ha (`luce`), dal tempo passato in secondi. Niente lettere a caso.
nonisolated enum PassiScritta {
    /// Quanto dura ogni passaggio sull'iPhone: dopo, la scritta è ferma e non si ridisegna più.
    static let durataLinea: Double = 1.3, durataMarca: Double = 1.1
    /// Le cuffie accanto alla MARK arrivano quando la scritta di prima è sparita e la MARK è leggibile.
    static let cuffie: Double = 0.65

    static func lim(_ u: Double) -> Double { min(1, max(0, u)) }
    static func sale(_ u: Double) -> Double { 1 - pow(1 - lim(u), 3) }

    /// Il nome della sezione, `t` secondi dopo il suo click: si accende in 45 ms salendo (`giu`, da 3 punti a 0), il lampo si spegne in 0,2 s.
    static func nome(_ t: Double) -> (a: Double, luce: Double, giu: Double) {
        let u: Double = sale(t / 0.045)
        let luce: Double = 0.8 * (1 - lim((t - 0.03) / 0.2))
        return (a: 0.35 + 0.65 * u, luce: luce, giu: 3 * (1 - u))
    }

    /// AVVIO e l'ultimo nome se ne vanno insieme.
    static func avvioVia(_ t: Double) -> Double { 1 - lim(t / 0.14) }

    /// SISTEMI IN LINEA si scrive da sinistra (`x`: il posto della lettera). Al polso il `passo` lo dà la voce.
    static func linea(_ x: Int, _ t: Double, attesa: Double = 0.1, passo: Double = 0.024) -> (a: Double, luce: Double) {
        let s: Double = t - attesa - Double(x) * passo
        guard s > 0 else { return (a: 0, luce: 0) }
        return (a: sale(s / 0.08), luce: 1 - lim((s - 0.04) / 0.34))
    }

    /// SISTEMI IN LINEA si spegne da sinistra…
    static func lineaVia(_ x: Int, _ t: Double) -> Double { 1 - lim((t - Double(x) * 0.012) / 0.16) }

    /// …e la MARK si scrive al suo posto.
    static func marca(_ x: Int, _ t: Double) -> (a: Double, luce: Double) {
        let s: Double = t - 0.26 - Double(x) * 0.036
        guard s > 0 else { return (a: 0, luce: 0) }
        return (a: sale(s / 0.1), luce: 0.7 * (1 - lim((s - 0.05) / 0.4)))
    }

    /// La riga a pezzi: le lettere vicine accese allo stesso modo stanno insieme (quelle ferme sono un pezzo solo), così a ogni fotogramma
    /// si ricolorano solo le poche che stanno cambiando.
    static func pezzi(_ riga: String, _ come: (Int) -> (a: Double, luce: Double)) -> [(testo: String, a: Double, luce: Double)] {
        var v: [(testo: String, a: Double, luce: Double)] = []
        for (x, c) in riga.enumerated() {
            let q = come(x)
            if let u = v.last, u.a == q.a, u.luce == q.luce { v[v.count - 1].testo.append(c) } else { v.append((testo: String(c), a: q.a, luce: q.luce)) }
        }
        return v
    }
}
