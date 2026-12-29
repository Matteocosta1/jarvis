#if canImport(Metal)
import Foundation
import Metal
import CoreGraphics
import ImageIO

// 29 dic 2026 · CIELO: il programma della scheda grafica compilato e fatto girare davvero, sul Mac di GitHub (dove non c'è Metal questa parte si salta).
// Disegna gli stessi fotogrammi dell'app (GraficaCielo, la stessa che usa lo schermo), controlla che dentro ci sia quello che deve esserci e salva le
// fotografie. La chiama ProvaCielo.swift, alla fine.
enum ProvaLuce {
    static var bene = 0, male = 0
    /// Quanto ha lavorato la scheda grafica, un fotogramma dopo l'altro (millesimi).
    static var gpu: [Double] = []
    static func v(_ che: String, _ ok: Bool, _ dato: Any = "") { if ok { bene += 1 } else { male += 1; print("  ✗ \(che) → \(dato)") } }

    /// Un fotogramma vero, letto punto per punto (blu, verde, rosso, quanto copre).
    struct Foto {
        let w: Int, h: Int, scala: Double, byte: [UInt8]
        func punto(_ x: Double, _ y: Double) -> (luce: Int, copre: Int) {
            let i = max(0, min(w - 1, Int(x * scala))), j = max(0, min(h - 1, Int(y * scala))), k = (j * w + i) * 4
            return (max(Int(byte[k]), Int(byte[k + 1]), Int(byte[k + 2])), Int(byte[k + 3]))
        }
        /// Il punto più luminoso attorno.
        func luce(_ x: Double, _ y: Double, raggio r: Double) -> Int {
            var m = 0
            for a in stride(from: -r, through: r, by: 0.5) { for b in stride(from: -r, through: r, by: 0.5) { m = max(m, punto(x + a, y + b).luce) } }
            return m
        }
        func salva(_ f: String, sopra: Bool) {
            // sopra la ripresa: un cielo di città scuro
            var b = byte
            if sopra { for k in stride(from: 0, to: b.count, by: 4) { let q = 255 - Int(b[k + 3]); for (c, fondo) in [(0, 26), (1, 18), (2, 14)] { b[k + c] = UInt8(min(255, Int(b[k + c]) + fondo * q / 255)) }; b[k + 3] = 255 } }
            guard let p = CGDataProvider(data: Data(b) as CFData), let s = CGColorSpace(name: CGColorSpace.sRGB),
                  let i = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: s,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: p, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
                  let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: f) as CFURL, "public.png" as CFString, 1, nil) else { return }
            CGImageDestinationAddImage(d, i, nil)
            _ = CGImageDestinationFinalize(d)
        }
    }

    /// A parte, in una funzione che non aspetta: dentro una «async» Xcode sceglie l'altra makeLibrary, quella che aspetta.
    private static func compila(_ s: any MTLDevice) throws { _ = try s.makeLibrary(source: LuceCielo.programma, options: nil) }

    static func tutte(_ d: DatiCielo, _ dove: String) async {
        guard let s = MTLCreateSystemDefaultDevice(), let coda = s.makeCommandQueue() else { print("  qui non c'è una scheda grafica: saltata"); return }
        print("  scheda grafica: \(s.name)")
        do { try compila(s) } catch { v("il programma si compila", false, error); return }
        let inizio = Date()
        guard let g = GraficaCielo(s, d, scala: 2) else { v("la scheda grafica si prepara", false); return }
        print("  preparata in \(Int(Date().timeIntervalSince(inizio) * 1000)) ms, con \(g.lettere.posti.map(\.count)) lettere")
        try? FileManager.default.createDirectory(atPath: dove, withIntermediateDirectories: true)

        func scatta(_ w: Double, _ h: Double, _ vista: VistaCieloGPU, _ forme: [FormaCielo], _ dietro: Int, _ sotto: Int, _ terra: Bool, tutto: Bool, scala: Double = 2) -> Foto? {
            let W = Int(w * scala), H = Int(h * scala), t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: W, height: H, mipmapped: false)
            t.usage = [.renderTarget, .shaderRead]
            t.storageMode = .shared
            guard let tela = s.makeTexture(descriptor: t), let foglio = s.makeBuffer(length: max(1, forme.count) * MemoryLayout<FormaCielo>.stride, options: .storageModeShared), let b = coda.makeCommandBuffer() else { return nil }
            forme.withUnsafeBytes { q in if let da = q.baseAddress, !forme.isEmpty { foglio.contents().copyMemory(from: da, byteCount: q.count) } }
            let passo = MTLRenderPassDescriptor()
            passo.colorAttachments[0].texture = tela
            passo.colorAttachments[0].loadAction = .clear
            passo.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            passo.colorAttachments[0].storeAction = .store
            guard let e = b.makeRenderCommandEncoder(descriptor: passo) else { return nil }
            g.disegna(e, vista, foglio: foglio, forme: forme.count, dietro: dietro, sotto: sotto, terra: terra, tutto: tutto)
            e.endEncoding()
            b.commit()
            b.waitUntilCompleted()
            gpu.append((b.gpuEndTime - b.gpuStartTime) * 1000)
            if let x = b.error { v("il fotogramma si disegna", false, x); return nil }
            var o = [UInt8](repeating: 0, count: W * H * 4)
            tela.getBytes(&o, bytesPerRow: W * 4, from: MTLRegionMake2D(0, 0, W, H), mipmapLevel: 0)
            return Foto(w: W, h: H, scala: scala, byte: o)
        }

        let m = MotoreCielo(dati: d, fuso: TimeZone(identifier: "Europe/Rome")!), sera = 1798576200000.0          // 29 dicembre 2026, 21:30 a Milano
        func mano(_ ms: Double) async -> ProvaScena.Mano { let a = await ProvaScena.Mano(d, m, ms); a.s.lettere(g.lettere); return a }
        func foto(_ a: ProvaScena.Mano, _ nome: String) -> Foto? {
            let c = a.s
            guard let f = scatta(c.W, c.H, c.vista(scala: 2), c.pennello.forme, c.dietro, c.sotto, c.terra, tutto: true) else { v("fotografia \(nome)", false); return nil }
            f.salva("\(dove)/\(nome).png", sopra: true)
            // i nomi si leggono: in ognuno ci sono punti luminosi
            for r in c.nomiPosati { var n = 0; for x in stride(from: r.x, to: r.z, by: 0.5) { for y in stride(from: r.y, to: r.w, by: 0.5) where f.punto(x, y).luce > 110 { n += 1 } }; v("\(nome): il nome in \(Int(r.x)),\(Int(r.y)) si legge", n > 12, n) }
            return f
        }

        let a = await mano(sera)
        a.telefono = (az: 135, alt: 42, rollio: 0.03)
        a.accendi()
        if let i = d.stellaDi["Betelgeuse"], let k = d.figuraDi["Ori"] {
            a.s.aggancia(.costellazione(k))
            a.passa(1.4)
            if let f = foto(a, "1-orione"), let q = a.s.vettore(.stella(i)), let p = a.s.punto(q) {
                v("Betelgeuse brilla dove deve stare", f.luce(p.x, p.y, raggio: 3) > 150, f.luce(p.x, p.y, raggio: 3))
                v("col telefono la ripresa si vede: il cielo non la copre", f.punto(380, 700).copre < 40, f.punto(380, 700).copre)
            }
        }
        a.trascina(-140, 40)
        a.passa(0.7)
        if let f = foto(a, "2-a-mano") { v("a mano il cielo copre tutta la ripresa", [(5.0, 5.0), (388, 5), (200, 400), (5, 847), (388, 847)].allSatisfy { f.punto($0.0, $0.1).copre == 255 }) }
        _ = a.s.cerca(.pianeta(.giove)); a.s.campo = 26.6; a.passa(1.6)
        if let f = foto(a, "3-giove-3x"), let q = a.s.vettore(.pianeta(.giove)), let p = a.s.punto(q) { v("Giove brilla al centro", f.luce(p.x, p.y, raggio: 2) > 200, f.luce(p.x, p.y, raggio: 2)) }
        a.s.campo = 106; a.s.vai(200, 6); a.passa(0.8)
        _ = foto(a, "4-orizzonte")
        let tardi = await mano(sera + 4 * 3600e3)
        tardi.accendi(); _ = tardi.s.cerca(.pianeta(.luna)); tardi.passa(1.5)
        if let f = foto(tardi, "5-luna"), let q = tardi.s.vettore(.pianeta(.luna)), let p = tardi.s.punto(q) { v("la Luna si vede", f.luce(p.x, p.y, raggio: 8) > 170, f.luce(p.x, p.y, raggio: 8)) }
        let giorno = await mano(sera - 9.5 * 3600e3)
        giorno.accendi(); giorno.s.vai(180, 30); giorno.passa(1)
        _ = foto(giorno, "6-giorno")

        // quanto pesa alla grandezza vera di un iPhone Pro (1179 × 2556): il fotogramma più carico, tutto il cielo disegnato e l'orizzonte
        a.s.campo = 71; a.s.vai(135, 20); a.passa(1.2)
        gpu = []
        for _ in 0..<40 { let c = a.s; _ = scatta(c.W, c.H, c.vista(scala: 3), c.pennello.forme, c.dietro, c.sotto, c.terra, tutto: true, scala: 3) }
        let g3 = gpu.sorted()
        if g3.count > 20 { print(String(format: "  la scheda grafica, a 1179 × 2556: metà dei fotogrammi in %.2f ms, il più lungo %.2f ms (a 120 Hz ce ne sono 8,33)", g3[g3.count / 2], g3.last!)) }

        // gli ologrammi della scheda
        var o = OlogrammaAstro(dati: d)
        let q = await m.aggiorna(sera)
        o.lune = OlogrammaAstro.luneDiGiove(sera)
        v("le quattro lune di Giove", o.lune.count == 4, o.lune.count)
        for (nome, astro) in [("orione", d.figuraDi["Ori"].map { Astro.costellazione($0) }), ("sirio", d.stellaDi["Sirio"].map { Astro.stella($0) }), ("luna", Astro.pianeta(.luna)), ("giove", .pianeta(.giove)), ("saturno", .pianeta(.saturno)), ("stazione", .satellite(Orbita.stazione))] {
            guard let astro else { v("ologramma \(nome)", false); continue }
            var p = PennelloCielo()
            p.lettere = g.lettere
            o.disegna(astro, q, satellite: nil, t: 12.3, da: 3.4, sole: 0.6, calmo: false, &p)
            var w = VistaCieloGPU()
            w.s = SIMD4(Float(OlogrammaAstro.W), Float(OlogrammaAstro.H), 3, 0)
            w.t = SIMD4(ScenaCielo.ciano.x, ScenaCielo.ciano.y, ScenaCielo.ciano.z, -1)
            guard let f = scatta(OlogrammaAstro.W, OlogrammaAstro.H, w, p.forme, 0, 0, false, tutto: false, scala: 3) else { v("ologramma \(nome)", false); continue }
            f.salva("\(dove)/ologramma-\(nome).png", sopra: true)
            var n = 0
            for k in stride(from: 3, to: f.byte.count, by: 4) where f.byte[k] > 60 { n += 1 }
            v("ologramma \(nome) disegnato", n > 300, n)
        }
    }
}
#endif
