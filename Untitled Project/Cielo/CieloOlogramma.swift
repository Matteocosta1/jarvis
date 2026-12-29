import Foundation

// MARK: - CIELO · l'ologramma della scheda (29 dic 2026)
// Quello che gira in alto nella scheda a sinistra: la costellazione in tre dimensioni con le distanze vere, la stella accanto al Sole, i pianeti
// (le lune di Giove dove stanno adesso), la Stazione, i razzi. Gli stessi del mockup, riga per riga. Solo geometria: le forme le disegna
// CieloVista con la stessa scheda grafica del cielo.

nonisolated struct OlogrammaAstro {
    static let W = 142.0, H = 92.0
    let d: DatiCielo
    private static let G = Double.pi / 180, DUE = Double.pi * 2
    private static let ciano = SIMD4<Float>(72 / 255, 226 / 255, 232 / 255, 1)
    private static func col(_ a: Double) -> SIMD4<Float> { SIMD4(ciano.x, ciano.y, ciano.z, Float(max(0, min(1, a)))) }
    private static let bianco = SIMD4<Float>(1, 1, 1, 1)

    /// Le figure già pronte (posizioni sul piano e profondità): si calcolano la prima volta.
    private var forme: [Int: (p: [Int: V3], linee: [[Int]])] = [:]
    /// Le lune di Giove: quanto sono spostate (raggi di Giove) e se stanno dietro.
    var lune: [(nome: String, est: Double, dietro: Bool)] = []

    init(dati: DatiCielo) { d = dati }

    /// Le quattro lune di Giove viste da qui adesso (raggi di Giove, est a sinistra come in cielo).
    static func luneDiGiove(_ ms: Double) -> [(nome: String, est: Double, dietro: Bool)] {
        let t = MotoreCielo.tempo(ms), j = Astronomy_JupiterMoons(t), g = Astronomy_GeoVector(BODY_JUPITER, t, ABERRATION)
        guard g.status == ASTRO_SUCCESS else { return [] }
        let F = V3(g.x, g.y, g.z).unitario, e = P2(-F.y, F.x), l = max(1e-9, e.lungo)
        return [("I", j.io), ("E", j.europa), ("G", j.ganymede), ("C", j.callisto)].map { q in
            let m = V3(q.1.x, q.1.y, q.1.z)
            return (nome: q.0, est: -(m.x * e.x + m.y * e.y) / l * 2092.5, dietro: m.scalare(F) > 0)
        }
    }

    /// Disegna l'ologramma di `a`. `t`: i secondi che scorrono; `da`: quanti secondi fa è stato agganciato; `sole`: da che parte sta il Sole
    /// (radianti sullo schermo), per la falce.
    mutating func disegna(_ a: Astro, _ cielo: AdessoCielo, satellite: ChiSatellite?, t: Double, da: Double, sole: Double, calmo: Bool, _ p: inout PennelloCielo) {
        let t = calmo ? 0 : t
        switch a {
        case .costellazione(let k): figura(k, calmo ? 0 : 1.05 * sin(max(0, da - 1.1) * 0.55), &p)
        case .stella(let i): stella(i, t, &p)
        case .satellite(let n):
            if n == Orbita.stazione { casa(t, cinese: false, &p) } else if n == Orbita.tiangong { casa(t, cinese: true, &p) } else { macchina(t, razzo: satellite?.nome.hasPrefix("Razzo") ?? false, &p) }
        case .pianeta(let id):
            guard let c = cielo.corpo(id) else { return }
            pianeta(c, t, sole, &p)
        }
    }

    // MARK: Le sfere

    nonisolated private struct Sfera {
        let R: Double, giro: Double, tilt: Double, c: P2
        func punto(_ la0: Double, _ lo0: Double) -> V3 {
            let la = la0 * G, lo = (lo0 + giro) * G, X = cos(la) * sin(lo), Y = sin(la), Z = cos(la) * cos(lo)
            return V3(c.x + R * X, c.y - R * (Y * cos(tilt) - Z * sin(tilt)), Y * sin(tilt) + Z * cos(tilt))
        }
    }
    private func linea(_ n: Int, _ a0: Double, _ a1: Double, _ luce: Double, _ w: Double, _ p: inout PennelloCielo, _ fa: (Double) -> V3) {
        var prima: V3?
        for i in 0...n {
            let q = fa(a0 + (a1 - a0) * Double(i) / Double(n))
            if let b = prima { p.riga(P2(b.x, b.y), P2(q.x, q.y), w, Self.col(luce * ((q.z + b.z) / 2 > 0 ? 1 : 0.18))) }
            prima = q
        }
    }
    private func sfera(_ R: Double, _ giro: Double, _ tilt: Double, pieno: Double = 0.22, nuda: Bool = false, x: Double = W / 2, _ p: inout PennelloCielo) -> Sfera {
        let s = Sfera(R: R, giro: giro, tilt: tilt, c: P2(x, Self.H / 2))
        p.disco(s.c, R, Self.col(0.03 + pieno * 0.18))
        p.bagliore(s.c - P2(R * 0.3, R * 0.3), R * 1.15, Self.col(pieno * 0.9))
        if !nuda {
            for la in stride(from: -60.0, through: 60, by: 30) { linea(30, 0, 360, 0.32, 0.8, &p) { s.punto(la, $0) } }
            for lo in stride(from: 0.0, to: 360, by: 30) { linea(14, -90, 90, 0.32, 0.8, &p) { s.punto($0, lo) } }
        }
        p.anello(s.c, R, 1.2, Self.col(0.95))
        return s
    }
    private func cerchio(_ s: Sfera, _ la: Double, _ lo: Double, _ r: Double, _ luce: Double, _ p: inout PennelloCielo, _ w: Double = 1.2) {
        linea(20, 0, Self.DUE, luce, w, &p) { s.punto(la + r * sin($0), lo + r * cos($0) / max(0.3, cos(la * Self.G))) }
    }
    private func falce(_ R: Double, _ fase: Double, _ sole: Double, _ luce: Double, _ p: inout PennelloCielo) {
        p.luna(P2(Self.W / 2, Self.H / 2), R, fase: fase, angolo: sole, Self.col(luce), scuro: 0)
    }

    private static let mari: [V3] = [V3(33, -16, 17), V3(28, 17, 10), V3(9, 31, 13), V3(17, 59, 7), V3(-8, 51, 11), V3(-15, 35, 6), V3(-21, -17, 10), V3(-24, -39, 6),
                                     V3(18, -57, 17), V3(-43, -11, 3), V3(10, -20, 3), V3(51, -9, 3), V3(8, -38, 2.4), V3(-58, -14, 4)]

    private func pianeta(_ c: CorpoCielo, _ t: Double, _ sole: Double, _ p: inout PennelloCielo) {
        let X = Self.W / 2, Y = Self.H / 2
        switch c.id {
        case .luna:
            let s = sfera(37, 6 * sin(t * 0.5), 0.06, pieno: 0.08, nuda: true, &p)
            for m in Self.mari { cerchio(s, m.x, m.y, m.z, m.z > 5 ? 0.5 : 0.85, &p, 0.9) }
            falce(37, c.fase, sole, 0.26, &p)
        case .sole:
            let s = sfera(24, t * 14, 0.12, pieno: 0.5, &p)
            for i in 0..<28 {
                let g = Double(i) / 28 * Self.DUE, l = 5 + 4 * abs(sin(t * 1.4 + Double(i) * 1.9)), u = P2(cos(g), sin(g))
                p.riga(P2(X, Y) + u * 28, P2(X, Y) + u * (28 + l), 1.2, Self.col(0.55))
            }
            cerchio(s, 14, 30, 5, 1, &p); cerchio(s, -18, 150, 7, 1, &p)
        case .saturno:
            let e = max(0.1, abs(sin((c.anelli == 0 ? 4 : c.anelli) * Self.G))), anelli = [V3(29, 2.2, 0.5), V3(35, 4.2, 0.8), V3(41.5, 1.8, 0.55)]
            for q in anelli { p.orbita(P2(X, Y), q.x * 1.45, schiacciata: e, angolo: -0.18, q.y, davanti: false, Self.col(q.z * 0.45)) }
            let s = sfera(19, t * 26, 0.1, pieno: 0.3, nuda: true, &p)
            for la in [-44.0, -20, 0, 20, 44] { linea(30, 0, 360, 0.55, 0.8, &p) { s.punto(la, $0) } }
            for q in anelli { p.orbita(P2(X, Y), q.x * 1.45, schiacciata: e, angolo: -0.18, q.y, davanti: true, Self.col(q.z)) }
        case .giove:
            let s = sfera(27, t * 30, 0.06, pieno: 0.26, nuda: true, &p)
            for (la, w) in [(-52.0, 0.4), (-34, 0.6), (-17, 1), (-8, 0.8), (7, 0.8), (16, 1), (32, 0.6), (50, 0.4)] {
                linea(44, 0, 360, w * 0.8, 1, &p) { s.punto(la + 1.2 * sin(($0 * 6 + t * 40) * Self.G), $0) }
            }
            cerchio(s, -22, 60, 8, 1, &p)
            for l in lune {
                let q = abs(l.est)
                if q < 1, l.dietro { continue }
                let x = X + (l.est < 0 ? -1 : 1) * (q < 1 ? q * 27 : 27 + 38 * pow((q - 1) / 26, 0.62))
                p.disco(P2(x, Y), 1.7, Self.bianco)
                p.scritta(l.nome, x, Y - 8.5, .piccola, Self.col(1), dove: 0.5)
            }
        default:
            let marte = c.id == .marte, s = sfera(32, t * (marte ? 20 : 8), marte ? 0.43 : 0.05, pieno: 0.1, &p)
            if marte {
                cerchio(s, 84, 0, 9, 1, &p); cerchio(s, 18, -134, 9, 0.9, &p)
                linea(20, 0, 1, 1, 1.2, &p) { s.punto(-10 + 3 * sin($0 * 9), -95 + $0 * 55) }
            }
            if c.fase < 0.97 { falce(32, c.fase, sole, 0.28, &p) }
        }
    }

    // MARK: La costellazione in tre dimensioni: di fronte è la figura; girata, non è più lei

    private mutating func forma(_ k: Int) -> (p: [Int: V3], linee: [[Int]]) {
        if let f = forme[k] { return f }
        let f = d.figure[k], F = f.mezzo, l = max(1e-6, P2(F.x, F.y).lungo), E = V3(-F.y / l, F.x / l, 0)
        let N = V3(F.y * E.z - F.z * E.y, F.z * E.x - F.x * E.z, F.x * E.y - F.y * E.x)
        let ld = f.stelle.filter { d.anni[$0] > 0 }.map { log(d.anni[$0]) }.sorted(), med = ld.isEmpty ? 5 : ld[ld.count / 2]
        var q: [Int: V3] = [:], a = 1e9, b = 1e9, c = -1e9, e = -1e9
        for i in f.stelle {
            let v = d.dir[i], z = v.scalare(F)
            guard z > 0.05 else { continue }
            let X = -v.scalare(E) / z, Y = v.scalare(N) / z
            q[i] = V3(X, Y, d.anni[i] > 0 ? log(d.anni[i]) - med : 0)
            a = min(a, X); b = min(b, Y); c = max(c, X); e = max(e, Y)
        }
        let s = min(116 / max(0.01, c - a), 74 / max(0.01, e - b))
        for (i, v) in q { q[i] = V3((v.x - (a + c) / 2) * s, (v.y - (b + e) / 2) * s, max(-46, min(46, v.z * 24))) }
        let r = (p: q, linee: f.linee.map { $0.filter { q[$0] != nil } })
        forme[k] = r
        return r
    }
    private mutating func figura(_ k: Int, _ g: Double, _ p: inout PennelloCielo) {
        let f = forma(k), ca = cos(g), sa = sin(g), W = Self.W, H = Self.H
        var q: [Int: V3] = [:]
        for (i, v) in f.p { let x = v.x * ca + v.z * sa, z = -v.x * sa + v.z * ca, s = 1 / (1 + z / 260); q[i] = V3(W / 2 + x * s * 0.92, H / 2 - v.y * s * 0.92, z) }
        // il pavimento, per capire che gira
        for i in -2...2 { let x = Double(i); p.riga(P2(W / 2 + x * 26 - 10 * sa, H - 5), P2(W / 2 + x * 20 + 10 * sa, H - 13), 0.6, Self.col(0.16)) }
        p.riga(P2(12, H - 5), P2(W - 12, H - 5), 0.6, Self.col(0.16)); p.riga(P2(24, H - 13), P2(W - 24, H - 13), 0.6, Self.col(0.16))
        for l in f.linee where l.count > 1 { for i in 1..<l.count { if let a = q[l[i - 1]], let b = q[l[i]] { p.riga(P2(a.x, a.y), P2(b.x, b.y), 1, Self.col(0.8), tonda: true) } } }
        for i in d.figure[k].stelle {
            guard let v = q[i] else { continue }
            let r = max(0.9, 2.5 - d.mag[i] * 0.33) * (1 - v.z / 200)
            p.disco(P2(v.x, v.y), r * 2.3, Self.col(0.22)); p.disco(P2(v.x, v.y), r, Self.bianco)
        }
    }

    // MARK: La stella accanto al Sole: le grandezze vere fra loro. Le giganti non ci stanno: si vede il bordo, e il Sole è un punto

    private func fuoco(_ c: P2, _ R: Double, _ t: Double, _ p: inout PennelloCielo) {
        for k in 0..<26 {
            let a = Double(k) / 26 * Self.DUE + t * 0.05, u = P2(cos(a), sin(a)), q = c + u * (R + 2), l = 2 + 3 * abs(sin(t * 1.3 + Double(k) * 2.2))
            if q.x < -4 || q.x > Self.W + 4 || q.y < -4 || q.y > Self.H + 4 { continue }
            p.riga(q, q + u * l, 0.8, Self.col(0.5))
        }
    }
    private func stella(_ i: Int, _ t: Double, _ p: inout PennelloCielo) {
        let g = d.nome[i].flatMap { d.note[$0] }?.soli ?? 0, Y = Self.H / 2
        if g <= 0 { _ = sfera(28, t * 16, 0.2, pieno: 0.4, &p); fuoco(P2(Self.W / 2, Y), 28, t, &p); return }
        if g <= 12 {
            let R = min(34, 9 * pow(g, 0.62)), r = max(1.6, R / g)
            _ = sfera(R, t * 16, 0.2, pieno: 0.4, x: 52, &p)
            fuoco(P2(52, Y), R, t, &p)
            p.disco(P2(122, Y), r, Self.bianco)
            p.scritta("SOLE", 122, Y + r + 8, .piccola, Self.col(0.9), dove: 0.5)
            return
        }
        let R = 120.0
        _ = sfera(R, t * 5, 0.2, pieno: 0.3, x: -46, &p)
        fuoco(P2(-46, Y), R, t, &p)
        p.disco(P2(118, Y), max(0.7, R / g), Self.bianco)
        p.anello(P2(118, Y), 5, 0.8, Self.col(0.9))
        p.scritta("SOLE", 118, Y + 13, .piccola, Self.col(0.9), dove: 0.5)
    }

    // MARK: La Stazione, Tiangong, i razzi, gli altri

    nonisolated private struct Filo {
        let ca: Double, sa: Double
        init(_ g: Double) { ca = cos(g); sa = sin(g) }
        func punto(_ v: V3) -> P2 { let x = v.x * ca + v.z * sa, z = -v.x * sa + v.z * ca; return P2(W / 2 + x, H / 2 - (v.y * 0.92 - z * 0.38)) }
    }
    private func traccia(_ f: Filo, _ l: [V3], _ luce: Double, _ p: inout PennelloCielo) {
        for i in 1..<max(1, l.count) { p.riga(f.punto(l[i - 1]), f.punto(l[i]), 1, Self.col(luce)) }
    }
    private func pannello(_ f: Filo, _ a: Double, _ b: Double, _ z0: Double, _ z1: Double, _ k: Double, _ p: inout PennelloCielo) {
        traccia(f, [V3(a, 0, z0), V3(b, 0, z0), V3(b, 0, z1), V3(a, 0, z1), V3(a, 0, z0)], k, &p)
        traccia(f, [V3((a + b) / 2, 0, z0), V3((a + b) / 2, 0, z1)], k * 0.55, &p)
    }
    private func casa(_ t: Double, cinese: Bool, _ p: inout PennelloCielo) {
        let f = Filo(t * 0.5)
        if cinese {
            for s in [-1.6, 1.6] { traccia(f, [V3(-40, s, 0), V3(40, s, 0)], 0.9, &p); traccia(f, [V3(0, s, 0), V3(0, s, 30)], 0.9, &p) }
            for X in [-40.0, 40] { pannello(f, X - 4, X + 4, 4, 30, 0.75, &p); pannello(f, X - 4, X + 4, -30, -4, 0.75, &p) }
            pannello(f, 5, 27, 22, 30, 0.6, &p); pannello(f, -27, -5, 22, 30, 0.6, &p)
            return
        }
        traccia(f, [V3(-54, 0, 0), V3(54, 0, 0)], 0.9, &p); traccia(f, [V3(0, 0, -24), V3(0, 0, 24)], 0.9, &p); traccia(f, [V3(-9, 0, 9), V3(9, 0, 9)], 0.7, &p)
        for s in [-1.0, 1] { for X in [34.0, 50] { for z in [-1.0, 1] { pannello(f, X * s - 5, X * s + 5, 3 * z, 27 * z, 0.75, &p) } } }
    }
    private func macchina(_ t: Double, razzo: Bool, _ p: inout PennelloCielo) {
        let f = Filo(t * (razzo ? 0.85 : 0.5))
        if razzo {
            for q in [V3(-34, 11, 0.9), V3(-10, 11, 0.45), V3(14, 11, 0.45), V3(28, 11, 0.9), V3(40, 7, 0.8)] {
                traccia(f, (0...18).map { let g = Double($0) / 18 * Self.DUE; return V3(q.x, q.y * cos(g), q.y * sin(g)) }, q.z, &p)
            }
            for i in 0..<6 {
                let g = Double(i) / 6 * Self.DUE, y = cos(g), z = sin(g)
                traccia(f, [V3(-34, 11 * y, 11 * z), V3(28, 11 * y, 11 * z)], 0.5, &p); traccia(f, [V3(28, 4 * y, 4 * z), V3(40, 7 * y, 7 * z)], 0.5, &p)
            }
            return
        }
        for y in [-9.0, 9] { traccia(f, [V3(-9, y, -9), V3(9, y, -9), V3(9, y, 9), V3(-9, y, 9), V3(-9, y, -9)], 0.9, &p) }
        for q in [P2(-9, -9), P2(9, -9), P2(9, 9), P2(-9, 9)] { traccia(f, [V3(q.x, -9, q.y), V3(q.x, 9, q.y)], 0.9, &p) }
        traccia(f, [V3(-14, 0, 0), V3(-9, 0, 0)], 0.6, &p); traccia(f, [V3(9, 0, 0), V3(14, 0, 0)], 0.6, &p)
        for s in [-1.0, 1] { for k in 0..<3 { pannello(f, s * (14 + Double(k) * 13), s * (26 + Double(k) * 13), -8, 8, 0.75, &p) } }
        traccia(f, (0...14).map { let g = Double($0) / 14 * Self.DUE; return V3(6 * cos(g), 15, 6 * sin(g)) }, 0.8, &p)
    }
}
