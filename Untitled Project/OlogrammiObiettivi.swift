import Foundation
import SwiftUI

// MARK: - OBIETTIVI · I TRE OLOGRAMMI (15.0 (35), 21 dic 2026) — radarObi, filtroObi e giriOloObi del mockup MARK XV, riportati uguali
// Il signore (21 dic): «in obiettivi manca l'ologramma, i 3 ologrammi come tutte le sezioni… ispirati alla grafica di workshop».
// Stesso motore di tutte le sezioni (Tav, OP, FasciOlo, ManoOlo), come ORBITA · FUCINA · ESPLOSO del Workshop.
// RADAR   gli obiettivi attorno a JARVIS e la lancetta che gira: quelli con una buona nuova vicini al centro, accesi, e quando la
//         lancetta ci passa sopra parte il segnale; gli altri accesi più fuori, gli spenti sul bordo e tratteggiati. L'altezza del
//         gambo è quante buone ha. Toccato uno, il riquadro; toccato di nuovo, si apre la sua pagina.
// FILTRO  l'ultimo giro dell'obiettivo scelto (quello toccato nel RADAR, se no quello con la nuova): quello che ha trovato cade sul
//         setaccio della regola; le buone passano e si posano sotto, accese; le scartate restano sopra e scivolano fuori.
// GIRI    i giri uno sopra l'altro sulla spina (in alto l'ultimo), coi punti delle buone; sopra, tratteggiato, il prossimo.
// Gli id del tocco (il mockup usa scritte): RADAR 1000 + n° dell'obiettivo; FILTRO 2000 + n° della voce; GIRI 3000 + n° del giro.
// Questo file è sia dell'iPhone sia dell'orologio (sul polso: in piccolo, senza scritte, senza dita).

/// Quello che gli ologrammi leggono (una fotografia a ogni disegno) e le azioni del tocco.
struct DatiObiOlo {
    var obiettivi: [Obiettivo]
    var scelto: Int?
    var ora: Date
    var scegli: (Int) -> Void
    var apri: (Int) -> Void

    /// L'obiettivo scelto (dal RADAR), se no quello con una buona nuova, se no il primo acceso, se no il primo.
    var sel: Obiettivo? {
        obiettivi.first(where: { $0.id == scelto }) ?? obiettivi.first(where: { !$0.nuoveBuone.isEmpty })
            ?? obiettivi.first(where: { $0.accesa }) ?? obiettivi.first
    }
}

final class ProveObiettivi {
    private var D: DatiObiOlo?
    private var idsRadar: [Int] = []       // RADAR: l'id dell'obiettivo di ogni punto (nell'ordine dell'ultimo disegno)

    func crea(_ k: Int) {}
    /// 1 gen 2027: come nel Workshop: chiusa la sezione si lascia andare.
    func congeda() { D = nil }

    func disegna(_ k: Int, _ gc: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double, _ M: ManoOlo, _ D: DatiObiOlo, piccolo: Bool) {
        self.D = D
        if M.suTocco == nil { M.suTocco = tocco(k, M) }
        switch k {
        case 1: filtro(&gc, W, H, t, M, D, piccolo)
        case 2: giri(&gc, W, H, t, M, D, piccolo)
        default: radar(&gc, W, H, t, M, D, piccolo)
        }
    }

    /// RADAR: toccato lo sceglie (anche per FILTRO e GIRI), toccato di nuovo lo apre (come `M.suTocco` del mockup).
    private func tocco(_ k: Int, _ M: ManoOlo) -> (Int) -> Bool {
        { [weak self, weak M] id in
            guard k == 0, let self, let M, let D = self.D, id >= 1000, id - 1000 < self.idsRadar.count else { return false }
            let oid = self.idsRadar[id - 1000]
            D.scegli(oid)
            guard M.scelta == id else { return false }
            D.apri(oid)
            M.scelta = nil
            return true
        }
    }

    /// Il mirino dell'icona Obiettivi, di fronte a chi guarda (in punti sullo schermo).
    private static func mirino(_ F: inout FasciOlo, _ g: Int, _ px: Double, _ py: Double, _ s: Double) {
        for i in 0..<16 {
            let a = Double(i) / 16 * OP.due, b = Double(i + 1) / 16 * OP.due
            F.linea(g, px + cos(a) * s, py + sin(a) * s, px + cos(b) * s, py + sin(b) * s)
        }
        for i in 0..<4 {
            let a = Double(i) * 1.5708
            F.linea(g, px + cos(a) * s * 0.55, py + sin(a) * s * 0.55, px + cos(a) * s * 1.45, py + sin(a) * s * 1.45)
        }
    }

    // MARK: RADAR

    private func radar(_ gc: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double, _ M: ManoOlo, _ D: DatiObiOlo, _ piccolo: Bool) {
        let s = Tav.scena(&gc, W, H, t, M, piccolo, OpzioniOlo(al: 0.52, sz: 1.06, su: 0.3, giro: 0.05, rx: 0.32, conoSu: 0.3, conoW: 0.55, conoA: 0.05))
        var F = FasciOlo(6)
        let A = D.obiettivi, n = max(1, A.count), z0 = 0.05, R = s.nasce
        idsRadar = A.map(\.id)
        // il disco: tre anelli, la croce, le tacche dei gradi
        Tav.cerchio(&F, s, R, z0, 2, n: 96); Tav.cerchio(&F, s, R * 0.66, z0, 1, n: 72); Tav.cerchio(&F, s, R * 0.33, z0, 1, n: 48)
        for k in 0..<4 {
            let a = Double(k) * 1.5708
            F.metti(0, s.P(cos(a) * 0.12 * R, sin(a) * 0.12 * R, z0), s.P(cos(a) * R, sin(a) * R, z0))
        }
        if !piccolo {
            for k in 0..<72 {
                let a = Double(k) / 72 * OP.due, l = k % 6 != 0 ? 0.03 : 0.07
                F.metti(k % 6 != 0 ? 0 : 2, s.P(cos(a) * R, sin(a) * R, z0), s.P(cos(a) * (R + l * s.nasce), sin(a) * (R + l * s.nasce), z0))
            }
        }
        // la lancetta che gira, con la scia
        let sw = (t * 1.05).truncatingRemainder(dividingBy: OP.due)
        for k in 0..<12 {
            let a = sw - Double(k) * 0.045
            F.metti(k == 0 ? 5 : k < 3 ? 3 : k < 7 ? 1 : 0, s.P(0, 0, z0), s.P(cos(a) * R, sin(a) * R, z0))
        }
        // JARVIS al centro: tre anelli che salgono
        for k in 0..<3 { Tav.cerchio(&F, s, (0.09 - Double(k) * 0.015) * R, z0 + 0.03 + Double(k) * 0.035, k == 1 ? 4 : 2, n: 24) }
        var punti: [(o: Obiettivo, p: P3, s: Double, nu: Int, bu: Int)] = []
        for (i, o) in A.enumerated() {
            let nu = o.nuoveBuone.count, bu = o.buone.count
            let r = (o.accesa ? (nu > 0 ? 0.42 : 0.74) : 0.93) * R, an = Double(i) / Double(n) * OP.due - 1.2
            let X = cos(an) * r, Y = sin(an) * r
            let h = (0.14 + Double(min(5, bu)) * 0.07) * s.nasce, base = s.P(X, Y, z0), cima = s.P(X, Y, z0 + h), dav = cima.z < 0
            let scelta = M.scelta == 1000 + i, g = scelta ? 5 : !o.accesa ? 1 : nu > 0 ? 5 : dav ? 4 : 3
            if o.accesa {
                F.linea(g - 1, base.x, base.y, cima.x, cima.y)
            } else {
                for q in stride(from: 0, to: 6, by: 2) {
                    let f0 = Double(q) / 6, f1 = Double(q + 1) / 6
                    F.linea(0, base.x + (cima.x - base.x) * f0, base.y + (cima.y - base.y) * f0, base.x + (cima.x - base.x) * f1, base.y + (cima.y - base.y) * f1)
                }
            }
            Tav.cerchio(&F, s, 0.05 * s.nasce, z0, o.accesa ? 2 : 0, n: 16, cx: X, cy: Y)
            let kk = 3.6 / (3.6 + cima.z), lato = (piccolo ? 3.2 : 6.5) * kk * (scelta ? 1.25 : 1)
            if o.accesa {
                Self.mirino(&F, g, cima.x, cima.y, lato)
            } else {
                let pz = 8
                for q in stride(from: 0, to: pz, by: 2) {
                    let a = Double(q) / Double(pz) * OP.due, b = Double(q + 1) / Double(pz) * OP.due
                    F.linea(1, cima.x + cos(a) * lato, cima.y + sin(a) * lato, cima.x + cos(b) * lato, cima.y + sin(b) * lato)
                }
            }
            // la lancetta passa sopra una buona nuova: il segnale si allarga sul disco
            let d = ((sw - an).truncatingRemainder(dividingBy: OP.due) + OP.due).truncatingRemainder(dividingBy: OP.due)
            if nu > 0 && d < 1.3 {
                let u = d / 1.3, ra = lato * (1.2 + u * 3.2)
                gc.stroke(Path(ellipseIn: CGRect(x: base.x - ra, y: base.y - ra * 0.5, width: 2 * ra, height: ra)), with: .color(OP.b(0.85 * (1 - u))), lineWidth: 1)
            }
            if nu > 0 { Tav.alone(&gc, cima.x, cima.y, lato * 2.6, 0.22 + 0.1 * sin(t * 4 + Double(i)), Tav.bianco) }
            if scelta { Tav.alone(&gc, cima.x, cima.y, lato * 3, 0.16, Tav.bianco) }
            punti.append((o, cima, lato, nu, bu))
        }
        Tav.traccia(&gc, F, piccolo)
        let c = s.P(0, 0, z0 + 0.06)
        Tav.alone(&gc, c.x, c.y, s.sz * 0.2, 0.2 + 0.05 * sin(t * 3), Tav.bianco)
        guard !piccolo else { return }
        OP.scritta(&gc, "JARVIS", c.x, c.y + s.sz * 0.2, 6.5, 800, OP.b(0.7))
        for (i, q) in punti.enumerated() { M.zona(q.p.x, q.p.y, max(16, q.s * 2.2), 1000 + i) }
        // i nomi: dal più vicino, mai uno sopra l'altro (lo scelto per primo)
        var presi: [CGRect] = []
        let ordine = punti.indices.sorted { u, v in
            let su = M.scelta == 1000 + u, sv = M.scelta == 1000 + v
            return su != sv ? su : punti[u].p.z < punti[v].p.z
        }
        for i in ordine {
            let q = punti[i], nome = OP.taglia(q.o.nome.uppercased(), 14), w = Double(nome.count) * 4.6 + 6
            let y = q.p.y - q.s * 1.6 - 4
            let box = CGRect(x: q.p.x - w / 2, y: y - 8, width: w, height: 10)
            if presi.contains(where: { $0.intersects(box) }) { continue }
            presi.append(box)
            let col: Color = M.scelta == 1000 + i || q.nu > 0 ? OP.b(0.98) : q.o.accesa ? OP.c(0.85) : OP.c(0.45)
            OP.scritta(&gc, nome, q.p.x, y, 6.5, 800, col)
        }
        let att = A.filter { $0.accesa }.count, nn = A.reduce(0) { $0 + $1.nuoveBuone.count }
        let destra: String = A.isEmpty ? "CREI UN OBIETTIVO QUI SOTTO" : nn > 0 ? "\(nn) \(nn == 1 ? "BUONA NUOVA" : "BUONE NUOVE")" : "NIENTE DI NUOVO"
        Tav.testate(&gc, W, "RADAR · OBIETTIVI", "\(att) \(att == 1 ? "ATTIVO" : "ATTIVI")", destra)
        if let i = Tav.scelta(M, 1000), i < punti.count {
            let q = punti[i], o = q.o
            let stato: String = o.accesa ? "ACCESO · \(o.orario.uppercased())" : "SPENTO"
            let quante: String = "\(q.bu) \(q.bu == 1 ? "BUONA" : "BUONE")" + (q.nu > 0 ? " · \(q.nu) \(q.nu == 1 ? "NUOVA" : "NUOVE")" : "")
            OP.riquadro(&gc, W, H, q.p.x, q.p.y, [o.nome.uppercased(), OP.taglia("CERCA · \(o.cerca.uppercased())", 34),
                                                  o.regolaCorta.isEmpty ? "NESSUNA REGOLA" : o.regolaCorta, stato, quante, "TOCCA ANCORA: SI APRE"],
                        t - M.sceltaT, codice: "OBIETTIVO \(i + 1)/\(A.count)")
        }
    }

    // MARK: FILTRO

    private func filtro(_ gc: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double, _ M: ManoOlo, _ D: DatiObiOlo, _ piccolo: Bool) {
        let sel = D.sel
        let s = Tav.scena(&gc, W, H, t, M, piccolo, OpzioniOlo(al: 0.58, sz: 1.02, su: 0.46, oscilla: 0.4, mano: 0.7, rx: 0.3, conoSu: 0.22, conoW: 0.72, conoA: 0.05))
        var F = FasciOlo(6)
        let w = 0.78, h = 0.42, zS = 0.58 * s.nasce, zB = 0.05
        @discardableResult
        func piastra(_ z: Double, _ g: Int, _ k: Double = 1) -> [P3] {
            let c = [(-w * k, -h * k), (w * k, -h * k), (w * k, h * k), (-w * k, h * k)].map { s.P($0.0, $0.1, z) }
            for j in 0..<4 { F.metti(g, c[j], c[(j + 1) % 4]) }
            return c
        }
        // il fondo, dove si posano le buone, e il setaccio della regola (a griglia fitta, col bordo chiaro)
        piastra(zB, 1, 1.12)
        for i in -3...3 { F.metti(0, s.P(Double(i) / 3 * w * 1.12, -h * 1.12, zB), s.P(Double(i) / 3 * w * 1.12, h * 1.12, zB)) }
        let cs = piastra(zS, 3)
        for i in -7...7 { F.metti(1, s.P(Double(i) / 7 * w, -h, zS), s.P(Double(i) / 7 * w, h, zS)) }
        for j in -3...3 { F.metti(1, s.P(-w, Double(j) / 3 * h, zS), s.P(w, Double(j) / 3 * h, zS)) }
        for (u, v) in [(-w, -h), (w, -h), (w, h), (-w, h)] as [(Double, Double)] { F.metti(0, s.P(u, v, zB), s.P(u, v, zS)) }
        gc.fill(OP.poligono(cs), with: .color(OP.s(0.045)))
        let V: [VoceObiettivo] = sel.map { ob in Array(ob.voci.filter { !$0.via }.prefix(8)) } ?? []
        guard let o = sel, !V.isEmpty else {
            Tav.traccia(&gc, F, piccolo)
            guard !piccolo else { return }
            let sotto: String = sel == nil ? "CREI UN OBIETTIVO QUI SOTTO" : sel?.accesa == true ? "PRIMO GIRO \((sel?.prossimaDetta ?? "").uppercased())" : "SPENTO: NON CERCA"
            Tav.testate(&gc, W, sel.map { "FILTRO · \(OP.taglia($0.nome.uppercased(), 16))" } ?? "FILTRO", sel == nil ? "—" : "IN ATTESA", sotto)
            return
        }
        // il giro si ripete ogni 7 secondi: cade una voce alla volta
        let N = V.count, u0 = t.truncatingRemainder(dividingBy: 7), e = 0.065 * s.nasce
        var pezzi: [(v: VoceObiettivo, si: Bool, p: P3)] = []
        for (i, v) in V.enumerated() {
            let parte = 0.32 * Double(i)
            guard u0 >= parte else { continue }
            let si = o.buona(v), col = N > 1 ? (Double(i) / Double(N - 1) - 0.5) * 1.3 * w : 0, Y = (i % 2 != 0 ? 0.14 : -0.14) * h
            let u = max(0, min(1, (u0 - parte) / 1.0))
            var X = col, z = 1.3 - (1.3 - zS - e) * OP.lis(u), vis = min(1, (u0 - parte) / 0.15 + 0.001), g = si ? (v.nuovaDaVedere ? 5 : 4) : 2
            if u >= 1 {
                let u2 = max(0, min(1, (u0 - parte - 1.0) / 0.9))
                if si {
                    z = zS + e - (zS - zB) * OP.lis(u2)                                          // passa la griglia e si posa sotto
                } else {
                    X = col + (col >= 0 ? 1 : -1) * max(0, 0.9 * w - abs(col)) * OP.lis(u2)     // resta sopra e scivola verso il bordo
                    vis = 1 - u2 * 0.6
                    g = 1
                }
            }
            // il cubetto (lato e) con le sue 12 linee
            let cubo: [(Double, Double, Double)] = [(-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]
            let C = cubo.map { s.P(X + $0.0 * e, Y + $0.1 * e, z + $0.2 * e) }
            let lati: [(Int, Int)] = [(0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4), (0, 4), (1, 5), (2, 6), (3, 7)]
            for (a, b) in lati { F.metti(vis < 0.5 ? max(0, g - 2) : g, C[a], C[b]) }
            let p = s.P(X, Y, z)
            if si && v.nuovaDaVedere && u >= 1 { Tav.alone(&gc, p.x, p.y, s.sz * 0.14, 0.18 + 0.08 * sin(t * 4 + Double(i)), Tav.bianco) }
            if !si && u >= 1 {
                let k = 3.6 / (3.6 + p.z), q = 3.5 * k
                F.linea(1, p.x - q, p.y - q - 9, p.x + q, p.y + q - 9); F.linea(1, p.x + q, p.y - q - 9, p.x - q, p.y + q - 9)
            }
            // la voce che attraversa la griglia: un lampo sul setaccio
            if si && u >= 1 && u0 - parte - 1.0 < 0.25 {
                let m = s.P(X, Y, zS)
                Tav.alone(&gc, m.x, m.y, s.sz * 0.12, 0.35, Tav.bianco)
            }
            pezzi.append((v, si, p))
        }
        Tav.traccia(&gc, F, piccolo)
        guard !piccolo else { return }
        // la regola, scritta accanto al setaccio
        let lr = s.P(w * 1.02, -h, zS)
        OP.scritta(&gc, o.regolaCorta.isEmpty ? "NESSUNA REGOLA" : o.regolaCorta, lr.x + 4, lr.y + 3, 6.5, 800, OP.b(0.85), .leading)
        let lb = s.P(w * 1.14, -h * 1.12, zB)
        OP.scritta(&gc, "BUONE", lb.x + 4, lb.y + 3, 6.5, 800, OP.c(0.7), .leading)
        for q in pezzi { M.zona(q.p.x, q.p.y, 14, 2000 + q.v.indice) }
        let b = o.buone.count, G = o.giriDetti(D.ora)
        Tav.testate(&gc, W, "FILTRO · \(OP.taglia(o.nome.uppercased(), 16))", "\(b)/\(o.voci.count) BUONE",
                    G.first.map { "ULTIMO GIRO \($0.q.uppercased())" } ?? "ULTIMO GIRO")
        if let sc = Tav.scelta(M, 2000), let q = pezzi.first(where: { $0.v.indice == sc }) {
            let numero: String = q.v.v.map { o.num($0).uppercased() + (o.unita == "€" && o.lotti ? " L'UNO" : "") } ?? "—"
            let giudizio: String = q.si ? (q.v.nuovaDaVedere ? "BUONA · NUOVA" : "BUONA") : "SCARTATA · \(o.percheNo(q.v))"
            OP.riquadro(&gc, W, H, q.p.x, q.p.y, [OP.taglia(q.v.n.uppercased(), 28), numero, giudizio, q.v.riga("Fonte")?.uppercased() ?? "FONTE —"],
                        t - M.sceltaT, codice: "VOCE \(sc + 1)/\(o.voci.count)")
        }
    }

    // MARK: GIRI

    private func giri(_ gc: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double, _ M: ManoOlo, _ D: DatiObiOlo, _ piccolo: Bool) {
        let sel = D.sel
        let s = Tav.scena(&gc, W, H, t, M, piccolo, OpzioniOlo(al: 0.4, sz: 0.9, su: 0.3, giro: 0.12, rx: 0.26, conoSu: 0.75, conoW: 0.42, conoA: 0.05))
        var F = FasciOlo(6)
        let G = sel.map { $0.giriDetti(D.ora) } ?? [], n = G.count, dz = 0.15, r = 0.6
        let prossimo = sel?.accesa == true
        let top = Double(n + (prossimo ? 1 : 0)) * dz
        F.metti(1, s.P(0, 0, 0), s.P(0, 0, (top + 0.12) * s.nasce))
        var anelli: [(i: Int, q: String, b: Int, p: P3)] = []
        // dal basso (il più vecchio) all'alto (l'ultimo)
        if let o = sel, n > 0 {
            for i in stride(from: n - 1, through: 0, by: -1) {
                let z = Double(n - i) * dz * s.nasce, giro = G[i], scelto = M.scelta == 3000 + i, g = scelto ? 5 : i == 0 ? 4 : 2
                Tav.cerchio(&F, s, r * s.nasce, z, g, n: 64); Tav.cerchio(&F, s, r * 0.86 * s.nasce, z, i == 0 ? 2 : 0, n: 48)
                // le buone: punti chiari sull'anello; nell'ultimo anche le scartate, spente
                let sc = i == 0 ? o.voci.filter({ !o.buona($0) && !$0.via }).count : 0, tot = giro.b + sc
                for k in 0..<tot {
                    let a = Double(k) / Double(max(1, tot)) * OP.due + t * 0.2
                    let p = s.P(cos(a) * r * s.nasce, sin(a) * r * s.nasce, z), buonaK = k < giro.b
                    let kk = 3.6 / (3.6 + p.z), rr = (piccolo ? 1.2 : 2.4) * kk
                    gc.fill(Path(ellipseIn: CGRect(x: p.x - rr, y: p.y - rr, width: 2 * rr, height: 2 * rr)), with: .color(buonaK ? OP.b(0.95) : OP.c(0.35)))
                    if buonaK { Tav.alone(&gc, p.x, p.y, 6 * kk, 0.25, Tav.bianco) }
                }
                anelli.append((i, giro.q, giro.b, s.P(r * 1.05 * s.nasce, 0, z)))
            }
        }
        // il prossimo, tratteggiato in cima, con la lancetta che aspetta
        var prox: P3?
        if prossimo {
            let z = Double(n + 1) * dz * s.nasce
            for k in stride(from: 0, to: 32, by: 2) {
                let a = Double(k) / 32 * OP.due, b = Double(k + 1) / 32 * OP.due
                F.metti(3, s.P(cos(a) * r * s.nasce, sin(a) * r * s.nasce, z), s.P(cos(b) * r * s.nasce, sin(b) * r * s.nasce, z))
            }
            let a = t * 0.8
            F.metti(4, s.P(0, 0, z), s.P(cos(a) * r * s.nasce, sin(a) * r * s.nasce, z))
            prox = s.P(r * 1.05 * s.nasce, 0, z)
        }
        Tav.traccia(&gc, F, piccolo)
        guard !piccolo else { return }
        guard let o = sel else { Tav.testate(&gc, W, "GIRI", "—", "CREI UN OBIETTIVO QUI SOTTO"); return }
        var presi: [Double] = []
        for a in anelli.sorted(by: { $0.i < $1.i }) {
            let y = a.p.y + 3
            if presi.contains(where: { abs($0 - y) < 8 }) { continue }
            presi.append(y)
            let testo = "\(a.q.uppercased()) · \(a.b > 0 ? "\(a.b) \(a.b == 1 ? "BUONA" : "BUONE")" : "NIENTE")"
            OP.scritta(&gc, testo, a.p.x + 6, y, 6.5, 800, M.scelta == 3000 + a.i || a.i == 0 ? OP.b(0.95) : OP.c(0.6), .leading)
            M.zona(a.p.x - 8, a.p.y, 16, 3000 + a.i)
        }
        if let prox { OP.scritta(&gc, "PROSSIMO · \(o.prossimaDetta.uppercased())", prox.x + 6, prox.y + 3, 6.5, 800, OP.b(0.9), .leading) }
        if n == 0 { OP.scritta(&gc, o.accesa ? "ANCORA NESSUN GIRO" : "SPENTO", W / 2, H * 0.55, 8, 800, OP.c(0.8)) }
        Tav.testate(&gc, W, "GIRI · \(OP.taglia(o.nome.uppercased(), 16))", "\(o.giri) \(o.giri == 1 ? "GIRO" : "GIRI")",
                    "\(dollariObi(o.alMese).uppercased()) AL MESE")
        if let sc = Tav.scelta(M, 3000), let a = anelli.first(where: { $0.i == sc }) {
            let buone: String = a.b > 0 ? "\(a.b) \(a.b == 1 ? "BUONA" : "BUONE")" : "NIENTE DI BUONO"
            let dettaglio: String = a.i == 0 ? "TROVATE \(o.voci.count) · SCARTATE \(o.scartate.count)" : "AVVISO SOLO SE C'È UNA BUONA"
            let costo: String = o.log.indices.contains(a.i) ? dollariObi(o.log[a.i].c) : dollariObi(TestiObiettivi.giro)
            OP.riquadro(&gc, W, H, a.p.x, a.p.y, [a.q.uppercased(), buone, dettaglio, "COSTO ≈ \(costo.uppercased())"],
                        t - M.sceltaT, codice: "GIRO \(a.i + 1)/\(n)")
        }
    }
}

/// I dollari come il mockup (toLocaleString «it-IT», due decimali): «0,05 $», «1,50 $». Anche sul polso (dollariApp sta solo
/// sull'iPhone).
func dollariObi(_ v: Double) -> String {
    (FormatoDollariObi.f.string(from: NSNumber(value: v)) ?? String(format: "%.2f", v)) + " $"
}

/// 16.0 (35) (debug, fluidità): il formato creato una volta sola (GIRI scrive la spesa al mese a ogni fotogramma), come `dollariApp`.
private enum FormatoDollariObi {
    static let f: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 3
        return f
    }()
}
