#if os(iOS)
import Combine
import Foundation
import SwiftUI
import UIKit

// MARK: - SISTEMI, in vetro olografico (2 gen 2027)
// Il signore: «il menu di sistemi (GitHub, Supabase, costi, Edith ecc.) deve essere aggiornato alla nostra grafica attuale e deve essere in vetro oscurato
// olografico come il resto della app». Il vetro scuro delle tab (StileOlo, «davanti» perché sta sopra il reattore), i quattro angoli chiari, la linea di luce
// accanto al titolo. Scende dalle icone in 0,26 secondi e le voci arrivano una dopo l'altra. Misure, colori e tempi identici al mockup.

/// Le righe di stato delle voci: quando ne arriva una si ridisegna solo il menu (prima tutta la schermata, quattro volte mentre il menu si apriva).
final class StatoSistemi: ObservableObject {
    static let condiviso = StatoSistemi()
    @Published private(set) var righe: [String: String] = MemoriaSistemi.leggi()       // le ultime lette, ricordate sul telefono: si vedono subito

    /// Chiamate leggere al server. Le quattro voci partono insieme e ognuna si scrive appena arriva (Archivio e Costi non aspettano Supabase).
    /// Solo letture riuscite: se una fallisce resta la riga buona di prima, e riprova una volta.
    func carica() async {
        async let a: Void = leggi("archivio")
        async let s: Void = leggi("supabase")
        async let g: Void = leggi("github")
        async let k: Void = leggi("costi")
        _ = await (a, s, g, k)
    }

    private func leggi(_ voce: String) async {
        let corpo: [String: Any]
        switch voce {
        case "supabase": corpo = ["supabase": true, "ore": 24]
        case "costi": corpo = ["consumi": true]
        default: corpo = [voce: true]
        }
        for tentativo in 0..<2 {
            if tentativo > 0 { try? await Task.sleep(for: .seconds(2)) }
            if Task.isCancelled { return }                      // menu chiuso: niente da segnare
            if let r = await VistaVitals.chiama(corpo, attesa: 30), let riga = Self.riga(voce, r) {
                if righe[voce] != riga { righe[voce] = riga }
                MemoriaSistemi.salva(righe)                     // la prossima volta il menu la mostra subito
                return
            }
        }
    }

    /// La riga di stato di una voce, solo se la lettura è riuscita (nil = fallita: resta quella di prima).
    private static func riga(_ voce: String, _ r: [String: Any]) -> String? {
        if let e = r["errore"] as? String { return e.contains("manca") ? "non collegato" : nil }
        switch voce {
        case "archivio":
            let file = r["file"] as? [[String: Any]] ?? [], cartelle = r["cartelle"] as? [[String: Any]] ?? []
            return "\(file.count) file · \(Battute.quanti(cartelle.count, "cartella", "cartelle"))"
        case "supabase":
            let log = r["log"] as? [String: Any]
            let errori = ((log?["richieste"] as? [[String: Any]])?.count ?? 0) + ((log?["console"] as? [[String: Any]])?.count ?? 0)
            let mb = (r["database_mb"] as? NSNumber)?.doubleValue ?? 0
            return "\(errori == 0 ? "nessun errore" : Battute.quanti(errori, "errore", "errori")) · \(Int(mb)) MB"
        case "github":
            let repo = r["repository"] as? [[String: Any]] ?? []
            let issue = repo.reduce(0) { $0 + (($1["issue_aperte"] as? NSNumber)?.intValue ?? 0) }
            return "\(repo.count) repository · \(Battute.quanti(issue, "issue aperta", "issue aperte"))"
        case "costi":
            let oggi = (r["dollari_oggi"] as? NSNumber)?.doubleValue ?? 0, mese = (r["dollari_mese"] as? NSNumber)?.doubleValue ?? 0
            return String(format: "oggi %.2f · mese %.2f $", oggi, mese).replacingOccurrences(of: ".", with: ",")
        default: return nil
        }
    }
}

/// Lo strato del menu: sempre al suo posto, vuoto finché è chiuso. Il tocco fuori lo chiude.
struct StratoSistemi: View {
    let aperto: Bool
    let scegli: (SchedaApp) -> Void
    let chiudi: () -> Void
    /// Sotto le icone in alto.
    fileprivate static let cima: CGFloat = 58
    static let apertura = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26), chiusura = Animation.timingCurve(0.4, 0, 0.6, 1, duration: 0.18)

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if aperto {
                Color.black.opacity(0.001).ignoresSafeArea()
                    .onTapGesture(perform: chiudi)
                    .accessibilityLabel("Chiudi SISTEMI")
                    .accessibilityAddTraits(.isButton)
                    .transition(.identity)
                MenuSistemi(scegli: scegli)
                    .padding(.trailing, 11)
                    .padding(.top, Self.cima)
                    .transition(.modifier(active: TendinaDiLuce(quanto: 0), identity: TendinaDiLuce(quanto: 1)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .allowsHitTesting(aperto)
    }
}

/// Scende (o risale) scoprendosi dal suo bordo in alto.
private struct TendinaDiLuce: ViewModifier, Animatable {
    var quanto: Double
    nonisolated var animatableData: Double {                                // SwiftUI la legge e la scrive dall'animazione, come in NascitaFilo
        get { quanto }
        set { quanto = newValue }
    }
    func body(content: Content) -> some View {
        content.mask(alignment: .top) {
            GeometryReader { g in
                Rectangle()
                    .frame(width: g.size.width + 12, height: max(0, (g.size.height - StratoSistemi.cima + 12) * CGFloat(quanto)))
                    .offset(x: -6, y: StratoSistemi.cima - 6)
            }
        }
    }
}

private struct MenuSistemi: View {
    let scegli: (SchedaApp) -> Void
    @ObservedObject private var stato = StatoSistemi.condiviso
    @State private var entra = false

    private static let voci: [(scheda: SchedaApp, nome: String)] = [(scheda: .github, nome: "GitHub"), (scheda: .supabase, nome: "Supabase"), (scheda: .archivio, nome: "Archivio"),
                                                                    (scheda: .costi, nome: "Costi"), (scheda: .edith, nome: "EDITH")]
    private static let logoCosti = UIImage(named: "langfuse-logo") != nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                Text("SISTEMI")
                    .font(.system(size: 9, weight: .heavy, design: .monospaced)).tracking(1.8)
                    .foregroundStyle(TintaTab.chiaro)
                    .shadow(color: Color.ciano.opacity(0.95), radius: 3)
                luce(0.7, 0.08)
            }
            .frame(height: 20)
            .padding(.horizontal, 12)
            .padding(.top, 7)
            .contentShape(Rectangle())
            .onTapGesture { }                                               // il titolo non fa niente: se no iOS dà il tocco alla voce più vicina (GitHub)
            ForEach(Array(Self.voci.enumerated()), id: \.offset) { i, v in
                voce(v.scheda, v.nome)
                    .overlay(alignment: .top) { if i > 0 { luce(0.3, 0.04).padding(.leading, 46).padding(.trailing, 12) } }
                    .opacity(entra ? 1 : 0)
                    .offset(y: entra ? 0 : -5)
                    .animation(.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.3).delay(0.03 * Double(i)), value: entra)
            }
        }
        .padding(.bottom, 6)
        .frame(width: 236)
        .background {
            Rectangle().fill(Color(red: 3 / 255, green: 12 / 255, blue: 16 / 255).opacity(StileOlo.scelto.fondoDavanti))
            LuceOlografica()
        }
        .overlay {
            AngoliTab()
                .stroke(TintaTab.chiaro.opacity(0.9), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                .keyframeAnimator(initialValue: 0.0, trigger: entra) { angoli, accesi in
                    angoli.opacity(accesi)
                } keyframes: { _ in                                         // si accendono sfarfallando, come le tab
                    KeyframeTrack {
                        LinearKeyframe(0.8, duration: 0.126)
                        LinearKeyframe(0.2, duration: 0.05)
                        LinearKeyframe(0.95, duration: 0.067)
                        LinearKeyframe(0.5, duration: 0.059)
                        LinearKeyframe(1, duration: 0.118)
                    }
                }
                .allowsHitTesting(false)
        }
        .contentShape(Rectangle())                                          // il tocco sul vetro, fuori dalle voci, non lo chiude
        .onAppear { entra = true }
        .task { await stato.carica() }
    }

    private func luce(_ da: Double, _ a: Double) -> some View {
        Rectangle()
            .fill(LinearGradient(colors: [Color.ciano.opacity(da), Color.ciano.opacity(a)], startPoint: .leading, endPoint: .trailing))
            .frame(height: 1)
    }

    private func voce(_ scheda: SchedaApp, _ nome: String) -> some View {
        Button {
            Suoni.tocco()
            scegli(scheda)
        } label: {
            HStack(spacing: 12) {
                icona(scheda)
                    .foregroundStyle(TintaTab.chiaro)
                    .frame(width: 22, height: 22)
                    .shadow(color: Color.ciano.opacity(0.75), radius: 1.5)
                VStack(alignment: .leading, spacing: 2) {
                    Text(nome).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color(red: 234 / 255, green: 252 / 255, blue: 1))
                    Text(scheda == .edith ? "porte · fughe · link · domini" : stato.righe[scheda.rawValue] ?? "…")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.ciano.opacity(0.88))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(height: 47)
            .contentShape(Rectangle())
        }
        .buttonStyle(StileVoceSistemi())
    }

    @ViewBuilder private func icona(_ scheda: SchedaApp) -> some View {
        switch scheda {
        case .github: Image("github-logo").resizable().renderingMode(.template).scaledToFit()
        case .supabase: Image("supabase-logo").resizable().renderingMode(.template).scaledToFit()
        case .costi:
            if Self.logoCosti { Image("langfuse-logo").resizable().renderingMode(.template).scaledToFit() }
            else { Image(systemName: "gauge.with.dots.needle.33percent").resizable().scaledToFit() }
        case .edith: Image(systemName: "eyeglasses").resizable().scaledToFit()       // gli occhiali di EDITH
        default: IconaArchivio()
        }
    }
}

/// Premuta, la voce si riempie di luce da sinistra.
private struct StileVoceSistemi: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                LinearGradient(colors: [Color.ciano.opacity(0.34), Color.ciano.opacity(0.06)], startPoint: .leading, endPoint: .trailing)
                    .overlay(alignment: .leading) { Rectangle().fill(TintaTab.chiaro).frame(width: 2) }
                    .opacity(configuration.isPressed ? 1 : 0)
                    .animation(configuration.isPressed ? nil : .easeOut(duration: 0.2), value: configuration.isPressed)
            }
    }
}
#endif
