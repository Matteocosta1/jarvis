import Foundation

// MARK: - CIELO · la scena (29 dic 2026)
// Tutto quello che si decide a ogni fotogramma: dove guarda il telefono (o la mano), cosa c'è al centro, cosa si aggancia, i nomi che non si
// coprono mai, il mirino, il filo, la freccia. Niente schermo né iOS qui dentro: entrano il tempo, l'assetto e il dito, escono le forme da
// disegnare (CieloVista le dà alla scheda grafica). Così i gesti si provano senza telefono, sul codice vero (.github/prove/ProvaCielo.swift).
// Stesse regole del mockup; i tempi sono in secondi veri: a 120 Hz, a 60 o con un fotogramma perso il movimento è lo stesso.

typealias P2 = SIMD2<Double>

nonisolated extension SIMD2 where Scalar == Double {
    var lungo: Double { (x * x + y * y).squareRoot() }
}

/// Una rotazione: dove stanno destra, su e avanti della fotocamera rispetto a nord, ovest, alto.
nonisolated struct GiroCamera: Sendable, Equatable {
    var w = 1.0, x = 0.0, y = 0.0, z = 0.0

    /// Dai tre assi (destra, su, dietro) scritti in nord, ovest, alto.
    init(destra a: V3, su b: V3, dietro c: V3) {
        let t = a.x + b.y + c.z
        if t > 0 {
            let s = (t + 1).squareRoot() * 2
            w = s / 4; x = (b.z - c.y) / s; y = (c.x - a.z) / s; z = (a.y - b.x) / s
        } else if a.x > b.y, a.x > c.z {
            let s = (1 + a.x - b.y - c.z).squareRoot() * 2
            w = (b.z - c.y) / s; x = s / 4; y = (b.x + a.y) / s; z = (c.x + a.z) / s
        } else if b.y > c.z {
            let s = (1 + b.y - a.x - c.z).squareRoot() * 2
            w = (c.x - a.z) / s; x = (b.x + a.y) / s; y = s / 4; z = (c.y + b.z) / s
        } else {
            let s = (1 + c.z - a.x - b.y).squareRoot() * 2
            w = (a.y - b.x) / s; x = (c.x + a.z) / s; y = (c.y + b.z) / s; z = s / 4
        }
        norma()
    }
    init(w: Double, x: Double, y: Double, z: Double) { self.w = w; self.x = x; self.y = y; self.z = z }
    /// Una rotazione attorno a un asse: la direzione è l'asse, la lunghezza i radianti.
    init(vettore v: V3) {
        let a = v.lungo
        if a < 1e-9 { return }
        let s = sin(a / 2) / a
        w = cos(a / 2); x = v.x * s; y = v.y * s; z = v.z * s
    }
    /// Verso dove guarda (azimut e altezza, gradi), con l'orizzonte dritto o ruotato di `rollio` radianti.
    init(az: Double, alt: Double, rollio: Double = 0) {
        let a = az * MotoreCielo.G, h = alt * MotoreCielo.G, c = cos(rollio), s = sin(rollio)
        let F = V3(cos(h) * cos(a), -cos(h) * sin(a), sin(h)), R = V3(-sin(a), -cos(a), 0)
        let U = V3(R.y * F.z - R.z * F.y, R.z * F.x - R.x * F.z, R.x * F.y - R.y * F.x)
        self.init(destra: R * c + U * s, su: U * c - R * s, dietro: V3(0, 0, 0) - F)
    }

    mutating func norma() {
        let l = (w * w + x * x + y * y + z * z).squareRoot()
        guard l > 1e-12, l.isFinite else { w = 1; x = 0; y = 0; z = 0; return }
        w /= l; x /= l; y /= l; z /= l
    }
    static func * (a: GiroCamera, b: GiroCamera) -> GiroCamera {
        GiroCamera(w: a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z, x: a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y,
                   y: a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x, z: a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w)
    }
    func gira(_ v: V3) -> V3 {
        let q = V3(x, y, z), t = V3(q.y * v.z - q.z * v.y, q.z * v.x - q.x * v.z, q.x * v.y - q.y * v.x) * 2
        return v + t * w + V3(q.y * t.z - q.z * t.y, q.z * t.x - q.x * t.z, q.x * t.y - q.y * t.x)
    }
    var destra: V3 { gira(V3(1, 0, 0)) }
    var su: V3 { gira(V3(0, 1, 0)) }
    var avanti: V3 { gira(V3(0, 0, -1)) }
    /// I gradi fra due direzioni.
    func lontano(_ b: GiroCamera) -> Double { 2 * acos(min(1, abs(w * b.w + x * b.x + y * b.y + z * b.z))) / MotoreCielo.G }
    /// La strada più corta da qui a `b`, a che punto `u` (0…1).
    func verso(_ b: GiroCamera, _ u: Double) -> GiroCamera {
        var d = w * b.w + x * b.x + y * b.y + z * b.z, q = b
        if d < 0 { d = -d; q = GiroCamera(w: -b.w, x: -b.x, y: -b.y, z: -b.z) }
        var k0 = 1 - u, k1 = u
        if d < 0.9995 { let a = acos(d), s = sin(a); k0 = sin((1 - u) * a) / s; k1 = sin(u * a) / s }
        var r = GiroCamera(w: w * k0 + q.w * k1, x: x * k0 + q.x * k1, y: y * k0 + q.y * k1, z: z * k0 + q.z * k1)
        r.norma()
        return r
    }
}

// MARK: - Le forme

nonisolated enum CheForma {
    static let rettangolo: Float = 0, lettera: Float = 1, disco: Float = 2, anello: Float = 3, bagliore: Float = 4, tratto: Float = 5, luna: Float = 6, orbita: Float = 7
}

/// Una forma per la scheda grafica: quattro gruppi di quattro numeri, gli stessi che legge lo shader.
nonisolated struct FormaCielo: Sendable, Equatable {
    /// Il centro (punti), mezza larghezza, mezza altezza.
    var p: SIMD4<Float>
    /// Coseno e seno del giro, che forma è, lo spessore.
    var q: SIMD4<Float>
    var c: SIMD4<Float>
    /// Il posto nell'atlante, il tratteggio, la fase della Luna.
    var u: SIMD4<Float>
}

/// Le lettere già disegnate: quanto sono larghe e dove stanno nell'immagine.
nonisolated struct LettereCielo: Sendable {
    nonisolated enum Stile: Int, CaseIterable, Sendable { case piccola, nome, etichetta, grande }
    /// Quanto avanza una lettera (punti).
    var passo: [Double] = [4.2, 4.8, 5.4, 6.6]
    /// Mezza cella (punti).
    var mezza: [P2] = [P2(3.4, 6), P2(3.6, 7), P2(4, 8), P2(4.6, 9)]
    var posti: [[UInt32: SIMD4<Float>]] = [[:], [:], [:], [:]]

    func larga(_ s: String, _ k: Stile) -> Double { Double(s.unicodeScalars.count) * passo[k.rawValue] }
}

nonisolated struct PennelloCielo {
    private(set) var forme: [FormaCielo] = []
    var lettere = LettereCielo()

    mutating func vuota() { forme.removeAll(keepingCapacity: true) }

    private static func f(_ v: Double) -> Float { Float(v) }

    mutating func rettangolo(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: SIMD4<Float>) {
        forme.append(FormaCielo(p: SIMD4(Float(x + w / 2), Float(y + h / 2), Float(w / 2), Float(h / 2)), q: SIMD4(1, 0, CheForma.rettangolo, 0), c: c, u: .zero))
    }
    mutating func disco(_ p: P2, _ r: Double, _ c: SIMD4<Float>) {
        forme.append(FormaCielo(p: SIMD4(Float(p.x), Float(p.y), Float(r), Float(r)), q: SIMD4(1, 0, CheForma.disco, 0), c: c, u: .zero))
    }
    mutating func anello(_ p: P2, _ r: Double, _ w: Double, _ c: SIMD4<Float>) {
        forme.append(FormaCielo(p: SIMD4(Float(p.x), Float(p.y), Float(r + w / 2), Float(r + w / 2)), q: SIMD4(1, 0, CheForma.anello, Float(w)), c: c, u: .zero))
    }
    mutating func bagliore(_ p: P2, _ r: Double, _ c: SIMD4<Float>) {
        forme.append(FormaCielo(p: SIMD4(Float(p.x), Float(p.y), Float(r), Float(r)), q: SIMD4(1, 0, CheForma.bagliore, 0), c: c, u: .zero))
    }
    /// Una riga da `a` a `b`. `tratteggio`: pieno, vuoto, da dove comincia. `tonda`: le punte.
    mutating func riga(_ a: P2, _ b: P2, _ w: Double, _ c: SIMD4<Float>, tratteggio: V3? = nil, tonda: Bool = false) {
        let d = b - a, l = d.lungo
        guard l > 0.01, l.isFinite else { return }
        let u = d / l, m = (a + b) / 2, t = tratteggio ?? V3(0, 0, 0)
        forme.append(FormaCielo(p: SIMD4(Float(m.x), Float(m.y), Float(l / 2 + (tonda ? w / 2 : 0)), Float(w / 2)),
                                q: SIMD4(Float(u.x), Float(u.y), CheForma.tratto, Float(w)), c: c, u: SIMD4(Float(t.x), Float(t.y), Float(t.z), tonda ? 1 : 0)))
    }
    /// La Luna: il disco scuro e la parte illuminata, col lembo verso il Sole (`angolo`, radianti sullo schermo).
    mutating func luna(_ p: P2, _ r: Double, fase: Double, angolo: Double, _ c: SIMD4<Float>, scuro: Double) {
        forme.append(FormaCielo(p: SIMD4(Float(p.x), Float(p.y), Float(r), Float(r)), q: SIMD4(Float(cos(angolo)), Float(sin(angolo)), CheForma.luna, 0), c: c,
                                u: SIMD4(Float(fase), Float(scuro), 0, 0)))
    }
    /// Mezza ellisse: raggio `r`, schiacciata di `e`, girata di `angolo`; `davanti`: la metà in basso.
    mutating func orbita(_ p: P2, _ r: Double, schiacciata e: Double, angolo: Double, _ w: Double, davanti: Bool, _ c: SIMD4<Float>) {
        forme.append(FormaCielo(p: SIMD4(Float(p.x), Float(p.y), Float(r + w), Float(r * e + w)), q: SIMD4(Float(cos(angolo)), Float(sin(angolo)), CheForma.orbita, Float(w)), c: c,
                                u: SIMD4(Float(r), Float(e), davanti ? 1 : -1, 0)))
    }
    /// Una scritta, centrata in altezza su `y`. `dove`: 0 da sinistra, 0.5 al centro, 1 da destra.
    mutating func scritta(_ s: String, _ x: Double, _ y: Double, _ k: LettereCielo.Stile, _ c: SIMD4<Float>, dove: Double = 0) {
        let passo = lettere.passo[k.rawValue], m = lettere.mezza[k.rawValue], posti = lettere.posti[k.rawValue]
        var X = x - Double(s.unicodeScalars.count) * passo * dove + passo / 2
        for l in s.unicodeScalars {
            if l != " " {
                forme.append(FormaCielo(p: SIMD4(Float(X), Float(y), Float(m.x), Float(m.y)), q: SIMD4(1, 0, CheForma.lettera, 0), c: c, u: posti[l.value] ?? .zero))
            }
            X += passo
        }
    }
}

// MARK: - Il paese all'orizzonte, col cielo a mano

nonisolated enum PaeseCielo {
    static var tetti: [Float] { tutto.tetti }
    static var finestre: [(az: Double, alt: Double, luce: Double)] { tutto.finestre }
    /// I tetti attorno (gradi sopra l'orizzonte, ogni mezzo grado) e le finestre accese: sempre gli stessi, solo col cielo a mano.
    private static let tutto: (tetti: [Float], finestre: [(az: Double, alt: Double, luce: Double)]) = {
        var t = [Float](repeating: 0, count: 721), luci: [(az: Double, alt: Double, luce: Double)] = [], s = 7.0
        func r() -> Double { s = (s * 16807).truncatingRemainder(dividingBy: 2147483647); return s / 2147483647 }
        func tondo(_ x: Double) -> Int { Int((x + 0.5).rounded(.down)) }
        var a = 0.0
        while a < 360 {
            let l = 2.5 + r() * 8, r1 = r(), r2 = r(), h = 0.6 + r1 * r2 * 6.5, punta = r() < 0.22
            var g = a
            while g < min(360, a + l) {
                let u: Double = (g - a) / l, colmo: Double = 1.6 * (1 - abs(u * 2 - 1)), alto: Double = punta ? h + colmo : h
                t[tondo(g * 2)] = Float(alto)
                g += 0.5
            }
            if r() < 0.3 { let i = tondo((a + l * r()) * 2) % 721; t[i] += Float(1.4 + r() * 1.6) }
            let n = Int((r() * 4).rounded(.down))
            for _ in 0..<n where h > 1.4 { let x = a + l * (0.12 + 0.76 * r()), y = -0.6 + (h - 0.2) * r(); luci.append((az: x, alt: y, luce: 0.35 + 0.65 * r())) }
            a += l + (r() < 0.25 ? r() * 5 : 0)
        }
        t[720] = t[0]
        return (tetti: t, finestre: luci)
    }()
}

// MARK: - La scena

final class ScenaCielo {
    /// Quello che la scena chiede a chi la ospita.
    struct Ascolti {
        /// Un aggancio nuovo: lo scatto leggero.
        var scatto: () -> Void = {}
        /// L'agganciato è cambiato (o non c'è più).
        var scelto: () -> Void = {}
        /// Il cielo è a mano (compare SEGUI) o segue il telefono.
        var mano: (Bool) -> Void = { _ in }
        /// Cercato e trovato: «Ecco Giove, Sir».
        var arrivato: (Astro) -> Void = { _ in }
        /// Le stelle sono fiorite: si può agganciare.
        var pronta: () -> Void = {}
        /// L'astro toccato per allineare la bussola.
        var allineato: (Astro) -> Void = { _ in }
        /// Toccato qualcos'altro: l'astro è più in alto (o più in basso) di lì.
        var altrove: (Astro, _ piuSu: Bool) -> Void = { _, _ in }
    }

    nonisolated struct Camera { var F = V3(1, 0, 0), R = V3(0, -1, 0), U = V3(0, 0, 1), f = 600.0, fov = 71.0 }

    let d: DatiCielo
    var ascolti = Ascolti()

    // lo schermo (punti) e lo spazio per i nomi: sotto la testata, sopra i tasti
    private(set) var W = 393.0, H = 852.0
    var alto = 130.0, basso = 600.0
    /// La scheda a sinistra: dove comincia e quanto è grande.
    static let scheda = (x: 16.0, y: 150.0, w: 150.0, h: 186.0)
    /// Meno movimento (impostazione di iOS): niente scintillio, niente righe che scorrono.
    var calmo = false

    private(set) var cam = Camera()
    /// Il campo visivo in altezza verso cui si va (lo zoom).
    var campo = 71.0
    private(set) var cielo = AdessoCielo()
    /// Le orbite di quelli in volo adesso: fra un conto e l'altro li muove la scena.
    private var orbite: [Int: Orbita] = [:]
    private var qui = (lat: 45.4642, lon: 9.19, metri: 120.0)

    private(set) var acceso = false
    private(set) var pronta = false
    private(set) var sel: Astro?
    private(set) var guida: Astro?
    /// L'agganciato l'ha scelto lui: resta anche se non è al centro, finché non se ne allontana.
    private(set) var fisso = false
    /// Quanto gli è arrivato vicino il centro da quando l'ha scelto (gradi).
    private var scarto = 180.0
    /// POSIZIONE o MITO aperti: l'agganciato non cambia.
    private(set) var fermo = false
    /// Con un elenco aperto si aggancia solo quella specie.
    private(set) var solo: SpecieAstro?
    /// La scheda si vede (c'è un agganciato e niente da cercare).
    private(set) var agganciata = false
    private(set) var daAllineare: Astro?

    // l'orologio (secondi)
    private(set) var ora = 0.0
    private var tSel = 0.0, tLuce = 0.0, cand: Astro?, candDa = 0.0
    private var che: SpecieCercata = .tutto

    // il telefono: l'assetto dei sensori lisciato, più la correzione dell'allineamento
    private var tel: GiroCamera?
    /// Quanto è storta la bussola (gradi): la misura «allinea il cielo».
    private(set) var correzione = 0.0
    /// Quelle già mostrate a forza di «un'altra».
    private var viste: [Astro] = []
    // la mano
    private(set) var aMano = false
    private(set) var az = 180.0, alt = 45.0
    private var va = 0.0, vl = 0.0, rollio = 0.0, dito = false
    private var volo: (a: Astro, da: Double, az: Double, alt: Double, dura: Double)?
    private var torna: (da: Double, giro: GiroCamera)?

    // il disegno
    private(set) var pennello = PennelloCielo()
    /// Quante delle forme stanno sotto i tetti (Sole, Luna, pianeti, satelliti) e quante sotto le righe delle figure (anche le finestre).
    private(set) var dietro = 0, sotto = 0
    private(set) var velo = 0.0
    private var presi: [SIMD4<Double>] = []
    nonisolated private struct Posto { var i = -1, a = 0.0, x = 0.0, y = 0.0, tx = 0.0, ty = 0.0, visto = 0 }
    private var nomi: [Int: Posto] = [:]
    private var giri = 0
    private var ultimaStella = -1, latoFilo = 0
    /// La figura agganciata sullo schermo, in questo fotogramma.
    private var figuraScelta: [Segmento] = []
    /// I nomi posati in questo fotogramma (per le prove: mai uno sull'altro).
    private(set) var nomiPosati: [SIMD4<Double>] = []
    /// I nomi sullo schermo e di chi sono: si toccano anche loro.
    private(set) var etichette: [(rett: SIMD4<Double>, astro: Astro)] = []
    private let famose: [Int], agganciabili: [Int]
    /// Ogni figura: quali segmenti hanno almeno una stella sopra l'orizzonte (si rifà coi conti, due volte al secondo).
    private var figureSu: [Bool]

    static let ciano = SIMD4<Float>(72 / 255, 226 / 255, 232 / 255, 1)
    static let scuro = SIMD4<Float>(3 / 255, 12 / 255, 16 / 255, 1)
    private static func col(_ c: SIMD4<Float>, _ a: Double) -> SIMD4<Float> { SIMD4(c.x, c.y, c.z, c.w * Float(max(0, min(1, a)))) }
    private static func bianco(_ a: Double) -> SIMD4<Float> { SIMD4(1, 1, 1, Float(max(0, min(1, a)))) }
    private static func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> SIMD4<Float> { SIMD4(Float(r / 255), Float(g / 255), Float(b / 255), Float(max(0, min(1, a)))) }

    /// Cosa si cerca al centro: tutto, solo una specie, o un astro qualsiasi (stelle, pianeti e satelliti).
    nonisolated enum SpecieCercata: Equatable, Sendable { case tutto, solo(SpecieAstro), astro }

    init(dati: DatiCielo) {
        d = dati
        famose = dati.nominate.filter { dati.note[dati.nome[$0] ?? ""] != nil }
        agganciabili = dati.nominate.filter { dati.mag[$0] <= (dati.note[dati.nome[$0] ?? ""] != nil ? 3 : 2) }
        figureSu = Array(repeating: false, count: dati.figure.count)
    }

    // MARK: Quello che arriva da fuori

    func schermo(_ w: Double, _ h: Double) { if w > 0, h > 0 { W = w; H = h } }

    /// Il cielo di adesso (due volte al secondo, dal motore).
    func imposta(_ a: AdessoCielo, orbite o: [Int: Orbita], lat: Double, lon: Double, metri: Double) {
        cielo = a
        orbite = o
        qui = (lat: lat, lon: lon, metri: metri)
        for (k, f) in d.figure.enumerated() { figureSu[k] = f.stelle.contains { a.r2.scalare(d.dir[$0]) > -0.03 } }
    }
    func lettere(_ l: LettereCielo) { pennello.lettere = l }

    /// L'assetto del telefono: gli assi in nord, ovest, alto, quanto gira (radianti al secondo, nel telefono) e quanto è vecchio il dato.
    /// Portato avanti fino al fotogramma (i sensori danno 100 letture al secondo, lo schermo 120 fotogrammi: senza, uno su sei ripeterebbe il
    /// precedente) e lisciato: fermo la mano non trema, girando non resta indietro.
    func telefono(_ g: GiroCamera, gira w: V3, vecchio: Double, dt: Double) {
        let k = min(max(vecchio, 0), 0.035), v = min(w.lungo, 20)
        var q = v > 1e-4 ? g * GiroCamera(vettore: w * k) : g
        if correzione != 0 { q = GiroCamera(vettore: V3(0, 0, -correzione * MotoreCielo.G)) * q }
        q.norma()
        guard let t = tel, t.lontano(q) < 25 else { tel = q; return }
        let taglio = 1.4 + v / MotoreCielo.G * 0.45, tau = 1 / (2 * Double.pi * taglio)
        tel = t.verso(q, 1 - exp(-dt / tau))
    }
    /// Niente sensori (Mac, iPhone virtuale): il cielo è a mano da subito.
    func senzaTelefono() { tel = nil }
    var haTelefono: Bool { tel != nil }

    // MARK: Accendere e spegnere

    /// Si apre subito: le stelle fioriscono dal centro in mezzo secondo, poi si aggancia quello che c'è in mezzo.
    func accendi(_ che: SpecieCercata = .tutto, ora t: Double) {
        if !acceso {
            if tel == nil { let b = belvedere(); az = b.az; alt = b.alt; rollio = 0; if !aMano { aMano = true } } else if aMano { aMano = false }
            ascolti.mano(aMano && tel != nil)
        }
        self.che = che
        acceso = true; pronta = false; solo = nil; sel = nil; guida = nil; daAllineare = nil; cand = nil; volo = nil; torna = nil
        fisso = false; fermo = false; agganciata = false; va = 0; vl = 0; dito = false; viste = []
        ora = t; tLuce = t
        cam.fov = campo                                                          // si apre già con lo zoom giusto
        velo = aMano ? 1 : 0
        nomi.removeAll(keepingCapacity: true)
    }
    func spegni() {
        acceso = false; pronta = false; sel = nil; guida = nil; daAllineare = nil; volo = nil; torna = nil; fermo = false; solo = nil; agganciata = false
        aMano = false; dito = false; tel = nil
        ascolti.mano(false)
    }
    /// Da quanti secondi c'è questo aggancio, e di chi è un satellite (per l'ologramma della scheda).
    var daQuando: Double { ora - tSel }
    func chi(_ a: Astro) -> ChiSatellite? { if case .satellite(let n) = a { return orbite[n]?.chi }; return nil }
    /// Da che parte sta il Sole visto da un pianeta, sullo schermo (radianti): il lembo illuminato.
    func versoSole(_ a: Astro) -> Double { if case .pianeta = a, let v = vettore(a) { return versoSole(v) }; return 0 }

    /// La direzione da cui si comincia senza sensori: dove c'è di più da vedere.
    func belvedere() -> (az: Double, alt: Double) {
        let peso: [(String, Double)] = [("Ori", 5), ("Sco", 4), ("UMa", 3), ("Leo", 3), ("Tau", 3), ("Cyg", 3), ("Sgr", 3), ("Cas", 2.6), ("Gem", 2.6), ("Lyr", 2.2),
                                        ("Vir", 2), ("Boo", 2.2), ("Peg", 2), ("And", 1.6), ("Per", 1.8), ("Aur", 2), ("CMa", 2)]
        let pp: [Pianeta: Double] = [.luna: 3, .venere: 3, .giove: 3, .marte: 2, .saturno: 2]
        var b: (az: Double, alt: Double)?, m = -1.0
        for (s, q) in peso {
            guard let k = d.figuraDi[s] else { continue }
            let v = cielo.gira(d.figure[k].mezzo), a = MotoreCielo.azAlt(v)
            if a.alt < 18 { continue }
            var x = q - (a.alt > 72 ? 1.5 : 0) - (a.alt < 28 ? 1 : 0)
            for p in cielo.corpi { if let w = pp[p.id], p.alt > 8, MotoreCielo.angolo(v, p.v) < 15 { x += w } }
            if x > m { m = x; b = a }
        }
        return b ?? (az: 180, alt: 45)
    }

    // MARK: Geometria

    /// Dove sta un astro adesso (nord, ovest, alto).
    func vettore(_ a: Astro) -> V3? {
        switch a {
        case .pianeta(let p): return cielo.corpo(p)?.v
        case .stella(let i): return cielo.gira(d.dir[i])
        case .costellazione(let k): return cielo.gira(d.figure[k].mezzo)
        case .satellite(let n): return cielo.passanti.first { $0.id == n }?.v
        }
    }
    /// Dove cade sullo schermo; nil se è alle spalle.
    func punto(_ v: V3) -> P2? {
        let z = v.scalare(cam.F)
        guard z >= 0.03 else { return nil }
        return P2(W / 2 + cam.f * v.scalare(cam.R) / z, H / 2 - cam.f * v.scalare(cam.U) / z)
    }
    /// Quanti punti è largo un grado al centro.
    private var grado: Double { cam.f * MotoreCielo.G }
    private func lim(_ v: Double) -> Double { max(0, min(1, v)) }
    private func ss(_ v: Double) -> Double { let u = lim(v); return u * u * (3 - 2 * u) }
    private func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
    /// Quanto ci si avvicina in `dt` secondi, con quella prontezza.
    private func passoDi(_ tau: Double, _ dt: Double) -> Double { 1 - exp(-dt / tau) }

    nonisolated private struct Segmento { let a: P2, b: P2, i: Int, j: Int }
    /// I segmenti di una figura sullo schermo, tagliati dietro le spalle.
    private func segmenti(_ k: Int) -> [Segmento] {
        guard cielo.gira(d.figure[k].mezzo).scalare(cam.F) >= cos((cam.fov / 2 + 48) * MotoreCielo.G) else { return [] }
        var out: [Segmento] = []
        for l in d.figure[k].linee where l.count > 1 {
            for i in 1..<l.count {
                var a = cielo.gira(d.dir[l[i - 1]]), b = cielo.gira(d.dir[l[i]])
                if a.z < -0.03, b.z < -0.03 { continue }
                let za = a.scalare(cam.F), zb = b.scalare(cam.F)
                if za < 0.05, zb < 0.05 { continue }
                if za < 0.05 || zb < 0.05 {
                    let m = a + (b - a) * ((0.05 - za) / (zb - za))
                    if za < 0.05 { a = m } else { b = m }
                }
                guard let p = punto(a), let q = punto(b) else { continue }
                out.append(Segmento(a: p, b: q, i: l[i - 1], j: l[i]))
            }
        }
        return out
    }
    private func distanza(_ p: P2, _ s: Segmento) -> Double {
        let v = s.b - s.a, l = v.x * v.x + v.y * v.y, w = p - s.a, u = l > 0 ? lim((w.x * v.x + w.y * v.y) / l) : 0
        return (s.a + v * u - p).lungo
    }
    /// La costellazione (confini ufficiali) in cui cade un punto del cielo.
    private func confine(_ v: V3) -> Int? {
        let q = cielo.r0 * v.x + cielo.r1 * v.y + cielo.r2 * v.z
        let ra = (atan2(q.y, q.x) / MotoreCielo.G + 360).truncatingRemainder(dividingBy: 360) / 15
        let c = Astronomy_Constellation(ra, asin(max(-1, min(1, q.z))) / MotoreCielo.G)
        guard c.status == ASTRO_SUCCESS, let s = c.symbol else { return nil }
        return d.figuraDi[String(cString: s)]
    }

    // MARK: Cosa c'è in un punto

    private func vuole(_ q: SpecieAstro, _ che: SpecieCercata) -> Bool {
        switch che {
        case .tutto: return true
        case .solo(let s): return s == q
        case .astro: return q != .costellazione
        }
    }
    /// L'astro migliore vicino a un punto dello schermo. `largo`: quanto si allarga la ricerca; `no`: quelli che non vanno bene.
    func migliore(_ q: P2? = nil, _ che: SpecieCercata = .tutto, largo: Double = 1, no: Astro? = nil) -> Astro? {
        let X = q ?? P2(W / 2, H / 2), z = cam.fov / 71
        var m: (Double, Astro)?
        func prova(_ peso: Double, _ a: Astro) { if a != no, peso < (m?.0 ?? 1e9) { m = (peso, a) } }
        if vuole(.pianeta, che) {
            for p in cielo.corpi where p.alt >= 0 && (!p.id.invisibile || che == .solo(.pianeta)) {
                guard let v = punto(p.v) else { continue }
                let e = (v - X).lungo / grado
                if e < (p.id == .luna ? 4 : 3.2) * z * largo { prova(e * 0.8 / z, .pianeta(p.id)) }
            }
        }
        if vuole(.stella, che) {
            for i in agganciabili {
                let h = cielo.gira(d.dir[i])
                guard h.z >= 0, let v = punto(h) else { continue }
                let e = (v - X).lungo / grado
                if e < 1.6 * z * largo { prova(e / z + 0.55, .stella(i)) }
            }
        }
        if vuole(.satellite, che) {
            for s in cielo.passanti {
                let casa = Orbita.case_.contains(s.id)
                if !casa, che != .solo(.satellite), largo < 2 { continue }
                guard let v = punto(s.v) else { continue }
                let e = (v - X).lungo / grado
                if e < (casa ? 5 : 3) * z * largo { prova(casa ? -1 : e / z + 0.4, .satellite(s.id)) }
            }
        }
        if vuole(.costellazione, che) {
            let dentro = confine(raggio(X))
            for (k, f) in d.figure.enumerated() where figureSu[k] {
                let s = segmenti(k)
                guard var e = s.map({ distanza(X, $0) }).min() else { continue }
                e /= grado
                if e > 16 { continue }
                prova(1.5 + e * 0.34 + [0, 0, 0.5, 1.6][min(3, max(0, f.rango))] - (dentro == k ? 0.9 : 0), .costellazione(k))
            }
        }
        return m?.1
    }

    private func imposta(_ n: Astro?, conSuono: Bool) {
        guard sel != n else { return }
        sel = n
        tSel = ora
        agganciata = n != nil && pronta && guida == nil
        if n != nil, conSuono { ascolti.scatto() }
        ascolti.scelto()
    }

    // MARK: Il dito

    /// Il dito si appoggia: il cielo lanciato si ferma lì.
    func ditoGiu() { va = 0; vl = 0 }
    /// Il dito trascina: `da` dove si è appoggiato, `a` dov'è adesso. La prima volta il cielo si stacca dal telefono. Il punto di cielo che stava
    /// sotto il dito ci resta sempre, a ogni altezza e con ogni zoom.
    func trascina(da: P2, a: P2, ora t: Double) {
        guard acceso, da.x.isFinite, da.y.isFinite, a.x.isFinite, a.y.isFinite else { return }
        if !dito {
            guida = nil; volo = nil; torna = nil; daAllineare = nil; viste = []
            presa = raggio(da)
            stacca()
            dito = true
            va = 0; vl = 0
            strada.removeAll(keepingCapacity: true)
        }
        ditoOra = a
        tieniSotto()
        strada.append((t: t, az: strada.last.map { $0.az + ParoleCielo.svolta(az - $0.az) } ?? az, alt: alt))
        if strada.count > 40 { strada.removeFirst(20) }
    }
    /// Il dito si alza: se era fermo da un attimo il cielo resta lì, se no scivola ancora un po'.
    func ditoSu(ora t: Double) {
        guard dito else { return }
        dito = false
        va = 0; vl = 0
        // la velocità degli ultimi 60 millesimi: uguale a 120 e a 60 fotogrammi
        guard let u = strada.last, t - u.t <= 0.05, let q = strada.last(where: { u.t - $0.t >= 0.055 }) ?? strada.first, u.t - q.t > 0.015 else { return }
        let massima = cam.fov * 6
        va = max(-massima * 3, min(massima * 3, (u.az - q.az) / (u.t - q.t))); vl = max(-massima, min(massima, (u.alt - q.alt) / (u.t - q.t)))
    }
    private var presa = V3(1, 0, 0), ditoOra = P2(0, 0), strada: [(t: Double, az: Double, alt: Double)] = []

    /// La direzione (nord, ovest, alto) che sta sotto un punto dello schermo.
    private func raggio(_ q: P2) -> V3 { (cam.F + cam.R * ((q.x - W / 2) / cam.f) - cam.U * ((q.y - H / 2) / cam.f)).unitario }
    /// Dove guardare perché il punto di cielo preso stia sotto il dito.
    private func tieniSotto() {
        let x = (ditoOra.x - W / 2) / cam.f, y = -(ditoOra.y - H / 2) / cam.f, l = (x * x + y * y + 1).squareRoot(), c = cos(rollio), s = sin(rollio)
        let rx = (x * c - y * s) / l, ry = (x * s + y * c) / l, rz = 1 / l, D = max(1e-6, (ry * ry + rz * rz).squareRoot())
        let h = asin(max(-1, min(1, presa.z / D))) - atan2(ry, rz)
        alt = h / MotoreCielo.G
        az = (atan2(-presa.y, presa.x) - atan2(rx, rz * cos(h) - ry * sin(h))) / MotoreCielo.G
        sistema()
    }

    /// Un tocco: prima il nome toccato, poi l'astro sotto il dito, poi la figura. Vero se ha preso qualcosa.
    @discardableResult
    func tocco(_ x: Double, _ y: Double) -> Bool {
        guard acceso, pronta else { return false }
        let q = P2(x, y)
        if let a = daAllineare { allinea(a, q); return true }
        guard let m = sottoIlDito(q) ?? migliore(q, largo: 2.2) else { return false }
        viste = []
        aggancia(m)
        return true
    }
    /// Il nome o l'astro sotto il dito (24 punti, quanto un polpastrello).
    func sottoIlDito(_ q: P2) -> Astro? {
        var m: (Double, Astro)?
        for x in etichette {
            let r = x.rett, e = P2(max(r.x - q.x, 0, q.x - r.z), max(r.y - q.y, 0, q.y - r.w)).lungo
            if e < 7, e + 9 < (m?.0 ?? 99) { m = (e + 9, x.astro) }
        }
        func prova(_ v: P2, _ a: Astro, _ aiuto: Double, _ dito: Double = 24) { let e = (v - q).lungo; if e < dito, e - aiuto < (m?.0 ?? 99) { m = (e - aiuto, a) } }
        for p in cielo.corpi where p.alt >= 0 && (!p.id.invisibile || solo == .pianeta) { if let v = punto(p.v) { prova(v, .pianeta(p.id), 6, p.id == .luna ? max(24, grado * 0.26 + 14) : 24) } }
        for s in cielo.passanti { if let v = punto(s.v) { prova(v, .satellite(s.id), Orbita.case_.contains(s.id) ? 8 : -4) } }
        for i in agganciabili { let h = cielo.gira(d.dir[i]); if h.z >= 0, let v = punto(h) { prova(v, .stella(i), 2 - d.mag[i]) } }
        return m?.1
    }
    private func sistema() {
        az = (az.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        alt = max(-12, min(89, alt))
    }
    /// Il cielo si stacca dal telefono: resta dov'è, e l'orizzonte torna dritto.
    private func stacca() {
        guard !aMano else { return }
        let q = MotoreCielo.azAlt(cam.F), R = V3(-sin(q.az * MotoreCielo.G), -cos(q.az * MotoreCielo.G), 0)
        az = q.az; alt = q.alt
        rollio = atan2(cam.R.z, cam.R.scalare(R))                              // quanto è storto il telefono
        aMano = true
        ascolti.mano(true)
    }
    /// Il cielo girato di colpo verso un punto (le prove).
    func vai(_ a: Double, _ h: Double) { stacca(); az = a; alt = h; va = 0; vl = 0; volo = nil; torna = nil; sistema() }
    /// SEGUI: il cielo torna dove punta il telefono.
    func segui() {
        guard aMano, torna == nil, tel != nil else { return }
        guida = nil; volo = nil; va = 0; vl = 0
        torna = (da: ora, giro: GiroCamera(az: az, alt: alt, rollio: rollio))
        fisso = false
    }

    // MARK: Trovare, agganciare

    @discardableResult
    func aggancia(_ m: Astro) -> Astro {
        guida = nil; volo = nil; daAllineare = nil
        imposta(m, conSuono: true)
        fisso = true; scarto = 180; agganciata = true
        return m
    }
    /// Con la bussola una freccia dice da che parte girarsi; a mano il cielo ci va da solo. Falso: adesso è sotto l'orizzonte.
    nonisolated enum Cerca: Sendable { case sotto, qui, freccia, volo }
    func cerca(_ a: Astro) -> Cerca {
        guard let v = vettore(a), v.z >= 0.01 else { return .sotto }
        daAllineare = nil; viste = []
        if MotoreCielo.angolo(cam.F, v) < 4 { arriva(a); return .qui }
        fisso = false; sel = nil; agganciata = false; va = 0; vl = 0
        ascolti.scelto()
        if aMano {
            guida = nil
            volo = (a: a, da: ora, az: az, alt: alt, dura: 0.42 + 0.004 * MotoreCielo.angolo(cam.F, v))
            return .volo
        }
        volo = nil; guida = a
        return .freccia
    }
    private func arriva(_ a: Astro) {
        guida = nil; volo = nil
        imposta(a, conSuono: true)
        fisso = true; scarto = 180; agganciata = true
        ascolti.arrivato(a)
    }
    /// «Che stella è?» a cielo acceso: l'agganciato, se è della specie giusta; se no il più vicino al centro.
    func scegli(_ che: SpecieCercata) -> Astro? {
        var m: Astro?
        if let s = sel {
            switch che {
            case .tutto: m = s
            case .astro: if s.specie != .costellazione { m = s }
            case .solo(.costellazione):
                switch s {
                case .costellazione: m = s
                case .stella(let i): m = d.casa[i].map { .costellazione($0) }
                case .pianeta(let p): m = cielo.corpo(p).map { .costellazione($0.figura) }
                case .satellite: break
                }
            case .solo(let q): if s.specie == q { m = s }
            }
        }
        let largo: Double = che == .astro || che == .solo(.pianeta) || che == .solo(.satellite) ? 5 : 1.6
        m = m ?? migliore(nil, che, largo: largo) ?? (che == .astro ? migliore() : nil)
        return m.map { aggancia($0) }
    }
    /// «Un'altra»: dopo una stella una stella, dopo una figura una figura. La più vicina a quella agganciata fra quelle sullo schermo; le già viste
    /// tornano solo quando sono finite.
    func altra() -> Astro? {
        guard let s = sel, let v = vettore(s) else { return migliore().map { aggancia($0) } }
        if !viste.contains(s) { viste.append(s) }
        var vicine: [(gradi: Double, astro: Astro)] = []
        func prova(_ a: Astro, _ w: V3) {
            if a != s, let p = punto(w), p.x > 16, p.x < W - 16, p.y > alto, p.y < basso { vicine.append((gradi: MotoreCielo.angolo(v, w), astro: a)) }
        }
        switch s {
        case .stella: for i in agganciabili { let h = cielo.gira(d.dir[i]); if h.z > 0.01 { prova(.stella(i), h) } }
        case .pianeta: for p in cielo.corpi where p.alt >= 0 && !p.id.invisibile { prova(.pianeta(p.id), p.v) }
        case .satellite: for q in cielo.passanti { prova(.satellite(q.id), q.v) }
        case .costellazione: for (k, f) in d.figure.enumerated() where figureSu[k] && f.rango <= 2 { prova(.costellazione(k), cielo.gira(f.mezzo)) }
        }
        vicine.sort { $0.gradi < $1.gradi }
        var m = vicine.first { !viste.contains($0.astro) }?.astro
        if m == nil, let q = vicine.first { viste = [s]; m = q.astro }
        return (m ?? migliore(nil, .tutto, largo: 3, no: s)).map { aggancia($0) }
    }
    /// Un elenco aperto: si aggancia solo quella specie.
    func filtra(_ q: SpecieAstro?) { solo = q; cand = nil; if q != nil { fisso = false } }
    /// POSIZIONE o MITO aperti: l'agganciato resta quello.
    func tieni(_ b: Bool) { fermo = b; if b, sel != nil { fisso = true; scarto = 180 } }

    // MARK: Allineare la bussola

    /// L'astro più facile da vedere a occhio adesso: la Luna, un pianeta luminoso, una stella di prima grandezza.
    func perAllineare() -> Astro? {
        for b in [Pianeta.luna, .venere, .giove, .saturno] { if let p = cielo.corpo(b), p.alt > 8, p.mag < 1 { return .pianeta(b) } }
        return ["Sirio", "Vega", "Arturo", "Capella"].compactMap { d.stellaDi[$0] }.first { cielo.gira(d.dir[$0]).z > 0.15 }.map { .stella($0) }
    }
    func chiediAllinea(_ a: Astro) {
        if aMano { aMano = false; torna = nil; ascolti.mano(false) }
        volo = nil; fisso = false; sel = nil; agganciata = false
        daAllineare = a; guida = a
        ascolti.scelto()
    }
    /// Toccato l'astro vero nella ripresa: la bussola si corregge di quanto era storta.
    private func allinea(_ a: Astro, _ q: P2) {
        guard let v = vettore(a) else { return }
        let x = MotoreCielo.azAlt(v), y = MotoreCielo.azAlt(raggio(q))
        // l'altezza la sa la gravità, e non sbaglia: se non torna, ha toccato un lampione. Allo zenit l'azimut non dice niente
        guard abs(x.alt - y.alt) < 9, max(x.alt, y.alt) < 80 else { ascolti.altrove(a, x.alt > y.alt); return }
        let storta = ParoleCielo.svolta(x.az - y.az)
        correzione = ParoleCielo.svolta(correzione + storta)
        if let t = tel { tel = GiroCamera(vettore: V3(0, 0, -storta * MotoreCielo.G)) * t }
        daAllineare = nil; guida = nil
        imposta(a, conSuono: true)
        fisso = true; scarto = 180; agganciata = true
        ascolti.allineato(a)
    }

    // MARK: Il giro

    /// Il cielo si sta muovendo (dito, lancio, volo, telefono che gira, apertura): servono 120 Hz.
    private(set) var svelto = true
    private var ultimoGiro: GiroCamera?

    func passo(ora t: Double, ms: Double) {
        guard acceso else { return }
        let dt = min(max(t - ora, 0), 0.1)
        ora = t
        cam.fov += (campo - cam.fov) * passoDi(0.096, dt)
        if abs(campo - cam.fov) < 0.05 { cam.fov = campo }
        muovi(ms)
        // la direzione
        if aMano {
            if !dito {
                let k = exp(-dt / 0.23)
                az += va * 0.23 * (1 - k); alt += vl * 0.23 * (1 - k)
                va *= k; vl *= k
                if abs(va) + abs(vl) < 0.02 { va = 0; vl = 0 }
                if let v = volo {
                    if let q = vettore(v.a) {
                        let m = MotoreCielo.azAlt(q), u = (t - v.da) / v.dura, k = ss(u)
                        az = v.az + ParoleCielo.svolta(m.az - v.az) * k
                        alt = mix(v.alt, m.alt, k)
                        if u >= 1 { arriva(v.a) }
                    } else { volo = nil }
                }
            }
            if rollio != 0 { rollio *= exp(-dt / 0.12); if abs(rollio) < 1e-4 { rollio = 0 } }
            if dito { tieniSotto() } else { sistema() }
        }
        var g = aMano || tel == nil ? GiroCamera(az: az, alt: alt, rollio: rollio) : tel ?? GiroCamera(az: az, alt: alt)
        if let q = torna, let e = tel {
            let u = (t - q.da) / 0.42
            g = q.giro.verso(e, ss(u))
            if u >= 1 { torna = nil; aMano = false; ascolti.mano(false) }
        }
        cam.F = g.avanti; cam.R = g.destra; cam.U = g.su
        cam.f = H / 2 / tan(cam.fov / 2 * MotoreCielo.G)
        // a mano la ripresa non c'entra più: la copre il cielo disegnato
        let vuole = (aMano && torna == nil) || tel == nil ? 1.0 : 0
        velo += (vuole - velo) * passoDi(0.09, dt)
        if abs(vuole - velo) < 0.004 { velo = vuole }
        let gira = ultimoGiro.map { $0.lontano(g) / max(dt, 0.004) } ?? 99
        ultimoGiro = g
        svelto = dito || volo != nil || torna != nil || guida != nil || gira > 1.2 || t - tLuce < 1 || t - tSel < 0.9 || cam.fov != campo || velo != vuole
        aggancio()
        disegna()
    }

    /// Fra un conto e l'altro si muovono solo quelli già in cielo.
    private func muovi(_ ms: Double) {
        for i in cielo.passanti.indices {
            guard let o = orbite[cielo.passanti[i].id], let p = o.posto(ms) else { continue }
            let q = MotoreCielo.vista(p, lat: qui.lat, lon: qui.lon, metri: qui.metri, ms)
            cielo.passanti[i].v = q.v
            cielo.passanti[i].km = q.km
            cielo.passanti[i].alt = asin(max(-1, min(1, q.v.z))) / MotoreCielo.G
        }
    }

    /// Quello scelto da lui resta: toccato al bordo dello schermo non scappa subito a quello al centro. Lo lascia quando ci si allontana di otto gradi
    /// da dove l'ha preso (dodici dal centro, se ci è passato), o quando esce dallo schermo. Una figura mezza tramontata resta finché se ne vede un
    /// pezzo: il suo centro può stare sotto l'orizzonte.
    private func tiene(_ s: Astro) -> Bool {
        guard let v = vettore(s) else { return false }
        let a = MotoreCielo.angolo(cam.F, v), z = cam.fov / 71
        scarto = min(scarto, a)
        if case .costellazione(let k) = s {
            return figureSu[k] && a <= max(24 * z, scarto + 8 * z) && segmenti(k).contains { distanza(P2(W / 2, H / 2), $0) < P2(W, H).lungo / 2 }
        }
        guard v.z >= -0.02, a <= max(12 * z, scarto + 8 * z), let p = punto(v) else { return false }
        return p.x > -24 && p.x < W + 24 && p.y > -24 && p.y < H + 24
    }
    private func aggancio() {
        if !pronta, ora - tLuce >= 0.46 {
            pronta = true
            let m = (che == .tutto ? nil : migliore(nil, che, largo: che == .astro ? 5 : 1)) ?? migliore()
            if let m, guida == nil, volo == nil { imposta(m, conSuono: true); agganciata = true }
            ascolti.pronta()
        }
        guard pronta else { return }
        if let g = guida, daAllineare == nil {
            if let v = vettore(g) { if MotoreCielo.angolo(cam.F, v) < 3.2 { arriva(g) } } else { guida = nil }
        }
        // quello al centro diventa l'agganciato, se ci resta un attimo
        if guida == nil, volo == nil, !fermo, daAllineare == nil {
            if fisso, let s = sel { fisso = tiene(s) }
            if !fisso {
                let m = migliore(nil, solo.map { .solo($0) } ?? .tutto)
                if m != cand { cand = m; candDa = ora }
                if let m, m != sel, ora - candDa > (sel == nil ? 0 : 0.38) { imposta(m, conSuono: false); agganciata = true }
                if m == nil, sel != nil, ora - candDa > 0.9 { sel = nil; agganciata = false; ascolti.scelto() }
            }
        }
        if let s = sel, vettore(s) == nil { sel = nil; fisso = false; agganciata = false; ascolti.scelto() }
    }

    // MARK: Le righe sotto OCCHI

    /// Quante costellazioni si vedono, o l'agganciato, o da che parte andare; e dove si guarda.
    func righe(incerta: Bool = false) -> [(chiave: String, testo: String)] {
        let a = MotoreCielo.azAlt(cam.F), P = ParoleCielo.self
        let b = (chiave: "b", testo: "\(aMano || tel == nil ? "MANO" : incerta ? "BUSSOLA INCERTA" : "BUSSOLA") \(P.sigle[P.ott(a.az)]) \(P.tondo(a.az) % 360)° · ALZO \(P.tondo(a.alt))°")
        if let g = guida ?? volo?.a { return [(chiave: "a", testo: "\(nomeDi(g).uppercased()) · \(versoDetto(g))"), b] }
        if let s = sel { return [(chiave: "a", testo: "AGGANCIO · \(nomeDi(s).uppercased())"), b] }
        var n = 0
        for (k, f) in d.figure.enumerated() where figureSu[k] {
            let v = cielo.gira(f.mezzo)
            if v.z > 0, let p = punto(v), p.x > 0, p.x < W, p.y > 0, p.y < H { n += 1 }
        }
        return [(chiave: "a", testo: "\(n) COSTELLAZION\(n == 1 ? "E" : "I")"), b]
    }
    /// Da che parte andare: la stessa strada della freccia.
    private func versoDetto(_ a: Astro) -> String {
        guard let v = vettore(a) else { return "" }
        let x = v.scalare(cam.R), y = v.scalare(cam.U)
        return "\(ParoleCielo.tondo(MotoreCielo.angolo(cam.F, v)))° " + (abs(x) > abs(y) ? (x > 0 ? "A DESTRA" : "A SINISTRA") : y > 0 ? "IN ALTO" : "IN BASSO")
    }

    // MARK: Il disegno

    /// I numeri che servono alla scheda grafica oltre alle forme.
    nonisolated struct Luci {
        /// Fin dove sono fiorite le stelle (punti dal centro), la luce delle figure, quanto è giorno.
        var aperta = 0.0, figure = 0.0, giorno = 0.0
        /// Fin dove si vedono le stelle a occhio, quelle deboli da dove a dove, quanto sono grandi.
        var occhio = 0.0, deboli = 0.0, da = 0.0, grandi = 1.0
        /// La figura agganciata (−1: nessuna): la disegna la scena, col laser.
        var scelta = -1
        /// Il cielo disegnato: zenit, a mezza altezza, basso, orizzonte (0…1), il terreno, le luci della città.
        var zenit = V3(0, 0, 0), mezzo = V3(0, 0, 0), sotto = V3(0, 0, 0), orizzonte = V3(0, 0, 0), terra = V3(0, 0, 0), citta = 1.0
    }
    private(set) var luci = Luci()

    private static let notte = [V3(4, 6, 12), V3(7, 10, 19), V3(17, 20, 32), V3(50, 40, 34)], sera = [V3(9, 20, 44), V3(24, 42, 80), V3(92, 84, 108), V3(206, 130, 84)]
    private static let di = [V3(14, 42, 71), V3(44, 92, 134), V3(127, 169, 201), V3(185, 201, 211)]

    private func calcolaLuci() {
        let s = cielo.sole, l = ora - tLuce
        var q = Luci()
        q.aperta = ss(l / 0.5) * ((W * W + H * H).squareRoot() / 2 + 90)
        q.figure = ss((l - 0.1) / 0.4)
        q.giorno = lim((s + 4) / 10)
        q.occhio = 4.2 - (s > -14 ? (s + 14) * 0.55 : 0) + (71 - cam.fov) * 0.012
        q.deboli = cam.fov > 90 ? 4.1 : cam.fov > 60 ? 4.6 : cam.fov > 32 ? 5 : 5.3
        q.da = q.occhio - 0.4
        q.grandi = pow(71 / cam.fov, 0.25)
        if case .costellazione(let k)? = sel { q.scelta = k }
        if velo > 0 {
            let vs = cielo.corpo(.sole)?.v ?? V3(1, 0, 0), a = max(1e-6, P2(vs.x, vs.y).lungo), b = max(1e-6, P2(cam.F.x, cam.F.y).lungo)
            let verso = 0.5 + 0.5 * ((vs.x * cam.F.x + vs.y * cam.F.y) / a / b)
            let ka = s < -16 ? 0 : s < -4 ? (s + 16) / 12 : 1, kb = s < -4 ? 0 : s < 7 ? (s + 4) / 11 : 1
            var c: [V3] = []
            for i in 0..<4 {
                let n = ScenaCielo.notte[i], e = ScenaCielo.sera[i], altro = i > 1 ? n * 1.6 : e, m = e + (altro - e) * (0.55 * (1 - verso))
                let x: V3 = n + (m - n) * ss(ka), giorno: V3 = (ScenaCielo.di[i] - x) * ss(kb)
                c.append((x + giorno) / 255)
            }
            q.zenit = c[0]; q.mezzo = c[1]; q.sotto = c[2]; q.orizzonte = c[3]
            q.citta = s < -10 ? 1 + 0.3 * cos((MotoreCielo.azAlt(cam.F).az - 40) * MotoreCielo.G) : 1
            let n = lim((s + 6) / 14)
            q.terra = (V3(5, 6, 9) + (V3(40, 46, 52) - V3(5, 6, 9)) * n) / 255
        }
        luci = q
    }

    private func disegna() {
        calcolaLuci()
        pennello.vuota()
        if case .costellazione(let k)? = sel { figuraScelta = segmenti(k) } else { figuraScelta.removeAll(keepingCapacity: true) }
        corpi()
        dietro = pennello.forme.count
        finestre()
        sotto = pennello.forme.count
        if !figuraScelta.isEmpty { scelta(figuraScelta) }
        orizzonte()
        scriviNomi()
        mirino()
        freccia()
        if pronta, guida == nil, !fermo {
            let c = ScenaCielo.col(ScenaCielo.ciano, 0.55), x = W / 2, y = H / 2
            pennello.riga(P2(x - 5, y), P2(x + 5, y), 1, c); pennello.riga(P2(x, y - 5), P2(x, y + 5), 1, c)
        }
    }

    // pianeti, Luna, Sole, satelliti, le finestre dei tetti
    private static let tinte: [Pianeta: SIMD4<Float>] = [.mercurio: rgb(255, 236, 214), .venere: rgb(255, 252, 240), .marte: rgb(255, 178, 128), .giove: rgb(255, 243, 222), .saturno: rgb(255, 232, 190)]
    private var fiore: Double { lim((ora - tLuce) / 0.35) }

    /// Il lembo illuminato guarda il Sole: da che parte, sullo schermo (radianti, in senso orario).
    private func versoSole(_ m: V3) -> Double {
        guard let s = cielo.corpo(.sole)?.v else { return 0 }
        let t = s - m * s.scalare(m)
        return atan2(-t.scalare(cam.U), t.scalare(cam.R))
    }
    private func corpi() {
        let sole = cielo.sole, e = fiore
        for p in cielo.corpi where p.alt > -1.5 && !p.id.invisibile {
            guard let v = punto(p.v), v.x > -260, v.x < W + 260, v.y > -260, v.y < H + 260 else { continue }
            switch p.id {
            case .sole:                                                        // nella ripresa c'è già quello vero
                guard velo > 0 else { continue }
                pennello.bagliore(v, 230, ScenaCielo.rgb(255, 244, 210, 0.95 * velo))
                pennello.disco(v, max(8, grado * 0.27), ScenaCielo.rgb(255, 253, 242, velo))
            case .luna:
                guard velo > 0 else { continue }
                let r = max(3.2, grado * 0.26), n = lim((-sole + 2) / 8)
                if n > 0 { pennello.bagliore(v, (26 + 60 * p.fase) * pow(71 / cam.fov, 0.3), ScenaCielo.rgb(226, 232, 245, 0.5 * n * (0.25 + 0.75 * p.fase) * velo)) }
                pennello.luna(v, r, fase: p.fase, angolo: versoSole(p.v), sole > -2 ? ScenaCielo.rgb(240, 244, 250, 0.85 * velo) : ScenaCielo.rgb(251, 250, 243, velo),
                              scuro: (0.25 + 0.1 * n) * velo)
            default:
                let vede = (sole < -4 ? 1 : lim((-p.mag - 3.4) / 1.2)) * e
                guard vede > 0, let c = ScenaCielo.tinte[p.id] else { continue }
                let r = max(1.3, 2.3 - p.mag * 0.34)
                if p.mag < 0.5 { pennello.bagliore(v, r * 6, ScenaCielo.col(c, 0.42 * vede)) }
                pennello.disco(v, r, ScenaCielo.col(c, vede))
            }
        }
        for s in cielo.passanti {
            guard let v = punto(s.v), v.x > -20, v.x < W + 20, v.y > -20, v.y < H + 20 else { continue }
            let casa = Orbita.case_.contains(s.id)
            if casa { pennello.bagliore(v, 13, ScenaCielo.rgb(255, 252, 240, 0.5 * e)) }
            pennello.disco(v, casa ? 2.4 : 1.2, ScenaCielo.rgb(255, 253, 244, (casa ? 1 : 0.55) * e))
        }
    }
    /// Si vede la terra: solo allora si disegnano i tetti.
    var terra: Bool { velo > 0 && MotoreCielo.azAlt(cam.F).alt - cam.fov / 2 < 12 }
    private func finestre() {
        if terra, cielo.sole < -3 {
            let k = max(1.2, grado * 0.22)
            for q in PaeseCielo.finestre {
                guard let v = punto(MotoreCielo.daAzAlt(q.az, q.alt)), v.x > -9, v.x < W + 9, v.y > -9, v.y < H + 9 else { continue }
                pennello.rettangolo(v.x - k / 2, v.y - k * 0.7, k, k * 1.4, ScenaCielo.rgb(255, 196, 120, 0.55 * q.luce * velo))
            }
        }
    }

    // la figura agganciata: il laser la disegna stella per stella, poi scorre
    private func scelta(_ seg: [Segmento]) {
        let T = ora - tSel, tot = seg.reduce(0) { $0 + ($1.b - $1.a).lungo }, fatto = tot * ss(T / 0.7)
        var u = 0.0, via: [(P2, P2)] = []
        for w in seg {
            let l = (w.b - w.a).lungo, k = lim((fatto - u) / max(l, 1e-6))
            u += l
            if k > 0 { via.append((w.a, w.a + (w.b - w.a) * k)) }
        }
        let c = ScenaCielo.ciano
        for v in via { pennello.riga(v.0, v.1, 7, ScenaCielo.col(c, 0.16), tonda: true) }
        for v in via { pennello.riga(v.0, v.1, 1.2, ScenaCielo.col(c, 0.5)) }
        let t = T > 0.7 && !calmo ? V3(6, 4, (ora.truncatingRemainder(dividingBy: 1.2)) / 1.2 * -40) : nil
        for v in via { pennello.riga(v.0, v.1, 1.6, c, tratteggio: t) }
        var viste = Set<Int>()
        for w in seg {
            for (p, i) in [(w.a, w.i), (w.b, w.j)] where viste.insert(i).inserted {
                if cielo.gira(d.dir[i]).z < -0.02 { continue }
                let r = max(1.7, 3.4 - d.mag[i] * 0.45)
                pennello.disco(p, r * 0.62, ScenaCielo.bianco(1))
                pennello.anello(p, r + 2.2, 1, ScenaCielo.col(c, 0.9))
            }
        }
    }

    // l'orizzonte coi punti cardinali
    private func orizzonte() {
        let q = MotoreCielo.azAlt(cam.F)
        if q.alt - cam.fov / 2 > 4 { return }
        let a = 0.55 * lim((ora - tLuce) / 0.6), c = ScenaCielo.ciano
        var prima: P2?
        for g in stride(from: -100.0, through: 100, by: 4) {
            guard let p = punto(MotoreCielo.daAzAlt(q.az + g, 0)) else { prima = nil; continue }
            if let b = prima, max(b.x, p.x) > -10, min(b.x, p.x) < W + 10 { pennello.riga(b, p, 1, ScenaCielo.col(c, a * 0.8)) }
            prima = p
        }
        for g in stride(from: 0, to: 360, by: 15) {
            guard let p = punto(MotoreCielo.daAzAlt(Double(g), 0)), let s = punto(MotoreCielo.daAzAlt(Double(g), g % 45 == 0 ? 1.4 : 0.7)), p.x > -20, p.x < W + 20 else { continue }
            pennello.riga(p, s, 1, ScenaCielo.col(c, a))
            if g % 45 == 0 { pennello.scritta(ParoleCielo.sigle[g / 45], p.x, p.y + 11, .grande, ScenaCielo.col(c, a * 1.7), dove: 0.5) }
        }
    }

    // MARK: I nomi: mai uno sull'altro, mai sulla scheda, sulla testata o sui tasti

    private func urta(_ r: SIMD4<Double>) -> Bool { presi.contains { r.x < $0.z && r.z > $0.x && r.y < $0.w && r.w > $0.y } }
    private var velato: Double { lim((ora - tLuce - 0.3) / 0.25) }

    /// Ogni nome tiene il suo posto: prova prima dove stava (la mano trema, i nomi no), se deve cambiare scivola, se non c'è posto svanisce.
    private func piazza(_ chiave: Int, _ p: P2, _ w: Double, _ h: Double, _ posti: [P2], _ dt: Double) -> (P2, Double)? {
        var e = nomi[chiave] ?? Posto()
        e.visto = giri
        var ok = false
        for k in (e.i >= 0 && e.i < posti.count ? -1 : 0)..<posti.count {
            if k == e.i, k >= 0 { continue }
            let i = k < 0 ? e.i : k, o = posti[i], r = SIMD4(p.x + o.x - 2, p.y + o.y, p.x + o.x + w + 2, p.y + o.y + h)
            if r.x < 4 || r.z > W - 4 || r.y < alto || r.w > basso || urta(r) { continue }
            presi.append(r)
            nomiPosati.append(r)
            if e.a < 0.05 { e.x = o.x; e.y = o.y }
            e.i = i; e.tx = o.x; e.ty = o.y
            ok = true
            break
        }
        e.a += ((ok ? 1 : 0) - e.a) * passoDi(0.096, dt)
        let k = passoDi(0.075, dt)
        e.x += (e.tx - e.x) * k; e.y += (e.ty - e.y) * k
        nomi[chiave] = e
        return e.a > 0.03 ? (P2(p.x + e.x, p.y + e.y), e.a) : nil
    }
    private static func chiave(_ a: Astro) -> Int {
        switch a {
        case .stella(let i): return i
        case .costellazione(let k): return 100_000 + k
        case .pianeta(let p): return 200_000 + p.rawValue
        case .satellite(let n): return 1_000_000 + n
        }
    }
    /// Le etichette, come quelle di AEREO: il fondo scuro, il filo ciano a sinistra.
    private func etichetta(_ astro: Astro?, _ t: String, _ p: P2, forte: Bool, sinistra: Bool, _ dt: Double) {
        let w = pennello.lettere.larga(t, .etichetta) + 12, h = 17.0, dx = P2(12, -h / 2), sx = P2(-12 - w, -h / 2)
        guard let (q, a) = piazza(astro.map { ScenaCielo.chiave($0) } ?? 3_000_000, p, w, h, (sinistra ? [sx, dx] : [dx, sx]) + [P2(-w / 2, 12), P2(-w / 2, -12 - h)], dt) else { return }
        let k = a * velato
        if let astro, a > 0.4 { etichette.append((rett: SIMD4(q.x, q.y, q.x + w, q.y + h), astro: astro)) }
        pennello.rettangolo(q.x, q.y, w, h, ScenaCielo.col(ScenaCielo.scuro, 0.7 * k))
        pennello.rettangolo(q.x, q.y, 2, h, ScenaCielo.col(ScenaCielo.ciano, k))
        pennello.scritta(t, q.x + 7, q.y + h / 2, .etichetta, ScenaCielo.bianco((forte ? 1 : 0.82) * k))
    }
    private func scelto(_ a: Astro) -> Bool { sel == a || guida == a || volo?.a == a }
    private var dtNomi = 0.0, ultimiNomi = 0.0

    private func scriviNomi() {
        let dt = min(0.1, max(0, ora - ultimiNomi))
        ultimiNomi = ora
        dtNomi = dt
        guard ora - tLuce >= 0.3 else { return }
        giri += 1
        let c = ScenaCielo.ciano, S = ScenaCielo.scheda
        // quello che non si copre: la scheda, SEGUI, il filo, la figura agganciata, gli angoli del mirino, i pianeti
        presi.removeAll(keepingCapacity: true)
        if agganciata { presi.append(SIMD4(S.x - 6, S.y - 6, S.x + S.w + 6, S.y + S.h + 6)) }
        if aMano, tel != nil { presi.append(SIMD4(W - 74, basso - 62, W, basso + 20)) }
        func linea(_ a: P2, _ b: P2, _ k: Double, _ passo: Double) {
            let n = max(1, Int(((b - a).lungo / passo).rounded()))
            if n > 400 { return }
            for i in 0...n { let q = a + (b - a) * (Double(i) / Double(n)); presi.append(SIMD4(q.x - k, q.y - k, q.x + k, q.y + k)) }
        }
        nomiPosati.removeAll(keepingCapacity: true)
        etichette.removeAll(keepingCapacity: true)
        if let f = filo() { linea(f.0, f.1, 3, 12) }
        if let s = sel, let r = riquadro(s) {
            for X in [r.x, r.z] { for Y in [r.y, r.w] { presi.append(SIMD4(X - 13, Y - 13, X + 13, Y + 13)) } }
            if s.specie != .costellazione { presi.append(SIMD4(r.x - 4, r.y - 4, r.z + 4, r.w + 4)) }
        }
        for w in figuraScelta {
            linea(w.a, w.b, 4, 13)
            for p in [w.a, w.b] { presi.append(SIMD4(p.x - 7, p.y - 7, p.x + 7, p.y + 7)) }
        }
        func dentro(_ v: P2) -> Bool { v.x > 0 && v.x < W && v.y > alto - 20 && v.y < basso + 20 }
        // i cerchi sui pianeti, i rombi sui satelliti
        var vicini: [(Astro, String, P2)] = []
        for p in cielo.corpi where p.alt >= 0 && !scelto(.pianeta(p.id)) && (!p.id.invisibile || solo == .pianeta) {
            guard let v = punto(p.v), dentro(v) else { continue }
            let r = p.id == .luna ? max(3.2, grado * 0.26) + 6 : 8
            pennello.anello(v, r, 1, ScenaCielo.col(c, 0.85 * velato))
            presi.append(SIMD4(v.x - r, v.y - r, v.x + r, v.y + r))
            vicini.append((.pianeta(p.id), d.pianeti[p.id.rawValue][0].uppercased(), v))
        }
        for s in cielo.passanti where !scelto(.satellite(s.id)) {
            guard let v = punto(s.v), dentro(v) else { continue }
            let casa = Orbita.case_.contains(s.id), tutti = casa || solo == .satellite, r = casa ? 7.0 : 4.5, k = ScenaCielo.col(c, 0.9 * velato * (tutti ? 1 : 0.6))
            let q = [P2(v.x, v.y - r), P2(v.x + r, v.y), P2(v.x, v.y + r), P2(v.x - r, v.y)]
            for i in 0..<4 { pennello.riga(q[i], q[(i + 1) % 4], 1, k) }
            if tutti || cam.fov < 45 { vicini.append((.satellite(s.id), (orbite[s.id]?.chi.nome ?? "").uppercased(), v)) }
        }
        for (a, n, v) in vicini { etichetta(a, n, v, forte: true, sinistra: v.x > W * 0.6, dt) }
        // i nomi delle stelle: le tre più luminose della figura agganciata, poi le famose
        var sue: [Int] = []
        if case .costellazione(let k)? = sel { sue = Array(d.figure[k].stelle.filter { d.nome[$0] != nil }.prefix(3)) }
        func stella(_ i: Int, mia: Bool) {
            let h = cielo.gira(d.dir[i])
            guard h.z >= 0.01, !scelto(.stella(i)), let n = d.nome[i], let v = punto(h), dentro(v) else { return }
            let k: LettereCielo.Stile = mia ? .etichetta : .nome, w = pennello.lettere.larga(n, k), e = mia ? 10.0 : 7.0, sx = -e - w
            var posti = [P2(e, -6), P2(sx, -6), P2(e - 2, 3), P2(sx + 2, 3), P2(e - 2, -15), P2(sx + 2, -15), P2(-w / 2, e - 1), P2(-w / 2, -e - 11)]
            if mia { posti += [P2(e + 4, 11), P2(sx - 4, 11), P2(e + 4, -23), P2(sx - 4, -23)] }
            guard let (q, a) = piazza(i, v, w, 12, posti, dt) else { return }
            if a > 0.4 { etichette.append((rett: SIMD4(q.x, q.y, q.x + w, q.y + 12), astro: .stella(i))) }
            pennello.scritta(n, q.x, q.y + 6, k, mia ? ScenaCielo.bianco(a * velato) : ScenaCielo.col(c, 0.8 * a * velato))
        }
        for i in sue { stella(i, mia: true) }
        let soglia = cam.fov < 45 ? 2.6 : 1.3
        for i in famose where d.mag[i] < soglia && !sue.contains(i) { stella(i, mia: false) }
        // i nomi delle figure: sette al massimo, le più note e le più vicine al centro; chi c'è già ha la precedenza
        var f: [(k: Int, v: P2, peso: Double)] = []
        for (k, x) in d.figure.enumerated() where figureSu[k] && !(x.rango > 2 && cam.fov >= 45) && !scelto(.costellazione(k)) {
            guard let v = punto(cielo.gira(x.mezzo)), v.x >= 4, v.x <= W - 4, v.y >= alto, v.y <= basso else { continue }
            f.append((k: k, v: v, peso: Double(x.rango) * 1000 + (v - P2(W / 2, H / 2)).lungo - ((nomi[100_000 + k]?.a ?? 0) > 0.4 ? 60 : 0)))
        }
        f.sort { $0.peso < $1.peso }
        for x in f.prefix(7) { etichetta(.costellazione(x.k), d.figure[x.k].nome.uppercased(), P2(x.v.x, x.v.y - 8), forte: false, sinistra: x.v.x > W * 0.55, dt) }
        if giri % 30 == 0 { nomi = nomi.filter { giri - $0.value.visto <= 40 } }
    }

    // MARK: Il mirino ad angoli e il filo dalla scheda

    private var raggio: Double { sel == .pianeta(.luna) ? max(13, grado * 0.26 + 4) : 13 }

    private func riquadro(_ o: Astro) -> SIMD4<Double>? {
        if o.specie == .costellazione {
            guard !figuraScelta.isEmpty else { return nil }
            var a = 1e9, b = 1e9, c = -1e9, e = -1e9
            for w in figuraScelta { for p in [w.a, w.b] { a = min(a, p.x); b = min(b, p.y); c = max(c, p.x); e = max(e, p.y) } }
            let mx = max(0, 64 - (c - a)) / 2 + 13, my = max(0, 52 - (e - b)) / 2 + 13
            return SIMD4(max(9, a - mx), max(alto, b - my), min(W - 9, c + mx), min(basso, e + my))
        }
        guard let v = vettore(o), let p = punto(v) else { return nil }
        let r = o == .pianeta(.luna) ? max(26, grado * 0.26 + 14) : 26
        return SIMD4(p.x - r, p.y - r, p.x + r, p.y + r)
    }

    private func mirino() {
        guard let s = sel, pronta else { return }
        guard let r = riquadro(s), r.z - r.x >= 24, r.w - r.y >= 24, r.z >= 0, r.x <= W, r.w >= 0, r.y <= H else { return }
        let T = ora - tSel, g = (1 - ss(T / 0.35)) * 16, a = ss(T / 0.25), l = min(14, (r.z - r.x) / 3), c = ScenaCielo.ciano
        let x0 = r.x - g, y0 = r.y - g, x1 = r.z + g, y1 = r.w + g
        let angoli = [(P2(x0, y0), P2(1, 0), P2(0, 1)), (P2(x1, y0), P2(-1, 0), P2(0, 1)), (P2(x1, y1), P2(-1, 0), P2(0, -1)), (P2(x0, y1), P2(1, 0), P2(0, -1))]
        for (w, f) in [(6.0, 0.22 * a), (2.0, a)] {
            for (p, h, v) in angoli {
                pennello.riga(p - h * (w / 2), p + h * l, w, ScenaCielo.col(c, f))
                pennello.riga(p + v * (w / 2), p + v * l, w, ScenaCielo.col(c, f))
            }
        }
        if s.specie != .costellazione, let v = vettore(s), let p = punto(v) { pennello.anello(p, raggio, 1.2, ScenaCielo.col(c, 0.9 * a)) }
        if let f = filo() {
            pennello.riga(f.0, f.1, 1.2, ScenaCielo.col(c, a))
            pennello.disco(f.1, s.specie == .costellazione ? 3 : 2.4, c)
        }
    }

    /// Il filo dalla scheda all'astro: arriva al bordo del cerchio, così la stella resta scoperta.
    private func filo() -> (P2, P2)? {
        guard let s = sel, agganciata else { return nil }
        let S = ScenaCielo.scheda, dx = S.x + S.w, giu = S.y + S.h, mezzo = S.y + S.h / 2
        let q = s.specie == .costellazione ? vicino(dx, mezzo) : vettore(s).flatMap { punto($0) }
        guard let p = q else { return nil }
        let sotto = p.y > giu + 10 && p.x <= (latoFilo == 2 ? dx + 20 : dx + 6)
        latoFilo = sotto ? 2 : 1
        guard sotto || p.x > dx + 6 else { return nil }
        let da = sotto ? P2(max(S.x + 10, min(dx - 10, p.x)), giu) : P2(dx, mezzo)
        if s.specie == .costellazione { return (da, p) }
        let l = (p - da).lungo
        return l < raggio + 6 ? nil : (da, p - (p - da) / l * raggio)
    }
    /// La stella della figura più vicina alla scheda: lì arriva il filo.
    private func vicino(_ X: Double, _ Y: Double) -> P2? {
        let S = ScenaCielo.scheda
        var m: P2?, e = 1e9, quale = -1
        for w in figuraScelta {
            for (p, i) in [(w.a, w.i), (w.b, w.j)] {
                if p.x < 4 || p.x > W - 4 || p.y < alto || p.y > basso || (p.x < S.x + S.w + 6 && p.y < S.y + S.h + 10) { continue }
                let k = (p - P2(X, Y)).lungo - (i == ultimaStella ? 14 : 0)
                if k < e { e = k; m = p; quale = i }
            }
        }
        ultimaStella = quale
        return m
    }

    // MARK: La freccia: «dov'è Giove?»

    private func freccia() {
        guard let g = guida, pronta, let v = vettore(g) else { return }
        let c = ScenaCielo.ciano, e = MotoreCielo.angolo(cam.F, v), x = v.scalare(cam.R), y = v.scalare(cam.U), l = max(1e-6, P2(x, y).lungo), ux = x / l, uy = -y / l
        let cx = W / 2, cy = H / 2 - 20, nome = (nomeDi(g)).uppercased(), t = calmo ? 0 : ora
        if let p = punto(v), p.x > 26, p.x < W - 26, p.y > alto + 14, p.y < basso - 8 {
            pennello.anello(p, 22 + 5 * sin(t * 5), 1.4, ScenaCielo.col(c, 0.9))
            pennello.riga(P2(cx, H / 2), p, 1, ScenaCielo.col(c, 0.55), tratteggio: V3(4, 5, 0))
            presi.removeAll(keepingCapacity: true)
            let s = p.x > W * 0.6
            etichetta(nil, nome, P2(p.x + (s ? -16 : 16), p.y), forte: true, sinistra: s, dtNomi)
            return
        }
        let rx = W / 2 - 38, ry = 190.0, k = 1 / P2(ux / rx, uy / ry).lungo, X = cx + ux * k, Y = cy + uy * k
        for i in 0..<3 {
            let q = ((ora * 1.7 - Double(i) * 0.22).truncatingRemainder(dividingBy: 1) + 1).truncatingRemainder(dividingBy: 1)
            let b = calmo ? 0.8 : 0.25 + 0.75 * ss(1 - abs(q - 0.3) / 0.3), o = Double(i) * 12
            func gira(_ a: Double, _ b: Double) -> P2 { P2(X + a * ux - b * uy, Y + a * uy + b * ux) }
            let punta = gira(-12 + o, 0)
            pennello.riga(gira(-22 + o, -11), punta, 3, ScenaCielo.col(c, b), tonda: true)
            pennello.riga(gira(-22 + o, 11), punta, 3, ScenaCielo.col(c, b), tonda: true)
        }
        let t1 = "\(nome) · \(ParoleCielo.tondo(e))°", w = pennello.lettere.larga(t1, .grande) + 16
        let X1 = max(w / 2 + 8, min(W - w / 2 - 8, X - ux * (w / 2 + 34))), Y1 = max(alto + 14, min(basso - 14, Y - uy * 40))
        pennello.rettangolo(X1 - w / 2, Y1 - 11, w, 22, ScenaCielo.col(ScenaCielo.scuro, 0.78))
        pennello.rettangolo(X1 - w / 2, Y1 - 11, 2, 22, c)
        pennello.scritta(t1, X1 + 1, Y1, .grande, ScenaCielo.bianco(1), dove: 0.5)
    }

    /// Il nome di un astro (come `MotoreCielo.nome`, ma subito, senza aspettare il motore).
    func nomeDi(_ a: Astro) -> String {
        switch a {
        case .pianeta(let p): return d.pianeti[p.rawValue][0]
        case .stella(let i): return d.nome[i] ?? ""
        case .costellazione(let k): return d.figure[k].nome
        case .satellite(let n): return orbite[n]?.chi.nome ?? (n == Orbita.tiangong ? "Tiangong" : "Stazione spaziale")
        }
    }
}
