import Foundation
import SwiftUI
import Combine

// MARK: - MARK XI · la click wheel: le viste che leggono la ruota (icone, archi, reattore velato, ologramma)
// Solo queste seguono il giro a 120 Hz; la schermata di JARVIS non si ridisegna a ogni fotogramma.

/// Il reattore si vela mentre l'ologramma è acceso, e non prende i tocchi (li prende l'ologramma).
/// 5 nov (il signore: «il reattore deve essere davvero in secondo piano, molto trasparente e meno luminoso: la ghiera deve
/// prendere la scena»), come il mockup v259 (.velato: opacità 0,06, luminosità 0,5, saturazione 0,6, scala 0,86): sul fondo
/// scuro opacità 0,06 a metà luminosità si vede come opacità 0,03, senza filtri da ricalcolare a ogni fotogramma.
/// MARK XVI: velato non si vede (1,5 %), ma si ridisegnava 120 volte al secondo proprio mentre gira la ruota: finita la dissolvenza si ferma,
/// e riparte nell'istante in cui si svela.
struct VeloRuota: ViewModifier {
    @ObservedObject var ruota: RuotaCorona
    @Environment(\.jarvisCoperto) private var coperto
    @State private var riposa = false
    func body(content: Content) -> some View {
        content
            .environment(\.jarvisCoperto, coperto || (riposa && ruota.vivo))
            .task(id: ruota.vivo) {
                guard ruota.vivo else { riposa = false; return }
                try? await Task.sleep(for: .milliseconds(320))
                if !Task.isCancelled { riposa = true }
            }
            .opacity(ruota.vivo ? 0.015 : 1)              // 7 nov (il signore: «ancora più trasparente ed in secondo piano»): 0,03 → 0,015
            .scaleEffect(ruota.vivo ? 0.78 : 1)           // e più indietro: 0,86 → 0,78 (mockup v274: opacità 0,03, scala 0,78)
            .animation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.3), value: ruota.vivo)
            .allowsHitTesting(!ruota.vivo)
    }
}

/// L'ologramma dell'icona in alto, nel reattore. Dal 13.7 ACCENSIONE (Accensione.swift, scelta del signore): niente proiettore,
/// l'icona grande (104 punti) galleggia con la sua luce; mentre la ruota gira è un'anteprima tenue che cambia di scatto con un
/// guizzo; ferma, i suoi pezzi arrivano con la scia e si posano, poi si accende tremolando e si rivela dall'alto (sul tono «olo»);
/// il nome si decodifica (120–420 ms) e le staffe si aprono attorno al nome. Toccato: apre la sezione.
struct OlogrammaRuota: View {
    @ObservedObject var ruota: RuotaCorona
    /// Nome, gruppo e simbolo di ogni icona della corona, nell'ordine.
    let voci: [(nome: String, gruppo: String, icona: String)]
    /// Le sezioni già aperte (la scritta APERTA al posto del gruppo).
    var aperte: Set<String> = []
    let apri: (Int) -> Void

    @State private var cambiataDa = Date.distantPast

    private static let glifi = Array("ABCDEFGHJKLMNPQRSTUVWXYZ0123456789#%&*+=<>/\\|▪▫░▒")
    private static let bianco = Color(red: 0.753, green: 0.98, blue: 0.98)

    var body: some View { let _ = RegistaTocco.conta("OlogrammaRuota");
        let k = ruota.scelta
        let vivo = ruota.vivo && k >= 0 && k < voci.count
        let etichetta: String = vivo ? "Apri \(voci[k].nome)" : ""
        TimelineView(.animation(minimumInterval: nil, paused: !vivo)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            // ms dalla creazione, a 1,5× come tutta la ruota
            let T = ruota.creataDa.map { ctx.date.timeIntervalSince($0) * 1500 } ?? 1e9
            let ferma = T < 1e8
            let luce = ferma ? OlogrammaRuota.ease(T / 350) : 0
            ZStack {
                if vivo {
                    let simbolo = voci[k].icona
                    let pezzi = Accensione.pezzi("iphone." + simbolo, icona: OlogrammaRuota.simbolo(simbolo, lato: 26))
                    let scarto = Accensione.scarto("iphone." + simbolo)                     // 13.8: centrata sul disegno vero
                    Canvas { gc, size in RegistaTocco.tela("OlogrammaRuota:65");
                        Accensione.disegna(gc, centro: CGPoint(x: size.width / 2, y: size.height / 2), T: T, t: t, forza: 0.32 + 0.68 * luce,
                                           nata: ferma, lungNome: voci[k].nome.count, pezzi: pezzi)
                    }
                    .frame(width: 300, height: 300)
                    .position(x: 100, y: 82)
                    IconaAccensione(T: T, ferma: ferma, lato: Accensione.lato) { OlogrammaRuota.simbolo(simbolo, lato: Accensione.lato) }
                        // 13.8 (il signore: «l'icona non vada su e giù»): ferma; spostata sul centro del suo disegno
                        .position(x: 100 - scarto.width * Accensione.lato, y: 82 - scarto.height * Accensione.lato)
                    nome(voci[k].nome, T: T, luce: luce)
                    Text(aperte.contains(voci[k].nome) ? "APERTA" : voci[k].gruppo)
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced)).tracking(2.6)
                        .foregroundStyle(Color.tenue)
                        .opacity(luce)
                        .position(x: 100, y: 175)
                }
            }
            .frame(width: 200, height: 200)
            .opacity(vivo ? guizzo(ctx.date) : 0)
        }
        .scaleEffect(1.2)                                         // nel quadrato del reattore (240)
        .frame(width: 240, height: 240)
        .contentShape(Circle())
        .onTapGesture { if vivo { apri(k) } }
        .allowsHitTesting(vivo)
        .accessibilityHidden(!vivo)
        .accessibilityLabel(etichetta)
        .onChange(of: ruota.scelta) { cambiataDa = Date() }
        // 13.7 (debug, i 120 Hz): i pezzi di ogni icona si preparano prima, a avvio finito e uno alla volta. Prima si calcolavano
        // la prima volta che l'icona arrivava in alto, mentre lui girava la ruota: un piccolo scatto alla prima passata
        .task {
            try? await Task.sleep(for: .seconds(20))
            for v in voci {
                guard !Task.isCancelled else { return }
                if !ruota.vivo { _ = Accensione.pezzi("iphone." + v.icona, icona: OlogrammaRuota.simbolo(v.icona, lato: 26)) }
                try? await Task.sleep(for: .milliseconds(40))
            }
        }
    }

    /// Il simbolo di una voce, grande `lato` punti (le proporzioni di prima: il simbolo è i 5/8 del riquadro).
    @ViewBuilder static func simbolo(_ s: String, lato: Double) -> some View {
        if s == "profiler" { IconaProfiler().scaleEffect(2 * lato / 64).frame(width: lato, height: lato) }
        else if s == "satellite" { IconaSatellite(lato: lato * 40 / 64) }
        else { Image(systemName: s).font(.system(size: lato * 40 / 64, weight: .light)).symbolRenderingMode(.monochrome) }
    }

    /// Il guizzo quando cambia l'icona in alto (0,2 s): un tremolio di luce.
    private func guizzo(_ ora: Date) -> Double {
        let s = ora.timeIntervalSince(cambiataDa)
        guard s < 0.2 else { return 1 }
        return 0.55 + 0.45 * abs(sin(s * 60))
    }

    private static func ease(_ p: Double) -> Double { let q = max(0, min(1, p)); return 1 - pow(1 - q, 3) }

    private func nome(_ n: String, T: Double, luce: Double) -> some View {
        let v = n.uppercased()
        var q = v
        if T < 1e8 {
            let p = max(0, min(1, (T - 120) / 300))
            if p < 1 {
                q = String(v.enumerated().map { i, c in Double(i) < p * Double(v.count) ? c : (OlogrammaRuota.glifi.randomElement() ?? c) })
            }
        }
        return Text(q)
            .font(.system(size: 14, weight: .bold, design: .monospaced)).tracking(5.5)
            .foregroundStyle(OlogrammaRuota.bianco)
            .shadow(color: .ciano.opacity(0.8 * luce), radius: 4)
            .opacity(0.35 + 0.65 * luce)
            .lineLimit(1)
            .fixedSize()
            .position(x: 100, y: 154)
    }
}
