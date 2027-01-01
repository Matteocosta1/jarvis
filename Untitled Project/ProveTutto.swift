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
