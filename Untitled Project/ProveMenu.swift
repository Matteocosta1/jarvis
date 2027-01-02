#if DEBUG && os(iOS)
import Foundation
import QuartzCore
import SwiftUI
import UIKit

// MARK: - 2 gen 2027 · IL RULLO È UN MENU, SISTEMI IN VETRO, IL TASTO DELLA VISTA SULLA RIGA DI «IN ATTESA»: col dito vero del robot

extension RegistaTocco {
    /// Dal centro del reattore, l'altezza della scritta della fase: con le icone, e 42 punti più giù coi cerchi.
    func rigaFase(cerchi: Bool) -> Double { cerchi ? 257.2 : 215.2 }

    func provaRullo() async {
        guard let g = ganci, let posto = g.dock.posto, let w = FasciaAlta.finestra else { return }
        let fila = FilaRullo(RulloNomi.nomi), r = FilaRullo.raggio
        let centro = min(w.bounds.width - 94, posto.midX), cima = posto.minY + 1.5 * (posto.height - 8) - 2, y = cima + 28
        func apre(_ k: Int) async { _ = g.dock.lascia(); await dormi(0.5); g.dock.mostra(k); await dormi(0.45); presi = [] }
        func sul(_ k: Int, da s: Int) -> CGFloat {
            let d = fila.pos[k] - fila.pos[s]
            return centro + CGFloat(abs(d) < r * 0.775 ? r * sin(d / r) : (d < 0 ? -1 : 1) * (r * 0.7 + (abs(d) - r * 0.7754) / 1.4))
        }
        for k in 0..<8 {
            await apre(k)
            await tocco(CGPoint(x: centro, y: y))
            await dormi(0.35)
            esito("rullo-davanti", ["ok": presi == ["dock\(k)"] && g.dock.x == nil, "k": k, "presi": presi])
        }
        for (s, k) in [(0, 1), (1, 0), (1, 2), (2, 1), (2, 3), (3, 2), (3, 4), (4, 3), (4, 5), (5, 4), (5, 6), (6, 5), (6, 7), (7, 6)] {
            await apre(s)
            await tocco(CGPoint(x: sul(k, da: s), y: y))
            await dormi(0.45)
            esito("rullo-accanto", ["ok": presi == ["dock\(k)"], "da": s, "k": k, "presi": presi])
        }
        // girato e lasciato: cambia nome, le icone lo seguono, e non apre niente
        for (s, dx, verso) in [(3, -60.0, 1), (3, 60, -1), (0, -60, 1), (7, 60, -1), (2, -120, 1), (5, 120, -1)] {
            await apre(s)
            await tocco(CGPoint(x: centro - CGFloat(dx) / 2, y: y), scivola: CGPoint(x: dx, y: 2), durata: 0.3)
            await dormi(0.7)
            let ora = g.dock.sopra ?? -1
            esito("rullo-gira", ["ok": presi.isEmpty && g.dock.x != nil && (ora - s) * verso > 0, "da": s, "dx": dx, "adesso": ora, "presi": presi])
        }
        // un colpo svelto: corre e si ferma su un nome
        for (s, dx) in [(1, -90.0), (6, 90)] {
            await apre(s)
            await tocco(CGPoint(x: centro - CGFloat(dx) / 2, y: y), scivola: CGPoint(x: dx, y: 0), durata: 0.07)
            await dormi(1)
            esito("rullo-colpo", ["ok": presi.isEmpty && g.dock.x != nil && abs((g.dock.sopra ?? s) - s) >= 1, "da": s, "adesso": g.dock.sopra ?? -1, "presi": presi])
        }
        // ai due capi tira e torna
        for (s, dx) in [(0, 80.0), (7, -80)] {
            await apre(s)
            await tocco(CGPoint(x: centro - CGFloat(dx) / 2, y: y), scivola: CGPoint(x: dx, y: 0), durata: 0.3)
            await dormi(0.8)
            esito("rullo-capo", ["ok": presi.isEmpty && g.dock.sopra == s, "da": s, "adesso": g.dock.sopra ?? -1])
        }
        // il dito che trema è ancora un tocco; quello che scende no
        for d in [2.0, 4, 5] {
            await apre(4)
            await tocco(CGPoint(x: centro, y: y), scivola: CGPoint(x: d, y: 1), durata: 0.07)
            await dormi(0.35)
            esito("rullo-trema", ["ok": presi == ["dock4"], "d": d, "presi": presi])
        }
        await apre(4)
        await tocco(CGPoint(x: centro, y: y), scivola: CGPoint(x: 2, y: 30), durata: 0.15)
        await dormi(0.35)
        esito("rullo-scende", ["ok": !presi.contains("dock4"), "presi": presi])
        // chiuso non c'è: il dito va a quello che sta sotto
        await apre(3)
        await dormi(2.9)
        esito("rullo-si-chiude", ["ok": g.dock.x == nil, "presi": presi])
        presi = []
        for x in [centro - 60, centro, centro + 60] { await tocco(CGPoint(x: x, y: y)); await dormi(0.25) }
        esito("rullo-chiuso", ["ok": !presi.contains { $0.hasPrefix("dock") }, "presi": presi])
        await pulito()
    }

    func provaSistemi() async {
        guard let g = ganci, let w = FasciaAlta.finestra else { return }
        let destra = w.bounds.width - 11, sinistra = destra - 236, alto = w.safeAreaInsets.top + 58
        func apre() async { g.chiudiSezioni(); await dormi(0.7); g.jarvis.repartoRichiesto = .sistemi; await dormi(0.7) }
        for (i, nome) in ["GitHub", "Supabase", "Archivio", "Costi", "EDITH"].enumerated() {
            for x in [sinistra + 24, sinistra + 120, destra - 16] {
                await apre()
                let c = g.sistemi()
                await tocco(CGPoint(x: x, y: alto + 27 + 47 * CGFloat(i) + 23))
                await dormi(0.9)
                let davanti = g.pila.voceDavanti?.sezione.nome ?? "-"
                esito("sistemi", ["ok": c && !g.sistemi() && davanti.uppercased() == nome.uppercased(), "voce": nome, "x": Int(x), "davanti": davanti])
            }
        }
        for (n, p, chiude) in [("fuori", CGPoint(x: 60, y: 620), true), ("accanto", CGPoint(x: sinistra - 20, y: alto + 100), true), ("sotto", CGPoint(x: destra - 100, y: alto + 290), true),
                               ("titolo", CGPoint(x: destra - 60, y: alto + 14), false)] {
            await apre()
            presi = []
            await tocco(p)
            await dormi(0.5)
            esito("sistemi-" + n, ["ok": g.sistemi() != chiude && g.pila.voceDavanti == nil && presi.isEmpty, "aperto": g.sistemi(), "presi": presi, "davanti": g.pila.voceDavanti?.sezione.nome ?? "-"])
        }
        g.chiudiSezioni()
        await dormi(0.6)
        esito("sistemi-chiusi", ["ok": !g.sistemi()])
        await pulito()
    }
}
#endif
