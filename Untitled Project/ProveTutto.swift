#if DEBUG && targetEnvironment(simulator)
import SwiftUI
import UIKit
import Foundation
import QuartzCore

// 1 gen 2027 · «controlla e correggi ogni possibile errore». Tre prove nuove, uguali su iOS 27 e iOS 18.6:
// · `scorri-tutto`: ogni sezione, colpi svelti in su e in giù da una griglia di punti: la pagina deve scorrere da ovunque (gli ologrammi, le mappe, le righe);
// · `reattorino`: il reattore piccolo che chiude la tastiera, più volte di fila, e subito dopo quello grande;
// · `filo`: la tab alta: un argomento chiuso a sinistra, la tab mandata via a destra, la lista che scorre.

private final class Batte { var si = true }

extension RegistaTocco {
    /// La pagina che scorre in verticale più grande, sullo schermo.
    private func pagine() -> [UIScrollView] {
        guard let w = FasciaAlta.finestra else { return [] }
        var v: [UIScrollView] = []
        func cerca(_ x: UIView) {
            if x.isHidden || x.alpha < 0.05 { return }
            if let s = x as? UIScrollView, s.window != nil, s.panGestureRecognizer.isEnabled, s.isScrollEnabled {
                let r = s.convert(s.bounds, to: nil)
                if r.width > 250, r.height > 260, r.minX > -20, r.maxX < 420, r.intersects(w.bounds), s.contentSize.width <= s.bounds.width + 2 { v.append(s) }
            }
            for y in x.subviews { cerca(y) }
        }
        cerca(w)
        return v.sorted { $0.bounds.height * $0.bounds.width > $1.bounds.height * $1.bounds.width }
    }

    func provaScorriTutto() async {
        guard let g = ganci, let w = FasciaAlta.finestra else { return }
        let tutti: [Reparto] = [.impostazioni, .meteo, .spesa, .costi, .briefing, .email, .messaggi, .telefono, .diario, .confidente, .ricordi, .foto, .interprete, .bea,
                                .serata, .musica, .app, .obiettivi, .satellite, .wiretap, .shazam, .github, .supabase, .archivio, .edith, .vitals, .sonno, .cuore,
                                .scanner, .sentinella, .profiler, .allenatore, .lidar, .occhi, .browser]
        for r in tutti where !robotMuto {
            await apri(r, attesa: 2)
            await dormi(1.2)
            let nome: String = g.pila.voceDavanti?.sezione.nome ?? "-"
            await comanda(["foto": "scorri-" + r.rawValue])
            guard let s = pagine().first else { esito("scorri", ["sezione": r.rawValue, "davanti": nome, "ok": true, "pagina": false]); g.chiudiSezioni(); await dormi(0.7); scarica(); continue }
            let q: CGRect = s.convert(s.bounds, to: nil).intersection(w.bounds)
            let corta: Bool = s.contentSize.height < s.bounds.height + 420
            var fatti = 0, giusti = 0
            var fermi: [String] = []
            for (j, v) in [0.06, 0.2, 0.36, 0.52, 0.68, 0.84].enumerated() {
                for u in [0.16, 0.5, 0.84] where !robotMuto {
                    if corta { s.contentInset.bottom = max(s.contentInset.bottom, 900) }                  // una pagina corta si allunga sotto, così può scorrere
                    s.setContentOffset(CGPoint(x: s.contentOffset.x, y: -s.adjustedContentInset.top + 260), animated: false)
                    await dormi(0.1)
                    let p = CGPoint(x: q.minX + q.width * u, y: q.minY + 16 + (q.height - 32) * v)
                    let su: Bool = j >= 3                                                                  // da metà in giù il dito sale, da metà in su scende
                    let prima: CGFloat = s.contentOffset.y
                    var stati: Set<Int> = []
                    let batte = Batte()
                    let guarda = Task { @MainActor in while batte.si { stati.insert(s.panGestureRecognizer.state.rawValue); await dormi(0.006) } }
                    await dita([Self.strada(p, CGPoint(x: p.x + 3, y: p.y + (su ? -170 : 170)), durata: 170 / 1900, fermo: (0, 0.02))])
                    await dormi(0.1)
                    batte.si = false
                    _ = await guarda.value
                    let t0 = CACurrentMediaTime()
                    while CACurrentMediaTime() - t0 < 1.2, s.isDecelerating || s.isDragging { s.setContentOffset(s.contentOffset, animated: false); await dormi(0.03) }
                    let mossa: CGFloat = s.contentOffset.y - prima
                    fatti += 1
                    if abs(mossa) > 24, (mossa > 0) == su { giusti += 1 } else {
                        fermi.append("\(Int(p.x)),\(Int(p.y))\(su ? "↑" : "↓")\(Int(mossa))[\(stati.sorted().map { String($0) }.joined())]")
                    }
                    if g.pila.voceDavanti?.sezione.nome != nome || w.rootViewController?.presentedViewController != nil {
                        fermi.append("APERTO \(g.pila.voceDavanti?.sezione.nome ?? "-")")
                        w.rootViewController?.presentedViewController?.dismiss(animated: false)
                        await apri(r, attesa: 1.6)
                    }
                }
            }
            esito("scorri", ["sezione": r.rawValue, "davanti": nome, "ok": giusti == fatti, "giusti": giusti, "su": fatti, "fermi": fermi.joined(separator: " "), "pagina": true, "dove": "\(q)",
                             "lunga": Int(s.contentSize.height), "pagine": pagine().count])
            if corta { s.contentInset.bottom = 0 }
            g.chiudiSezioni()
            await dormi(0.8)
            scarica()
        }
    }

    /// Il bottone «Chiudi la tastiera», dove lo vede iOS.
    private func postoReattorino() async -> CGRect? {
        await comanda(["censimento": "reattorino"], attesa: 60)
        guard let d = try? Data(contentsOf: Self.cartella.appendingPathComponent("censimento-reattorino.json")), let v = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]] else { return nil }
        for e in v {
            guard let n = e["n"] as? String, n == "Chiudi la tastiera", let f = (e["f"] as? [NSNumber])?.map({ $0.doubleValue }), f.count == 4 else { continue }
            return CGRect(x: f[0], y: f[1], width: f[2], height: f[3])
        }
        return nil
    }

    func provaReattorino() async {
        guard let g = ganci, let w = FasciaAlta.finestra else { return }
        func apre(_ colDito: Bool) async -> Bool {
            if colDito { await tocco(CGPoint(x: 190, y: 785)) } else { g.scrivi(true) }
            let t0 = CACurrentMediaTime()
            while CACurrentMediaTime() - t0 < 3, !g.tastiera() { await dormi(0.03) }
            await dormi(1.1)
            return g.tastiera()
        }
        func chi(_ p: CGPoint) -> String { w.hitTest(p, with: nil).map { "\(type(of: $0))".prefix(40).description } ?? "-" }
        for colDito in [true, false] {
            for k in 0..<5 where !robotMuto {
                let su = await apre(colDito)
                if k == 0 { await comanda(["foto": "reattorino-\(colDito ? "dito" : "codice")"]) }
                let r = await postoReattorino()
                guard let r else { esito("reattorino", ["ok": false, "giro": k, "colDito": colDito, "perché": "non lo trovo", "tastiera": su]); g.scrivi(false); await dormi(0.8); continue }
                presi = []
                let p = CGPoint(x: r.midX + [0, -7, 7, 0, 0][k], y: r.midY), occupato: Bool = g.palco.occupato
                await tocco(p)
                await dormi(0.9)
                let chiusa: Bool = !g.tastiera()
                esito("reattorino", ["ok": chiusa, "giro": k, "colDito": colDito, "dove": "\(Int(p.x)),\(Int(p.y)) \(Int(r.width))×\(Int(r.height))", "presi": presi.joined(separator: " "), "occupato": occupato, "chi": chi(p), "tastiera": su])
                // e subito quello grande: il primo tocco deve arrivare
                presi = []
                let c = sulPalco(0, 0), occupatoG: Bool = g.palco.occupato
                await tocco(c)
                await dormi(0.5)
                esito("reattorone", ["ok": presi.contains("reattore"), "giro": k, "colDito": colDito, "presi": presi.joined(separator: " "), "occupato": occupatoG, "chi": chi(c), "dove": "\(Int(c.x)),\(Int(c.y))", "tastiera": g.tastiera()])
                if g.tastiera() { g.scrivi(false) }
                await dormi(0.7)
            }
        }
    }

    /// Gli ologrammi dentro le pagine: la pagina scorre partendo da lì (svelto e calmo), il tocco subito dopo sceglie, di lato gira e la pagina resta ferma.
    /// `nuovi`: nil i gesti dell'app, vero quelli di iOS anche su iOS 18, falso il trascinamento di SwiftUI.
    func provaOlo(_ nuovi: Bool?) async {
        guard let g = ganci, let w = FasciaAlta.finestra else { return }
        ProvaGesti.forza = nuovi
        defer { ProvaGesti.forza = nil }
        let come: String = nuovi == nil ? "app" : (nuovi == true ? "di iOS" : "di SwiftUI")
        let quali: [Reparto] = [.email, .messaggi, .confidente, .meteo, .spesa, .costi, .bea, .interprete, .obiettivi, .cuore, .sonno, .vitals, .github, .supabase, .archivio, .edith, .diario, .serata,
                                .musica, .telefono, .app]
        for r in quali where !robotMuto {
            ManoOlo.ultima = nil
            await apri(r, attesa: 2)
            await dormi(1)
            w.rootViewController?.presentedViewController?.dismiss(animated: false)
            await dormi(0.3)
            let nome: String = g.pila.voceDavanti?.sezione.nome ?? "-"
            if [.messaggi, .musica, .telefono, .meteo].contains(r) { await comanda(["avvisi": 1], attesa: 40); await dormi(0.5) }      // i permessi di iOS, la prima volta
            guard let m = ManoOlo.ultima, m.quadro.height > 100, m.quadro.minY < 600, m.quadro.minY > 60 else { esito("olo", ["ok": true, "sezione": r.rawValue, "davanti": nome, "ologramma": false]); g.chiudiSezioni(); await dormi(0.7); continue }
            let s: UIScrollView? = pagine().first
            func cima() async { if let s { s.setContentOffset(CGPoint(x: 0, y: -s.adjustedContentInset.top), animated: false) }; await dormi(0.25) }
            await cima()
            let q: CGRect = m.quadro
            var scorre: [String] = [], tocchi: [String] = [], gira: [String] = []
            var male = 0
            // in su dall'ologramma: la pagina segue (dove c'è abbastanza pagina); poi un tocco vale subito
            func zona() -> ManoOlo.Zona? {
                let largo: Double = Double(m.quadro.width), alto: Double = Double(m.quadro.height), cima: Double = Double(m.quadro.minY), mezzo: Double = largo / 2
                var meglio: ManoOlo.Zona?
                for z in m.zone {
                    let dentro: Bool = z.r > 3 && z.x > 16 && z.x < largo - 16
                    let alta: Bool = z.y > 16 && z.y < alto - 16 && cima + z.y > 130
                    guard dentro, alta else { continue }
                    if let q = meglio, abs(q.x - mezzo) <= abs(z.x - mezzo) { continue }
                    meglio = z
                }
                return meglio
            }
            let ux: [CGFloat] = [0.5, 0.25, 0.75], uy: [CGFloat] = [0.55, 0.7, 0.45]
            let avanza: CGFloat = s.map { $0.contentSize.height + $0.adjustedContentInset.top + $0.adjustedContentInset.bottom - $0.bounds.height } ?? 0      // quanta pagina c'è sotto
            for (k, v) in [1900.0, 700, 2600].enumerated() {
                let p = CGPoint(x: q.minX + q.width * ux[k], y: q.minY + q.height * uy[k])
                if let s, avanza > 40 {
                    await cima()
                    let y0: CGFloat = s.contentOffset.y, g0: Double = m.giro, s0: Int? = m.scelta
                    await dita([Self.strada(p, CGPoint(x: p.x + 2, y: p.y - 170), durata: 170 / v, fermo: (0, 0.02))])
                    await dormi(0.35)
                    let mossa: Int = Int(s.contentOffset.y - y0)
                    let t0 = CACurrentMediaTime()
                    while CACurrentMediaTime() - t0 < 1.5, s.isDecelerating || s.isDragging { s.setContentOffset(s.contentOffset, animated: false); await dormi(0.03) }
                    let fermo: Bool = abs(m.giro - g0) < 0.02
                    let bene: Bool = mossa > 24 && fermo && m.scelta == s0
                    if !bene { male += 1 }
                    scorre.append("\(Int(v)):\(mossa)\(bene ? "" : "!")\(m.dito ? " DITO" : "")")
                }
                await cima()
                // le azioni vere (Spesa spunta la voce, EDITH accende) no
                if m.suTocco == nil, let z = zona() {
                    m.scelta = nil
                    await tocco(CGPoint(x: Double(m.quadro.minX) + z.x, y: Double(m.quadro.minY) + z.y))
                    await dormi(0.35)
                    let si: Bool = m.scelta != nil
                    if !si { male += 1 }
                    tocchi.append("\(z.id)→\(m.scelta.map { String($0) } ?? "niente")")
                    m.scelta = nil
                }
            }
            // di lato: gira e la pagina resta ferma
            for (dx, t) in [(90.0, 0.3), (-120, 0.12), (70, 0.9)] {
                m.vel = 0                                                                         // lo slancio di prima non conta
                let p = CGPoint(x: q.midX - dx / 2, y: q.midY), g0: Double = m.dx, y0: CGFloat = s?.contentOffset.y ?? 0
                await dita([Self.strada(p, CGPoint(x: p.x + dx, y: p.y + 3), durata: t)])
                let d: Double = m.dx - g0
                let y1: CGFloat = s?.contentOffset.y ?? 0
                let segue: Bool = d * dx > 0 && abs(d) > abs(dx) * 0.6
                let bene: Bool = segue && abs(y1 - y0) < 2
                if !bene { male += 1 }
                gira.append("\(Int(dx)):\(Int(d))\(bene ? "" : "!")")
                await dormi(0.5)
            }
            let resta: Bool = (g.pila.voceDavanti?.sezione.nome ?? "-") == nome
            esito("olo", ["ok": male == 0 && resta && !m.dito, "gesti": come, "sezione": r.rawValue, "davanti": nome, "resta": resta, "male": male, "scorre": scorre.joined(separator: " "),
                          "tocchi": tocchi.joined(separator: " "), "gira": gira.joined(separator: " "), "quadro": Self.quadro(q), "pagina": s != nil])
            if r == .cuore || r == .email { await comanda(["foto": "olo-\(nuovi == true ? "ios" : "app")-" + r.rawValue]) }
            g.chiudiSezioni()
            await dormi(0.7)
            scarica()
        }
    }

    /// FILO: i colpi svelti verso destra (la tab va via) e verso sinistra (l'argomento si chiude), tante volte, e la lista che scorre; coi due gesti.
    func provaFiloSvelto(_ nuovi: Bool?) async {
        let f = Filo.condiviso
        ProvaGesti.forza = nuovi
        defer { ProvaGesti.forza = nil }
        _ = f.togliTutti()
        await dormi(1)
        let come: String = nuovi == nil ? "app" : (nuovi == true ? "di iOS" : "di SwiftUI")
        func metti(_ n: Int = 3) async {
            for (k, nome) in ["Meteo", "Agenda", "Spesa", "Posta", "Musica", "Sonno"].prefix(n).enumerated() {
                f.mostra("prova-\(k)", titolo: nome, riga: "una riga di prova\nuna seconda riga\nuna terza riga", sezione: nome, dura: 600, suono: false, resta: true)
            }
            await dormi(0.9)
            if !f.aperta { _ = f.richiama(muto: true); await dormi(0.9) }
            if !f.fuoco { f.apri(); await dormi(0.5) }
        }
        for (verso, dx) in [("destra", 1.0), ("sinistra", -1.0)] {
            for (lungo, t) in [(74.0, 0.06), (60, 0.05), (96, 0.08), (110, 0.12), (74, 0.1), (140, 0.1)] {
                var si = 0
                let volte = 4
                for k in 0..<volte where !robotMuto {
                    await metti()
                    let q = f.rettScheda, prima = f.visti.count
                    let p = CGPoint(x: Double(q.midX) - dx * 50, y: Double(q.minY) + 62 + Double(k) * 18)
                    await dita([Self.strada(p, CGPoint(x: Double(p.x) + dx * lungo, y: Double(p.y) + 2), durata: t)])
                    await dormi(0.8)
                    if dx > 0 ? !f.aperta : f.visti.count == prima - 1 { si += 1 }
                }
                esito("filo-svelto", ["ok": si == volte, "gesti": come, "verso": verso, "lungo": Int(lungo), "in-ms": Int(t * 1000), "giusti": si, "su": volte])
            }
        }
        _ = f.togliTutti()
        await dormi(0.6)
        await metti(6)
        if let w = FasciaAlta.finestra {
            func cerca(_ v: UIView) -> UIScrollView? {
                if let s = v as? UIScrollView, s.window != nil { let r = s.convert(s.bounds, to: nil); if r.minY > 90, r.minY < 280, r.width < 345, r.width > 120, r.height > 60 { return s } }
                for x in v.subviews.reversed() { if let s = cerca(x) { return s } }
                return nil
            }
            if let s = cerca(w) {
                let r: CGRect = s.convert(s.bounds, to: nil), fondo: CGFloat = max(0, s.contentSize.height - s.bounds.height)
                for v in [500.0, 1200, 1900, 2600] { for su in [true, false] {
                    s.setContentOffset(CGPoint(x: 0, y: fondo / 2), animated: false)
                    await dormi(0.3)
                    let y0: CGFloat = s.contentOffset.y, p = CGPoint(x: r.midX, y: su ? r.maxY - 16 : r.minY + 20), l: Double = min(170, Double(r.height) - 40)
                    await dita([Self.strada(p, CGPoint(x: p.x + 2, y: p.y + (su ? -l : l)), durata: l / v)])
                    await dormi(0.5)
                    let d: Int = Int(s.contentOffset.y - y0)
                    esito("filo-scorre", ["ok": abs(d) > 24 && (d > 0) == su, "gesti": come, "velocità": Int(v), "su": su, "mossa": d])
                } }
            } else { esito("filo-scorre", ["ok": false, "perché": "la lista non c'è"]) }
        }
        _ = f.togliTutti()
        await dormi(0.6)
    }

    func provaFilo() async {
        let f = Filo.condiviso
        func metti() async {
            _ = f.togliTutti()
            await dormi(0.5)
            for (k, nome) in ["Meteo", "Agenda", "Spesa"].enumerated() {
                f.mostra("prova-\(k)", titolo: nome, riga: "una riga di prova\nuna seconda riga\nuna terza riga", sezione: nome, dura: 600, suono: false, resta: true)
            }
            await dormi(1)
            if !f.aperta { _ = f.richiama(muto: true); await dormi(0.9) }
            if !f.fuoco { f.apri(); await dormi(0.5) }
        }
        func restano() -> Int { f.visti.count }
        // un argomento, a sinistra: corto resta; lungo, svelto e calmo si chiude; in diagonale resta
        for (nome, dx, dy, t, via) in [("corto", -34.0, 0.0, 0.25, false), ("lungo", -130, 4, 0.3, true), ("svelto", -96, 2, 0.08, true), ("calmo", -140, 6, 0.8, true), ("in diagonale", -80, 78, 0.3, false)] as [(String, Double, Double, Double, Bool)] where !robotMuto {
            await metti()
            let q = f.rettScheda, prima = restano()
            let p = CGPoint(x: Double(q.midX) + 40, y: Double(q.minY) + 62)
            await dita([Self.strada(p, CGPoint(x: Double(p.x) + dx, y: Double(p.y) + dy), durata: t)])
            await dormi(0.9)
            esito("filo-sinistra", ["ok": (restano() == prima - 1) == via && f.aperta, "come": nome, "prima": prima, "dopo": restano(), "aperta": f.aperta, "tab": Self.quadro(q)])
        }
        // la tab, a destra: corto resta; gli altri la mandano via, e richiamata ha ancora tutto
        for (nome, dx, dy, t, via) in [("corto", 30.0, 0.0, 0.3, false), ("lungo", 130, 4, 0.3, true), ("svelto", 74, 2, 0.06, true), ("calmo", 120, 5, 0.9, true), ("in diagonale", 70, 66, 0.3, false)] as [(String, Double, Double, Double, Bool)] where !robotMuto {
            await metti()
            let q = f.rettScheda, prima = restano()
            let p = CGPoint(x: Double(q.midX) - 60, y: Double(q.minY) + 62)
            await dita([Self.strada(p, CGPoint(x: Double(p.x) + dx, y: Double(p.y) + dy), durata: t)])
            await dormi(0.9)
            let chiusa: Bool = !f.aperta
            if chiusa { _ = f.richiama(muto: true); await dormi(0.9) }
            esito("filo-destra", ["ok": chiusa == via && restano() == prima, "come": nome, "via": chiusa, "prima": prima, "dopo": restano(), "torna": Self.quadro(f.rettScheda), "era": Self.quadro(q)])
        }
        // un tocco su una riga apre ancora la sua sezione
        await metti()
        let q = f.rettScheda
        await tocco(CGPoint(x: Double(q.midX) - 20, y: Double(q.minY) + 62))
        await dormi(1.6)
        esito("filo-riga", ["ok": ganci?.pila.voceDavanti != nil, "davanti": ganci?.pila.voceDavanti?.sezione.nome ?? "-"])
        await comanda(["foto": "filo-riga"])
        ganci?.chiudiSezioni()
        await dormi(0.8)
        _ = f.togliTutti()
    }
}
#endif
