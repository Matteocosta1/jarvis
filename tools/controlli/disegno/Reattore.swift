// Il reattore di prima (il codice vero, sul filo dello schermo) e quello sulla scheda grafica (ScenaReattore), negli stessi istanti: vedi reattore.sh
import Foundation
import SwiftUI
@main struct Banco { static func main() {
    let casi: [(nome: String, fase: Fase, luce: FaseLuce, mix: Double, nebbia: Double, vol: Double, energia: Double, t: Double, tv: Double)] = [
        (nome: "attesa", fase: .attesa, luce: .attesa, mix: 0, nebbia: 0.38, vol: 0, energia: 0, t: 804_552_413.37, tv: 41.3),
        (nome: "ascolto", fase: .ascolto, luce: .ascolto, mix: 0, nebbia: 1, vol: 0.62, energia: 0.45, t: 804_552_417.91, tv: 44.1),
        (nome: "elaboro", fase: .elaboro, luce: .elaboro, mix: 1, nebbia: 1, vol: 0, energia: 0, t: 804_552_423.18, tv: 50.7),
        (nome: "parlo", fase: .parlo, luce: .parlo, mix: 1, nebbia: 1, vol: 0.55, energia: 0.6, t: 804_552_431.66, tv: 58.2),
    ]
    let foglio = UnsafeMutablePointer<SIMD4<Float>>.allocate(capacity: ScenaReattore.quanti), scena = ScenaReattore(foglio: foglio)
    var fuori: [String] = []
    func f(_ v: Float) -> String { String(format: "%.5g", v) }
    func q(_ v: SIMD4<Float>) -> String { "[\(f(v.x)),\(f(v.y)),\(f(v.z)),\(f(v.w))]" }
    for c in casi {
        Volume.voce = Volume(v: c.vol, e: c.energia); Giri.reattore = Giri(tv: c.tv)
        let a = Registro(), r = Registro(), fretta: Double = c.fase == .elaboro ? 2.2 : (c.fase == .ascolto ? 1.4 : 1)
        AnelliVeri(fase: c.fase).disegna(GraphicsContext(a), CGSize(width: 320, height: 320), t: c.t)
        Reattore(fase: c.fase).disegna(GraphicsContext(r), size: CGSize(width: 340, height: 340), t: c.t, mix: c.mix, nebbia: c.nebbia)
        var m = MomentoReattore()
        m.t = c.t; m.tv = c.tv; m.mix = c.mix; m.nebbia = c.nebbia; m.vol = c.vol; m.energia = c.energia; m.fase = c.luce
        let giro = 2 * Double.pi
        m.tacche = (c.t * 0.03 * fretta).truncatingRemainder(dividingBy: giro); m.trattini = (c.t * 0.12 * fretta * 144).truncatingRemainder(dividingBy: 5.8) / 144; m.raggio = (c.t * 0.7 * fretta).truncatingRemainder(dividingBy: giro)
        scena.prepara(su: foglio, m)
        var pezzi: [String] = []
        for p in scena.pezzi {
            switch p {
            case .tratti(let g):
                let v = (0..<Int(g.quali.y)).map { q(foglio[Int(g.quali.x) + $0]) }.joined(separator: ",")
                pezzi.append("{\"c\":\(q(g.colore)),\"f\":\(q(g.forma)),\"u\":\(g.quali.z),\"v\":[\(v)]}")
            case .tonda(let t): pezzi.append("{\"r\":\(q(t.raggi)),\"p\":\(q(t.posti)),\"s\":[\(q(t.a)),\(q(t.b)),\(q(t.c)),\(q(t.d))]}")
            }
        }
        fuori.append("{\"nome\":\"\(c.nome)\",\"anelli\":\(a.js),\"reattore\":\(r.js),\"luce\":[\(pezzi.joined(separator: ","))],\"tratti\":\(scena.n),\"gruppi\":\(scena.pezzi.count)}")
    }
    // quanto costano i conti di un fotogramma
    var m = MomentoReattore(); m.fase = .parlo; m.vol = 0.4; m.energia = 0.3; m.nebbia = 1; m.mix = 1
    let da = Date(), giri = 600
    for k in 0..<giri { m.t = 804_552_500 + Double(k) / 120; m.tv = Double(k) / 120; scena.prepara(su: foglio, m) }
    print("conti di un fotogramma: \(String(format: "%.3f", Date().timeIntervalSince(da) / Double(giri) * 1000)) ms su questa macchina")
    try! "[\(fuori.joined(separator: ",\n"))]".write(toFile: CommandLine.arguments[1], atomically: true, encoding: .utf8)
} }
