#if os(iOS)
import Foundation
import SwiftUI
import UIKit
import Metal
import QuartzCore
import CoreGraphics
import Dispatch

// MARK: - IL REATTORE SULLA SCHEDA GRAFICA · lo schermo (2 gen 2027)
// Il signore: «animazione a 120 Hz sfruttata a pieno sempre… non deve essere perdita di frame né di nulla». Nel suo video, quando si accendeva il microfono, il
// filo dello schermo restava fermo fino a 1,2 secondi, e col lui il reattore, perché lo disegnava lui. Ora il reattore ha un filo suo, un orologio suo a 120 Hz e
// la scheda grafica: qualunque cosa aspetti lo schermo, lui gira. I conti li fa ScenaReattore (gli stessi numeri di prima), qui si tirano.
// Finché la scheda non è pronta (qualche centesimo di secondo all'apertura), e se un giorno mancasse, lo disegnano Reattore e AnelliHUD come sempre.

/// La misura dello strato, per i programmi: mezzo lato in punti e i punti schermo per punto.
nonisolated struct VistaReattore { var s = SIMD4<Float>(170, 170, 3, 0) }

/// Le cose da preparare una volta sola, fuori dal filo dello schermo: la scheda e i suoi programmi.
nonisolated final class RisorseReattore: @unchecked Sendable {
    /// Quattro campioni per punto: i bordi dei tratti sono morbidi e un gruppo resta un tracciato unico.
    static let campioni = 4
    let scheda: any MTLDevice
    let coda: any MTLCommandQueue
    private let somma: any MTLRenderPipelineState, sotto: any MTLRenderPipelineState, tonda: any MTLRenderPipelineState
    private let unaVolta: any MTLDepthStencilState, sempre: any MTLDepthStencilState

    @MainActor private static var inArrivo: Task<RisorseReattore?, Never>?
    /// Le prepara la prima volta (iOS poi le tiene); chi arriva dopo aspetta le stesse.
    @MainActor static func carica() async -> RisorseReattore? {
        let t = inArrivo ?? Task.detached(priority: .userInitiated) { RisorseReattore() }
        inArrivo = t
        return await t.value
    }

    init?() {
        guard let s = MTLCreateSystemDefaultDevice(), s.supportsTextureSampleCount(Self.campioni), let c = s.makeCommandQueue(),
              let lib = try? s.makeLibrary(source: LuceReattore.programma, options: nil) else { return nil }
        func tubo(_ v: String, _ f: String, sotto: Bool) -> (any MTLRenderPipelineState)? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = lib.makeFunction(name: v)
            d.fragmentFunction = lib.makeFunction(name: f)
            d.rasterSampleCount = Self.campioni
            d.stencilAttachmentPixelFormat = .stencil8
            guard d.vertexFunction != nil, d.fragmentFunction != nil, let a = d.colorAttachments[0] else { return nil }
            a.pixelFormat = .bgra8Unorm
            a.isBlendingEnabled = true
            // la luce si somma a quella che c'è; la ghiera invece va sotto al reattore già disegnato
            a.sourceRGBBlendFactor = sotto ? .oneMinusDestinationAlpha : .one
            a.sourceAlphaBlendFactor = sotto ? .oneMinusDestinationAlpha : .one
            a.destinationRGBBlendFactor = .one
            a.destinationAlphaBlendFactor = .one
            return try? s.makeRenderPipelineState(descriptor: d)
        }
        // un gruppo lascia il suo numero dove passa: dove è già passato non si somma a se stesso, come un tracciato solo
        func stampo(_ uno: Bool) -> (any MTLDepthStencilState)? {
            let d = MTLDepthStencilDescriptor()
            if uno {
                let f = MTLStencilDescriptor()
                f.stencilCompareFunction = .notEqual
                f.depthStencilPassOperation = .replace
                d.frontFaceStencil = f
                d.backFaceStencil = f
            }
            return s.makeDepthStencilState(descriptor: d)
        }
        guard let a = tubo("trattoV", "trattoF", sotto: false), let b = tubo("trattoV", "trattoF", sotto: true), let t = tubo("tondaV", "tondaF", sotto: false),
              let u = stampo(true), let q = stampo(false) else { return nil }
        scheda = s; coda = c
        somma = a; sotto = b; tonda = t
        unaVolta = u; sempre = q
    }

    /// Un fotogramma, un pezzo dopo l'altro.
    func disegna(_ e: any MTLRenderCommandEncoder, _ vista: VistaReattore, foglio: any MTLBuffer, pezzi: [PezzoLuce]) {
        var v = vista
        e.setVertexBytes(&v, length: MemoryLayout<VistaReattore>.stride, index: 1)
        e.setFragmentBytes(&v, length: MemoryLayout<VistaReattore>.stride, index: 1)
        e.setVertexBuffer(foglio, offset: 0, index: 0)
        var acceso = -1
        for (k, p) in pezzi.enumerated() {
            switch p {
            case .tratti(var g):
                let quale = g.quali.z == 1 ? 1 : 0
                if acceso != quale {
                    if acceso != 0 && acceso != 1 { e.setDepthStencilState(unaVolta) }
                    e.setRenderPipelineState(quale == 1 ? sotto : somma)
                    acceso = quale
                }
                e.setStencilReferenceValue(UInt32(k % 255 + 1))
                e.setVertexBytes(&g, length: MemoryLayout<GruppoLuce>.stride, index: 2)
                let tonde = g.forma.y == 1 || g.forma.y == 2
                e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: tonde ? 18 : 4, instanceCount: Int(g.quali.y))
            case .tonda(var q):
                if acceso != 2 { e.setRenderPipelineState(tonda); e.setDepthStencilState(sempre); acceso = 2 }
                e.setVertexBytes(&q, length: MemoryLayout<TondaLuce>.stride, index: 2)
                e.setFragmentBytes(&q, length: MemoryLayout<TondaLuce>.stride, index: 2)
                e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            }
        }
    }
}

nonisolated enum LuceReattore {
    /// I programmi della scheda. La prova tools/controlli/disegno/luce.sh li compila anche qui, come C++, e guarda cosa disegnano.
    static let programma = """
    #include <metal_stdlib>
    using namespace metal;

    struct Vista { float4 s; };
    struct Gruppo { float4 colore; float4 forma; int4 quali; };
    struct Tonda { float4 raggi; float4 posti; float4 a; float4 b; float4 c; float4 d; };
    struct Tratto { float4 pos [[position]]; float2 p; float4 colore [[flat]]; float taglio [[flat]]; };
    struct Alone { float4 pos [[position]]; float2 p; };

    static float4 schermo(float2 p, float4 s) { return float4(p.x / s.x, -p.y / s.y, 0.0, 1.0); }
    static float dentro(float2 p, float raggio, float scala) { return raggio > 0.0 ? clamp(0.5 + (raggio - length(p)) * scala, 0.0, 1.0) : 1.0; }

    vertex Tratto trattoV(uint v [[vertex_id]], uint i [[instance_id]], device const float4 *tratti [[buffer(0)]],
                          constant Vista &vista [[buffer(1)]], constant Gruppo &g [[buffer(2)]]) {
        float4 q = tratti[uint(g.quali.x) + i];
        int forma = int(g.forma.y + 0.5);
        float2 p;
        float luce = 1.0;
        if (forma == 1 || forma == 2) {
            // estremi tondi (o un punto): diciotto vertici attorno, mezzo giro per parte
            float2 a = q.xy;
            float2 b = forma == 2 ? q.xy : q.zw;
            float2 d = b - a;
            float l = length(d);
            float r = forma == 2 ? q.z : g.forma.x;
            float2 u = l > 0.00001 ? d / l : float2(1.0, 0.0);
            float2 n = float2(-u.y, u.x);
            int k = (v & 1u) ? 17 - int(v >> 1) : int(v >> 1);
            bool dila = k < 9;
            float w = float(dila ? k : k - 9) * (M_PI_F / 8.0) + (dila ? -M_PI_2_F : M_PI_2_F);
            p = (dila ? b : a) + r * (cos(w) * u + sin(w) * n);
        } else if (forma == 3) {
            p = float2((v & 1u) ? q.z : q.x, (v & 2u) ? q.w : q.y);
        } else if (forma == 4) {
            float w = (v & 1u) ? q.y : q.x;
            float r = (v & 2u) ? q.w : q.z;
            p = r * float2(cos(w), sin(w));
            luce = 1.0 - float(i) / max(g.forma.w, 1.0);
        } else {
            float2 d = q.zw - q.xy;
            float l = length(d);
            float2 u = l > 0.00001 ? d / l : float2(1.0, 0.0);
            float2 n = float2(-u.y, u.x) * g.forma.x;
            p = ((v & 2u) ? q.zw : q.xy) + ((v & 1u) ? n : -n);
        }
        Tratto o;
        o.pos = schermo(p, vista.s);
        o.p = p;
        o.colore = g.colore * luce;
        o.taglio = g.forma.z;
        return o;
    }

    fragment float4 trattoF(Tratto in [[stage_in]], constant Vista &vista [[buffer(1)]]) {
        return in.colore * dentro(in.p, in.taglio, vista.s.z);
    }

    vertex Alone tondaV(uint v [[vertex_id]], constant Vista &vista [[buffer(1)]], constant Tonda &q [[buffer(2)]]) {
        float r = q.raggi.z > 0.0 ? min(q.raggi.y, q.raggi.z + 1.0) : q.raggi.y;
        float2 p = float2((v & 1u) ? r : -r, (v & 2u) ? r : -r);
        Alone o;
        o.pos = schermo(p, vista.s);
        o.p = p;
        return o;
    }

    fragment float4 tondaF(Alone in [[stage_in]], constant Vista &vista [[buffer(1)]], constant Tonda &q [[buffer(2)]]) {
        float u = clamp((length(in.p) - q.raggi.x) / max(q.raggi.y - q.raggi.x, 0.0001), 0.0, 1.0);
        float4 c = mix(q.a, q.b, clamp((u - q.posti.x) / max(q.posti.y - q.posti.x, 0.0001), 0.0, 1.0));
        c = mix(c, q.c, clamp((u - q.posti.y) / max(q.posti.z - q.posti.y, 0.0001), 0.0, 1.0));
        c = mix(c, q.d, clamp((u - q.posti.z) / max(q.posti.w - q.posti.z, 0.0001), 0.0, 1.0));
        c = c * dentro(in.p, q.raggi.z, vista.s.z);
        // mezzo livello di grana: le sfumature scure non fanno gradini
        float grana = fract(52.9829189 * fract(dot(floor(in.pos.xy), float2(0.06711056, 0.00583715)))) - 0.5;
        return c.w > 0.004 ? c + float4(grana, grana, grana, grana) / 255.0 : c;
    }
    """
}

// MARK: - Il filo del disegno

/// Un filo tutto per il disegno: il suo orologio batte anche quando il filo dello schermo sta aspettando.
nonisolated final class FiloLuce: @unchecked Sendable {
    static let condiviso = FiloLuce()
    private let pronto = DispatchSemaphore(value: 0)
    private var giro: CFRunLoop?

    private init() {
        let f = Thread { [self] in
            giro = CFRunLoopGetCurrent()
            RunLoop.current.add(NSMachPort(), forMode: .common)                 // tiene vivo il giro anche quando non c'è niente da disegnare
            pronto.signal()
            while true { autoreleasepool { _ = RunLoop.current.run(mode: .default, before: .distantFuture) } }
        }
        f.name = "it.discosizer.jarvis.luce"
        f.qualityOfService = .userInteractive
        f.start()
        pronto.wait()
    }

    func fai(_ lavoro: @escaping @Sendable () -> Void) {
        guard let giro else { return }
        CFRunLoopPerformBlock(giro, CFRunLoopMode.commonModes.rawValue, lavoro)
        CFRunLoopWakeUp(giro)
    }
}

/// Il reattore che gira da solo. Dal filo dello schermo riceve solo la fase di JARVIS, se è piccolo, se è coperto e quanto è grande.
nonisolated final class MotoreReattore: NSObject, @unchecked Sendable {
    private struct Comando {
        var fase = FaseLuce.attesa
        var piccolo = false, coperto = false, dietro = false
        var grande = CGSize.zero
        var fermo: Bool { coperto || dietro || grande.width < 1 }
    }
    private let r: RisorseReattore
    private let strato: CAMetalLayer
    private let blocco = NSLock()
    private var comando = Comando()                          // scritto dal filo dello schermo, letto a ogni fotogramma: sempre sotto il lucchetto
    private let acceso: @Sendable () -> Void

    // da qui in giù li tocca solo il filo del disegno
    private let scena: ScenaReattore
    private let fogli: [any MTLBuffer]
    private let posti = DispatchSemaphore(value: 2)
    private var orologio: CADisplayLink?
    private var morbidi: (any MTLTexture)?, stampi: (any MTLTexture)?
    private var misura = CGSize.zero
    private var giro = 0, disegnati = 0
    private var scarto = 0.0, ultimo = 0.0
    private var vista: Comando?
    private var mixDa = 0.0, mixA = 0.0, mixInizio = -1000.0, voceDa = 0.0, voceA = 0.0, voceInizio = -1000.0
    private var tacche = 0.0, trattini = 0.0, raggio = 0.0
    private var visti = 0, persi = 0, buco = 0.0, partita = 0.0, passo = 1.0 / 120

    init?(_ r: RisorseReattore, strato: CAMetalLayer, acceso: @escaping @Sendable () -> Void) {
        self.r = r
        self.strato = strato
        self.acceso = acceso
        var f: [any MTLBuffer] = []
        for _ in 0..<3 {
            guard let b = r.scheda.makeBuffer(length: ScenaReattore.quanti * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared) else { return nil }
            f.append(b)
        }
        fogli = f
        scena = ScenaReattore(foglio: f[0].contents().assumingMemoryBound(to: SIMD4<Float>.self))
        super.init()
    }

    // MARK: Dal filo dello schermo

    func cambia(fase: FaseLuce? = nil, piccolo: Bool? = nil, coperto: Bool? = nil, dietro: Bool? = nil, grande: CGSize? = nil) {
        blocco.lock()
        let era = comando.fermo
        if let fase { comando.fase = fase }
        if let piccolo { comando.piccolo = piccolo }
        if let coperto { comando.coperto = coperto }
        if let dietro { comando.dietro = dietro }
        if let grande { comando.grande = grande }
        let riparte = era && !comando.fermo
        blocco.unlock()
        if riparte { FiloLuce.condiviso.fai { [self] in ultimo = 0; orologio?.isPaused = false } }
    }
    func accendi() {
        FiloLuce.condiviso.fai { [self] in
            guard orologio == nil else { return }
            scarto = Date().timeIntervalSinceReferenceDate - CACurrentMediaTime()
            let l = CADisplayLink(target: self, selector: #selector(scatta(_:)))
            l.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
            l.add(to: .current, forMode: .common)
            orologio = l
        }
    }
    func spegni() {
        FiloLuce.condiviso.fai { [self] in
            orologio?.invalidate()
            orologio = nil
            chiudiMisura()
        }
    }

    // MARK: Dal filo del disegno

    @objc private func scatta(_ l: CADisplayLink) { autoreleasepool { fotogramma(l) } }

    private func fotogramma(_ l: CADisplayLink) {
        blocco.lock()
        let c = comando
        blocco.unlock()
        guard !c.fermo else { l.isPaused = true; chiudiMisura(); return }
        let ora = l.targetTimestamp, atteso = max(1.0 / 125, ora - l.timestamp), dt = ultimo > 0 ? min(0.1, max(0, ora - ultimo)) : atteso
        conta(ora: ora, atteso: atteso)
        ultimo = ora
        let t = scarto + ora                                                    // l'ora di sempre: il disegno riprende da dov'è quello di prima
        guarda(c, t)
        // la ghiera: gli angoli crescono un passo per volta, così cambiando fase cambia la velocità e non salta niente
        let fretta: Double = c.fase == .elaboro ? 2.2 : (c.fase == .ascolto ? 1.4 : 1), intero = 2 * Double.pi
        tacche = (tacche + dt * 0.03 * fretta).truncatingRemainder(dividingBy: intero)
        trattini = (trattini + dt * 0.12 * fretta).truncatingRemainder(dividingBy: intero)
        raggio = (raggio + dt * 0.7 * fretta).truncatingRemainder(dividingBy: intero)

        let letto = Volume.voce.leggi(), attivo = c.fase == .ascolto || c.fase == .parlo
        var m = MomentoReattore()
        m.t = t
        m.fase = c.fase
        m.vol = attivo ? letto.voce : 0
        m.energia = attivo ? letto.energia : 0
        m.tv = Giri.reattore.avanza(velocita(c.fase), ora: Date(timeIntervalSinceReferenceDate: t))
        m.mix = miscela(t)
        m.nebbia = 0.38 + 0.62 * voceDolce(t)
        m.tacche = tacche; m.trattini = trattini; m.raggio = raggio

        // la scheda grafica è indietro di due fotogrammi: questo si salta, e il filo non aspetta mai
        guard posti.wait(timeout: .now()) == .success else { persi += 1; return }
        if misura != c.grande { prepara(c.grande) }
        giro = (giro + 1) % fogli.count
        let foglio = fogli[giro], p = posti
        scena.prepara(su: foglio.contents().assumingMemoryBound(to: SIMD4<Float>.self), m)
        let q0 = CACurrentMediaTime()
        guard let morbidi, let stampi, let b = r.coda.makeCommandBuffer(), let tela = strato.nextDrawable() else { p.signal(); return }
        let q1 = CACurrentMediaTime(); if q1 - q0 > 0.003 { RegistaTocco.tela("nextDrawable aspetta \(Int((q1 - q0) * 250) * 4) ms") }
        let d = MTLRenderPassDescriptor()
        if let a = d.colorAttachments[0] {
            a.texture = morbidi
            a.resolveTexture = tela.texture
            a.loadAction = .clear
            a.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            a.storeAction = .multisampleResolve
        }
        d.stencilAttachment.texture = stampi
        d.stencilAttachment.loadAction = .clear
        d.stencilAttachment.clearStencil = 0
        d.stencilAttachment.storeAction = .dontCare
        guard let e = b.makeRenderCommandEncoder(descriptor: d) else { p.signal(); return }
        var v = VistaReattore()
        v.s = SIMD4(Float(ScenaReattore.lato / 2), Float(ScenaReattore.lato / 2), Float(Double(c.grande.width) / ScenaReattore.lato), 0)
        r.disegna(e, v, foglio: foglio, pezzi: scena.pezzi)
        e.endEncoding()
        let finito: @Sendable (any MTLCommandBuffer) -> Void = { _ in p.signal() }
        b.addCompletedHandler(finito)
        b.present(tela)
        // l'app che va dietro non può più usare la scheda grafica: si guarda un'ultima volta, col lucchetto, e poi si manda
        blocco.lock()
        let via = !comando.dietro
        if via { b.commit() }
        blocco.unlock()
        guard via else { p.signal(); return }
        disegnati += 1
        #if DEBUG
        RegistaTocco.luce(ora)
        #endif
        if disegnati == 4 { acceso() }                                          // è già sullo schermo: il disegno di prima può lasciare il posto
    }

    private func velocita(_ f: FaseLuce) -> Double {
        switch f { case .attesa: return 0.35; case .ascolto: return 0.7; case .elaboro: return 1.6; case .parlo: return 1.0 }
    }

    /// La fase è cambiata: il colore (0,9 s) e la luce della voce (0,35 s) partono da dove sono, come sempre.
    private func guarda(_ c: Comando, _ t: Double) {
        let caldo: Double = c.fase == .elaboro || c.fase == .parlo ? 1 : 0, voce: Double = c.fase == .attesa && !c.piccolo ? 0 : 1
        guard let era = vista else {
            mixDa = caldo; mixA = caldo; voceDa = voce; voceA = voce
            tacche = (t * 0.03).truncatingRemainder(dividingBy: 2 * .pi)
            trattini = (t * 0.12 * ScenaReattore.ghiera * 0.45).truncatingRemainder(dividingBy: 5.8) / (ScenaReattore.ghiera * 0.45)
            raggio = (t * 0.7).truncatingRemainder(dividingBy: 2 * .pi)
            vista = c
            return
        }
        guard era.fase != c.fase || era.piccolo != c.piccolo else { return }
        mixDa = miscela(t); mixA = caldo; mixInizio = t
        voceDa = voceDolce(t); voceA = voce; voceInizio = t
        vista = c
    }
    private func miscela(_ t: Double) -> Double {
        let p = min(1, max(0, (t - mixInizio) / 0.9))
        return mixDa + (mixA - mixDa) * p * p * (3 - 2 * p)
    }
    private func voceDolce(_ t: Double) -> Double { voceA + (voceDa - voceA) * exp(-max(0, t - voceInizio) / 0.35) }

    private func prepara(_ g: CGSize) {
        func foglia(_ f: MTLPixelFormat) -> (any MTLTexture)? {
            let d = MTLTextureDescriptor()
            d.textureType = .type2DMultisample
            d.sampleCount = RisorseReattore.campioni
            d.pixelFormat = f
            d.width = max(1, Int(g.width))
            d.height = max(1, Int(g.height))
            d.usage = .renderTarget
            #if targetEnvironment(simulator)
            d.storageMode = .private
            #else
            d.storageMode = .memoryless                                         // vive solo dentro la scheda grafica: niente memoria del telefono
            #endif
            return r.scheda.makeTexture(descriptor: d)
        }
        morbidi = foglia(.bgra8Unorm)
        stampi = foglia(.stencil8)
        strato.drawableSize = g
        misura = g
    }

    // MARK: La misura (tabella jarvis_fotogrammi, «reattore»)

    private func conta(ora: Double, atteso: Double) {
        if ultimo > 0 {
            let dt = ora - ultimo, mancati = Int((dt / atteso).rounded()) - 1
            if mancati > 0 { persi += mancati }
            buco = max(buco, dt)
        } else if partita == 0 {
            partita = ora
        }
        passo = atteso
        visti += 1
    }
    /// Si ferma (coperto, dietro o smontato): una riga sola, se ha girato almeno cinque secondi.
    private func chiudiMisura() {
        let n = visti, p = persi, b = buco, d = ultimo - partita, hz = Int((1 / passo).rounded())
        visti = 0; persi = 0; buco = 0; partita = 0; ultimo = 0
        guard d >= 5, n > 100 else { return }
        Task { @MainActor in Fotogrammi.condiviso.riga("reattore", durata: d, fotogrammi: n, persi: p, buco: b, hz: hz) }
    }
}

// MARK: - Per SwiftUI

final class SchermoReattore: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var motore: MotoreReattore?
    /// Sul Mac e sull'iPad il reattore cresce con la finestra: i punti si infittiscono con lui, così resta nitido.
    private var fitta: CGFloat = 1

    init(risorse: RisorseReattore, acceso: @escaping @MainActor () -> Void) {
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        guard let s = layer as? CAMetalLayer else { return }
        s.device = risorse.scheda
        s.pixelFormat = .bgra8Unorm
        s.framebufferOnly = true
        s.isOpaque = false
        s.maximumDrawableCount = 3
        s.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        let m = MotoreReattore(risorse, strato: s) { Task { @MainActor in acceso() } }
        m?.cambia(dietro: UIApplication.shared.applicationState == .background)
        motore = m
        let c = NotificationCenter.default
        c.addObserver(self, selector: #selector(vaDietro), name: UIApplication.didEnterBackgroundNotification, object: nil)
        c.addObserver(self, selector: #selector(torna), name: UIApplication.willEnterForegroundNotification, object: nil)
    }
    required init?(coder: NSCoder) { return nil }

    func aggiorna(_ fase: Fase, piccolo: Bool, coperto: Bool, fitta q: Double) {
        let f: FaseLuce
        switch fase { case .attesa: f = .attesa; case .ascolto: f = .ascolto; case .elaboro: f = .elaboro; case .parlo: f = .parlo }
        motore?.cambia(fase: f, piccolo: piccolo, coperto: coperto)
        if fitta != CGFloat(q) { fitta = CGFloat(q); setNeedsLayout() }
    }
    @objc private func vaDietro() { motore?.cambia(dietro: true) }
    @objc private func torna() { motore?.cambia(dietro: false) }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0 else { return }
        let k = max(1, traitCollection.displayScale)
        layer.contentsScale = k
        let punti = min(2048, (bounds.width * k * fitta).rounded())
        motore?.cambia(grande: CGSize(width: punti, height: punti))
    }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { motore?.spegni() } else { motore?.accendi() }
    }
    func smonta() { motore?.spegni() }
}

private struct ReattoreSuLuce: UIViewRepresentable {
    let risorse: RisorseReattore
    let fase: Fase
    let piccolo: Bool, coperto: Bool
    let fitta: Double
    let acceso: @MainActor () -> Void
    func makeUIView(context: Context) -> SchermoReattore {
        let v = SchermoReattore(risorse: risorse, acceso: acceso)
        v.aggiorna(fase, piccolo: piccolo, coperto: coperto, fitta: fitta)
        return v
    }
    func updateUIView(_ v: SchermoReattore, context: Context) { v.aggiorna(fase, piccolo: piccolo, coperto: coperto, fitta: fitta) }
    static func dismantleUIView(_ v: SchermoReattore, coordinator: ()) { v.smonta() }
}

/// Il reattore con la sua ghiera, sulla scheda grafica. Finché non è pronta (e se mancasse) lo disegnano AnelliHUD e Reattore, lo stesso disegno: il passaggio
/// non si vede.
struct ReattoreVivo: View {
    let fase: Fase
    let piccolo: Bool
    @Environment(\.jarvisCoperto) private var coperto
    @State private var risorse: RisorseReattore?
    @State private var acceso = false
    /// Quante volte è più grande del suo disegno (1 sull'iPhone; sul Mac cresce con la finestra), a quarti.
    @State private var fitta = 1.0

    var body: some View {
        ZStack {
            if !acceso {
                AnelliHUD(fase: fase).frame(width: ScenaReattore.ghiera, height: ScenaReattore.ghiera)
                Reattore(fase: fase, piccolo: piccolo).frame(width: ScenaReattore.lato, height: ScenaReattore.lato)
            }
            if let risorse {
                ReattoreSuLuce(risorse: risorse, fase: fase, piccolo: piccolo, coperto: coperto, fitta: fitta) { acceso = true }
                    .frame(width: ScenaReattore.lato, height: ScenaReattore.lato)
                    .opacity(acceso ? 1 : 0)
            }
        }
        .onGeometryChange(for: Double.self) { g in
            let q = Double(g.frame(in: .global).width) / ScenaReattore.lato
            return q < 1.1 ? 1 : min(3, (q * 4).rounded(.up) / 4)
        } action: { fitta = $0 }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task { if risorse == nil { risorse = await RisorseReattore.carica() } }
    }
}
#endif
