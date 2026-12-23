import Foundation
import SwiftUI

// MARK: - MARK XVI · LE ICONE VIVE
// Il signore (23 dic, 04:14): «quando seleziono con la click wheel l'icona, quella che diventa luminosa nel mezzo… facciamo che si anima
// anche». Ognuna fa in piccolo il suo mestiere: il diario si scrive, il cuore batte, la busta si apre. Sono i disegni veri, divisi nelle
// loro 86 parti (PartiVive.swift, generato dal mockup): da ferma è l'icona di sempre, e da lì parte. `t` = secondi da quando è stata scelta.
// Numeri identici al mockup «JARVIS Prove» (vive.js), nel riquadro di 30 × 30.

/// Una penna sul disegno di 30 × 30: le parti dell'icona, i tratti, gli archi.
struct PennaViva {
    var g: GraphicsContext
    let parti: [Path]
    let tinta: Color

    /// Una parte del disegno: spostata, girata o ridotta attorno a un punto.
    func parte(_ i: Int, dx: Double = 0, dy: Double = 0, r: Double = 0, s: Double = 1, sx: Double? = nil, sy: Double? = nil,
               cx: Double = 15, cy: Double = 15, a: Double = 1) {
        guard a > 0.004, parti.indices.contains(i) else { return }
        var q = g
        if a < 1 { q.opacity *= max(0, a) }
        let kx = sx ?? s, ky = sy ?? s
        if dx != 0 || dy != 0 || r != 0 || kx != 1 || ky != 1 {
            q.translateBy(x: cx + dx, y: cy + dy)
            if r != 0 { q.rotate(by: .radians(r)) }
            q.scaleBy(x: kx == 0 ? 0.001 : kx, y: ky == 0 ? 0.001 : ky)
            q.translateBy(x: -cx, y: -cy)
        }
        q.fill(parti[i], with: .color(tinta), style: FillStyle(eoFill: true))
    }

    /// La luce che corre su una parte: quanto si vede in ogni punto della larghezza.
    func corre(_ i: Int, _ x0: Double, _ x1: Double, _ fa: (Double) -> Double) {
        guard parti.indices.contains(i) else { return }
        let n = 24
        let fermate: [Gradient.Stop] = (0...n).map { k in
            let u = Double(k) / Double(n)
            return Gradient.Stop(color: tinta.opacity(Vive.lim(fa(x0 + (x1 - x0) * u))), location: u)
        }
        g.fill(parti[i], with: .linearGradient(Gradient(stops: fermate), startPoint: CGPoint(x: x0, y: 0), endPoint: CGPoint(x: x1, y: 0)),
               style: FillStyle(eoFill: true))
    }

    func linea(_ p: Path, a: Double = 1, w: Double = 1.15) {
        guard a > 0.004 else { return }
        g.stroke(p, with: .color(tinta.opacity(min(1, a))), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }

    func tratto(_ l: [(Double, Double)], a: Double = 1, w: Double = 1.15) {
        guard a > 0.004, let primo = l.first else { return }
        var p = Path()
        p.move(to: CGPoint(x: primo.0, y: primo.1))
        for q in l.dropFirst() { p.addLine(to: CGPoint(x: q.0, y: q.1)) }
        linea(p, a: a, w: w)
    }

    func giro(_ cx: Double, _ cy: Double, _ r: Double, a: Double = 1, w: Double = 1.1, da: Double = 0, fino: Double = 2 * Double.pi) {
        guard a > 0.004, r > 0 else { return }
        var p = Path()
        p.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .radians(da), endAngle: .radians(fino), clockwise: false)
        linea(p, a: a, w: w)
    }

    func pieno(_ p: Path, a: Double = 1) {
        guard a > 0.004 else { return }
        g.fill(p, with: .color(tinta.opacity(min(1, a))))
    }

    /// Toglie quello che c'è sotto (chi passa davanti copre).
    func via(_ p: Path) {
        var q = g
        q.blendMode = .destinationOut
        q.opacity = 1
        q.fill(p, with: .color(.black))
    }

    /// La stessa penna, dentro una forma.
    func dentro(_ p: Path) -> PennaViva {
        var q = self
        q.g.clip(to: p, style: FillStyle(eoFill: true))
        return q
    }

    func velata(_ a: Double) -> PennaViva {
        var q = self
        q.g.opacity *= Vive.lim(a)
        return q
    }

    func spostata(_ dx: Double, _ dy: Double) -> PennaViva {
        var q = self
        q.g.translateBy(x: dx, y: dy)
        return q
    }
}

enum Vive {
    static let due = 2 * Double.pi
    static func lim(_ v: Double) -> Double { max(0, min(1, v)) }
    static func ss(_ v: Double) -> Double { let q = lim(v); return q * q * (3 - 2 * q) }
    static func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
    static func colpo(_ p: Double, _ c: Double, _ l: Double) -> Double { exp(-pow((p - c) / l, 2)) }
    static func gobba(_ p: Double) -> Double { p <= 0 || p >= 1 ? 0 : sin(.pi * p) }
    static func fase(_ t: Double, _ periodo: Double) -> Double { t.truncatingRemainder(dividingBy: periodo) / periodo }
    private static func resto(_ v: Double) -> Double { v - v.rounded(.down) }
    private static func quadro(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0) -> Path {
        r > 0 ? Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r) : Path(CGRect(x: x, y: y, width: w, height: h))
    }
    private static func tondo(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }

    /// I disegni letti una volta sola (la prima volta che servono, o a riposo: `prepara`).
    private static var letti: [String: [Path]] = [:]
    static func parti(_ nome: String) -> [Path]? {
        if let p = letti[nome] { return p }
        guard let testi = PartiVive.disegni[nome] else { return nil }
        let p = testi.map { leggi($0) }
        letti[nome] = p
        return p
    }
    static var nomi: [String] { Array(PartiVive.disegni.keys) }

    /// Un disegno SVG fatto solo di M, L, C e Z.
    static func leggi(_ testo: String) -> Path {
        var p = Path()
        var numeri: [Double] = []
        var comando: UInt8 = 0
        var numero: [UInt8] = []
        func chiudiNumero() {
            guard !numero.isEmpty else { return }
            if let v = Double(String(decoding: numero, as: UTF8.self)) { numeri.append(v) }
            numero.removeAll(keepingCapacity: true)
        }
        func esegui() {
            switch comando {
            case 77 where numeri.count >= 2: p.move(to: CGPoint(x: numeri[0], y: numeri[1]))                       // M
            case 76 where numeri.count >= 2: p.addLine(to: CGPoint(x: numeri[0], y: numeri[1]))                    // L
            case 67 where numeri.count >= 6:                                                                        // C
                p.addCurve(to: CGPoint(x: numeri[4], y: numeri[5]), control1: CGPoint(x: numeri[0], y: numeri[1]), control2: CGPoint(x: numeri[2], y: numeri[3]))
            case 90: p.closeSubpath()                                                                                // Z
            default: break
            }
            numeri.removeAll(keepingCapacity: true)
        }
        for b in testo.utf8 {
            switch b {
            case 77, 76, 67, 90:
                chiudiNumero()
                esegui()
                comando = b
            case 32, 44, 10: chiudiNumero()
            default: numero.append(b)
            }
        }
        chiudiNumero()
        esegui()
        return p
    }

    /// L'icona `nome` nel riquadro `r`, al secondo `t`: chiara, con le righe di scansione. Va chiamata dentro un `drawLayer` (le righe e
    /// chi passa davanti tolgono quello che c'è sotto). Falso: questa icona non ha il disegno vivo.
    static func disegna(_ g: GraphicsContext, _ nome: String, in r: CGRect, t: Double, tinta: Color, righe: Bool = true) -> Bool {
        guard let p = parti(nome) else { return false }
        var q = g
        q.translateBy(x: r.minX, y: r.minY)
        q.scaleBy(x: r.width / 30, y: r.height / 30)
        anima(PennaViva(g: q, parti: p, tinta: tinta), nome, max(0, t))
        if righe {
            var strisce = Path()
            for i in 0..<15 { strisce.addRect(CGRect(x: 0, y: Double(i) * 2.045, width: 30, height: 0.59)) }
            var v = q
            v.blendMode = .destinationOut
            v.fill(strisce, with: .color(.black.opacity(0.5)))
        }
        return true
    }

    private static func anima(_ x: PennaViva, _ nome: String, _ t: Double) {
        switch nome {
        case "Diario": diario(x, t)
        case "Confidente": confidente(x, t)
        case "Vitals": vitals(x, t)
        case "Sonno": sonno(x, t)
        case "Cuore": cuore(x, t)
        case "Trainer": trainer(x, t)
        case "Briefing": briefing(x, t)
        case "Meteo": meteo(x, t)
        case "Email": email(x, t)
        case "Messaggi": messaggi(x, t)
        case "Spesa": spesa(x, t)
        case "Occhi": occhi(x, t)
        case "Cucina": cucina(x, t)
        case "Scanner": scanner(x, t)
        case "Shazam": shazam(x, t)
        case "Foto": foto(x, t)
        case "Ricordi": ricordi(x, t)
        case "Interprete": interprete(x, t)
        case "Browser": browser(x, t)
        case "Serata": serata(x, t)
        case "Telefono": telefono(x, t)
        case "LiDAR": lidar(x, t)
        case "Sentinella": sentinella(x, t)
        case "Profiler": profiler(x, t)
        case "Wiretap": wiretap(x, t)
        case "Satellite": satellite(x, t)
        case "Bea": bea(x, t)
        default: for i in x.parti.indices { x.parte(i) }
        }
    }

    // il diario si scrive, riga per riga
    private static func diario(_ x: PennaViva, _ t: Double) {
        x.parte(0)
        let p = fase(t, 2.3), via = 1 - ss((p - 0.86) / 0.13)
        let righe: [(Double, Double)] = [(10.4, 5.6), (12.9, 4.2), (15.4, 5)]
        for (i, r) in righe.enumerated() {
            let k = ss((p - 0.05 - Double(i) * 0.19) / 0.2)
            if k > 0 { x.tratto([(13.7, r.0), (13.7 + r.1 * k, r.0)], a: via, w: 1.05) }
        }
    }

    // due che parlano: uno, poi l'altro, e la voce arriva
    private static func confidente(_ x: PennaViva, _ t: Double) {
        let p = fase(t, 1.7), av = ss(t / 0.2)
        let b: Double = p < 0.42 ? abs(sin(p / 0.42 * due)) : 0
        let f: Double = p > 0.46 && p < 0.9 ? abs(sin((p - 0.46) / 0.44 * due)) : 0
        x.parte(0)
        x.parte(3, dy: -0.75 * b)
        x.parte(1)
        x.parte(4, dy: -0.75 * f)
        for (j, i) in [5, 2].enumerated() {
            let o = Double(j) * 0.12, w = colpo(p, 0.6 + o, 0.1) + colpo(p, 0.82 + o, 0.1)
            x.parte(i, dx: 0.5 * w * av, a: mix(1, 0.22 + 0.78 * lim(w), av))
        }
    }

    // il tracciato: il battito passa e lascia la scia
    private static func vitals(_ x: PennaViva, _ t: Double) {
        let av = ss(t / 0.22), h = 6 + fase(t, 1.25) * 25
        x.corre(0, 7.4, 22.6) { X in
            let d = h - X, scia: Double = d >= 0 ? exp(-d / 5.5) : 0
            return mix(1, 0.2 + 0.8 * scia, av)
        }
    }

    // il letto respira, le zeta salgono
    private static func sonno(_ x: PennaViva, _ t: Double) {
        let av = ss(t / 0.4)
        x.parte(0, sx: 1, sy: 1 + 0.022 * sin(t * 2.4) * av, cy: 21)
        for i in 0..<3 {
            let q0 = t / 2.3 - Double(i) * 0.34
            guard q0 >= 0 else { continue }
            let q = resto(q0), s = 0.65 + 1.05 * q, X = 19.4 + 4.4 * q + 0.5 * sin(q * 7), Y = 8 - 6.2 * q
            x.tratto([(X - s, Y - s), (X + s, Y - s), (X - s, Y + s), (X + s, Y + s)], a: min(1, q * 7) * (1 - ss((q - 0.6) / 0.4)), w: 0.85)
        }
    }

    // due battiti veri, e l'onda che parte
    private static func cuore(_ x: PennaViva, _ t: Double) {
        let p = fase(t, 1.05), s = 1 + 0.14 * colpo(p, 0.12, 0.055) + 0.08 * colpo(p, 0.33, 0.065), q = (p - 0.12) / 0.7
        if q > 0, q < 1 { x.parte(0, s: 1 + 0.5 * ss(q), cy: 14.6, a: 0.42 * (1 - q) * (1 - q)) }
        x.parte(0, s: s, cy: 14.6)
    }

    // la gamba sale e scende, la testa la segue
    private static func trainer(_ x: PennaViva, _ t: Double) {
        let g = 0.5 - 0.5 * cos(t * due / 1.5)
        x.parte(0)
        x.parte(1, r: -0.95 * g, cx: 17.5, cy: 18.9)
        x.parte(2, dx: 0.5 * g, dy: -1.3 * g)
    }

    // l'alba: il sole scende, risale dall'orizzonte e i raggi si aprono
    private static func briefing(_ x: PennaViva, _ t: Double) {
        let p = fase(t, 2.5), k = p < 0.13 ? 1 - ss(p / 0.13) : ss((p - 0.14) / 0.3)
        x.dentro(quadro(0, 19.25, 30, 12)).parte(0)
        x.dentro(quadro(0, 0, 30, 19.25)).parte(0, dy: 6.4 * (1 - k))
        let versi: [Double] = [-Double.pi, -2.36, -Double.pi / 2, -0.78, 0]
        for (j, i) in [1, 4, 5, 3, 2].enumerated() {
            let o = Double(j) * 0.045, q = p < 0.13 ? 1 - ss(p / 0.07) : ss((p - 0.36 - o) / 0.1)
            let f = -1.6 * (1 - q) + 0.5 * colpo(p, 0.48 + o, 0.05)
            x.parte(i, dx: cos(versi[j]) * f, dy: sin(versi[j]) * f, a: q)
        }
    }

    // i raggi girano attorno al sole, la nuvola va e piove
    private static func meteo(_ x: PennaViva, _ t: Double) {
        let av = ss(t / 0.3), dx = 0.55 * sin(t * due / 2.6) * av
        x.parte(0, dx: dx)
        for (j, i) in [3, 5, 4, 2, 1].enumerated() {
            let luce = 0.5 + 0.5 * cos(due * (t * 0.85 - Double(j) / 5))
            x.parte(i, dx: dx, a: mix(1, 0.22 + 0.78 * luce, av))
        }
        for i in 0..<3 {
            let q0 = t * 1.25 - Double(i) * 0.37 - 0.1
            guard q0 >= 0 else { continue }
            let q = resto(q0), X = 8.6 + Double(i) * 3.7 + dx - 0.8 * q, Y = 23.6 + 3.6 * q
            x.tratto([(X, Y), (X - 0.5, Y + 1.7)], a: gobba(q), w: 0.95)
        }
    }

    // la busta si apre, esce la lettera, le righe si scrivono, il pallino sparisce; rientra, si chiude, e ne arriva un'altra
    private static func email(_ x0: PennaViva, _ t: Double) {
        let k = ss(t / 0.1), p = fase(t, 2.7)
        let ap = ss((p - 0.05) / 0.13) * (1 - ss((p - 0.72) / 0.12)), su = ss((p - 0.15) / 0.2) * (1 - ss((p - 0.58) / 0.16))
        let letta = 1 - ss((p - 0.24) / 0.07) + ss((p - 0.86) / 0.05), q = (p - 0.88) / 0.12, molla = 1 + 0.4 * colpo(p, 0.93, 0.035)
        if k < 1 {
            x0.parte(0, a: 1 - k)
            x0.parte(1, a: 1 - k)
            if k <= 0 { return }
        }
        let x = x0.velata(k), y = 17 - 13.2 * ap
        x.tratto([(6.9, 11.1), (14.75, y), (22.6, 11.1)], w: 1.2)
        if su > 0.01 {
            let Y = 13.4 - 8.6 * su
            var bocca = Path()
            let punti: [(Double, Double)] = [(0, 0), (30, 0), (30, 11.1), (22.6, 11.1), (14.75, 17), (6.9, 11.1), (0, 11.1)]
            for (i, c) in punti.enumerated() {
                if i == 0 { bocca.move(to: CGPoint(x: c.0, y: c.1)) } else { bocca.addLine(to: CGPoint(x: c.0, y: c.1)) }
            }
            bocca.closeSubpath()
            let z = x.dentro(bocca), foglio = quadro(9, Y, 11.5, 14, 1)
            z.via(foglio)
            z.linea(foglio, w: 1.1)
            let righe: [(Double, Double)] = [(2.7, 7), (4.9, 7), (7.1, 4.4)]
            for (i, r) in righe.enumerated() where p > 0.3 + Double(i) * 0.06 {
                z.tratto([(11.3, Y + r.0), (11.3 + r.1 * ss((p - 0.3 - Double(i) * 0.06) / 0.1), Y + r.0)], w: 0.95)
            }
        }
        x.tratto([(6.9, 11.1), (14.75, 17), (22.6, 11.1)], w: 1.2)
        x.tratto([(7.1, 21.6), (12.4, 15.5)], w: 1.15)
        x.tratto([(22.4, 21.6), (17.1, 15.5)], w: 1.15)
        var busta = Path()
        busta.move(to: CGPoint(x: 6.4, y: 12))
        busta.addLine(to: CGPoint(x: 6.4, y: 20.8))
        busta.addQuadCurve(to: CGPoint(x: 7.6, y: 22), control: CGPoint(x: 6.4, y: 22))
        busta.addLine(to: CGPoint(x: 21.9, y: 22))
        busta.addQuadCurve(to: CGPoint(x: 23.1, y: 20.8), control: CGPoint(x: 23.1, y: 22))
        busta.addLine(to: CGPoint(x: 23.1, y: 14.9))
        x.linea(busta, w: 1.25)
        if letta < 1 { x.tratto([(23.1, 14.9), (23.1, 11.6)], a: 1 - letta, w: 1.25) }
        x.tratto([(6.4, 12), (6.4, 11.4), (7.2, 10.5), (19.3, 10.5)], a: 1 - ap, w: 1.25)
        if letta < 1 { x.tratto([(19.3, 10.5), (22.4, 10.5), (23.1, 11.4)], a: (1 - ap) * (1 - letta), w: 1.25) }
        if letta > 0.01 {
            x.via(tondo(23.1, 11.1, 3.35 * min(1, letta)))
            x.pieno(tondo(23.1, 11.1, 2.45 * letta * molla))
        }
        if q > 0, q < 1 { x0.giro(23.1, 11.1, 2.6 + 4 * ss(q), a: 0.8 * (1 - q), w: 0.8) }
    }

    // uno parte, uno arriva
    private static func messaggi(_ x: PennaViva, _ t: Double) {
        let p = fase(t, 1.8), k = ss((p - 0.1) / 0.2), k2 = ss((p - 0.36) / 0.26)
        if k < 1 { x.parte(0, dx: -0.9 * colpo(p, 0.09, 0.05) + 7 * k * k, a: 1 - k) }
        if p > 0.34 { x.parte(0, dx: -7 * (1 - k2), a: k2) }
        let righe: [(Double, Double)] = [(11, 3), (14.8, 4.6), (18.6, 3)]
        for (i, r) in righe.enumerated() {
            let q = (p - 0.12 - Double(i) * 0.03) / 0.28, d = 6.4 + 7 * lim(q)
            x.tratto([(d - r.1 * 0.5, r.0), (d + r.1 * 0.5, r.0)], a: 0.75 * gobba(q), w: 0.9)
        }
    }

    // qualcosa cade nel carrello, e il carrello riparte
    private static func spesa(_ x: PennaViva, _ t: Double) {
        let p = fase(t, 1.9), f = lim((p - 0.04) / 0.24), g = colpo(p, 0.3, 0.045)
        let dx = 1.2 * sin((p - 0.42) * due / 0.5) * gobba((p - 0.42) / 0.5)
        if p > 0.04 {
            let Y = 1.6 + 10.7 * f * f
            x.pieno(quadro(15.2 + dx, Y - 1.7, 3.4, 3.4, 0.7), a: min(1, f * 6) * (1 - ss((p - 0.62) / 0.2)))
        }
        x.parte(2, dx: dx, dy: 0.6 * g)
        x.parte(0, dx: dx)
        x.parte(1, dx: dx)
    }

    // guarda di qua, guarda di là, sbatte le ciglia
    private static func occhi(_ x: PennaViva, _ t: Double) {
        let p = fase(t, 2.3), sin1 = ss((p - 0.05) / 0.09), mezzo = ss((p - 0.3) / 0.11), fine = ss((p - 0.56) / 0.1)
        let v = -2.9 * (sin1 - mezzo) + 2.9 * (mezzo - fine), c = 1 - 0.93 * gobba((p - 0.76) / 0.13)
        x.parte(0, sx: 1, sy: c, cy: 14.75)
        x.parte(1, dx: v, sx: 1, sy: c, cy: 14.75)
    }

    // forchetta e coltello al lavoro
    private static func cucina(_ x: PennaViva, _ t: Double) {
        let c = sin(t * due / 0.95) * ss(t / 0.3)
        x.parte(0, dy: 1.2 * c, r: 0.05 * c, cx: 12.4, cy: 15)
        x.parte(1, dy: -1.2 * c, r: 0.05 * c, cx: 18.3, cy: 15)
    }

    // il raggio legge il codice
    private static func scanner(_ x: PennaViva, _ t: Double) {
        let av = ss(t / 0.2), Y = 15 - 5.4 * cos(t * due / 1.5), e = 0.45 * sin(t * due / 1.5) * av
        let angoli: [(Int, Double, Double)] = [(6, -1, -1), (5, 1, -1), (0, -1, 1), (1, 1, 1)]
        for a in angoli { x.parte(a.0, dx: a.1 * e, dy: a.2 * e) }
        for i in [4, 2, 3] { x.parte(i, a: mix(1, 0.32, av)) }
        if av > 0 {
            let z = x.dentro(quadro(0, Y - 2.1, 30, 4.2))
            for i in [4, 2, 3] { z.parte(i, a: av) }
            x.tratto([(8.2, Y), (21.6, Y)], a: av, w: 0.85)
        }
    }

    // il segno fa un giro e manda l'onda
    private static func shazam(_ x: PennaViva, _ t: Double) {
        let p = fase(t, 1.9), r = due * ss(p / 0.7), q = (p - 0.55) / 0.45
        x.parte(0)
        for i in [1, 2] { x.parte(i, r: r, cx: 15.05, cy: 14.95) }
        if q > 0 { x.giro(15.05, 14.95, 7.4 + 4 * ss(q), a: 0.7 * (1 - q), w: 0.8) }
    }

    // lo scatto: il lampo, e il sole che torna su
    private static func foto(_ x: PennaViva, _ t: Double) {
        let p = fase(t, 2.2), l = colpo(p, 0.1, 0.055), k: Double = p < 0.1 ? 1 : ss((p - 0.24) / 0.28)
        x.parte(0)
        x.dentro(quadro(10.7, 12.3, 12.4, 4.9)).parte(1, dy: 4.4 * (1 - k))
        if l > 0.01 { x.pieno(quadro(10.7, 12.3, 12.4, 9.2), a: 0.92 * l) }
    }

    // il pensiero attraversa il cervello
    private static func ricordi(_ x: PennaViva, _ t: Double) {
        let av = ss(t / 0.22), h = 9 + fase(t, 1.35) * 15
        x.parte(0)
        x.corre(1, 11, 20.6) { X in mix(1, 0.24 + 0.76 * colpo(X, h, 2.5) + 0.5 * colpo(X, h - 2.5, 3), av) }
    }

    // il mondo gira
    private static func interprete(_ x: PennaViva, _ t: Double) {
        let cx = 15.35, cy = 15.1, R = 6.25, L = 13.4, d = resto(t / 3.4) * L
        var bordo = quadro(0, 0, 30, 30)
        bordo.addPath(tondo(cx, cy, R))
        x.dentro(bordo).parte(0)
        let z = x.dentro(tondo(cx, cy, R))
        for o in [d, d - L] {
            let q = z.spostata(o, 0).dentro(tondo(cx, cy, R))
            q.parte(0)
            q.parte(1)
        }
    }

    // i meridiani scorrono
    private static func browser(_ x: PennaViva, _ t: Double) {
        let k = ss(t / 0.16), cx = 15.05, cy = 14.9, R = 6.95
        x.parte(0, a: 1 - k)
        guard k > 0 else { return }
        x.giro(cx, cy, R, a: k, w: 1.2)
        for h in [-3.5, 0, 3.5] {
            let w = (R * R - h * h).squareRoot()
            x.tratto([(cx - w, cy + h), (cx + w, cy + h)], a: k, w: 1.05)
        }
        for i in 0..<4 {
            let f = (resto(Double(i) / 4 + t * 0.42) - 0.5) * .pi, q = R * sin(f)
            let l: [(Double, Double)] = (0...18).map { j in
                let a = -Double.pi / 2 + Double.pi * Double(j) / 18
                return (cx + q * cos(a), cy + R * sin(a))
            }
            x.tratto(l, a: k * (0.35 + 0.65 * cos(f)), w: 1.05)
        }
    }

    // la nota batte, le righe vanno a tempo
    private static func serata(_ x: PennaViva, _ t: Double) {
        let av = ss(t / 0.2), b = fase(t, 0.52)
        let righe: [(Int, Double, Double)] = [(3, 7.1, 0.2), (2, 9.3, 1.4), (1, 6.2, 2.6)]
        for r in righe { x.parte(r.0, sx: mix(1, 0.38 + 0.62 * abs(sin(t * r.1 * 0.62 + r.2)), av), sy: 1, cx: 7.6) }
        x.parte(0, dy: -1.15 * gobba(b) * av, r: 0.07 * sin(t * due / 1.04) * av, cx: 15.6, cy: 20)
    }

    // squilla
    private static func telefono(_ x: PennaViva, _ t: Double) {
        let p = fase(t, 1.55), g = gobba(p / 0.56), r = 0.2 * sin(t * due * 8.5) * g
        x.parte(0, r: r, cx: 14.9, cy: 14.7)
        for (i, q) in [4.3, 7.3].enumerated() {
            x.giro(15.6, 14.2, q, a: lim(gobba((p - 0.05 - Double(i) * 0.1) / 0.5) * 1.2), w: 1.1, da: -1.32, fino: -0.25)
        }
    }

    // il cubo gira nello spazio
    private static func lidar(_ x: PennaViva, _ t: Double) {
        let k = ss(t / 0.16)
        for i in 0..<4 { x.parte(i, a: 1 - k) }
        guard k > 0 else { return }
        let th = Double.pi / 4 + t * 1.15, H = 4.85, c = cos(th), s = sin(th), cf = 0.8165, sf = 0.5774
        let v: [(Double, Double, Double)] = (0..<8).map { i in
            let X = i & 1 != 0 ? H : -H, Y = i & 2 != 0 ? H : -H, Q = i & 4 != 0 ? H : -H
            let u = X * c - Q * s, w = X * s + Q * c, z = Y * sf + w * cf, f = 1 / (1 - z * 0.022 * k)
            return (14.9 + u * f, 14.7 + (Y * cf - w * sf) * f, z)
        }
        for i in 0..<8 {
            for b in [1, 2, 4] where i & b == 0 {
                let a = v[i], q = v[i | b], d = (a.2 + q.2) / 2 / 8.4
                x.tratto([(a.0, a.1), (q.0, q.1)], a: k * (0.62 - 0.38 * d), w: 1.12)
            }
        }
    }

    // il segnale parte dal centro e si allarga
    private static func sentinella(_ x: PennaViva, _ t: Double) {
        let p = fase(t, 1.25), av = ss(t / 0.2)
        x.parte(6, s: 1 + 0.45 * colpo(p, 0.06, 0.08) * av, cx: 15.05, cy: 14.7)
        for (j, coppia) in [[4, 5], [3, 2], [0, 1]].enumerated() {
            let w = colpo(p, 0.2 + Double(j) * 0.19, 0.13)
            for (l, i) in coppia.enumerated() { x.parte(i, dx: (l == 1 ? 1 : -1) * 0.45 * w * av, a: mix(1, 0.2 + 0.8 * w, av)) }
        }
    }

    // il volto letto dal raggio, la scheda che si compila
    private static func profiler(_ x: PennaViva, _ t: Double) {
        let p = fase(t, 2.3), av = ss(t / 0.16), via = 1 - ss((p - 0.9) / 0.1)
        x.parte(0)
        x.parte(4)
        x.parte(2)
        for (j, i) in [5, 3, 1].enumerated() {
            let k = ss((p - 0.16 - Double(j) * 0.17) / 0.19) * via
            x.parte(i, sx: mix(1, k, av), sy: 1, cx: 16.3, a: k > 0.01 || av < 1 ? 1 : 0)
        }
        let Y = 12.4 + 7.4 * ss((p - 0.04) / 0.5)
        x.tratto([(7.2, Y), (14, Y)], a: av * gobba((p - 0.02) / 0.56), w: 0.75)
    }

    // le voci nell'aria, il microfono che le prende
    private static func wiretap(_ x: PennaViva, _ t: Double) {
        let av = ss(t / 0.2)
        let onde: [(Int, Double, Double, Double)] = [(6, 14.1, 5.1, 0), (3, 14.05, 6.7, 1.2), (1, 14.05, 5.7, 2.1), (4, 14.15, 7.4, 0.6), (5, 12.2, 6.1, 2.9)]
        for o in onde { x.parte(o.0, sx: 1, sy: mix(1, 0.3 + 0.75 * abs(sin(t * o.2 * 0.62 + o.3)), av), cy: o.1) }
        x.parte(0)
        x.parte(2, a: mix(1, 0.55 + 0.45 * abs(sin(t * 4.2)), av))
    }

    // si orienta e trasmette
    private static func satellite(_ x: PennaViva, _ t: Double) {
        let av = ss(t / 0.3), p = fase(t, 1.2)
        x.parte(0, r: 0.1 * sin(t * due / 2.4) * av, cx: 13.6, cy: 17)
        for (j, i) in [1, 2].enumerated() {
            let w = colpo(p, 0.25 + Double(j) * 0.22, 0.15)
            x.parte(i, dx: 0.5 * w * av, dy: -0.5 * w * av, a: mix(1, 0.18 + 0.82 * w, av))
        }
    }

    // i due anelli si allontanano e si ritrovano
    private static func bea(_ x: PennaViva, _ t: Double) {
        let p = fase(t, 1.8), d = 1.25 * gobba((p - 0.06) / 0.44), c = colpo(p, 0.53, 0.05), q = (p - 0.5) / 0.4, s = 1 + 0.07 * c
        x.parte(0, dx: -d, dy: d, s: s)
        x.parte(1, dx: d, dy: -d, s: s)
        if q > 0, q < 1 { x.giro(14.9, 14.85, 3 + 8 * ss(q), a: 0.55 * (1 - q), w: 0.7) }
    }
}
