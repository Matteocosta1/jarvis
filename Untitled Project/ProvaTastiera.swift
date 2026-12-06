#if os(iOS)
import SwiftUI
import UIKit

// MARK: - 6 dic · il banco della tastiera nelle sezioni (il signore, video 21:44, 22:17 e 22:19: «quando clicco sulla tastiera sale su
// e va a confondersi con le scritte», in Confidente e in Messaggi). Solo nella versione di prova (Debug, simulatore di GitHub, commit
// con «[prova] [tastiera]»): con -provaTastiera 1 il primo campo da scrivere della sezione aperta con -provaSezione prende la
// tastiera, e il giro fotografa la pagina mentre la tastiera sale. Così l'errore si vede (e la correzione si prova) prima della build.
// Su TestFlight (Release) non c'è niente di questo.
enum ProvaTastiera {
    #if DEBUG
    /// Il primo campo da scrivere visibile (il più in alto sullo schermo) prende la tastiera, come un tocco del dito.
    static func tocca() {
        let finestre = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        var campi: [(UIView, CGFloat)] = []
        func cerca(_ v: UIView) {
            if v is UITextField || v is UITextView, !v.isHidden, v.alpha > 0.01, let w = v.window {
                let r = v.convert(v.bounds, to: nil)
                if r.minY >= 0, r.maxY <= w.bounds.height, r.width > 40 { campi.append((v, r.minY)) }
            }
            for s in v.subviews { cerca(s) }
        }
        for w in finestre where !String(describing: type(of: w)).contains("Keyboard") { cerca(w) }
        guard let primo = campi.min(by: { $0.1 < $1.1 })?.0 else { print("provaTastiera: nessun campo"); return }
        primo.becomeFirstResponder()
    }
    #endif
}
#endif
