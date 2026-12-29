import Foundation

// MARK: - CIELO · i conti (29 dic 2026)
// Dove sta ogni astro adesso, quando sorge e tramonta, quando passa la Stazione spaziale, cosa succede nelle prossime notti. Tutto sul
// telefono e senza rete: i conti di Sole, Luna e pianeti li fa Astronomy Engine di Don Cross (astronomy.c, MIT), quelli dei satelliti
// SGP4 (Orbita, qui sotto). È lo stesso motore del mockup, frase per frase: le prove li confrontano (.github/prove/ProvaCielo.swift).
// Niente schermo qui dentro: solo numeri e parole, su un filo a parte (actor), così il disegno non aspetta mai.

typealias V3 = SIMD3<Double>

nonisolated extension SIMD3 where Scalar == Double {
    func scalare(_ b: V3) -> Double { x * b.x + y * b.y + z * b.z }
    var lungo: Double { (x * x + y * y + z * z).squareRoot() }
    var unitario: V3 { let l = lungo; return l > 0 ? self / l : self }
}

/// Sole, Luna e pianeti. Gli ultimi due a occhio nudo non si vedono: hanno nome e cerchio solo se si cercano.
nonisolated enum Pianeta: Int, CaseIterable, Sendable {
    case sole, mercurio, venere, luna, marte, giove, saturno, urano, nettuno

    var corpo: astro_body_t {
        switch self {
        case .sole: return BODY_SUN
        case .mercurio: return BODY_MERCURY
        case .venere: return BODY_VENUS
        case .luna: return BODY_MOON
        case .marte: return BODY_MARS
        case .giove: return BODY_JUPITER
        case .saturno: return BODY_SATURN
        case .urano: return BODY_URANUS
        case .nettuno: return BODY_NEPTUNE
        }
    }
    var chiave: String { ["Sun", "Mercury", "Venus", "Moon", "Mars", "Jupiter", "Saturn", "Uranus", "Neptune"][rawValue] }
    var invisibile: Bool { self == .urano || self == .nettuno }
}

/// Un astro: quello che si aggancia, si cerca, si apre.
nonisolated enum Astro: Hashable, Sendable {
    case stella(Int)                // il posto nel catalogo
    case costellazione(Int)         // il posto fra le figure
    case pianeta(Pianeta)
    case satellite(Int)             // il numero NORAD

    var specie: SpecieAstro {
        switch self {
        case .stella: return .stella
        case .costellazione: return .costellazione
        case .pianeta: return .pianeta
        case .satellite: return .satellite
        }
    }
}

nonisolated enum SpecieAstro: Sendable { case stella, costellazione, pianeta, satellite }

// MARK: - I dati (Cielo.json: stelle, figure e parole, gli stessi del mockup)

nonisolated struct Figura: Sendable {
    let sigla: String, nome: String, articolo: String, soprannome: String, frase: String, mito: String, senso: String
    /// Quanto è nota: 1 le più grandi, 3 le più deboli.
    let rango: Int
    let linee: [[Int]]
    /// Senza doppioni, dalla più luminosa.
    let stelle: [Int]
    /// Il centro della figura (J2000).
    let mezzo: V3
    /// Le dodici dello zodiaco: per cosa sta, la virtù, cosa diventa, il giorno del calendario di Maria Thun.
    let zodiaco: [String]?
    var plurale: Bool { articolo == "i" || articolo == "le" }
}

nonisolated struct NotaStella: Sendable {
    let anni: Double, gradi: Double, soli: Double, chi: String, frase: String
}

nonisolated final class DatiCielo: Sendable {
    let n: Int
    /// Le direzioni delle stelle (J2000), dalla più luminosa alla più debole.
    let dir: [V3]
    let mag: [Double], tinta: [Double], anni: [Double]
    /// Le stelle con un nome, in ordine di luce; il nome, la costellazione, quante volte il Sole.
    let nominate: [Int]
    let nome: [Int: String], casa: [Int: Int], luce: [Int: Double]
    let figure: [Figura]
    /// [nome, articolo, chi è, una frase, metallo, giorno, qualità, mito], in ordine di `Pianeta`.
    let pianeti: [[String]]
    let note: [String: NotaStella]
    let figuraDi: [String: Int]
    let stellaDi: [String: Int]
    /// Per cercare un nome detto a voce: dal più lungo.
    let indice: [(nome: String, astro: Astro)]

    nonisolated private struct Grezzo: Decodable {
        nonisolated struct Nome: Decodable {
            let i: Int, nome: String, casa: String, luce: Double
            init(from d: any Decoder) throws {
                var c = try d.unkeyedContainer()
                i = try c.decode(Int.self); nome = try c.decode(String.self); casa = try c.decode(String.self); luce = try c.decode(Double.self)
            }
        }
        nonisolated struct Fig: Decodable {
            let testi: [String], rango: Int, linee: [[Int]]
            init(from d: any Decoder) throws {
                var c = try d.unkeyedContainer()
                var t: [String] = []
                for _ in 0..<7 { t.append(try c.decode(String.self)) }
                testi = t
                rango = try c.decode(Int.self)
                _ = try c.decode(Double.self); _ = try c.decode(Double.self)          // il centro di d3-celestial: qui non serve
                linee = try c.decode([[Int]].self)
            }
        }
        nonisolated struct Nota: Decodable {
            let v: NotaStella
            init(from d: any Decoder) throws {
                var c = try d.unkeyedContainer()
                let a = try c.decode(Double.self), k = try c.decode(Double.self), s = try c.decode(Double.self)
                v = NotaStella(anni: a, gradi: k, soli: s, chi: try c.decode(String.self), frase: try c.decode(String.self))
            }
        }
        let s: [Double], nomi: [Nome], fig: [Fig], zod: [String: [String]], pian: [String: [String]], stelle: [String: Nota]
    }

    /// Dal file dell'app. Da chiamare fuori dal filo principale.
    static func carica(_ pacco: Bundle = .main) -> DatiCielo? {
        guard let u = pacco.url(forResource: "Cielo", withExtension: "json"), let d = try? Data(contentsOf: u) else { return nil }
        return DatiCielo(d)
    }

    init?(_ json: Data) {
        guard let g = try? JSONDecoder().decode(Grezzo.self, from: json), g.s.count % 5 == 0, !g.s.isEmpty else { return nil }
        let quante = g.s.count / 5, rad = Double.pi / 180
        var dir = [V3](), mag = [Double](), tinta = [Double](), anni = [Double]()
        dir.reserveCapacity(quante); mag.reserveCapacity(quante); tinta.reserveCapacity(quante); anni.reserveCapacity(quante)
        for i in 0..<quante {
            let a = g.s[i * 5] / 1000 * rad, d = g.s[i * 5 + 1] / 1000 * rad
            dir.append(V3(cos(d) * cos(a), cos(d) * sin(a), sin(d)))
            mag.append(g.s[i * 5 + 2] / 100)
            tinta.append(g.s[i * 5 + 3] / 100)
            anni.append(g.s[i * 5 + 4])
        }
        var figure = [Figura](), figuraDi = [String: Int]()
        for (k, f) in g.fig.enumerated() {
            guard f.linee.allSatisfy({ $0.allSatisfy { $0 >= 0 && $0 < quante } }) else { return nil }
            var viste = Set<Int>(), st = [Int]()
            for l in f.linee { for i in l where viste.insert(i).inserted { st.append(i) } }
            let ordinate = st.enumerated().sorted { mag[$0.element] != mag[$1.element] ? mag[$0.element] < mag[$1.element] : $0.offset < $1.offset }.map(\.element)
            var m = V3(0, 0, 0)
            for i in ordinate { m += dir[i] }
            figuraDi[f.testi[0]] = k
            figure.append(Figura(sigla: f.testi[0], nome: f.testi[1], articolo: f.testi[2], soprannome: f.testi[3], frase: f.testi[4],
                                 mito: f.testi[5], senso: f.testi[6], rango: f.rango, linee: f.linee, stelle: ordinate, mezzo: m.unitario,
                                 zodiaco: g.zod[f.testi[0]]))
        }
        var nominate = [Int](), nome = [Int: String](), casa = [Int: Int](), luce = [Int: Double](), stellaDi = [String: Int]()
        for x in g.nomi {
            guard x.i >= 0, x.i < quante, let k = figuraDi[x.casa] else { return nil }
            nominate.append(x.i); nome[x.i] = x.nome; casa[x.i] = k; luce[x.i] = x.luce; stellaDi[x.nome] = x.i
        }
        var pianeti = [[String]]()
        for p in Pianeta.allCases {
            guard let t = g.pian[p.chiave], t.count == 8 else { return nil }
            pianeti.append(t)
        }
        // l'elenco dei nomi da cercare: pianeti, costellazioni, stelle, e i modi di dire
        var ind = [String: Astro]()
        for p in Pianeta.allCases { ind[ParoleCielo.piega(pianeti[p.rawValue][0])] = .pianeta(p) }
        for (k, f) in figure.enumerated() { ind[ParoleCielo.piega(f.nome)] = .costellazione(k) }
        for i in nominate { let n = ParoleCielo.piega(nome[i] ?? ""); if ind[n] == nil { ind[n] = .stella(i) } }
        if let p = stellaDi["Polare"] { ind["stella polare"] = .stella(p) }
        if let p = stellaDi["Alcione"] { ind["pleiadi"] = .stella(p) }
        if let k = figuraDi["UMa"] { ind["grande carro"] = .costellazione(k); ind["carro"] = .costellazione(k) }
        if let k = figuraDi["UMi"] { ind["piccolo carro"] = .costellazione(k) }
        for n in ["stazione spaziale", "stazione", "iss"] { ind[n] = .satellite(Orbita.stazione) }
        for n in ["stazione cinese", "stazione spaziale cinese", "tiangong"] { ind[n] = .satellite(Orbita.tiangong) }
        self.n = quante; self.dir = dir; self.mag = mag; self.tinta = tinta; self.anni = anni
        self.nominate = nominate; self.nome = nome; self.casa = casa; self.luce = luce; self.figure = figure; self.pianeti = pianeti
        self.note = g.stelle.mapValues(\.v); self.figuraDi = figuraDi; self.stellaDi = stellaDi
        self.indice = ind.map { (nome: $0.key, astro: $0.value) }.sorted { $0.nome.count != $1.nome.count ? $0.nome.count > $1.nome.count : $0.nome < $1.nome }
    }
}

// MARK: - I satelliti (SGP4 per le orbite basse, dal lavoro di Vallado e da satellite.js, MIT © 2013 Shashwat Kandadai, UCSC)

/// Un'orbita e chi la percorre. Gli elementi sono quelli del giorno di CelesTrak; `posto` dà i chilometri dal centro della Terra.
nonisolated struct Orbita: Sendable {
    static let stazione = 25544, tiangong = 48274
    /// Le due case abitate: ci sono sempre, prima di tutti gli altri.
    static let case_ = [stazione, tiangong]

    let numero: Int
    let anno: Int
    let epoca: Double                    // millisecondi dal 1970
    let chi: ChiSatellite

    private let no: Double, ecco: Double, inclo: Double, nodeo: Double, argpo: Double, mo: Double, bstar: Double
    private let semplice: Bool
    private let con41: Double, x1mth2: Double, x7: Double, cosio: Double, sinio: Double, cc1: Double, cc4: Double, cc5: Double, eta: Double
    private let mdot: Double, argpdot: Double, nodedot: Double, omgcof: Double, xmcof: Double, nodecf: Double, t2cof: Double
    private let xlcof: Double, aycof: Double, delmo: Double, sinmao: Double
    private let d2: Double, d3: Double, d4: Double, t3cof: Double, t4cof: Double, t5cof: Double

    private static let RT = 6378.135
    private static let XKE = 60 / (RT * RT * RT / 398600.8).squareRoot()
    private static let J2 = 0.001082616, J4 = -0.00000165597, J32 = -0.00000253881 / 0.001082616

    /// `giri`: al giorno; angoli in gradi. Nil per le orbite alte (più di 225 minuti): lassù a occhio nudo non si vede niente.
    init?(numero: Int, nome: String, anno: Int, giri: Double, ecco: Double, inclinazione: Double, nodo: Double, perigeo: Double,
          anomalia: Double, attrito: Double, epoca: Double) {
        guard giri > 6.4, giri < 18, ecco >= 0, ecco < 0.9, epoca > 0 else { return nil }
        let G = Double.pi / 180, RT = Orbita.RT, XKE = Orbita.XKE, J2 = Orbita.J2, J4 = Orbita.J4, J32 = Orbita.J32
        let inclo = inclinazione * G, nodeo = nodo * G, argpo = perigeo * G, mo = anomalia * G
        var no = giri * 2 * Double.pi / 1440
        let omeosq = 1 - ecco * ecco, rteosq = omeosq.squareRoot(), cosio = cos(inclo), cosio2 = cosio * cosio
        let ak = pow(XKE / no, 2.0 / 3), d1 = 0.75 * J2 * (3 * cosio2 - 1) / (rteosq * omeosq)
        var del = d1 / (ak * ak)
        let adel = ak * (1 - del * del - del * (1.0 / 3 + 134 * del * del / 81))
        del = d1 / (adel * adel)
        no /= 1 + del
        let ao = pow(XKE / no, 2.0 / 3), sinio = sin(inclo), po = ao * omeosq, con42 = 1 - 5 * cosio2
        let con41 = -con42 - cosio2 - cosio2, posq = po * po, rp = ao * (1 - ecco)
        let semplice = rp < 220 / RT + 1, perigeoKm = (rp - 1) * RT
        var sfour = 78 / RT + 1, qz = pow((120.0 - 78) / RT, 4)
        if perigeoKm < 156 {
            sfour = perigeoKm < 98 ? 20 : perigeoKm - 78
            qz = pow((120 - sfour) / RT, 4)
            sfour = sfour / RT + 1
        }
        let pinvsq = 1 / posq, tsi = 1 / (ao - sfour), eta = ao * ecco * tsi, etasq = eta * eta, eeta = ecco * eta
        let psisq = abs(1 - etasq), coef = qz * pow(tsi, 4), coef1 = coef / pow(psisq, 3.5)
        let c2a = ao * (1 + 1.5 * etasq + eeta * (4 + etasq)), c2b = 0.375 * J2 * tsi / psisq * con41 * (8 + 3 * etasq * (8 + etasq))
        let cc2 = coef1 * no * (c2a + c2b), cc1 = attrito * cc2
        let cc3 = ecco > 1e-4 ? -2 * coef * tsi * J32 * no * sinio / ecco : 0, x1mth2 = 1 - cosio2
        let c4a = eta * (2 + 0.5 * etasq) + ecco * (0.5 + 2 * etasq)
        let c4b = -3 * con41 * (1 - 2 * eeta + etasq * (1.5 - 0.5 * eeta))
        let c4c = 0.75 * x1mth2 * (2 * etasq - eeta * (1 + etasq)) * cos(2 * argpo)
        let cc4 = 2 * no * coef1 * ao * omeosq * (c4a - J2 * tsi / (ao * psisq) * (c4b + c4c))
        let cc5 = 2 * coef1 * ao * omeosq * (1 + 2.75 * (etasq + eeta) + eeta * etasq)
        let c4 = cosio2 * cosio2, t1 = 1.5 * J2 * pinvsq * no, t2 = 0.5 * t1 * J2 * pinvsq, t3 = -0.46875 * J4 * pinvsq * pinvsq * no
        let mdot = no + 0.5 * t1 * rteosq * con41 + 0.0625 * t2 * rteosq * (13 - 78 * cosio2 + 137 * c4)
        let argpdot = -0.5 * t1 * con42 + 0.0625 * t2 * (7 - 114 * cosio2 + 395 * c4) + t3 * (3 - 36 * cosio2 + 49 * c4)
        let xh = -t1 * cosio, nodedot = xh + (0.5 * t2 * (4 - 19 * cosio2) + 2 * t3 * (3 - 7 * cosio2)) * cosio
        var d2 = 0.0, d3 = 0.0, d4 = 0.0, t3cof = 0.0, t4cof = 0.0, t5cof = 0.0
        if !semplice {
            let q = cc1 * cc1
            d2 = 4 * ao * tsi * q
            let t = d2 * tsi * cc1 / 3
            d3 = (17 * ao + sfour) * t
            d4 = 0.5 * t * ao * tsi * (221 * ao + 31 * sfour) * cc1
            t3cof = d2 + 2 * q
            t4cof = 0.25 * (3 * d3 + cc1 * (12 * d2 + 10 * q))
            t5cof = 0.2 * (3 * d4 + 12 * cc1 * d3 + 6 * d2 * d2 + 15 * q * (2 * d2 + q))
        }
        self.numero = numero; self.anno = anno; self.epoca = epoca; chi = ChiSatellite(numero: numero, nome: nome, anno: anno)
        self.no = no; self.ecco = ecco; self.inclo = inclo; self.nodeo = nodeo; self.argpo = argpo; self.mo = mo; bstar = attrito
        self.semplice = semplice; self.con41 = con41; self.x1mth2 = x1mth2; x7 = 7 * cosio2 - 1; self.cosio = cosio; self.sinio = sinio
        self.cc1 = cc1; self.cc4 = cc4; self.cc5 = cc5; self.eta = eta; self.mdot = mdot; self.argpdot = argpdot; self.nodedot = nodedot
        omgcof = attrito * cc3 * cos(argpo)
        xmcof = ecco > 1e-4 ? -2.0 / 3 * coef * attrito / eeta : 0
        nodecf = 3.5 * omeosq * xh * cc1
        t2cof = 1.5 * cc1
        xlcof = -0.25 * J32 * sinio * (3 + 5 * cosio) / (abs(cosio + 1) > 1.5e-12 ? 1 + cosio : 1.5e-12)
        aycof = -0.5 * J32 * sinio
        delmo = pow(1 + eta * cos(mo), 3)
        sinmao = sin(mo)
        self.d2 = d2; self.d3 = d3; self.d4 = d4; self.t3cof = t3cof; self.t4cof = t4cof; self.t5cof = t5cof
    }

    /// Dove sta (chilometri dal centro della Terra, assi TEME) a un certo momento (millisecondi dal 1970).
    func posto(_ ms: Double) -> V3? {
        let DUE = 2 * Double.pi, t = (ms - epoca) / 6e4, xmdf = mo + mdot * t, argpdf = argpo + argpdot * t, t2 = t * t
        var argpm = argpdf, mm = xmdf, nodem = nodeo + nodedot * t + nodecf * t2
        var tempa = 1 - cc1 * t, tempe = bstar * cc4 * t, templ = t2cof * t2
        if !semplice {
            let k = omgcof * t + xmcof * (pow(1 + eta * cos(xmdf), 3) - delmo)
            mm = xmdf + k
            argpm = argpdf - k
            let t3 = t2 * t, t4 = t3 * t
            tempa -= d2 * t2 + d3 * t3 + d4 * t4
            tempe += bstar * cc5 * (sin(mm) - sinmao)
            templ += t3cof * t3 + t4 * (t4cof + t * t5cof)
        }
        let am = pow(Orbita.XKE / no, 2.0 / 3) * tempa * tempa
        var em = ecco - tempe
        guard em < 1, em >= -0.001, am > 0.95 else { return nil }
        if em < 1e-6 { em = 1e-6 }
        mm += no * templ
        let xlm = (mm + argpm + nodem).truncatingRemainder(dividingBy: DUE)
        nodem = nodem.truncatingRemainder(dividingBy: DUE)
        argpm = argpm.truncatingRemainder(dividingBy: DUE)
        mm = (xlm - argpm - nodem).truncatingRemainder(dividingBy: DUE)
        let axnl = em * cos(argpm), k1 = 1 / (am * (1 - em * em)), aynl = em * sin(argpm) + k1 * aycof
        let xl = mm + argpm + nodem + k1 * xlcof * axnl, u = (xl - nodem).truncatingRemainder(dividingBy: DUE)
        var e1 = u, d = 9.0, s = 0.0, c = 1.0, giri = 0
        while abs(d) >= 1e-12, giri < 10 {
            s = sin(e1); c = cos(e1)
            d = (u - aynl * c + axnl * s - e1) / (1 - c * axnl - s * aynl)
            if abs(d) >= 0.95 { d = d > 0 ? 0.95 : -0.95 }
            e1 += d
            giri += 1
        }
        let ecose = axnl * c + aynl * s, esine = axnl * s - aynl * c, el2 = axnl * axnl + aynl * aynl, pl = am * (1 - el2)
        guard pl >= 0 else { return nil }
        let rl = am * (1 - ecose), betal = (1 - el2).squareRoot(), k2 = esine / (1 + betal)
        let sinu = am / rl * (s - aynl - axnl * k2), cosu = am / rl * (c - axnl + aynl * k2)
        let sin2u = 2 * cosu * sinu, cos2u = 1 - 2 * sinu * sinu, p1 = 0.5 * Orbita.J2 / pl, p2 = p1 / pl
        let mrt = rl * (1 - 1.5 * p2 * betal * con41) + 0.5 * p1 * x1mth2 * cos2u
        guard mrt >= 1 else { return nil }
        let su = atan2(sinu, cosu) - 0.25 * p2 * x7 * sin2u, xn = nodem + 1.5 * p2 * cosio * sin2u
        let xi = inclo + 1.5 * p2 * cosio * sinio * cos2u
        let a = sin(su), b = cos(su), sn = sin(xn), cn = cos(xn), si = sin(xi), ci = cos(xi), r = mrt * Orbita.RT
        return V3(r * (-sn * ci * a + cn * b), r * (cn * ci * a + sn * b), r * si * a)
    }

    /// Il tempo siderale di Greenwich (radianti).
    static func siderale(_ ms: Double) -> Double {
        let T = (ms / 864e5 + 2440587.5 - 2451545) / 36525
        let s = -6.2e-6 * T * T * T + 0.093104 * T * T + (876600 * 3600 + 8640184.812866) * T + 67310.54841
        let r = (s * Double.pi / 180 / 240).truncatingRemainder(dividingBy: 2 * Double.pi)
        return r < 0 ? r + 2 * Double.pi : r
    }

    /// Al Sole? `sole`: la direzione del Sole vista dal centro della Terra.
    static func alSole(_ p: V3, _ sole: V3) -> Bool {
        let k = p.scalare(sole)
        return k > 0 || (p.scalare(p) - k * k).squareRoot() > 6391
    }

    /// Gli elementi del giorno nel formato CSV di CelesTrak: la prima riga dice i nomi delle colonne.
    static func daCSV(_ testo: String) -> [Orbita] {
        var righe = testo.split(whereSeparator: \.isNewline).map { $0.split(separator: ",", omittingEmptySubsequences: false).map(String.init) }
        guard righe.count > 1 else { return [] }
        let testa = righe.removeFirst()
        func col(_ n: String) -> Int? { testa.firstIndex(of: n) }
        guard let cNome = col("OBJECT_NAME"), let cId = col("OBJECT_ID"), let cEpoca = col("EPOCH"), let cGiri = col("MEAN_MOTION"),
              let cEcc = col("ECCENTRICITY"), let cInc = col("INCLINATION"), let cNodo = col("RA_OF_ASC_NODE"),
              let cPer = col("ARG_OF_PERICENTER"), let cAno = col("MEAN_ANOMALY"), let cNum = col("NORAD_CAT_ID"), let cB = col("BSTAR") else { return [] }
        return righe.compactMap { r in
            guard r.count >= testa.count, let num = Int(r[cNum]), let ep = millisecondi(r[cEpoca]), let g = Double(r[cGiri]), let e = Double(r[cEcc]),
                  let i = Double(r[cInc]), let n = Double(r[cNodo]), let p = Double(r[cPer]), let a = Double(r[cAno]), let b = Double(r[cB]) else { return nil }
            return Orbita(numero: num, nome: r[cNome], anno: Int(r[cId].prefix(4)) ?? 0, giri: g, ecco: e, inclinazione: i, nodo: n, perigeo: p,
                          anomalia: a, attrito: b, epoca: ep)
        }
    }

    /// «2026-12-27T15:16:57.428256» (UTC) → millisecondi dal 1970.
    static func millisecondi(_ s: String) -> Double? {
        let q = s.split(whereSeparator: { "-T:".contains($0) }).map(String.init)
        guard q.count == 6, let a = Int(q[0]), let m = Int(q[1]), let g = Int(q[2]), let h = Int(q[3]), let mi = Int(q[4]), let se = Double(q[5]),
              (1...12).contains(m), (1...31).contains(g) else { return nil }
        // i giorni dal 1970 del calendario gregoriano
        let y = m <= 2 ? a - 1 : a, era = (y >= 0 ? y : y - 399) / 400, yoe = y - era * 400
        let doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + g - 1, doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        let giorni = era * 146097 + doe - 719468
        return Double(giorni) * 864e5 + Double(h * 3600 + mi * 60) * 1000 + se * 1000
    }
}

/// I nomi: quelli delle liste sono sigle militari, qui diventano parole. `dice`: come lo dice JARVIS.
nonisolated struct ChiSatellite: Sendable {
    let nome: String, sotto: String, dice: String, cosa: String, senso: String

    private static let razzi: [(comincia: Bool, sigla: String, nome: String, di: String)] = [
        (comincia: true, sigla: "SL-16", nome: "Zenit", di: ""), (comincia: true, sigla: "SL-14", nome: "Ciklon", di: ""),
        (comincia: true, sigla: "SL-8", nome: "Kosmos", di: ""), (comincia: true, sigla: "SL-3", nome: "Vostok", di: ""),
        (comincia: true, sigla: "SL-4", nome: "Sojuz", di: ""), (comincia: true, sigla: "SL-6", nome: "Molnija", di: ""),
        (comincia: true, sigla: "SL-12", nome: "Proton", di: ""), (comincia: true, sigla: "CZ-", nome: "Lunga Marcia", di: "cinese"),
        (comincia: true, sigla: "H-2A", nome: "H-2A", di: "giapponese"), (comincia: false, sigla: "ARIANE", nome: "Ariane", di: "europeo"),
        (comincia: true, sigla: "GSLV", nome: "GSLV", di: "indiano"), (comincia: true, sigla: "TITAN", nome: "Titan", di: "americano"),
        (comincia: true, sigla: "THOR", nome: "Thor", di: "americano"), (comincia: true, sigla: "DELTA", nome: "Delta", di: "americano"),
        (comincia: true, sigla: "ATLAS", nome: "Atlas", di: "americano"), (comincia: true, sigla: "FALCON", nome: "Falcon", di: "americano"),
    ]
    private static let noti: [String: [String]] = [
        "ENVISAT": ["Envisat", "Il gigante europeo che guardava la Terra: otto tonnellate, muto dal 2012."],
        "TERRA": ["Terra", "Il satellite della NASA che studia la Terra."],
        "AQUA": ["Aqua", "Il satellite della NASA che studia l'acqua della Terra."],
        "COSMO-SKYMED 1": ["COSMO-SkyMed", "Un radar italiano: vede la Terra anche di notte e con le nuvole."],
        "AJISAI (EGS)": ["Ajisai", "Una palla di specchi giapponese: lampeggia mentre gira."],
        "XRISM": ["XRISM", "Un telescopio giapponese a raggi X."],
        "ASTRO-H (HITOMI)": ["Hitomi", "Un telescopio giapponese andato in pezzi dopo un mese."],
        "ACS3": ["ACS3", "La vela solare della NASA: si muove spinta dalla luce."],
        "SEASAT 1": ["Seasat", "Il primo radar per gli oceani, spento dopo cento giorni."],
        "ERS-1": ["ERS-1", "Il primo radar europeo per la Terra."],
        "ALOS (DAICHI)": ["Daichi", "Un occhio giapponese sulla Terra."],
        "ALOS-2": ["Daichi 2", "Un radar giapponese sulla Terra."],
        "SAOCOM 1A": ["SAOCOM 1A", "Un radar argentino che lavora con quelli italiani."],
        "SAOCOM 1B": ["SAOCOM 1B", "Un radar argentino che lavora con quelli italiani."],
        "OAO 2": ["OAO 2", "Il primo telescopio spaziale riuscito."],
        "OAO 3 (COPERNICUS)": ["Copernicus", "Un telescopio degli anni Settanta."],
        "HXMT (HUIYAN)": ["Huiyan", "Un telescopio cinese a raggi X."],
        "ISIS 1": ["Isis 1", "Un satellite canadese del 1969: studiava l'aria più alta."],
        "SZ-21 MODULE": ["Shenzhou 21", "Un pezzo della navicella che porta gli astronauti a Tiangong."],
        "HST": ["Hubble", "Il telescopio spaziale: dal 1990 fotografa quello che da quaggiù non si vede."],
    ]

    init(numero: Int, nome n0: String, anno: Int) {
        let n = n0.trimmingCharacters(in: .whitespaces), urss = anno < 1992 ? "sovietico" : "russo", dal = "LASSÙ DAL \(anno)"
        if numero == Orbita.stazione {
            nome = "Stazione spaziale"; sotto = "ABITATA DAL 2000"; dice = "la Stazione spaziale"
            cosa = "C'è gente a bordo, senza interruzioni, dal novembre del 2000. Il primo pezzo si chiama Zarja: vuol dire «alba»."
            senso = "Una casa costruita insieme da chi, sulla Terra, non andava d'accordo."
        } else if numero == Orbita.tiangong {
            nome = "Tiangong"; sotto = "LA STAZIONE CINESE"; dice = "Tiangong, la stazione cinese"
            cosa = "Il nome vuol dire «palazzo del cielo», quello dell'Imperatore di Giada nelle leggende cinesi. A bordo si danno il cambio in tre."
            senso = "Dare a una casa nuova il nome di una leggenda antica."
        } else if let q = ChiSatellite.noti[n] {
            nome = q[0]; sotto = dal; dice = q[0]; cosa = q[1]; senso = "Occhi mandati lontano per vedere meglio da vicino."
        } else if n.contains("R/B") || n.contains("CENTAUR") || n.contains("AGENA") {
            let r = ChiSatellite.razzi.first { $0.comincia ? n.hasPrefix($0.sigla) : n.contains($0.sigla) }
            let x = r.map { "Razzo " + $0.nome } ?? "Razzo", di = r.map { $0.di.isEmpty ? urss : $0.di } ?? ""
            nome = "\(x) ’\(String(anno).suffix(2))"; sotto = "\(di.isEmpty ? "" : di.uppercased() + " · ")DAL \(anno)"
            dice = "un " + x.replacingOccurrences(of: "Razzo", with: "razzo")
            cosa = "Quello che resta di un razzo\(di.isEmpty ? "" : " " + di), vuoto: gira lassù dal \(anno)."
            senso = "Ha finito il suo lavoro, e continua a brillare."
        } else if n.hasPrefix("COSMOS ") {
            nome = "Cosmos " + n.dropFirst(7); sotto = dal; dice = nome
            cosa = "Un satellite \(urss): di lui si sa poco, è lassù dal \(anno)."; senso = "Anche chi non racconta di sé lascia una scia."
        } else if n.hasPrefix("SPACEMOBILE-") {
            nome = "BlueBird \(Int(n.dropFirst(12)) ?? 0)"; sotto = dal; dice = "un BlueBird"
            cosa = "Un'antenna americana per i telefoni, grande come un appartamento: per questo brilla tanto."; senso = "Portare la voce dove non arriva."
        } else {
            nome = ChiSatellite.leggibile(n); sotto = dal; dice = nome
            cosa = "Un satellite, lassù dal \(anno)."; senso = "Anche chi non racconta di sé lascia una scia."
        }
    }

    /// «INTERCOSMOS 25» → «Intercosmos 25»: senza parentesi, e le parole lunghe tutte maiuscole tornano normali (le sigle restano).
    private static func leggibile(_ n: String) -> String {
        var s = n
        while let a = s.firstIndex(of: "("), let b = s[a...].lastIndex(of: ")") { s.removeSubrange(a...b) }
        s = s.trimmingCharacters(in: .whitespaces)
        var fuori = "", parola = ""
        func scarica() {
            fuori += parola.count >= 5 ? parola.prefix(1) + parola.dropFirst().lowercased() : parola
            parola = ""
        }
        for c in s {
            if c.isASCII, c.isLetter, c.isUppercase { parola.append(c) } else { scarica(); fuori.append(c) }
        }
        scarica()
        return fuori
    }
}

// MARK: - Quello che c'è in cielo adesso (si calcola due volte al secondo e va al disegno)

nonisolated struct CorpoCielo: Sendable {
    let id: Pianeta
    /// Verso dove sta: nord, ovest, su.
    let v: V3
    let az: Double, alt: Double, mag: Double, fase: Double, au: Double, anelli: Double
    /// La costellazione (confini ufficiali) in cui si trova.
    let figura: Int
}

nonisolated struct PassanteCielo: Sendable {
    let id: Int
    var v: V3
    var alt: Double, km: Double
}

nonisolated struct AdessoCielo: Sendable {
    var ms: Double = 0
    /// Da J2000 a nord, ovest, su: tre righe.
    var r0 = V3(1, 0, 0), r1 = V3(0, 1, 0), r2 = V3(0, 0, 1)
    var corpi: [CorpoCielo] = []
    var sole: Double = -90
    var cresce = true
    var passanti: [PassanteCielo] = []

    func gira(_ v: V3) -> V3 { V3(r0.scalare(v), r1.scalare(v), r2.scalare(v)) }
    func corpo(_ p: Pianeta) -> CorpoCielo? { corpi.first { $0.id == p } }
}

/// Il giro di un astro in cielo: da quando sorge a quando tramonta (o un giorno intero, se non tramonta mai); per un satellite, il passaggio.
nonisolated struct GiroCielo: Sendable, Equatable {
    nonisolated struct Punto: Sendable, Equatable { let ms: Double, alt: Double, az: Double }
    let da: Double, a: Double, su: Double, max: Double, az0: Double, az1: Double
    let punti: [Punto]
    var sempre = false
    var passa = false
}

nonisolated struct FinestraCielo: Sendable {
    var da: Double, a: Double, su: Double, quando: Double
    var subito = false, finoAlba = false, gia = false
}

nonisolated struct NotteCielo: Sendable { let buio: Bool, da: Double, a: Double }

// MARK: - Il motore

actor MotoreCielo {
    let d: DatiCielo
    private(set) var S = AdessoCielo()
    /// Da dove si guarda. Finché il telefono non lo dice, Milano.
    private(set) var lat = 45.4642, lon = 9.19, metri = 120.0
    private(set) var orbite: [Int: Orbita] = [:]
    private(set) var ordineOrbite: [Int] = []
    private(set) var oss: astro_observer_t
    let fuso: TimeZone
    var calendario: Calendar

    static let ORA = 3600e3, GIORNO = 24 * 3600e3, G = Double.pi / 180
    /// Sotto i 6 gradi il cielo è abbastanza scuro perché un satellite si veda.
    static let BUIO = -6.0

    // le risposte già calcolate, finché valgono (dieci minuti)
    nonisolated private final class Scatola<T> { let v: T; init(_ v: T) { self.v = v } }
    private var ricorda: [String: AnyObject] = [:]
    func memo<T>(_ k: String, _ fa: () -> T) -> T {
        if let s = ricorda[k] as? Scatola<T> { return s.v }
        let v = fa()
        if ricorda.count > 900 { ricorda.removeAll() }
        ricorda[k] = Scatola(v)
        return v
    }
    // i passaggi degli altri satelliti di questa notte
    private var nottataChiave = "", nottataPassi: [(id: Int, giro: GiroCielo)] = []
    private(set) var nottataFatta = false

    init(dati: DatiCielo, fuso: TimeZone = .current) {
        d = dati
        self.fuso = fuso
        var c = Calendar(identifier: .gregorian)
        c.timeZone = fuso
        calendario = c
        oss = Astronomy_MakeObserver(45.4642, 9.19, 120)
    }

    /// Da dove si guarda: cambia solo se ci si è spostati davvero (un chilometro).
    func imposta(lat: Double, lon: Double, metri: Double) {
        guard lat.isFinite, lon.isFinite, abs(lat) <= 90, abs(lon) <= 180 else { return }
        guard abs(lat - self.lat) > 0.01 || abs(lon - self.lon) > 0.01 || abs(metri - self.metri) > 200 else { return }
        self.lat = lat; self.lon = lon; self.metri = min(max(metri, -100), 6000)
        oss = Astronomy_MakeObserver(lat, lon, self.metri)
        ricorda.removeAll()
        nottataChiave = ""; nottataPassi = []; nottataFatta = false
    }

    func imposta(orbite nuove: [Orbita]) {
        orbite = Dictionary(nuove.map { ($0.numero, $0) }, uniquingKeysWith: { a, _ in a })
        ordineOrbite = orbite.keys.sorted()
        ricorda.removeAll()
        nottataChiave = ""; nottataPassi = []; nottataFatta = false
    }

    // MARK: Adesso

    /// Il primo gennaio 2000 a mezzogiorno: da lì contano i giorni della libreria.
    static let J2000 = 946728e6
    static func tempo(_ ms: Double) -> astro_time_t { Astronomy_TimeFromDays((ms - J2000) / 864e5) }
    static func ms(_ t: astro_time_t) -> Double { (J2000 + t.ut * 864e5).rounded(.towardZero) }
    static func daAzAlt(_ az: Double, _ al: Double) -> V3 { V3(cos(al * G) * cos(az * G), -cos(al * G) * sin(az * G), sin(al * G)) }
    static func azAlt(_ v: V3) -> (az: Double, alt: Double) {
        ((atan2(-v.y, v.x) / G + 360).truncatingRemainder(dividingBy: 360), asin(Swift.max(-1, Swift.min(1, v.z))) / G)
    }
    static func angolo(_ a: V3, _ b: V3) -> Double { acos(Swift.max(-1, Swift.min(1, a.scalare(b)))) / G }
    static func secchio(_ ms: Double) -> Int { Int((ms / 600e3).rounded(.down)) }

    private func assi(_ ms: Double) -> (V3, V3, V3) {
        var t = MotoreCielo.tempo(ms)
        let r = Astronomy_Rotation_EQJ_HOR(&t, oss)
        func b(_ x: Double, _ y: Double, _ z: Double) -> astro_vector_t {
            Astronomy_RotateVector(r, astro_vector_t(status: ASTRO_SUCCESS, x: x, y: y, z: z, t: t))
        }
        let X = b(1, 0, 0), Y = b(0, 1, 0), Z = b(0, 0, 1)
        return (V3(X.x, Y.x, Z.x), V3(X.y, Y.y, Z.y), V3(X.z, Y.z, Z.z))
    }

    /// Azimut e altezza di un corpo a un certo momento.
    func corpo(_ b: Pianeta, _ ms: Double) -> (az: Double, alt: Double) {
        var t = MotoreCielo.tempo(ms)
        let e = Astronomy_Equator(b.corpo, &t, oss, EQUATOR_OF_DATE, ABERRATION)
        let h = Astronomy_Horizon(&t, oss, e.ra, e.dec, REFRACTION_NONE)
        return (h.azimuth, h.altitude)
    }
    func altezza(_ b: Pianeta, _ ms: Double) -> Double { corpo(b, ms).alt }

    /// La costellazione di un punto (ascensione in ore, declinazione in gradi).
    private func figura(_ ra: Double, _ dec: Double) -> Int {
        let c = Astronomy_Constellation(ra, dec)
        guard c.status == ASTRO_SUCCESS, let s = c.symbol else { return 0 }
        return d.figuraDi[String(cString: s)] ?? 0
    }
    /// La costellazione in cui cade una direzione del cielo di adesso.
    func figura(in v: V3) -> Int {
        let q = S.r0 * v.x + S.r1 * v.y + S.r2 * v.z                          // da nord-ovest-su a J2000
        let ra = (atan2(q.y, q.x) / MotoreCielo.G + 360).truncatingRemainder(dividingBy: 360) / 15
        return figura(ra, asin(max(-1, min(1, q.z))) / MotoreCielo.G)
    }
    func figuraDi(_ b: Pianeta, _ ms: Double) -> Int {
        let q = Astronomy_EquatorFromVector(Astronomy_GeoVector(b.corpo, MotoreCielo.tempo(ms), ABERRATION))
        return figura(q.ra, q.dec)
    }

    /// Il cielo di adesso: due volte al secondo.
    @discardableResult
    func aggiorna(_ ms: Double) -> AdessoCielo {
        var A = AdessoCielo()
        A.ms = ms
        (A.r0, A.r1, A.r2) = assi(ms)
        let t = MotoreCielo.tempo(ms)
        for b in Pianeta.allCases {
            let h = corpo(b, ms), i = Astronomy_Illumination(b.corpo, t), g = Astronomy_GeoVector(b.corpo, t, ABERRATION)
            let q = Astronomy_EquatorFromVector(g)
            A.corpi.append(CorpoCielo(id: b, v: MotoreCielo.daAzAlt(h.az, h.alt), az: h.az, alt: h.alt, mag: i.mag, fase: i.phase_fraction,
                                      au: V3(g.x, g.y, g.z).lungo, anelli: i.ring_tilt, figura: figura(q.ra, q.dec)))
        }
        A.cresce = Astronomy_MoonPhase(t).angle < 180
        A.sole = A.corpo(.sole)?.alt ?? -90
        S = A
        S.passanti = inCielo(ms)
        return S
    }

    // MARK: I satelliti

    /// La direzione del Sole dal centro della Terra.
    func versoSole(_ ms: Double) -> V3 {
        let g = Astronomy_GeoVector(BODY_SUN, MotoreCielo.tempo(ms), ABERRATION)
        return V3(g.x, g.y, g.z).unitario
    }

    /// Da qui verso un satellite: direzione (nord, ovest, su), chilometri, e se è al Sole.
    nonisolated static func vista(_ p: V3, lat: Double, lon: Double, metri: Double, _ ms: Double) -> (v: V3, km: Double) {
        let f = lat * G, e2 = 0.00669437999014, n = 6378.137 / (1 - e2 * sin(f) * sin(f)).squareRoot(), h = metri / 1000
        let ox = (n + h) * cos(f), oz = (n * (1 - e2) + h) * sin(f), g = Orbita.siderale(ms) + lon * G
        let cg = cos(g), sg = sin(g), sf = sin(f), cf = cos(f)
        let dx = p.x - ox * cg, dy = p.y - ox * sg, dz = p.z - oz, k = dx * cg + dy * sg
        let est = -dx * sg + dy * cg, nord = -sf * k + cf * dz, su = cf * k + sf * dz
        let km = (est * est + nord * nord + su * su).squareRoot()
        return (V3(nord / km, -est / km, su / km), km)
    }
    private func satellite(_ o: Orbita, _ ms: Double, _ sole: V3?) -> (v: V3, km: Double, alt: Double, luce: Bool)? {
        guard let p = o.posto(ms) else { return nil }
        let q = MotoreCielo.vista(p, lat: lat, lon: lon, metri: metri, ms)
        return (q.v, q.km, asin(max(-1, min(1, q.v.z))) / MotoreCielo.G, sole.map { Orbita.alSole(p, $0) } ?? true)
    }
    private func inCielo(_ ms: Double) -> [PassanteCielo] {
        guard S.sole <= MotoreCielo.BUIO, !orbite.isEmpty else { return [] }
        let s = versoSole(ms)
        return ordineOrbite.compactMap { n in
            guard let o = orbite[n], let q = satellite(o, ms, s), q.alt > 5, q.luce else { return nil }
            return PassanteCielo(id: n, v: q.v, alt: q.alt, km: q.km)
        }
    }

    /// I passaggi visibili di un satellite fra due momenti: da quando supera i 10 gradi (o esce dall'ombra) a quando ci ricasca, al secondo.
    func passaggi(_ n: Int, da: Double, a: Double, quanti: Int = 99) -> [GiroCielo] {
        guard let o = orbite[n] else { return [] }
        var P: [GiroCielo] = [], inizio: Double?, fine = 0.0, sT = -1e15, sole = V3(0, 0, 1), buio = false, prima = 0.0
        let passo = 30e3
        func vede(_ t: Double) -> Bool {
            guard let p = satellite(o, t, sole) else { return false }
            return p.alt >= 10 && p.luce
        }
        func bordo(_ giu0: Double, _ su0: Double) -> Double {
            var giu = giu0, su = su0
            while abs(su - giu) > 1000 { let m = (giu + su) / 2; if vede(m) { su = m } else { giu = m } }
            return su
        }
        func chiudi(_ t: Double) {
            guard let da = inizio else { return }
            inizio = nil
            let a = bordo(t, fine)
            guard a - da >= 80e3 else { return }
            let k = max(8, Int(((a - da) / 15e3 + 0.5).rounded(.down)))
            var punti: [GiroCielo.Punto] = [], alto = -90.0, su = da
            for i in 0...k {
                let u = da + (a - da) * Double(i) / Double(k)
                guard let s = satellite(o, u, nil) else { continue }
                let z = MotoreCielo.azAlt(s.v)
                punti.append(GiroCielo.Punto(ms: u, alt: z.alt, az: z.az))
                if z.alt > alto { alto = z.alt; su = u }
            }
            guard alto >= 18, let p0 = punti.first, let p1 = punti.last else { return }
            P.append(GiroCielo(da: da, a: a, su: su, max: alto, az0: p0.az, az1: p1.az, punti: punti, passa: true))
        }
        var t = (da / passo).rounded(.up) * passo
        while t <= a, P.count < quanti {
            if t - sT >= 5 * 60e3 {
                sT = t
                sole = versoSole(t)
                buio = altezza(.sole, t) < MotoreCielo.BUIO
                if !buio { chiudi(t); t += 5 * 60e3; continue }
            }
            if vede(t) {
                if inizio == nil { inizio = prima > 0 && t - prima <= passo ? bordo(prima, t) : t }
                fine = t
                prima = t
                t += passo
                continue
            }
            chiudi(t)
            prima = t
            if let g = satellite(o, t, nil), g.alt < -25 { t += 4 * 60e3 }
            t += passo
        }
        chiudi(fine + passo)
        return P
    }

    /// Il prossimo passaggio che si vede (entro sette giorni).
    func prossimo(_ n: Int, _ quando: Double? = nil) -> GiroCielo? {
        let ms = quando ?? S.ms
        return memo("p\(n).\(Int((ms / (30 * 60e3)).rounded(.down)))") {
            passaggi(n, da: ms - 6 * 60e3, a: ms + 7 * MotoreCielo.GIORNO, quanti: 3).first { $0.a > ms - 60e3 }
        }
    }

    /// Gli altri satelliti di stanotte: uno alla volta, lasciando passare le altre domande.
    func nottata() async {
        let ms = S.ms, n = notte(ms), k = "n\(MotoreCielo.secchio(ms))"
        guard nottataChiave != k else { return }
        nottataChiave = k; nottataPassi = []; nottataFatta = false
        let fine = min(n.a, n.da + 15 * MotoreCielo.ORA)
        for id in ordineOrbite where !Orbita.case_.contains(id) {
            for p in passaggi(id, da: n.da - 60e3, a: fine, quanti: 2) where p.max > 35 { nottataPassi.append((id: id, giro: p)) }
            await Task.yield()
            guard nottataChiave == k else { return }
        }
        nottataPassi.sort { $0.giro.da != $1.giro.da ? $0.giro.da < $1.giro.da : $0.id < $1.id }
        nottataFatta = true
    }
    var passiDiNotte: [(id: Int, giro: GiroCielo)] { nottataFatta ? nottataPassi : [] }

    // MARK: Sorgere, tramontare, visibile

    private func fissa(_ v: V3, _ posto: astro_body_t) -> astro_body_t {
        let ra = (atan2(v.y, v.x) / MotoreCielo.G + 360).truncatingRemainder(dividingBy: 360) / 15
        _ = Astronomy_DefineStar(posto, ra, asin(max(-1, min(1, v.z))) / MotoreCielo.G, 1000)
        return posto
    }
    private func corpoDi(_ a: Astro) -> astro_body_t? {
        switch a {
        case .pianeta(let p): return p.corpo
        case .stella(let i): return fissa(d.dir[i], BODY_STAR1)
        case .costellazione(let k): return fissa(d.figure[k].mezzo, BODY_STAR2)
        case .satellite: return nil
        }
    }
    private func alba(_ a: Astro, _ dir: astro_direction_t, _ ms: Double, _ limite: Double) -> Double? {
        guard let b = corpoDi(a) else { return nil }
        let r = Astronomy_SearchRiseSetEx(b, oss, dir, MotoreCielo.tempo(ms), limite, 0)
        return r.status == ASTRO_SUCCESS ? MotoreCielo.ms(r.time) : nil
    }
    /// Quando sorge (o tramonta) la prossima volta.
    func sorge(_ a: Astro, _ quando: Double? = nil) -> Double? { let ms = quando ?? S.ms; return memo("g\(a)+\(MotoreCielo.secchio(ms))") { alba(a, DIRECTION_RISE, ms, 1.05) } }
    func tramonta(_ a: Astro, _ quando: Double? = nil) -> Double? { let ms = quando ?? S.ms; return memo("g\(a)-\(MotoreCielo.secchio(ms))") { alba(a, DIRECTION_SET, ms, 1.05) } }
    func sorto(_ a: Astro, _ ms: Double) -> Double? { alba(a, DIRECTION_RISE, ms, -1.05) }

    /// Quando il Sole passa per una certa altezza (scendendo o salendo).
    func soleA(_ gradi: Double, sale: Bool, _ ms: Double) -> Double? {
        memo("s\(gradi)\(sale)\(MotoreCielo.secchio(ms))") {
            let r = Astronomy_SearchAltitude(BODY_SUN, oss, sale ? DIRECTION_RISE : DIRECTION_SET, MotoreCielo.tempo(ms), 2, gradi)
            return r.status == ASTRO_SUCCESS ? MotoreCielo.ms(r.time) : nil
        }
    }

    /// La notte di cui si parla: quella in corso, o la prossima.
    func notte(_ quando: Double? = nil) -> NotteCielo {
        let ms = quando ?? S.ms, buio = altezza(.sole, ms) < -5
        let da = buio ? ms : (soleA(-5, sale: false, ms) ?? ms + 6 * MotoreCielo.ORA)
        return NotteCielo(buio: buio, da: da, a: soleA(-5, sale: true, da + 60e3) ?? da + 10 * MotoreCielo.ORA)
    }

    /// Quando si vede un pianeta stanotte (più di 5 gradi sopra l'orizzonte).
    func finestra(_ b: Pianeta, _ n: NotteCielo) -> FinestraCielo? {
        memo("f\(b.rawValue).\(MotoreCielo.secchio(n.da))") {
            let P = 5 * 60e3
            var q: FinestraCielo?, su = -90.0, quando = 0.0, t = n.da
            while t <= n.a {
                let h = altezza(b, t)
                if h < 5 { if q != nil { break }; t += P; continue }
                if q == nil { q = FinestraCielo(da: t, a: t, su: 0, quando: 0) }
                q?.a = t
                if h > su { su = h; quando = t }
                t += P
            }
            guard var f = q, f.a - f.da >= 20 * 60e3 else { return nil }
            f.su = su; f.quando = quando
            f.subito = f.da == n.da
            f.finoAlba = n.a - f.a < 2 * P
            f.gia = n.buio
            return f
        }
    }

    /// Dove sta un astro adesso (nord, ovest, su). Un satellite c'è solo mentre passa.
    func vettore(_ a: Astro) -> V3? {
        switch a {
        case .pianeta(let p): return S.corpo(p)?.v
        case .stella(let i): return S.gira(d.dir[i])
        case .costellazione(let k): return S.gira(d.figure[k].mezzo)
        case .satellite(let n): return S.passanti.first { $0.id == n }?.v
        }
    }

    /// La strada in cielo: da quando sorge a quando tramonta (o un giorno intero, se non tramonta mai). Per un satellite, il passaggio.
    func giroInCielo(_ o: Astro) -> GiroCielo? {
        memo("a\(o)\(MotoreCielo.secchio(S.ms))") {
            if case .satellite(let n) = o { return prossimo(n) }
            let ms = S.ms, su = (vettore(o)?.z ?? -1) > 0
            var da: Double?, a: Double?, sempre = false
            if su { a = tramonta(o); da = sorto(o, ms) } else { da = sorge(o); if let q = da { a = tramonta(o, q + 60e3) } }
            if da == nil || a == nil {
                guard su else { return nil }
                sempre = true
                da = ms - 12 * MotoreCielo.ORA
                a = ms + 12 * MotoreCielo.ORA
            }
            guard let t0 = da, let t1 = a else { return nil }
            var punti: [GiroCielo.Punto] = []
            let n = 48
            for i in 0...n {
                let t = t0 + (t1 - t0) * Double(i) / Double(n), h: (az: Double, alt: Double)
                switch o {
                case .pianeta(let p): h = corpo(p, t)
                case .stella(let k): h = MotoreCielo.azAlt(gira(d.dir[k], t))
                case .costellazione(let k): h = MotoreCielo.azAlt(gira(d.figure[k].mezzo, t))
                case .satellite: return nil
                }
                punti.append(GiroCielo.Punto(ms: t, alt: !sempre && (i == 0 || i == n) ? 0 : h.alt, az: h.az))
            }
            var m = punti[0]
            for p in punti where p.alt > m.alt { m = p }
            return GiroCielo(da: t0, a: t1, su: m.ms, max: m.alt, az0: punti[0].az, az1: punti[n].az, punti: punti, sempre: sempre)
        }
    }
    func gira(_ v: V3, _ ms: Double) -> V3 { let m = assi(ms); return V3(m.0.scalare(v), m.1.scalare(v), m.2.scalare(v)) }
}
