#if DEBUG && os(iOS)
import Combine
import Foundation
import QuartzCore
import SwiftUI
import UIKit

// MARK: - IL BANCO DEL TOCCO · le prove (vedi RegistaTocco.swift; solo ramo claude/tocco)

/// I tasti veri dell'app, uno alla volta al centro dello schermo: il robot ci passa sopra e si vede dove rispondono.
struct BancoCampioni: View {
    @ObservedObject private var r = RegistaTocco.condiviso
    static let nomi: [String] = ["chiudi", "x-tondo", "tasti-alta", "tasti-bassa", "vuoto-stark", "vuoto-plain", "vuoto-automatico", "fondo-clear-stark",
                                 "capsula-clear-stark", "x-nuda", "mic-app", "riga-spacer-plain", "tasto-scheda", "x-cerchio-36", "scritta-nuda",
                                 "vuoto-con-forma", "indietro", "riga-automatica", "cestino-24", "x-area-forma", "x-area-margini", "x-area-forma-stark"]

    var body: some View {
        if r.campione == 200 {                                                // l'allarme di Bea, quello vero, a tutto schermo
            VistaAiutoBea(aiuto: AiutoBea(lat: 45.4642, lon: 9.19, prova: true)) { RegistaTocco.condiviso.preso("chiuso") }
                .environment(\.openURL, OpenURLAction { u in RegistaTocco.condiviso.preso("apre " + (u.scheme ?? "?")); return .handled })
        } else if r.campione == 201 {                                         // il visore delle foto, quello vero
            VistaImmagini(immagini: [Immagine(titolo: "Prova", miniatura: "https://127.0.0.1:9/x.jpg", pagina: "https://example.com/")], iniziale: 0)
        } else if let k = r.campione, k < 100 {
            ZStack {
                Color.black.ignoresSafeArea()
                campione(k)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { r.rettCampione = $0 }
            }
        }
    }

    private func ok(_ s: String = "si") -> () -> Void { { RegistaTocco.condiviso.preso(s) } }

    @ViewBuilder private func campione(_ k: Int) -> some View {
        switch k {
        case 0: BarraSezione(testata: nil, tinta: Color.ciano, chiudi: ok())
        case 1: BarraSezione(testata: nil, tinta: Color.ciano, conX: true, chiudi: ok())
        case 2: TastiTab(chiudi: ok("chiudi"), riduci: ok("riduci"), apri: ok("apri"))
        case 3: TastiTab(lato: 11, spazio: 5.5, oltre: .bassa, chiudi: ok("chiudi"), riduci: ok("riduci"), apri: ok("apri"))
        case 4: Button(action: ok()) { vuoto }.buttonStyle(StileStark())
        case 5: Button(action: ok()) { vuoto }.buttonStyle(.plain)
        case 6: Button(action: ok()) { vuoto }
        case 7: Button(action: ok()) { vuoto.background(Color.clear) }.buttonStyle(StileStark())
        case 8: Button(action: ok()) { vuoto.background(Capsule().fill(Color.clear)) }.buttonStyle(StileStark())
        case 9: Button(action: ok()) { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.tenue) }
        case 10:
            Button(action: ok()) {
                IconaDock.vista(IconaDock.mic(), tinta: Color.ciano, lato: 24).frame(width: 62, height: 62).overlay(Circle().stroke(Color.ciano, lineWidth: 1.5))
            }
            .buttonStyle(StileStark())
        case 11:
            Button(action: ok()) { HStack { Text("Nome"); Spacer(); Text("12:30") }.foregroundStyle(.white) }
                .buttonStyle(.plain).frame(width: 300)
        case 12: TastoScheda(testo: "APRI", fai: ok())
        case 13:
            Button(action: ok()) {
                Image(systemName: "xmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.ciano)
                    .frame(width: 36, height: 36).overlay(Circle().stroke(Color.ciano.opacity(0.5), lineWidth: 1))
            }
        case 14: Button(action: ok()) { Text("Cancella").font(.system(size: 12)) }
        case 15: Button(action: ok()) { vuoto.contentShape(Rectangle()) }.buttonStyle(StileStark())
        case 16: BarraSezione(testata: nil, tinta: Color.ciano, testo: "Workshop", indietro: true, chiudi: ok())
        case 17: Button(action: ok()) { HStack { Text("Nome"); Spacer(); Text("12:30") }.foregroundStyle(.white) }.frame(width: 300)
        case 19: Button(action: ok()) { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.tenue).contentShape(FormaDito()) }
        case 20:
            Button(action: ok()) {
                Image(systemName: "xmark.circle.fill").foregroundStyle(Color.tenue).padding(12).contentShape(Rectangle()).padding(-12)
            }
        case 21: Button(action: ok()) { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.tenue).contentShape(FormaDito()) }.buttonStyle(StileStark())
        default: Button(action: ok()) { Image(systemName: "trash").font(.system(size: 12)).foregroundStyle(.red.opacity(0.8)).padding(6) }.buttonStyle(StileStark())
        }
    }

    /// Un tasto vuoto (bordo e scritta), come quelli dell'app: 160 × 44.
    private var vuoto: some View {
        Text("PROVA").font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundStyle(Color.ciano)
            .frame(width: 160, height: 44)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.ciano.opacity(0.7), lineWidth: 1))
    }
}

/// L'area del dito: almeno 44 × 44 attorno al disegno, anche fuori dal suo riquadro (da provare: iOS la rispetta?).
private struct FormaDito: Shape {
    func path(in r: CGRect) -> Path {
        let w = max(44, r.width), h = max(44, r.height)
        return Path(CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h))
    }
}

/// Una pagina finta dentro la sezione davanti: tasti da bordo a bordo che scorrono. Per i bordi laterali e per la tolleranza di iOS.
struct BancoPagina: View {
    @ObservedObject private var r = RegistaTocco.condiviso
    var body: some View {
        if r.campione == 100 {
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(0..<40, id: \.self) { i in
                        Button { RegistaTocco.condiviso.preso("riga\(i)") } label: {
                            Text("RIGA \(i)").foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 44).background(Color.ciano.opacity(0.25))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 60)
            }
            .background(Color.black)
            .ignoresSafeArea()
        }
    }
}

extension RegistaTocco {
    // MARK: la pagina finta: i bordi e la tolleranza

    func provaPagina() async {
        guard let g = ganci else { return }
        for quante in [1, 3] {
            await pulito()
            if quante == 3 { await apri(.meteo); await apri(.spesa) }
            await apri(.costi)
            campione = 100
            await dormi(0.6)
            guard let s = lista() else { esito("pagina", ["errore": "nessuna lista"]); campione = nil; return }
            if quante == 1 { await comanda(["foto": "pagina-finta"]) }
            func casa() async {
                s.setContentOffset(CGPoint(x: 0, y: 0), animated: false)
                if g.naviga.modo != .normale { await fermo(per: 0.4) }
                await dormi(0.12)
                presi = []
            }
            // i tocchi e lo scorrimento, da ogni distanza dai due bordi
            for x in [2.0, 6, 10, 14, 18, 21, 26, 100, 367, 372, 375, 379, 383, 387, 391] {
                await casa()
                await tocco(CGPoint(x: x, y: 420), durata: 0.06)
                await dormi(0.1)
                let premuto = presi.first ?? "niente"
                await casa()
                await dita([Self.strada(CGPoint(x: x, y: 560), CGPoint(x: x + 3, y: 400), durata: 0.18, fermo: (0.01, 0.06))])
                await dormi(0.1)
                let punti = Double(s.contentOffset.y)
                esito("pagina-bordo", ["sezioni": quante, "x": x, "tocco": premuto, "scorre": punti, "modo": "\(g.naviga.modo)"])
                await fermo(per: 0.2)
            }
            // dal bordo verso l'interno: la sezione accanto (con tre sezioni) o niente (con una)
            for (x, v) in [(388.0, -1.0), (380, -1), (374, -1), (368, -1), (5, 1), (13, 1), (19, 1), (25, 1)] {
                for (corsa, durata) in [(60.0, 0.08), (120, 0.12), (220, 0.25), (150, 0.6)] {
                    await casa()
                    let prima = g.pila.voceDavanti?.sezione.nome ?? "-"
                    await dita([Self.strada(CGPoint(x: x, y: 430), CGPoint(x: x + v * corsa, y: 415), durata: durata)])
                    await fermo(per: 0.35)
                    let dopo = g.pila.voceDavanti?.sezione.nome ?? "-"
                    esito("pagina-lato", ["sezioni": quante, "x": x, "corsa": corsa, "durata": durata, "cambia": prima != dopo, "modo": "\(g.naviga.modo)", "preso": presi])
                }
            }
            // la tolleranza di iOS: un tasto in una pagina che scorre, il dito che scivola
            if quante == 1 {
                for d in [3.0, 6, 8, 9, 10, 11, 12, 14, 18] {
                    var aperti = 0, aperti2 = 0
                    for v in 0..<4 {
                        let a = Double(v) * .pi / 2 + 0.35
                        await casa()
                        await tocco(CGPoint(x: 200, y: 420), scivola: CGPoint(x: d * cos(a), y: d * sin(a)), durata: 0.08)
                        await dormi(0.1)
                        if !presi.isEmpty { aperti += 1 }
                        await casa()
                        await tocco(CGPoint(x: 200, y: 420), scivola: CGPoint(x: d, y: 0), durata: 0.08)
                        await dormi(0.1)
                        if !presi.isEmpty { aperti2 += 1 }
                    }
                    esito("pagina-scivolo", ["d": d, "aperti": aperti, "di-lato": aperti2, "su": 4])
                }
            }
            campione = nil
            await dormi(0.3)
        }
        await pulito()
    }

    // MARK: i campioni

    /// Per ogni tasto: una passata in orizzontale e una in verticale; dove risponde.
    func provaCampioni() async {
        ganci?.palco.libera(false)                                            // le dita del palco stanno sulla finestra: qui non devono rispondere
        for (k, nome) in BancoCampioni.nomi.enumerated() {
            campione = k
            await dormi(0.5)
            let r = rettCampione
            guard r.width > 0 else { esito("campioni", ["nome": nome, "errore": "non misurato"]); continue }
            // la scritta «Chiudi» sta a destra della barra: si cerca il suo centro passando in orizzontale
            let largo = r.width > 200 && (k == 0 || k == 1 || k == 16)
            let x0 = largo ? r.maxX - 130 : r.minX - 18, x1 = largo ? r.maxX + 2 : r.maxX + 18
            var oriz: [(x: Double, chi: String)] = []
            var x = x0
            while x <= x1 {
                presi = []
                await tocco(CGPoint(x: x, y: r.midY), durata: 0.03)
                await dormi(0.03)
                if let p = presi.first { oriz.append((x: Double(x), chi: p)) }
                x += largo || r.width > 100 ? 4 : 2
            }
            // in verticale, al centro di ognuno di quelli trovati
            var trovati: [String: [Double]] = [:]
            for o in oriz { trovati[o.chi, default: []].append(o.x) }
            for (chi, xs) in trovati {
                let cx = (xs.min()! + xs.max()!) / 2
                var ys: [Double] = []
                var y = r.midY - 36
                while y <= r.midY + 36 {
                    presi = []
                    await tocco(CGPoint(x: cx, y: Double(y)), durata: 0.03)
                    await dormi(0.03)
                    if presi.first == chi { ys.append(Double(y - r.midY)) }
                    y += 2
                }
                // a un quarto della larghezza, lontano dalla scritta: il vuoto dentro il bordo risponde?
                var dentro: [String: Bool] = [:]
                if r.width >= 60, !largo {
                    for (n, q) in [("sinistra", CGPoint(x: r.minX + 10, y: r.midY)), ("destra", CGPoint(x: r.maxX - 10, y: r.midY)),
                                   ("sopra", CGPoint(x: r.midX, y: r.minY + 6)), ("sotto", CGPoint(x: r.midX, y: r.maxY - 6))] {
                        presi = []
                        await tocco(q, durata: 0.03)
                        await dormi(0.03)
                        dentro[n] = !presi.isEmpty
                    }
                }
                let sinistra: Double = xs.min() ?? 0, destra: Double = xs.max() ?? 0, su: Double = ys.min() ?? 0, giu: Double = ys.max() ?? 0
                let largoTocco: Double = destra - sinistra, altoTocco: Double = giu - su
                esito("campioni", ["nome": nome, "chi": chi, "vista": Self.quadro(r), "x": [sinistra, destra],
                                   "largo": largoTocco, "y": [su, giu], "alto": altoTocco, "vuoto": dentro])
            }
            if trovati.isEmpty { esito("campioni", ["nome": nome, "chi": "nessuno", "vista": Self.quadro(r)]) }
            if k == 0 { await comanda(["foto": "campione-\(nome)"]) }
            scarica()
        }
        campione = nil
        await dormi(0.4)
        ganci?.palco.libera(true)
    }

    // MARK: le icone dell'anello

    func provaIcone() async {
        guard let g = ganci else { return }
        let vera = g.palco.apri
        g.palco.apri = { k in RegistaTocco.condiviso.preso("icona\(k)") }
        // la mappa: ogni icona al centro e a 12 punti nelle quattro direzioni (verso fuori, verso dentro, di lato)
        for k in g.palco.angoli.indices {
            let a = g.palco.angoli[k], c = icona(k)
            var sbagli: [String] = []
            for (n, ur, ut) in [("centro", 0.0, 0.0), ("fuori", 16.0, 0.0), ("dentro", -16.0, 0.0), ("lato+", 0.0, 14.0), ("lato-", 0.0, -14.0)] {
                presi = []
                let p = CGPoint(x: Double(c.x) + ur * cos(a) - ut * sin(a), y: Double(c.y) + ur * sin(a) + ut * cos(a))
                await tocco(p, durata: 0.05)
                await dormi(0.04)
                if presi.first != "icona\(k)" { sbagli.append(n + ":" + (presi.first ?? "niente")) }
            }
            if !sbagli.isEmpty { esito("icone-mappa", ["k": k, "nome": g.palco.nomi[k], "sbagli": sbagli]) }
            if g.palco.ruota.vivo { g.palco.ruota.azzera(); await fermo() }
        }
        esito("icone-mappa", ["finita": g.palco.angoli.count])
        // il dito che scivola: quanto, prima che l'icona non si apra più
        for k in [2, 8, 13, 19, 24] {
            for d in [3.0, 5, 6, 7, 8, 9, 10, 12] {
                var aperte = 0, ruota = 0
                for v in 0..<4 {
                    let a = Double(v) * .pi / 2 + 0.35
                    presi = []
                    await tocco(icona(k), scivola: CGPoint(x: d * cos(a), y: d * sin(a)), durata: 0.08)
                    await dormi(0.05)
                    if presi.first == "icona\(k)" { aperte += 1 }
                    if g.palco.ruota.vivo { ruota += 1; g.palco.ruota.azzera(); await fermo() }
                }
                esito("icone-scivolo", ["k": k, "d": d, "aperte": aperte, "ruota": ruota, "su": 4])
            }
        }
        g.palco.apri = vera
    }

    // MARK: il Dock in alto

    func provaDock() async {
        guard let g = ganci, let p = g.dock.posto else { return }
        let fila = g.dock.fila.map { Double($0) }, cy = Double(p.midY)
        func piccole() async { if g.dock.x != nil { g.dock.lascia() }; await dormi(0.3); presi = [] }
        // il primo tocco: quanto sopra e sotto l'icona
        for dy in [-30.0, -26, -22, -18, -14, -8, 0, 8, 14, 18, 22, 26, 30] {
            await piccole()
            await tocco(CGPoint(x: fila[3], y: cy + dy))
            await dormi(0.06)
            esito("dock-primo", ["dy": dy, "ingrandita": g.dock.x == nil ? -1 : (g.dock.sopra ?? -1)])
        }
        // il primo tocco spostato di lato: quale s'ingrandisce
        for i in 0..<fila.count {
            await piccole()
            await tocco(CGPoint(x: fila[i], y: cy))
            await dormi(0.06)
            esito("dock-quale", ["i": i, "ingrandita": g.dock.x == nil ? -1 : (g.dock.sopra ?? -1)])
        }
        // il secondo tocco: apre quella ingrandita, o la vicina?
        for i in [1, 4, 6] {
            for dx in [0.0, -6, 6, -10, 10, -13, 13, -16, 16, -19, 19, -22, 22] {
                await piccole()
                await tocco(CGPoint(x: fila[i], y: cy))
                await dormi(0.32)
                presi = []
                await tocco(CGPoint(x: fila[i] + dx, y: cy + 6))
                await dormi(0.08)
                esito("dock-secondo", ["i": i, "dx": dx, "aperta": presi.first ?? "niente"])
            }
        }
        // il secondo tocco che scivola
        for d in [2.0, 4, 5, 6, 7, 8, 10, 12] {
            var aperte = 0
            for v in 0..<4 {
                let a = Double(v) * .pi / 2 + 0.35
                await piccole()
                await tocco(CGPoint(x: fila[4], y: cy))
                await dormi(0.32)
                presi = []
                await tocco(CGPoint(x: fila[4], y: cy + 6), scivola: CGPoint(x: d * cos(a), y: d * sin(a)), durata: 0.08)
                await dormi(0.08)
                if presi.first == "dock4" { aperte += 1 }
            }
            esito("dock-scivolo", ["d": d, "aperte": aperte, "su": 4])
        }
        await piccole()
    }

    // MARK: il tasto VISTA

    func provaVista() async {
        guard let g = ganci else { return }
        func aCasa() async { if g.palco.fisica.attiva { _ = g.palco.comando(.icone); await dormi(0.5) }; await fermo(per: 0.3); presi = [] }
        for (dx, dy) in [(0.0, 0.0), (-12, 0), (12, 0), (0, -12), (0, 12), (-18, 0), (18, 0), (0, -18), (0, 18), (-24, 0), (24, 0), (0, -24), (0, 24), (0, 30)] {
            await aCasa()
            await tocco(sulPalco(160 + dx, rigaFase(cerchi: false) + dy))
            await dormi(0.06)
            esito("vista", ["dx": dx, "dy": dy, "cambia": g.palco.fisica.metaVista == 1, "ruota": g.palco.ruota.vivo])
        }
        // 2 gen 2027: sta sulla riga di «IN ATTESA», e coi cerchi scende con lei
        await aCasa()
        let riga = Pagine.condivisa.fase
        esito("vista-riga", ["ok": abs(Double(sulPalco(160, rigaFase(cerchi: false)).y - riga.midY)) < 1.5, "tasto": Double(sulPalco(160, rigaFase(cerchi: false)).y), "scritta": Double(riga.midY)])
        await comanda(["foto": "vista-icone"])
        for (dx, dy) in [(0.0, 0.0), (-16, 0), (16, 0), (0, -16), (0, 16)] {
            await aCasa()
            _ = g.palco.comando(.cerchi)
            await dormi(1.2)
            if dx == 0, dy == 0 { await comanda(["foto": "vista-cerchi"]) }
            await tocco(sulPalco(160 + dx, rigaFase(cerchi: true) + dy))
            await dormi(0.06)
            esito("vista-cerchi", ["ok": g.palco.fisica.metaVista == 0, "dx": dx, "dy": dy])
        }
        for d in [4.0, 8, 12, 16, 24] {
            await aCasa()
            await tocco(sulPalco(160, rigaFase(cerchi: false)), scivola: CGPoint(x: d * 0.8, y: -d * 0.6), durata: 0.08)
            await dormi(0.06)
            esito("vista-scivolo", ["d": d, "cambia": g.palco.fisica.metaVista == 1])
        }
        await aCasa()
    }

    // MARK: il reattore

    func provaReattore() async {
        for q in [0.0, 60, 100, 112, 118, 124, 130, 136] {
            var presoReattore = 0, icone = 0
            for v in 0..<4 {
                let a = Double(v) * .pi / 2 + 0.6
                presi = []
                await tocco(sulPalco(q * cos(a), q * sin(a)))
                await dormi(0.05)
                if presi.contains("reattore") { presoReattore += 1 }
                if presi.contains(where: { $0.hasPrefix("icona") }) { icone += 1 }
            }
            esito("reattore", ["raggio": q, "preso": presoReattore, "icone": icone, "su": 4])
        }
        for d in [6.0, 10, 11, 12, 14, 20, 30] {
            var su = 0, giu = 0
            for (k, v) in [(0, CGPoint(x: 0, y: -d)), (1, CGPoint(x: 0, y: d)), (2, CGPoint(x: d, y: 0))] {
                presi = []
                await tocco(sulPalco(0, 20), scivola: v, durata: 0.09)
                await dormi(0.12)
                if presi.contains("reattore") { if k == 1 { giu += 1 } else { su += 1 } }
                if let g = ganci, g.tendina().tira != 0 || g.tendina().aperta { g.chiudiTendina(); await fermo() }
            }
            esito("reattore-scivolo", ["d": d, "su-e-lato": su, "di": 2, "giu": giu])
        }
    }

    // MARK: il pizzico

    /// Due dita dal centro `c` che passano da `d0` a `d1` punti in `durata` secondi; `dopo`: di quanto arriva il secondo dito.
    func pizzico(_ c: CGPoint, da d0: Double, a d1: Double, durata: Double, angolo: Double = 0.7, dopo: Double = 0, scivola: Double = 0) async {
        let ux = cos(angolo), uy = sin(angolo)
        func q(_ s: Double, _ d: Double) -> CGPoint { CGPoint(x: Double(c.x) + s * ux * d / 2, y: Double(c.y) + s * uy * d / 2) }
        var uno: [Punto] = [(t: 0, x: Double(q(1, d0).x), y: Double(q(1, d0).y))]
        // il primo dito aspetta il secondo (magari muovendosi un poco), poi si muovono insieme
        if dopo > 0 {
            for i in 1...max(1, Int(dopo / 0.008)) {
                let u = Double(i) / Double(max(1, Int(dopo / 0.008)))
                uno.append((t: dopo * u, x: Double(q(1, d0).x) - uy * scivola * u, y: Double(q(1, d0).y) + ux * scivola * u))
            }
        }
        let base = CGPoint(x: uno.last!.x, y: uno.last!.y)
        var due: [Punto] = [(t: dopo, x: Double(q(-1, d0).x), y: Double(q(-1, d0).y))]
        let n = max(2, Int(durata / 0.008))
        for i in 1...n {
            let u = Double(i) / Double(n), e = (d1 - d0) / 2 * u, t = dopo + 0.02 + durata * u
            uno.append((t: t, x: Double(base.x) + ux * e, y: Double(base.y) + uy * e))
            due.append((t: t, x: Double(q(-1, d0).x) - ux * e, y: Double(q(-1, d0).y) - uy * e))
        }
        uno.append((t: dopo + 0.03 + durata, x: uno.last!.x, y: uno.last!.y))
        due.append((t: dopo + 0.036 + durata, x: due.last!.x, y: due.last!.y))
        await dita([uno, due])
    }

    func provaPizzico() async {
        guard let g = ganci else { return }
        let vera = g.palco.apri
        g.palco.apri = { k in RegistaTocco.condiviso.preso("icona\(k)") }
        let c = sulPalco(0, 0)
        func aCasa() async {
            if g.palco.ruota.vivo { g.palco.ruota.azzera() }
            if g.palco.fisica.attiva || !g.palco.fisica.fuori { _ = g.palco.comando(.icone) }
            await fermo(per: 0.2)
            presi = []
        }
        // quanto bisogna allargare perché scatti il gradino
        for durata in [0.12, 0.25, 0.5] {
            for d in [12.0, 18, 24, 30, 40, 60, 100] {
                await aCasa()
                await pizzico(c, da: 120, a: 120 + d, durata: durata)
                await fermo(per: 0.2)
                esito("pizzico-soglia", ["d": d, "durata": durata, "gradino": g.palco.fisica.metaVista ?? -9, "aperte": presi.count])
            }
        }
        // stringere dalle icone: il reattore solo
        for d in [18.0, 30, 60] {
            await aCasa()
            await pizzico(c, da: 200, a: 200 - d, durata: 0.25)
            await fermo(per: 0.2)
            esito("pizzico-dentro", ["d": d, "fuori": g.palco.fisica.fuori, "aperte": presi.count])
        }
        // il secondo dito in ritardo, col primo su un'icona e che intanto si muove
        for dopo in [0.03, 0.08, 0.15, 0.22, 0.30, 0.45] {
            for s in [0.0, 5, 9, 16] {
                await aCasa()
                // il primo dito parte proprio su un'icona dell'anello (raggio 160)
                let a = g.palco.angoli[8]
                await pizzico(c, da: 320, a: 260, durata: 0.25, angolo: a, dopo: dopo, scivola: s)
                let ruota = g.palco.ruota.vivo
                await fermo(per: 0.2)
                esito("pizzico-ritardo", ["dopo": dopo, "scivola": s, "dentro": !g.palco.fisica.fuori, "ruota": ruota, "aperte": presi.count])
            }
        }
        await aCasa()
        g.palco.apri = vera
    }

    // MARK: i cerchi

    func provaCerchi() async {
        guard let g = ganci else { return }
        let vera = g.palco.apri
        g.palco.apri = { k in RegistaTocco.condiviso.preso("icona\(k)") }
        let f = g.palco.fisica
        func aiCerchi() async {
            _ = g.palco.comando(.cerchi)
            await fermo(per: 0.25)
            presi = []
        }
        for i in f.cerchi.indices {
            await aiCerchi()
            // chiuso: un tocco lo apre, anche verso il bordo
            for q in [0.0, 0.6, 0.95, 1.1] {
                await aiCerchi()
                let c = f.cerchi[i]
                await tocco(sulPalco(c.x + c.r * q * 0.7, c.y + c.r * q * 0.7))
                await dormi(0.1)
                esito("cerchio-apre", ["nome": c.nome, "q": q, "aperto": f.cerchi[i].meta == 1])
            }
            // aperto: ogni icona, al centro e a 10 punti
            _ = g.palco.comando(.apri(f.cerchi[i].nome))
            await fermo(per: 0.3)
            var sbagli: [String] = []
            for j in f.cerchi[i].icone.indices {
                for (dx, dy) in [(0.0, 0.0), (10, 0), (-10, 0), (0, 10), (0, -10)] {
                    let p = f.nelCerchio(f.cerchi[i], j)
                    presi = []
                    await tocco(sulPalco(p.x + dx, p.y + dy))
                    await dormi(0.05)
                    if presi.first != "icona\(f.cerchi[i].icone[j])" { sbagli.append("\(g.palco.nomi[f.cerchi[i].icone[j]]) \(Int(dx)),\(Int(dy)): " + (presi.first ?? "niente")) }
                    if f.cerchi[i].meta != 1 { _ = g.palco.comando(.apri(f.cerchi[i].nome)); await fermo(per: 0.3) }
                }
            }
            esito("cerchio-icone", ["nome": f.cerchi[i].nome, "r": f.cerchi[i].r, "sbagli": sbagli])
            // il dito che scivola su un'icona del cerchio aperto
            for d in [4.0, 5, 6, 7, 8, 10, 12] {
                var aperte = 0
                for v in 0..<4 {
                    let a = Double(v) * .pi / 2 + 0.35, p = f.nelCerchio(f.cerchi[i], 1)
                    presi = []
                    await tocco(sulPalco(p.x, p.y), scivola: CGPoint(x: d * cos(a), y: d * sin(a)), durata: 0.08)
                    await dormi(0.05)
                    if presi.first == "icona\(f.cerchi[i].icone[1])" { aperte += 1 }
                    await fermo(per: 0.2)
                    if f.cerchi[i].giro != 0 || f.cerchi[i].meta != 1 {
                        _ = g.palco.comando(.cerchi); await fermo(per: 0.2)
                        _ = g.palco.comando(.apri(f.cerchi[i].nome)); await fermo(per: 0.3)
                    }
                }
                esito("cerchio-scivolo", ["nome": f.cerchi[i].nome, "d": d, "aperte": aperte, "su": 4])
            }
        }
        _ = g.palco.comando(.icone)
        await fermo(per: 0.2)
        g.palco.apri = vera
    }

    // MARK: i bordi con JARVIS davanti (le due tab)

    func provaBordi() async {
        guard let g = ganci else { return }
        let z = GestoFascia.pagine.rett, d = GestoFascia.filo.rett, w = Double(FasciaAlta.finestra?.bounds.width ?? 393)
        func via() async {
            if Pagine.condivisa.su { Pagine.condivisa.chiudi(muto: true) }
            if Filo.condiviso.aperta { Filo.condiviso.rimandaVia() }
            g.palco.ruota.azzera()
            await dormi(0.35)
            await fermo()
            presi = []
        }
        for x in [1.0, 6, 14, 24, 36, 50, 62] {
            for gradi in [0.0, 25, 40, 50] {
                for su in [1.0, -1.0] where !(gradi == 0 && su < 0) {
                    await via()
                    let a = gradi * .pi / 180, p = CGPoint(x: x, y: Double(z.midY))
                    await dita([Self.strada(p, CGPoint(x: x + 80 * cos(a), y: Double(p.y) - su * 80 * sin(a)), durata: 0.16)])
                    await dormi(0.05)
                    esito("bordo-sinistro", ["x": x, "gradi": gradi * su, "tab": Pagine.condivisa.su, "ruota": g.palco.ruota.vivo, "tira": Double(g.tendina().tira), "fascia": Self.quadro(GestoFascia.pagine.rett)])
                }
            }
        }
        for x in [1.0, 6, 14, 24, 36] {
            for gradi in [0.0, 25, 40, 50] {
                for su in [1.0, -1.0] where !(gradi == 0 && su < 0) {
                    await via()
                    let a = gradi * .pi / 180, p = CGPoint(x: w - x, y: Double(d.minY) + 60)
                    await dita([Self.strada(p, CGPoint(x: w - x - 80 * cos(a), y: Double(p.y) - su * 80 * sin(a)), durata: 0.16)])
                    await dormi(0.05)
                    esito("bordo-destro", ["x": x, "gradi": gradi * su, "tab": Filo.condiviso.aperta, "ruota": g.palco.ruota.vivo, "tira": Double(g.tendina().tira), "fascia": Self.quadro(GestoFascia.filo.rett)])
                }
            }
        }
        await via()
    }

    // MARK: una sezione davanti: lo scorrimento e i bordi

    /// La lista che scorre nella sezione davanti (la più grande sullo schermo).
    private func lista() -> UIScrollView? {
        guard let w = FasciaAlta.finestra else { return nil }
        var trovate: [UIScrollView] = []
        func cerca(_ v: UIView) {
            if v.isHidden || v.alpha < 0.01 { return }
            if let s = v as? UIScrollView, s.bounds.width > 250, s.contentSize.height > s.bounds.height + 60 { trovate.append(s) }
            v.subviews.forEach(cerca)
        }
        cerca(w)
        return trovate.max { $0.bounds.height * $0.bounds.width < $1.bounds.height * $1.bounds.width }
    }

    func apri(_ r: Reparto, attesa: Double = 1.2) async {
        ganci?.jarvis.repartoRichiesto = r
        await dormi(attesa)
        if let w = FasciaAlta.finestra, let p = w.rootViewController?.presentedViewController { p.dismiss(animated: false); await dormi(0.3) }
        await fermo()
    }

    func provaSezione() async {
        guard let g = ganci else { return }
        await apri(.impostazioni, attesa: 1.6)
        await comanda(["foto": "sezione-impostazioni"])
        guard let s = lista() else { esito("sezione", ["errore": "nessuna lista"]); return }
        esito("sezione", ["contenuto": Double(s.contentSize.height), "vista": [Double(s.bounds.width), Double(s.bounds.height)]])
        // lo scorrimento in su, partendo da ogni distanza dal bordo
        for x in [2.0, 6, 10, 14, 18, 21, 26, 60, 196, 333, 367, 372, 375, 379, 383, 387, 391] {
            s.setContentOffset(CGPoint(x: 0, y: -s.adjustedContentInset.top), animated: false)
            await dormi(0.15)
            let prima = Double(s.contentOffset.y)
            await dita([Self.strada(CGPoint(x: x, y: 560), CGPoint(x: x + 4, y: 380), durata: 0.2, fermo: (0.01, 0.06))])
            await dormi(0.12)
            let dopo = Double(s.contentOffset.y)
            esito("sezione-scorre", ["x": x, "punti": dopo - prima, "modo": "\(g.naviga.modo)"])
            await fermo(per: 0.25)
        }
        // un tocco vicino al bordo arriva alla sezione? (si guarda chi riceve il dito)
        await pulito()
        // tre sezioni aperte: dal bordo si passa alla vicina
        await apri(.meteo); await apri(.spesa); await apri(.costi)
        for (lato, x) in [("destro", 391.0), ("destro", 380), ("destro", 374), ("destro", 370), ("sinistro", 2), ("sinistro", 12), ("sinistro", 19), ("sinistro", 24)] {
            for gradi in [0.0, 25, 40] {
                let prima = g.pila.voceDavanti?.sezione.nome ?? "-"
                let v = lato == "destro" ? -1.0 : 1.0, a = gradi * .pi / 180
                await dita([Self.strada(CGPoint(x: x, y: 430), CGPoint(x: x + v * 200 * cos(a), y: 430 - 200 * sin(a)), durata: 0.2)])
                await fermo(per: 0.35)
                let dopo = g.pila.voceDavanti?.sezione.nome ?? "-"
                esito("sezione-bordo", ["lato": lato, "x": x, "gradi": gradi, "da": prima, "a": dopo, "cambia": prima != dopo])
                if dopo == "-" { await apri(.costi) }
            }
        }
        await pulito()
    }

    // MARK: le fasce che richiamano le tab restano al loro posto?

    /// Le tab aperte e richiuse dopo tempi diversi: un secondo dopo la fascia invisibile c'è ancora (il suo riquadro non è zero) e lo swipe richiama la tab?
    func provaFasce() async {
        guard let g = ganci else { return }
        let w = Double(FasciaAlta.finestra?.bounds.width ?? 393)
        func stato() -> [String: Any] {
            ["alta": Self.quadro(GestoFascia.filo.rett), "bassa": Self.quadro(GestoFascia.pagine.rett), "spenta": GestoFascia.filo.spenta, "su": Pagine.condivisa.su, "aperta": Filo.condiviso.aperta]
        }
        func swipe(_ chi: String) async -> Bool {
            if chi == "alta" {
                await dita([Self.strada(CGPoint(x: w - 2, y: 150), CGPoint(x: w - 92, y: 150), durata: 0.3)])
                await dormi(0.15)
                return Filo.condiviso.aperta
            }
            await dita([Self.strada(CGPoint(x: 2, y: 500), CGPoint(x: 92, y: 500), durata: 0.3)])
            await dormi(0.15)
            return Pagine.condivisa.su
        }
        for dopo in [0.05, 0.12, 0.2, 0.26, 0.3, 0.34, 0.4, 0.6] {
            for giro in 0..<3 {
                await pulito(); await dormi(0.5)
                _ = Filo.condiviso.richiama(muto: true)
                await dormi(dopo)
                Filo.condiviso.rimandaVia()
                await dormi(1.2)
                var v = stato(); v["dopo"] = dopo; v["giro"] = giro; v["chi"] = "alta"; v["swipe"] = await swipe("alta")
                esito("fasce", v)
                await pulito(); await dormi(0.5)
                Pagine.condivisa.apri(davanti: 0)
                await dormi(dopo)
                Pagine.condivisa.chiudi(muto: true)
                await dormi(1.2)
                v = stato(); v["dopo"] = dopo; v["giro"] = giro; v["chi"] = "bassa"; v["swipe"] = await swipe("bassa")
                esito("fasce", v)
            }
        }
        // una sezione aperta e richiusa
        for dopo in [0.15, 0.35, 0.6, 1.2] {
            await pulito(); await dormi(0.5)
            g.jarvis.repartoRichiesto = .meteo
            await dormi(dopo)
            g.chiudiSezioni()
            await dormi(1.5)
            var v = stato(); v["dopo"] = dopo; v["chi"] = "sezione"; v["davanti"] = g.pila.voceDavanti?.sezione.nome ?? "-"
            v["swipe-alta"] = await swipe("alta")
            if Filo.condiviso.aperta { Filo.condiviso.rimandaVia(); await dormi(0.8) }
            v["swipe-bassa"] = await swipe("bassa")
            esito("fasce", v)
        }
        await pulito()
    }

    // MARK: le sezioni sfogliate in fretta dai bordi

    /// Tre sezioni aperte e due swipe di fila dallo stesso bordo, il secondo che si appoggia `pausa` secondi dopo il primo: quante sezioni sono passate, e se
    /// è uscita la tab bassa. A 430 il bordo sinistro è anche il posto della fascia di PAGINE, a 330 no.
    func provaSvelta() async {
        guard let g = ganci else { return }
        await apri(.meteo); await apri(.spesa); await apri(.costi)
        await fermo(per: 0.6)
        let giro = g.pila.voci.map(\.id)
        for (lato, x, y) in [("sinistro", 4.0, 430.0), ("sinistro", 4, 330), ("destro", 389, 430)] {
            for pausa in [0.0, 0.05, 0.1, 0.2, 0.3, 0.45, 0.6] {
                for volta in 0..<3 {
                    if Pagine.condivisa.su { Pagine.condivisa.chiudi(muto: true) }
                    if g.pila.voceDavanti == nil { await apri(.costi) }
                    await dormi(1)
                    let prima = g.pila.davanti.flatMap { giro.firstIndex(of: $0) } ?? -1
                    let v = lato == "destro" ? -1.0 : 1.0
                    // due comandi separati: in uno solo XCTest toglie il tempo fra un dito e l'altro. La pausa vera si legge dal registro (T su → T giu)
                    await dita([Self.strada(CGPoint(x: x, y: y), CGPoint(x: x + v * 190, y: y), durata: 0.12)])
                    if pausa > 0 { await dormi(pausa) }
                    segna("I", "secondo swipe")
                    await dita([Self.strada(CGPoint(x: x, y: y), CGPoint(x: x + v * 190, y: y), durata: 0.2)])
                    await dormi(1)
                    let poi = g.pila.davanti.flatMap { giro.firstIndex(of: $0) } ?? -1
                    let passate = prima < 0 || poi < 0 ? -1 : lato == "destro" ? ((poi - prima) % 3 + 3) % 3 : ((prima - poi) % 3 + 3) % 3
                    esito("svelta", ["lato": lato, "y": y, "pausa": pausa, "volta": volta, "passate": passate, "tab": Pagine.condivisa.su, "modo": "\(g.naviga.modo)"])
                }
            }
        }
        await pulito()
    }

    // MARK: «Chiudi» in una sezione vera, e il tocco subito dopo un altro gesto

    func provaChiudi() async {
        guard let g = ganci, let w = FasciaAlta.finestra else { return }
        for r in [Reparto.costi, .meteo] {
            var foto = false
            for (dx, dy) in [(0.0, 0.0), (0, -20), (0, -16), (0, -12), (0, -8), (0, 8), (0, 12), (0, 16), (0, 20), (-18, 0), (-26, 0), (12, 0), (20, 0), (28, 0)] {
                if g.pila.voceDavanti == nil { await apri(r) }
                if !foto { foto = true; await comanda(["foto": "chiudi-" + r.rawValue]); await comanda(["censimento": "chiudi-" + r.rawValue], attesa: 60) }
                // 29 dic: la pagina che scendeva può scrivere per ultima dove finiva la sua testata, fuori dallo schermo
                let letto = Double(TendinaOvunque.fondoTestata ?? 103), fondo = letto < 200 ? letto : 103, x = Double(w.bounds.width) - 38 + dx, y = fondo - 22 + dy
                await tocco(CGPoint(x: x, y: y), durata: 0.05)
                await dormi(0.55)
                esito("chiudi", ["reparto": r.rawValue, "dx": dx, "dy": dy, "x": x, "y": y, "testata": letto, "chiude": g.pila.voceDavanti == nil])
            }
            g.chiudiSezioni()
            await dormi(0.6)
        }
    }

    /// Dopo un pizzico o la ruota, il tocco che arriva subito: da quando vale?
    func provaSubito() async {
        guard let g = ganci else { return }
        let vera = g.palco.apri, f = g.palco.fisica
        g.palco.apri = { k in RegistaTocco.condiviso.preso("icona\(k)") }
        for dopo in [0.05, 0.12, 0.2, 0.3, 0.4, 0.55] {
            // il pizzico che fa uscire i cinque cerchi, poi un dito su un cerchio
            _ = g.palco.comando(.icone); await fermo(per: 0.2); presi = []
            await pizzico(sulPalco(0, 0), da: 120, a: 200, durata: 0.2)
            await dormi(dopo)
            let c = f.cerchi[2]
            await tocco(sulPalco(c.x, c.y), durata: 0.05)
            await fermo(per: 0.25)
            esito("subito-pizzico", ["dopo": dopo, "aperto": f.cerchi[2].meta == 1, "vista": f.vista])
            // la ruota dentro un cerchio aperto, poi un dito su un'icona
            _ = g.palco.comando(.apri(f.cerchi[1].nome)); await fermo(per: 0.3); presi = []
            let q = f.cerchi[1], a0 = -0.6, r0 = q.r * 0.64
            await dita([Self.strada(sulPalco(q.x + r0 * cos(a0), q.y + r0 * sin(a0)), sulPalco(q.x + r0 * cos(a0 + 1.2), q.y + r0 * sin(a0 + 1.2)), durata: 0.2)])
            await dormi(dopo)
            let p = f.nelCerchio(f.cerchi[1], 2)
            await tocco(sulPalco(p.x, p.y), durata: 0.05)
            await dormi(0.08)
            esito("subito-ruota", ["dopo": dopo, "aperta": presi.first ?? "niente"])
            // la ruota grande, poi un dito su un'icona
            _ = g.palco.comando(.icone); await fermo(per: 0.2); g.palco.ruota.azzera(); await fermo(); presi = []
            let b0 = 0.2
            await dita([Self.strada(sulPalco(160 * cos(b0), 160 * sin(b0)), sulPalco(160 * cos(b0 + 0.9), 160 * sin(b0 + 0.9)), durata: 0.18)])
            await dormi(dopo)
            await tocco(sulPalco(0, -160), durata: 0.05)
            await dormi(0.08)
            esito("subito-anello", ["dopo": dopo, "aperta": presi.first ?? "niente", "scelta": g.palco.ruota.scelta])
            g.palco.ruota.azzera(); await fermo()
        }
        _ = g.palco.comando(.icone); await fermo(per: 0.2)
        g.palco.apri = vera
    }

    // MARK: la PILA

    func provaPila() async {
        guard let g = ganci else { return }
        await apri(.meteo); await apri(.spesa); await apri(.costi)
        for d in [0.0, 4, 7, 8, 9, 10, 12] {
            if g.naviga.modo != .sfoglio { await naviga(.sfoglio) }
            guard g.naviga.modo == .sfoglio else { esito("pila-tocco", ["errore": "non aperta", "d": d]); break }
            await tocco(CGPoint(x: 230, y: 430), scivola: CGPoint(x: d * 0.8, y: d * 0.6), durata: 0.08)
            await dormi(0.05)
            let scelta = g.naviga.scelta != nil
            await fermo(per: 0.4)
            esito("pila-tocco", ["d": d, "apre": scelta, "modo": "\(g.naviga.modo)"])
        }
        // con la PILA davanti, un tocco fuori dalle pagine, dove sotto c'è il campo di JARVIS: torna a JARVIS e la tastiera resta giù
        for giro in 0..<3 {
            if g.naviga.modo != .sfoglio { if g.pila.voceDavanti == nil { await apri(.costi) }; await naviga(.sfoglio) }
            let c = "\(g.naviga.modo)"
            await tocco(CGPoint(x: 196, y: 786))
            await dormi(0.7)
            esito("pila-campo", ["giro": giro, "prima": c, "poi": "\(g.naviga.modo)", "tastiera": g.tastiera()])
            if g.tastiera() { g.scrivi(false); await dormi(0.6) }
        }
        if g.naviga.modo == .sfoglio { await naviga(.esci) }
        // un tocco mentre la pagina si muove: poco su dal basso (torna giù), le pagine che si formano, il passaggio dal bordo. Dietro non deve sentire niente
        for (chi, a, b, durata) in [("torna", CGPoint(x: 196, y: 780), CGPoint(x: 196, y: 735), 0.3), ("forma", CGPoint(x: 196, y: 780), CGPoint(x: 196, y: 480), 0.5), ("bordo", CGPoint(x: 389, y: 430), CGPoint(x: 199, y: 430), 0.12)] {
            for giro in 0..<4 {
                if g.naviga.modo == .sfoglio { await naviga(.esci) }
                await apri(.costi); await dormi(0.5)
                await dita([Self.strada(a, b, durata: durata, fermo: (0.01, chi == "forma" ? 0.25 : 0.01))])
                let c = "\(g.naviga.modo)"
                await tocco(CGPoint(x: 196, y: 786), durata: 0.05)
                let q = "\(g.naviga.modo)"
                await dormi(0.9)
                esito("tocco-dietro", ["chi": chi, "giro": giro, "prima": c, "durante": q, "poi": "\(g.naviga.modo)", "tastiera": g.tastiera(), "davanti": g.pila.voceDavanti?.sezione.nome ?? "-"])
                if g.tastiera() { g.scrivi(false); await dormi(0.8) }
            }
        }
        // su dal basso: quanto e quanto veloce per arrivare alle pagine o al reattore
        for (corsa, durata) in [(60.0, 0.10), (60, 0.06), (80, 0.08), (120, 0.12), (120, 0.07), (200, 0.2), (260, 0.45), (200, 0.6), (90, 0.4), (30, 0.05)] {
            if g.naviga.modo == .sfoglio { await naviga(.esci) }
            if g.pila.voceDavanti == nil { await apri(.costi) }
            await dita([Self.strada(CGPoint(x: 196, y: 790), CGPoint(x: 196, y: 790 - corsa), durata: durata)])
            await dormi(0.05)
            let subito = "\(g.naviga.modo)"
            await fermo(per: 0.5)
            esito("su-dal-basso", ["corsa": corsa, "durata": durata, "subito": subito, "poi": "\(g.naviga.modo)", "davanti": g.pila.voceDavanti?.sezione.nome ?? "-"])
        }
        await pulito()
    }

    // MARK: 26 dic, sera · i tre tasti con la stessa proporzione e i tocchi leggeri

    /// Un elemento sullo schermo, dal censimento di XCTest: il più piccolo che ha quella scritta.
    private func trova(_ scritta: String, _ nome: String) async -> CGRect? {
        await comanda(["censimento": nome], attesa: 60)
        guard let d = try? Data(contentsOf: Self.cartella.appendingPathComponent("censimento-\(nome).json")),
              let v = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]] else { return nil }
        var migliore: CGRect?
        for e in v {
            guard let n = e["n"] as? String, n.contains(scritta), let t = (e["t"] as? NSNumber)?.intValue, t == 9 || t == 39 || t == 40,
                  let f = (e["f"] as? [NSNumber])?.map({ $0.doubleValue }), f.count == 4 else { continue }
            let r = CGRect(x: f[0], y: f[1], width: f[2], height: f[3])
            if migliore.map({ r.width * r.height < $0.width * $0.height }) ?? true { migliore = r }
        }
        return migliore
    }

    func provaTasti() async {
        guard let g = ganci, let w = FasciaAlta.finestra else { return }
        // la tab bassa: grande e piccola, foto e misure
        func bassa(piccola: Bool) async {
            if !Pagine.condivisa.su { Pagine.condivisa.apri(davanti: 0); await dormi(0.9) }
            if Pagine.condivisa.piccola != piccola { Pagine.condivisa.stringi(piccola); await dormi(0.6) }
        }
        for piccola in [false, true] {
            await bassa(piccola: piccola)
            await comanda(["foto": piccola ? "bassa-piccola" : "bassa-grande"])
            esito("misure-bassa", ["piccola": piccola, "tab": Self.quadro(Pagine.condivisa.rett), "tasti": Self.quadro(Pagine.condivisa.rettTasti),
                                   "zona": Self.quadro(Pagine.condivisa.zona()), "rigaMin": Double(Pagine.condivisa.rigaMin)])
        }
        // ogni tasto: al centro, ai lati fin quasi alla metà della distanza dal vicino, sopra e sotto
        for (k, nome) in ["chiudi", "riduci", "apri"].enumerated() {
            for (dx, dy) in [(0.0, 0.0), (-7.5, 0), (7.5, 0), (0, -18), (0, 11), (-7.5, -14), (7.5, 10)] {
                await bassa(piccola: nome == "apri")
                let t = Pagine.condivisa.rettTasti
                Aptica.colpiBanco = 0; presi = []
                await tocco(CGPoint(x: Double(t.minX) + 5.5 + Double(k) * 16.5 + dx, y: Double(t.midY) + dy))
                await dormi(0.55)
                let p = Pagine.condivisa
                let che = !p.su ? "chiudi" : (p.piccola ? "riduci" : "apri")
                esito("tasti-bassa", ["tasto": nome, "dx": dx, "dy": dy, "fatto": che, "leggeri": Aptica.colpiBanco, "conClick": presi.filter { $0 == "tick" }.count])
                if !p.su { await dormi(0.4) }
            }
        }
        if Pagine.condivisa.su { Pagine.condivisa.chiudi(muto: true); await dormi(0.5) }
        // la tab alta
        func alta(grande: Bool) async {
            if !Filo.condiviso.aperta { _ = Filo.condiviso.richiama(muto: true); await dormi(0.9) }
            if Filo.condiviso.fuoco != grande { if grande { Filo.condiviso.apri() } else { Filo.condiviso.riduci() }; await dormi(0.6) }
        }
        Filo.condiviso.mostra("prova-1", titolo: "Prova", riga: "una riga di prova\nuna seconda riga\nuna terza riga", sezione: "Meteo", suono: false)
        await dormi(0.8)
        for grande in [true, false] {
            await alta(grande: grande)
            await comanda(["foto": grande ? "alta-grande" : "alta-piccola"])
            esito("misure-alta", ["grande": grande, "tab": Self.quadro(Filo.condiviso.rettScheda), "tasti": Self.quadro(Filo.condiviso.rettTasti)])
        }
        for (k, nome) in ["chiudi", "riduci", "apri"].enumerated() {
            for (dx, dy) in [(0.0, 0.0), (-11, 0), (11, 0), (0, -16), (0, 13)] {
                await alta(grande: nome != "apri")
                let t = Filo.condiviso.rettTasti
                Aptica.colpiBanco = 0; presi = []
                await tocco(CGPoint(x: Double(t.minX) + 8 + Double(k) * 24 + dx, y: Double(t.midY) + dy))
                await dormi(0.55)
                let che = !Filo.condiviso.aperta ? "chiudi" : (Filo.condiviso.fuoco ? "apri" : "riduci")
                esito("tasti-alta", ["tasto": nome, "dx": dx, "dy": dy, "fatto": che, "leggeri": Aptica.colpiBanco, "conClick": presi.filter { $0 == "tick" }.count])
                if !Filo.condiviso.aperta { await dormi(0.4) }
            }
        }
        await pulito()
        // le due insieme, per confrontarle in una foto sola
        await bassa(piccola: false)
        await alta(grande: true)
        await comanda(["foto": "tutte-e-due"])
        await pulito()
        // SOS in Cuore, «Apri Mail» in Email: i tasti veri nelle sezioni vere
        for (r, scritta, nome) in [(Reparto.cuore, "SOS", "sos"), (.email, "Apri Mail", "mail")] {
            await apri(r, attesa: 3)
            await dormi(2)
            var posto = await trova(scritta, nome)
            for _ in 0..<6 {
                guard posto.map({ $0.midY > w.bounds.height - 90 }) ?? true else { break }
                await dita([Self.strada(CGPoint(x: w.bounds.midX, y: 640), CGPoint(x: w.bounds.midX, y: 300), durata: 0.35, fermo: (0.02, 0.15))])
                await dormi(0.9)
                posto = await trova(scritta, nome)
            }
            guard let q = posto else { esito("tocco-leggero", ["dove": nome, "errore": "non trovato"]); continue }
            await comanda(["foto": nome])
            Aptica.colpiBanco = 0; presi = []
            await tocco(CGPoint(x: q.midX, y: q.midY))
            await dormi(1.2)
            await comanda(["foto": nome + "-dopo"])
            esito("tocco-leggero", ["dove": nome, "rett": Self.quadro(q), "leggeri": Aptica.colpiBanco, "conClick": presi.filter { $0 == "tick" }.count])
            await tocco(CGPoint(x: 40, y: 70))                                     // via la domanda di iOS, senza dire sì
            await dormi(1)
            g.chiudiSezioni()
            await dormi(0.8)
        }
        // l'allarme di Bea: i tre tasti
        let prima = UserDefaults.standard.string(forKey: "numeroBea")
        UserDefaults.standard.set("3330000000", forKey: "numeroBea")
        g.palco.libera(false)
        campione = 200
        await dormi(2.5)
        await comanda(["foto": "bea"])
        for scritta in ["CHIAMA BEA", "PORTAMI DA LEI", "Chiama il 112"] {
            guard let q = await trova(scritta, "bea") else { esito("tocco-leggero", ["dove": scritta, "errore": "non trovato"]); continue }
            Aptica.colpiBanco = 0; presi = []
            await tocco(CGPoint(x: q.midX, y: q.midY))
            await dormi(1.2)
            esito("tocco-leggero", ["dove": scritta, "rett": Self.quadro(q), "leggeri": Aptica.colpiBanco,
                                    "conClick": presi.filter { $0 == "tick" }.count, "fatto": presi.filter { $0 != "tick" }.joined(separator: ",")])
        }
        await comanda(["foto": "bea-112"])
        await tocco(CGPoint(x: 40, y: 70))
        await dormi(1)
        campione = nil
        UserDefaults.standard.set(prima, forKey: "numeroBea")
        await dormi(0.5)
        g.palco.libera(true)
    }

    // MARK: alla velocità di una mano

    /// Le due tab coi gesti alla velocità vera (26 dic, notte: fino a ieri il simulatore consegnava ogni gesto in 83 ms).
    func provaMano() async {
        guard let g = ganci else { return }
        let f = Filo.condiviso, p = Pagine.condivisa
        func davanti() -> String { g.pila.voceDavanti?.sezione.nome ?? "-" }
        func gira() -> Double { Double(g.palco.ruota.giro) }
        let corta = "una riga di prova\nuna seconda riga\nuna terza riga"
        let lunga = (1...16).map { "riga numero \($0) della prova" }.joined(separator: "\n")
        /// La tab alta da capo: una notifica di tre righe, grande, a misura normale.
        func alta(_ testo: String) async {
            if !g.pila.voci.isEmpty { g.chiudiSezioni(); await dormi(1) }
            _ = f.togliTutti()
            f.scala = 1
            await dormi(0.4)
            f.mostra("prova-1", titolo: "Prova", riga: testo, sezione: "Meteo", suono: false, resta: true)
            await dormi(1)
            presi = []
        }
        func traccia(_ chi: String, verso: Double, _ gesto: [Punto]) async -> [String: Any] {
            Self.traccia = []; Self.registra = true
            await dita([gesto])
            Self.registra = false
            return Self.riassunto(chi, verso: verso)
        }

        // 1 · la alta, via con calma: la notifica resta da richiamare
        for (durata, fine) in [(0.2, 90.0), (0.3, 90.0), (0.45, 90.0), (0.7, 90.0), (0.45, 109.0), (0.45, 60.0), (0.3, 40.0)] {
            await alta(corta)
            let q = f.rettScheda, mx = Double(q.midX), my = Double(q.minY)
            let segue = await traccia("alta", verso: 1, Self.strada(CGPoint(x: mx - 60, y: my + 84), CGPoint(x: mx + fine, y: my + 88), durata: durata, fermo: (0.02, 0.25)))
            await dormi(1)
            let via = !f.aperta, quanti = f.argomenti.count
            if via { _ = f.richiama(muto: true); await dormi(0.8) }
            esito("mano-alta-via", ["durata": durata, "fine": fine, "via": via, "argomenti": quanti, "vuota": f.vuota, "davanti": davanti(), "presi": presi.joined(separator: ","), "segue": segue])
        }
        // 2 · la alta tirata a metà: torna al suo posto, niente fissata né aperta
        for durata in [0.3, 0.8] {
            await alta(corta)
            let q = f.rettScheda, mx = Double(q.midX), my = Double(q.minY)
            let segue = await traccia("alta", verso: 1, Self.strada(CGPoint(x: mx - 60, y: my + 84), CGPoint(x: mx, y: my + 86), durata: durata, fermo: (0.02, 0.15)))
            await dormi(0.8)
            esito("mano-alta-meta", ["durata": durata, "aperta": f.aperta, "argomenti": f.argomenti.count, "x": [Double(q.minX), Double(f.rettScheda.minX)], "fisso": f.visti.first?.fisso ?? false, "davanti": davanti(), "segue": segue])
        }
        // 3 · a sinistra: chiude l'argomento
        for durata in [0.25, 0.6] {
            await alta(corta)
            let q = f.rettScheda, mx = Double(q.midX), my = Double(q.minY)
            await dita([Self.strada(CGPoint(x: mx + 50, y: my + 84), CGPoint(x: mx - 60, y: my + 88), durata: durata)])
            await dormi(1)
            esito("mano-alta-sinistra", ["durata": durata, "argomenti": f.argomenti.count, "vuota": f.vuota, "davanti": davanti(), "presi": presi.joined(separator: ",")])
        }
        // 4 · il tocco di una mano sulla riga, la pressione, la testata
        for (durata, dx, dy) in [(0.1, 0.0, 0.0), (0.14, 2.0, 2.0), (0.2, 3.0, 3.0)] {
            await alta(corta)
            let q = f.rettScheda, a = CGPoint(x: q.midX - 40, y: q.minY + 84)
            await dita([Self.strada(a, CGPoint(x: Double(a.x) + dx, y: Double(a.y) + dy), durata: durata)])
            await dormi(1.4)
            esito("mano-alta-tocco", ["durata": durata, "scivola": dx, "davanti": davanti(), "presi": presi.joined(separator: ",")])
        }
        await alta(corta)
        do {
            let q = f.rettScheda, a = CGPoint(x: q.midX - 40, y: q.minY + 84)
            let ferma: [Punto] = [(t: 0.0, x: Double(a.x), y: Double(a.y)), (t: 0.7, x: Double(a.x), y: Double(a.y))]
            await dita([ferma])
            await dormi(0.8)
            esito("mano-alta-pressione", ["fisso": f.visti.first?.fisso ?? false, "davanti": davanti()])
        }
        // 5 · la lista lunga scorre, e non apre né fissa
        for durata in [0.2, 0.5, 0.9] {
            await alta(lunga)
            let q = f.rettScheda
            guard let l = listaIn(q) else { esito("mano-alta-lista", ["errore": "nessuna lista"]); break }
            await dita([Self.strada(CGPoint(x: q.midX, y: q.maxY - 26), CGPoint(x: q.midX + 5, y: q.maxY - 146), durata: durata)])
            await dormi(0.7)
            esito("mano-alta-lista", ["durata": durata, "punti": Double(l.contentOffset.y), "fisso": f.visti.first?.fisso ?? false, "aperta": f.aperta, "davanti": davanti()])
        }
        // 6 · lo zoom: a casa, con un dito fuori, con la bassa aperta, sopra una sezione; poi la parte ingrandita sotto il dito; poi si stringe
        for caso in ["casa", "fuori", "bassa", "sezione"] {
            await alta(corta)
            if caso == "sezione" { await apri(.meteo); await dormi(1) }
            if caso == "bassa" { p.apri(davanti: 0); await dormi(1) }
            presi = []
            let q = f.rettScheda, x = Double(q.midX) - 16, y = Double(q.midY), g0 = gira()
            var uno: [Punto] = Self.strada(CGPoint(x: x, y: y), CGPoint(x: x - 60, y: y - 6), durata: 0.7)
            var due: [Punto] = Self.strada(CGPoint(x: x + 32, y: y), CGPoint(x: x + 92, y: y + 6), durata: 0.7)
            if caso == "fuori" {
                let sotto = Double(q.maxY)
                uno = Self.strada(CGPoint(x: x, y: y + 10), CGPoint(x: x, y: y - 30), durata: 0.7)
                due = Self.strada(CGPoint(x: x, y: sotto + 30), CGPoint(x: x, y: sotto + 130), durata: 0.7)
            }
            await dita([uno, due])
            await dormi(0.9)
            let grande = Double(f.scala), r = f.rettScheda, tira = Double(g.tendina().tira), g1 = gira()
            await comanda(["foto": "mano-zoom-" + caso])
            // un dito sulla parte che prima era fuori dalla tab
            var gira2 = g1
            if grande > 1.2 {
                await dita([Self.strada(CGPoint(x: Double(r.minX) + 18, y: Double(r.maxY) - 12), CGPoint(x: Double(r.minX) + 22, y: Double(r.maxY) - 62), durata: 0.4)])
                await dormi(0.6)
                gira2 = gira()
            }
            let cx = Double(f.rettScheda.midX), cy = Double(f.rettScheda.minY) + 70
            await dita([Self.strada(CGPoint(x: cx - 90, y: cy), CGPoint(x: cx - 16, y: cy), durata: 0.7), Self.strada(CGPoint(x: cx + 90, y: cy), CGPoint(x: cx + 16, y: cy), durata: 0.7)])
            await dormi(0.9)
            esito("mano-alta-zoom", ["caso": caso, "grande": grande, "piccola": Double(f.scala), "prima": Self.quadro(q), "dopo": Self.quadro(r), "aperta": f.aperta, "argomenti": f.argomenti.count,
                                     "ruota": [g0, g1, gira2, gira()], "tendina": tira, "davanti": davanti(), "presi": presi.joined(separator: ",")])
            f.scala = 1
            if p.su { p.chiudi(muto: true); await dormi(0.6) }
        }
        // 7 · il richiamo dal bordo destro
        for (durata, dy) in [(0.2, 0.0), (0.45, 0), (0.45, 24), (0.45, -30), (0.7, 10), (0.7, -10), (1.0, 0), (1.0, 20)] {
            await alta(corta)
            f.rimandaVia(); await dormi(0.8)
            let b = GestoFascia.filo.rett, y0 = Double(b.midY) + dy
            await dita([Self.strada(CGPoint(x: 389, y: y0), CGPoint(x: 280, y: y0 + 8), durata: durata)])
            await dormi(0.8)
            esito("mano-alta-richiamo", ["durata": durata, "dy": dy, "aperta": f.aperta, "vuota": f.vuota, "davanti": davanti()])
        }
        _ = f.togliTutti()
        await dormi(0.5)

        // ── LA BASSA, con quattro pagine aperte
        await pulito()
        await apri(.meteo); await apri(.spesa); await apri(.costi); await apri(.briefing)
        await naviga(.aggancio)
        func bassa(_ i: Int, piccola: Bool = false) async {
            if g.pila.voceDavanti != nil { await naviga(.aggancio) }
            if p.su { p.chiudi(muto: true); await dormi(0.5) }
            p.apri(davanti: i); await dormi(0.7)
            if piccola { p.stringi(true); await dormi(0.5) }
            presi = []
        }
        // 8 · tirata a metà: segue il dito e torna; tirata tutta: va via
        for (dove, y, i) in [("testa", 34.0, 1), ("piede", 143.0, 1), ("carte finite", 85.0, 3)] {
            for (durata, quanto) in [(0.5, 44.0), (0.25, 44.0), (0.5, 100.0), (0.25, 100.0)] {
                await bassa(i)
                let q = p.rett, x = Double(q.midX) + 20
                let segue = await traccia("bassa", verso: -1, Self.strada(CGPoint(x: x, y: Double(q.minY) + y), CGPoint(x: x - quanto, y: Double(q.minY) + y + 3), durata: durata, fermo: (0.02, 0.1)))
                let dito = Self.riassunto("dito", verso: -1)
                await dormi(0.7)
                esito("mano-bassa-via", ["dove": dove, "durata": durata, "quanto": quanto, "su": p.su, "voci": g.pila.voci.count, "off": p.off, "davanti": davanti(), "segue": segue, "dito": dito])
            }
        }
        // 9 · piccola: tirata a metà, via, toccata
        for (durata, quanto) in [(0.5, 40.0), (0.3, 90.0), (0.12, 2.0)] {
            await bassa(1, piccola: true)
            let q = p.rett, x = Double(q.minX) + 46
            let segue = await traccia("bassa", verso: -1, Self.strada(CGPoint(x: x, y: Double(q.maxY) - 14), CGPoint(x: x - quanto, y: Double(q.maxY) - 13), durata: durata, fermo: (0.02, 0.1)))
            await dormi(0.7)
            esito("mano-bassa-piccola", ["durata": durata, "quanto": quanto, "su": p.su, "piccola": p.piccola, "davanti": davanti(), "segue": segue])
        }
        // 9 bis · piccola, toccata in ogni punto: si riapre (sui tre tasti fa il loro)
        for (y, xs) in [(34.0, [14.0, 40, 54, 79, 96, 112]), (50.0, [40.0, 66, 79, 96, 112]), (57.0, [14.0, 40, 62, 74, 84, 100, 116]), (66.0, [40.0, 79, 112])] {
            for x in xs {
                await bassa(1, piccola: true)
                let q = p.rett
                await tocco(CGPoint(x: Double(q.minX) + x, y: Double(q.minY) + y), durata: 0.09)
                await dormi(0.7)
                esito("mano-piccola-tocco", ["x": x, "y": y, "fatto": !p.su ? "chiusa" : (p.piccola ? "piccola" : "grande"), "davanti": davanti()])
            }
        }
        // piccola, tirata dalla metà destra della riga delle icone (sotto i tre tasti), e tenuta premuta
        for (durata, quanto) in [(0.4, 40.0), (0.3, 90.0)] {
            await bassa(1, piccola: true)
            let q = p.rett, x = Double(q.minX) + 90
            let segue = await traccia("bassa", verso: -1, Self.strada(CGPoint(x: x, y: Double(q.minY) + 57), CGPoint(x: x - quanto, y: Double(q.minY) + 58), durata: durata, fermo: (0.02, 0.1)))
            await dormi(0.7)
            esito("mano-piccola-destra", ["durata": durata, "quanto": quanto, "su": p.su, "piccola": p.piccola, "davanti": davanti(), "segue": segue])
        }
        await bassa(1, piccola: true)
        do {
            let q = p.rett, a = CGPoint(x: q.minX + 80, y: q.minY + 57)
            let ferma: [Punto] = [(t: 0.0, x: Double(a.x), y: Double(a.y)), (t: 0.7, x: Double(a.x), y: Double(a.y))]
            await dita([ferma])
            await dormi(0.7)
            esito("mano-piccola-pressione", ["fissa": p.fissa, "su": p.su, "piccola": p.piccola])
            if p.fissa { p.fissaOSgancia() }
        }
        // 10 · le carte: scorrono piano, si alzano a metà, si prendono
        for (i, dx, durata) in [(1, -36.0, 0.5), (2, 36.0, 0.5), (1, -30.0, 0.2)] {
            await bassa(i)
            let q = p.rett
            await dita([Self.strada(CGPoint(x: q.midX, y: q.minY + 85), CGPoint(x: Double(q.midX) + dx, y: Double(q.minY) + 86), durata: durata)])
            await dormi(1)
            esito("mano-bassa-carte", ["da": i, "dx": dx, "durata": durata, "off": p.off, "su": p.su, "davanti": davanti()])
        }
        await bassa(1)
        do {
            let q = p.rett
            await dita([Self.strada(CGPoint(x: q.midX, y: q.minY + 90), CGPoint(x: q.midX + 1, y: q.minY + 72), durata: 0.4, fermo: (0.02, 0.12))])
            await dormi(0.8)
            esito("mano-bassa-alza", ["quanto": 18, "voci": g.pila.voci.count, "su": p.su, "davanti": davanti()])
        }
        await bassa(1)
        do {
            let q = p.rett, a = CGPoint(x: q.midX, y: q.minY + 88)
            let ax = Double(a.x), ay = Double(a.y)
            Self.presaVista = false
            let guarda = Task { @MainActor in
                for _ in 0..<60 {
                    if Trascina.condiviso.attiva { Self.presaVista = true; break }
                    try? await Task.sleep(for: .milliseconds(25))
                }
            }
            let presa: [Punto] = [(t: 0.0, x: ax, y: ay), (t: 0.7, x: ax, y: ay), (t: 0.8, x: ax + 6, y: ay - 6), (t: 1.0, x: ax + 3, y: ay - 2)]
            await dita([presa])
            guarda.cancel()
            await dormi(1)
            esito("mano-bassa-presa", ["presa": Self.presaVista, "tornata": p.in3V.isEmpty, "voci": g.pila.voci.count, "su": p.su, "davanti": davanti()])
        }
        for d in [0.0, 3.0] {
            await bassa(1)
            let q = p.rett
            await dita([Self.strada(CGPoint(x: q.midX, y: q.minY + 85), CGPoint(x: Double(q.midX) + d, y: Double(q.minY) + 85 + d), durata: 0.12)])
            await dormi(1.2)
            esito("mano-bassa-apre", ["scivola": d, "davanti": davanti(), "su": p.su])
        }
        // 11 · lo zoom della bassa, e poi tirarla via da ingrandita
        await bassa(1)
        do {
            let q = p.rett, y = Double(q.midY) + 10
            await dita([Self.strada(CGPoint(x: Double(q.midX) - 14, y: y), CGPoint(x: Double(q.midX) - 40, y: y - 4), durata: 0.7), Self.strada(CGPoint(x: Double(q.midX) + 14, y: y), CGPoint(x: Double(q.midX) + 60, y: y + 4), durata: 0.7)])
            await dormi(0.9)
            let grande = Double(p.scala), r = p.rett
            await comanda(["foto": "mano-zoom-pagine"])
            let segue = await traccia("bassa", verso: -1, Self.strada(CGPoint(x: Double(r.midX), y: Double(r.maxY) - 16), CGPoint(x: Double(r.midX) - 44, y: Double(r.maxY) - 15), durata: 0.5, fermo: (0.02, 0.1)))
            await dormi(0.7)
            esito("mano-bassa-zoom", ["grande": grande, "prima": Self.quadro(q), "dopo": Self.quadro(r), "su": p.su, "off": p.off, "davanti": davanti(), "segue": segue])
            p.scala = 1
        }
        // 12 · il richiamo dal bordo sinistro
        for (durata, dy) in [(0.2, 0.0), (0.45, 0), (0.45, 60), (0.45, -60), (0.7, 30), (0.7, -30), (1.0, 0), (1.0, 40)] {
            await bassa(1)
            p.chiudi(muto: true); await dormi(0.6)
            let b = GestoFascia.pagine.rett, y0 = Double(b.midY) + dy
            await dita([Self.strada(CGPoint(x: 4, y: y0), CGPoint(x: 104, y: y0 + 8), durata: durata)])
            await dormi(0.8)
            esito("mano-bassa-richiamo", ["durata": durata, "dy": dy, "su": p.su, "davanti": davanti()])
        }
        await pulito()
    }

    /// La tab alta coi gesti lenti (il Mac di GitHub consegna pochi movimenti al secondo: un gesto svelto arriva in uno o due scatti) e le novità
    /// della MARK XVI che su un telefono, vero o finto, non si erano ancora viste: zoom a due dita, posto ai cerchi, rullo dei nomi.
    func provaLenta() async {
        guard let g = ganci else { return }
        let f = Filo.condiviso
        let corta = "una riga di prova\nuna seconda riga\nuna terza riga"
        func su() async {
            if !g.pila.voci.isEmpty { g.chiudiSezioni(); await dormi(1) }
            if !f.aperta { _ = f.richiama(muto: true); await dormi(0.9) }
            if !f.fuoco { f.apri(); await dormi(0.6) }
            presi = []
        }
        func davanti() -> String { g.pila.voceDavanti?.sezione.nome ?? "-" }
        f.mostra("prova-1", titolo: "Prova", riga: corta, sezione: "Meteo", suono: false, resta: true)
        await dormi(1)
        // 1 · via con lo swipe che parte da una riga: la sezione non si deve aprire
        for (durata, fine) in [(0.12, 90.0), (0.12, 90.0), (0.12, 60.0), (0.12, 109.0), (0.2, 90.0), (0.35, 90.0), (0.6, 90.0), (0.9, 90.0), (0.35, 109.0), (0.5, 50.0)] {
            await su()
            let q = f.rettScheda
            let mx: Double = Double(q.midX), my: Double = Double(q.minY)
            let da = CGPoint(x: mx - 60, y: my + 84), al = CGPoint(x: mx + fine, y: my + 86)
            let via: [Punto] = durata > 0.3 ? Self.lenta(da, al, durata: durata) : Self.strada(da, al, durata: durata)
            await dita([via])
            await dormi(1.2)
            esito("lenta-swipe", ["durata": durata, "fine": fine, "via": !f.aperta, "davanti": davanti(), "presi": presi.joined(separator: ",")])
        }
        // 2 · lo zoom: a casa, con un dito fuori, con la tab bassa aperta, sopra una sezione; poi si stringe
        for caso in ["casa", "fuori", "bassa", "sezione"] {
            await su()
            f.scala = 1
            if caso == "sezione" { await apri(.meteo); await dormi(1) }
            if caso == "bassa" { Pagine.condivisa.apri(davanti: 0); await dormi(1) }
            presi = []
            let q = f.rettScheda, x = Double(q.midX) - 16, y = Double(q.midY)
            if caso == "fuori" {
                let sotto: Double = Double(q.maxY)
                let uno: [Punto] = Self.lenta(CGPoint(x: x, y: y + 10), CGPoint(x: x, y: y - 30), durata: 0.9)
                let due: [Punto] = Self.lenta(CGPoint(x: x, y: sotto + 30), CGPoint(x: x, y: sotto + 130), durata: 0.9)
                await dita([uno, due])
            } else {
                let uno: [Punto] = Self.lenta(CGPoint(x: x, y: y), CGPoint(x: x - 60, y: y - 6), durata: 0.9)
                let due: [Punto] = Self.lenta(CGPoint(x: x + 32, y: y), CGPoint(x: x + 92, y: y + 6), durata: 0.9)
                await dita([uno, due])
            }
            await dormi(0.9)
            let grande = Double(f.scala)
            await comanda(["foto": "lenta-zoom-" + caso])
            let r = f.rettScheda, bassa = Pagine.condivisa.su ? Pagine.condivisa.rett : .zero
            let cx = Double(r.midX), cy = Double(r.minY) + 60
            let tre: [Punto] = Self.lenta(CGPoint(x: cx - 90, y: cy), CGPoint(x: cx - 16, y: cy), durata: 0.9)
            let quattro: [Punto] = Self.lenta(CGPoint(x: cx + 90, y: cy), CGPoint(x: cx + 16, y: cy), durata: 0.9)
            await dita([tre, quattro])
            await dormi(0.9)
            esito("lenta-zoom", ["caso": caso, "grande": grande, "tab": Self.quadro(r), "bassa": Self.quadro(bassa), "piccola": Double(f.scala), "aperta": f.aperta,
                                 "davanti": davanti(), "presi": presi.joined(separator: ",")])
            f.scala = 1
            if Pagine.condivisa.su { Pagine.condivisa.chiudi(muto: true); await dormi(0.6) }
        }
        // 3 · un cerchio aperto: PERCEPTION fa sparire la alta, BIOMETRICS stringe la bassa; chiusi, tornano
        await su()
        Pagine.condivisa.apri(davanti: 0)
        await dormi(1)
        for nome in ["", "PERCEPTION", "chiuso", "BIOMETRICS", "chiuso"] {
            if nome.isEmpty { _ = g.palco.comando(.cerchi) } else if nome == "chiuso" { _ = g.palco.comando(.chiudi(nil)); await dormi(0.3); _ = g.palco.comando(.cerchi) } else { _ = g.palco.comando(.apri(nome)) }
            await dormi(1.4)
            esito("lenta-cerchi", ["passo": nome.isEmpty ? "cerchi" : nome, "alta": TabDaParte.condivise.alta, "bassa": TabDaParte.condivise.bassa, "aperta": f.aperta, "pagine": Pagine.condivisa.su])
            if nome != "chiuso" { await comanda(["foto": "lenta-" + (nome.isEmpty ? "cerchi" : nome.lowercased())]) }
        }
        await comanda(["foto": "lenta-dopo-cerchi"])
        _ = g.palco.comando(.icone)
        Pagine.condivisa.chiudi(muto: true)
        await dormi(1)
        // 4 · il rullo dei nomi: toccata un'icona in alto la tab scende di 35 punti, poi torna
        if let p = g.dock.posto, g.dock.fila.count > 3 {
            await su()
            let prima = Double(f.rettScheda.minY)
            await tocco(CGPoint(x: Double(g.dock.fila[3]), y: Double(p.midY)))
            await dormi(0.7)
            let durante = Double(f.rettScheda.minY)
            await comanda(["foto": "lenta-rullo"])
            g.dock.lascia()
            await dormi(0.9)
            esito("lenta-rullo", ["prima": prima, "durante": durante, "dopo": Double(f.rettScheda.minY)])
        }
        // 5 · la lista lunga scorre
        f.mostra("prova-1", titolo: "Prova", riga: (1...16).map { "riga numero \($0) della prova" }.joined(separator: "\n"), sezione: "Meteo", suono: false, resta: true)
        await dormi(1)
        for x in [16.0, 60, 106, 160, 200] {
            await su()
            let q = f.rettScheda
            guard let l = listaIn(q) else { esito("lenta-scorre", ["errore": "nessuna lista"]); break }
            l.setContentOffset(.zero, animated: false)
            await dormi(0.2)
            let sx: Double = Double(q.minX) + x, sy: Double = Double(q.maxY)
            for svelto in [true, false] {
                l.setContentOffset(.zero, animated: false)
                await dormi(0.2)
                let da = CGPoint(x: sx, y: sy - 26), al = CGPoint(x: sx + 3, y: sy - 146)
                let corsa: [Punto] = svelto ? Self.strada(da, al, durata: 0.18) : Self.lenta(da, al, durata: 0.6)
                await dita([corsa])
                await dormi(0.5)
                esito("lenta-scorre", ["x": x, "svelto": svelto, "punti": Double(l.contentOffset.y), "alto": Double(l.contentSize.height - l.bounds.height), "aperta": f.aperta, "davanti": davanti()])
            }
        }
        // su iOS 27 la lista non scorreva: chi la tiene? Si spegne un gesto alla volta
        for senza in [1, 2, 4, 7, 0] {
            Self.senzaGesti = senza
            f.mostra("prova-1", titolo: "Prova", riga: (1...16).map { "riga numero \($0) della prova, senza \(senza)" }.joined(separator: "\n"), sezione: "Meteo", suono: false, resta: true)
            await dormi(1)
            let q = f.rettScheda
            guard let l = listaIn(q) else { esito("lenta-chi", ["senza": senza, "errore": "nessuna lista"]); continue }
            for svelto in [true, false] {
                l.setContentOffset(.zero, animated: false)
                await dormi(0.2)
                let da = CGPoint(x: Double(q.midX), y: Double(q.maxY) - 26), al = CGPoint(x: Double(q.midX) + 3, y: Double(q.maxY) - 146)
                let corsa: [Punto] = svelto ? Self.strada(da, al, durata: 0.18) : Self.lenta(da, al, durata: 0.6)
                await dita([corsa])
                await dormi(0.5)
                esito("lenta-chi", ["senza": senza, "svelto": svelto, "punti": Double(l.contentOffset.y)])
            }
        }
        Self.senzaGesti = 0
        // il confronto: la lista di una sezione, con gli stessi due gesti
        if f.aperta { f.rimandaVia(); await dormi(0.6) }
        await apri(.interprete)
        await dormi(1.5)
        if let w = FasciaAlta.finestra, let l = listaIn(w.bounds) {
            for svelto in [true, false] {
                l.setContentOffset(CGPoint(x: 0, y: -l.adjustedContentInset.top), animated: false)
                await dormi(0.2)
                let da = CGPoint(x: 200, y: 620), al = CGPoint(x: 203, y: 500)
                let corsa: [Punto] = svelto ? Self.strada(da, al, durata: 0.18) : Self.lenta(da, al, durata: 0.6)
                await dita([corsa])
                await dormi(0.5)
                esito("lenta-confronto", ["svelto": svelto, "punti": Double(l.contentOffset.y + l.adjustedContentInset.top)])
            }
        } else { esito("lenta-confronto", ["errore": "nessuna lista"]) }
        g.chiudiSezioni()
        await dormi(1)
        // 6 · la pressione lunga fissa, il tocco sulla testata non apre niente, lo swipe a sinistra chiude l'argomento
        f.mostra("prova-1", titolo: "Prova", riga: corta, sezione: "Meteo", suono: false, resta: true)
        await su()
        let q = f.rettScheda
        let px: Double = Double(q.midX), py: Double = Double(q.minY)
        let ferma: [Punto] = [(t: 0.0, x: px, y: py + 84), (t: 0.9, x: px, y: py + 84)]
        await dita([ferma])
        await dormi(0.8)
        esito("lenta-fissa", ["fisso": f.visti.first?.fisso ?? false, "davanti": davanti()])
        await su()
        await tocco(CGPoint(x: px + 14, y: py + 58))
        await dormi(0.9)
        esito("lenta-testata", ["davanti": davanti(), "presi": presi.joined(separator: ","), "aperta": f.aperta])
        await su()
        let sinistra: [Punto] = Self.strada(CGPoint(x: px + 60, y: py + 84), CGPoint(x: px - 60, y: py + 86), durata: 0.7)
        await dita([sinistra])
        await dormi(1)
        esito("lenta-sinistra", ["argomenti": f.visti.count, "davanti": davanti(), "presi": presi.joined(separator: ",")])
        _ = f.togliTutti()
        if f.aperta { f.rimandaVia() }
        await dormi(0.6)
    }

    /// La tab alta col dito vero (26 dic sera: prima di oggi sul simulatore non era mai comparsa): via con lo swipe, richiamo dal bordo,
    /// zoom a due dita (tutte e due dentro, una dentro e una fuori), il tocco sulla riga.
    func provaAlta() async {
        guard let g = ganci else { return }
        let f = Filo.condiviso
        func su() async {
            if !f.aperta { _ = f.richiama(muto: true); await dormi(0.8) }
            if !f.fuoco { f.apri(); await dormi(0.5) }
        }
        f.mostra("prova-1", titolo: "Prova", riga: "una riga di prova\nuna seconda riga\nuna terza riga", sezione: "Meteo", suono: false, resta: true)
        await dormi(1)
        await comanda(["foto": "alta-aperta"])
        esito("alta-misure", ["tab": Self.quadro(f.rettScheda), "tasti": Self.quadro(f.rettTasti), "fascia": Self.quadro(GestoFascia.filo.rett)])
        for y in [34.0, 60, 84] {
            await su()
            let q = f.rettScheda
            await dita([Self.strada(CGPoint(x: Double(q.midX) - 40, y: Double(q.minY) + y), CGPoint(x: Double(q.midX) + 90, y: Double(q.minY) + y + 4), durata: 0.16)])
            await dormi(0.6)
            let via = !f.aperta, r = GestoFascia.filo.rett
            if y == 34 { await comanda(["foto": "alta-via"]) }
            await dita([Self.strada(CGPoint(x: 389, y: Double(r.midY)), CGPoint(x: 290, y: Double(r.midY) + 6), durata: 0.12)])
            await dormi(0.8)
            esito("alta-swipe", ["y": y, "via": via, "fascia": Self.quadro(r), "tornata": f.aperta])
        }
        await comanda(["foto": "alta-richiamata"])
        for fuori in [false, true] {
            await su()
            f.scala = 1
            await dormi(0.5)
            let q = f.rettScheda
            let a = CGPoint(x: Double(q.midX) - 12, y: Double(q.midY))
            let b = fuori ? CGPoint(x: Double(q.midX) - 12, y: Double(q.maxY) + 26) : CGPoint(x: Double(q.midX) + 12, y: Double(q.midY) + 4)
            let a2 = fuori ? CGPoint(x: a.x, y: a.y - 40) : CGPoint(x: a.x - 46, y: a.y - 6)
            let b2 = fuori ? CGPoint(x: b.x, y: b.y + 46) : CGPoint(x: b.x + 46, y: b.y + 6)
            presi = []
            await dita([Self.strada(a, a2, durata: 0.3), Self.strada(b, b2, durata: 0.3)])
            await dormi(0.7)
            esito("alta-zoom", ["unoFuori": fuori, "scala": Double(f.scala), "aperta": f.aperta, "presi": presi.joined(separator: ","), "davanti": g.pila.voceDavanti?.sezione.nome ?? "-"])
            await comanda(["foto": fuori ? "alta-zoom-fuori" : "alta-zoom"])
        }
        f.scala = 1
        await su()
        await dormi(0.4)
        let q = f.rettScheda
        presi = []
        await tocco(CGPoint(x: Double(q.midX) - 30, y: Double(q.maxY) - 22))
        await dormi(1.4)
        esito("alta-riga", ["davanti": g.pila.voceDavanti?.sezione.nome ?? "-", "presi": presi.joined(separator: ","), "aperta": f.aperta])
        await comanda(["foto": "alta-riga"])
        g.chiudiSezioni()
        await dormi(0.8)
        if f.aperta { f.rimandaVia(); await dormi(0.5) }
        _ = f.togliTutti()
    }

    /// Solo «Apri Mail» nella sezione Email vera, e la tab alta: col palco sulle sole icone sta ripiegata, qui si prova a reattore solo.
    func provaMail() async {
        guard let g = ganci else { return }
        await apri(.email, attesa: 3)
        await dormi(2)
        if let q = await trova("Apri Mail", "mail") {
            await comanda(["foto": "mail"])
            for _ in 0..<2 {
                Aptica.colpiBanco = 0; presi = []
                await tocco(CGPoint(x: q.midX, y: q.midY))
                await dormi(1.5)
                esito("tocco-leggero", ["dove": "Apri Mail", "rett": Self.quadro(q), "leggeri": Aptica.colpiBanco,
                                        "conClick": presi.filter { $0 == "tick" }.count, "fatto": presi.filter { $0 != "tick" }.joined(separator: ",")])
            }
        } else { esito("tocco-leggero", ["dove": "Apri Mail", "errore": "non trovato"]) }
        g.chiudiSezioni()
        await dormi(0.8)
        _ = g.palco.comando(.reattore)
        await dormi(1)
        Filo.condiviso.mostra("prova-1", titolo: "Prova", riga: "una riga di prova\nuna seconda riga\nuna terza riga", sezione: "Meteo", suono: false)
        await dormi(1)
        if Filo.condiviso.rettScheda.width < 1, let q = await trova("FILO", "filo") { await tocco(CGPoint(x: q.midX, y: q.midY)); await dormi(1.2) }
        Pagine.condivisa.apri(davanti: 0)
        await dormi(1)
        await comanda(["foto": "tutte-e-due"])
        esito("misure-alta", ["tab": Self.quadro(Filo.condiviso.rettScheda), "tasti": Self.quadro(Filo.condiviso.rettTasti), "bassa": Self.quadro(Pagine.condivisa.rettTasti)])
        for (k, nome) in ["chiudi", "riduci", "apri"].enumerated().reversed() where Filo.condiviso.rettTasti.width > 1 {
            for dx in [0.0, -11, 11] {
                if !Filo.condiviso.aperta { _ = Filo.condiviso.richiama(muto: true); await dormi(1) }
                if nome == "apri" { Filo.condiviso.riduci() } else { Filo.condiviso.apri() }
                await dormi(0.6)
                let t = Filo.condiviso.rettTasti
                Aptica.colpiBanco = 0; presi = []
                await tocco(CGPoint(x: Double(t.minX) + 8 + Double(k) * 24 + dx, y: Double(t.midY)))
                await dormi(0.6)
                let che = !Filo.condiviso.aperta ? "chiudi" : (Filo.condiviso.fuoco ? "apri" : "riduci")
                esito("tasti-alta", ["tasto": nome, "dx": dx, "fatto": che, "leggeri": Aptica.colpiBanco, "conClick": presi.filter { $0 == "tick" }.count])
            }
        }
        _ = g.palco.comando(.icone)
        await dormi(0.8)
    }

    /// Il reattore piccolo con la tastiera su, e «Apri la pagina» nel visore delle foto.
    func provaPiccoli() async {
        guard let g = ganci else { return }
        for giro in 0..<3 {
            g.scrivi(true)
            await dormi(1.6)
            if giro == 0 { await comanda(["foto": "piccolo"]) }
            guard let q = await trova("Chiudi la tastiera", "piccolo") else { esito("tocco-leggero", ["dove": "reattore piccolo", "errore": "non trovato"]); break }
            Aptica.colpiBanco = 0; presi = []
            await tocco(CGPoint(x: q.midX + CGFloat(giro - 1) * 8, y: q.midY))
            await dormi(1)
            esito("tocco-leggero", ["dove": "reattore piccolo", "dx": (giro - 1) * 8, "rett": Self.quadro(q), "leggeri": Aptica.colpiBanco,
                                    "conClick": presi.filter { $0 == "tick" }.count, "tastiera": g.tastiera()])
            g.scrivi(false)
            await dormi(0.8)
        }
        g.palco.libera(false)
        campione = 201
        await dormi(2)
        await comanda(["foto": "visore"])
        if let q = await trova("Apri la pagina", "visore") {
            Aptica.colpiBanco = 0; presi = []
            await tocco(CGPoint(x: q.midX, y: q.midY))
            await dormi(2.5)
            await comanda(["foto": "visore-dopo"])
            esito("tocco-leggero", ["dove": "Apri la pagina", "rett": Self.quadro(q), "leggeri": Aptica.colpiBanco, "conClick": presi.filter { $0 == "tick" }.count])
        } else { esito("tocco-leggero", ["dove": "Apri la pagina", "errore": "non trovato"]) }
        campione = nil
        await dormi(0.6)
        g.palco.libera(true)
    }

    // MARK: le due tab

    func provaTab() async {
        guard let g = ganci else { return }
        await apri(.meteo); await apri(.spesa); await apri(.costi); await apri(.briefing)
        await naviga(.aggancio)
        func bassa() async {
            if g.pila.voceDavanti != nil { await naviga(.aggancio) }
            if !Pagine.condivisa.su { Pagine.condivisa.apri(davanti: 2); await dormi(0.45) }
            if Pagine.condivisa.piccola { Pagine.condivisa.stringi(false); await dormi(0.35) }
        }
        await bassa()
        await comanda(["foto": "tab-bassa"])
        let t = Pagine.condivisa.rettTasti, r = Pagine.condivisa.rett
        esito("tab-bassa", ["rett": Self.quadro(r), "tasti": Self.quadro(t)])
        // i tre tasti: centro e spostamenti
        for (k, nome) in ["chiudi", "riduci", "apri"].enumerated() {
            let cx = Double(t.minX) + 5.5 + Double(k) * 15
            for (dx, dy) in [(0.0, 0.0), (0, -8), (0, -12), (0, -16), (0, 8), (0, 12), (0, 16), (-6, 0), (6, 0), (-9, 0), (9, 0)] {
                await bassa()
                if nome == "apri" { Pagine.condivisa.stringi(true); await dormi(0.35) }
                let tt = Pagine.condivisa.rettTasti
                await tocco(CGPoint(x: cx + dx, y: Double(tt.midY) + dy))
                await dormi(0.3)
                let che = !Pagine.condivisa.su ? "chiudi" : (Pagine.condivisa.piccola ? "riduci" : "apri")
                esito("tab-bassa-tasti", ["tasto": nome, "dx": dx, "dy": dy, "fatto": che, "davanti": g.pila.voceDavanti?.sezione.nome ?? "-"])
            }
        }
        // la carta al centro: un tocco che scivola
        for d in [0.0, 3, 4, 5, 6, 7, 8, 10] {
            await bassa()
            let q = Pagine.condivisa.rett
            await tocco(CGPoint(x: q.midX, y: q.midY + 14), scivola: CGPoint(x: d * 0.8, y: d * 0.6), durata: 0.08)
            await dormi(0.6)
            esito("tab-bassa-carta", ["d": d, "apre": g.pila.voceDavanti?.sezione.nome ?? "-", "su": Pagine.condivisa.su])
        }
        // via con lo swipe a sinistra: da dove e quanto
        for (dove, y) in [("testa", 34.0), ("carte", 80), ("piede", 150)] {
            for d in [24.0, 36, 50, 70] {
                await bassa()
                let q = Pagine.condivisa.rett
                await dita([Self.strada(CGPoint(x: q.midX, y: q.minY + y), CGPoint(x: Double(q.midX) - d, y: Double(q.minY) + y), durata: 0.1)])
                await dormi(0.35)
                esito("tab-bassa-via", ["dove": dove, "d": d, "via": !Pagine.condivisa.su])
            }
        }
        if Pagine.condivisa.su { Pagine.condivisa.chiudi(muto: true); await dormi(0.3) }
        // la alta
        func alta() async {
            if !Filo.condiviso.aperta { _ = Filo.condiviso.richiama(muto: true); await dormi(0.45) }
            if !Filo.condiviso.fuoco { Filo.condiviso.apri(); await dormi(0.35) }
        }
        Filo.condiviso.mostra("prova-1", titolo: "Prova", riga: "una riga di prova\nuna seconda riga\nuna terza riga\nuna quarta riga\nuna quinta riga\nuna sesta riga\nuna settima riga\nuna ottava riga\nuna nona riga\nuna decima riga", sezione: "Meteo", suono: false)
        await alta()
        await comanda(["foto": "tab-alta"])
        let ta = Filo.condiviso.rettTasti, ra = Filo.condiviso.rettScheda
        esito("tab-alta", ["rett": Self.quadro(ra), "tasti": Self.quadro(ta)])
        for (k, nome) in ["chiudi", "riduci", "apri"].enumerated() {
            let cx = Double(ta.minX) + 8 + Double(k) * 24
            for (dx, dy) in [(0.0, 0.0), (0, -10), (0, -14), (0, -18), (0, 10), (0, 14), (0, 18), (-10, 0), (10, 0), (-14, 0), (14, 0)] {
                await alta()
                if nome == "apri" { Filo.condiviso.riduci(); await dormi(0.35) }
                let tt = Filo.condiviso.rettTasti
                await tocco(CGPoint(x: cx + dx, y: Double(tt.midY) + dy))
                await dormi(0.3)
                let che = !Filo.condiviso.aperta ? "chiudi" : (Filo.condiviso.fuoco ? "apri" : "riduci")
                esito("tab-alta-tasti", ["tasto": nome, "dx": dx, "dy": dy, "fatto": che, "davanti": g.pila.voceDavanti?.sezione.nome ?? "-"])
                if g.pila.voceDavanti != nil { await naviga(.aggancio) }
            }
        }
        // lo scorrimento della lista dentro la alta
        await alta()
        let q = Filo.condiviso.rettScheda
        for x in [12.0, 60, 106, 160, 204] {
            await alta()
            guard let s = listaIn(q) else { esito("tab-alta-scorre", ["errore": "nessuna lista"]); break }
            s.setContentOffset(.zero, animated: false)
            await dormi(0.1)
            await dita([Self.strada(CGPoint(x: Double(q.minX) + x, y: Double(q.maxY) - 30), CGPoint(x: Double(q.minX) + x + 3, y: Double(q.maxY) - 110), durata: 0.18, fermo: (0.01, 0.05))])
            await dormi(0.1)
            esito("tab-alta-scorre", ["x": x, "punti": Double(s.contentOffset.y), "aperta": Filo.condiviso.aperta])
            await fermo(per: 0.2)
        }
        await pulito()
    }
    func listaIn(_ r: CGRect) -> UIScrollView? {
        guard let w = FasciaAlta.finestra else { return nil }
        var trovate: [UIScrollView] = []
        func cerca(_ v: UIView) {
            if let s = v as? UIScrollView, s.contentSize.height > s.bounds.height + 10, r.insetBy(dx: -4, dy: -4).contains(s.convert(s.bounds, to: nil)) { trovate.append(s) }
            v.subviews.forEach(cerca)
        }
        cerca(w)
        return trovate.first
    }

    // MARK: 28 dic · la griglia che gira con le due tab aperte

    /// Le due tab spariscono nello stesso istante, la bassa non diventa mai piccola, e a ruota spenta tornano insieme dov'erano. Dove stava la bassa il
    /// dito è delle icone; tornata, è suo. I 10 secondi ripartono quando torna. Richiamata dal bordo con la ruota accesa si vede subito.
    func provaGriglia() async {
        guard let g = ganci else { return }
        let p = Pagine.condivisa, f = Filo.condiviso, tab = TabDaParte.condivise
        await apri(.meteo); await apri(.spesa); await apri(.costi); await apri(.briefing)
        await naviga(.aggancio)
        let vera = g.palco.apri
        g.palco.apri = { k in RegistaTocco.condiviso.preso("icona\(k)") }
        f.mostra("prova-griglia", titolo: "Prova", riga: "una riga di prova\nuna seconda riga", sezione: "Meteo", suono: false, resta: true)
        func davanti() -> String { g.pila.voceDavanti?.sezione.nome ?? "-" }
        func casa() async { if g.pila.voceDavanti != nil { await naviga(.aggancio) } }
        func aperte() async {
            await casa()
            if g.palco.ruota.vivo { g.palco.ruota.azzera() }
            if !f.aperta { _ = f.richiama(muto: true) }
            while p.chiusura != nil { await dormi(0.05) }                      // si sta chiudendo da sola: prima finisce
            if !p.su { p.apri(davanti: 1) }
            await dormi(0.8)
            presi = []
        }
        func chiuse() async {
            await casa()
            if p.su { p.chiudi(muto: true) }
            if f.aperta { f.rimandaVia() }
            await dormi(0.9)
        }
        func sullAnello(_ t: Double) -> CGPoint { sulPalco(160 * cos(t), 160 * sin(t)) }
        /// Il dito che gira la ruota lungo l'anello (in basso a destra, dove non ci sono tab); `sosta`: fermo alla fine, senza slancio.
        func corsa(_ da: Double, _ a: Double, _ durata: Double, sosta: Double = 0) -> [Punto] {
            let n: Int = max(5, Int(durata / 0.04))
            var v: [Punto] = []
            for i in 0...n {
                let u: Double = Double(i) / Double(n)
                let q: CGPoint = sullAnello(da + (a - da) * u)
                let t: Double = i == 0 ? 0 : 0.02 + durata * u
                v.append((t: t, x: Double(q.x), y: Double(q.y)))
            }
            if sosta > 0, let u = v.last { v.append((t: u.t + sosta, x: u.x, y: u.y)) }
            return v
        }
        func spenta() async {
            let fine = CACurrentMediaTime() + 7
            while g.palco.ruota.vivo, CACurrentMediaTime() < fine { await dormi(0.02) }
            await dormi(0.6)
        }
        func guarda(_ si: Bool) { if si { Self.strisce = [] }; Self.guardaTab = si }

        // 1 · la griglia gira: svelta, normale, calma, lenta
        let giri: [(da: Double, a: Double, durata: Double)] = [(da: 0.35, a: 1.15, durata: 0.25), (da: 1.1, a: 0.2, durata: 0.6), (da: 0.3, a: 1.2, durata: 1.2), (da: 1.1, a: 0.3, durata: 2.2)]
        for (n, q) in giri.enumerated() {
            await aperte()
            let b0: CGRect = p.rett, a0: CGRect = f.rettScheda
            if n == 0 { await comanda(["foto": "griglia-1-aperte"]) }
            guarda(true)
            await dita([corsa(q.da, q.a, q.durata)])
            await dormi(0.5)
            let accesa: Bool = g.palco.ruota.vivo
            if n < 2 { await comanda(["foto": "griglia-2-accesa-\(n)"]) }
            await spenta()
            guarda(false)
            if n < 2 { await comanda(["foto": "griglia-3-tornate-\(n)"]) }
            var e: [String: Any] = Self.riassuntoTab()
            e["durata"] = q.durata; e["accesa"] = accesa; e["su"] = p.su; e["piccola"] = p.piccola; e["aperta"] = f.aperta
            e["bassa"] = [Self.quadro(b0), Self.quadro(p.rett)]; e["alta"] = [Self.quadro(a0), Self.quadro(f.rettScheda)]
            esito("griglia-giro", e)
        }

        // 2 · dove stava la bassa: nascosta, il dito è dell'icona; tornata, è della tab
        for volta in 0..<3 {
            await aperte()
            let zona: CGRect = p.rett.insetBy(dx: 10, dy: 10)
            func sotto() -> (k: Int, q: CGPoint)? {
                for k in g.palco.angoli.indices {
                    let q: CGPoint = sullAnello(g.palco.angoli[k] + g.palco.ruota.giro)
                    if zona.contains(q) { return (k: k, q: q) }
                }
                return nil
            }
            await dita([corsa(0.35, 0.75 + 0.2 * Double(volta), 0.4)])
            await dormi(0.9)
            if let s = sotto() {
                presi = []
                await tocco(s.q)
                await dormi(0.3)
                esito("griglia-sotto", ["k": s.k, "x": Double(s.q.x), "y": Double(s.q.y), "presi": presi.joined(separator: ","), "su": p.su, "davanti": davanti(), "accesa": g.palco.ruota.vivo])
            } else { esito("griglia-sotto", ["errore": "nessuna icona sotto la bassa", "zona": Self.quadro(zona)]) }
            await spenta()
            if let s = sotto() {
                presi = []
                await tocco(s.q)
                await dormi(0.8)
                esito("griglia-sopra", ["k": s.k, "presi": presi.joined(separator: ","), "davanti": davanti(), "su": p.su])
            }
        }

        // 3 · i 10 secondi: la ruota a metà del conto, e la ruota in mano più di 10 secondi
        await chiuse()
        p.apri(davanti: 1)
        let nata: Double = CACurrentMediaTime()
        await dormi(3.5)
        guarda(true)
        await dita([corsa(0.35, 1.1, 1.2)])
        await spenta()
        guarda(false)
        let tornata: Double = Self.strisce.last(where: { $0.via > 0.5 })?.t ?? 0
        let limite: Double = CACurrentMediaTime() + 14
        var chiusa: Double = 0
        while CACurrentMediaTime() < limite {
            if !p.su || p.chiusura != nil { chiusa = CACurrentMediaTime(); break }
            await dormi(0.05)
        }
        esito("griglia-dieci", ["tornataDopo": ((tornata - nata) * 10).rounded() / 10, "resta": chiusa == 0 ? -1 : ((chiusa - tornata) * 10).rounded() / 10])
        for volta in 0..<2 {
            await dormi(1)
            await aperte()
            let prima: Bool = p.su
            guarda(true)
            for _ in 0..<(3 + volta) { await dita([corsa(0.35, 1.15, 3.6)]) }
            let durante: Bool = p.su, nascosta: Double = tab.viaBassa
            await spenta()
            guarda(false)
            var lunga: [String: Any] = Self.riassuntoTab()
            let torna: Double = Self.strisce.last(where: { $0.via > 0.5 })?.t ?? 0, basta: Double = CACurrentMediaTime() + 14
            let suBene: Bool = p.su && !p.piccola
            if volta == 0 { await comanda(["foto": "griglia-3-dopo-lunga"]) }
            var via: Double = 0
            while CACurrentMediaTime() < basta { if !p.su || p.chiusura != nil { via = CACurrentMediaTime(); break }; await dormi(0.05) }
            lunga["prima"] = prima; lunga["durante"] = durante; lunga["nascostaDurante"] = nascosta; lunga["su"] = suBene; lunga["aperta"] = f.aperta
            lunga["resta"] = via == 0 ? -1 : ((via - torna) * 10).rounded() / 10
            esito("griglia-lunga", lunga)
        }

        // 4 · richiamate dal bordo con la ruota ancora accesa: si vedono subito, la ruota torna a posto
        for lato in ["sinistra", "destra", "sinistra", "destra"] {
            await chiuse()
            await dita([corsa(0.35, 1.1, 0.4)])
            await dormi(0.7)
            let accesa: Bool = g.palco.ruota.vivo, daSin: Bool = lato == "sinistra"
            let z: CGRect = daSin ? GestoFascia.pagine.rett : GestoFascia.filo.rett
            let y: Double = Double(z.midY)
            await dita([Self.strada(CGPoint(x: daSin ? 5 : 388, y: y), CGPoint(x: daSin ? 110 : 283, y: y + 3), durata: 0.25)])
            await dormi(0.4)
            await comanda(["foto": "griglia-4-" + lato])
            esito("griglia-bordo", ["lato": lato, "accesaPrima": accesa, "uscita": daSin ? p.su : f.aperta, "nascosta": daSin ? tab.viaBassa : tab.alta, "accesaDopo": g.palco.ruota.vivo])
        }

        // 5 · i cinque cerchi, com'erano: BIOMETRICS e INTELLIGENCE la bassa piccola, PERCEPTION toglie la alta, gli altri niente
        await aperte()
        for nome in ["BIOMETRICS", "OPERATIONS", "PERCEPTION", "ENGINEERING", "INTELLIGENCE"] {
            if !p.su { p.apri(davanti: 1) }
            _ = g.palco.comando(.apri(nome))
            let basta: Double = CACurrentMediaTime() + 8                         // sui Mac lenti l'apertura arriva tardi: si aspetta quella
            while CACurrentMediaTime() < basta, !g.palco.fisica.cerchi.contains(where: { $0.nome == nome && $0.e >= 0.999 }) { await dormi(0.03) }
            await dormi(0.5)
            esito("griglia-cerchi", ["nome": nome, "aperto": g.palco.fisica.cerchi.first(where: { $0.nome == nome })?.e ?? -1, "alta": tab.alta, "piccola": tab.bassa, "via": tab.viaBassa, "su": p.su, "aperta": f.aperta])
            if nome == "BIOMETRICS" || nome == "PERCEPTION" { await comanda(["foto": "griglia-5-" + nome.lowercased()]) }
            _ = g.palco.comando(.icone)
            await dormi(1.2)
        }

        // 6 · la sezione scelta dalla griglia si apre, e a casa le due tab ci sono ancora
        g.palco.apri = vera
        for nome in ["Meteo", "Spesa"] {
            await aperte()
            if let k = g.palco.nomi.firstIndex(where: { $0.lowercased() == nome.lowercased() }) {
                var scelta: Int = -1
                for _ in 0..<4 {                                                 // se il Mac è lento le dita arrivano tutte insieme e la ruota scappa: si riprova
                    await aperte()
                    var d: Double = -Double.pi / 2 - g.palco.angoli[k]
                    d = atan2(sin(d), cos(d))
                    await dita([corsa(0.6, 0.6 + d, 0.6, sosta: 0.2)])
                    await dormi(1.1)
                    scelta = g.palco.ruota.scelta
                    if scelta == k { break }
                }
                guard scelta == k, g.palco.ruota.vivo else { esito("griglia-sezione", ["voluta": nome, "k": k, "scelta": scelta, "errore": "la ruota non si è fermata lì"]); continue }
                await tocco(sulPalco(0, 0))
                await dormi(1.8)
                if nome == "Meteo" { await comanda(["foto": "griglia-6-sezione"]) }
                esito("griglia-sezione", ["voluta": nome, "k": k, "scelta": scelta, "davanti": davanti(), "alta": tab.alta, "via": tab.viaBassa, "su": p.su, "aperta": f.aperta])
                await casa()
                await dormi(0.5)
                if nome == "Meteo" { await comanda(["foto": "griglia-7-casa"]) }
                esito("griglia-casa", ["davanti": davanti(), "alta": tab.alta, "piccola": tab.bassa, "via": tab.viaBassa, "su": p.su, "aperta": f.aperta])
            } else { esito("griglia-sezione", ["voluta": nome, "errore": "non c'è", "nomi": g.palco.nomi]) }
        }
        _ = f.togliTutti()
        await chiuse()
    }

    // MARK: la chat

    func provaChat() async {
        guard let g = ganci else { return }
        let salvati = g.jarvis.messaggi
        g.jarvis.messaggi = (0..<24).map { i in Messaggio(ruolo: i % 2 == 0 ? "user" : "assistant", testo: "Messaggio di prova numero \(i), lungo abbastanza da occupare un paio di righe nella chat sotto il reattore.") }
        await dormi(0.8)
        let alto = Double(Pagine.condivisa.chatAlto ?? 600), basso = Double(Pagine.condivisa.chatBasso ?? 780)
        await comanda(["foto": "chat"])
        esito("chat", ["alto": alto, "basso": basso, "centro-palco": Double(g.palco.rett.midY)])
        for x in [10.0, 30, 60, 196, 330, 370, 385] {
            for y in [alto + 14, (alto + basso) / 2, basso - 14] {
                guard let s = listaIn(CGRect(x: 0, y: alto - 10, width: 393, height: basso - alto + 20)) else { esito("chat-scorre", ["errore": "nessuna lista"]); break }
                let prima = Double(s.contentOffset.y)
                await dita([Self.strada(CGPoint(x: x, y: y), CGPoint(x: x + 3, y: y + 90), durata: 0.16, fermo: (0.01, 0.05))])
                await dormi(0.1)
                esito("chat-scorre", ["x": x, "y": y, "punti": Double(s.contentOffset.y) - prima, "ruota": g.palco.ruota.vivo, "tira": Double(g.tendina().tira), "tab": Pagine.condivisa.su])
                await fermo(per: 0.25)
                s.setContentOffset(CGPoint(x: 0, y: max(0, s.contentSize.height - s.bounds.height)), animated: false)
                if g.tendina().aperta || g.tendina().tira != 0 { g.chiudiTendina(); await fermo() }
                if Pagine.condivisa.su { Pagine.condivisa.chiudi(muto: true); await dormi(0.3) }
                await dormi(0.1)
            }
        }
        g.jarvis.messaggi = salvati
        await dormi(0.3)
    }

    // MARK: la tastiera aperta

    func provaTastiera() async {
        guard let g = ganci else { return }
        g.scrivi(true)
        await dormi(1.4)
        await comanda(["foto": "tastiera"])
        guard let p = g.dock.posto else { return }
        let fila = g.dock.fila.map { Double($0) }
        esito("tastiera-dock", ["posto": Self.quadro(p), "fila": fila])
        for i in fila.indices {
            if g.dock.x != nil { g.dock.lascia(); await dormi(0.3) }
            await tocco(CGPoint(x: fila[i], y: Double(p.midY)))
            await dormi(0.06)
            esito("tastiera-dock-tocco", ["i": i, "ingrandita": g.dock.x == nil ? -1 : (g.dock.sopra ?? -1)])
        }
        if g.dock.x != nil { g.dock.lascia() }
        g.scrivi(false)
        await dormi(0.8)
    }

    // MARK: la tendina PROTOCOLLI

    func provaTendina() async {
        guard let g = ganci else { return }
        let sottoReattore: Double = Double(sulPalco(0, 250).y) + 20
        let partenze: [(String, CGPoint)] = [("titolo", CGPoint(x: 80, y: 90)), ("reattore", sulPalco(0, 0)), ("testi", CGPoint(x: 196, y: sottoReattore)), ("anello", sulPalco(0, -205))]
        for (dove, p) in partenze {
            for (corsa, durata) in [(90.0, 0.1), (160, 0.25), (240, 0.4), (40, 0.06)] {
                if g.tendina().aperta || g.tendina().tira != 0 { g.chiudiTendina() }
                await fermo(per: 0.3)
                await dita([Self.strada(p, CGPoint(x: Double(p.x) + 5, y: Double(p.y) + corsa), durata: durata)])
                await dormi(0.1)
                esito("tendina", ["dove": dove, "corsa": corsa, "durata": durata, "aperta": g.tendina().aperta, "preso": presi])
                presi = []
            }
        }
        if !g.tendina().aperta { await dita([Self.strada(CGPoint(x: 80, y: 90), CGPoint(x: 80, y: 400), durata: 0.3)]); await fermo(per: 0.4) }
        await comanda(["foto": "tendina"])
        await comanda(["censimento": "tendina"], attesa: 40)
        g.chiudiTendina()
        await fermo(per: 0.3)
    }

    // MARK: il censimento dei tasti

    func censimento() async {
        guard let g = ganci else { return }
        await comanda(["censimento": "jarvis"], attesa: 60)
        let tutti: [Reparto] = [.impostazioni, .meteo, .spesa, .costi, .briefing, .email, .messaggi, .telefono, .diario, .confidente, .ricordi, .foto, .interprete, .bea,
                                .serata, .musica, .app, .obiettivi, .satellite, .wiretap, .shazam, .github, .supabase, .archivio, .edith, .vitals, .sonno, .cuore,
                                .scanner, .sentinella, .occhi, .profiler, .allenatore, .lidar, .browser]      // il browser privato chiede il codice: resta sopra, quindi per ultimo
        for r in tutti where !robotMuto {
            await apri(r, attesa: 2)
            await comanda(["avvisi": 1], attesa: 40)
            await comanda(["censimento": r.rawValue], attesa: 60)
            await comanda(["foto": "sezione-" + r.rawValue])
            esito("censimento", ["reparto": r.rawValue, "davanti": g.pila.voceDavanti?.sezione.nome ?? "-"])
            g.chiudiSezioni()
            await dormi(0.7)
            scarica()
        }
    }
}
#endif
