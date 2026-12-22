import Foundation

/// MARK XVI · LE DUE VISTE DELLE ICONE (la specifica del signore, 22 dic 15:26; mockup approvato «JARVIS Prove», 16:11: «eccellente»).
/// PRIMA: le 27 icone nel vetro delle tab, che a riposo scompaiono e tornano dal punto in cui si appoggia il dito, con la click wheel di
/// sempre. SECONDA: i cinque gruppi a cerchio agli angoli del reattore, ognuno con la sua click wheel dentro.
/// UN GESTO SOLO CON TRE FERMATE, continuo sotto le dita: icone ‹ pizzico › cerchi ‹ pizzico › cerchio aperto. Z = `vista` + `apertura`:
/// 0 le icone, 1 i cerchi, 2 un cerchio aperto. Lo slancio non salta mai una fermata.
/// Qui c'è solo il conto (posizioni, molle, dita): niente disegno e niente UIKit, così si prova anche fuori dall'iPhone (.github/prove).
/// Le misure sono punti dal centro del reattore; i tempi secondi. Numeri identici al mockup (settori.js, legame.js).
final class FisicaCerchi {
    static let due = 2 * Double.pi
    static let cima = -Double.pi / 2
    /// Il raggio dell'anello delle icone.
    static let anello: Double = 160

    /// Uno dei cinque gruppi.
    final class Cerchio {
        let nome: String
        /// Le icone del gruppo (indici nell'elenco della corona) e l'angolo di mezzo del suo settore sull'anello.
        let icone: [Int]
        let zona: Double
        /// Casa: a riposo, con la tab alta aperta, con la tab bassa aperta.
        let casa: (x: Double, y: Double)
        let conAlta: (x: Double, y: Double)?
        let conBassa: (x: Double, y: Double)?
        var x: Double, y: Double, r: Double = FisicaCerchi.riposo
        fileprivate var qx: Double, qy: Double, hx: Double = 0, hy: Double = 0
        /// Quanto è aperto (0 chiuso, 1 aperto) e con che velocità; dove sta andando (nil: lo tengono le dita).
        var e: Double = 0, ve: Double = 0
        var meta: Double? = 0
        /// L'accensione di ogni icona (0 → 1), la luce che fa il giro, il giro della sua ruota.
        var accensione: [Double]
        var luce: Double = 0
        var giro: Double = 0
        /// L'icona in cima alla sua ruota (−1 nessuna), da quando, fino a quando resta.
        var scelta: Int = -1
        var sceltaDa: Double = 0
        var sceltaFino: Double = 0
        /// Da quando il nome si scrive, aperto (−1: non ancora).
        var nomeDa: Double = -1
        fileprivate var dx: Double = 0, dy: Double = 0
        fileprivate var molla: (meta: Double, x0: Double, v0: Double, t0: Double)?
        fileprivate var pinza: Pinza?
        fileprivate var dito: Int?

        fileprivate init(nome: String, icone: [Int], zona: Double, casa: (x: Double, y: Double),
                         conAlta: (x: Double, y: Double)?, conBassa: (x: Double, y: Double)?) {
            self.nome = nome
            self.icone = icone
            self.zona = zona
            self.casa = casa
            self.conAlta = conAlta
            self.conBassa = conBassa
            x = casa.x
            y = casa.y
            qx = casa.x
            qy = casa.y
            accensione = Array(repeating: 0, count: icone.count)
        }

        /// A che distanza dal centro stanno le sue icone (parte del raggio).
        var quota: Double { icone.count == 6 ? 0.655 : 0.64 }
    }

    /// Un dito sullo schermo, e il pizzico (due dita).
    fileprivate final class Dito {
        let id: Int
        var x: Double, y: Double
        let x0: Double, y0: Double, t: Double
        let cerchio: Cerchio?
        var pinza: Pinza?
        /// Un dito su un cerchio aperto: l'angolo per la sua ruota, e se ha già cominciato a girarla.
        var angolo: Double?
        var gira = false
        var campioni: [(t: Double, g: Double)] = []
        init(id: Int, x: Double, y: Double, t: Double, cerchio: Cerchio?) {
            self.id = id
            self.x = x
            self.y = y
            x0 = x
            y0 = y
            self.t = t
            self.cerchio = cerchio
        }
    }

    fileprivate final class Pinza {
        let a: Dito, b: Dito
        let cerchio: Cerchio?
        let d0: Double, z0: Double, mx: Double, my: Double, dx: Double, dy: Double
        var z: Double, vz: Double = 0, t: Double
        init(a: Dito, b: Dito, cerchio: Cerchio?, d0: Double, z0: Double, mx: Double, my: Double, t: Double) {
            self.a = a
            self.b = b
            self.cerchio = cerchio
            self.d0 = d0
            self.z0 = z0
            self.mx = mx
            self.my = my
            self.t = t
            z = z0
            dx = cerchio?.dx ?? 0
            dy = cerchio?.dy ?? 0
        }
    }

    /// Quello che c'è intorno: chi arriva non copre, chi c'era gli fa posto.
    struct Intorno {
        /// La chat con la tastiera è aperta: i cerchi rientrano nel reattore che vola.
        var chat = false
        /// JARVIS ascolta, pensa o parla (o c'è un avviso): il posto sotto il reattore è delle parole.
        var voce = false
        /// Le tab aperte per intero (non ripiegate): quanto (0…1) e i loro riquadri, dal centro del reattore.
        var alta = false
        var bassa = false
        var riquadri: [(x0: Double, y0: Double, x1: Double, y1: Double)] = []
        /// La click wheel di sempre: il suo giro e se è viva.
        var giroRuota: Double = 0
        var ruotaViva = false
        /// Mezza larghezza utile dello schermo.
        var mezzo: Double = 192
    }

    enum Suono { case scatto, ologramma, tocco }
    enum Tocco: Equatable { case niente, consumato, apri(Int) }

    /// Il posto di un'icona: dal centro del reattore, la misura (1 = quella di sempre), quanto si vede, quanto è accesa dalla ruota interna.
    struct Posto: Equatable {
        var x: Double, y: Double, scala: Double, opaca: Double, luce: Double
    }

    let cerchi: [Cerchio]
    private let angoli: [Double]
    private let casaDi: [(c: Int, j: Int)]                 // di ogni icona: il suo cerchio e il suo posto lì dentro
    var intorno = Intorno()
    var suona: (Suono) -> Void = { _ in }
    var vibra: () -> Void = {}

    /// La vista: 0 le icone, 1 i cerchi (in mezzo, il passaggio), dove sta andando (nil: la tengono le dita).
    private(set) var vista: Double = 0
    private var velVista: Double = 0
    private(set) var metaVista: Double? = 0
    /// La seconda vista è in scena (anche solo a metà del passaggio).
    private(set) var attiva = false
    /// Quanto i cerchi sono rientrati nel reattore: per la chat, per la voce; quanto spazio chiedono le tab.
    private(set) var rientro: Double = 0
    private(set) var ritiro: Double = 0
    private var alta: Double = 0, bassa: Double = 0
    /// Un pizzico è in corso (o finito da un attimo): i tocchi non aprono niente.
    private(set) var pizzico = false
    private var fermoFino: Double = 0
    private var pizzicoFino: Double = 0
    private var tieni: Double = 0
    private var dita: [Int: Dito] = [:]
    private var pinze: [Pinza] = []
    private var tappa = 0
    private var ultimoScatto: Double = 0

    /// La prima vista: quanto si vede ogni icona (0 scomparsa, 1 al suo posto).
    private(set) var presenza: [Double]
    private var daPresenza: [Double]
    private var sveglia = true
    private var svegliaDa: Double = -9
    /// Da che angolo si svegliano le icone (il dito, o l'alto): da lì cresce anche la click wheel.
    private(set) var origine: Double = FisicaCerchi.cima
    private var svegliaFino: Double = 0
    private var ditoAnello = false
    private var ruotaEraViva = false
    /// Le icone si accendono una alla volta all'avvio: finché non ha finito, l'anello resta com'è.
    var avviata = false

    static let riposo: Double = 54
    private static let aperti: [Double] = [54, 84, 77, 70, 64, 58], chiusi: [Double] = [54, 48, 45, 43, 42, 42]
    private static let su: Double = -173, giu: Double = 244, cuore: Double = 62

    /// `gruppi` e `angoli` di ogni icona, nell'ordine della corona.
    init(gruppi: [String], angoli: [Double]) {
        self.angoli = angoli
        var nomi: [String] = [], liste: [[Int]] = []
        for (k, g) in gruppi.enumerated() {
            if nomi.last == g { liste[liste.count - 1].append(k) } else { nomi.append(g); liste.append([k]) }
        }
        let casa: [String: ((x: Double, y: Double), (x: Double, y: Double)?, (x: Double, y: Double)?)] = [
            "BIOMETRICS": ((x: -138, y: 148), nil, (x: -146, y: 34)),
            "OPERATIONS": ((x: -138, y: -117), nil, nil),
            "PERCEPTION": ((x: 138, y: -117), (x: 146, y: 20), nil),
            "ENGINEERING": ((x: 138, y: 148), (x: 138, y: 142), nil),
            "INTELLIGENCE": ((x: 0, y: 188), nil, (x: 14, y: 188)),
        ]
        var fatti: [Cerchio] = [], dove = Array(repeating: (c: 0, j: 0), count: gruppi.count)
        for (i, nome) in nomi.enumerated() {
            let l = liste[i]
            let q = casa[nome] ?? ((x: 0, y: 188), nil, nil)
            fatti.append(Cerchio(nome: nome, icone: l, zona: (angoli[l[0]] + angoli[l[l.count - 1]]) / 2, casa: q.0, conAlta: q.1, conBassa: q.2))
            for (j, k) in l.enumerated() { dove[k] = (c: i, j: j) }
        }
        cerchi = fatti
        casaDi = dove
        presenza = Array(repeating: 1, count: gruppi.count)
        daPresenza = presenza
    }

    // MARK: conti

    static func lim(_ v: Double) -> Double { max(0, min(1, v)) }
    static func frena(_ p: Double) -> Double { 1 - pow(1 - lim(p), 3) }
    static func liscia(_ p: Double) -> Double { let q = lim(p); return q * q * (3 - 2 * q) }
    static func fra(_ a: Double, _ b: Double, _ p: Double) -> Double { a + (b - a) * p }
    /// Un angolo fra −π e π.
    static func giro(_ a: Double) -> Double {
        var r = a.truncatingRemainder(dividingBy: due)
        if r > .pi { r -= due }
        if r < -.pi { r += due }
        return r
    }
    /// Il tremolio dell'accensione degli ologrammi dell'avvio.
    static func trema(_ u: Double) -> Double {
        let p: [(Double, Double)] = [(0, 0), (0.25, 0.8), (0.4, 0.2), (0.55, 0.95), (0.7, 0.5), (1, 1)]
        let v = lim(u)
        for i in 1..<p.count where v <= p[i].0 {
            return p[i - 1].1 + (p[i].1 - p[i - 1].1) * (v - p[i - 1].0) / (p[i].0 - p[i - 1].0)
        }
        return 1
    }
    private static func leggi(_ v: [Double], _ n: Double) -> Double {
        let i = min(4, Int(n)), q = min(5, n) - Double(i)
        return fra(v[i], v[i + 1], q)
    }
    private func scatto(_ ora: Double) {
        guard ora - ultimoScatto > 0.038 else { return }
        ultimoScatto = ora
        suona(.scatto)
    }

    // MARK: comandi

    /// Il tasto VISTA: l'altra vista.
    func cambiaVista(_ ora: Double) { vai(metaVista == 1 || vista > 0.5 ? 0 : 1, ora) }

    func vai(_ v: Double, _ ora: Double, muto: Bool = false) {
        if v == 1 {
            entra(ora)
            metaVista = 1
            if !muto { suona(.ologramma) }
        } else {
            chiudiTutti(ora)
            guard attiva else { return }
            metaVista = 0
            if !muto { suona(.tocco) }
        }
    }

    /// Una sezione si apre, si scrive…: i cerchi aperti si richiudono (la vista resta).
    func chiudiTutti(_ ora: Double) {
        for g in cerchi where g.meta != nil { apri(g, false, ora, muto: true) }
    }

    /// Un cerchio aperto (o le dita su un cerchio): le tab si ripiegano nel filo.
    var inMano: Bool { attiva && cerchi.contains { $0.meta == 1 || $0.meta == nil || $0.e > 0.3 } }
    /// La prima vista: le icone sono in scena (il dito sull'anello, la ruota viva).
    var anelloDesto: Bool { !attiva && sveglia && avviata }

    private func apri(_ g: Cerchio, _ si: Bool, _ ora: Double, muto: Bool = false) {
        guard si != (g.meta == 1) else { return }
        g.meta = si ? 1 : 0
        if si { tieni = ora + 14 } else { g.scelta = -1 }
        if !muto { suona(si ? .ologramma : .tocco) }
    }

    private func entra(_ ora: Double) {
        guard !attiva else { return }
        attiva = true
        ditoAnello = false
        svegliaFino = 0
        if sveglia { volgi(false, ora) }
    }

    /// Finito il ritorno: le icone restano un momento sull'anello, poi scompaiono.
    private func esci(_ ora: Double) {
        vista = 0
        velVista = 0
        metaVista = 0
        for g in cerchi {
            g.meta = 0
            g.e = 0
            g.giro = 0
            g.scelta = -1
            g.molla = nil
        }
        guard attiva else { return }
        attiva = false
        for k in presenza.indices { presenza[k] = 1 }
        daPresenza = presenza
        sveglia = true
        svegliaDa = ora
        svegliaFino = ora + 2.4
    }

    /// Senza passaggio (l'app si chiude in sottofondo, la chat si ripulisce…).
    func subito(_ ora: Double) { dita = [:]; pinze = []; pizzico = false; if attiva { esci(ora) } }

    // MARK: la prima vista: il sonno e il risveglio, dal dito verso i due lati

    private func volgi(_ su: Bool, _ ora: Double, da: Double? = nil) {
        guard sveglia != su else { return }
        if let da { origine = da }
        daPresenza = presenza
        sveglia = su
        svegliaDa = ora
    }

    /// Le icone tornano (il tasto VISTA, la voce, VoiceOver) per `quanto` secondi.
    func mostraAnello(_ ora: Double, per quanto: Double = 2.6) {
        guard !attiva else { return }
        svegliaFino = max(svegliaFino, ora + quanto)
        if !sveglia { volgi(true, ora) }
    }

    private func passoAnello(_ ora: Double) -> Bool {
        let viva = intorno.ruotaViva
        if viva != ruotaEraViva { ruotaEraViva = viva; if !viva { svegliaFino = max(svegliaFino, ora + 0.65) } }
        guard avviata else { return false }
        let desta = !attiva && (viva || ditoAnello || ora < svegliaFino)
        if desta, !sveglia { volgi(true, ora, da: viva && !ditoAnello ? FisicaCerchi.cima : nil) } else if !desta, sveglia { volgi(false, ora) }
        let s = ora - svegliaDa, meta: Double = sveglia ? 1 : 0
        var muove = false
        for k in presenza.indices {
            let lontano = abs(FisicaCerchi.giro(angoli[k] + intorno.giroRuota - origine))
            let ritardo = min(0.3, -0.13 * log(max(0.02, 1 - lontano / (1.12 * .pi))))
            let p = (s - ritardo * (sveglia ? 1 : 0.5)) / (sveglia ? 0.3 : 0.26)
            let v = p >= 1 ? meta : daPresenza[k] + (meta - daPresenza[k]) * FisicaCerchi.frena(p)
            if abs(v - presenza[k]) > 0.0005 || (v == meta && presenza[k] != meta) { presenza[k] = v; muove = true }
        }
        return muove
    }

    // MARK: ogni fotogramma

    private static func verso(_ x: inout Double, _ v: inout Double, _ meta: Double, _ w: Double, _ z: Double, _ dt: Double) {
        let n = max(1, Int((dt / 0.006).rounded(.up))), h = dt / Double(n)
        for _ in 0..<n {
            v += ((meta - x) * w * w - v * 2 * z * w) * h
            x += v * h
        }
        if abs(meta - x) < 0.0015 && abs(v) < 0.03 { x = meta; v = 0 }
    }
    private static func piano(_ a: Double, _ meta: Double, _ s: Double, _ dt: Double) -> Double {
        abs(a - meta) < 0.002 ? meta : a + (meta - a) * (1 - exp(-dt / s))
    }

    /// Un passo del tempo. Vero: qualcosa si è mosso (si ridisegna).
    func passo(_ dt: Double, _ ora: Double) -> Bool {
        var muove = passoAnello(ora)
        if pizzico, pinze.isEmpty, ora > pizzicoFino { pizzico = false }
        guard attiva else { return muove }
        let prima = impronta
        let r0 = ritiro
        rientro = FisicaCerchi.piano(rientro, intorno.chat ? 1 : 0, intorno.chat ? 0.06 : 0.09, dt)
        let parole = intorno.voce && !inMano && dita.isEmpty && !intorno.chat
        ritiro = FisicaCerchi.piano(ritiro, parole ? 1 : 0, parole ? 0.1 : 0.14, dt)
        alta = FisicaCerchi.piano(alta, intorno.alta && !intorno.chat ? 1 : 0, 0.06, dt)
        bassa = FisicaCerchi.piano(bassa, intorno.bassa && !intorno.chat ? 1 : 0, 0.06, dt)
        if intorno.chat { chiudiTutti(ora) }
        if !dita.isEmpty { tieni = max(tieni, ora + 9) }
        if ora > tieni { for g in cerchi where g.meta == 1 { apri(g, false, ora, muto: true) } }
        if let m = metaVista { FisicaCerchi.verso(&vista, &velVista, m, 13, 1, dt) }
        if metaVista == 0, vista <= 0.002 { esci(ora); return true }
        for g in cerchi {
            if let m = g.meta { FisicaCerchi.verso(&g.e, &g.ve, m, 14, m == 1 ? 0.84 : 1, dt) }
            let n = Double(g.icone.count), gi = FisicaCerchi.lim((g.e - 0.2) / 0.72)
            g.luce = FisicaCerchi.lim((g.e - 0.1) / 0.84)
            for j in g.accensione.indices {
                let su = gi >= (Double(j) + 0.35) / n, v = g.accensione[j]
                if su, v == 0, g.meta != 0 { scatto(ora) }
                g.accensione[j] = su ? min(1, v + dt / 0.28) : max(0, v - dt / 0.11)
            }
            if g.e > 0.55, g.nomeDa < 0 { g.nomeDa = ora }
            if g.e < 0.4 { g.nomeDa = -1 }
            if let m = g.molla {
                let w = 11.0, s = ora - m.t0, x = (m.x0 + (m.v0 + w * m.x0) * s) * exp(-w * s)
                g.giro = m.meta + x
                if abs(x) < 0.001 && s > 0.15 { g.giro = m.meta; g.molla = nil }
                g.sceltaFino = ora + 3
                scegli(g, ora)
            }
            if g.scelta >= 0, g.dito == nil, g.molla == nil, ora > g.sceltaFino { g.scelta = -1; g.sceltaDa = ora; muove = true }
            if g.e < 0.1 { g.giro = 0; g.molla = nil }
        }
        sistema(dt)
        if r0 != ritiro || prima != impronta { muove = true }
        return muove
    }

    /// Un numero solo che cambia se si muove qualcosa.
    private var impronta: Double {
        var s = vista * 1000 + rientro * 777 + ritiro * 333
        for (i, g) in cerchi.enumerated() {
            s += (g.x * 1.31 + g.y * 2.17 + g.r * 3.7 + g.e * 911 + g.giro * 131 + g.luce * 57) * Double(i + 1)
            for a in g.accensione { s += a * 19 }
        }
        return (s * 1000).rounded()
    }

    /// Un cerchio come si vede adesso: mentre nasce cresce, per la chat e per la voce rientra girando nel reattore.
    func inScena(_ g: Cerchio) -> (x: Double, y: Double, r: Double, opaca: Double) {
        let F = FisicaCerchi.self, nasce = F.liscia((vista - 0.16) / 0.5), chiuso = max(rientro, ritiro)
        let r = max(8, g.r * F.fra(0.5, 1, F.frena((vista - 0.16) / 0.7))), al = attiva ? (1 - rientro) * (1 - ritiro) * nasce : 0
        guard chiuso > 0 else { return (x: g.x, y: g.y, r: r, opaca: al) }
        let d = (g.x * g.x + g.y * g.y).squareRoot() * (1 - F.liscia(chiuso) * (rientro > 0 ? 1 : 0.55))
        let a = atan2(g.y, g.x) + chiuso * (rientro > 0 ? 1.3 : 0.5)
        return (x: d * cos(a), y: d * sin(a), r: r, opaca: al)
    }

    /// Niente si muove e niente sta per muoversi da solo (un'attesa che scade, una ruota che si ferma): il tempo si può fermare.
    func riposa(_ ora: Double) -> Bool {
        guard dita.isEmpty, pinze.isEmpty, !pizzico else { return false }
        guard attiva else {
            guard avviata else { return true }
            return !sveglia && !ditoAnello && ora > svegliaFino && !intorno.ruotaViva && presenza.allSatisfy { $0 == 0 }
        }
        return ferma && cerchi.allSatisfy { $0.meta == 0 && $0.scelta < 0 && $0.accensione.allSatisfy { $0 == 0 } }
            && (rientro == 0 || rientro == 1) && (ritiro == 0 || ritiro == 1)
            && cerchi.allSatisfy { abs($0.x - $0.qx) < 0.02 && abs($0.y - $0.qy) < 0.02 }
    }

    /// Le molle ferme e niente dita: resta solo il respiro delle icone.
    var ferma: Bool {
        dita.isEmpty && (metaVista == vista || !attiva) && cerchi.allSatisfy { $0.meta == $0.e && $0.molla == nil }
    }

    /// Bolle che si spingono: ognuna vuole tornare a casa, nessuna si sovrappone, nessuna esce dal palco, il cuore del reattore resta libero.
    private func sistema(_ dt: Double) {
        let nAperti = cerchi.reduce(0) { $0 + FisicaCerchi.lim($1.e) }, B = intorno.mezzo
        for g in cerchi {
            let e = FisicaCerchi.lim(g.e), v = max(-0.2, min(0.3, g.e - e))
            let pa = g.conAlta == nil ? 0 : alta, pb = g.conBassa == nil ? 0 : bassa
            let stretta = (1 - (g.nome == "PERCEPTION" || g.nome == "ENGINEERING" ? 0.2 * alta : 0) - (g.nome == "BIOMETRICS" ? 0.16 * bassa : 0))
            g.r = max(4, (FisicaCerchi.fra(FisicaCerchi.leggi(FisicaCerchi.chiusi, nAperti), FisicaCerchi.leggi(FisicaCerchi.aperti, nAperti), e) + v * 30) * stretta)
            let a = g.conAlta ?? g.casa, b = g.conBassa ?? g.casa
            g.hx = g.casa.x + (a.x - g.casa.x) * pa + (b.x - g.casa.x) * pb + g.dx
            g.hy = g.casa.y + (a.y - g.casa.y) * pa + (b.y - g.casa.y) * pb + g.dy
            if g.pinza == nil { let f = exp(-dt / 0.07); g.dx *= f; g.dy *= f }
        }
        for _ in 0..<14 {
            for g in cerchi {
                let X = max(-B + g.r, min(B - g.r, g.hx)), Y = max(FisicaCerchi.su + g.r, min(FisicaCerchi.giu - g.r, g.hy))
                g.qx += (X - g.qx) * 0.16
                g.qy += (Y - g.qy) * 0.16
            }
            for i in cerchi.indices {
                for j in (i + 1)..<max(i + 1, cerchi.count) {
                    let a = cerchi[i], b = cerchi[j]
                    var dx = b.qx - a.qx, dy = b.qy - a.qy
                    let h = (dx * dx + dy * dy).squareRoot(), d = h == 0 ? 1 : h, s = a.r + b.r + 9 - d
                    guard s > 0 else { continue }
                    let wa = b.r * b.r / (a.r * a.r + b.r * b.r)
                    dx /= d
                    dy /= d
                    a.qx -= dx * s * wa
                    a.qy -= dy * s * wa
                    b.qx += dx * s * (1 - wa)
                    b.qy += dy * s * (1 - wa)
                }
            }
            for g in cerchi {
                let h = (g.qx * g.qx + g.qy * g.qy).squareRoot(), d = h == 0 ? 1 : h, v = g.r + FisicaCerchi.cuore - d
                if v > 0 { g.qx += g.qx / d * v * 0.5; g.qy += g.qy / d * v * 0.5 }
                for q in intorno.riquadri where !intorno.chat {
                    let px = max(q.x0, min(q.x1, g.qx)), py = max(q.y0, min(q.y1, g.qy)), dx = g.qx - px, dy = g.qy - py
                    let dd = (dx * dx + dy * dy).squareRoot()
                    if dd < 0.01 {
                        // il centro è finito dentro la tab: esce dal suo lato libero (la alta in basso, la bassa a destra o in alto)
                        if q.y0 + q.y1 < 0 { g.qy = q.y1 + g.r + 6 } else if g.qx - q.x0 > q.x1 - g.qx { g.qx = q.x1 + g.r + 6 } else { g.qy = q.y0 - g.r - 6 }
                    } else if dd < g.r + 6 {
                        let u = (g.r + 6 - dd) / dd
                        g.qx += dx * u
                        g.qy += dy * u
                    }
                }
                g.qx = max(-B + g.r, min(B - g.r, g.qx))
                g.qy = max(FisicaCerchi.su + g.r, min(FisicaCerchi.giu - g.r, g.qy))
            }
        }
        for g in cerchi {
            let k = g.pinza != nil ? 1 : 1 - exp(-dt / 0.035)
            g.x += (g.qx - g.x) * k
            g.y += (g.qy - g.y) * k
        }
    }

    private func scegli(_ g: Cerchio, _ ora: Double) {
        let n = g.icone.count, passo = FisicaCerchi.due / Double(n)
        let j = ((Int((-g.giro / passo).rounded()) % n) + n) % n
        guard j != g.scelta else { return }
        g.scelta = j
        g.sceltaDa = ora
        scatto(ora)
        vibra()
    }

    // MARK: dove va ogni icona

    /// Dentro il suo cerchio.
    func nelCerchio(_ g: Cerchio, _ j: Int) -> Posto {
        let n = Double(g.icone.count), u = g.accensione[j], F = FisicaCerchi.self
        let a = F.cima + Double(j) / n * F.due + g.giro - 0.9 * (1 - F.lim(g.e))
        let rr = g.r * g.quota * (0.45 + 0.55 * F.frena(u * 1.3)), base = g.r / 88 * (g.icone.count == 6 ? 0.98 : 1.06)
        var h = 0.0
        if g.scelta >= 0, g.e >= 0.5 { h = exp(-pow(F.giro(Double(j) / n * F.due + g.giro) / (F.due / n * 0.5), 2)) }
        return Posto(x: g.x + rr * cos(a), y: g.y + rr * sin(a), scala: max(0.12, base * (1 + 0.55 * (1 - F.frena(u))) * (1 + 0.24 * h)), opaca: F.trema(u), luce: h)
    }

    /// L'icona `k`, con l'angolo della ruota e la lente di adesso: sull'anello, nel suo cerchio, o a metà strada.
    func posto(_ k: Int, angolo a: Double, lente s: Double) -> Posto {
        guard presenza.indices.contains(k) else { return Posto(x: FisicaCerchi.anello * cos(a), y: FisicaCerchi.anello * sin(a), scala: s, opaca: 1, luce: 0) }
        let F = FisicaCerchi.self, R = F.anello, w = F.lim(presenza[k])
        guard attiva else {
            guard w < 1 else { return Posto(x: R * cos(a), y: R * sin(a), scala: s, opaca: 1, luce: 0) }
            let spinta = sveglia ? sin(.pi * w) * 5 : 0, r = 128 + (R - 128) * w + spinta
            let g = 0.06 * sin(.pi * w) * (sveglia ? 1 : -1)
            return Posto(x: r * cos(a - g), y: r * sin(a - g), scala: s * (0.3 + 0.7 * w), opaca: w, luce: 0)
        }
        let (c, j) = casaDi[k], g = cerchi[c]
        var q = nelCerchio(g, j)
        let fuori = (1 - rientro) * (1 - ritiro), n = Double(g.icone.count)
        let d = abs(Double(j) - (n - 1) / 2) / n * 0.2, p = F.liscia((vista - 0.06 - d) / 0.6)
        let o = max(w, F.lim(vista / 0.1)) * (1 - F.lim((vista - 0.43 - d) / 0.16))
        if vista >= 0.999 || (o < 0.01 && q.opaca > 0) { q.opaca *= fuori; return q }
        let X0 = R * cos(a), Y0 = R * sin(a), dx = g.x - X0, dy = g.y - Y0, h = (dx * dx + dy * dy).squareRoot(), l = h == 0 ? 1 : h
        let sw = sin(.pi * p) * 13 * (Double(j) < (n - 1) / 2 ? 1 : -1)
        return Posto(x: X0 + dx * p - dy / l * sw, y: Y0 + dy * p + dx / l * sw, scala: F.fra(s, 0.34, p), opaca: o * fuori, luce: 0)
    }

    /// Quanto si vede una coordinata del reattore (000 · 090 · 180 · 270) quando le passa sopra un'icona o un cerchio.
    func libera(x X: Double, y Y: Double, giro: Double) -> Double {
        guard rientro < 0.5 else { return 1 }
        let F = FisicaCerchi.self
        func vicino(_ x: Double, _ y: Double) -> Double {
            let a = max(0, abs(x - X) - 15), b = max(0, abs(y - Y) - 7)
            return (a * a + b * b).squareRoot()
        }
        var m0 = 1.0, m = 1.0
        if vista < 1 {
            for k in angoli.indices {
                let p = posto(k, angolo: angoli[k] + giro, lente: 1), al = attiva ? (vista < 0.6 ? p.opaca : 0) : F.lim(presenza[k])
                guard al > 0.02 else { continue }
                let d = vicino(p.x, p.y)
                if d < 20 { m0 = min(m0, 1 - al * F.lim((20 - d) / 4)) }
            }
        }
        guard attiva else { return m0 }
        for g in cerchi { m = min(m, F.lim((vicino(g.x, g.y) - g.r + 2) / 8)) }
        return min(m0, 1 - (1 - m) * F.liscia((vista - 0.5) * 2) * (1 - ritiro))
    }

    // MARK: le dita

    /// Il cerchio sotto un punto (con `m` punti di margine).
    private func sotto(_ x: Double, _ y: Double, _ m: Double = 8) -> Cerchio? {
        guard attiva, vista >= 0.6, ritiro <= 0.5, rientro <= 0.5 else { return nil }
        var b: Cerchio?, v = Double.infinity
        for g in cerchi {
            let d = ((g.x - x) * (g.x - x) + (g.y - y) * (g.y - y)).squareRoot()
            if d < g.r + m, d / g.r < v { v = d / g.r; b = g }
        }
        return b
    }
    /// Nella prima vista: il gruppo del settore sotto le dita.
    private func settore(_ x: Double, _ y: Double) -> Cerchio? {
        guard (x * x + y * y).squareRoot() >= 78 else { return nil }
        let a = atan2(y, x)
        return cerchi.min { abs(FisicaCerchi.giro(a - $0.zona - intorno.giroRuota)) < abs(FisicaCerchi.giro(a - $1.zona - intorno.giroRuota)) }
    }

    /// Il punto è di un cerchio (lì non parte la tendina PROTOCOLLI, e il reattore sotto non prende il tocco).
    func prende(_ x: Double, _ y: Double) -> Bool { sotto(x, y, 6) != nil }

    /// Un dito si appoggia. Vero: è cominciato un pizzico (da qui in poi le dita sono dei cerchi).
    func dito(giu id: Int, _ x: Double, _ y: Double, _ ora: Double, mouse: Bool = false) -> Bool {
        guard avviata, !intorno.chat else { return false }
        if dita[id] != nil { _ = dito(su: id, ora, annullato: true) }          // un dito perso per strada: si lascia prima il suo pizzico
        let p = Dito(id: id, x: x, y: y, t: ora, cerchio: sotto(x, y, 12)), r = (x * x + y * y).squareRoot()
        if !attiva, r >= FisicaCerchi.anello - 26, r <= FisicaCerchi.anello + 44 {
            ditoAnello = true
            if !sveglia { volgi(true, ora, da: atan2(y, x)) }
        }
        var compagno: Dito?, dm = Double.infinity
        if !mouse {
            for q in dita.values where q.pinza == nil {
                if let a = q.cerchio, let b = p.cerchio, a !== b { continue }
                let d = ((p.x - q.x) * (p.x - q.x) + (p.y - q.y) * (p.y - q.y)).squareRoot()
                if d < 250, d < dm { compagno = q; dm = d }
            }
        }
        dita[id] = p
        if let m = compagno {
            let mx = (p.x + m.x) / 2, my = (p.y + m.y) / 2
            let g = vista > 0.6 ? (p.cerchio ?? m.cerchio ?? sotto(mx, my, 24)) : settore(mx, my)
            if let g, g.pinza != nil { return false }
            pizzica(p, m, g, dm, mx, my, ora)
            return true
        }
        if let g = p.cerchio, g.e > 0.6 {
            let d = ((x - g.x) * (x - g.x) + (y - g.y) * (y - g.y)).squareRoot()
            if d > g.r * 0.3 { p.angolo = atan2(y - g.y, x - g.x); g.molla = nil; p.campioni = [(t: ora, g: g.giro)] }
        }
        return false
    }

    private func pizzica(_ p: Dito, _ m: Dito, _ g: Cerchio?, _ dm: Double, _ mx: Double, _ my: Double, _ ora: Double) {
        for q in [p, m] { if let c = q.cerchio, c.dito == q.id { c.dito = nil }; q.angolo = nil; q.gira = false }
        entra(ora)
        pizzico = true
        vibra()
        let z = Pinza(a: p, b: m, cerchio: g, d0: max(24, dm), z0: vista + (g.map { FisicaCerchi.lim($0.e) } ?? 0), mx: mx, my: my, t: ora)
        p.pinza = z
        m.pinza = z
        pinze.append(z)
        metaVista = nil
        velVista = 0
        if let g { g.pinza = z; g.meta = nil; g.ve = 0 }
        tappa = Int(z.z0.rounded())
    }

    /// Un dito si muove. Vero: è dei cerchi (un pizzico, o la ruota dentro un cerchio).
    func dito(muove id: Int, _ x: Double, _ y: Double, _ ora: Double) -> Bool {
        guard let p = dita[id] else { return false }
        p.x = x
        p.y = y
        let F = FisicaCerchi.self
        if let z = p.pinza {
            let d = ((z.a.x - z.b.x) * (z.a.x - z.b.x) + (z.a.y - z.b.y) * (z.a.y - z.b.y)).squareRoot(), dt = max(0.004, ora - z.t)
            let u = z.z0 + (d - z.d0) / (z.z0 > 0.5 && d > z.d0 ? 66 : 84)
            let nz = FisicaCerchi.elastico(FisicaCerchi.fermata(z.cerchio != nil ? u : min(1.12, u)))
            z.vz += ((nz - z.z) / dt - z.vz) * (1 - exp(-dt / 0.032))
            z.t = ora
            z.z = nz
            let f = Int(max(0, min(2, nz)).rounded())
            if f != tappa { tappa = f; vibra(); scatto(ora) }
            vista = F.lim(nz)
            for g in cerchi where g !== z.cerchio && g.pinza == nil && vista < 0.98 && g.meta == 1 { apri(g, false, ora, muto: true) }
            if let g = z.cerchio {
                g.e = nz > 1 ? nz - 1 : min(0, nz - 1) * 0.12 * (vista > 0.9 ? 1 : 0)
                let k = F.liscia((nz - 0.7) / 0.5)
                g.dx = (z.dx + ((z.a.x + z.b.x) / 2 - z.mx) * 0.75) * k
                g.dy = (z.dy + ((z.a.y + z.b.y) / 2 - z.my) * 0.75) * k
            }
            return true
        }
        guard let a0 = p.angolo, !pizzico, let g = p.cerchio else { return false }
        var da0 = a0
        if !p.gira {
            guard ((p.x - p.x0) * (p.x - p.x0) + (p.y - p.y0) * (p.y - p.y0)).squareRoot() >= 6 else { return false }
            p.gira = true
            g.dito = id
            g.molla = nil
            da0 = atan2(p.y - g.y, p.x - g.x)
        }
        let a = atan2(p.y - g.y, p.x - g.x)
        g.giro += FisicaCerchi.giro(a - da0)
        p.angolo = a
        p.campioni.append((t: ora, g: g.giro))
        while p.campioni.count > 2, ora - p.campioni[0].t > 0.09 { p.campioni.removeFirst() }
        g.sceltaFino = ora + 3
        tieni = ora + 14
        scegli(g, ora)
        return true
    }

    /// Le fermate si sentono sotto le dita (un gradino di 0,07) e agli estremi il gesto tira come un elastico.
    private static func fermata(_ z: Double) -> Double { z > 1.07 ? z - 0.07 : z < 0.93 ? z + 0.07 : 1 }
    private static func elastico(_ z: Double) -> Double {
        z < 0 ? -0.1 * (1 - exp(z * 3)) : z > 2 ? 2 + 0.3 * (1 - exp((2 - z) * 1.8)) : z
    }

    /// Un dito si alza. `tocco`: era un tocco e basta (non si è mosso): cosa apre.
    func dito(su id: Int, _ ora: Double, annullato: Bool = false) -> Tocco {
        if ditoAnello { ditoAnello = false; svegliaFino = max(svegliaFino, ora + 2.6) }
        guard let p = dita.removeValue(forKey: id) else { return .niente }
        if let z = p.pinza { lascia(z, ora); return .consumato }
        if p.gira, let g = p.cerchio { lasciaRuota(p, g, ora); return .consumato }
        guard !annullato, attiva, !intorno.chat, ((p.x - p.x0) * (p.x - p.x0) + (p.y - p.y0) * (p.y - p.y0)).squareRoot() < 12 else { return .niente }
        return tocca(p.x, p.y, ora)
    }

    private func lascia(_ z: Pinza, _ ora: Double) {
        pinze.removeAll { $0 === z }
        z.a.pinza = nil
        z.b.pinza = nil
        if ora - z.t > 0.07 { z.vz = 0 }
        // lo slancio non salta mai una fermata: da aperto si torna ai cerchi, alle icone solo se le dita ci arrivano davvero
        let dopo = z.z + max(-6, min(6, z.vz)) * 0.13
        let m = z.z < 0.5 || (z.z < 1 && dopo < 0.5) ? 0 : (z.cerchio != nil && z.z > 1 && dopo > 1.42 ? 2 : 1)
        fermoFino = ora + 0.38
        if let g = z.cerchio {
            g.pinza = nil
            g.meta = m == 2 ? 0 : 1
            apri(g, m == 2, ora, muto: m != 2)
            g.ve = m == 2 ? max(-9, min(9, z.vz)) : max(-9, min(0, z.vz))
        }
        guard pinze.isEmpty else { return }
        velVista = m == 0 ? min(0, z.vz) : 0
        metaVista = m == 0 ? 0 : 1
        if m < 2, Int(z.z0.rounded()) != m { suona(m == 1 ? .ologramma : .tocco) }
        pizzicoFino = ora + 0.09
    }

    private func lasciaRuota(_ p: Dito, _ g: Cerchio, _ ora: Double) {
        let passo = FisicaCerchi.due / Double(g.icone.count)
        let a = p.campioni.first ?? (t: ora, g: g.giro), b = p.campioni.last ?? (t: ora, g: g.giro)
        let v = ora - b.t > 0.06 ? 0 : max(-14, min(14, (b.g - a.g) / max(0.016, b.t - a.t)))
        let meta = ((g.giro + v * 0.2) / passo).rounded() * passo
        g.dito = nil
        g.molla = (meta: meta, x0: g.giro - meta, v0: v, t0: ora)
        fermoFino = ora + 0.32
    }

    /// Icona = apre la sezione · cerchio chiuso = si apre · centro = apre la scelta della ruota, o chiude il cerchio · vuoto = chiude tutti ·
    /// nucleo = sempre del reattore.
    private func tocca(_ x: Double, _ y: Double, _ ora: Double) -> Tocco {
        guard !pizzico, ora >= fermoFino else { return .consumato }
        guard let g = sotto(x, y, 4) else {
            guard (x * x + y * y).squareRoot() >= 112 else { return .niente }
            if inMano { chiudiTutti(ora); suona(.tocco); return .consumato }
            return .niente
        }
        if g.e < 0.5 { apri(g, g.meta != 1, ora); return .consumato }
        let d = ((x - g.x) * (x - g.x) + (y - g.y) * (y - g.y)).squareRoot()
        if d < g.r * 0.34 {
            if g.scelta >= 0 { return .apri(g.icone[g.scelta]) }
            apri(g, false, ora)
            return .consumato
        }
        var b = -1, m = 26.0
        for (j, k) in g.icone.enumerated() {
            let p = nelCerchio(g, j), q = ((p.x - x) * (p.x - x) + (p.y - y) * (p.y - y)).squareRoot()
            if q < m { m = q; b = k }
        }
        return b >= 0 ? .apri(b) : .consumato
    }

    /// VoiceOver, e la voce: apre o chiude un cerchio per nome.
    func tocca(cerchio i: Int, _ ora: Double) {
        guard cerchi.indices.contains(i) else { return }
        apri(cerchi[i], cerchi[i].meta != 1, ora)
    }

    // MARK: il trackpad del Mac: il pizzico senza dita sullo schermo

    private var ruotino: (cerchio: Cerchio?, z: Double)?
    func trackpad(_ x: Double, _ y: Double, scala: Double, _ ora: Double) {
        guard avviata, !intorno.chat else { return }
        if ruotino == nil {
            entra(ora)
            let g = vista > 0.6 ? sotto(x, y, 20) : settore(x, y)
            ruotino = (cerchio: g, z: vista + (g.map { FisicaCerchi.lim($0.e) } ?? 0))
            metaVista = nil
            g?.meta = nil
        }
        guard let q = ruotino else { return }
        let z = max(0, min(q.cerchio != nil ? 2.05 : 1, q.z + (scala - 1) * 1.6))
        vista = FisicaCerchi.lim(z)
        q.cerchio?.e = max(0, z - 1)
    }
    func trackpadFine(_ ora: Double) {
        guard let q = ruotino else { return }
        ruotino = nil
        let z = vista + max(0, q.cerchio?.e ?? 0), m = z < 0.5 ? 0 : (q.cerchio != nil && z > 1.42 ? 2 : 1)
        if let g = q.cerchio { g.meta = m == 2 ? 0 : 1; apri(g, m == 2, ora, muto: m != 2) }
        metaVista = m == 0 ? 0 : 1
    }
}
