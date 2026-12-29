#if os(iOS)
import Foundation
import SwiftUI
import UIKit
import Metal
import QuartzCore
import CoreGraphics
import CoreMotion
import Dispatch

// MARK: - CIELO · lo schermo (29 dic 2026)
// La scena (CieloScena) decide, qui si disegna: uno strato di Metal trasparente sopra la ripresa, a 120 Hz quando il cielo si muove e a 60 quando sta
// fermo. Le stelle e le righe stanno già nella scheda grafica; a ogni fotogramma partono solo la direzione e le poche forme che cambiano. L'ologramma
// della scheda è un secondo strato piccolo, con lo stesso orologio.

/// Le cose pesanti, una volta sola e fuori dallo schermo: i dati, il motore, la scheda grafica con le lettere.
nonisolated final class RisorseCielo: @unchecked Sendable {
    let dati: DatiCielo
    let motore: MotoreCielo
    let scheda: any MTLDevice
    let coda: any MTLCommandQueue
    let grafica: GraficaCielo

    @MainActor private static var pronte: RisorseCielo?
    @MainActor private static var inArrivo: Task<RisorseCielo?, Never>?

    /// Pronte, o le prepara (qualche decimo di secondo la prima volta, poi iOS le tiene). Gli Occhi le chiedono appena aperti.
    @MainActor static func carica() async -> RisorseCielo? {
        if let p = pronte { return p }
        let scala = Double(FasciaAlta.finestra?.traitCollection.displayScale ?? 3)
        let t = inArrivo ?? Task.detached(priority: .utility) { RisorseCielo(scala: scala) }
        inArrivo = t
        let r = await t.value
        pronte = r
        inArrivo = nil
        return r
    }

    private init?(scala: Double) {
        guard let d = DatiCielo.carica(), let s = MTLCreateSystemDefaultDevice(), let c = s.makeCommandQueue(), let g = GraficaCielo(s, d, scala: scala) else { return nil }
        dati = d
        motore = MotoreCielo(dati: d)
        scheda = s; coda = c; grafica = g
    }
}

/// Un fotogramma su uno strato. Tre fogli a turno: il telefono scrive il prossimo mentre la scheda grafica disegna il precedente. Se è indietro si salta
/// un fotogramma: lo schermo non aspetta mai.
/// Lo schermo libero si chiede da un filo a parte: a uno strato che non si vede più (la pagina che è già scesa, chiusa a voce) iOS lo fa aspettare un
/// secondo intero, e chiesto dal filo principale fermava tutta l'app (29 dic, trovato dal robot).
final class PittoreCielo {
    private let r: RisorseCielo
    private var fogli: [any MTLBuffer] = []
    private var giro = 0
    private let quante: Int
    private let posti = DispatchSemaphore(value: 2)
    private let fila = DispatchQueue(label: "it.discosizer.jarvis.cielo", qos: .userInteractive, autoreleaseFrequency: .workItem)

    init?(_ r: RisorseCielo, forme n: Int) {
        self.r = r
        quante = n
        for _ in 0..<3 {
            guard let b = r.scheda.makeBuffer(length: n * MemoryLayout<FormaCielo>.stride, options: .storageModeShared) else { return nil }
            fogli.append(b)
        }
    }

    static func prepara(_ s: CAMetalLayer, _ r: RisorseCielo) {
        s.device = r.scheda
        s.pixelFormat = .bgra8Unorm
        s.framebufferOnly = true
        s.isOpaque = false
        s.maximumDrawableCount = 3
        s.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        s.backgroundColor = nil
    }

    /// Le forme si copiano subito, il resto lo fa l'altro filo. Falso: i due di prima sono ancora in viaggio, questo si salta.
    @discardableResult
    func disegna(su strato: CAMetalLayer, _ vista: VistaCieloGPU, _ forme: [FormaCielo], dietro: Int = 0, sotto: Int = 0, terra: Bool = false, tutto: Bool) -> Bool {
        guard posti.wait(timeout: .now()) == .success else { return false }
        giro = (giro + 1) % fogli.count
        let foglio = fogli[giro], n = min(forme.count, quante)
        forme.withUnsafeBytes { q in
            guard n > 0, let da = q.baseAddress else { return }
            foglio.contents().copyMemory(from: da, byteCount: n * MemoryLayout<FormaCielo>.stride)
        }
        let f = Fotogramma(r: r, strato: strato, vista: vista, foglio: foglio, forme: n, dietro: dietro, sotto: sotto, terra: terra, tutto: tutto, posti: posti)
        fila.async { f.disegna() }
        return true
    }

    /// Un fotogramma pronto da disegnare. Il suo posto torna libero quando la scheda grafica ha finito, o subito se lo schermo non c'è.
    nonisolated private struct Fotogramma: @unchecked Sendable {
        let r: RisorseCielo, strato: CAMetalLayer, vista: VistaCieloGPU, foglio: any MTLBuffer
        let forme: Int, dietro: Int, sotto: Int, terra: Bool, tutto: Bool
        let posti: DispatchSemaphore

        func disegna() {
            let p = posti
            guard let b = r.coda.makeCommandBuffer(), let tela = strato.nextDrawable() else { p.signal(); return }
            let passo = MTLRenderPassDescriptor()
            if let a = passo.colorAttachments[0] {
                a.texture = tela.texture
                a.loadAction = .clear
                a.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
                a.storeAction = .store
            }
            guard let e = b.makeRenderCommandEncoder(descriptor: passo) else { p.signal(); return }
            r.grafica.disegna(e, vista, foglio: foglio, forme: forme, dietro: dietro, sotto: sotto, terra: terra, tutto: tutto)
            e.endEncoding()
            let finito: @Sendable (any MTLCommandBuffer) -> Void = { _ in p.signal() }
            b.addCompletedHandler(finito)
            b.present(tela)
            b.commit()
        }
    }
}

// MARK: - I sensori

/// Dove punta il telefono: giroscopio, gravità e bussola (nord vero), cento volte al secondo.
final class SensiCielo {
    private let movimento = CMMotionManager()
    private var daQuando = 0.0
    /// Si parte dal nord della bussola: quello vero vuole la posizione (in Italia sono tre o quattro gradi).
    private(set) var magnetico = false
    #if DEBUG
    /// Banco del tocco (solo ramo claude/tocco): un telefono finto, che punta dove dice la prova (azimut, alzo, rollio).
    static var finto: ((_ t: Double) -> (az: Double, alt: Double, rollio: Double))?
    private var fintoAcceso = false
    var attivi: Bool { fintoAcceso || movimento.isDeviceMotionActive }
    #else
    var attivi: Bool { movimento.isDeviceMotionActive }
    #endif

    /// Il telefono sa dove punta (non il Mac, non l'iPhone virtuale).
    var ci: Bool { SensiCielo.finto != nil || movimento.isDeviceMotionAvailable && !CMMotionManager.availableAttitudeReferenceFrames().isDisjoint(with: [.xTrueNorthZVertical, .xMagneticNorthZVertical]) }
    /// La bussola è disturbata (magneti, metallo vicino).
    private(set) var incerta = false

    /// `nordVero`: iOS lo sa solo con la posizione; senza, si parte subito da quello magnetico.
    func accendi(nordVero: Bool) {
        #if DEBUG
        if SensiCielo.finto != nil { fintoAcceso = true; return }
        #endif
        guard ci, !movimento.isDeviceMotionActive else { return }
        magnetico = !nordVero || !CMMotionManager.availableAttitudeReferenceFrames().contains(.xTrueNorthZVertical)
        parti()
    }
    private func parti() {
        movimento.deviceMotionUpdateInterval = 1.0 / 100
        movimento.startDeviceMotionUpdates(using: magnetico ? .xMagneticNorthZVertical : .xTrueNorthZVertical)
        daQuando = CACurrentMediaTime()
    }
    func spegni() {
        #if DEBUG
        fintoAcceso = false
        #endif
        if movimento.isDeviceMotionActive { movimento.stopDeviceMotionUpdates() }
    }

    /// L'ultima lettura: gli assi del telefono in nord, ovest, alto; quanto gira; quanto è vecchia all'istante `t`.
    func leggi(alle t: Double) -> (giro: GiroCamera, gira: V3, vecchio: Double)? {
        #if DEBUG
        if let f = SensiCielo.finto {
            guard fintoAcceso else { return nil }
            let q = f(t)
            return (giro: GiroCamera(az: q.az, alt: q.alt, rollio: q.rollio), gira: V3(0, 0, 0), vecchio: 0)
        }
        #endif
        guard let d = movimento.deviceMotion, t - d.timestamp < 0.5 else {                  // riaccesi i sensori, l'ultima lettura di prima non conta
            // il nord vero non arriva: quello magnetico
            if movimento.isDeviceMotionActive, !magnetico, t - daQuando > 0.9 { magnetico = true; movimento.stopDeviceMotionUpdates(); parti() }
            return nil
        }
        let r = d.attitude.rotationMatrix, g = d.gravity
        // la gravità dice in che verso si legge la matrice (come per gli aerei)
        let diretto = -(r.m13 * g.x + r.m23 * g.y + r.m33 * g.z), trasposto = -(r.m31 * g.x + r.m32 * g.y + r.m33 * g.z)
        let destra: V3, su: V3, dietro: V3
        if diretto >= trasposto {
            destra = V3(r.m11, r.m12, r.m13); su = V3(r.m21, r.m22, r.m23); dietro = V3(r.m31, r.m32, r.m33)
        } else {
            destra = V3(r.m11, r.m21, r.m31); su = V3(r.m12, r.m22, r.m32); dietro = V3(r.m13, r.m23, r.m33)
        }
        incerta = d.magneticField.accuracy == .uncalibrated || d.magneticField.accuracy == .low
        return (giro: GiroCamera(destra: destra, su: su, dietro: dietro), gira: V3(d.rotationRate.x, d.rotationRate.y, d.rotationRate.z), vecchio: t - d.timestamp)
    }
}

// MARK: - Lo schermo intero

final class SchermoCielo: UIView, UIGestureRecognizerDelegate {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var strato: CAMetalLayer? { layer as? CAMetalLayer }
    private let regia: RegiaCielo
    private let pittore: PittoreCielo?
    private var orologio: CADisplayLink?
    /// I punti schermo per punto; zero finché lo strato non ha una misura. Tenuta qui: a ogni fotogramma allo strato non si chiede niente.
    private var scala = 0.0, grande = CGSize.zero
    private var veloce: Bool?
    private var ultimo = 0.0
    /// Dove si è appoggiato il dito (nil: più di uno), il punto di cielo che tiene, dove il gesto è partito e quanto si era già mosso.
    private var giu: P2?, partenza = P2(0, 0), inizio = P2(0, 0), primo = P2(0, 0), zoomDa = 1.0

    init(regia: RegiaCielo, risorse: RisorseCielo) {
        self.regia = regia
        pittore = PittoreCielo(risorse, forme: 2048)
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        isAccessibilityElement = false
        accessibilityIdentifier = "cielo"
        if let s = strato { PittoreCielo.prepara(s, risorse) }
        let trascina = UIPanGestureRecognizer(target: self, action: #selector(trascina(_:)))
        trascina.maximumNumberOfTouches = 1
        trascina.allowedScrollTypesMask = .continuous                             // sul Mac anche due dita sul trackpad
        let tocca = UITapGestureRecognizer(target: self, action: #selector(tocca(_:))), pizzica = UIPinchGestureRecognizer(target: self, action: #selector(pizzica(_:)))
        for g in [trascina, tocca, pizzica] { g.delegate = self; addGestureRecognizer(g) }
    }
    required init?(coder: NSCoder) { return nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let s = strato, bounds.width > 0, bounds.height > 0 else { return }
        let k = max(1, traitCollection.displayScale), d = CGSize(width: (bounds.width * k).rounded(), height: (bounds.height * k).rounded())
        if d != grande {
            grande = d
            s.contentsScale = k
            s.drawableSize = d
            scala = Double(k)
        }
        regia.scena?.schermo(Double(bounds.width), Double(bounds.height))
    }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { ferma() } else { parti() }
    }

    func parti() {
        guard orologio == nil, window != nil, !regia.inPausa else { return }
        let l = CADisplayLink(target: self, selector: #selector(scatta(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        veloce = true
        ultimo = 0
        l.add(to: .main, forMode: .common)
        orologio = l
    }
    func ferma() {
        orologio?.invalidate()
        orologio = nil
    }

    @objc private func scatta(_ l: CADisplayLink) {
        let inizio = CACurrentMediaTime(), t = l.targetTimestamp, atteso = max(1.0 / 125, t - l.timestamp), dt = ultimo > 0 ? t - ultimo : atteso
        ultimo = t
        guard regia.schermo === self else { ferma(); return }                    // spento e riacceso di corsa: disegna solo l'ultimo montato
        guard let s = strato, let scena = regia.passo(ora: t, dt: dt) else { return }
        let p = scena.pennello
        if scala > 0 { pittore?.disegna(su: s, scena.vista(scala: scala), p.forme, dietro: scena.dietro, sotto: scena.sotto, terra: scena.terra, tutto: true) }
        regia.ologramma(ora: t)
        if veloce != scena.svelto {
            veloce = scena.svelto
            l.preferredFrameRateRange = scena.svelto ? CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120) : CAFrameRateRange(minimum: 40, maximum: 60, preferred: 60)
        }
        regia.misura(dt: dt, atteso: atteso, svelto: scena.svelto, lavoro: CACurrentMediaTime() - inizio)
    }

    // MARK: Il dito

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        if let t = touches.first, (event?.allTouches?.count ?? 1) == 1 { let p = t.location(in: self); giu = P2(Double(p.x), Double(p.y)) } else { giu = nil }
        regia.scena?.ditoGiu()
    }
    @objc private func trascina(_ g: UIPanGestureRecognizer) {
        guard let s = regia.scena else { return }
        let t = g.translation(in: self), ora = CACurrentMediaTime()
        switch g.state {
        case .began:
            // iOS se ne accorge dopo una decina di punti: quelli si lasciano, così il cielo non salta. Quelli in più, in uno scatto svelto, si
            // recuperano subito: il punto toccato torna sotto il dito
            let p = g.location(in: self)
            inizio = P2(Double(p.x), Double(p.y))
            primo = P2(Double(t.x), Double(t.y))
            partenza = inizio
            if g.numberOfTouches == 1, let q = giu, (inizio - q).lungo > 10 { partenza = q + (inizio - q) * (10 / (inizio - q).lungo) }
            s.trascina(da: partenza, a: inizio, ora: ora)
        case .changed:
            s.trascina(da: partenza, a: inizio + P2(Double(t.x), Double(t.y)) - primo, ora: ora)
        case .ended, .cancelled, .failed:
            s.ditoSu(ora: ora)
        default:
            break
        }
    }
    @objc private func tocca(_ g: UITapGestureRecognizer) {
        guard g.state == .ended else { return }
        let p = g.location(in: self)
        regia.tocco(Double(p.x), Double(p.y))
    }
    @objc private func pizzica(_ g: UIPinchGestureRecognizer) {
        switch g.state {
        case .began: zoomDa = regia.zoom()
        case .changed: regia.metteZoom(zoomDa * Double(g.scale))
        default: break
        }
    }
    /// Sul Mac due dita sul trackpad girano il cielo; se ci sono altre sezioni aperte girano quelle, come dappertutto (TrackpadSezioni).
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        if g is UIPanGestureRecognizer, g.numberOfTouches == 0, let p = Regia.condivisa.pila, p.vicina(di: p.davanti, passo: 1, salta: Pagine.condivisa.in3V) != nil { return false }
        return super.gestureRecognizerShouldBegin(g)
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith altro: UIGestureRecognizer) -> Bool {
        g.view === self && altro.view === self && !(g is UITapGestureRecognizer) && !(altro is UITapGestureRecognizer)
    }
}

/// L'ologramma della scheda: lo stesso orologio del cielo, un fotogramma sì e uno no.
final class SchermoOlogramma: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var strato: CAMetalLayer? { layer as? CAMetalLayer }
    private let pittore: PittoreCielo?
    private var grande = CGSize.zero, scala: CGFloat = 0

    init(risorse: RisorseCielo) {
        pittore = PittoreCielo(risorse, forme: 1024)
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        if let s = strato { PittoreCielo.prepara(s, risorse) }
    }
    required init?(coder: NSCoder) { return nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let s = strato, bounds.width > 0, bounds.height > 0 else { return }
        let k = max(1, traitCollection.displayScale), d = CGSize(width: (bounds.width * k).rounded(), height: (bounds.height * k).rounded())
        guard d != grande else { return }
        grande = d
        scala = k
        s.contentsScale = k
        s.drawableSize = d
    }
    func disegna(_ p: PennelloCielo) {
        guard window != nil, let s = strato, scala > 0 else { return }
        var v = VistaCieloGPU()
        v.s = SIMD4(Float(bounds.width), Float(bounds.height), Float(scala), 0)
        v.t = SIMD4(ScenaCielo.ciano.x, ScenaCielo.ciano.y, ScenaCielo.ciano.z, -1)
        pittore?.disegna(su: s, v, p.forme, tutto: false)
    }
}

// MARK: - Per SwiftUI

struct CieloSullaRipresa: UIViewRepresentable {
    let regia: RegiaCielo
    let risorse: RisorseCielo
    func makeUIView(context: Context) -> SchermoCielo {
        let v = SchermoCielo(regia: regia, risorse: risorse)
        regia.schermo = v
        return v
    }
    func updateUIView(_ v: SchermoCielo, context: Context) {}
    static func dismantleUIView(_ v: SchermoCielo, coordinator: ()) { v.ferma() }
}

struct OlogrammaSullaScheda: UIViewRepresentable {
    let regia: RegiaCielo
    let risorse: RisorseCielo
    func makeUIView(context: Context) -> SchermoOlogramma {
        let v = SchermoOlogramma(risorse: risorse)
        regia.schermoOlogramma = v
        return v
    }
    func updateUIView(_ v: SchermoOlogramma, context: Context) {}
}
#endif
