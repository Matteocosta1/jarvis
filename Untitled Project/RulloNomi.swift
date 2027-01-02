import Combine
import Foundation
import QuartzCore
import SwiftUI
import UIKit

// MARK: - MARK XVI · INTRECCIO, IL RULLO DEI NOMI
// (il signore, 22 dic 15:26: «usa intreccio») Mentre le icone in alto sono ingrandite, sotto di loro si apre un rullo di vetro coi loro nomi:
// gira col dito, il nome si ferma sull'icona e scatta fra due; dal vetro si vede anche il giro dietro, coi nomi che tornano al contrario.
// Numeri identici al mockup (NOMI_DOCK, intreccio). Le forme del vetro sono preparate una volta; a girare sono solo i nomi e i tagli.

/// Le lettere del rullo, preparate una volta come figure: mentre gira se ne vedono una settantina, e scriverle da capo a ogni fotogramma (120 al
/// secondo) era il lavoro più pesante di tutta la schermata. Finché non sono pronte si scrivono dal vivo: si vede lo stesso disegno.
struct LettereRullo {
    var davanti: [Character: Image] = [:], dietro: [Character: Image] = [:]
    static let riquadro = CGSize(width: 14, height: 16)
    /// Pronte a avvio fermo, con quello che serve dopo (PalcoIcone.disegnaIlResto).
    private(set) static var pronte = LettereRullo()

    static func prepara(_ nomi: [String]) {
        guard pronte.davanti.isEmpty || pronte.dietro.isEmpty else { return }
        let lettere = Array(Set(nomi.joined())).sorted()
        pronte.davanti = figure(lettere, Font.system(size: 9.6, weight: .heavy, design: .monospaced), Tinta.l)
        pronte.dietro = figure(lettere, Font.system(size: 7, weight: .bold, design: .monospaced), Tinta.c)
    }

    /// Una striscia sola con tutte le lettere, poi ritagliata: una figura da preparare invece di venti.
    private static func figure(_ lettere: [Character], _ font: Font, _ tinta: Color) -> [Character: Image] {
        let scala: CGFloat = 4.5, w = riquadro.width, h = riquadro.height
        let striscia = HStack(spacing: 0) {
            ForEach(lettere, id: \.self) { c in Text(String(c)).font(font).foregroundStyle(tinta).frame(width: w, height: h) }
        }
        let r = ImageRenderer(content: striscia)
        r.scale = scala
        guard let cg = r.cgImage.map(PalcoIcone.inMemoria), cg.width == Int((w * scala).rounded()) * lettere.count, !PalcoIcone.vuota(cg) else { return [:] }
        var fatte: [Character: Image] = [:]
        for (i, c) in lettere.enumerated() {
            let pezzo = CGRect(x: CGFloat(i) * w * scala, y: 0, width: w * scala, height: CGFloat(cg.height))
            if let q = cg.cropping(to: pezzo) { fatte[c] = Image(decorative: q, scale: scala) }
        }
        return fatte
    }
}

enum DisegnoRullo {
    static let raggio: Double = FilaRullo.raggio
    private static let altezza: Double = 17.5
    private static let pi2 = 2 * Double.pi

    /// Il punto del rullo all'angolo `a` (0 = davanti), da sopra (`v` 0) a sotto (`v` 1); il centro del rullo è x = 0.
    private static func punto(_ a: Double, _ v: Double) -> CGPoint {
        let c = cos(a), t = 10.6 + 5.6 * c, b = 10.6 + altezza + 7.4 * c
        return CGPoint(x: sin(a) * raggio, y: t + (b - t) * v)
    }
    private static func mezzo(_ c: Double) -> Double { (10.6 + 5.6 * c + 10.6 + altezza + 7.4 * c) / 2 }

    private static func lungo(_ p: inout Path, _ v: Double, _ a0: Double, _ a1: Double, attacca: Bool = false) {
        let n = max(4, Int((abs(a1 - a0) / 0.06).rounded(.up)))
        for i in 0...n {
            let q = punto(a0 + (a1 - a0) * Double(i) / Double(n), v)
            if i == 0 && !attacca { p.move(to: q) } else { p.addLine(to: q) }
        }
    }
    private static func fetta(_ a0: Double, _ a1: Double, _ v0: Double, _ v1: Double) -> Path {
        var p = Path()
        lungo(&p, v0, a0, a1)
        lungo(&p, v1, a1, a0, attacca: true)
        p.closeSubpath()
        return p
    }
    private static func bordi(_ a0: Double, _ a1: Double) -> Path {
        var p = Path()
        lungo(&p, 0, a0, a1)
        lungo(&p, 1, a0, a1)
        return p
    }

    private static let dietro = fetta(1.6, pi2 - 1.6, 0, 1)
    private static let dietroBordi = bordi(1.6, pi2 - 1.6)
    private static let davanti = fetta(-1.52, 1.52, 0, 1)
    private static let davantiBordi = bordi(-1.52, 1.52)
    /// Il vetro delle tab (luce .12 › .03 › .07, bagliore dai bordi), a fettine perché segue la curva.
    private static let fettine: [(via: Path, luce: Double)] = (0..<26).map { i in
        let v = (Double(i) + 0.5) / 26, l = v < 0.4 ? 0.12 - 0.09 * v / 0.4 : 0.03 + 0.04 * (v - 0.4) / 0.6
        return (via: fetta(-1.52, 1.52, Double(i) / 26, Double(i + 1) / 26), luce: l + 0.136 * max(0, 1 - min(v, 1 - v) * 2))
    }

    private static let casella = CGRect(x: -LettereRullo.riquadro.width / 2, y: -LettereRullo.riquadro.height / 2,
                                        width: LettereRullo.riquadro.width, height: LettereRullo.riquadro.height)

    /// `u`: a che nome si è arrivati (con la virgola fra due); `al`: quanto è aperto; `xc`: il centro del rullo; `premuto`: il nome sotto il dito, acceso
    /// di `accende`.
    static func disegna(_ gc: GraphicsContext, nomi: [String], fila: FilaRullo, u: Double, al: Double, xc: Double, lettere: LettereRullo = LettereRullo(),
                        premuto: Int? = nil, accende: Double = 0) {
        guard nomi.count == fila.pos.count, !nomi.isEmpty, al > 0.004 else { return }
        let m = fila.m, pos = fila.pos, qui = fila.qui(u)
        var tagli: [Double] = [pos[0] - m[0] - qui]
        for k in nomi.indices { tagli.append(pos[k] + m[k] - qui) }

        var tutto = gc
        tutto.translateBy(x: xc, y: 0)
        tutto.opacity *= al
        tutto.drawLayer { g in
            // il giro dietro
            g.fill(dietro, with: .color(Tinta.buio.opacity(0.3)))
            g.fill(dietro, with: .color(Tinta.c.opacity(0.05)))
            g.stroke(dietroBordi, with: .color(Tinta.c.opacity(0.26)), lineWidth: 0.8)
            for s in tagli {
                let a = s / raggio
                if abs(a) > 1.66 && abs(a) < 3.05 { taglio(g, a, 0.34 * -cos(a) + 0.06, 0.8) }
            }
            for (k, nome) in nomi.enumerated() {
                let th = (pos[k] - qui) / raggio, largo = Double(nome.count) * 6 - 1.6
                for (n, lettera) in nome.enumerated() {
                    let a = th + (-largo / 2 + 2.1 + Double(n) * 6) / raggio, c = cos(a)
                    guard abs(a) >= 1.75, abs(a) <= 3.02 else { continue }
                    var l = g
                    l.translateBy(x: sin(a) * raggio, y: mezzo(c) - 1.8)
                    l.scaleBy(x: c, y: 1)
                    if let figura = lettere.dietro[lettera] {
                        l.opacity *= 0.3 * -c
                        l.draw(figura, in: casella)
                    } else {
                        l.draw(Text(String(lettera)).font(.system(size: 7, weight: .bold, design: .monospaced)).foregroundStyle(Tinta.c.opacity(0.3 * -c)), at: .zero)
                    }
                }
            }
            // il vetro davanti
            g.fill(davanti, with: .color(Tinta.buio.opacity(0.5)))
            for q in fettine { g.fill(q.via, with: .color(Tinta.c.opacity(q.luce))) }
            if let k = premuto, pos.indices.contains(k), accende > 0.01 {             // il nome sotto il dito si accende
                let a = (pos[k] - qui) / raggio, l = m[k] / raggio
                if a + l > -1.5, a - l < 1.5 { g.fill(fetta(max(-1.5, a - l), min(1.5, a + l), 0, 1), with: .color(Tinta.c.opacity(0.2 * accende))) }
            }
            g.stroke(davantiBordi, with: .color(Tinta.c.opacity(0.45)), lineWidth: 1)
            for s in tagli {
                let a = s / raggio
                if abs(a) < 1.45 { taglio(g, a, 0.6, 1) }
            }
            for (k, nome) in nomi.enumerated() {
                let th = (pos[k] - qui) / raggio
                guard abs(th) <= 2.6 else { continue }
                let w = exp(-pow((Double(k) - u) / 0.42, 2)), largo = Double(nome.count) * 8 - 2.2
                var acceso = g
                acceso.addFilter(.shadow(color: Tinta.c.opacity(0.95), radius: 1 + 2.5 * w))
                acceso.drawLayer { strato in
                    for (n, lettera) in nome.enumerated() {
                        let a = th + (-largo / 2 + 2.88 + Double(n) * 8) / raggio, c = cos(a)
                        guard abs(a) <= 1.5 else { continue }
                        var l = strato
                        l.translateBy(x: sin(a) * raggio, y: mezzo(c) + 0.3)
                        l.scaleBy(x: c, y: 0.92 + 0.08 * c)
                        let luce = (0.5 + 0.5 * w) * pow(c, 0.8) * min(1, (1.5 - abs(a)) / 0.3)
                        if let figura = lettere.davanti[lettera] {
                            l.opacity *= max(0, luce)
                            l.draw(figura, in: casella)
                        } else {
                            l.draw(Text(String(lettera)).font(.system(size: 9.6, weight: .heavy, design: .monospaced)).foregroundStyle(Tinta.l.opacity(luce)), at: .zero)
                        }
                    }
                }
            }
            // ai lati si spegne piano, senza un bordo; e si apre dal centro
            let apertura = max(1, (raggio + 1) * (1 - pow(1 - al, 3)))
            g.blendMode = .destinationIn
            g.fill(Path(CGRect(x: -220, y: -10, width: 440, height: 90)),
                   with: .linearGradient(Gradient(stops: perdita), startPoint: CGPoint(x: -apertura, y: 0), endPoint: CGPoint(x: apertura, y: 0)))
        }
    }

    private static let perdita: [Gradient.Stop] = (0...24).map { i in
        let p = Double(i) / 24, d = abs(p * 2 - 1), v = d < 0.42 ? 1 : 0.5 + 0.5 * cos(Double.pi * (d - 0.42) / 0.58)
        return Gradient.Stop(color: Color.black.opacity(max(0, min(1, v))), location: p)
    }

    private static func taglio(_ g: GraphicsContext, _ a: Double, _ forza: Double, _ spesso: Double) {
        let p0 = punto(a, 0.1), p1 = punto(a, 0.9)
        var via = Path()
        via.move(to: p0)
        via.addLine(to: p1)
        g.stroke(via, with: .linearGradient(Gradient(colors: [Tinta.c.opacity(0), Tinta.c.opacity(max(0, forza)), Tinta.c.opacity(0)]), startPoint: p0, endPoint: p1), lineWidth: spesso)
    }
}

/// Il rullo sotto le icone in alto. 2 gen 2027: è un menu, si gira e si tocca (RulloMano.swift).
struct RulloNomi: View {
    let dock: LenteDock
    /// Il nome scelto col tocco (il suo posto in `nomi`).
    let apri: (Int) -> Void
    @StateObject private var motore = MotoreRullo(RulloNomi.nomi)
    static let nomi: [String] = ["WORKSHOP", "OBIETTIVI", "SOCIAL", "MUSICA", "STUDIO", "SISTEMI", "PULIZIA", "IMPOSTAZIONI"]

    var body: some View { let _ = RegistaTocco.conta("RulloNomi");
        GeometryReader { g in
            if let posto = dock.posto {
                let o = g.frame(in: .global).origin
                let centro = min(g.size.width - CGFloat(DisegnoRullo.raggio) - 8, posto.midX - o.x)
                let cima = posto.minY + 1.5 * (posto.height - 8) - 2 - o.y           // le icone ingrandite scendono di metà della loro altezza: il rullo comincia lì sotto
                ZStack(alignment: .topLeading) {
                    if let u = motore.u {
                        Canvas { gc, _ in RegistaTocco.tela("RulloNomi:201");
                            DisegnoRullo.disegna(gc, nomi: Self.nomi, fila: motore.fila, u: u, al: motore.al, xc: Double(centro), lettere: LettereRullo.pronte,
                                                 premuto: motore.premuto, accende: motore.accende)
                        }
                        .frame(width: g.size.width, height: 62)
                        .allowsHitTesting(false)
                    }
                    PresaRullo(motore: motore)                                       // sempre lì, pronta: chiuso il rullo non prende niente
                        .frame(width: ManoRullo.zona.width, height: ManoRullo.zona.height)
                        .offset(x: centro + ManoRullo.zona.minX, y: ManoRullo.zona.minY)
                }
                .offset(y: cima)
            }
        }
        .accessibilityHidden(true)
        .onAppear {
            motore.dock = dock
            motore.apri = apri
            let m = motore, d = dock
            d.seguito = { [weak m, weak d] x in m?.segui(x, centri: d?.fila ?? []) }
        }
        .onDisappear { motore.ferma() }
    }
}
