import Foundation

/// MARK XVI · LA SCALA DELLE ICONE (il signore, 23 dic 05:01; mockup «JARVIS Prove», 05:30: settori.js, legame.js).
/// Quattro gradini: IL REATTORE da solo (le icone dentro) › LE ICONE attorno › I CINQUE CERCHI › UN CERCHIO APERTO.
/// Un pizzico è un gradino, avanti o indietro, continuo sotto le dita; lasciato, si posa. Poi si resta lì finché non decide lui:
/// niente dito sull'anello, niente mouse, niente timer. Z = quanto si è saliti: −1 il reattore, 0 le icone, 1 i cerchi, 2 aperto.
/// Le icone escono e rientrano col TUFFO 2: una curva larga verso il cuore, a cascata dentro ogni gruppo.
/// Qui c'è solo il conto (posizioni, molle, dita, quando suona): niente disegno e niente UIKit, così si prova anche fuori
/// dall'iPhone. Le misure sono punti dal centro del reattore; i tempi secondi. Numeri identici al mockup.
final class FisicaCerchi {
    static let due = 2 * Double.pi
    static let cima = -Double.pi / 2
    /// Il raggio dell'anello delle icone.
    static let anello: Double = 160
    /// Quanto può scivolare il dito restando un tocco: 10 punti, come in iOS. Oltre, gira la ruota (dell'anello o di un cerchio).
    static let tocco: Double = 10
    /// Fin dove due dita sono un pizzico: 250 punti, o tutto lo schermo se si appoggiano quasi insieme (chi stringeva partendo con le dita larghe girava la
    /// ruota). Un dito fermo da un pezzo sul bordo (la mano che regge il telefono) non fa un pizzico con un tocco lontano.
    static func presa(_ dopo: Double) -> Double { dopo < 0.8 ? 440 : 250 }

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
        /// L'accensione di ogni icona (0 → 1) e il giro della sua ruota.
        var accensione: [Double]
        var giro: Double = 0
        /// Quando è partito il suo suono: le icone si accendono a tempo con lui (l'ultima finisce quando finisce il suono, 0,33 s).
        fileprivate var suonoDa: Double = -9
        fileprivate var ePrima: Double = 0
        /// L'icona in cima alla sua ruota (−1 nessuna), da quando, fino a quando resta.
        var scelta: Int = -1
        var sceltaDa: Double = 0
        var sceltaFino: Double = 0
        /// Da quando il nome si scrive, aperto (−1: non ancora).
        var nomeDa: Double = -1
        fileprivate var dx: Double = 0, dy: Double = 0
        fileprivate var molla: (meta: Double, x0: Double, v0: Double, t0: Double, casa: Bool)?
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
        /// È stato di un pizzico già finito: alzandosi, anche molto dopo l'altro (il pollice che resta giù), non tocca niente.
        var usato = false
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

    enum Passaggio { case icone, cerchi, aperto }

    fileprivate final class Pinza {
        let a: Dito, b: Dito
        let cerchio: Cerchio?
        let d0: Double, z0: Double, mx: Double, my: Double, dx: Double, dy: Double
        /// Da dove si parte si va al gradino prima o a quello dopo, mai due insieme.
        let gradini: (giu: Double, su: Double)
        var z: Double, vz: Double = 0, t: Double, u0: Double
        /// Il passaggio in cui sono le dita adesso (il suo suono parte una volta sola) e se ha già suonato.
        var dove: Passaggio?
        var suonato = false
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
            u0 = FisicaCerchi.sfermata(z0)
            gradini = FisicaCerchi.gradini(z0, cerchio != nil)
            dx = cerchio?.dx ?? 0
            dy = cerchio?.dy ?? 0
        }
    }

    struct Riquadro: Equatable { var x0: Double, y0: Double, x1: Double, y1: Double }

    /// Quello che c'è intorno: chi arriva non copre, chi c'era gli fa posto.
    struct Intorno {
        /// La chat con la tastiera è aperta: i cerchi rientrano nel reattore che vola.
        var chat = false
        /// JARVIS ascolta, pensa o parla (o c'è un avviso): il posto sotto il reattore è delle parole.
        var voce = false
        /// Le due tab aperte: il loro riquadro pieno (al loro posto e alla loro misura), dal centro del reattore; nil: chiusa.
        var alta: Riquadro?
        var bassa: Riquadro?
        /// La click wheel di sempre: il suo giro e se è viva.
        var giroRuota: Double = 0
        var ruotaViva = false
        /// Un dito sta girando la ruota grande.
        var giraAnello = false
        /// Mezza larghezza utile dello schermo.
        var mezzo: Double = 192
    }

    /// Un gesto, un suono, sempre uguale; al ritorno lo stesso al contrario (il signore, 23 dic 04:59).
    enum Suono { case scatto, tocco, iconeFuori, iconeDentro, cerchi, cerchiVia, apre, chiude }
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

    /// Arrivati ai cerchi: l'anello torna al suo posto (lo fa la click wheel).
    var arrivati: () -> Void = {}

    /// La vista: 0 le icone, 1 i cerchi (in mezzo, il passaggio), dove sta andando (nil: la tengono le dita).
    private(set) var vista: Double = 0
    private var velVista: Double = 0
    private(set) var metaVista: Double? = 0
    /// La seconda vista è in scena (anche solo a metà del passaggio).
    private(set) var attiva = false
    /// Quanto i cerchi sono rientrati nel reattore: per la chat, per la voce; quanto spazio chiedono le tab.
    private(set) var rientro: Double = 0
    private(set) var ritiro: Double = 0
    /// Quanto spazio chiedono le tab ai cerchi (0…1) e, al contrario, quanto le tab si fanno da parte: la alta sparisce, la bassa diventa piccola
    /// (`premeBassa`: un cerchio aperto) o sparisce come la alta (`viaBassa`: la ruota in mano).
    private var alta: Double = 0, bassa: Double = 0
    private var suAlta: Double = 0, suBassa: Double = 0, ruotaInMano: Double = 0
    private var eraAlta = false
    private(set) var premeAlta: Double = 0
    private(set) var premeBassa: Double = 0
    private(set) var viaBassa: Double = 0
    /// Un pizzico è in corso (o finito da un attimo): i tocchi non aprono niente.
    private(set) var pizzico = false
    private var fermoFino: Double = 0
    private var pizzicoFino: Double = 0
    private var dita: [Int: Dito] = [:]
    private var pinze: [Pinza] = []
    private var tappa = 0
    private var ultimoScatto: Double = 0

    /// LE ICONE: fuori (attorno al reattore) o dentro. Lo decide solo lui: qui non c'è nessun timer.
    private(set) var fuori = true
    /// Quanto è fuori ogni icona (0 nel cuore del reattore, 1 al suo posto).
    private(set) var presenza: [Double]
    private var daPresenza: [Double]
    private var voltaDa: Double = -9
    /// Le dita le tengono a metà strada fra il reattore e l'anello (0…1); nil: vanno da sole.
    private var presa: Double?
    /// L'AVVIO: ogni icona si accende al suo posto, sul suo click. Da quando; nil: non ancora.
    private var accesaDa: [Double?]
    /// Le icone si accendono una alla volta all'avvio: finché non ha finito, le dita non fanno niente.
    private(set) var avviata = true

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
        accesaDa = Array(repeating: nil, count: gruppi.count)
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
    /// Le fermate si sentono sotto le dita: attorno a ogni gradino 7 centesimi non muovono niente.
    fileprivate static func fermata(_ u: Double) -> Double { u < -0.07 ? u + 0.07 : u < 0.07 ? 0 : u < 0.93 ? (u - 0.07) / 0.86 : u < 1.07 ? 1 : u - 0.07 }
    fileprivate static func sfermata(_ z: Double) -> Double { z < -0.001 ? z - 0.07 : z < 0.001 ? 0 : z < 0.999 ? 0.07 + 0.86 * z : z < 1.001 ? 1 : z + 0.07 }
    fileprivate static func gradini(_ z0: Double, _ cerchio: Bool) -> (giu: Double, su: Double) {
        let q = z0.rounded()
        return (giu: max(-1, q - 1), su: q == 1 && !cerchio ? 1 : min(2, q + 1))
    }
    private func scatto(_ ora: Double) {
        guard ora - ultimoScatto > 0.038 else { return }
        ultimoScatto = ora
        suona(.scatto)
    }

    // MARK: comandi

    /// Il tasto VISTA: il gradino dopo. Dal reattore solo tornano le icone, dalle icone i cerchi, dai cerchi le icone.
    func cambiaVista(_ ora: Double) {
        if !attiva, !fuori { porta(fuori: true, ora); return }
        if metaVista == 1 || vista > 0.5 { mostraIcone(ora) } else { mostraCerchi(ora) }
    }

    // A voce (ComandoPalco) e col tasto VISTA: la stessa scala, gli stessi suoni delle dita.

    /// Un cerchio chiesto quando i cerchi non ci sono ancora: si apre appena sono arrivati, un gradino dopo l'altro.
    private var daAprire = -1
    /// «Solo il reattore» detto dai cerchi: tornate le icone, rientrano.
    private var poiDentro = false
    private func scorda() { daAprire = -1; poiDentro = false }

    func mostraIcone(_ ora: Double) {
        scorda()
        guard attiva else { porta(fuori: true, ora); return }
        guard metaVista != 0 else { return }
        vai(0, ora)
        suona(.cerchiVia)
    }

    func soloReattore(_ ora: Double) {
        scorda()
        guard attiva else { porta(fuori: false, ora); return }
        mostraIcone(ora)
        poiDentro = true
    }

    /// I cerchi; se ci sono già, quelli aperti si richiudono.
    func mostraCerchi(_ ora: Double) {
        scorda()
        guard avviata else { return }
        guard attiva, metaVista == 1 else { vai(1, ora); return }
        if inMano { chiudiTutti(ora); suona(.chiude) }
    }

    func apriCerchio(_ i: Int, _ ora: Double) {
        guard avviata, cerchi.indices.contains(i) else { return }
        scorda()
        if attiva, metaVista == 1, vista > 0.9 { apri(cerchi[i], true, ora); return }
        if metaVista != 1 || !attiva { vai(1, ora) }
        daAprire = i
    }

    /// Quel cerchio si chiude; senza dire quale, un gradino indietro. Falso: non c'era niente da chiudere.
    func chiudiCerchio(_ i: Int?, _ ora: Double) -> Bool {
        guard let i else { return indietro(ora) }
        guard attiva, cerchi.indices.contains(i), cerchi[i].meta == 1 else { return false }
        scorda()
        apri(cerchi[i], false, ora)
        return true
    }

    /// Un gradino indietro: dal cerchio aperto ai cerchi, dai cerchi alle icone. Dalle icone no: quelle si nascondono solo se lo dice lui.
    func indietro(_ ora: Double) -> Bool {
        guard attiva, metaVista != 0 else { return false }
        if cerchi.contains(where: { $0.meta == 1 }) { scorda(); chiudiTutti(ora); suona(.chiude) } else { mostraIcone(ora) }
        return true
    }

    /// Dove porta il tasto VISTA (0 i cerchi, 1 le icone): il suo disegno.
    var disegnoVista: Double { attiva ? FisicaCerchi.liscia(vista) : 1 - (presenza.first ?? 1) }

    /// Le icone fuori o dentro (il tasto, la voce, VoiceOver).
    func porta(fuori su: Bool, _ ora: Double, muto: Bool = false) {
        guard !attiva, avviata, su != fuori else { return }
        volgi(su, ora, muto: muto)
    }

    func vai(_ v: Double, _ ora: Double, muto: Bool = false) {
        if v == 1 {
            entra(ora)
            metaVista = 1
            if !muto { suona(.cerchi) }
        } else {
            chiudiTutti(ora)
            guard attiva else { return }
            metaVista = 0
        }
    }

    /// Una sezione si apre, si scrive…: i cerchi aperti si richiudono (la vista resta).
    func chiudiTutti(_ ora: Double) {
        for g in cerchi where g.meta != nil { apri(g, false, ora, muto: true) }
    }

    /// Un cerchio aperto (o le dita su un cerchio): le tab si ripiegano nel filo.
    var inMano: Bool { attiva && cerchi.contains { $0.meta == 1 || $0.meta == nil || $0.e > 0.3 } }
    /// Un dito sta girando la ruota dentro un cerchio.
    var gira: Bool { attiva && cerchi.contains { $0.dito != nil } }
    /// Le icone sono attorno al reattore: l'anello si può girare e toccare.
    var anelloPronto: Bool { !attiva && fuori && avviata && presa == nil }

    private func apri(_ g: Cerchio, _ si: Bool, _ ora: Double, muto: Bool = false) {
        guard si != (g.meta == 1) else { return }
        g.meta = si ? 1 : 0
        if si { if g.e < 0.03 { g.suonoDa = ora } } else { g.scelta = -1 }
        if !muto { suona(si ? .apre : .chiude) }
    }

    private func entra(_ ora: Double) {
        guard !attiva else { return }
        attiva = true
        presa = nil
        daPresenza = presenza
        voltaDa = ora
    }

    /// Finito il ritorno: le icone sono di nuovo attorno al reattore, e lì restano.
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
        fuori = true
        voltaDa = ora - 9
    }

    /// Una sezione copre tutto e il tempo si ferma: ogni cosa va subito dove stava andando, i cerchi aperti chiusi.
    func posa(_ ora: Double) {
        for id in Array(dita.keys) { _ = dito(su: id, ora, annullato: true) }
        presa = nil
        for g in cerchi {
            g.meta = 0
            g.e = 0
            g.ve = 0
            g.ePrima = 0
            g.giro = 0
            g.molla = nil
            g.scelta = -1
            g.nomeDa = -1
            for j in g.accensione.indices { g.accensione[j] = 0 }
        }
        if attiva { if metaVista == 0 { esci(ora); if poiDentro { fuori = false } } else { vista = 1; metaVista = 1; velVista = 0 } }
        scorda()
        if !attiva, avviata { for k in presenza.indices { presenza[k] = fuori ? 1 : 0 }; daPresenza = presenza }
        ruotaInMano = 0
        premeAlta = 0
        premeBassa = 0
        viaBassa = 0
    }

    /// Senza passaggio (l'app si chiude in sottofondo, la chat si ripulisce…).
    func subito(_ ora: Double) { dita = [:]; pinze = []; pizzico = false; scorda(); if attiva { esci(ora) } }

    // MARK: le icone fuori e dentro (TUFFO 2)

    private static let cascata = 0.11, tuffo = 0.42 * 0.82, rientra = 0.34 * 0.82
    /// Quanto dura l'uscita e quanto il rientro: i due suoni sono lunghi così.
    static let durataFuori = cascata + tuffo, durataDentro = cascata * 0.8 + rientra

    /// La cascata: dentro ogni gruppo un'icona dopo l'altra.
    private func ritardo(_ k: Int) -> Double {
        let (c, j) = casaDi[k]
        return FisicaCerchi.cascata * Double(j) / Double(max(1, cerchi[c].icone.count - 1))
    }

    private func volgi(_ su: Bool, _ ora: Double, muto: Bool = false) {
        fuori = su
        daPresenza = presenza
        voltaDa = ora
        if !muto { suona(su ? .iconeFuori : .iconeDentro) }
    }

    /// L'avvio ricomincia: tutto spento, le icone aspettano il loro click.
    func azzeraAvvio(_ ora: Double) {
        subito(ora)
        avviata = false
        fuori = true
        presa = nil
        for k in presenza.indices { presenza[k] = 0; accesaDa[k] = nil }
    }
    /// Il click dell'icona `k`.
    func accendi(_ k: Int, _ ora: Double) { if !avviata, accesaDa.indices.contains(k), accesaDa[k] == nil { accesaDa[k] = ora } }
    /// Avvio finito (o saltato): tutte al loro posto.
    func avvioFinito() {
        for k in presenza.indices { presenza[k] = 1; accesaDa[k] = nil }
        daPresenza = presenza
        fuori = true
        avviata = true
    }

    private func passoIcone(_ ora: Double) -> Bool {
        var muove = false
        func metti(_ k: Int, _ v: Double) { if abs(v - presenza[k]) > 0.0005 || (v != presenza[k] && (v == 0 || v == 1)) { presenza[k] = v; muove = true } }
        if !avviata {
            var tutte = true
            for k in presenza.indices {
                metti(k, accesaDa[k].map { FisicaCerchi.lim((ora - $0 + 0.02) / 0.17) } ?? 0)
                if presenza[k] < 1 { tutte = false }
            }
            if tutte { avvioFinito(); muove = true }
            return muove
        }
        if attiva {                                                  // nei cerchi l'anello si spegne: il posto delle icone lo dà il loro cerchio
            for k in presenza.indices { metti(k, daPresenza[k] * (1 - FisicaCerchi.lim((ora - voltaDa) / 0.3))) }
            return muove
        }
        if let q = presa {
            for k in presenza.indices { metti(k, FisicaCerchi.lim((q * (FisicaCerchi.cascata + 0.42) - ritardo(k)) / 0.42)) }
            return muove
        }
        let s = ora - voltaDa, meta: Double = fuori ? 1 : 0
        for k in presenza.indices {
            let p = fuori ? (s - ritardo(k)) / FisicaCerchi.tuffo : (s - (FisicaCerchi.cascata - ritardo(k)) * 0.8) / FisicaCerchi.rientra
            metti(k, p >= 1 ? meta : daPresenza[k] + (meta - daPresenza[k]) * FisicaCerchi.lim(p))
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
        var muove = passoIcone(ora)
        if passoTab(dt, ora) { muove = true }
        if pizzico, pinze.isEmpty, ora > pizzicoFino { pizzico = false }
        guard attiva else { return muove }
        let prima = impronta
        let r0 = ritiro
        rientro = FisicaCerchi.piano(rientro, intorno.chat ? 1 : 0, intorno.chat ? 0.06 : 0.09, dt)
        let parole = intorno.voce && !inMano && dita.isEmpty && !intorno.chat
        ritiro = FisicaCerchi.piano(ritiro, parole ? 1 : 0, parole ? 0.1 : 0.14, dt)
        if intorno.chat { chiudiTutti(ora) }
        if let m = metaVista { FisicaCerchi.verso(&vista, &velVista, m, 16, 1, dt) }
        if metaVista == 0, vista <= 0.002 {
            esci(ora)
            if poiDentro { poiDentro = false; volgi(false, ora) }
            return true
        }
        if daAprire >= 0, metaVista == 1, vista > 0.96, !intorno.chat {
            let i = daAprire
            daAprire = -1
            apri(cerchi[i], true, ora)
        }
        if vista == 1, intorno.giroRuota != 0 { arrivati() }
        for g in cerchi {
            if let m = g.meta { FisicaCerchi.verso(&g.e, &g.ve, m, m == 1 ? 17 : 20, m == 1 ? 0.9 : 1, dt) }
            // il suono parte col cerchio e suona sempre uguale; le icone si accendono a tempo con lui, una dopo l'altra
            if g.ePrima < 0.03, g.e >= 0.03, g.meta != 0, ora - g.suonoDa > 0.45 { g.suonoDa = ora; suona(.apre) }
            g.ePrima = g.e
            let passo = 0.2 / Double(max(1, g.icone.count - 1))
            for j in g.accensione.indices {
                let su = g.meta == 0 ? g.e > 0.7 : g.e >= 0.1 + 0.045 * Double(j) && ora - g.suonoDa >= passo * Double(j)
                g.accensione[j] = su ? min(1, g.accensione[j] + dt / 0.13) : max(0, g.accensione[j] - dt / 0.12)
            }
            if g.e > 0.55, g.nomeDa < 0 { g.nomeDa = ora }
            if g.e < 0.4 { g.nomeDa = -1 }
            if let m = g.molla {
                let w = 11.0, s = ora - m.t0, x = (m.x0 + (m.v0 + w * m.x0) * s) * exp(-w * s)
                g.giro = m.meta + x
                if abs(x) < 0.001 && s > 0.15 { g.giro = m.casa ? 0 : m.meta; g.molla = nil }
                if !m.casa { g.sceltaFino = ora + 3; scegli(g, ora) }
            }
            if g.scelta >= 0, g.dito == nil, g.molla == nil, ora > g.sceltaFino {
                // come la ruota grande: 3 secondi, poi torna da sola al suo posto e al centro torna il gruppo
                g.scelta = -1
                g.sceltaDa = ora
                muove = true
                let m = (g.giro / FisicaCerchi.due).rounded() * FisicaCerchi.due
                if abs(g.giro - m) > 0.0005 { g.molla = (meta: m, x0: g.giro - m, v0: 0, t0: ora, casa: true) } else { g.giro = 0 }
            }
            if g.e < 0.1 { g.giro = 0; g.molla = nil }
        }
        sistema(dt)
        if r0 != ritiro || prima != impronta { muove = true }
        return muove
    }

    // MARK: le tab (la logica del signore, 23 dic 05:18: «dinamica, ma anche intelligente e bella»)
    // Un cerchio aperto disturba solo la tab che toccherebbe davvero. PERCEPTION: la alta sparisce e, chiuso, riappare dov'era.
    // BIOMETRICS e INTELLIGENCE: la bassa diventa piccola, poi torna. La ruota in mano: spariscono tutte e due, insieme, e insieme riappaiono
    // (28 dic, 03:33: «lo stesso comportamento di quella alta… non facciamola diventare piccola»; prima la bassa diventava piccola). Tutto il
    // resto non le muove. La tab segue l'apertura del cerchio punto per punto, anche sotto le dita. Chi arriva dopo vince.

    private func toccano(_ q: Riquadro?) -> [Cerchio] {
        guard let q, attiva, q.y1 - q.y0 > 8 else { return [] }
        let r = FisicaCerchi.leggi(FisicaCerchi.aperti, max(1, cerchi.reduce(0) { $0 + FisicaCerchi.lim($1.e) })) - 7
        return cerchi.filter { g in
            guard g.e >= 0.05 else { return false }
            let dx = max(q.x0 - g.casa.x, 0, g.casa.x - q.x1), dy = max(q.y0 - g.casa.y, 0, g.casa.y - q.y1)
            return dx * dx + dy * dy < r * r
        }
    }
    private func tocca(_ q: Riquadro?) -> Double { toccano(q).reduce(0) { max($0, FisicaCerchi.liscia(($1.e - 0.05) / 0.5)) } }

    private func passoTab(_ dt: Double, _ ora: Double) -> Bool {
        let F = FisicaCerchi.self, prima = (suAlta, suBassa, premeAlta, premeBassa, viaBassa), sta = !intorno.chat
        let a = sta ? intorno.alta : nil, b = sta ? intorno.bassa : nil
        if (a != nil) != eraAlta {
            eraAlta = a != nil
            if a != nil { for g in toccano(a) where g.e > 0.3 && g.meta != nil { apri(g, false, ora) } }      // chiamata con PERCEPTION aperto: si chiude lui
        }
        suAlta = F.piano(suAlta, a != nil ? 1 : 0, a != nil ? 0.062 : 0.045, dt)
        suBassa = F.piano(suBassa, b != nil ? 1 : 0, b != nil ? 0.062 : 0.045, dt)
        ruotaInMano = F.piano(ruotaInMano, intorno.ruotaViva && sta ? 1 : 0, 0.045, dt)
        premeAlta = a != nil ? max(tocca(a), ruotaInMano) : 0
        premeBassa = b != nil ? tocca(b) : 0
        viaBassa = b != nil ? ruotaInMano : 0
        alta = suAlta * (1 - premeAlta)
        bassa = suBassa * (1 - max(premeBassa, viaBassa))
        return prima != (suAlta, suBassa, premeAlta, premeBassa, viaBassa)
    }

    /// Un numero solo che cambia se si muove qualcosa.
    private var impronta: Double {
        var s = vista * 1000 + rientro * 777 + ritiro * 333
        for (i, g) in cerchi.enumerated() {
            s += (g.x * 1.31 + g.y * 2.17 + g.r * 3.7 + g.e * 911 + g.giro * 131) * Double(i + 1)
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
            return avviata && presa == nil && !intorno.ruotaViva && ruotaInMano == 0 && presenza.allSatisfy { $0 == (fuori ? 1 : 0) }
                && (suAlta == 0 || suAlta == 1) && (suBassa == 0 || suBassa == 1)
        }
        return ferma && cerchi.allSatisfy { $0.meta == 0 && $0.scelta < 0 && $0.accensione.allSatisfy { $0 == 0 } }
            && (rientro == 0 || rientro == 1) && (ritiro == 0 || ritiro == 1)
            && cerchi.allSatisfy { abs($0.x - $0.qx) < 0.02 && abs($0.y - $0.qy) < 0.02 }
    }

    /// Che cosa si sta muovendo, per la misura dei fotogrammi persi; nil: niente, o solo il respiro delle icone.
    var scena: String? {
        guard avviata else { return nil }
        guard attiva else { return presenza.contains { $0 > 0 && $0 < 1 } ? "palco-icone" : nil }
        if cerchi.contains(where: { $0.meta == nil || $0.meta != $0.e }) { return "palco-cerchio" }
        if vista > 0 && vista < 1 { return "palco-cerchi" }
        return cerchi.contains { $0.dito != nil || $0.molla != nil } ? "palco-ruota" : nil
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
        var riquadri: [Riquadro] = []
        if let q = intorno.alta, alta > 0.4 { riquadri.append(q) }
        if let q = intorno.bassa, bassa > 0.4 { riquadri.append(q) }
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
                for q in riquadri where !intorno.chat {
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
        let a = F.cima + Double(j) / n * F.due + g.giro - 0.7 * (1 - F.lim(g.e))
        let rr = g.r * g.quota * (0.28 + 0.72 * F.frena(u)), base = g.r / 88 * (g.icone.count == 6 ? 0.98 : 1.06)
        var h = 0.0
        if g.scelta >= 0, g.e >= 0.5 { h = exp(-pow(F.giro(Double(j) / n * F.due + g.giro) / (F.due / n * 0.5), 2)) }
        return Posto(x: g.x + rr * cos(a), y: g.y + rr * sin(a), scala: max(0.12, base * (0.4 + 0.6 * F.frena(u)) * (1 + 0.24 * h)), opaca: F.liscia(u * 1.25), luce: h)
    }

    /// Il TUFFO 2: quanto manca al posto, al quadrato (parte piano dall'anello, accelera verso il cuore).
    static func scia(_ w: Double) -> Double { (1 - w) * (1 - w) }

    /// L'icona `k`, con l'angolo della ruota e la lente di adesso: sull'anello, nel suo cerchio, o a metà strada.
    func posto(_ k: Int, angolo a: Double, lente s: Double) -> Posto {
        guard presenza.indices.contains(k) else { return Posto(x: FisicaCerchi.anello * cos(a), y: FisicaCerchi.anello * sin(a), scala: s, opaca: 1, luce: 0) }
        let F = FisicaCerchi.self, R = F.anello, w = F.lim(presenza[k])
        guard attiva else {
            guard w < 1 else { return Posto(x: R * cos(a), y: R * sin(a), scala: s, opaca: 1, luce: 0) }
            if !avviata {                                            // l'avvio: si accende dov'è, un filo più grande e più chiara, e si posa
                return Posto(x: R * cos(a), y: R * sin(a), scala: s * (1 + 0.09 * (1 - F.frena(w))), opaca: F.liscia(w * 2.2), luce: 0.75 * (1 - F.liscia(w)))
            }
            let q = F.scia(w)
            return Posto(x: (R - (R - 32) * q) * cos(a + 1.9 * pow(q, 1.35)), y: (R - (R - 32) * q) * sin(a + 1.9 * pow(q, 1.35)),
                         scala: s * (1 - 0.84 * q), opaca: 1 - F.liscia((q - 0.5) / 0.42), luce: 0)
        }
        if let v = viaggio(k, angolo: a, lente: s) { return v }
        let (c, j) = casaDi[k]
        var q = nelCerchio(cerchi[c], j)
        q.opaca *= (1 - rientro) * (1 - ritiro)
        return q
    }

    /// Solo a metà strada fra l'anello e il suo cerchio (nil: è già di uno dei due).
    func viaggio(_ k: Int, angolo a: Double, lente s: Double) -> Posto? {
        guard attiva, vista < 0.999, casaDi.indices.contains(k) else { return nil }
        let F = FisicaCerchi.self, R = F.anello, (c, j) = casaDi[k], g = cerchi[c]
        let n = Double(g.icone.count), d = abs(Double(j) - (n - 1) / 2) / n * 0.2, p = F.liscia((vista - 0.06 - d) / 0.6)
        let o = max(F.lim(presenza[k]), F.lim(vista / 0.1)) * (1 - F.lim((vista - 0.43 - d) / 0.16))
        guard o >= 0.01 else { return nil }
        let X0 = R * cos(a), Y0 = R * sin(a), dx = g.x - X0, dy = g.y - Y0, h = (dx * dx + dy * dy).squareRoot(), l = h == 0 ? 1 : h
        let sw = sin(.pi * p) * 13 * (Double(j) < (n - 1) / 2 ? 1 : -1)
        return Posto(x: X0 + dx * p - dy / l * sw, y: Y0 + dy * p + dx / l * sw, scala: F.fra(s, 0.34, p), opaca: o * (1 - rientro) * (1 - ritiro), luce: 0)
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
    /// Le dita partono larghe attorno a un cerchio aperto: è lui, anche se un dito è finito sul vicino.
    private func inMezzo(_ a: Dito, _ b: Dito) -> Cerchio? {
        let x = (a.x + b.x) / 2, y = (a.y + b.y) / 2
        return cerchi.first { $0.e > 0.5 && (($0.x - x) * ($0.x - x) + ($0.y - y) * ($0.y - y)).squareRoot() < $0.r * 0.8 }
    }

    /// Il punto è di un cerchio (lì non parte la tendina PROTOCOLLI, e il reattore sotto non prende il tocco).
    func prende(_ x: Double, _ y: Double) -> Bool { sotto(x, y, 6) != nil }

    /// Un dito si appoggia. Vero: è cominciato un pizzico (da qui in poi le dita sono dei cerchi).
    func dito(giu id: Int, _ x: Double, _ y: Double, _ ora: Double, mouse: Bool = false) -> Bool {
        guard avviata, !intorno.chat else { return false }
        scorda()                                                               // le dita decidono: quello che aspettava non parte più
        if dita[id] != nil { _ = dito(su: id, ora, annullato: true) }          // un dito perso per strada: si lascia prima il suo pizzico
        let p = Dito(id: id, x: x, y: y, t: ora, cerchio: sotto(x, y, 12))
        var compagno: Dito?, dm = Double.infinity
        if !mouse {
            for q in dita.values where q.pinza == nil {
                if let a = q.cerchio, let b = p.cerchio, a !== b, inMezzo(p, q) == nil { continue }
                if intorno.giraAnello, ora - q.t > 0.22 { continue }          // sta girando la ruota: un dito in più non è un pizzico
                let d = ((p.x - q.x) * (p.x - q.x) + (p.y - q.y) * (p.y - q.y)).squareRoot()
                if d < FisicaCerchi.presa(ora - q.t), d < dm { compagno = q; dm = d }
            }
        }
        dita[id] = p
        if let m = compagno {
            let mx = (p.x + m.x) / 2, my = (p.y + m.y) / 2
            let g = vista > 0.6 ? (inMezzo(p, m) ?? p.cerchio ?? m.cerchio ?? sotto(mx, my, 24)) : nil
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

    /// Il gradino di adesso (coi decimali, se qualcosa si sta ancora muovendo).
    private func quota(_ g: Cerchio?) -> Double {
        if attiva { return vista + (g.map { FisicaCerchi.lim($0.e) } ?? 0) }
        return fuori ? 0 : -1
    }

    /// Il suono sta nel passaggio, appena le dita lo cominciano, non alla fine: in su il suo, in giù lo stesso al contrario.
    private func passaggio(_ z: Pinza, _ nz: Double) {
        let q: Passaggio? = nz > -0.92 && nz < -0.08 ? .icone : nz > 0.08 && nz < 0.92 ? .cerchi : nz > 1.08 && nz < 1.92 ? .aperto : nil
        if let q, q != z.dove {
            let su = nz > z.z
            switch q {
            case .icone: suona(su ? .iconeFuori : .iconeDentro)
            case .cerchi: suona(su ? .cerchi : .cerchiVia)
            case .aperto: if !su { suona(.chiude) }                   // aprendo, il suono parte col cerchio (passo)
            }
            z.suonato = true
        }
        z.dove = q
    }

    /// Le dita portano la scena al punto `nz` della scala.
    private func porta(_ nz: Double, _ cerchio: Cerchio?, _ ora: Double) {
        if nz > 0.004 {
            if !attiva { fuori = true; entra(ora); metaVista = nil; velVista = 0 }
            vista = FisicaCerchi.lim(nz)
            for g in cerchi where g !== cerchio && g.pinza == nil && vista < 0.98 && g.meta == 1 { apri(g, false, ora, muto: true) }
            if let g = cerchio { g.e = nz > 1 ? nz - 1 : min(0, nz - 1) * 0.12 * (vista > 0.9 ? 1 : 0) }
        } else {
            if attiva { esci(ora) }
            presa = 1 + max(-1, nz)
        }
    }

    private func pizzica(_ p: Dito, _ m: Dito, _ g: Cerchio?, _ dm: Double, _ mx: Double, _ my: Double, _ ora: Double) {
        for q in [p, m] { if let c = q.cerchio, c.dito == q.id { c.dito = nil }; q.angolo = nil; q.gira = false }
        pizzico = true
        vibra()
        let z = Pinza(a: p, b: m, cerchio: g, d0: max(24, dm), z0: quota(g), mx: mx, my: my, t: ora)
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
            // un pizzico, un gradino: oltre, le dita girano a vuoto e tornando indietro riprendono subito
            let u = z.u0 + (d - z.d0) / (z.z0 > 0.5 && d > z.d0 ? 66 : 84)
            let uc = max(F.sfermata(z.gradini.giu), min(F.sfermata(z.gradini.su), u)), nz = max(z.gradini.giu, min(z.gradini.su, F.fermata(uc)))
            z.u0 += uc - u
            z.vz += ((nz - z.z) / dt - z.vz) * (1 - exp(-dt / 0.032))
            passaggio(z, nz)
            z.t = ora
            z.z = nz
            let f = Int(nz.rounded())
            if f != tappa { tappa = f; vibra() }
            porta(nz, z.cerchio, ora)
            if let g = z.cerchio {
                let k = F.liscia((nz - 0.7) / 0.5)
                g.dx = (z.dx + ((z.a.x + z.b.x) / 2 - z.mx) * 0.75) * k
                g.dy = (z.dy + ((z.a.y + z.b.y) / 2 - z.my) * 0.75) * k
            }
            return true
        }
        // due dita su due cerchi diversi sono due cose separate (due mani, due cerchi); ma se si avvicinano è un pizzico che stringe, e si torna alle icone
        if !pizzico, !p.gira, !p.usato, dita.count == 2, let a = p.cerchio, let q = dita.values.first(where: { $0 !== p }), !q.gira, !q.usato, let b = q.cerchio, a !== b {
            let prima = ((p.x0 - q.x0) * (p.x0 - q.x0) + (p.y0 - q.y0) * (p.y0 - q.y0)).squareRoot(), d = ((p.x - q.x) * (p.x - q.x) + (p.y - q.y) * (p.y - q.y)).squareRoot()
            if prima - d >= 14 { pizzica(p, q, nil, d, (p.x + q.x) / 2, (p.y + q.y) / 2, ora); return true }
        }
        guard let a0 = p.angolo, !pizzico, let g = p.cerchio else { return false }
        var da0 = a0
        if !p.gira {
            guard ((p.x - p.x0) * (p.x - p.x0) + (p.y - p.y0) * (p.y - p.y0)).squareRoot() >= FisicaCerchi.tocco else { return false }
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
        scegli(g, ora)
        return true
    }

    /// Un dito si alza. `tocco`: era un tocco e basta (non si è mosso): cosa apre.
    func dito(su id: Int, _ ora: Double, annullato: Bool = false) -> Tocco {
        guard let p = dita.removeValue(forKey: id) else { return .niente }
        if let z = p.pinza { lascia(z, ora); return .consumato }
        if p.usato { return .consumato }
        if p.gira, let g = p.cerchio { lasciaRuota(p, g, ora); return .consumato }
        guard !annullato, attiva, !intorno.chat, ((p.x - p.x0) * (p.x - p.x0) + (p.y - p.y0) * (p.y - p.y0)).squareRoot() < 12 else { return .niente }
        return tocca(p.x, p.y, ora)
    }

    private func lascia(_ z: Pinza, _ ora: Double) {
        pinze.removeAll { $0 === z }
        z.a.pinza = nil
        z.b.pinza = nil
        z.a.usato = true
        z.b.usato = true
        if ora - z.t > 0.07 { z.vz = 0 }
        let dopo = z.z + max(-6, min(6, z.vz)) * 0.18, r = z.z0.rounded()
        let m = Int(dopo > r + 0.3 ? z.gradini.su : dopo < r - 0.3 ? z.gradini.giu : r)
        fermoFino = ora + 0.1                                        // il dito che resta è già segnato (`usato`): un tocco nuovo vale subito (prima 0,38)
        if let g = z.cerchio, attiva {
            g.pinza = nil
            g.meta = m == 2 ? 0 : 1
            apri(g, m == 2, ora, muto: true)                         // il suono è già partito col movimento
            g.ve = m == 2 ? max(-9, min(9, z.vz)) : max(-9, min(0, z.vz))
        }
        z.cerchio?.pinza = nil
        guard pinze.isEmpty else { return }
        if attiva {
            velVista = m <= 0 ? min(0, z.vz) : 0
            metaVista = m > 0 ? 1 : 0
        } else {
            posaIcone(m >= 0, ora)
        }
        if !z.suonato, Int(r) != m { suona(m == -1 ? .iconeDentro : m == 0 && r < 0 ? .iconeFuori : r > 1.5 ? .chiude : m > Int(r) ? .cerchi : .cerchiVia) }
        pizzicoFino = ora + 0.09
    }

    /// Lasciate a metà strada: finiscono da sole, da dove sono, senza salti.
    private func posaIcone(_ su: Bool, _ ora: Double) {
        guard presa != nil || su != fuori else { return }
        presa = nil
        fuori = su
        daPresenza = presenza
        let m = presenza.reduce(0, +) / Double(max(1, presenza.count))
        voltaDa = ora - (su ? m : 1 - m) * 0.2
    }

    private func lasciaRuota(_ p: Dito, _ g: Cerchio, _ ora: Double) {
        let passo = FisicaCerchi.due / Double(g.icone.count)
        let a = p.campioni.first ?? (t: ora, g: g.giro), b = p.campioni.last ?? (t: ora, g: g.giro)
        let v = ora - b.t > 0.06 ? 0 : max(-14, min(14, (b.g - a.g) / max(0.016, b.t - a.t)))
        let meta = ((g.giro + v * 0.2) / passo).rounded() * passo
        g.dito = nil
        g.molla = (meta: meta, x0: g.giro - meta, v0: v, t0: ora, casa: false)
        fermoFino = ora + 0.32
    }

    /// Icona = apre la sezione · cerchio chiuso = si apre · centro = apre la scelta della ruota, o chiude il cerchio · vuoto = chiude tutti ·
    /// nucleo = sempre del reattore.
    private func tocca(_ x: Double, _ y: Double, _ ora: Double) -> Tocco {
        guard !pizzico, ora >= fermoFino else { return .consumato }
        guard let g = sotto(x, y, 4) else {
            guard (x * x + y * y).squareRoot() >= 112 else { return .niente }
            if inMano { chiudiTutti(ora); suona(.chiude); return .consumato }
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

    private var ruotino: Pinza?
    func trackpad(_ x: Double, _ y: Double, scala: Double, _ ora: Double) {
        guard avviata, !intorno.chat else { return }
        if ruotino == nil {
            let d = Dito(id: -1, x: x, y: y, t: ora, cerchio: nil), g = vista > 0.6 ? sotto(x, y, 20) : nil
            ruotino = Pinza(a: d, b: d, cerchio: g, d0: 1, z0: quota(g), mx: x, my: y, t: ora)
            if attiva { metaVista = nil; velVista = 0 }
            g?.meta = nil
        }
        guard let z = ruotino else { return }
        let F = FisicaCerchi.self, uc = max(F.sfermata(z.gradini.giu), min(F.sfermata(z.gradini.su), z.u0 + (scala - 1) * 1.6))
        let nz = max(z.gradini.giu, min(z.gradini.su, F.fermata(uc)))
        passaggio(z, nz)
        z.z = nz
        z.t = ora
        porta(nz, z.cerchio, ora)
    }
    func trackpadFine(_ ora: Double) {
        guard let z = ruotino else { return }
        ruotino = nil
        lascia(z, ora)
        pizzico = false
    }
}
