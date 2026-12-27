import Foundation

// La scritta dell'avvio (NOMI, 27 dic): i passi veri di PassiScritta.swift, provati senza Xcode. Niente lettere a metà quando la scritta si ferma
// (se no, prendendo il suo posto il testo fermo, si vedrebbe uno scatto), niente due scritte insieme, le cuffie solo a MARK leggibile.
@main enum ProvaScritta {
    static func main() {
        var giuste = 0, sbagliate = 0
        func vedi(_ cosa: String, _ ok: Bool) { if ok { giuste += 1 } else { sbagliate += 1; print("✗ " + cosa) } }
        let linea = "SISTEMI IN LINEA".count, marca = "MARK XVI".count, voce = 14.44 - 13.14

        for k in 0...400 {
            let t = Double(k) / 200, n = PassiScritta.nome(t)
            vedi("nome a \(t): fuori misura", (0.35...1).contains(n.a) && (0...0.8).contains(n.luce) && (0...3).contains(n.giu))
            vedi("nome a \(t): più veloce del click più corto (52 ms) non arriva", t < 0.045 || (n.a > 0.999 && n.giu < 0.001))
            for x in 1..<linea { vedi("linea a \(t): la lettera \(x) prima della \(x - 1)", PassiScritta.linea(x, t).a <= PassiScritta.linea(x - 1, t).a) }
            for x in 1..<marca { vedi("marca a \(t): la lettera \(x) prima della \(x - 1)", PassiScritta.marca(x, t).a <= PassiScritta.marca(x - 1, t).a) }
        }
        vedi("il lampo del nome non si spegne", PassiScritta.nome(0.24).luce == 0)
        vedi("AVVIO resta sotto SISTEMI IN LINEA", PassiScritta.avvioVia(0.14) == 0 && PassiScritta.linea(5, 0.14).a == 0)
        for x in 0..<linea {
            let f = PassiScritta.linea(x, PassiScritta.durataLinea), p = PassiScritta.linea(x, voce, attesa: 0, passo: voce / Double(linea))
            vedi("SISTEMI IN LINEA si ferma con la lettera \(x) a metà", f.a == 1 && f.luce == 0)
            vedi("al polso, a «operational», la lettera \(x) non c'è", p.a > 0.999)
            vedi("SISTEMI IN LINEA resta sotto la MARK, lettera \(x)", PassiScritta.lineaVia(x, PassiScritta.cuffie) == 0)
        }
        for x in 0..<marca {
            let f = PassiScritta.marca(x, PassiScritta.durataMarca)
            vedi("la MARK si ferma con la lettera \(x) a metà", f.a == 1 && f.luce == 0)
            vedi("le cuffie arrivano prima della lettera \(x) della MARK", PassiScritta.marca(x, PassiScritta.cuffie).a > 0.99)
        }
        for k in 0...260 {
            let t = Double(k) / 200, p = PassiScritta.pezzi("SISTEMI IN LINEA") { PassiScritta.linea($0, t) }
            vedi("a \(t) i pezzi non fanno la scritta intera", p.map(\.testo).joined() == "SISTEMI IN LINEA")
        }
        vedi("ferma, la scritta non è un pezzo solo", PassiScritta.pezzi("SISTEMI IN LINEA") { PassiScritta.linea($0, PassiScritta.durataLinea) }.count == 1)
        print(sbagliate == 0 ? "TUTTE VERDI \(giuste)" : "ROSSE \(sbagliate) su \(giuste + sbagliate)")
        exit(sbagliate == 0 ? 0 : 1)
    }
}
