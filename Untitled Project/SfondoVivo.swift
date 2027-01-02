#if os(iOS)
import Foundation
import SwiftUI
import UIKit
import QuartzCore
import CoreGraphics

// MARK: - LO SFONDO DI JARVIS (2 gen 2027)
// Il signore: «lo sfondo a quadratini si muove troppo veloce, vorrei che il movimento fosse quasi impercettibile… deve sembrare quasi statico». La griglia FINE di
// sempre (quadri da 38 divisi in quattro) ora scende di un quadro in 50 secondi: 0,76 punti al secondo invece di 6. E non la muove più l'app: il bagliore che
// respira e la griglia sono strati di iOS, li porta la scheda grafica da sola; mentre JARVIS è fermo il filo dello schermo non fa più niente.

struct SfondoVivo: UIViewRepresentable {
    let caldo: Bool, fermo: Bool
    func makeUIView(context: Context) -> SchermoSfondo {
        let v = SchermoSfondo()
        v.imposta(caldo: caldo, fermo: fermo, animato: false)
        return v
    }
    func updateUIView(_ v: SchermoSfondo, context: Context) { v.imposta(caldo: caldo, fermo: fermo, animato: true) }
}

final class SchermoSfondo: UIView {
    /// Un quadro, e in quanti secondi lo fa (lo stesso numero nel mockup e al polso).
    static let quadro: CGFloat = 38, secondi: Double = 50

    private static let buio = UIColor(red: 6 / 255, green: 7 / 255, blue: 11 / 255, alpha: 1)
    private let aria = CALayer(), righe = CALayer(), velo = CAGradientLayer()
    private let bagliori = [CAGradientLayer(), CAGradientLayer()]
    private let trame = [CALayer(), CALayer()], cadute = [CALayer(), CALayer()]      // ciano e ambra: si vede sempre una sola delle due
    private var fatta = CGSize.zero, caldo: Bool?, fermo = false

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        backgroundColor = Self.buio
        clipsToBounds = true
        let tinte = [UIColor(red: 4 / 255, green: 21 / 255, blue: 26 / 255, alpha: 1), UIColor(red: 49 / 255, green: 20 / 255, blue: 5 / 255, alpha: 1)]
        for (b, t) in zip(bagliori, tinte) {
            b.type = .radial
            b.colors = [t.cgColor, t.withAlphaComponent(0).cgColor]
            b.startPoint = CGPoint(x: 0.5, y: 0.28)
            aria.addSublayer(b)
        }
        for (t, c) in zip(trame, cadute) { t.addSublayer(c); righe.addSublayer(t) }
        velo.type = .radial
        velo.colors = [Self.buio.withAlphaComponent(0).cgColor, Self.buio.withAlphaComponent(0).cgColor, Self.buio.withAlphaComponent(0.55).cgColor]
        velo.locations = [0, NSNumber(value: 251.0 / 597), 1]
        velo.startPoint = CGPoint(x: 0.5, y: 0.3)
        for l in [aria, righe, velo] { layer.addSublayer(l) }
        NotificationCenter.default.addObserver(self, selector: #selector(torna), name: UIApplication.willEnterForegroundNotification, object: nil)
    }
    required init?(coder: NSCoder) { return nil }

    /// Il colore della fase (0,9 secondi, come sempre) e la pausa quando una sezione copre tutto.
    func imposta(caldo c: Bool, fermo f: Bool, animato: Bool) {
        if caldo != c {
            caldo = c
            CATransaction.begin()
            CATransaction.setDisableActions(!animato)
            CATransaction.setAnimationDuration(0.9)
            CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeInEaseOut))
            for (k, quale) in [false, true].enumerated() {
                bagliori[k].opacity = c == quale ? 1 : 0
                trame[k].opacity = c == quale ? 1 : 0
            }
            CATransaction.commit()
        }
        if fermo != f { fermo = f; pausa(f) }
    }
    private func pausa(_ si: Bool) {
        for l in [aria, righe] {
            if si {
                let t = l.convertTime(CACurrentMediaTime(), from: nil)
                l.speed = 0
                l.timeOffset = t
            } else {
                let t = l.timeOffset
                l.speed = 1
                l.timeOffset = 0
                l.beginTime = 0
                l.beginTime = l.convertTime(CACurrentMediaTime(), from: nil) - t
            }
        }
    }
    /// iOS può buttare le animazioni di un'app che va dietro: al ritorno ci sono di nuovo.
    @objc private func torna() { muovi() }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { muovi() }
    }
    private func muovi() {
        guard window != nil, fatta != .zero else { return }
        if aria.animation(forKey: "respiro") == nil {
            let a = CABasicAnimation(keyPath: "opacity")
            a.fromValue = 0.8
            a.toValue = 1
            a.duration = 4.5
            a.autoreverses = true
            a.repeatCount = .infinity
            a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            a.isRemovedOnCompletion = false
            aria.add(a, forKey: "respiro")
        }
        for c in cadute where c.animation(forKey: "scende") == nil {
            let a = CABasicAnimation(keyPath: "transform.translation.y")
            a.fromValue = -Self.quadro
            a.toValue = 0
            a.duration = Self.secondi
            a.repeatCount = .infinity
            a.isRemovedOnCompletion = false
            // un movimento così piano non ha bisogno di 120 fotogrammi: gli altri restano al reattore e ai gesti
            a.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 60, preferred: 30)
            c.add(a, forKey: "scende")
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0, bounds.size != fatta else { return }
        fatta = bounds.size
        let w = bounds.width, h = bounds.height, k = max(1, traitCollection.displayScale)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for l in [aria, righe, velo] + trame { l.frame = bounds }
        for b in bagliori { b.frame = bounds; b.endPoint = CGPoint(x: 0.5 + 560 / w, y: 0.28 + 560 / h) }
        velo.endPoint = CGPoint(x: 0.5 + 597 / w, y: 0.3 + 597 / h)
        let tinte: [(CGFloat, CGFloat, CGFloat)] = [(72 / 255, 226 / 255, 232 / 255), (1, 159 / 255, 40 / 255)]
        for (n, t) in tinte.enumerated() { trama(trame[n], cadute[n], t, w: w, h: h, k: k) }
        CATransaction.commit()
        muovi()
    }

    /// Le righe in verticale stanno ferme, quelle in orizzontale scendono. Ogni riga è una striscia alta (o larga) un punto dello schermo tirata quanto serve;
    /// dove una orizzontale incrocia una verticale uguale si interrompe, così l'incrocio non è più chiaro del resto: il disegno di prima.
    private func trama(_ t: CALayer, _ cade: CALayer, _ c: (CGFloat, CGFloat, CGFloat), w: CGFloat, h: CGFloat, k: CGFloat) {
        t.sublayers?.filter { $0 !== cade }.forEach { $0.removeFromSuperlayer() }
        cade.sublayers?.forEach { $0.removeFromSuperlayer() }
        cade.frame = CGRect(x: 0, y: 0, width: w, height: h + Self.quadro)
        let d = Self.quadro / 4, x0 = (w / 2).truncatingRemainder(dividingBy: Self.quadro) - Self.quadro
        let stili: [(largo: CGFloat, forza: CGFloat, grande: Bool)] = [(largo: 0.5, forza: 0.032, grande: false), (largo: 0.67, forza: 0.085, grande: true)]
        for s in stili {
            var xx: [CGFloat] = []
            var i = 0
            while x0 + CGFloat(i) * d < w { if (i % 4 == 0) == s.grande { xx.append(x0 + CGFloat(i) * d) }; i += 1 }
            let dritte = CALayer()
            dritte.frame = CGRect(x: 0, y: 0, width: w, height: h)
            dritte.contents = Self.striscia(w: w, k: k, righe: xx, largo: s.largo, c, s.forza, pieno: false)
            t.insertSublayer(dritte, below: cade)
            guard let fila = Self.striscia(w: w, k: k, righe: xx, largo: s.largo, c, s.forza, pieno: true) else { continue }
            i = 0
            while CGFloat(i) * d < h + Self.quadro {
                if (i % 4 == 0) == s.grande {
                    let r = CALayer()
                    r.frame = CGRect(x: 0, y: CGFloat(i) * d, width: w, height: s.largo)
                    r.contents = fila
                    r.allowsEdgeAntialiasing = true                              // si sposta di meno di un pixel per volta: il bordo resta morbido
                    cade.addSublayer(r)
                }
                i += 1
            }
        }
    }
    /// Una striscia alta un pixel: o le righe verticali, o una riga piena con i vuoti dove passano loro.
    private static func striscia(w: CGFloat, k: CGFloat, righe: [CGFloat], largo: CGFloat, _ c: (CGFloat, CGFloat, CGFloat), _ forza: CGFloat, pieno: Bool) -> CGImage? {
        let n = max(1, Int((w * k).rounded()))
        guard let g = CGContext(data: nil, width: n, height: 1, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        g.scaleBy(x: CGFloat(n) / w, y: 1)
        g.setFillColor(red: c.0, green: c.1, blue: c.2, alpha: forza)
        if pieno {
            g.fill(CGRect(x: 0, y: 0, width: w, height: 1))
            g.setBlendMode(.destinationOut)
            g.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
        }
        for x in righe { g.fill(CGRect(x: x, y: 0, width: largo, height: 1)) }
        return g.makeImage()
    }
}
#endif
