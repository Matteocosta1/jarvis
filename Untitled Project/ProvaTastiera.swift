#if os(iOS)
import SwiftUI
import UIKit
import Combine

// MARK: - 6 dic 22:35 · banco della tastiera nelle sezioni (il signore, video 21:44, 22:17 e 22:19: «quando clicco sulla tastiera
// sale su e va a confondersi con le scritte», in Confidente e in Messaggi). Solo nella versione di prova (Debug, simulatore di
// GitHub): -provaTastiera 1 tocca il primo campo da scrivere della sezione aperta con -provaSezione; -provaVariante N accende una
// delle correzioni candidate, così un giro solo fotografa tutte le strade. Su TestFlight (Release) `variante` è sempre 0.
enum ProvaTastiera {
    static var variante: Int {
        #if DEBUG
        UserDefaults.standard.integer(forKey: "provaVariante")
        #else
        0
        #endif
    }

    /// 1 e 6, 7: niente «campo in cima»; 3 e 6, 7: la pagina ignora la tastiera; 4 e 7: la schermata dietro ignora la tastiera.
    static var senzaScorrere: Bool { [1, 6, 7].contains(variante) }
    static var paginaFerma: Bool { [3, 6, 7].contains(variante) }
    static var schermataFerma: Bool { [4, 7].contains(variante) }
    /// 8: la tendina PROTOCOLLI e la schermata di JARVIS non superano l'altezza dello spazio (con la tastiera su).
    static var tettoAltezza: Bool { variante == 8 }

    #if DEBUG
    /// Il primo campo da scrivere visibile (il più in alto sullo schermo) prende la tastiera, come un tocco del dito.
    @MainActor static func tocca() {
        let finestre = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        var campi: [(UIView, CGFloat)] = []
        func cerca(_ v: UIView) {
            if (v is UITextField || v is UITextView), !v.isHidden, v.alpha > 0.01, v.window != nil {
                let r = v.convert(v.bounds, to: nil)
                if r.minY >= 0, r.maxY <= (v.window?.bounds.height ?? 0), r.width > 40 { campi.append((v, r.minY)) }
            }
            for s in v.subviews { cerca(s) }
        }
        for w in finestre where !String(describing: type(of: w)).contains("Keyboard") { cerca(w) }
        guard let primo = campi.min(by: { $0.1 < $1.1 })?.0 else { print("provaTastiera: nessun campo"); return }
        print("provaTastiera: tocco \(type(of: primo)) a y=\(primo.convert(primo.bounds, to: nil).minY)")
        primo.becomeFirstResponder()
    }
    #endif
}

#if DEBUG
/// Le altezze dei pezzi della schermata, scritte sullo schermo nel banco della tastiera (solo con -provaTastiera 1).
final class MisureProva: ObservableObject {
    static let condivise = MisureProva()
    @Published var valori: [String: String] = [:]
}

struct MisuraProva: ViewModifier {
    let nome: String
    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { r in
            if UserDefaults.standard.bool(forKey: "provaTastiera") { MisureProva.condivise.valori[nome] = "y\(Int(r.minY)) h\(Int(r.height))" }
        }
    }
}

struct EtichettaMisure: View {
    @ObservedObject var m = MisureProva.condivise
    var body: some View {
        Text(m.valori.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: "\n"))
            .font(.system(size: 12, weight: .bold, design: .monospaced))
            .foregroundStyle(.yellow)
            .padding(6)
            .background(Color.black)
    }
}
#endif

extension View {
    /// Nel banco della tastiera (Debug) scrive posizione e altezza di questo pezzo; su TestFlight non fa niente.
    @ViewBuilder func misuraProva(_ nome: String) -> some View {
        #if DEBUG
        modifier(MisuraProva(nome: nome))
        #else
        self
        #endif
    }
}
#endif
