import Foundation
import SwiftUI

// MARK: - APP · I TRE OLOGRAMMI (15.0 (10), 12 dic 2026) — olo-app.js del mockup MARK XV, riportato uguale sul motore Swift
// Il signore (12 dic): «dove sono i 3 ologrammi come tutte le sezioni… cool… funzionalità». Stessa luce, stesso proiettore, stesso
// tocco delle altre sezioni (Tav, OP, FasciOlo, ManoOlo).
// ORBITA   le sue app attorno a JARVIS: girano col dito; toccata una, il riquadro; toccata di nuovo, si apre. Le app online mandano
//          il fascio verso l'alto, quelle in costruzione sono tratteggiate e si riempiono.
// FUCINA   l'app che JARVIS sta costruendo, a strati come l'armatura sul banco di Tony: CAPISCO, PROGETTO, CODICE, PROVA, PRONTA
//          scendono e si posano uno alla volta. Di notte la luna e l'ora; il tasto ORA la fa costruire subito.
// ESPLOSO  l'app scelta aperta a strati: SCHERMO, DATI, CODICE, RETE; a fianco JARVIS (voce) e Lei (dita) collegati agli stessi dati.
// Gli id del tocco (il mockup usa scritte): ORBITA 1000 + n° della tessera; FUCINA 100 + strato, 900 il tasto ORA;
// ESPLOSO 1 schermo · 2 dati · 3 codice · 4 rete · 5 JARVIS · 6 Lei.

/// Quello che gli ologrammi leggono (una fotografia a ogni disegno) e le azioni del tocco.
struct DatiAppOlo {
    var app: [ProgettoApp]
    var scelta: String?
    var ora: Date
    var scegli: (String) -> Void
    var apri: (String) -> Void
    var costruisciOra: (String) -> Void

    /// L'app scelta (dall'ORBITA o dall'elenco), se no la prima.
    var sel: ProgettoApp? { app.first(where: { $0.id == scelta }) ?? app.first }
}

final class ProveApp {
    private var D: DatiAppOlo?
    private var tessere: [String] = []        // ORBITA: l'id dell'app di ogni tessera (nell'ordine dell'ultimo disegno)
    private var inFucina: String?             // FUCINA: l'app sul banco
    private static let idOra = 900
    private static let passi: [(String, String)] = [("CAPISCO", "LA RICHIESTA, IN PAROLE SUE"), ("PROGETTO", "SCHERMATE E DATI"),
                                                    ("CODICE", "KIT JARVIS · HTML · JS"), ("PROVA", "JARVIS LA APRE E LA CONTROLLA"),
                                                    ("PRONTA", "NEL WORKSHOP")]          // 15.0 (16): la sezione si chiama Workshop

    func crea(_ k: Int) {}

    func disegna(_ k: Int, _ gc: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double, _ M: ManoOlo, _ D: DatiAppOlo, piccolo: Bool) {
        self.D = D
        if M.suTocco == nil { M.suTocco = tocco(k, M) }
        switch k {
        case 1: fucina(&gc, W, H, t, M, D, piccolo)
        case 2: esploso(&gc, W, H, t, M, D, piccolo)
        default: orbita(&gc, W, H, t, M, D, piccolo)
        }
    }

    /// Le azioni del tocco (prima del riquadro), come `M.suTocco` del mockup.
    private func tocco(_ k: Int, _ M: ManoOlo) -> (Int) -> Bool {
        { [weak self, weak M] id in
            guard let self, let M, let D = self.D else { return false }
            switch k {
            case 1:   // FUCINA: il tasto ORA
                guard id == ProveApp.idOra, let a = self.inFucina else { return false }
                D.costruisciOra(a)
                return true
            case 2:   // ESPLOSO: lo schermo toccato di nuovo apre l'app
                guard id == 1, M.scelta == 1 else { return false }
                if let a = D.sel { D.apri(a.id) }
                M.scelta = nil
                return true
            default:  // ORBITA: toccata la sceglie (anche per l'ESPLOSO), toccata di nuovo la apre
                guard id >= 1000, id - 1000 < self.tessere.count else { return false }
                let aid = self.tessere[id - 1000]
                D.scegli(aid)
                guard M.scelta == id else { return false }
                D.apri(aid)
                M.scelta = nil
                return true
            }
        }
    }

    // MARK: gli attrezzi

    /// Il disegno del tipo dentro una tessera (in punti sullo schermo): centro u, v, misura s.
    private static func segno(_ F: inout FasciOlo, _ g: Int, _ tipo: String, _ u: Double, _ v: Double, _ s: Double) {
        func L(_ a: Double, _ b: Double, _ c: Double, _ d: Double) { F.linea(g, u + a * s, v + b * s, u + c * s, v + d * s) }
        func cerchio(_ cx: Double, _ cy: Double, _ r: Double, _ n: Int = 14, ry: Double? = nil) {
            let rr = ry ?? r
            for i in 0..<n {
                let a = Double(i) / Double(n) * OP.due, b = Double(i + 1) / Double(n) * OP.due
                L(cx + cos(a) * r, cy + sin(a) * rr, cx + cos(b) * r, cy + sin(b) * rr)
            }
        }
        switch tipo {
        case "APP":
            for (a, b) in [(-0.38, -0.38), (0.06, -0.38), (-0.38, 0.06), (0.06, 0.06)] as [(Double, Double)] {
                L(a, b, a + 0.32, b); L(a + 0.32, b, a + 0.32, b + 0.32); L(a + 0.32, b + 0.32, a, b + 0.32); L(a, b + 0.32, a, b)
            }
        case "SITO":
            cerchio(0, 0, 0.4); cerchio(0, 0, 0.16, 12, ry: 0.4); L(-0.4, 0, 0.4, 0)
        case "NEGOZIO":
            L(-0.34, -0.1, 0.34, -0.1); L(0.34, -0.1, 0.28, 0.4); L(0.28, 0.4, -0.28, 0.4); L(-0.28, 0.4, -0.34, -0.1)
            for i in 0..<6 {
                let a = Double.pi + Double(i) / 6 * Double.pi, b = Double.pi + Double(i + 1) / 6 * Double.pi
                L(cos(a) * 0.17, -0.1 + sin(a) * 0.26, cos(b) * 0.17, -0.1 + sin(b) * 0.26)
            }
        case "PORTFOLIO":
            L(-0.4, -0.3, 0.4, -0.3); L(0.4, -0.3, 0.4, 0.3); L(0.4, 0.3, -0.4, 0.3); L(-0.4, 0.3, -0.4, -0.3)
            L(-0.32, 0.22, -0.08, -0.06); L(-0.08, -0.06, 0.08, 0.1); L(0.08, 0.1, 0.18, 0.0); L(0.18, 0.0, 0.32, 0.22)
        default:   // PROGRAMMA
            L(-0.12, -0.28, -0.38, 0); L(-0.38, 0, -0.12, 0.28); L(0.12, -0.28, 0.38, 0); L(0.38, 0, 0.12, 0.28); L(0.06, -0.34, -0.06, 0.34)
        }
    }

    /// Il riassunto di un'app per i riquadri (una riga per cosa).
    private static func righe(_ a: ProgettoApp, _ ora: Date) -> [String] {
        let st = a.inCostruzione ? "IN COSTRUZIONE · \(a.pctOra(ora))%" : a.inAttesa ? "STANOTTE · PRONTA ALLE 7:00"
            : a.inErrore ? "NON FINITA · TOCCHI ORA" : a.online != nil ? "ONLINE" : "USATA \(a.quando.uppercased())"
        return [a.nome.uppercased(), "\(a.tipo) · V\(max(1, a.versione))\(a.kit ? " · KIT JARVIS" : "")", st,
                a.pronta ? "TOCCA ANCORA: SI APRE" : "LE DICO IO QUANDO È PRONTA"]
    }

    private static func vetro(_ gc: inout GraphicsContext, _ c: [P3], _ a: Double) {
        var p = Path()
        for (j, q) in c.enumerated() { if j == 0 { p.move(to: CGPoint(x: q.x, y: q.y)) } else { p.addLine(to: CGPoint(x: q.x, y: q.y)) } }
        p.closeSubpath()
        gc.fill(p, with: .color(OP.s(a)))
    }

    /// Il fascio verso l'alto (online), che sfuma.
    private static func fascio(_ gc: inout GraphicsContext, _ x: Double, _ y0: Double, _ alto: Double, _ a: Double, _ w: Double) {
        var l = Path()
        l.move(to: CGPoint(x: x, y: y0)); l.addLine(to: CGPoint(x: x, y: y0 - alto))
        gc.stroke(l, with: .linearGradient(Gradient(colors: [OP.c(a), OP.c(0)]), startPoint: CGPoint(x: x, y: y0), endPoint: CGPoint(x: x, y: y0 - alto)), lineWidth: w)
    }

    // MARK: ORBITA

    private func orbita(_ gc: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double, _ M: ManoOlo, _ D: DatiAppOlo, _ piccolo: Bool) {
        let s = Tav.scena(&gc, W, H, t, M, piccolo, OpzioniOlo(al: 0.42, sz: 1.02, su: 0.56, giro: 0.08, rx: 0.3, conoSu: 0.75, conoW: 0.42, conoA: 0.06))
        var F = FasciOlo(6)
        let A = D.app, n = max(1, A.count), zc = 0.4, R = 0.98
        // JARVIS al centro: la sfera di meridiani che gira, l'anello equatoriale
        for k in 0..<5 {
            var q: P3?
            for st in 0...36 {
                let a = Double(st) / 36 * OP.due, b = Double(k) * 0.628 + t * 0.5, r = 0.19 * s.nasce
                let p = s.P(cos(a) * r * cos(b), cos(a) * r * sin(b), zc + sin(a) * r)
                if let q { F.metti(k > 0 ? 1 : 3, q, p) }
                q = p
            }
        }
        Tav.cerchio(&F, s, 0.19 * s.nasce, zc, 3, n: 40); Tav.cerchio(&F, s, 0.27, zc, 1, n: 40)
        // le orbite e la colonna di luce dal proiettore al nucleo
        Tav.cerchio(&F, s, R * s.nasce, zc, 1, n: 96); Tav.cerchio(&F, s, R * 0.64 * s.nasce, zc, 0, n: 64)
        F.metti(1, s.P(0, 0, 0), s.P(0, 0, zc - 0.19))
        // con tante app due anelli (dentro e fuori, sfalsati) e tessere più piccole, così non si accavallano
        let due = n > 9, perGiro = due ? (n + 1) / 2 : n, fs = min(1, (9 / Double(n)).squareRoot())
        if due { Tav.cerchio(&F, s, R * 0.68 * s.nasce, zc + 0.05, 0, n: 72) }
        let centro = s.P(0, 0, zc)
        var tess: [(a: ProgettoApp, p: P3, dav: Bool, s: Double, y1: Double)] = []
        tessere = A.map(\.id)
        for (i, a) in A.enumerated() {
            let anello = due ? i % 2 : 0, j = due ? i / 2 : i, rr = (anello == 1 ? R * 0.68 : R) * s.nasce
            let an = (Double(j) + Double(anello) * 0.5) / Double(perGiro) * OP.due - 1.5708 + t * 0.06
            let p = s.P(cos(an) * rr, sin(an) * rr, zc + Double(anello) * 0.05 + 0.03 * sin(t * 1.4 + Double(i)))
            let dav = p.z < 0, kk = 3.6 / (3.6 + p.z), lato = (piccolo ? 7 : 15) * fs * kk * (dav ? 1.08 : 0.9)
            let scelta = M.scelta == 1000 + i, g = scelta ? 5 : dav ? 4 : 2
            F.linea(dav ? 1 : 0, centro.x, centro.y, p.x, p.y)                 // il filo verso JARVIS
            // la tessera: tratteggiata se in costruzione (o stanotte), con la sua barra
            let cant = !a.pronta
            let x0 = p.x - lato, y0 = p.y - lato * 0.78, x1 = p.x + lato, y1 = p.y + lato * 0.78
            if cant {
                let pz = 8
                for q in stride(from: 0, to: pz, by: 2) {
                    let f0 = Double(q) / Double(pz), f1 = Double(q + 1) / Double(pz)
                    F.linea(g - 1, x0 + (x1 - x0) * f0, y0, x0 + (x1 - x0) * f1, y0); F.linea(g - 1, x0 + (x1 - x0) * f0, y1, x0 + (x1 - x0) * f1, y1)
                    F.linea(g - 1, x0, y0 + (y1 - y0) * f0, x0, y0 + (y1 - y0) * f1); F.linea(g - 1, x1, y0 + (y1 - y0) * f0, x1, y0 + (y1 - y0) * f1)
                }
            } else {
                F.linea(g, x0, y0, x1, y0); F.linea(g, x1, y0, x1, y1); F.linea(g, x1, y1, x0, y1); F.linea(g, x0, y1, x0, y0)
            }
            gc.fill(Path(CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)), with: .color(OP.s((dav ? 0.07 : 0.03) + (scelta ? 0.06 : 0))))
            if a.inCostruzione {
                gc.fill(Path(CGRect(x: x0, y: y1 - 2, width: (x1 - x0) * Double(a.pctOra(D.ora)) / 100, height: 2)), with: .color(OP.c(0.85)))
            }
            Self.segno(&F, g - 1, a.tipo, p.x, p.y - (cant ? 2 : 0), lato * 0.95)
            if a.inAttesa { gc.stroke(Tav.arco(x1 - 4, y0 + 4, 3, 0.5, 4.6), with: .color(OP.b(0.8)), lineWidth: 1) }
            // online: il fascio verso l'alto, come un segnale che esce
            if a.online != nil {
                Self.fascio(&gc, p.x, y0, 34 * kk, dav ? 0.45 : 0.2, 2.4)
                let u = (t * 0.9 + Double(i) * 0.3).truncatingRemainder(dividingBy: 1)
                Tav.alone(&gc, p.x, y0 - 34 * kk * u, 4, 0.7 * (1 - u), Tav.bianco)
            }
            if scelta { Tav.alone(&gc, p.x, p.y, lato * 2.2, 0.18, Tav.bianco) }
            tess.append((a, p, dav, lato, y1))
        }
        Tav.traccia(&gc, F, piccolo)
        Tav.alone(&gc, centro.x, centro.y, s.sz * 0.32, 0.22 + 0.06 * sin(t * 3), Tav.bianco)
        guard !piccolo else { return }
        OP.scritta(&gc, "JARVIS", centro.x, centro.y + s.sz * 0.36, 6.5, 800, OP.b(0.75))
        for (i, q) in tess.enumerated() { M.zona(q.p.x, q.p.y, max(16, q.s * 1.3), 1000 + i) }
        // i nomi: solo davanti (o la scelta), dal più vicino, e mai uno sopra l'altro
        var presi: [CGRect] = []
        let ordine = tess.indices.filter { tess[$0].dav || M.scelta == 1000 + $0 }
            .sorted { u, v in
                let su = M.scelta == 1000 + u, sv = M.scelta == 1000 + v
                return su != sv ? su : tess[u].p.z < tess[v].p.z
            }
        for i in ordine {
            let q = tess[i], nome = OP.taglia(q.a.nome.uppercased(), 14), w = Double(nome.count) * 4.6 + 6
            let box = CGRect(x: q.p.x - w / 2, y: q.y1 + 3, width: w, height: 11)
            if presi.contains(where: { $0.intersects(box) }) { continue }
            presi.append(box)
            OP.scritta(&gc, nome, q.p.x, q.y1 + 10, 6.5, 800, M.scelta == 1000 + i ? OP.b(0.98) : OP.c(0.85))
        }
        let on = A.filter({ $0.online != nil }).count
        let cantieri = A.filter({ $0.inCostruzione || $0.inAttesa }).count
        Tav.testate(&gc, W, "ORBITA · WORKSHOP", "\(A.count) PROGETTI", "\(on) ONLINE\(cantieri > 0 ? " · \(cantieri) IN COSTRUZIONE" : "")")
        if let i = Tav.scelta(M, 1000), i < tess.count {
            OP.riquadro(&gc, W, H, tess[i].p.x, tess[i].p.y, Self.righe(tess[i].a, D.ora), t - M.sceltaT, codice: "APP \(i + 1)/\(A.count)")
        }
    }

    // MARK: FUCINA

    private func fucina(_ gc: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double, _ M: ManoOlo, _ D: DatiAppOlo, _ piccolo: Bool) {
        let banco = D.app.first(where: { $0.inCostruzione }) ?? D.app.first(where: { $0.inAttesa }) ?? D.sel
        inFucina = banco.map(\.id)
        let notte = banco?.inAttesa ?? false
        let pct: Int = banco.map({ p in p.inCostruzione ? p.pctOra(D.ora) : (p.inAttesa || p.inErrore ? 0 : 100) }) ?? 0
        let s = Tav.scena(&gc, W, H, t, M, piccolo, OpzioniOlo(al: 0.62, sz: 1.08, su: 0.34, oscilla: 0.42, mano: 0.7, rx: 0.3, conoSu: 0.2, conoW: 0.75, conoA: 0.06))
        var F = FasciOlo(6)
        let w = 0.62, h = 0.4, dz = 0.15
        // il banco: la piastra in basso, con la griglia
        @discardableResult
        func piastra(_ z: Double, _ g: Int, _ k: Double = 1) -> [P3] {
            let c = [(-w * k, -h * k), (w * k, -h * k), (w * k, h * k), (-w * k, h * k)].map { s.P($0.0, $0.1, z) }
            for j in 0..<4 { F.metti(g, c[j], c[(j + 1) % 4]) }
            return c
        }
        piastra(0.02, 1, 1.18)
        for i in -3...3 { F.metti(0, s.P(Double(i) / 3 * w * 1.18, -h * 1.18, 0.02), s.P(Double(i) / 3 * w * 1.18, h * 1.18, 0.02)) }
        // gli strati: posati quelli fatti, quello di adesso scende dall'alto
        let fatti = Double(pct) / 20
        var centri: [(x: Double, y: Double, i: Int, dentro: Double)] = []
        if let a = banco {
            for i in 0..<5 {
                let zf = 0.1 + Double(i) * dz, dentro = min(1, max(0, fatti - Double(i)))
                if dentro <= 0 && !(notte && i == 0) { continue }
                let scende = dentro < 1 ? OP.lis(dentro) : 1, z = zf + (1 - scende) * 0.55, g = dentro >= 1 ? (i == 4 ? 5 : 3) : 4
                let c = piastra(z * s.nasce, notte ? 1 : g)
                Self.vetro(&gc, c, dentro >= 1 ? 0.035 : 0.07)
                // i dettagli di ogni strato
                func Q(_ u: Double, _ v: Double) -> P3 { s.P(u * w, v * h, z * s.nasce) }
                switch i {
                case 0:
                    for r in 0..<4 { F.metti(g - 1, Q(-0.8, -0.6 + Double(r) * 0.35), Q(-0.8 + 0.9 + 0.5 * OP.caso(r + 3), -0.6 + Double(r) * 0.35)) }
                case 1:
                    for (u0, v0, u1, v1) in [(-0.85, -0.7, -0.1, 0.7), (0.05, -0.7, 0.85, -0.05), (0.05, 0.1, 0.85, 0.7)] as [(Double, Double, Double, Double)] {
                        F.metti(g - 1, Q(u0, v0), Q(u1, v0)); F.metti(g - 1, Q(u1, v0), Q(u1, v1)); F.metti(g - 1, Q(u1, v1), Q(u0, v1)); F.metti(g - 1, Q(u0, v1), Q(u0, v0))
                    }
                case 2:
                    F.metti(g, Q(-0.6, -0.3), Q(-0.8, 0)); F.metti(g, Q(-0.8, 0), Q(-0.6, 0.3)); F.metti(g, Q(0.6, -0.3), Q(0.8, 0)); F.metti(g, Q(0.8, 0), Q(0.6, 0.3))
                    for r in 0..<4 { F.metti(g - 2, Q(-0.4, -0.45 + Double(r) * 0.3), Q(-0.4 + 0.5 + 0.4 * OP.caso(r + 9), -0.45 + Double(r) * 0.3)) }
                case 3:
                    for r in 0..<3 {
                        for k in 0..<4 {
                            let u = -0.7 + Double(k) * 0.45, v = -0.5 + Double(r) * 0.5, ok = Double(r * 4 + k) <= (fatti - 3) * 12
                            F.metti(ok ? g : g - 2, Q(u - 0.06, v), Q(u, v + 0.08)); F.metti(ok ? g : g - 2, Q(u, v + 0.08), Q(u + 0.12, v - 0.1))
                        }
                    }
                default:
                    let o = Q(0, 0)
                    Tav.alone(&gc, o.x, o.y, s.sz * 0.3, 0.25 + 0.1 * sin(t * 3), Tav.bianco)
                    Self.segno(&F, 5, a.tipo, o.x, o.y, s.sz * 0.12)
                }
                // la lama che scansiona lo strato che si sta posando
                if dentro > 0 && dentro < 1 {
                    let v = -1 + 2 * (t * 0.9).truncatingRemainder(dividingBy: 1)
                    F.metti(5, Q(-1, v), Q(1, v))
                    let m = Q(0, v)
                    Tav.alone(&gc, m.x, m.y, s.sz * 0.25, 0.12, Tav.bianco)
                }
                let lato = s.P(w * 1.02, 0, z * s.nasce)
                centri.append((lato.x, lato.y, i, dentro))
            }
        }
        if notte {   // la luna e l'ora: la costruisce stanotte
            let m = s.P(0, 0, 0.75)
            gc.stroke(Tav.arco(m.x, m.y, s.sz * 0.14, 0.9, 5.4), with: .color(OP.b(0.9)), lineWidth: 1.4)
            gc.stroke(Tav.arco(m.x + s.sz * 0.06, m.y - s.sz * 0.02, s.sz * 0.11, 1.4, 4.9), with: .color(OP.b(0.9)), lineWidth: 1.4)
            OP.stelle(&gc, W, H, t, 18, 7, alto: 0.45, forza: 0.8)
        }
        Tav.traccia(&gc, F, piccolo)
        guard !piccolo else { return }
        guard let a = banco else {
            Tav.testate(&gc, W, "FUCINA", "IN ATTESA", "CREI UN'APP QUI SOTTO")
            return
        }
        // le scritte degli strati, a destra, con la spunta quando sono fatti
        for c in centri {
            let fatto = c.dentro >= 1, ora = c.dentro > 0 && c.dentro < 1
            OP.scritta(&gc, "\(fatto ? "✓ " : ora ? "▸ " : "")\(Self.passi[c.i].0)", c.x + 8, c.y + 3, 6.5, 800,
                       fatto ? OP.b(0.9) : ora ? OP.b(0.98) : OP.c(0.6), .leading)
            M.zona(c.x - 20, c.y, 18, 100 + c.i)
        }
        if notte {
            let b = s.P(0, 0, 0.32), bw = 46.0, bh = 18.0
            var g = gc
            g.blendMode = .normal
            let pillola = Path(roundedRect: CGRect(x: b.x - bw / 2, y: b.y - bh / 2 + 28, width: bw, height: bh), cornerRadius: 9)
            g.fill(pillola, with: .color(Color(red: 2 / 255, green: 12 / 255, blue: 16 / 255).opacity(0.85)))
            g.stroke(pillola, with: .color(OP.b(0.9)), lineWidth: 1)
            OP.scritta(&gc, "ORA", b.x, b.y + 28 + 3, 8, 800, OP.b(1))
            M.zona(b.x, b.y + 28, 22, Self.idOra)
        }
        let passo = notte ? "PRONTA ALLE 7:00" : a.inErrore ? "NON FINITA · TOCCHI ORA NELL'ELENCO" : pct >= 100 ? "PRONTA"
            : "\(Self.passi[min(4, Int(fatti))].0) · ≈ \(max(1, Int((Double(100 - pct) / 50).rounded()))) MIN"
        Tav.testate(&gc, W, "FUCINA · \(OP.taglia(a.nome.uppercased(), 16))", notte ? "STANOTTE" : "\(pct)%", passo)
        if let sc = Tav.scelta(M, 100), sc < 5, let c = centri.first(where: { $0.i == sc }) {
            OP.riquadro(&gc, W, H, c.x, c.y, [Self.passi[sc].0, Self.passi[sc].1, c.dentro >= 1 ? "FATTO" : c.dentro > 0 ? "IN CORSO" : "DA FARE"],
                        t - M.sceltaT, codice: "STRATO \(sc + 1)/5")
        }
    }

    // MARK: ESPLOSO

    private func esploso(_ gc: inout GraphicsContext, _ W: Double, _ H: Double, _ t: Double, _ M: ManoOlo, _ D: DatiAppOlo, _ piccolo: Bool) {
        let s = Tav.scena(&gc, W, H, t, M, piccolo, OpzioniOlo(al: 0.5, sz: 0.92, su: 0.12, giro: 0.12, rx: 0.26, conoSu: 0.0, conoW: 0.45, conoA: 0.05))
        guard let a = D.sel else {
            if !piccolo { Tav.testate(&gc, W, "ESPLOSO", "—", "CREI UN'APP QUI SOTTO") }
            return
        }
        var F = FasciOlo(6)
        let apre = 0.9 + 0.1 * sin(t * 0.8)
        let zS = 1.16 * s.nasce * apre + 0.06, zD = 0.68 * s.nasce * apre + 0.06, zC = 0.38 * s.nasce * apre + 0.06, zR = 0.12
        func sel(_ k: Int) -> Bool { M.scelta == k }
        func gg(_ k: Int, _ b: Int) -> Int { sel(k) ? 5 : b }
        F.metti(1, s.P(0, 0, zR + 0.13), s.P(0, 0, zS - 0.26))
        // SCHERMO in piedi (piano x-z), con la testata e le righe dell'app
        let sw = 0.42, sh = 0.25
        func Qs(_ u: Double, _ v: Double) -> P3 { s.P(u * sw, 0, zS + v * sh) }
        let cs = [Qs(-1, -1), Qs(1, -1), Qs(1, 1), Qs(-1, 1)]
        Self.vetro(&gc, cs, sel(1) ? 0.12 : 0.07)
        for j in 0..<4 { F.metti(gg(1, 4), cs[j], cs[(j + 1) % 4]) }
        F.metti(gg(1, 4), Qs(-0.85, 0.72), Qs(-0.2, 0.72))
        for r in 0..<2 {
            let v = 0.38 - Double(r) * 0.34
            F.metti(gg(1, 3), Qs(-0.85, v), Qs(0.45, v)); F.metti(gg(1, 2), Qs(0.6, v), Qs(0.85, v))
        }
        // DATI: il cilindro, un anello per voce (fino a 5), come il mockup. 15.0 (16) (debug): prima le voci erano sempre 0
        let Rd = 0.26, n = a.voci
        Tav.cerchio(&F, s, Rd, zD + 0.09, gg(2, 3), n: 40); Tav.cerchio(&F, s, Rd, zD - 0.09, gg(2, 2), n: 40)
        for k in 0..<min(5, n) { Tav.cerchio(&F, s, Rd * 0.98, zD - 0.07 + Double(k) * 0.035, gg(2, 1), n: 32) }
        for k in 0..<8 {
            let an = Double(k) / 8 * OP.due
            F.metti(gg(2, 2), s.P(cos(an) * Rd, sin(an) * Rd, zD - 0.09), s.P(cos(an) * Rd, sin(an) * Rd, zD + 0.09))
        }
        // CODICE: la lastra con le parentesi
        let cw = 0.4, ch = 0.26
        func Qc(_ u: Double, _ v: Double) -> P3 { s.P(u * cw, v * ch, zC) }
        let cc = [Qc(-1, -1), Qc(1, -1), Qc(1, 1), Qc(-1, 1)]
        Self.vetro(&gc, cc, 0.035)
        for j in 0..<4 { F.metti(gg(3, 3), cc[j], cc[(j + 1) % 4]) }
        F.metti(gg(3, 4), Qc(-0.5, -0.35), Qc(-0.8, 0)); F.metti(gg(3, 4), Qc(-0.8, 0), Qc(-0.5, 0.35))
        F.metti(gg(3, 4), Qc(0.5, -0.35), Qc(0.8, 0)); F.metti(gg(3, 4), Qc(0.8, 0), Qc(0.5, 0.35))
        for r in 0..<3 { F.metti(gg(3, 2), Qc(-0.3, -0.3 + Double(r) * 0.3), Qc(-0.3 + 0.3 + 0.3 * OP.caso(r + 21), -0.3 + Double(r) * 0.3)) }
        // RETE: il globo in basso sulla spina (acceso se è online)
        let on = a.online != nil, Rg = 0.12
        for k in 0..<4 {
            var q: P3?
            for st in 0...28 {
                let an = Double(st) / 28 * OP.due, b = Double(k) * 0.785 + t * 0.6
                let p = s.P(cos(an) * Rg * cos(b), cos(an) * Rg * sin(b), zR + sin(an) * Rg)
                if let q { F.metti(gg(4, on ? 3 : 1), q, p) }
                q = p
            }
        }
        Tav.cerchio(&F, s, Rg, zR, gg(4, on ? 3 : 1), n: 28)
        // JARVIS (voce) e Lei (dita): due fili agli stessi dati
        let jv = s.P(-0.82, 0, zD), lei = s.P(0.78, 0, zS), dd = s.P(-Rd, 0, zD), ss = Qs(1, 0)
        for k in 0..<3 {
            var q: P3?
            for st in 0...24 {
                let an = Double(st) / 24 * OP.due, b = Double(k) * 1.047 + t * 0.7
                let p = s.P(-0.82 + cos(an) * 0.08 * cos(b), cos(an) * 0.08 * sin(b), zD + sin(an) * 0.08)
                if let q { F.metti(gg(5, 3), q, p) }
                q = p
            }
        }
        Tav.traccia(&gc, F, piccolo)
        Tav.segmento(&gc, jv, dd, OP.c(0.6), 1, tratteggio: [2, 3])
        Tav.segmento(&gc, lei, ss, OP.c(0.6), 1, tratteggio: [2, 3])
        let u1 = (t * 0.7).truncatingRemainder(dividingBy: 1), u2 = (t * 0.7 + 0.5).truncatingRemainder(dividingBy: 1)
        Tav.alone(&gc, jv.x + (dd.x - jv.x) * u1, jv.y + (dd.y - jv.y) * u1, 5, 0.85, Tav.bianco)
        Tav.alone(&gc, lei.x + (ss.x - lei.x) * u2, lei.y + (ss.y - lei.y) * u2, 5, 0.85, Tav.bianco)
        gc.stroke(Path(ellipseIn: CGRect(x: lei.x - 5, y: lei.y - 5, width: 10, height: 10)), with: .color(OP.b(sel(6) ? 1 : 0.85)), lineWidth: 1.2)
        let rl = 9 + 2 * sin(t * 4)
        gc.stroke(Path(ellipseIn: CGRect(x: lei.x - rl, y: lei.y - rl, width: 2 * rl, height: 2 * rl)), with: .color(OP.c(0.4)), lineWidth: 1.2)
        let g0 = s.P(0, 0, zR)
        if on { Self.fascio(&gc, g0.x + 22, g0.y, 40, 0.4, 2.2) }
        Tav.alone(&gc, g0.x, g0.y, 16, on ? 0.35 : 0.12, Tav.bianco)
        guard !piccolo else { return }
        // le scritte: lo schermo a sinistra in alto, i dati e il codice a destra, la rete a destra del globo
        func tl(_ testo: String, _ x: Double, _ y: Double, _ k: Int) { OP.scritta(&gc, testo, x, y, 6.5, 800, sel(k) ? OP.b(1) : OP.c(0.85), .leading) }
        let sx = cs.map(\.x).min() ?? 0, sy = cs.map(\.y).min() ?? 0, pd = s.P(Rd, 0, zD)
        tl("SCHERMO", sx, sy - 6, 1)
        tl("DATI · \(n)", pd.x + 8, pd.y + 3, 2)
        tl("CODICE", (cc.map(\.x).max() ?? 0) + 6, Qc(1, 0).y + 3, 3)
        tl(on ? "ONLINE" : "PRIVATA", g0.x + 22, g0.y + 3, 4)
        OP.scritta(&gc, "JARVIS", jv.x, jv.y - 12, 6.5, 800, OP.b(0.8))
        OP.scritta(&gc, "LEI", lei.x, lei.y - 14, 6.5, 800, OP.b(0.8))
        let centroS = Qs(0, 0), centroD = s.P(0, 0, zD), centroC = s.P(0, 0, zC)
        M.zona(centroS.x, centroS.y, 28, 1); M.zona(centroD.x, centroD.y, 22, 2); M.zona(centroC.x, centroC.y, 22, 3)
        M.zona(g0.x, g0.y, 18, 4); M.zona(jv.x, jv.y, 16, 5); M.zona(lei.x, lei.y, 16, 6)
        let ver = "V\(max(1, a.versione))"
        Tav.testate(&gc, W, "ESPLOSO · \(OP.taglia(a.nome.uppercased(), 16))", ver, a.kit ? "KIT JARVIS" : a.tipo)
        guard let scelto = M.scelta, (1...6).contains(scelto) else { return }
        // 14 dic (debug): da privata, la terza riga dice cosa succede davvero col tipo (un'app coi dati, un programma, un negozio
        // non vanno su GitHub Pages: prima diceva a tutti «PUBBLICA: UN TOCCO NELL'APP»)
        let privata: String = a.kit ? "I DATI RESTANO IN JARVIS" : a.tipo == "PROGRAMMA" ? "GIRA SU GITHUB · LO AVVIA QUI"
            : a.tipo == "NEGOZIO" ? "VA SU SHOPIFY · PIÙ AVANTI" : "PUBBLICA: UN TOCCO NELL'APP"
        let info: [Int: [String]] = [
            1: [a.nome.uppercased(), "\(a.tipo) · \(ver)", a.pronta ? "TOCCA ANCORA: SI APRE" : "IN COSTRUZIONE"],
            2: ["DATI", a.doveScritto.uppercased(), "\(n) \(a.kit ? "VOCI" : "ELEMENTI") · LI USA ANCHE JARVIS"],
            3: ["CODICE", "\(a.lingua.uppercased()) · \(ver)", "SUPABASE · LE SUE VERSIONI"],
            4: [on ? "ONLINE" : "PRIVATA", on ? (a.online ?? "").uppercased() : "SOLO DENTRO JARVIS", on ? "GITHUB PAGES · GRATIS" : privata],
            5: ["JARVIS", "SEGNA E LEGGE A VOCE", "GLI STESSI DATI CHE TOCCA LEI"],
            6: ["LEI", "TOCCA E SCRIVE CON LE DITA", "JARVIS LO SA SUBITO"],
        ]
        let pos: [Int: P3] = [1: centroS, 2: centroD, 3: centroC, 4: g0, 5: jv, 6: lei]
        if let righe = info[scelto], let p = pos[scelto] { OP.riquadro(&gc, W, H, p.x, p.y, righe, t - M.sceltaT, codice: "STRATO") }
    }
}
