#if DEBUG && os(iOS)
import Foundation
import SwiftUI
import UIKit
import Combine
import QuartzCore

// Banco del tocco (29 dic 2026, sera): solo sul simulatore, mai nell'app che va su TestFlight.
// Lo schema che lasciava vuoto il pannello del cielo (due cambi di fila sullo stesso oggetto, il secondo con un'animazione, e più viste che lo seguono) in
// tutta l'app è rimasto solo nel pannello di X-RAY. X-RAY qui non parte, vuole ARKit; il suo pannello sì: nasce da solo in una finestra, con accanto
// un'altra vista che segue gli stessi dati come fa la scena. Nasce tante volte, perché quale vista è iscritta per prima cambia a ogni nascita.

/// Come la vista AR: segue i dati del pannello e ne legge solo le scelte.
private struct SeguaceRaggi: UIViewRepresentable {
    @ObservedObject var dati: DatiPannelloRaggiX
    func makeUIView(context: Context) -> UIView { let v = UIView(frame: .zero); v.isUserInteractionEnabled = false; return v }
    func updateUIView(_ v: UIView, context: Context) { v.alpha = dati.scelte.etichette ? 1 : 0.99 }
}

private struct PalcoRaggi: View {
    @ObservedObject var stato: StatoRaggiX
    let misura: (CGRect) -> Void
    var body: some View {
        ZStack(alignment: .bottom) {
            SeguaceRaggi(dati: stato.pannello)
            PannelloRaggiX(stato: stato, dati: stato.pannello, cambiaModo: { _ in })
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { misura($0) }
                .padding(.horizontal, 12)
                .padding(.bottom, 130)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .background(Color.black)
    }
}

/// Il campione: lo schema com'era nel pannello del cielo stamattina, che si sa che ogni tanto resta vuoto. Se qui non succede mai, la prova non vede.
private final class DatiCampione: ObservableObject {
    @Published var tasto = 0
    @Published var pieno: Int?
    @Published var aperto = false
}

private struct TastiCampione: View {
    @ObservedObject var dati: DatiCampione
    var body: some View { Text(dati.aperto ? "▾ \(dati.tasto)" : "▴ \(dati.tasto)").foregroundStyle(Color.white).frame(height: 30) }
}

private struct SottoCampione: View {
    @ObservedObject var dati: DatiCampione
    var body: some View {
        VStack(spacing: 0) {
            if let p = dati.pieno { Text("\(p)").foregroundStyle(Color.white).frame(height: dati.aperto ? 120 : 0).opacity(dati.aperto ? 1 : 0) }
        }
    }
}

private struct PalcoCampione: View {
    @ObservedObject var dati: DatiCampione
    let misura: (CGRect) -> Void
    var body: some View {
        VStack(spacing: 0) {
            TastiCampione(dati: dati)
            SottoCampione(dati: dati)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { misura($0) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }
}

private final class MisuraPannello { var rett = CGRect.zero }

extension RegistaTocco {
    func provaRaggi() async {
        guard let scena = FasciaAlta.finestra?.windowScene else { return }
        let w = UIWindow(windowScene: scena)
        w.windowLevel = UIWindow.Level(rawValue: 3000)
        let attese: [Double] = [0.02, 0.06, 0.12, 0.2, 0.3, 0.5]

        // 1 · il campione
        var aperture = 0, vuote = 0, nate = 0, conVuote = 0
        for n in 0..<36 where !robotMuto {
            if n % 9 == 0 { await comanda(["foto": "raggi-campione"]) }                    // il robot si ferma se per un po' nessuno gli chiede niente
            let d = DatiCampione(), m = MisuraPannello()
            w.rootViewController = UIHostingController(rootView: PalcoCampione(dati: d) { m.rett = $0 })
            w.isHidden = false
            await dormi(0.12)
            nate += 1
            var qui = 0
            for (k, a) in attese.enumerated() {
                d.tasto = k % 4
                d.pieno = k % 4
                withAnimation(.easeOut(duration: 0.2)) { d.aperto = true }
                await dormi(0.32)
                aperture += 1
                if m.rett.height < 100 { qui += 1 }
                withAnimation(.easeOut(duration: 0.16)) { d.aperto = false }
                await dormi(a)
            }
            vuote += qui
            if qui > 0 { conVuote += 1 }
        }
        esito("raggi-campione", ["ok": true, "aperture": aperture, "vuote": vuote, "nascite": nate, "nascite-con-vuote": conVuote])

        // 2 · il pannello vero di X-RAY, con la stessa scrittura del suo tasto
        aperture = 0; vuote = 0; nate = 0; conVuote = 0
        var nonChiuse = 0
        for n in 0..<60 where !robotMuto {
            if n % 8 == 0 { await comanda(["foto": "raggi-chiuso"]) }
            let s = StatoRaggiX(), m = MisuraPannello(), dati = s.pannello
            w.rootViewController = UIHostingController(rootView: PalcoRaggi(stato: s) { m.rett = $0 })
            w.isHidden = false
            await dormi(0.15)
            let chiuso = m.rett.height
            nate += 1
            var qui = 0
            for (k, a) in attese.enumerated() {
                dati.scheda = SchedaRaggiX.allCases[(k + 1) % SchedaRaggiX.allCases.count]
                if !dati.aperto { withAnimation(.easeOut(duration: 0.22)) { dati.aperto = true } }
                await dormi(0.36)
                aperture += 1
                if m.rett.height < chiuso + 40 { qui += 1 }
                withAnimation(.easeOut(duration: 0.22)) { dati.aperto.toggle() }
                await dormi(a)
                if a > 0.4, m.rett.height > chiuso + 4 { nonChiuse += 1 }
            }
            vuote += qui
            if qui > 0 { conVuote += 1 }
        }
        esito("raggi-pannello", ["ok": vuote == 0 && nonChiuse == 0 && aperture > 0, "aperture": aperture, "vuote": vuote, "non-chiuse": nonChiuse, "nascite": nate, "nascite-con-vuote": conVuote])

        // 3 · col dito vero: una scheda lo apre, la freccia lo chiude
        // (la spia delle dita sta sulla finestra dell'app, qui ce n'è un'altra davanti: si manda e basta, senza aspettare che lo dica lei)
        func qui(_ x: Double, _ y: Double) async { await comanda(["dita": [[[0.0, x, y], [0.06, x, y]]]]) }
        aperture = 0; vuote = 0; nate = 0; nonChiuse = 0
        var persi = 0
        for n in 0..<8 where !robotMuto {
            let s = StatoRaggiX(), m = MisuraPannello(), dati = s.pannello
            w.rootViewController = UIHostingController(rootView: PalcoRaggi(stato: s) { m.rett = $0 })
            w.isHidden = false
            await dormi(0.4)
            let chiuso = m.rett.height
            nate += 1
            for k in 0..<5 {
                let j = (n + k) % 4
                var r = m.rett
                let x1 = r.minX + 9 + 66 + 6, x2 = r.maxX - 9 - 30 - 6
                await qui(x1 + (x2 - x1) * (Double(j) + 0.5) / 4, r.minY + 23)
                await dormi(0.5)
                if dati.aperto { aperture += 1 } else { persi += 1 }
                if dati.aperto, m.rett.height < chiuso + 40 { vuote += 1 }
                if n == 0, k == 0 { await comanda(["foto": "raggi-pannello"]) }
                r = m.rett
                await qui(r.maxX - 24, r.minY + 23)
                await dormi(attese[k])
                if !dati.aperto, attese[k] > 0.25 { await dormi(0.3); if m.rett.height > chiuso + 4 { nonChiuse += 1 } }
            }
        }
        esito("raggi-dito", ["ok": vuote == 0 && nonChiuse == 0 && aperture > 20, "aperture": aperture, "vuote": vuote, "non-chiuse": nonChiuse, "tocchi-persi": persi, "nascite": nate])
        w.isHidden = true
        w.rootViewController = nil
    }
}
#endif
