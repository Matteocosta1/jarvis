#if canImport(Metal)
import Foundation
import Metal
import CoreGraphics
import CoreText
#if canImport(UIKit)
import UIKit
private typealias Carattere = UIFont
#else
import AppKit
private typealias Carattere = NSFont
#endif

// MARK: - CIELO · la scheda grafica (29 dic 2026)
// I cinque programmi, quello che non cambia mai (stelle, righe delle figure, tetti) e l'ordine in cui si disegna un fotogramma. Senza schermo: lo usano
// l'app (CieloVista.swift) e la prova su GitHub (.github/prove/cielo/ProvaLuce.swift), così quello che si prova è quello che si vede.

nonisolated final class GraficaCielo: @unchecked Sendable {
    private let cielo: any MTLRenderPipelineState, terra: any MTLRenderPipelineState, stelle: any MTLRenderPipelineState
    private let linee: any MTLRenderPipelineState, forme: any MTLRenderPipelineState
    private let bufStelle: any MTLBuffer, bufLinee: any MTLBuffer, bufTetti: any MTLBuffer
    private let nStelle: Int, nLinee: Int
    private let atlante: any MTLTexture
    let lettere: LettereCielo

    /// `scala`: i punti schermo per punto (3 sugli iPhone Pro), per le lettere.
    init?(_ s: any MTLDevice, _ dati: DatiCielo, scala: Double) {
        guard let lib = try? s.makeLibrary(source: LuceCielo.programma, options: nil) else { return nil }
        func tubo(_ v: String, _ f: String) -> (any MTLRenderPipelineState)? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = lib.makeFunction(name: v)
            d.fragmentFunction = lib.makeFunction(name: f)
            guard d.vertexFunction != nil, d.fragmentFunction != nil, let a = d.colorAttachments[0] else { return nil }
            a.pixelFormat = .bgra8Unorm
            a.isBlendingEnabled = true
            a.sourceRGBBlendFactor = .one
            a.sourceAlphaBlendFactor = .one
            a.destinationRGBBlendFactor = .oneMinusSourceAlpha
            a.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try? s.makeRenderPipelineState(descriptor: d)
        }
        func foglio(_ v: [SIMD4<Float>]) -> (any MTLBuffer)? { s.makeBuffer(bytes: v, length: MemoryLayout<SIMD4<Float>>.stride * v.count, options: .storageModeShared) }
        let st: [SIMD4<Float>] = ScenaCielo.stelle(dati), li: [SIMD4<Float>] = ScenaCielo.linee(dati), te: [Float] = PaeseCielo.tetti
        guard let a = tubo("cieloV", "cieloF"), let b = tubo("cieloV", "terraF"), let e = tubo("stellaV", "stellaF"), let l = tubo("lineaV", "lineaF"), let f = tubo("formaV", "formaF"),
              let bs = foglio(st), let bl = foglio(li), let bt = s.makeBuffer(bytes: te, length: MemoryLayout<Float>.stride * te.count, options: .storageModeShared),
              let (t, q) = GraficaCielo.disegnaLettere(s, scala) else { return nil }
        cielo = a; terra = b; stelle = e; linee = l; forme = f
        bufStelle = bs; bufLinee = bl; bufTetti = bt
        nStelle = st.count / 2; nLinee = li.count / 2
        atlante = t; lettere = q
    }

    /// Un fotogramma, da quello più lontano a quello più vicino: il cielo dipinto, Sole Luna e pianeti, le stelle, i tetti, le righe delle figure, i nomi.
    /// `dietro` e `sotto`: quante forme stanno sotto i tetti e sotto le righe. `tutto`: il cielo intero (l'ologramma ha solo forme).
    func disegna(_ e: any MTLRenderCommandEncoder, _ vista: VistaCieloGPU, foglio: any MTLBuffer, forme n: Int, dietro: Int, sotto: Int, terra conTerra: Bool, tutto: Bool) {
        var v = vista
        let l = MemoryLayout<VistaCieloGPU>.stride, grande = MemoryLayout<FormaCielo>.stride
        e.setVertexBytes(&v, length: l, index: 1)
        e.setFragmentBytes(&v, length: l, index: 1)
        e.setFragmentTexture(atlante, index: 0)
        func pezzo(_ da: Int, _ a: Int) {
            let x = min(da, n), y = min(a, n)
            guard y > x else { return }
            e.setRenderPipelineState(forme)
            e.setVertexBuffer(foglio, offset: x * grande, index: 0)
            e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: y - x)
        }
        guard tutto else { pezzo(0, n); return }
        if v.a.w > 0 {
            e.setRenderPipelineState(cielo)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }
        pezzo(0, dietro)
        e.setRenderPipelineState(stelle)
        e.setVertexBuffer(bufStelle, offset: 0, index: 0)
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: nStelle)
        if conTerra {
            e.setRenderPipelineState(terra)
            e.setFragmentBuffer(bufTetti, offset: 0, index: 2)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }
        pezzo(dietro, sotto)
        e.setRenderPipelineState(linee)
        e.setVertexBuffer(bufLinee, offset: 0, index: 0)
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: nLinee)
        pezzo(sotto, n)
    }

    /// Le lettere di iOS (il carattere a larghezza fissa dell'app) disegnate una volta in un'immagine: sullo schermo si copiano da lì.
    private static func disegnaLettere(_ s: any MTLDevice, _ scala: Double) -> (any MTLTexture, LettereCielo)? {
        let stili: [(corpo: Double, peso: Carattere.Weight)] = [(corpo: 7, peso: .bold), (corpo: 8, peso: .semibold), (corpo: 9, peso: .bold), (corpo: 11, peso: .bold)]
        let caratteri: [Character] = (33...126).compactMap { UnicodeScalar($0).map { Character($0) } } + Array("àèéìòùÀÈÉÌÒÙ·°’‘ü×")
        let W = 1024, H = 1024
        guard let g = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        g.setFillColor(gray: 0, alpha: 1)
        g.fill(CGRect(x: 0, y: 0, width: W, height: H))
        var q = LettereCielo(), x = 24, y = 24, alta = 0                         // l'angolo in alto resta vuoto: ci puntano le lettere che non ci sono
        for (k, st) in stili.enumerated() {
            let f = Carattere.monospacedSystemFont(ofSize: st.corpo * scala, weight: st.peso)
            let segni: [NSAttributedString.Key: Any] = [.font: f, NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1)]
            let passo = CTLineGetTypographicBounds(CTLineCreateWithAttributedString(NSAttributedString(string: "0", attributes: segni) as CFAttributedString), nil, nil, nil)
            let cw = Int((passo + 2 * scala).rounded(.up)), ch = Int((st.corpo * 1.5 * scala).rounded(.up)), cap = Double(f.capHeight)
            q.passo[k] = passo / scala
            q.mezza[k] = P2(Double(cw) / 2 / scala, Double(ch) / 2 / scala)
            for c in caratteri {
                if x + cw + 2 > W { x = 24; y += alta + 2; alta = 0 }
                guard y + ch < H else { return nil }
                let riga = CTLineCreateWithAttributedString(NSAttributedString(string: String(c), attributes: segni) as CFAttributedString), largo = CTLineGetTypographicBounds(riga, nil, nil, nil)
                // il centro della cella è a metà delle maiuscole
                g.textPosition = CGPoint(x: Double(x) + (Double(cw) - largo) / 2, y: Double(H - y) - Double(ch) / 2 - cap / 2)
                CTLineDraw(riga, g)
                if let u = c.unicodeScalars.first?.value {
                    q.posti[k][u] = SIMD4(Float(x) / Float(W), Float(y) / Float(H), Float(x + cw) / Float(W), Float(y + ch) / Float(H))
                }
                x += cw + 2
                alta = max(alta, ch)
            }
        }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: W, height: H, mipmapped: false)
        d.usage = .shaderRead
        d.storageMode = .shared
        guard let byte = g.data, let t = s.makeTexture(descriptor: d) else { return nil }
        t.replace(region: MTLRegionMake2D(0, 0, W, H), mipmapLevel: 0, withBytes: byte, bytesPerRow: W)
        return (t, q)
    }
}
#endif
