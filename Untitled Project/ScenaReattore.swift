import Foundation

// MARK: - IL REATTORE SULLA SCHEDA GRAFICA · i conti (2 gen 2027)
// Il signore: «animazione a 120 Hz sfruttata a pieno sempre, fotogrammi, fluidità… usa tutto l'hardware e fa sì che hardware e software siano una cosa sola».
// Prima il reattore lo disegnava il filo dello schermo, 120 volte al secondo: ogni volta che quel filo aspettava (il microfono che si accende, una sezione
// che si apre) si fermava anche lui. Ora qui si fanno solo i conti (dove sta ogni trattino, di che colore) e li tira la scheda grafica, da un filo suo
// (LuceReattore.swift). Il disegno è quello di prima, con gli stessi numeri: ReattoreHUD (bagliore, plasma, scintille), Sintesi (il cuore) e AnelliHUD (la
// ghiera); la prova tools/controlli/disegno/reattore.sh mette i due vicini e misura la differenza. Niente SwiftUI e niente schermo.

/// In che momento è JARVIS (come `Fase`, ma senza il filo dello schermo).
nonisolated enum FaseLuce: UInt8, Sendable { case attesa, ascolto, elaboro, parlo }

/// Un gruppo di tratti dello stesso colore e dello stesso spessore: dove si toccano valgono una volta sola, come un tracciato unico.
nonisolated struct GruppoLuce {
    /// Il colore già moltiplicato per la sua forza.
    var colore = SIMD4<Float>(0, 0, 0, 0)
    /// x: mezzo spessore · y: la forma (0 tratto, 1 tratto con gli estremi tondi, 2 punto, 3 riquadro, 4 spicchio) · z: raggio del ritaglio (0: niente) ·
    /// w: in quanti passi si spegne (0: no).
    var forma = SIMD4<Float>(0, 0, 0, 0)
    /// Dal tratto `x`, quanti `y`; `z` 1: va sotto a quello che c'è già.
    var quali = SIMD4<Int32>(0, 0, 0, 0)
}

/// Una luce tonda che sfuma: fino a quattro colori, dal raggio `raggi.x` al raggio `raggi.y`.
nonisolated struct TondaLuce {
    var raggi = SIMD4<Float>(0, 0, 0, 0)
    var posti = SIMD4<Float>(0, 1, 1, 1)
    var a = SIMD4<Float>(0, 0, 0, 0), b = SIMD4<Float>(0, 0, 0, 0), c = SIMD4<Float>(0, 0, 0, 0), d = SIMD4<Float>(0, 0, 0, 0)
}

nonisolated enum PezzoLuce {
    case tratti(GruppoLuce)
    case tonda(TondaLuce)
}

/// Tutto quello che cambia da un fotogramma all'altro.
nonisolated struct MomentoReattore {
    var t = 0.0, tv = 0.0
    /// 0 ciano, 1 ambra · quanta luce diffusa (0,38 a riposo, 1 con la voce).
    var mix = 0.0, nebbia = 0.38
    var vol = 0.0, energia = 0.0
    var fase = FaseLuce.attesa
    /// La ghiera: quanto hanno girato le tacche, i trattini (al contrario) e il raggio di scansione.
    var tacche = 0.0, trattini = 0.0, raggio = 0.0
}

nonisolated final class ScenaReattore {
    /// Il lato dello strato, in punti: il cuore è 340, la ghiera 320 (ContentView.latoReattore).
    static let lato = 340.0, ghiera = 320.0
    /// Quanti tratti può avere un fotogramma.
    static let quanti = 12000

    /// Il fotogramma, dal primo pezzo all'ultimo.
    private(set) var pezzi: [PezzoLuce] = []
    private(set) var n = 0
    private var foglio: UnsafeMutablePointer<SIMD4<Float>>

    private var mix = 0.0
    private var vaschetta: [[SIMD4<Float>]] = Array(repeating: [], count: 20)
    private var nodo: [(x: Double, y: Double, z: Double, o: Double)] = []
    private var ondeGiro: [Int] = [-1, -1], ondeForza: [Double] = [0, 0]

    init(foglio: UnsafeMutablePointer<SIMD4<Float>>) {
        self.foglio = foglio
        pezzi.reserveCapacity(200)
        nodo.reserveCapacity(Dati.nodi.count)
        for k in vaschetta.indices { vaschetta[k].reserveCapacity(700) }
    }

    // MARK: Il colore

    private static let azzurro = (r: 0.26, g: 0.885, b: 0.93), arancio = (r: 1.00, g: 0.47, b: 0.10)
    private func colore(_ opacita: Double, _ schiarisci: Double) -> SIMD4<Float> {
        let a = Self.azzurro, b = Self.arancio
        let r = a.r + (b.r - a.r) * mix, g = a.g + (b.g - a.g) * mix, bl = a.b + (b.b - a.b) * mix
        let o = max(0, min(1, opacita))
        return SIMD4(Float((r + (1 - r) * schiarisci) * o), Float((g + (1 - g) * schiarisci) * o), Float((bl + (1 - bl) * schiarisci) * o), Float(o))
    }
    /// La ghiera ha i suoi due colori (il ciano dell'app e l'arancione di iOS).
    private func coloreGhiera(_ opacita: Double) -> SIMD4<Float> {
        let r = 0.282 + (1 - 0.282) * mix, g = 0.886 + (0.624 - 0.886) * mix, b = 0.91 + (0.039 - 0.91) * mix
        return SIMD4(Float(r * opacita), Float(g * opacita), Float(b * opacita), Float(opacita))
    }

    // MARK: I tratti

    private func metti(_ q: SIMD4<Float>) {
        guard n < Self.quanti else { return }
        foglio[n] = q
        n += 1
    }
    private func linea(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) { metti(SIMD4(Float(x0), Float(y0), Float(x1), Float(y1))) }
    private func versa(_ v: Int) -> (da: Int, quanti: Int) {
        let da = n
        for q in vaschetta[v] { metti(q) }
        return (da: da, quanti: n - da)
    }
    private func vuota(_ quante: Int) { for k in 0..<quante { vaschetta[k].removeAll(keepingCapacity: true) } }

    private func tira(_ r: (da: Int, quanti: Int), largo: Double, _ c: SIMD4<Float>, forma: Float = 0, ritaglio: Double = 0, passi: Int = 0, sotto: Bool = false) {
        guard r.quanti > 0, c.w > 0.0005 else { return }
        var g = GruppoLuce()
        g.colore = c
        g.forma = SIMD4(Float(largo / 2), forma, Float(ritaglio), Float(passi))
        g.quali = SIMD4(Int32(r.da), Int32(r.quanti), sotto ? 1 : 0, 0)
        pezzi.append(.tratti(g))
    }
    private func tonda(_ r0: Double, _ r1: Double, _ stop: [(SIMD4<Float>, Double)], ritaglio: Double) {
        var q = TondaLuce()
        q.raggi = SIMD4(Float(r0), Float(r1), Float(ritaglio), 0)
        guard let ultimo = stop.last else { return }
        func s(_ k: Int) -> (SIMD4<Float>, Double) { k < stop.count ? stop[k] : ultimo }
        q.a = s(0).0; q.b = s(1).0; q.c = s(2).0; q.d = s(3).0
        q.posti = SIMD4(Float(s(0).1), Float(s(1).1), Float(s(2).1), Float(s(3).1))
        pezzi.append(.tonda(q))
    }
    /// Un cerchio intero, a tratti corti (due gradi l'uno: la corda e l'arco non si distinguono).
    private func cerchio(_ r: Double, passi: Int = 180) -> (da: Int, quanti: Int) {
        let da = n
        var x = r, y = 0.0
        for k in 1...passi {
            let a = Double(k) / Double(passi) * 2 * .pi, x1 = r * cos(a), y1 = r * sin(a)
            linea(x, y, x1, y1)
            x = x1; y = y1
        }
        return (da: da, quanti: n - da)
    }

    // MARK: Il fotogramma

    /// Riempie `foglio` e l'elenco dei pezzi. Le coordinate sono in punti, dal centro del reattore.
    func prepara(su nuovo: UnsafeMutablePointer<SIMD4<Float>>, _ m: MomentoReattore) {
        foglio = nuovo
        n = 0
        pezzi.removeAll(keepingCapacity: true)
        mix = m.mix
        reattore(m)
        ghiera(m)
    }

    // MARK: 1 · Bagliore, plasma e scintille (ReattoreHUD)

    private func reattore(_ m: MomentoReattore) {
        let t = m.t, tv = m.tv, vol = m.vol, energia = m.energia, nebbia = m.nebbia
        let R = Self.lato / 2 * 0.80, u = R / 88, bordo = Self.lato / 2 * 145 / 154
        let ampiezza: Double, battito: Double
        switch m.fase {
        case .attesa: ampiezza = 0.035; battito = 0.5 + 0.5 * sin(t * 1.2)
        case .ascolto: ampiezza = 0.035 + 0.14 * vol; battito = 0.12 + 0.06 * sin(t * 2.5) + 0.85 * vol
        case .elaboro: ampiezza = 0.085; battito = 0.5 + 0.5 * sin(t * 6.0)
        case .parlo: ampiezza = 0.04 + 0.12 * vol; battito = 0.15 + 0.08 * sin(t * 3.0) + 0.8 * vol
        }
        // il bagliore di fondo
        let Rb = 88 * u * 1.2, forza = 0.34 + 0.12 * battito
        tonda(Rb * 0.2, Rb * 1.25, [(colore(forza * (nebbia + (1 - nebbia) * 0.35), 0), 0),
                                    (colore(forza * (0.66 + (0.8 * nebbia - 0.66) * min(1, (1 - nebbia) * 4)), 0), 0.34),
                                    (colore(0, 0), 1)], ritaglio: bordo)
        // le fasce di plasma, velate al 62 %
        let velo = 0.62, k0 = ampiezza * (0.6 + 0.4 * battito)
        for i in 0..<30 {
            let fi = Double(i), raggio = R * (0.86 + 0.0045 * fi) * (1 + 0.05 * energia)
            let b1 = tv * 1.3 + fi * 0.21, b2 = -tv * 1.7 + fi * 0.37, b3 = tv * 2.3 + fi * 0.11
            let cb1 = cos(b1) * 0.55, sb1 = sin(b1) * 0.55, cb2 = cos(b2) * 0.30, sb2 = sin(b2) * 0.30, cb3 = cos(b3) * 0.15, sb3 = sin(b3) * 0.15
            let da = n
            var x = 0.0, y = 0.0
            for (k, a) in Dati.angoli.enumerated() {
                let r = raggio * (1 + k0 * (a.s3 * cb1 + a.c3 * sb1 + a.s5 * cb2 + a.c5 * sb2 + a.s8 * cb3 + a.c8 * sb3))
                let x1 = r * a.c, y1 = r * a.s
                if k > 0 { linea(x, y, x1, y1) }
                x = x1; y = y1
            }
            let luce = 0.17 + 0.14 * (0.5 + 0.5 * sin(fi * 0.9 + t * 0.8)) + 0.2 * vol
            tira((da: da, quanti: n - da), largo: 1, colore(luce, i % 7 == 0 ? 0.5 : 0.1) * Float(velo), ritaglio: bordo)
        }
        // le scintille lungo l'anello
        let da = n
        for s in 0..<90 {
            let fs = Double(s), th = fs / 90 * 2 * .pi + tv * (0.15 + 0.1 * sin(fs))
            let o1 = sin(3 * th + tv * 1.3) * 0.55, o2 = sin(5 * th - tv * 1.7) * 0.3
            let r = R * (0.86 + 0.14 * (0.5 + 0.5 * sin(fs * 12.9898))) * (1 + ampiezza * (o1 + o2))
            let mezzo = (1.2 + 1.3 * (0.5 + 0.5 * sin(fs * 3.1 + t * 3))) / 2
            metti(SIMD4(Float(r * cos(th)), Float(r * sin(th)), Float(mezzo), 0))
        }
        tira((da: da, quanti: n - da), largo: 0, colore(0.8, 0.55) * Float(velo), forma: 2, ritaglio: bordo)
        sintesi(m, battito: battito, k: u * 1.2)
    }

    // MARK: 2 · Il cuore (Sintesi)

    /// `k`: punti per unità del mockup (il raggio del cuore è 88).
    private func sintesi(_ m: MomentoReattore, battito: Double, k: Double) {
        let t = m.t, tv = m.tv, fase = m.fase, vol = m.vol
        let rBase: Double, coll: Double
        switch fase {
        case .attesa: rBase = 0.36 + 0.012 * battito; coll = 0
        case .ascolto: rBase = 0.36; coll = 0
        case .elaboro: rBase = 0.3; coll = 0.55 + 0.1 * sin(t * 9)
        case .parlo: rBase = 0.34 + 0.16 * m.energia + 0.08 * vol; coll = 0
        }
        let rB = 0.36 + min(0.05, (rBase - 0.36) * 0.25)
        let Rs = 88 * rB * (1 - coll * 0.5) * 1.05, R0 = 88 * 0.36 * 1.05, Rsh = (R0 + (Rs - R0) * 0.4) * 1.64
        let ay = tv * 0.18, ax = 0.32 + 0.06 * sin(t * 0.15)
        let luce = fase == .elaboro ? 1 : (fase == .attesa ? 0.8 : 0.88 + 0.2 * vol)
        let acceso = fase == .elaboro ? 1 : (fase == .attesa ? 0.18 : 0.55 + 0.45 * vol)
        let ascolta = fase == .ascolto, parla = fase == .parlo
        let faseL: FaseLuce = ascolta ? .attesa : fase, volL = ascolta ? 0 : vol
        let accN = min(1, max(acceso, 0.5) + 0.12 + (ascolta ? 0.28 * vol : 0) + (parla ? 0.25 * vol : 0))
        let nucleo = Rsh * 0.58 * (parla ? 1 + 0.12 * vol : 1)
        func resp(_ per: Double, _ ph: Double) -> Double { 0.5 + 0.5 * sin(t * 2 * .pi / per + ph) }
        let dietroA = 0.5 + 0.3 * resp(12, 0), davantiA = 0.45 + 0.4 * resp(12, .pi), anelloA = 0.62 + 0.25 * resp(9, 1.3)

        // 1 · il velo, il guscio del film e i frammenti dietro
        tonda(Rsh * 0.2 * k, Rsh * 1.05 * k, [(colore(0.08 * luce, 0.3), 0), (colore(0, 0), 1)], ritaglio: 0)
        guscio(t: t, Rsh: Rsh, ax: ax, ay: ay, luce: luce, vol: volL, velo: dietroA, k: k)
        frammenti(t: t, tv: tv, R: Rsh * 0.96, luce: luce, fase: faseL, davanti: false, forza: 0.7, velo: 0.55 + 0.35 * resp(12, .pi), k: k)
        // 2 · le lineette che vengono avanti
        if parla {
            lineette(t: t, Rsh: Rsh, luce: luce * 0.55 * (0.3 + 0.7 * vol), vol: 0, fase: .attesa, r0min: nucleo / Rsh + 0.04, velocita: 0.45, spessore: 0.6, k: k)
        } else {
            lineette(t: t, Rsh: Rsh, luce: luce, vol: volL, fase: faseL, r0min: nucleo / Rsh + 0.04, velocita: 1, spessore: 1, k: k)
        }
        // 3 · il nucleo di vetro, il cuore di luce e la rete che ruota
        tonda(0, nucleo * 1.45 * k, [(colore(0.05 + 0.3 * accN, 0.3), 0), (colore(0.1 + 0.22 * accN, 0.25), 0.55),
                                     (colore(0.04 + 0.1 * accN, 0.2), 0.72), (colore(0, 0), 1)], ritaglio: 0)
        tonda(0, nucleo * 0.75 * k, [(colore(0.32 + 0.2 * accN, 0.75), 0), (colore(0.12 + 0.1 * accN, 0.5), 0.5), (colore(0, 0), 1)], ritaglio: 0)
        rete(t: t, tv: tv, fase: fase, vol: vol, volAccesi: volL, battito: battito, coll: coll, Rs: Rs, kr: nucleo / Rs, luce: min(1, 0.26 + 0.74 * accN + 0.12), k: k)
        // 4 · i due cerchi che si illuminano attorno al nucleo
        let fr: Double = fase == .elaboro ? 2.2 : 1, kN = nucleo / (Rsh * 0.58)
        anello(t: t, Rsh: Rsh, rr: Rsh * min(0.9, 0.74 * kN), inc: 1.05 + 0.12 * sin(t * 0.23), rot: tv * 0.35 * fr + 0.6, luce: luce, largo: 2.6, velo: anelloA, k: k)
        anello(t: t, Rsh: Rsh, rr: Rsh * min(0.82, 0.64 * kN), inc: 1.75 + 0.1 * sin(t * 0.31), rot: -tv * 0.5 * fr, luce: luce * 0.7, largo: 1, velo: anelloA, k: k)
        if ascolta { onde(t: t, Rsh: Rsh, nucleo: nucleo, vol: vol, k: k) }
        // 5 · sopra a tutto la metà davanti dei frammenti
        frammenti(t: t, tv: tv, R: Rsh * 0.96, luce: luce, fase: faseL, davanti: true, forza: 0.8, velo: davantiA, k: k)
        // 6 · pensando, le scie che escono dal centro
        if coll > 0 {
            let da = n
            for s in 0..<48 {
                let fs = Double(s), dir = fs * 2.399, vita = (t * 0.9 + (0.5 + 0.5 * sin(fs * 12.9898))).truncatingRemainder(dividingBy: 1)
                let r1 = 88 * (0.06 + 0.46 * vita), r2 = r1 + 88 * 0.035 * (1 - vita), c = cos(dir) * k, s = sin(dir) * k
                linea(r1 * c, r1 * s, r2 * c, r2 * s)
            }
            tira((da: da, quanti: n - da), largo: k, colore(0.6, 0.5), forma: 1)
        }
    }

    private func guscio(t: Double, Rsh: Double, ax: Double, ay: Double, luce: Double, vol: Double, velo: Double, k: Double) {
        vuota(7)
        let luceDir = -0.7 + 0.5 * sin(t * 0.11), ca = cos(ax), sa = sin(ax), cb = cos(ay), sb = sin(ay), corre = t * (1 + vol)
        func proietta(_ p: P3Luce) -> (x: Double, y: Double, z: Double) {
            let y1 = p.y * ca - p.z * sa, z1 = p.y * sa + p.z * ca, x2 = p.x * cb + z1 * sb, z2 = -p.x * sb + z1 * cb
            let q = Rsh / (1 - z2 / 5)
            return (x: x2 * q, y: y1 * q, z: z2)
        }
        for q in Dati.guscio {
            let A = proietta(q.a), B = proietta(q.b), z = (A.z + B.z) / 2
            let falce = 0.3 + 0.7 * pow(0.5 + 0.5 * cos(atan2(A.y, A.x) - luceDir), 2)
            let bordo = pow(1 - min(1, abs(z)), 2.2) * falce, lampo = 0.5 + 0.5 * sin(corre * q.w + q.ph)
            let v = bordo * (0.75 + 0.25 * lampo) + (z > 0 ? 0.18 : 0.05) * lampo
            vaschetta[v > 0.55 ? 2 : (v > 0.22 ? 1 : 0)].append(SIMD4(Float(A.x * k), Float(A.y * k), Float(B.x * k), Float(B.y * k)))
        }
        let b0 = versa(0), b1 = versa(1), b2 = versa(2), f = Float(velo)
        tira(b2, largo: 2.4 * k, colore(0.12 * luce, 0.3) * f)
        tira(b1, largo: 2 * k, colore(0.07 * luce, 0.25) * f)
        tira(b0, largo: 0.5 * k, colore(min(1, 0.18 * luce), 0.15) * f)
        tira(b1, largo: 0.65 * k, colore(min(1, 0.55 * luce), 0.4) * f)
        tira(b2, largo: 0.8 * k, colore(min(1, 0.95 * luce), 0.65) * f)
        // il bordo: tre giri spezzati che scorrono piano, in quattro livelli di luce
        var fs: [Double] = [0, 0, 0, 0], ns: [Double] = [0, 0, 0, 0]
        for giro in Dati.bordo {
            let rr = Rsh * giro.r * k
            for (s, l) in giro.fr {
                let a = s + t * giro.v, f = 0.2 + 0.8 * pow(0.5 + 0.5 * cos(a + l / 2 - luceDir), 2), lv = min(3, Int(f * 4))
                arco(rr, a, l, in: 3 + lv)
                fs[lv] += f; ns[lv] += 1
            }
        }
        for lv in 0..<4 where ns[lv] > 0 {
            let q = fs[lv] / ns[lv], r = versa(3 + lv)
            tira(r, largo: 2.4 * k, colore(0.14 * luce * q, 0.3) * f)
            tira(r, largo: 0.5 * k, colore(0.75 * luce * q, 0.6) * f)
        }
    }
    /// Un arco di raggio `r` da `a`, lungo `l`, in tratti corti che si sovrappongono appena (le giunte non si vedono).
    private func arco(_ r: Double, _ a: Double, _ l: Double, in v: Int) {
        let passi = max(1, Int((l / 0.05).rounded(.up))), d = l / Double(passi)
        for s in 0..<passi {
            let a0 = a + d * Double(s) - (s > 0 ? 0.002 : 0), a1 = a + d * Double(s + 1)
            vaschetta[v].append(SIMD4(Float(r * cos(a0)), Float(r * sin(a0)), Float(r * cos(a1)), Float(r * sin(a1))))
        }
    }

    private func lineette(t: Double, Rsh: Double, luce: Double, vol: Double, fase: FaseLuce, r0min: Double, velocita: Double, spessore: Double, k: Double) {
        let vel = (fase == .elaboro ? 2.2 : (fase == .attesa ? 1 : 1.3 + 1.4 * vol)) * velocita
        vuota(2)
        for s in Dati.scintille {
            let u = (t * s.v * vel * 0.35 + s.ph).truncatingRemainder(dividingBy: 1), r0 = max(r0min, s.r0)
            let r1 = Rsh * (r0 + (1 - r0) * u), r2 = min(Rsh * 1.01, r1 + Rsh * s.l * (0.6 + 0.8 * u))
            let a = s.a + 0.15 * sin(t * 0.2 + s.ph * 6), cs = cos(a) * k, sn = sin(a) * k
            vaschetta[sin(Double.pi * u) > 0.6 ? 1 : 0].append(SIMD4(Float(cs * r1), Float(sn * r1), Float(cs * r2), Float(sn * r2)))
        }
        tira(versa(0), largo: 0.4 * spessore * k, colore(0.28 * luce, 0.4))
        tira(versa(1), largo: 0.55 * spessore * k, colore(min(1, (0.7 + 0.3 * vol) * luce), 0.7))
    }

    private func frammenti(t: Double, tv: Double, R: Double, luce: Double, fase: FaseLuce, davanti: Bool, forza: Double, velo: Double, k: Double) {
        let fr: Double = fase == .elaboro ? 2.4 : (fase == .attesa ? 1 : 1.5)
        vuota(20)                                                              // 15 di tratti (cinque profondità × tre spessori) e 5 di blocchetti
        var somma: [Double] = [0, 0, 0, 0, 0], conto: [Double] = [0, 0, 0, 0, 0]
        var px: [Double] = [], py: [Double] = []
        px.reserveCapacity(8); py.reserveCapacity(8)
        for (i, A) in Dati.anelli.enumerated() {
            let fi = Double(i), spin = tv * A.v * fr + fi, axA = A.ax + 0.15 * sin(t * 0.2 + fi), ayA = A.ay + tv * 0.05
            let ca = cos(axA), sa = sin(axA), cb = cos(ayA), sb = sin(ayA), r = R * (0.8 + 0.2 * A.r)
            for f in A.fr {
                let a0 = f.a + spin, passi = f.passi
                px.removeAll(keepingCapacity: true); py.removeAll(keepingCapacity: true)
                var zm = 0.0
                for s in 0...passi {
                    let a = a0 + f.l * Double(s) / Double(passi), x = r * cos(a), z = r * sin(a)
                    let y1 = -z * sa, z1 = z * ca, x2 = x * cb + z1 * sb, z2 = -x * sb + z1 * cb, q = k / (1 - (z2 / R) * 0.25)
                    px.append(x2 * q); py.append(y1 * q); zm += z2 / R
                }
                zm /= Double(passi + 1)
                if (zm > 0) != davanti { continue }
                let dav = 0.5 + 0.5 * zm, lv = min(4, max(0, Int(dav * 5))), sp = f.w < 0.8 ? 0 : (f.w < 1.4 ? 1 : 2)
                for s in 0..<passi { vaschetta[lv * 3 + sp].append(SIMD4(Float(px[s]), Float(py[s]), Float(px[s + 1]), Float(py[s + 1]))) }
                somma[lv] += dav; conto[lv] += 1
                if f.blocco {
                    let x = px[0] - 1.2 * k, y = py[0] - 1.2 * k
                    vaschetta[15 + lv].append(SIMD4(Float(x), Float(y), Float(x + (2.4 + 2.4 * dav) * k), Float(y + (1.6 + 1.6 * dav) * k)))
                }
            }
        }
        let f = Float(velo)
        for lv in 0..<5 where conto[lv] > 0 {
            let dav = somma[lv] / conto[lv], col = colore(min(1, (0.1 + 0.55 * dav) * luce * forza), 0.15 + 0.45 * dav) * f
            for s in 0..<3 { tira(versa(lv * 3 + s), largo: [0.6, 1.1, 1.8][s] * (0.5 + 0.55 * dav) * k, col) }
            tira(versa(15 + lv), largo: 0, colore(min(1, (0.3 * dav + 0.08) * luce * forza), 0.3) * f, forma: 3)
        }
    }

    private func rete(t: Double, tv: Double, fase: FaseLuce, vol: Double, volAccesi: Double, battito: Double, coll: Double, Rs: Double, kr: Double, luce: Double, k: Double) {
        let gy = tv * 0.45, inc = 0.38 + 0.18 * sin(t * 0.21), sy = sin(gy), cy = cos(gy), sx = sin(inc), cx = cos(inc)
        let f1 = (t * 1.3 * (1 + vol)).truncatingRemainder(dividingBy: 2.4) - 1.2, f2 = (t * (1 + vol) + 2.1).truncatingRemainder(dividingBy: 2.4) - 1.2
        let fo = 0.25 + 0.9 * vol, tira1 = Rs * kr * k
        nodo.removeAll(keepingCapacity: true)
        for (i, q) in Dati.nodi.enumerated() {
            let fi = Double(i)
            var rr = 1 + 0.045 * sin(t * 1.3 + fi * 1.7)
            if fase == .parlo { rr += 0.13 * battito * sin(q.y * 6 - t * 8) }
            if coll > 0 { rr *= 1 - coll * (0.5 + 0.5 * sin(fi * 7.3)) * 0.6 }
            let x1 = q.x * cy + q.z * sy, z1 = -q.x * sy + q.z * cy, y2 = q.y * cx - z1 * sx, z2 = q.y * sx + z1 * cx, pr = rr * tira1 / (1 - z2 * 0.22)
            let d1 = (q.x * 0.6 + q.y * 0.8 - f1) / 0.18, d2 = (-q.x * 0.7 + q.y * 0.2 + q.z * 0.68 - f2) / 0.18
            nodo.append((x: x1 * pr, y: y2 * pr, z: z2, o: max(exp(-d1 * d1), exp(-d2 * d2)) * fo))
        }
        vuota(4)
        for (a, b) in Dati.legami {
            let p = nodo[a], q = nodo[b], z = (p.z + q.z) / 2, l = SIMD4(Float(p.x), Float(p.y), Float(q.x), Float(q.y))
            vaschetta[z > 0.35 ? 2 : (z > -0.3 ? 1 : 0)].append(l)
            if (p.o + q.o) / 2 > 0.12 { vaschetta[3].append(l) }
        }
        tira(versa(0), largo: 0.45 * kr * k, colore(0.14 * luce, 0.1))
        tira(versa(1), largo: 0.6 * kr * k, colore(0.28 * luce, 0.25))
        tira(versa(2), largo: 0.8 * kr * k, colore(0.5 * luce, 0.45))
        tira(versa(3), largo: 0.9 * kr * k, colore((0.4 + 0.4 * volAccesi) * luce, 0.7))
        let da = n
        for p in nodo { metti(SIMD4(Float(p.x), Float(p.y), Float((0.45 + 0.75 * (p.z + 1) / 2) * (1 + 0.8 * p.o) * kr * k), 0)) }
        tira((da: da, quanti: n - da), largo: 0, colore(0.7 * luce, 0.6), forma: 2)
    }

    private func anello(t: Double, Rsh: Double, rr: Double, inc: Double, rot: Double, luce: Double, largo: Double, velo: Double, k: Double) {
        let passi = 72, hl = t * 0.9, ca = cos(inc), sa = sin(inc), cb = cos(rot), sb = sin(rot)
        func punto(_ a: Double) -> (x: Double, y: Double, z: Double) {
            let px = rr * cos(a), pz = rr * sin(a), y1 = -pz * sa, z1 = pz * ca, x2 = px * cb + z1 * sb, z2 = -px * sb + z1 * cb, q = k / (1 - z2 / (Rsh * 5))
            return (x: x2 * q, y: y1 * q, z: z2 / rr)
        }
        vuota(3)
        var prima = punto(0)
        for s in 1...passi {
            let a = Double(s) / Double(passi) * 2 * .pi, p = punto(a), chiaro = pow(0.5 + 0.5 * cos(a - hl), 6), z = (p.z + prima.z) / 2
            vaschetta[z < -0.2 ? 0 : (chiaro > 0.4 ? 2 : 1)].append(SIMD4(Float(prima.x), Float(prima.y), Float(p.x), Float(p.y)))
            prima = p
        }
        let f = Float(velo)
        let stili: [(ga: Double, ca: Double, s: Double)] = [(ga: 0.05, ca: 0.14, s: 0.25), (ga: 0.1, ca: 0.3, s: 0.5), (ga: 0.18, ca: 0.6, s: 0.8)]
        for (b, st) in stili.enumerated() {
            let r = versa(b)
            tira(r, largo: largo * 5 * k, colore(st.ga * 0.7 * luce, 0.3) * f, forma: 1)
            tira(r, largo: largo * 2.6 * k, colore(st.ga * luce, 0.3) * f, forma: 1)
            tira(r, largo: largo * k, colore(st.ca * luce, st.s) * f, forma: 1)
            tira(r, largo: 0.4 * k, colore(min(1, st.ca * 1.3 * luce), 0.6) * f, forma: 1)
        }
    }

    /// Ascoltando: due anelli leggeri che escono dal nucleo, forti quanto la voce con cui sono nati, accesi in diretta dalla voce.
    private func onde(t: Double, Rsh: Double, nucleo: Double, vol: Double, k: Double) {
        let per = 2.4
        for i in 0..<2 {
            let ti = t + Double(i) * per / 2, u = ti.truncatingRemainder(dividingBy: per) / per, giro = Int(floor(ti / per))
            if ondeGiro[i] != giro { ondeGiro[i] = giro; ondeForza[i] = vol }
            let r = nucleo * 1.02 + (Rsh * 0.95 - nucleo * 1.02) * (1 - pow(1 - u, 2)), a = min(1, pow(1 - u, 2) * (0.2 + 0.35 * ondeForza[i] + 0.75 * vol))
            guard a > 0.004 else { continue }
            let c = cerchio(r * k)
            tira(c, largo: 3.4 * k, colore(0.16 * a, 0.35))
            tira(c, largo: 0.9 * (1 + 0.5 * vol) * k, colore(0.8 * a, 0.7))
        }
    }

    // MARK: 3 · La ghiera (AnelliHUD), sotto al reattore: dall'ultimo pezzo al primo

    private func ghiera(_ m: MomentoReattore) {
        let R = Self.ghiera / 2
        tira(cerchio(R * 0.78), largo: 0.8, coloreGhiera(0.3), sotto: true)
        // il raggio di scansione: una scia che sfuma dietro, in 18 passi
        var da = n
        for i in 0..<18 {
            let a1 = m.raggio - Double(i) * 0.035
            metti(SIMD4(Float(a1 - 0.035), Float(a1), Float(R * 0.9 - R * 0.085), Float(R * 0.9 + R * 0.085)))
        }
        tira((da: da, quanti: n - da), largo: 0, coloreGhiera(0.16), forma: 4, passi: 18, sotto: true)
        tira(cerchio(R * 0.855), largo: 3.2, coloreGhiera(0.1), sotto: true)
        // il controanello tratteggiato: 1,6 punti sì e 4,2 no
        da = n
        let quante = 156, passo = 2 * Double.pi / Double(quante), lungo = 1.6 / (R * 0.9)
        for i in 0..<quante {
            let a = Double(i) * passo - m.trattini, r = R * 0.9
            linea(r * cos(a), r * sin(a), r * cos(a + lungo), r * sin(a + lungo))
        }
        tira((da: da, quanti: n - da), largo: 1, coloreGhiera(0.45), sotto: true)
        // le 120 tacche: corte, medie, lunghe
        for (q, dentro) in [(q: 0, dentro: 0.962), (q: 1, dentro: 0.945), (q: 2, dentro: 0.925)] {
            da = n
            for i in 0..<120 where (i % 10 == 0 ? 2 : (i % 5 == 0 ? 1 : 0)) == q {
                let a = Double(i) / 120 * 2 * .pi + m.tacche, c = cos(a) * R, s = sin(a) * R
                linea(c * 0.985, s * 0.985, c * dentro, s * dentro)
            }
            tira((da: da, quanti: n - da), largo: q == 2 ? 1.4 : 0.8, coloreGhiera([0.2, 0.42, 0.75][q]), sotto: true)
        }
        tira(cerchio(R * 0.99), largo: 0.8, coloreGhiera(0.32), sotto: true)
    }

    // MARK: I dati che non cambiano (gli stessi di Sintesi e di ReattoreHUD)

    private struct P3Luce { var x: Double, y: Double, z: Double }
    private enum Dati {
        struct Angolo { let c, s, s3, c3, s5, c5, s8, c8: Double }
        static let angoli: [Angolo] = (0...110).map { k in
            let th = Double(k) / 110 * 2 * .pi
            return Angolo(c: cos(th), s: sin(th), s3: sin(3 * th), c3: cos(3 * th), s5: sin(5 * th), c5: cos(5 * th), s8: sin(8 * th), c8: cos(8 * th))
        }
        static func h(_ n: Double) -> Double { let s = sin(n * 127.1 + 311.7) * 43758.5453; return s - floor(s) }

        static let nodi: [P3Luce] = {
            let n = 150, quanti = Double(n), au: Double = Double.pi * (3 - 5.0.squareRoot())
            return (0..<n).map { (i: Int) -> P3Luce in
                let fi = Double(i), y: Double = 1 - (fi + 0.5) / quanti * 2, r: Double = (1 - y * y).squareRoot(), th: Double = au * fi
                return P3Luce(x: r * cos(th), y: y, z: r * sin(th))
            }
        }()
        static let legami: [(Int, Int)] = {
            var o: [(Int, Int)] = []
            for i in 0..<nodi.count { for j in (i + 1)..<nodi.count {
                let dx = nodi[i].x - nodi[j].x, dy = nodi[i].y - nodi[j].y, dz = nodi[i].z - nodi[j].z
                if dx * dx + dy * dy + dz * dz < 0.16 { o.append((i, j)) }
            } }
            return o
        }()
        struct Trattino { let a: P3Luce, b: P3Luce, w: Double, ph: Double }
        static let guscio: [Trattino] = (0..<600).map { i in
            let fi = Double(i), g = Double(i % 26), sparso = i % 4 == 3
            let gy = 2 * h(g * 9.7 + 0.1) - 1, glon = h(g * 5.3) * 2 * .pi
            let y = sparso ? 2 * h(fi * 1.31 + 0.7) - 1 : max(-0.98, min(0.98, gy + (h(fi * 1.31) - 0.5) * 0.5))
            let lon = sparso ? h(fi * 2.17) * 2 * .pi : glon + (h(fi * 2.17) - 0.5) * 0.55 / max(0.3, (1 - gy * gy).squareRoot())
            let d = h(fi * 3.53) < 0.62 ? 0 : Double.pi / 2
            let l = 0.025 + 0.07 * pow(h(fi * 4.91), 2), r = 0.97 + 0.05 * h(fi * 6.1)
            let p0 = P3Luce(x: (1 - y * y).squareRoot() * cos(lon), y: y, z: (1 - y * y).squareRoot() * sin(lon))
            let asse = abs(p0.y) < 0.9 ? P3Luce(x: 0, y: 1, z: 0) : P3Luce(x: 1, y: 0, z: 0)
            var e1 = P3Luce(x: p0.y * asse.z - p0.z * asse.y, y: p0.z * asse.x - p0.x * asse.z, z: p0.x * asse.y - p0.y * asse.x)
            let le = (e1.x * e1.x + e1.y * e1.y + e1.z * e1.z).squareRoot()
            if le > 0 { e1 = P3Luce(x: e1.x / le, y: e1.y / le, z: e1.z / le) }
            let e2 = P3Luce(x: p0.y * e1.z - p0.z * e1.y, y: p0.z * e1.x - p0.x * e1.z, z: p0.x * e1.y - p0.y * e1.x)
            let cd = cos(d), sd = sin(d)
            let tg = P3Luce(x: e1.x * cd + e2.x * sd, y: e1.y * cd + e2.y * sd, z: e1.z * cd + e2.z * sd)
            return Trattino(a: P3Luce(x: r * (p0.x - tg.x * l), y: r * (p0.y - tg.y * l), z: r * (p0.z - tg.z * l)),
                            b: P3Luce(x: r * (p0.x + tg.x * l), y: r * (p0.y + tg.y * l), z: r * (p0.z + tg.z * l)),
                            w: 0.4 + 0.9 * h(fi * 7.3), ph: h(fi * 8.9) * 2 * .pi)
        }
        struct Giro { let r: Double, fr: [(Double, Double)], v: Double }
        static let bordo: [Giro] = (0..<3).map { i in
            let fi = Double(i)
            let fr: [(Double, Double)] = (0..<14).map { k in
                let fk = Double(k)
                return ((fk + 0.5 * h(fi * 30 + fk)) / 14 * 2 * .pi, 0.12 + 0.3 * h(fi * 30 + fk * 1.7))
            }
            return Giro(r: [1, 0.985, 1.015][i], fr: fr, v: (0.03 + 0.03 * h(fi * 2.3)) * (i % 2 == 1 ? 1 : -1))
        }
        struct Scintilla { let a: Double, v: Double, ph: Double, l: Double, r0: Double }
        static let scintille: [Scintilla] = (0..<150).map { i in
            let fi = Double(i)
            return Scintilla(a: h(fi * 1.9) * 2 * .pi, v: 0.18 + 0.3 * h(fi * 2.7), ph: h(fi * 3.1), l: 0.03 + 0.09 * h(fi * 4.3), r0: 0.08 + 0.2 * h(fi * 5.9))
        }
        struct Frammento { let a: Double, l: Double, w: Double, blocco: Bool, passi: Int }
        struct Anello { let ax: Double, ay: Double, v: Double, r: Double, fr: [Frammento] }
        static let anelli: [Anello] = (0..<11).map { i in
            let fi = Double(i)
            let fr: [Frammento] = (0..<30).map { k in
                let fk = Double(k), base = fi * 100, l = 0.06 + 0.14 * h(base + fk * 2.71)
                return Frammento(a: (fk + 0.6 * h(base + fk * 1.37)) / 30 * 2 * .pi, l: l,
                                 w: 0.5 + 1.8 * pow(h(base + fk * 4.4), 3), blocco: h(base + fk * 9.1) > 0.86, passi: max(2, Int((l / 0.05).rounded(.up))))
            }
            return Anello(ax: 0.25 + h(fi * 3.3) * 1.3, ay: h(fi * 5.1) * 2 * .pi, v: (h(fi * 7.7) - 0.5) * 0.5,
                          r: i < 3 ? 0.45 + 0.15 * h(fi * 2.9) : 0.86 + 0.14 * h(fi * 2.9), fr: fr)
        }
    }
}
