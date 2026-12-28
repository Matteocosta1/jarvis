#if os(iOS)
import Foundation
import SwiftUI
import Combine
import UIKit

// MARK: - MARK XVI · LE DUE TAB E IL PALCO
// La logica del signore (23 dic, 05:18): «dinamica, ma anche intelligente e bella». Un cerchio aperto disturba solo la tab che toccherebbe
// davvero: PERCEPTION fa sparire la alta (chiuso, riappare dov'era), BIOMETRICS e INTELLIGENCE fanno diventare piccola la bassa (poi torna).
// Con la ruota in mano spariscono tutte e due e riappaiono insieme, la alta verso destra e la bassa verso sinistra (28 dic, 03:33: «così è
// simmetrica… non facciamola diventare piccola, la facciamo semplicemente sparire e poi riapparire»). Il resto non le muove. La tab segue
// l'apertura del cerchio punto per punto, anche sotto le dita. Chi arriva dopo vince. Quanto si fanno da parte lo dice FisicaCerchi, a ogni
// fotogramma.

/// Quanto le due tab si fanno da parte (0 al loro posto, 1 da parte). Lo scrive la regia del palco.
final class TabDaParte: ObservableObject {
    static let condivise = TabDaParte()
    @Published private(set) var alta: Double = 0
    /// La bassa piccola: un cerchio aperto le sta sopra.
    @Published private(set) var bassa: Double = 0
    /// La bassa che sparisce come la alta: la ruota in mano.
    @Published private(set) var viaBassa: Double = 0

    func metti(alta a: Double, bassa b: Double, viaBassa v: Double) {
        if alta != a { alta = a }
        if bassa != b { bassa = b }
        if viaBassa != v { viaBassa = v }
    }
}

/// Dove comincia la tab bassa aperta (coordinate della finestra); nil: chiusa. La alta ingrandita accorcia la sua lista fin qui.
final class PostoBassa: ObservableObject {
    static let condiviso = PostoBassa()
    @Published private(set) var cima: CGFloat?
    func metti(_ y: CGFloat?) { if cima != y { cima = y } }
}

/// La tab alta: sparisce scivolando di 14 punti verso destra e torna da lì; col rullo dei nomi aperto scende di 35 punti (22 dic, 03:48:
/// «quella lì che scende mi piace, perché dà dinamicità»).
struct AltaDaParte: ViewModifier {
    @ObservedObject private var parte = TabDaParte.condivise
    @ObservedObject var dock: LenteDock
    /// Sopra una sezione il palco non c'entra: la tab resta dov'è.
    let suSezione: Bool

    init(dock: LenteDock, suSezione: Bool) {
        _dock = ObservedObject(wrappedValue: dock)
        self.suSezione = suSezione
    }

    func body(content: Content) -> some View {
        let f = suSezione ? 0 : parte.alta, giu = dock.x != nil && !suSezione
        content
            .offset(x: 14 * f)
            .opacity(1 - f)
            .allowsHitTesting(f < 0.5)
            .accessibilityHidden(f > 0.5)
            .offset(y: giu ? 35 : 0)
            .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.2), value: giu)
    }
}

/// La tab bassa: con un cerchio aperto diventa una riga (le tre pagine attorno a quella al centro e quante sono), appoggiata al suo fondo; un
/// tocco la riapre, e il cerchio che la copriva si chiude. Con la ruota in mano sparisce come la alta, scivolando di 14 punti verso il suo
/// bordo. Mentre si legge quello che dice o che sente, sale di 12 punti.
struct BassaDaParte: ViewModifier {
    @ObservedObject private var parte = TabDaParte.condivise
    /// Sopra una sezione, con la tastiera o durante l'avvio resta com'è.
    let ferma: Bool
    let parla: Bool
    let icone: [String]
    let quante: Int

    init(ferma: Bool, parla: Bool, icone: [String], quante: Int) {
        self.ferma = ferma
        self.parla = parla
        self.icone = icone
        self.quante = quante
    }

    func body(content: Content) -> some View {
        let f = ferma ? 0 : parte.bassa, via = ferma ? 0 : parte.viaBassa, su = parla && !ferma
        content
            .opacity(1 - min(1, f * 2.5))
            .allowsHitTesting(f < 0.5)
            .overlay {
                if f > 0.002 {
                    GeometryReader { g in
                        let pieno = max(21, g.size.height - 27), alto = pieno + (21 - pieno) * f
                        riga(f)
                            .frame(width: max(0, g.size.width - 8), height: alto)
                            .position(x: g.size.width / 2, y: g.size.height - 3 - alto / 2)
                    }
                    .opacity(min(1, f * 2.5))
                }
            }
            .offset(x: -14 * via)
            .opacity(1 - via)
            .allowsHitTesting(via < 0.5)
            .accessibilityHidden(via > 0.5)
            .offset(y: su ? -12 : 0)
            .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.2), value: su)
    }

    private func riga(_ f: Double) -> some View {
        Button {
            guard PalcoIcone.attuale?.occupato != true else { return }     // il dito era del cerchio che le sta accanto
            Suoni.tocco()
            PalcoIcone.attuale?.lasciaIlPosto()
        } label: {
            ZStack(alignment: .bottom) {
                Rectangle().fill(CaloreVetro.fondo(0).opacity(TintaTab.vetroPiccola))
                LuceOlografica()
                AngoliTab().stroke(TintaTab.chiaro.opacity(0.9), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                HStack(spacing: 9) {
                    ForEach(Array(icone.enumerated()), id: \.offset) { _, nome in
                        GlifoSezione(icona: nome, lato: 12).frame(width: 14, height: 14)
                    }
                    Spacer(minLength: 0)
                    Text("\(quante)").font(.system(size: 8.5, weight: .bold, design: .monospaced))
                }
                .foregroundStyle(TintaTab.chiaro)
                .shadow(color: Olo.azzurro.opacity(0.7), radius: 2)
                .padding(.horizontal, 9)
                .frame(height: 21)
                .opacity(max(0, f * 2.5 - 1.5))
            }
            .contentShape(Rectangle().inset(by: -11))                       // la riga è alta 21 punti: il dito la prende su 43
        }
        .buttonStyle(.plain)
        .allowsHitTesting(f > 0.5)
        .accessibilityLabel("Apri le pagine")
    }
}

/// I quattro angoli chiari del vetro delle tab.
struct AngoliTab: Shape {
    var lato: CGFloat = 9
    func path(in r: CGRect) -> Path {
        var p = Path()
        let k = min(lato, r.height / 2.4, r.width / 2.4)
        let angoli: [(x: CGFloat, y: CGFloat, sx: CGFloat, sy: CGFloat)] = [(x: r.minX, y: r.minY, sx: 1, sy: 1), (x: r.maxX, y: r.minY, sx: -1, sy: 1),
                                                                            (x: r.minX, y: r.maxY, sx: 1, sy: -1), (x: r.maxX, y: r.maxY, sx: -1, sy: -1)]
        for a in angoli {
            p.move(to: CGPoint(x: a.x + a.sx * k, y: a.y))
            p.addLine(to: CGPoint(x: a.x, y: a.y))
            p.addLine(to: CGPoint(x: a.x, y: a.y + a.sy * k))
        }
        return p
    }
}

// MARK: - IL PIZZICO DELLA TAB ALTA

/// Lo zoom della tab alta si aggancia anche con un dito dentro e uno fuori, entro 56 punti (il signore: la tab è piccola, due dita non ci
/// stanno sempre). Un riconoscitore solo, sulla finestra: quando comincia, il palco lascia le dita.
final class PizzicoAlta: NSObject, ObservableObject, UIGestureRecognizerDelegate {
    static let condiviso = PizzicoAlta()
    static let margine: CGFloat = 56
    /// Quanto si sono allargate le dita (1 all'inizio); nil: nessun pizzico.
    @Published private(set) var mag: CGFloat?
    /// La tab alta è aperta e davanti (lo scrive lei).
    var attiva = false
    private weak var finestra: UIWindow?
    private var riconoscitore: UIPinchGestureRecognizer?
    private var dentro = false

    func installa() {
        guard riconoscitore == nil, let w = FasciaAlta.finestra else { return }
        let g = UIPinchGestureRecognizer(target: self, action: #selector(segue(_:)))
        g.cancelsTouchesInView = false
        g.delaysTouchesEnded = false
        g.delegate = self
        w.addGestureRecognizer(g)
        riconoscitore = g
        finestra = w
    }

    private var zona: CGRect { Filo.condiviso.rettScheda }
    /// Un dito è già sulla tab e questo arriva lì vicino: è il secondo del pizzico, non del palco.
    func aspetta(_ p: CGPoint) -> Bool {
        guard attiva, dentro, (riconoscitore?.numberOfTouches ?? 0) > 0 || mag != nil else { return false }
        return zona.insetBy(dx: -Self.margine, dy: -Self.margine).contains(p)
    }

    @objc private func segue(_ g: UIPinchGestureRecognizer) {
        switch g.state {
        case .began:
            PalcoIcone.attuale?.perse()
            mag = g.scale
        case .changed:
            if g.numberOfTouches >= 2 || ProcessInfo.processInfo.isiOSAppOnMac { mag = g.scale }
        case .ended, .cancelled, .failed:
            mag = nil
            dentro = false
        default: break
        }
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive tocco: UITouch) -> Bool {
        guard attiva, zona.width > 0, TabDaParte.condivise.alta < 0.5, !PalcoIcone.sottoUnFoglio, finestra?.rootViewController?.presentedViewController == nil else { return false }
        if g.numberOfTouches == 0 { dentro = false }
        let p = tocco.location(in: nil)
        if zona.contains(p) { dentro = true; return true }
        return zona.insetBy(dx: -Self.margine, dy: -Self.margine).contains(p)
    }
    /// Almeno un dito sulla tab.
    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard attiva, zona.width > 0 else { return false }
        guard g.numberOfTouches >= 2 else { return zona.contains(g.location(in: nil)) }         // il trackpad: il puntatore è sulla tab
        return (0..<g.numberOfTouches).contains { zona.contains(g.location(ofTouch: $0, in: nil)) }
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith altro: UIGestureRecognizer) -> Bool { true }
}
#endif
