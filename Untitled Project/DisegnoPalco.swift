import Foundation
import SwiftUI

// MARK: - MARK XVI · IL DISEGNO DEL PALCO
// Le icone di vetro attorno al reattore, la GHIERA 3 e i cinque cerchi: solo disegno, dal centro del reattore (0, 0). Dove va ogni cosa lo
// dice FisicaCerchi. Numeri identici al mockup «JARVIS Prove» del 23 dic 05:30 (legame.js, settori.js), scelto dal signore:
// TUFFO 2 · IBRIDI · LUCE · GHIERA 3 · filo NIENTE · colore MISTO.
// Quello che non cambia (i vetri, i disegni delle icone, i numeri della ghiera) è preparato una volta e poi si sposta soltanto.

/// MISTO (il signore, 23 dic 03:31): una tinta sola per tutta l'interfaccia, il verde di mezzo.
nonisolated enum Tinta {
    static let c = Color(red: 72 / 255, green: 226 / 255, blue: 232 / 255)
    static let h = Color(red: 138 / 255, green: 242 / 255, blue: 242 / 255)
    static let l = Color(red: 192 / 255, green: 250 / 255, blue: 250 / 255)
    static let buio = Color(red: 3 / 255, green: 12 / 255, blue: 16 / 255)
    /// La luce dell'icona scelta (LUCE).
    static let luce = Color(red: 242 / 255, green: 1, blue: 1)
}

/// Le figure preparate una volta (PalcoIcone.prepara): da lì in poi si spostano e basta.
struct FigurePalco {
    /// I 27 disegni delle icone, nel riquadro di 30 × 30.
    var disegni: [Image?] = []
    /// Il vetro tondo di un'icona (raggio 15,2 nel riquadro di 34 × 34).
    var disco: Image?
    /// Il vetro di un cerchio (FINE) e il suo buio da aperto: raggio 1 = metà del riquadro.
    var cerchio: Image?
    var denso: Image?
    /// I numeri 01…27 della ghiera, a ruota ferma (riquadro 240 × 240).
    var numeri: Image?
}

/// Un gruppo di icone sull'anello: il nome, la prima e l'ultima.
struct GruppoAnello {
    let nome: String
    let da: Int
    let a: Int
}

/// Quello che cambia sull'anello da un fotogramma all'altro.
struct StatoAnello: Equatable {
    var giro: Double = 0
    var lente: Double = 0
    /// L'icona in cima (−1 nessuna) e se il suo ologramma è nato.
    var scelta = -1
    var nata = false
    /// La GHIERA 3: quanto è cresciuta dall'alto (0…1), l'onda di luce che segue il giro, la velocità del giro.
    var ghiera: Double = 0
    var onda: Double = 0
    var velocita: Double = 0
    /// Il velo dietro il gruppo in cima: quale, e quanto si vede.
    var gruppo = 0
    var velo: Double = 1
    /// L'icona al lavoro (Occhi, Cucina) e quella sotto il dito.
    var alLavoro = -1
    var premuta = -1
    var t: Double = 0
}

enum DisegnoPalco {
    static let due = 2 * Double.pi
    static let cima = -Double.pi / 2
    static let raggio = 15.2
    static let anello = 160.0
    static let ghiera = 133.0

    static func lim(_ v: Double) -> Double { max(0, min(1, v)) }
    static func ss(_ v: Double) -> Double { let q = lim(v); return q * q * (3 - 2 * q) }
    static func frena(_ v: Double) -> Double { 1 - pow(1 - lim(v), 3) }
    static func mix(_ a: Double, _ b: Double, _ p: Double) -> Double { a + (b - a) * p }
    static func campana(_ d: Double, _ l: Double) -> Double { exp(-pow(d / l, 2)) }
    static func distanza(_ a: Double, _ b: Double) -> Double { abs(FisicaCerchi.giro(a - b)) }
    private static func tondo(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }
    private static func riquadro(_ x: Double, _ y: Double, _ lato: Double) -> CGRect {
        CGRect(x: x - lato / 2, y: y - lato / 2, width: lato, height: lato)
    }
    private static func arco(_ r: Double, _ da: Double, _ a: Double, x: Double = 0, y: Double = 0) -> Path {
        var p = Path()
        p.addArc(center: CGPoint(x: x, y: y), radius: r, startAngle: .radians(da), endAngle: .radians(a), clockwise: false)
        return p
    }

    // MARK: il vetro tondo di un'icona

    /// Il vetro delle tab, tondo (MISTO): fondo 64 %, luce .12 › .03 › .07, bagliore .16 dal bordo, filo .45; `on` lo accende.
    static func vetro(_ gc: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ al: Double, on: Double = 0, copre: Bool = false) {
        guard al > 0.004, r > 0.3 else { return }
        var g = gc
        let forma = tondo(x, y, r)
        if copre {
            var via = gc
            via.blendMode = .destinationOut
            via.fill(tondo(x, y, r + 1), with: .color(.black.opacity(lim(al * 1.6))))
        }
        g.opacity *= al
        g.fill(forma, with: .color(Tinta.buio.opacity(0.64)))
        let luce: [Gradient.Stop] = [
            Gradient.Stop(color: Tinta.c.opacity(0.12 + 0.1 * on), location: 0),
            Gradient.Stop(color: Tinta.c.opacity(0.03 + 0.1 * on), location: 0.4),
            Gradient.Stop(color: Tinta.c.opacity(0.07 + 0.1 * on), location: 1),
        ]
        g.fill(forma, with: .linearGradient(Gradient(stops: luce), startPoint: CGPoint(x: x, y: y - r), endPoint: CGPoint(x: x, y: y + r)))
        g.fill(forma, with: .radialGradient(Gradient(colors: [Tinta.c.opacity(0), Tinta.c.opacity(0.16 + 0.2 * on)]), center: CGPoint(x: x, y: y),
                                            startRadius: max(0, r - 9), endRadius: r))
        if on > 0.02 { g.addFilter(.shadow(color: Tinta.c.opacity(0.7 * on), radius: 3 * on)) }
        g.stroke(tondo(x, y, r - 0.5), with: .color(Tinta.c.opacity(min(1, 0.45 + 0.5 * on))), lineWidth: 1 + 0.3 * on)
    }

    /// I quattro angoli chiari delle tab, sul tondo.
    static func angoliVetro(_ gc: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ al: Double) {
        guard al > 0.01 else { return }
        var p = Path()
        for i in 0..<4 {
            let m = Double.pi / 4 + Double(i) * .pi / 2
            p.move(to: CGPoint(x: x + r * cos(m - 0.3), y: y + r * sin(m - 0.3)))
            p.addArc(center: CGPoint(x: x, y: y), radius: r, startAngle: .radians(m - 0.3), endAngle: .radians(m + 0.3), clockwise: false)
        }
        gc.stroke(p, with: .color(Tinta.l.opacity(min(1, 0.9 * al))), lineWidth: 1.5)
    }

    // MARK: l'anello

    /// Le icone attorno al reattore (o a metà del tuffo), i nomi dei gruppi e la GHIERA 3 quando la ruota è in mano.
    static func disegnaAnello(_ gc: GraphicsContext, _ f: FisicaCerchi, _ s: StatoAnello, gruppi: [GruppoAnello], angoli: [Double], passo: Double, figure: FigurePalco) {
        let n = angoli.count
        guard n > 1, f.presenza.count == n else { return }
        let media = f.presenza.reduce(0, +) / Double(n)
        if media > 0.01 { nomi(gc, f, s, gruppi: gruppi, angoli: angoli, media: media) }
        if s.ghiera > 0.004 { ghiera3(gc, s, gruppi: gruppi, angoli: angoli, passo: passo, numeri: figure.numeri) }
        guard !f.attiva else { return }                                                   // in viaggio verso i cerchi: le disegna `cerchi`

        func lente(_ k: Int) -> Double { 1 + 0.5 * s.lente * campana(distanza(angoli[k] + s.giro, cima), passo * 0.6) }
        let disco = figure.disco.map { gc.resolve($0) }
        // più è ingrandita dalla lente, più sta sopra
        let ordine: [Int] = s.lente > 0.001 ? (0..<n).sorted { lente($0) < lente($1) } : Array(0..<n)
        for k in ordine {
            let a = angoli[k] + s.giro, z = lente(k), w = f.presenza[k]
            var p = f.posto(k, angolo: a, lente: z)
            guard p.opaca > 0.01 else { continue }
            if k == s.premuta { p.scala *= 0.88 }
            if f.avviata, w > 0.01, w < 1 { scia(gc, a, w, uscendo: f.fuori) }
            var on = max(k == s.scelta && s.nata ? 1 : 0, 0.35 * lim((z - 1) * 2), p.luce)
            if k == s.premuta { on = max(on, 0.6) }
            if k == s.alLavoro { on = max(on, 0.55 + 0.45 * sin(s.t * 4)) }
            let r = raggio * p.scala
            if on < 0.02, let disco {
                if w < 1 { var via = gc; via.blendMode = .destinationOut; via.fill(tondo(p.x, p.y, r + 1), with: .color(.black.opacity(lim(p.opaca * 1.6)))) }
                var g = gc
                g.opacity *= p.opaca
                g.draw(disco, in: riquadro(p.x, p.y, 34 * p.scala))
            } else {
                vetro(gc, p.x, p.y, r, p.opaca, on: on, copre: true)
                angoliVetro(gc, p.x, p.y, r - 0.4, p.opaca * max(k == s.scelta && s.nata ? 1 : 0, lim((z - 1) * 2)))
            }
            disegnino(gc, figure, k, p.x, p.y, 30 * p.scala, p.opaca, chiaro: on > 0.6 ? (on - 0.6) / 0.4 : 0)
        }
    }

    /// Il disegno di un'icona nel riquadro di lato `l`.
    private static func disegnino(_ gc: GraphicsContext, _ figure: FigurePalco, _ k: Int, _ x: Double, _ y: Double, _ l: Double, _ al: Double, chiaro: Double = 0) {
        guard figure.disegni.indices.contains(k), let d = figure.disegni[k], al > 0.004 else { return }
        var g = gc
        g.opacity *= al
        if chiaro > 0.02 { g.addFilter(.shadow(color: Tinta.c.opacity(0.7 * chiaro), radius: 3 * chiaro)) }
        g.draw(d, in: riquadro(x, y, l))
    }

    /// La scia di vetro del TUFFO 2: tre copie sempre più tenui dietro l'icona.
    private static func scia(_ gc: GraphicsContext, _ a0: Double, _ w0: Double, uscendo: Bool) {
        let d = uscendo ? -0.055 : 0.055, quanto = [0, 0.34, 0.2, 0.1]
        for j in stride(from: 3, through: 1, by: -1) {
            let w = w0 + d * Double(j)
            guard w > 0.02, w < 1 else { continue }
            let e = FisicaCerchi.scia(w), a = a0 + 1.9 * pow(e, 1.35), r = anello - (anello - 32) * e, al = (1 - ss((e - 0.5) / 0.42)) * quanto[j]
            guard al > 0.01 else { continue }
            let t = tondo(r * cos(a), r * sin(a), raggio * (1 - 0.84 * e) * (1 - 0.1 * Double(j)))
            gc.fill(t, with: .color(Tinta.c.opacity(al * 0.35)))
            gc.stroke(t, with: .color(Tinta.c.opacity(al)), lineWidth: 1)
        }
    }

    /// I nomi dei gruppi, che corrono lungo l'arco appena fuori dalle icone, sempre leggibili da sinistra a destra.
    private static func nomi(_ gc: GraphicsContext, _ f: FisicaCerchi, _ s: StatoAnello, gruppi: [GruppoAnello], angoli: [Double], media: Double) {
        for q in gruppi {
            let al = f.avviata ? media : f.presenza[q.a]
            guard al > 0.01 else { continue }
            let m = (angoli[q.da] + angoli[q.a]) / 2 + s.giro
            var verso = m + .pi / 2
            if cos(verso) < 0 { verso += .pi }
            var g = gc
            g.opacity *= lim(al)
            g.translateBy(x: (anello + 27) * cos(m), y: (anello + 27) * sin(m))
            g.rotate(by: .radians(verso))
            g.draw(Text(q.nome).font(.system(size: 7, weight: .bold, design: .monospaced)).tracking(1.5).foregroundStyle(Tinta.c.opacity(0.42)), at: .zero)
        }
    }

    // MARK: la GHIERA 3

    /// Solo l'incisione (il signore, 23 dic 05:19: «molto bella la ghiera 3»): due capelli di luce e in mezzo una tacca per ogni icona, che
    /// cresce quando la sua icona sale; il gruppo in cima ha dietro un velo di vetro. Cresce dall'alto verso i due lati.
    private static func ghiera3(_ gc: GraphicsContext, _ s: StatoAnello, gruppi: [GruppoAnello], angoli: [Double], passo: Double, numeri: Image?) {
        let fronte = s.ghiera * .pi * 1.06, r0 = ghiera - 8, r1 = ghiera + 8
        func luce(_ th: Double) -> Double {
            let d = distanza(th, cima)
            guard d <= fronte else { return 0 }
            let onda = campana(distanza(th, cima + s.onda), 0.35) * min(1, abs(s.velocita) * 0.15)
            return min(1, 0.12 + 0.5 * campana(d, 0.3) + 0.8 * campana(fronte - d, 0.18) + 0.7 * onda)
        }
        func cono(_ b: Double, _ k: Double, chiaro: Bool = false) -> GraphicsContext.Shading {
            let fermate: [Gradient.Stop] = (0...60).map { i in
                let u = Double(i) / 60, v = luce(u * due), q = lim(b + k * v)
                return Gradient.Stop(color: chiaro && v > 0.5 ? Tinta.l.opacity(q) : Tinta.c.opacity(q), location: u)
            }
            return .conicGradient(Gradient(stops: fermate), center: .zero, angle: .zero)
        }
        var g = gc
        if fronte < .pi {
            var spicchio = Path()
            spicchio.move(to: .zero)
            spicchio.addArc(center: .zero, radius: 300, startAngle: .radians(cima - fronte), endAngle: .radians(cima + fronte), clockwise: false)
            spicchio.closeSubpath()
            g.clip(to: spicchio)
        }
        // il velo dietro il gruppo in cima
        if gruppi.indices.contains(s.gruppo) {
            let q = gruppi[s.gruppo], a0 = angoli[q.da] - passo * 0.7 + s.giro, a1 = angoli[q.a] + passo * 0.7 + s.giro, largo = min(1, (a1 - a0) / due)
            var fermate: [Gradient.Stop] = (0...16).map { i in
                let u = Double(i) / 16
                return Gradient.Stop(color: Tinta.c.opacity(0.13 * s.velo * sin(.pi * u)), location: u * largo)
            }
            fermate.append(Gradient.Stop(color: Tinta.c.opacity(0), location: 1))
            g.stroke(arco(ghiera, a0, a1), with: .conicGradient(Gradient(stops: fermate), center: .zero, angle: .radians(a0)), lineWidth: 16)
        }
        g.stroke(tondo(0, 0, r1), with: cono(0.16, 0.34), lineWidth: 0.6)
        var tacche = Array(repeating: Path(), count: 5)
        for a in angoli {
            let th = a + s.giro, su = campana(distanza(th, cima), 0.3), u = 4 + 11 * su, i = min(4, Int(su * 5))
            tacche[i].move(to: CGPoint(x: r1 * cos(th), y: r1 * sin(th)))
            tacche[i].addLine(to: CGPoint(x: (r1 - u) * cos(th), y: (r1 - u) * sin(th)))
        }
        let toni: [Color] = [Tinta.c.opacity(0.42), Tinta.c.opacity(0.55), Tinta.c.opacity(0.7), Tinta.l.opacity(0.9), Tinta.l]
        for i in 0..<5 { g.stroke(tacche[i], with: .color(toni[i]), lineWidth: 0.8 + 0.12 * Double(i)) }
        var chiaro = g
        chiaro.addFilter(.shadow(color: Tinta.c.opacity(0.55), radius: 2))
        chiaro.stroke(tondo(0, 0, r0), with: cono(0.2, 0.72, chiaro: true), lineWidth: 0.9)

        // i numeri delle icone e il contatore, quando la ghiera è fatta
        let fatto = frena((s.ghiera - 0.55) / 0.45)
        guard fatto > 0.01 else { return }
        var v = gc
        v.opacity *= fatto
        if let numeri {
            var q = v
            q.rotate(by: .radians(s.giro))
            q.draw(numeri, in: riquadro(0, 0, 240))
        }
        for (k, a) in angoli.enumerated() {
            let th = a + s.giro, vicino = campana(distanza(th, cima), 0.35)
            guard vicino > 0.06 else { continue }
            numero(v, k, th, Tinta.l.opacity(0.55 * vicino))
        }
        let gradi = Int((((-s.giro * 180 / .pi).truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360).rounded()) % 360
        v.draw(Text(String(format: "%02d / %d · %03d°", max(0, s.scelta) + 1, angoli.count, gradi))
            .font(.system(size: 7, weight: .bold, design: .monospaced)).foregroundStyle(Tinta.l), at: CGPoint(x: 0, y: 62 - anello))
    }

    static func numero(_ gc: GraphicsContext, _ k: Int, _ th: Double, _ colore: Color) {
        var g = gc
        g.translateBy(x: (ghiera - 22) * cos(th), y: (ghiera - 22) * sin(th))
        g.rotate(by: .radians(th + .pi / 2))
        g.draw(Text(String(format: "%02d", k + 1)).font(.system(size: 6, weight: .semibold, design: .monospaced)).foregroundStyle(colore), at: .zero)
    }

    // MARK: i cinque cerchi

    /// Le icone in viaggio, i cerchi, le icone dentro, il segno del gruppo (o l'icona scelta, viva) al centro col suo nome.
    static func disegnaCerchi(_ gc: GraphicsContext, _ f: FisicaCerchi, giro: Double, angoli: [Double], nomi: [String], figure: FigurePalco, premuta: Int, ora: Double) {
        guard f.attiva else { return }
        let visto = (1 - f.rientro) * (1 - f.ritiro), v = f.vista
        guard visto > 0.005 else { return }
        if v < 0.98 {
            for k in angoli.indices {
                guard let p = f.viaggio(k, angolo: angoli[k] + giro, lente: 1), p.opaca > 0.01 else { continue }
                vetro(gc, p.x, p.y, raggio * p.scala, p.opaca)
                disegnino(gc, figure, k, p.x, p.y, 30 * p.scala, p.opaca)
            }
        }
        let chiuso = max(f.rientro, f.ritiro)
        for g in f.cerchi.sorted(by: { $0.r < $1.r }) {
            let q = f.inScena(g)
            guard q.opaca > 0.01, q.r > 0 else { continue }
            cerchio(gc, f, g, q, chiuso: chiuso, nomi: nomi, figure: figure, premuta: premuta, ora: ora)
        }
    }

    private static func cerchio(_ gc: GraphicsContext, _ f: FisicaCerchi, _ g: FisicaCerchi.Cerchio, _ q: (x: Double, y: Double, r: Double, opaca: Double),
                                chiuso: Double, nomi: [String], figure: FigurePalco, premuta: Int, ora: Double) {
        let X = q.x, Y = q.y, r = q.r, al = q.opaca, e = lim(g.e), n = g.icone.count
        // il vetro FINE: si vede dietro, la luce solo verso l'orlo, senza bordo
        let vetri: [(figura: Image?, denso: Bool, forza: Double)] = [(figura: figure.cerchio, denso: false, forza: al), (figura: figure.denso, denso: true, forza: al * e)]
        for q in vetri where q.forza > 0.004 {
            var v = gc
            v.opacity *= q.forza
            if let figura = q.figura { v.draw(figura, in: riquadro(X, Y, 2.24 * r)) } else {    // la figura non è riuscita: lo stesso vetro, dal vivo
                v.translateBy(x: X - 1.12 * r, y: Y - 1.12 * r)
                vetroCerchio(v, 1.12 * r, denso: q.denso)
            }
        }

        // le icone del gruppo
        if e > 0.02 {
            let k = g.r > 0 ? r / g.r : 1
            let posti: [(x: Double, y: Double, s: Double, h: Double, o: Double)] = (0..<n).map { j in
                let p = f.nelCerchio(g, j)
                return (x: (p.x - g.x) * k + X, y: (p.y - g.y) * k + Y, s: p.scala * k, h: p.luce, o: p.opaca)
            }
            let tutte = g.accensione.reduce(0, +) / Double(n)
            var fili = Path()
            for j in 0..<n {
                let a = posti[j], b = posti[(j + 1) % n]
                guard min(g.accensione[j], g.accensione[(j + 1) % n]) > 0.5 else { continue }
                let dx = b.x - a.x, dy = b.y - a.y, h = (dx * dx + dy * dy).squareRoot(), d = h == 0 ? 1 : h, u = 18.5 * a.s / d, w = 18.5 * b.s / d
                guard u + w < 1 else { continue }
                fili.move(to: CGPoint(x: a.x + dx * u, y: a.y + dy * u))
                fili.addLine(to: CGPoint(x: b.x - dx * w, y: b.y - dy * w))
            }
            gc.stroke(fili, with: .color(Tinta.c.opacity(0.3 * al * tutte)), lineWidth: 0.9)
            for j in 0..<n {
                let p = posti[j], o = p.o * al, i = g.icone[j], giu = i == premuta
                guard o > 0.004 else { continue }
                vetro(gc, p.x, p.y, 16.4 * p.s * (giu ? 0.9 : 1), o, on: max(0.85 * p.h, giu ? 0.6 : 0))
                disegnino(gc, figure, i, p.x, p.y, 30 * p.s * (giu ? 0.9 : 1), o)
            }
        }

        // al centro: il segno vivo del gruppo; mentre la sua ruota gira, l'icona scelta, luminosa e animata, col nome fra le parentesi
        let resta = lim(1 - chiuso * 2.4), ap = frena((e - 0.1) / 0.6), sei: Double = n == 6 ? 1 : 0, nu = lim((f.vista - 0.55) / 0.4), ac = resta * ss(nu), kz = r / 88
        let dy = mix(-7 * r / 54, (-9 - 2 * sei) * kz, ap), giuNome = (sei == 1 ? 10.5 : 13.5) * kz
        if g.scelta >= 0, g.scelta < n, e > 0.5, nomi.indices.contains(g.icone[g.scelta]) {
            let k = g.icone[g.scelta], nome = nomi[k], da = ora - g.sceltaDa, luce = ss((da - 0.07) / 0.12), l = 31 * kz, c = CGPoint(x: X, y: Y + dy - 1)
            alone(gc, c, l, luce, al)
            var v = gc
            v.opacity *= al * (0.34 + 0.66 * luce)
            if luce > 0.02 { v.addFilter(.shadow(color: Tinta.c.opacity(0.95 * luce), radius: 3.5 * luce)) }
            v.drawLayer { strato in
                if !Vive.disegna(strato, nome, in: riquadro(c.x, c.y, l), t: da - 0.22, tinta: Tinta.luce) { disegnino(strato, figure, k, c.x, c.y, l, 1) }
            }
            quadre(gc, nome.uppercased(), X, Y + (sei == 1 ? 11 : 13.5) * kz, max(6.8, 8.4 * min(1.05, kz * 1.1)), al, luce)
        } else {
            let l = 58 * mix(0.88 * r / 54, 0.54 * kz, ap), c = CGPoint(x: X, y: Y + dy)
            if ap > 0.02 { alone(gc, c, l, ap, lim(ac * al)) }
            segno(gc, g, c, l, ora, chiaro: ap, al: lim(ac * al) * (ap > 0.02 ? 0.34 + 0.66 * ap : 1))
            let px = mix(max(6.4, 7.6 * r / 54), max(6.6, 8 * min(1.05, kz * 1.08)), ap), y = Y + mix(27 * r / 54, giuNome, ap), quanto = al * nu * resta
            if ap > 0.5 { quadre(gc, g.nome, X, y, px, quanto, ap * 2 - 1) } else { scritta(gc, g.nome, X, y, px, quanto) }
        }
    }

    /// L'alone dietro l'icona luminosa.
    private static func alone(_ gc: GraphicsContext, _ c: CGPoint, _ l: Double, _ v: Double, _ al: Double) {
        guard v * al > 0.01 else { return }
        let r = l * 1.25, fermate: [Gradient.Stop] = [
            Gradient.Stop(color: Tinta.c.opacity(0.62 * v * al), location: 0),
            Gradient.Stop(color: Tinta.c.opacity(0.24 * v * al), location: 0.45),
            Gradient.Stop(color: Tinta.c.opacity(0), location: 1),
        ]
        gc.fill(tondo(c.x, c.y, r), with: .radialGradient(Gradient(stops: fermate), center: c, startRadius: 0, endRadius: r))
    }

    private static func testo(_ v: String, _ px: Double, _ ls: Double, _ c: Color) -> Text {
        Text(v).font(.system(size: px, weight: .bold, design: .monospaced)).tracking(ls).foregroundStyle(c)
    }

    private static func scritta(_ gc: GraphicsContext, _ v: String, _ x: Double, _ y: Double, _ px: Double, _ al: Double, ls: Double = 1) {
        guard al > 0.01 else { return }
        gc.draw(testo(v, px, ls, Tinta.c.opacity(0.35 * al)), at: CGPoint(x: x + ls / 2, y: y + 0.4))
        gc.draw(testo(v, px, ls, Tinta.l.opacity(0.96 * al)), at: CGPoint(x: x + ls / 2, y: y))
    }

    /// Il nome fra le parentesi quadre, che si accende con l'icona.
    private static func quadre(_ gc: GraphicsContext, _ v: String, _ x: Double, _ y: Double, _ px: Double, _ al: Double, _ on: Double) {
        guard al > 0.01 else { return }
        var g = gc
        if on > 0.02 { g.addFilter(.shadow(color: Tinta.c.opacity(0.9 * on), radius: 2.5 * on)) }
        scritta(g, v, x, y, px, al * (0.45 + 0.55 * on), ls: 0.8)
        guard on > 0.02 else { return }
        let largo = Double(gc.resolve(testo(v, px, 0.8, Tinta.l)).measure(in: CGSize(width: 400, height: 40)).width)
        let w = largo / 2 + 4.5, h = px * 0.78, d = 2.6
        var p = Path()
        for s in [-1.0, 1.0] {
            p.move(to: CGPoint(x: x + s * (w - d), y: y - h))
            p.addLine(to: CGPoint(x: x + s * w, y: y - h))
            p.addLine(to: CGPoint(x: x + s * w, y: y + h))
            p.addLine(to: CGPoint(x: x + s * (w - d), y: y + h))
        }
        gc.stroke(p, with: .color(Tinta.c.opacity(0.9 * al * on)), lineWidth: 1)
    }

    // MARK: i cinque segni (IBRIDI), della tinta delle fasce del reattore

    /// Il segno del gruppo, vivo, nel riquadro di lato `l`: più chiaro dal lato del reattore, più fondo dall'altro; aperto diventa luce.
    private static func segno(_ gc: GraphicsContext, _ g: FisicaCerchi.Cerchio, _ c: CGPoint, _ l: Double, _ ora: Double, chiaro: Double, al: Double) {
        guard al > 0.01, l > 1 else { return }
        let h = (g.x * g.x + g.y * g.y).squareRoot(), m = h == 0 ? 1 : h, ux = -g.x / m * 22, uy = -g.y / m * 22
        func tono(_ v: Double, _ w: Double = 0) -> Color {
            func q(_ b: Double, _ luce: Double) -> Double { mix((b * v + 255 * w) / 255, luce, chiaro) }
            return Color(red: q(72, 242 / 255), green: q(226, 1), blue: q(232, 1))
        }
        let tinta = GraphicsContext.Shading.linearGradient(Gradient(colors: [tono(0.92, 0.06), tono(0.8), tono(0.6)]), startPoint: CGPoint(x: ux, y: uy), endPoint: CGPoint(x: -ux, y: -uy))
        var v = gc
        v.opacity *= al
        let ombra = mix(0.42, 0.95 * chiaro, chiaro)
        v.addFilter(.shadow(color: Tinta.c.opacity(min(1, ombra)), radius: mix(1.5, 3.5, chiaro)))
        v.drawLayer { strato in
            strato.translateBy(x: c.x, y: c.y)
            strato.scaleBy(x: l / 58, y: l / 58)
            Segni.disegna(PennaSegno(g: strato, tinta: tinta), g.nome, ora)
            // le righe di scansione, appena
            var righe = Path()
            for i in 0..<29 { righe.addRect(CGRect(x: -29, y: -29 + Double(i) * 2, width: 58, height: 0.67)) }
            var via = strato
            via.blendMode = .destinationOut
            via.fill(righe, with: .color(.black.opacity(0.16)))
        }
    }

    // MARK: le figure da preparare una volta

    /// Il vetro FINE di un cerchio (`denso`: il buio in più da aperto), nel riquadro di lato `2 · m`, centrato in (m, m).
    static func vetroCerchio(_ gc: GraphicsContext, _ m: Double, denso: Bool) {
        let tutto = Path(CGRect(x: 0, y: 0, width: 2 * m, height: 2 * m)), c = CGPoint(x: m, y: m)
        gc.drawLayer { g in
            g.fill(tutto, with: .color(Tinta.buio.opacity(denso ? 0.19 : 0.39)))
            if !denso {
                let luce: [Gradient.Stop] = [
                    Gradient.Stop(color: Tinta.c.opacity(0.09), location: 0), Gradient.Stop(color: Tinta.c.opacity(0.02), location: 0.4),
                    Gradient.Stop(color: Tinta.c.opacity(0.05), location: 1),
                ]
                g.fill(tutto, with: .linearGradient(Gradient(stops: luce), startPoint: CGPoint(x: m, y: 0.1 * m), endPoint: CGPoint(x: m, y: 1.9 * m)))
                let orlo: [Gradient.Stop] = [
                    Gradient.Stop(color: Tinta.c.opacity(0), location: 0), Gradient.Stop(color: Tinta.c.opacity(0.05), location: 0.6),
                    Gradient.Stop(color: Tinta.c.opacity(0.15), location: 0.86), Gradient.Stop(color: Tinta.c.opacity(0.08), location: 1),
                ]
                g.fill(tutto, with: .radialGradient(Gradient(stops: orlo), center: c, startRadius: 0.56 * m, endRadius: 0.97 * m))
            }
            let a = denso ? 0.45 : 0.8, b = denso ? 0.95 : 0.99
            let sfuma: [Gradient.Stop] = (0...40).map { i in
                let u = Double(i) / 40, q = u < a ? 1 : u > b ? 0 : 0.5 + 0.5 * cos(.pi * (u - a) / (b - a))
                return Gradient.Stop(color: .black.opacity(q), location: u)
            }
            var taglio = g
            taglio.blendMode = .destinationIn
            taglio.fill(tutto, with: .radialGradient(Gradient(stops: sfuma), center: c, startRadius: 0, endRadius: m))
        }
    }

    /// I numeri della ghiera, a ruota ferma, nel riquadro di 240.
    static func numeriGhiera(_ gc: GraphicsContext, angoli: [Double]) {
        var g = gc
        g.translateBy(x: 120, y: 120)
        for (k, a) in angoli.enumerated() { numero(g, k, a, Tinta.l.opacity(0.45)) }
    }
}

/// Una penna per i segni dei cerchi: ogni tratto ha la tinta del segno e la sua forza.
struct PennaSegno {
    var g: GraphicsContext
    let tinta: GraphicsContext.Shading

    func linea(_ p: Path, _ a: Double = 1, _ w: Double = 2, estremi: CGLineCap = .round) {
        guard a > 0.01 else { return }
        var q = g
        if a < 1 { q.opacity *= a }
        q.stroke(p, with: tinta, style: StrokeStyle(lineWidth: w, lineCap: estremi, lineJoin: .round))
    }
    func linea(_ l: [(Double, Double)], _ a: Double = 1, _ w: Double = 2, chiusa: Bool = false) { linea(PennaSegno.via(l, chiusa: chiusa), a, w) }
    func pieno(_ p: Path, _ a: Double, dietro: Bool = false) {
        guard a > 0.01 else { return }
        var q = g
        if dietro { q.blendMode = .destinationOver }
        q.opacity *= a
        q.fill(p, with: tinta)
    }
    func punto(_ x: Double, _ y: Double, _ r: Double, _ a: Double = 1) {
        guard r > 0 else { return }
        pieno(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), min(1, a))
    }
    func giro(_ x: Double, _ y: Double, _ r: Double, _ a: Double = 1, _ w: Double = 2) {
        guard r > 0 else { return }
        linea(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), a, w)
    }
    /// Chi passa davanti stacca da chi sta dietro.
    func stacca(_ p: Path, _ w: Double) {
        var q = g
        q.blendMode = .destinationOut
        q.stroke(p, with: .color(.black), style: StrokeStyle(lineWidth: w, lineCap: .butt, lineJoin: .round))
    }
    func buco(_ x: Double, _ y: Double, _ r: Double) {
        var q = g
        q.blendMode = .destinationOut
        q.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(.black))
    }
    func girata(_ a: Double) -> PennaSegno {
        var q = self
        q.g.rotate(by: .radians(a))
        return q
    }
    static func via(_ l: [(Double, Double)], chiusa: Bool = false) -> Path {
        var p = Path()
        for (i, v) in l.enumerated() { if i == 0 { p.move(to: CGPoint(x: v.0, y: v.1)) } else { p.addLine(to: CGPoint(x: v.0, y: v.1)) } }
        if chiusa { p.closeSubpath() }
        return p
    }
}

/// I cinque segni, in un riquadro di 58 col centro in (0, 0).
enum Segni {
    private static let due = 2 * Double.pi
    private static func parte(_ v: Double) -> Double { v - v.rounded(.down) }

    static func disegna(_ x: PennaSegno, _ nome: String, _ ora: Double) {
        switch nome {
        case "BIOMETRICS": corpo(x, ora)
        case "OPERATIONS": giornata(x, ora + 1.3)
        case "PERCEPTION": sensi(x, ora + 2.6)
        case "ENGINEERING": macchina(x, ora + 3.9)
        case "INTELLIGENCE": rete(x, ora + 5.2)
        default: break
        }
    }

    /// Il corpo: l'elica che gira, due nastri e sei ponti; quello davanti passa sopra.
    private static func corpo(_ x: PennaSegno, _ t: Double) {
        func fase(_ y: Double, _ f: Double) -> Double { y * 0.15 + t * 1.1 + f * .pi }
        func p(_ y: Double, _ f: Double) -> (Double, Double) { (11.5 * sin(fase(y, f)), y) }
        func nastri(davanti: Bool) -> Path {
            var v = Path()
            for f in [0.0, 1.0] {
                var aperto = false
                for i in 0...50 {
                    let y = -20.5 + Double(i) * 0.82
                    guard (cos(fase(y, f)) > 0) == davanti else { aperto = false; continue }
                    let q = p(y, f)
                    if !aperto {
                        let da = i > 0 ? p(y - 0.82, f) : q
                        v.move(to: CGPoint(x: da.0, y: da.1))
                        aperto = true
                    }
                    v.addLine(to: CGPoint(x: q.0, y: q.1))
                }
            }
            return v
        }
        let ponti = [-17.5, -10.5, -3.5, 3.5, 10.5, 17.5]
        x.linea(nastri(davanti: false), 0.55, 1.9)
        for y in ponti { x.linea([p(y, 0), p(y, 1)], 0.45, 1.5) }
        let davanti = nastri(davanti: true)
        x.stacca(davanti, 5.6)
        x.linea(davanti, 1, 2.5)
        for y in ponti {
            for f in [0.0, 1.0] {
                let z = cos(fase(y, f)), q = p(y, f)
                if z > -0.2 { x.punto(q.0, q.1, 1.9 + 0.5 * z, 0.75 + 0.25 * z) }
            }
        }
    }

    /// La giornata: tre piani, sopra quello acceso con la spunta, e un punto che lo percorre.
    private static func giornata(_ x: PennaSegno, _ t: Double) {
        let w = 20.0, h = 9.8
        func Y(_ i: Int) -> Double { -9.4 + Double(i) * 9.4 + 1.1 * sin(t * 1.5 - Double(i) * 0.9) }
        func rombo(_ y: Double) -> [(Double, Double)] { [(-w, y), (0, y - h), (w, y), (0, y + h)] }
        for i in [2, 1] { x.linea([(-w, Y(i)), (0, Y(i) + h), (w, Y(i))], i == 1 ? 0.82 : 0.5, 2) }
        let y = Y(0)
        x.pieno(PennaSegno.via(rombo(y), chiusa: true), 0.2)
        x.linea(rombo(y), 1, 2.1, chiusa: true)
        x.linea([(-6.4, y + 0.2), (-1.6, y + 2.8), (6.8, y - 2.6)], 1, 1.9)
        let u = parte(t * 0.45)
        if u < 0.5 { x.punto(-20 + 40 * u, y + 19.6 * u, 1.7, sin(u * .pi)) } else { x.punto(40 * u - 20, y + 9.8 - 9.8 * (u * 2 - 1), 1.7, sin(u * .pi)) }
        for i in [1, 2] { x.pieno(PennaSegno.via(rombo(Y(i)), chiusa: true), 0.07, dietro: true) }
    }

    /// I sensi: il diaframma che respira, le lamelle, la pupilla, le tacche.
    private static func sensi(_ x: PennaSegno, _ t: Double) {
        let R = 20.0, ap = 8.4 + 2 * sin(t * 0.9), rot = t * 0.2
        for i in 0..<6 {
            let a = rot + Double(i) * .pi / 3, b = a + .pi / 3, x0 = ap * cos(a), y0 = ap * sin(a), dx = ap * cos(b) - x0, dy = ap * sin(b) - y0
            let d = (dx * dx + dy * dy).squareRoot(), ux = dx / d, uy = dy / d, m = x0 * ux + y0 * uy, s = -m + max(0, m * m - (ap * ap - R * R)).squareRoot()
            x.linea([(x0, y0), (x0 + ux * s, y0 + uy * s)], 0.8, 1.6)
        }
        x.giro(0, 0, R, 1, 2.2)
        x.punto(0, 0, 2.7)
        x.giro(0, 0, 14.6, 0.3, 1)
        x.pieno(Path(ellipseIn: CGRect(x: -20, y: -20, width: 40, height: 40)), 0.09, dietro: true)
        var corte = Path(), lunghe = Path()
        for i in 0..<24 {
            let a = Double(i) * due / 24, da = CGPoint(x: 22.6 * cos(a), y: 22.6 * sin(a)), fino = CGPoint(x: 24.4 * cos(a), y: 24.4 * sin(a))
            if i % 6 == 0 { lunghe.move(to: da); lunghe.addLine(to: fino) } else { corte.move(to: da); corte.addLine(to: fino) }
        }
        x.linea(corte, 0.42, 1.1)
        x.linea(lunghe, 0.9, 1.1)
    }

    /// La macchina: il circuito, i piedini, l'impulso che entra.
    private static func macchina(_ x: PennaSegno, _ t: Double) {
        let s = 12.4
        for l in 0..<4 {
            let q = x.girata(Double(l) * .pi / 2)
            for u in [-5.4, 5.4] { q.linea([(u, -s), (u, -20.4)], 0.85, 2) }
            let f = parte(t * 0.5 + Double(l) * 0.25)
            if f < 0.4 { q.punto(l % 2 == 1 ? 5.4 : -5.4, -20.4 + (20.4 - s) * f / 0.4, 2.1, sin(f / 0.4 * .pi)) }
        }
        x.linea(Path(roundedRect: CGRect(x: -s, y: -s, width: 2 * s, height: 2 * s), cornerRadius: 3), 1, 2.2)
        let v = 5.2 + 0.5 * sin(t * 2.2), cuore = Path(roundedRect: CGRect(x: -v, y: -v, width: 2 * v, height: 2 * v), cornerRadius: 1.4)
        x.pieno(cuore, 0.34)
        x.linea(cuore, 0.95, 1.6)
        for l in 0..<4 {
            let q = x.girata(Double(l) * .pi / 2)
            q.linea([(0, -12.4), (0, -21.4)], 0.6, 1.4)
            for u in [-5.4, 0, 5.4] { q.punto(u, u != 0 ? -20.6 : -22.4, u != 0 ? 1.5 : 1.9, 0.95) }
        }
        for sy in [-1.0, 1.0] {
            x.linea([(-8.6, sy * 8.6), (-5.6, sy * 5.6)], 0.5, 1.1)
            x.linea([(8.6, sy * 8.6), (5.6, sy * 5.6)], 0.5, 1.1)
        }
    }

    /// La triangolazione: tre fonti, un punto.
    private static func rete(_ x: PennaSegno, _ t: Double) {
        let v: [(Double, Double)] = (0..<3).map { i in
            let a = -Double.pi / 2 + Double(i) * due / 3
            return (21 * cos(a), 21 * sin(a) + 3.6)
        }
        let o = (1.8 * cos(t * 0.7), 3.8 + 1.8 * sin(t * 0.9))
        for p in v { x.linea([p, o], 0.45, 1.5) }
        x.linea(v, 0.95, 2.1, chiusa: true)
        for p in v { x.buco(p.0, p.1, 5); x.punto(p.0, p.1, 3.1) }
        x.buco(o.0, o.1, 6.2)
        let w = parte(t * 0.55)
        x.giro(o.0, o.1, 3.4 + 6 * w, 0.7 * (1 - w), 1.4)
        x.punto(o.0, o.1, 3.1)
        x.pieno(PennaSegno.via(v, chiusa: true), 0.09, dietro: true)
        for (i, p) in v.enumerated() {
            x.giro(p.0, p.1, 5, 0.55, 1.1)
            let f = parte(t * 0.5 + Double(i) / 3)
            x.punto(p.0 + (o.0 - p.0) * f, p.1 + (o.1 - p.1) * f, 1.5, sin(f * .pi))
        }
    }
}
