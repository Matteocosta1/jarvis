import Foundation

// MARK: - CIELO · le parole (29 dic 2026)
// Quello che si legge nella scheda e nel pannello, e quello che dice JARVIS. Stesse frasi del mockup, parola per parola.

nonisolated enum ParoleCielo {
    static let punti = ["nord", "nord-est", "est", "sud-est", "sud", "sud-ovest", "ovest", "nord-ovest"]
    static let sigle = ["N", "NE", "E", "SE", "S", "SO", "O", "NO"]
    static let mesi = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"]
    static let mesiCorti = ["GEN", "FEB", "MAR", "APR", "MAG", "GIU", "LUG", "AGO", "SET", "OTT", "NOV", "DIC"]
    static let giorniCorti = ["DOM", "LUN", "MAR", "MER", "GIO", "VEN", "SAB"]

    static func maiu(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
    static func minu(_ s: String) -> String { s.prefix(1).lowercased() + s.dropFirst() }
    /// Senza accenti, minuscolo, solo lettere e numeri: per confrontare i nomi.
    static func piega(_ s: String) -> String {
        let t = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased()
        return t.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? String($0) : " " }.joined().split(separator: " ").joined(separator: " ")
    }
    static func ott(_ az: Double) -> Int {
        let a = (az.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        return tondo(a / 45) % 8
    }
    static func verso(_ az: Double) -> String { punti[ott(az)] }
    /// La svolta più corta: da −180 a 180 gradi.
    static func svolta(_ g: Double) -> Double { ((g + 180).truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) - 180 }
    /// Arrotondato come in JavaScript; un numero che non c'è vale zero, così non si ferma mai niente.
    static func tondo(_ x: Double) -> Int { x.isFinite ? Int(min(max((x + 0.5).rounded(.down), -9e15), 9e15)) : 0 }
    static func gradi(_ x: Double) -> String { "\(tondo(x))°" }
    /// 1.234.567, come si scrive in Italia.
    static func mila(_ x: Double) -> String {
        let n = tondo(x), s = String(abs(n))
        var fuori = ""
        for (i, c) in s.enumerated() {
            if i > 0, (s.count - i) % 3 == 0 { fuori.append(".") }
            fuori.append(c)
        }
        return (n < 0 ? "-" : "") + fuori
    }
    static func virg(_ x: Double) -> String {
        let s = String(format: "%.1f", x).replacingOccurrences(of: ".", with: ",")
        return s.hasSuffix(",0") ? String(s.dropLast(2)) : s
    }
    static func lista(_ v: [String]) -> String { v.count < 2 ? v.joined() : v.dropLast().joined(separator: ", ") + " e " + (v.last ?? "") }
    /// «il Leone», «l'Aquila», «Orione».
    static func con(_ art: String, _ n: String) -> String { art.isEmpty ? n : art.hasSuffix("'") ? art + n : art + " " + n }
    /// «nel Leone», «nell'Aquila», «in Orione»; «del», «dell'», «di».
    static func nel(_ art: String, _ n: String) -> String {
        let p = ["il": "nel", "lo": "nello", "la": "nella", "l'": "nell'", "i": "nei", "le": "nelle"][art] ?? "in"
        return p.hasSuffix("'") ? p + n : p + " " + n
    }
    static func del(_ art: String, _ n: String) -> String {
        let p = ["il": "del", "lo": "dello", "la": "della", "l'": "dell'", "i": "dei", "le": "delle"][art] ?? "di"
        return p.hasSuffix("'") ? p + n : p + " " + n
    }
    static func quantiAnniLuce(_ l: Double) -> String {
        if l < 10 || (l < 20 && l.truncatingRemainder(dividingBy: 1) != 0) { return virg(l) }
        return mila(l >= 1000 ? Double(tondo(l / 100)) * 100 : l >= 200 ? Double(tondo(l / 10)) * 10 : l)
    }
    static func anniLuce(_ l: Double) -> String { quantiAnniLuce(l) + " anni luce" }
    /// I gradi in superficie dal colore (indice B-V).
    static func calore(_ bv: Double) -> Double { 4600 * (1 / (0.92 * bv + 1.7) + 1 / (0.92 * bv + 0.62)) }
    static func celsius(_ k: Double) -> Double { Double(tondo((k - 273) / 100)) * 100 }
    static func km(_ au: Double) -> String {
        let m = au * 149597870.7
        return m > 1e9 ? virg(m / 1e9) + " miliardi di km" : m > 9e5 ? mila(m / 1e6) + " milioni di km" : mila(Double(tondo(m / 1000)) * 1000) + " km"
    }
    /// Quanto ci mette la luce.
    static func viaggio(_ au: Double) -> String {
        let m = tondo(au * 499.004784 / 60), h = m / 60, r = m % 60
        if h > 0 { return (h == 1 ? "un'ora" : "\(h) ore") + (r > 0 ? " e \(r) minut\(r == 1 ? "o" : "i")" : "") }
        return "\(m) minut\(m == 1 ? "o" : "i")"
    }
}

/// Una riga di dati: «TRAMONTA» «05:48».
nonisolated struct RigaCielo: Sendable, Equatable, Hashable { let k: String, v: String }

/// La scheda a sinistra: nome, chi è, tre dati.
nonisolated struct SchedaCielo: Sendable, Equatable { let titolo: String, sotto: String, righe: [RigaCielo] }

/// Una voce degli elenchi (STELLE, PIANETI, SATELLITI, COSTELLAZIONI, EVENTI).
nonisolated struct VoceCielo: Sendable, Equatable, Identifiable {
    let astro: Astro?
    let nome: String, sotto: String
    /// C'è adesso (sopra l'orizzonte, o in volo).
    let su: Bool
    /// Quanto brilla il puntino, da 0 a 1.
    let lume: Double
    var id: String { "\(astro.map { "\($0)" } ?? "")\(nome)" }
}

nonisolated enum ElencoCielo: String, Sendable, CaseIterable { case stelle, pianeti, satelliti, costellazioni }

/// STANOTTE e PROSSIMI: la frase e le voci.
nonisolated struct NotizieCielo: Sendable, Equatable { let detto: String, voci: [VoceCielo], da: Double, a: Double }

/// POSIZIONE: il giro in cielo e i dati.
nonisolated struct PosizioneCielo: Sendable, Equatable { let giro: GiroCielo?, righe: [RigaCielo] }

/// MITO: due testi, ognuno con la sua etichetta.
nonisolated struct MitoCielo: Sendable, Equatable { let sopra: String, mito: String, sotto: String, senso: String }

/// Un evento dei prossimi giorni, prima di metterli in fila.
nonisolated private struct EventoCielo { let t: Double, nome: String, sotto: String, frase: String, astro: Astro?, forza: Int }
nonisolated struct SciameCielo: Sendable { let nome: String, t: Double, zhr: Int, luna: Double }

extension MotoreCielo {
    typealias P = ParoleCielo

    // MARK: Le ore e i giorni

    func ora(_ ms: Double) -> String {
        let c = calendario.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: (ms / 1000).rounded(.down)))
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    private func senzaZero(_ ms: Double) -> String { let o = ora(ms); return o.hasPrefix("0") ? String(o.dropFirst()) : o }
    /// «alle 6:42», «all'1:05».
    func oraVoce(_ ms: Double) -> String { let o = senzaZero(ms); return (o.hasPrefix("1:") ? "all'" : "alle ") + o }
    func daOra(_ ms: Double) -> String { let o = senzaZero(ms); return (o.hasPrefix("1:") ? "dall'" : "dalle ") + o }
    private func parti(_ ms: Double) -> (g: Int, m: Int, a: Int, sett: Int, h: Int) {
        let c = calendario.dateComponents([.day, .month, .year, .weekday, .hour], from: Date(timeIntervalSince1970: (ms / 1000).rounded(.down)))
        return (c.day ?? 1, c.month ?? 1, c.year ?? 1970, c.weekday ?? 1, c.hour ?? 0)
    }
    /// «4 gennaio», «primo gennaio».
    func giornoDi(_ ms: Double) -> String { let p = parti(ms); return (p.g == 1 ? "primo" : "\(p.g)") + " " + P.mesi[p.m - 1] }
    private func elide(_ ms: Double) -> Bool { let g = parti(ms).g; return g == 8 || g == 11 }
    /// «il 4 gennaio», «l'8 gennaio».
    func ilGiorno(_ ms: Double) -> String { (elide(ms) ? "l'" : "il ") + giornoDi(ms) }
    func delGiorno(_ ms: Double) -> String { (elide(ms) ? "dell'" : "del ") + giornoDi(ms) }
    /// «LUN 4 GEN».
    func sigla(_ ms: Double) -> String { let p = parti(ms); return "\(P.giorniCorti[p.sett - 1]) \(p.g) \(P.mesiCorti[p.m - 1])" }
    private func diNotte(_ ms: Double) -> Bool { let h = parti(ms).h; return h >= 18 || h < 7 }
    /// «la notte fra il 3 e il 4 gennaio».
    func notteDi(_ ms: Double) -> String {
        guard diNotte(ms) else { return "attorno al\(elide(ms) ? "l'" : " ")\(giornoDi(ms))" }
        let a = parti(ms).h < 12 ? ms - MotoreCielo.GIORNO : ms, b = a + MotoreCielo.GIORNO
        let x = ilGiorno(a), y = ilGiorno(b), stesso = parti(a).m == parti(b).m
        return "la notte fra \(stesso ? String(x.prefix(upTo: x.lastIndex(of: " ") ?? x.endIndex)) : x) e \(y)"
    }
    /// Il giorno, se non è vicino: niente entro 12 ore, «domani », «il 4 gennaio ».
    func domani(_ t: Double) -> String {
        if t - S.ms < 12 * MotoreCielo.ORA || sigla(t) == sigla(S.ms) { return "" }
        return sigla(t) == sigla(S.ms + MotoreCielo.GIORNO) ? "domani " : ilGiorno(t) + " "
    }

    // MARK: I nomi

    func nome(_ o: Astro) -> String {
        switch o {
        case .pianeta(let p): return d.pianeti[p.rawValue][0]
        case .stella(let i): return d.nome[i] ?? ""
        case .satellite(let n): return orbite[n]?.chi.nome ?? "Satellite"
        case .costellazione(let k): return d.figure[k].nome
        }
    }
    /// Come lo dice JARVIS: «Giove», «la Luna», «il Leone», «la Stazione spaziale».
    func chiama(_ o: Astro) -> String {
        switch o {
        case .pianeta(let p): return ilP(p)
        case .stella: let n = nome(o); return n == "Polare" ? "la Polare" : n
        case .satellite(let n): return orbite[n]?.chi.dice ?? "un satellite"
        case .costellazione(let k): return ilC(k)
        }
    }
    func ilC(_ k: Int) -> String { P.con(d.figure[k].articolo, d.figure[k].nome) }
    func nel(_ k: Int) -> String { P.nel(d.figure[k].articolo, d.figure[k].nome) }
    func ilP(_ p: Pianeta) -> String { P.con(d.pianeti[p.rawValue][1], d.pianeti[p.rawValue][0]) }
    private func plurale(_ o: Astro) -> Bool { if case .costellazione(let k) = o { return d.figure[k].plurale }; return false }
    private func sta(_ k: Int) -> String { d.figure[k].plurale ? "stanno" : "sta" }
    /// La costellazione di un astro.
    func casa(_ o: Astro) -> Int {
        switch o {
        case .stella(let i): return d.casa[i] ?? 0
        case .pianeta(let p): return S.corpo(p)?.figura ?? 0
        case .satellite: return vettore(o).map { figura(in: $0) } ?? 0
        case .costellazione(let k): return k
        }
    }
    private func aVerso(_ az: Double) -> String { "a " + P.verso(az) }
    private func dove(_ az: Double, _ al: Double) -> String { P.verso(az) + " " + P.gradi(al) }
    private func qui(_ az: Double, _ al: Double) -> String { P.sigle[P.ott(az)] + " " + P.gradi(al) }

    // MARK: La scheda: nome, chi è, tre dati

    private func fase(_ m: CorpoCielo) -> String {
        let f = m.fase
        if f < 0.03 { return "nuova" }
        if f > 0.97 { return "piena" }
        if abs(f - 0.5) < 0.05 { return S.cresce ? "al primo quarto" : "all'ultimo quarto" }
        return S.cresce ? "crescente" : "calante"
    }
    private func tramonto(_ o: Astro, _ al: Double) -> RigaCielo {
        if al <= 0 { return RigaCielo(k: "SORGE", v: sorge(o).map { ora($0) } ?? "—") }
        return RigaCielo(k: "TRAMONTA", v: tramonta(o).map { ora($0) } ?? "mai")
    }
    /// Gli ospiti di una costellazione: Luna e pianeti che ci passano adesso, sopra l'orizzonte.
    private func ospiti(_ k: Int) -> [Pianeta] {
        S.corpi.filter { $0.figura == k && $0.id != .sole && !$0.id.invisibile && $0.alt > 0 }.map(\.id)
    }
    private func luce(_ i: Int) -> (nota: NotaStella?, anni: Double, gradi: Double) {
        let q = d.nome[i].flatMap { d.note[$0] }
        return (q, q?.anni ?? d.anni[i], q?.gradi ?? P.calore(d.tinta[i]))
    }

    func scheda(_ o: Astro) -> SchedaCielo {
        let h = MotoreCielo.azAlt(vettore(o) ?? V3(1, 0, 0))
        switch o {
        case .pianeta(let id):
            guard let p = S.corpo(id) else { return SchedaCielo(titolo: nome(o).uppercased(), sotto: "", righe: []) }
            let luna = id == .luna
            let quanto: String
            if luna { quanto = P.mila(p.au * 149597870.7 / 1000) + " mila km" }
            else if p.au > 6.684 { quanto = P.virg(p.au * 0.1495978707) + " mld km" }
            else { quanto = P.mila(p.au * 149.5978707) + " mln km" }
            return SchedaCielo(titolo: nome(o).uppercased(),
                               sotto: (luna ? "\(fase(p)) · \(P.tondo(p.fase * 100))%" : d.pianeti[id.rawValue][2]).uppercased(),
                               righe: [RigaCielo(k: "DISTANZA", v: quanto), RigaCielo(k: "DOVE", v: dove(p.az, p.alt)), tramonto(o, p.alt)])
        case .stella(let i):
            let q = luce(i), k = d.casa[i] ?? 0
            let ultima = q.nota.map { RigaCielo(k: "GRANDEZZA", v: "\($0.soli < 10 ? P.virg($0.soli) : P.mila($0.soli)) Soli") }
                ?? RigaCielo(k: "LUCE", v: "\(P.mila(d.luce[i] ?? 0)) Soli")
            return SchedaCielo(titolo: nome(o).uppercased(), sotto: (q.nota?.chi ?? nel(k)).uppercased(),
                               righe: [RigaCielo(k: "DISTANZA", v: q.anni > 0 ? P.anniLuce(q.anni) : "—"),
                                       RigaCielo(k: "CALORE", v: P.mila(P.celsius(q.gradi)) + " °C"), ultima])
        case .satellite(let n):
            guard let q = orbite[n] else { return SchedaCielo(titolo: "SATELLITE", sotto: "", righe: []) }
            let r = q.posto(S.ms)?.lungo ?? 6800, s = S.passanti.first { $0.id == n }
            return SchedaCielo(titolo: q.chi.nome.uppercased(), sotto: q.chi.sotto,
                               righe: [RigaCielo(k: "QUOTA", v: P.mila(Double(P.tondo((r - 6371) / 10)) * 10) + " km"),
                                       RigaCielo(k: "VELOCITÀ", v: P.mila(Double(P.tondo((398600.4 / r).squareRoot() * 36)) * 100) + " km/h"),
                                       RigaCielo(k: "DOVE", v: s == nil ? "—" : dove(h.az, h.alt))])
        case .costellazione(let k):
            let f = d.figure[k], s = f.stelle.prefix(3).first { d.nome[$0] != nil } ?? f.stelle.first ?? 0
            let mezzo = d.nome[s].map { RigaCielo(k: "STELLA", v: $0) } ?? RigaCielo(k: "STELLE", v: "\(f.stelle.count)")
            return SchedaCielo(titolo: f.nome.uppercased(), sotto: f.soprannome.uppercased(),
                               righe: [RigaCielo(k: "DOVE", v: dove(h.az, h.alt)), mezzo, tramonto(o, h.alt)])
        }
    }

    // MARK: MITO: il mito e il senso, due testi diversi. L'astrosofia è detta come tradizione

    func mito(_ o: Astro) -> String {
        switch o {
        case .pianeta(let p): return d.pianeti[p.rawValue][7]
        case .satellite(let n): return orbite[n]?.chi.cosa ?? ""
        case .stella, .costellazione: return d.figure[casa(o)].mito
        }
    }
    func senso(_ o: Astro) -> (voce: String, testo: String) {
        switch o {
        case .satellite(let n): return ("SENSO", orbite[n]?.chi.senso ?? "")
        case .pianeta(let p):
            let q = d.pianeti[p.rawValue]
            if p.invisibile { return ("SENSO", q[6]) }
            let k = casa(o)
            let doveSta = d.figure[k].zodiaco.map { "Adesso attraversa \(ilC(k)), che \(sta(k)) per \($0[0])." } ?? "Adesso passa \(nel(k)), fuori dalle dodici."
            return ("ASTROSOFIA", "\(P.maiu(q[4])), \(q[5]): \(q[6]). " + doveSta)
        case .stella, .costellazione:
            let k = casa(o)
            if let z = d.figure[k].zodiaco { return ("ASTROSOFIA", "\(P.maiu(sta(k))) per \(z[0]). \(P.maiu(z[1])) che diventa \(z[2]).") }
            return ("SENSO", d.figure[k].senso)
        }
    }
    func pagina(mito o: Astro) -> MitoCielo {
        let s = senso(o)
        var sopra = "MITO"
        if case .stella = o { sopra += " · " + d.figure[casa(o)].nome.uppercased() }
        if case .satellite = o { sopra = "STORIA" }
        return MitoCielo(sopra: sopra, mito: mito(o), sotto: s.voce, senso: s.testo)
    }
    func dettaSenso(_ o: Astro) -> String {
        switch o {
        case .satellite(let n): return "Io la leggo così, Sir. \(orbite[n]?.chi.senso ?? "")"
        case .pianeta(let p):
            let q = d.pianeti[p.rawValue]
            if p.invisibile { return "L'astrosofia non lo conta fra i sette, Sir. \(q[6])" }
            var f = "Nell'astrosofia, Sir, \(ilP(p)) è \(q[6])."
            let k = casa(o)
            if let z = d.figure[k].zodiaco {
                f += " Adesso attraversa \(ilC(k)), che \(sta(k)) per \(z[0])."
                if p == .luna { f += " Per il calendario di Maria Thun è giorno di \(z[3])." }
            }
            return f
        case .stella, .costellazione:
            let k = casa(o)
            if let z = d.figure[k].zodiaco { return "Nell'astrosofia, Sir, \(ilC(k)) \(sta(k)) per \(z[0]): \(z[1]) che diventa \(z[2])." }
            let art = d.figure[k].articolo
            return "Io \(art == "i" ? "li" : art == "le" ? "le" : "la") leggo così, Sir. \(d.figure[k].senso)"
        }
    }

    // MARK: Quello che dice JARVIS

    /// «Che stella è?»: chi è, dov'è, una frase.
    func detta(_ o: Astro, chiesto: String = "") -> String {
        switch o {
        case .pianeta(let id):
            guard let p = S.corpo(id) else { return "" }
            if id == .luna { return "La Luna, Sir: \(fase(p)), illuminata al \(P.tondo(p.fase * 100)) per cento, \(nel(p.figura))." }
            if id == .sole { return "Il Sole, Sir. Non lo guardi senza protezione." }
            let t = d.pianeti[id.rawValue]
            return chiesto.lowercased().contains("stella") ? "Non è una stella, Sir: è \(t[0]), \(nel(p.figura)). \(t[3])" : "\(t[0]), Sir, \(nel(p.figura)). \(t[3])"
        case .stella(let i):
            let n = nome(o)
            return "\(n == "Polare" ? "La Polare" : n), Sir, \(nel(d.casa[i] ?? 0)). " + (d.note[n]?.frase ?? lontana(i))
        case .satellite(let n):
            guard let q = orbite[n] else { return "Le orbite di oggi non le ho ancora, Sir." }
            return "\(P.maiu(q.chi.dice)), Sir. \(q.chi.cosa)"
        case .costellazione(let k):
            let os = ospiti(k).map { ilP($0) }
            return "\(P.maiu(ilC(k))), Sir. \(d.figure[k].frase)" + (os.isEmpty ? "" : " Adesso ospita \(P.lista(os)).")
        }
    }
    private func partita(_ l: Double) -> String {
        let a = Double(parti(S.ms).a) - l
        return l < 100 ? "nel \(P.tondo(a))" : a > 0 ? "intorno al \(P.tondo(a / 10) * 10)" : "\(P.mila(l)) anni fa"
    }
    private func lontana(_ i: Int) -> String {
        let l = luce(i).anni
        return l > 0 ? "La luce che vede è partita \(partita(l))." : "La sua distanza non è ancora misurata bene."
    }
    private func estremi(_ k: Int) -> (Double, Double) {
        let v = d.figure[k].stelle.map { d.anni[$0] }.filter { $0 > 0 }
        return (v.min() ?? 0, v.max() ?? 0)
    }
    private func quota(_ n: Int) -> String { P.mila(Double(P.tondo(((orbite[n]?.posto(S.ms)?.lungo ?? 6800) - 6371) / 10)) * 10) }
    /// «Quanto è lontana?»
    func dettaQuanto(_ o: Astro) -> String {
        switch o {
        case .pianeta(let id):
            guard let p = S.corpo(id) else { return "" }
            if id == .luna { return "\(P.mila(p.au * 149597870.7 / 1000))mila chilometri, Sir: la sua luce ci mette poco più di un secondo." }
            return "\(P.maiu(P.km(p.au)).replacingOccurrences(of: "km", with: "chilometri")), Sir: la sua luce ci mette \(P.viaggio(p.au))."
        case .stella(let i):
            let l = luce(i).anni
            return l > 0 ? "\(P.maiu(P.anniLuce(l))), Sir. \(lontana(i))" : "La distanza di questa non è misurata bene, Sir."
        case .satellite(let n):
            if let s = S.passanti.first(where: { $0.id == n }) {
                return "\(P.mila(Double(P.tondo(s.km / 10)) * 10)) chilometri da lei, Sir: vola a \(quota(n)) chilometri di quota."
            }
            return "Vola a \(quota(n)) chilometri di quota, Sir."
        case .costellazione(let k):
            let (a, b) = estremi(k)
            return "Le sue stelle sono vicine solo a vederle, Sir: la prima è a \(P.anniLuce(a)), l'ultima a \(P.quantiAnniLuce(b))."
        }
    }
    /// Sotto l'orizzonte: quando torna.
    func assente(_ o: Astro) -> String {
        if case .satellite(let n) = o { return dettaPassaggio(n) }
        let pl = plurale(o)
        guard let s = sorge(o) else {
            if case .pianeta = o { return "\(P.maiu(chiama(o))) in questi giorni da qui non sorge, Sir." }
            return "\(P.maiu(chiama(o))) da qui non sorge\(pl ? "no" : "") mai, Sir."
        }
        let az: Double
        switch o {
        case .pianeta(let p): az = corpo(p, s + 60e3).az
        case .stella(let i): az = MotoreCielo.azAlt(gira(d.dir[i], s + 60e3)).az
        case .costellazione(let k): az = MotoreCielo.azAlt(gira(d.figure[k].mezzo, s + 60e3)).az
        case .satellite: az = 0
        }
        return "Adesso \(pl ? "sono" : "è") sotto l'orizzonte, Sir: sorge\(pl ? "no" : "") \(domani(s))\(oraVoce(s)), \(aVerso(az))."
    }
    /// «Quando passa la Stazione spaziale?»
    func dettaPassaggio(_ n: Int) -> String {
        guard let q = orbite[n] else { return "Le orbite di oggi non le ho ancora, Sir." }
        if let s = S.passanti.first(where: { $0.id == n }) {
            let h = MotoreCielo.azAlt(s.v)
            return "È in cielo adesso, Sir: \(aVerso(h.az)), a \(P.tondo(h.alt)) gradi."
        }
        guard let p = prossimo(n) else { return "Nei prossimi giorni \(q.chi.dice) non passa di notte, Sir." }
        let x = P.verso(p.az0), y = P.verso(p.az1)
        return "\(P.maiu(q.chi.dice)) passa \(domani(p.da))\(oraVoce(p.da)), Sir: \(x == y ? "" : "da \(x) a \(y), ")alta \(P.tondo(p.max)) gradi."
    }

    // MARK: POSIZIONE

    private func distanza(_ o: Astro) -> (String, String) {
        switch o {
        case .pianeta(let id):
            guard let p = S.corpo(id) else { return ("", "") }
            return id == .luna ? (P.mila(p.au * 149597870.7) + " km", "Partita poco più di un secondo fa") : (P.km(p.au), "Partita \(P.viaggio(p.au)) fa")
        case .stella(let i):
            let l = luce(i).anni
            return l > 0 ? (P.anniLuce(l), "Partita " + partita(l)) : ("Non misurata bene", "")
        case .satellite(let n): return (S.passanti.first { $0.id == n }.map { "\(P.mila(Double(P.tondo($0.km / 10)) * 10)) km da lei" } ?? "", "")
        case .costellazione(let k):
            let (a, b) = estremi(k)
            return ("Da \(P.quantiAnniLuce(a)) a \(P.quantiAnniLuce(b)) anni luce", "")
        }
    }
    func posizione(_ o: Astro) -> PosizioneCielo {
        let h = vettore(o).map { MotoreCielo.azAlt($0) }, (q, l) = distanza(o)
        var righe = [RigaCielo(k: "DOVE", v: h.map { $0.alt > 0 ? "\(P.maiu(P.verso($0.az))), \(P.gradi($0.alt)) sopra l'orizzonte" : "Sotto l'orizzonte" } ?? "Sotto l'orizzonte")]
        if case .pianeta = o { righe.append(RigaCielo(k: "ATTRAVERSA", v: P.maiu(ilC(casa(o))))) }
        if !q.isEmpty { righe.append(RigaCielo(k: "DISTANZA", v: q)) }
        if !l.isEmpty { righe.append(RigaCielo(k: "LUCE", v: l)) }
        return PosizioneCielo(giro: giroInCielo(o), righe: righe)
    }
    func dettaPosizione(_ o: Astro) -> String {
        guard let v = vettore(o) else { return assente(o) }
        let h = MotoreCielo.azAlt(v)
        guard h.alt > 0 else { return assente(o) }
        let pl = plurale(o)
        var f = "\(P.maiu(chiama(o))) \(pl ? "sono" : "è") \(aVerso(h.az)), Sir, \(P.tondo(h.alt)) gradi sopra l'orizzonte"
        if case .satellite = o { return f + "." }
        if let g = giroInCielo(o), !g.sempre { f += ": tramonta\(pl ? "no" : "") \(domani(g.a))\(oraVoce(g.a))." } else { f += ": non tramonta\(pl ? "no" : "") mai." }
        return f
    }

    // MARK: Gli elenchi dei tasti

    nonisolated private static let fama = ["Ori", "UMa", "Cas", "Sco", "Leo", "Gem", "Tau", "Cyg", "Lyr", "Aql", "CMa", "UMi", "Sgr", "Vir", "Peg", "And", "Per",
                               "Aur", "Boo", "Aqr", "Ari", "Psc", "Cap", "Lib", "Cnc", "CrB", "Her", "Dra", "Oph", "Cep"]
    /// Ordina tenendo l'ordine di partenza a parità.
    private func inOrdine<T>(_ v: [T], _ prima: (T, T) -> Int) -> [T] {
        v.enumerated().sorted { a, b in let c = prima(a.element, b.element); return c != 0 ? c < 0 : a.offset < b.offset }.map(\.element)
    }
    private func confronta(_ a: Double, _ b: Double) -> Int { a < b ? -1 : a > b ? 1 : 0 }

    func elenco(_ q: ElencoCielo) -> [VoceCielo] {
        switch q {
        case .stelle:
            let polare = d.stellaDi["Polare"]
            var v: [(i: Int, h: V3)] = []
            for i in d.nominate {
                let h = S.gira(d.dir[i])
                if h.z < 0.17 || (d.mag[i] > 2 && d.note[d.nome[i] ?? ""] == nil) || i == polare { continue }
                v.append((i: i, h: h))
            }
            v = Array(inOrdine(v) { confronta(d.mag[$0.i], d.mag[$1.i]) }.prefix(11))
            if let p = polare { let h = S.gira(d.dir[p]); if h.z >= 0.1 { v.append((i: p, h: h)) } }
            return v.map { x in
                let h = MotoreCielo.azAlt(x.h)
                return VoceCielo(astro: .stella(x.i), nome: d.nome[x.i] ?? "", sotto: qui(h.az, h.alt), su: true, lume: max(0.35, min(1, 1 - (d.mag[x.i] + 1.4) * 0.2)))
            }
        case .pianeti:
            // prima quelli che ci sono adesso, dal più luminoso; poi gli altri, per ordine di arrivo
            let v: [(p: CorpoCielo, su: Bool, s: Double?)] = S.corpi.map { (p: $0, su: $0.alt > 0, s: $0.alt > 0 ? nil : sorge(.pianeta($0.id))) }
            func peso(_ x: (p: CorpoCielo, su: Bool, s: Double?)) -> Double { x.su ? (x.p.id == .sole ? -99 : x.p.mag) : (x.s ?? 9e15) }
            return inOrdine(v) { a, b in a.su != b.su ? (a.su ? -1 : 1) : confronta(peso(a), peso(b)) }.map { x in
                VoceCielo(astro: .pianeta(x.p.id), nome: d.pianeti[x.p.id.rawValue][0],
                          sotto: x.su ? qui(x.p.az, x.p.alt) : x.s.map { "SORGE " + ora($0) } ?? "—", su: x.su,
                          lume: max(0.35, min(1, 1 - (x.p.mag + 1.4) * 0.12)))
            }
        case .costellazioni:
            var v: [(k: Int, f: Int, az: Double, alt: Double)] = []
            for (k, f) in d.figure.enumerated() where f.rango < 3 {
                let h = MotoreCielo.azAlt(S.gira(f.mezzo))
                if h.alt > 12 { v.append((k: k, f: MotoreCielo.fama.firstIndex(of: f.sigla) ?? 99, az: h.az, alt: h.alt)) }
            }
            return inOrdine(v) { $0.f != $1.f ? $0.f - $1.f : confronta($1.alt, $0.alt) }.map { x in
                VoceCielo(astro: .costellazione(x.k), nome: d.figure[x.k].nome, sotto: qui(x.az, x.alt), su: true, lume: 1 - Double(d.figure[x.k].rango) * 0.25)
            }
        case .satelliti:
            // prima le due case abitate, poi chi si vede adesso, poi chi passa stanotte
            func voce(_ id: Int, _ p: GiroCielo?) -> VoceCielo {
                let h = S.passanti.first { $0.id == id }.map { MotoreCielo.azAlt($0.v) }
                return VoceCielo(astro: .satellite(id), nome: orbite[id]?.chi.nome ?? "", sotto: h.map { "ADESSO · " + qui($0.az, $0.alt) } ?? p.map { passa($0) } ?? "NEI PROSSIMI GIORNI NON SI VEDE",
                                 su: h != nil, lume: Orbita.case_.contains(id) ? 1 : 0.6)
            }
            var v = Orbita.case_.filter { orbite[$0] != nil }.map { voce($0, prossimo($0)) }
            let qua = S.passanti.filter { !Orbita.case_.contains($0.id) }
            for s in inOrdine(qua, { confronta($1.alt, $0.alt) }).prefix(6) { v.append(voce(s.id, nil)) }
            var gia = Set(v.compactMap { x -> Int? in if case .satellite(let n)? = x.astro { return n }; return nil })
            for p in passiDiNotte {
                if v.count >= 8 { break }
                if p.giro.da <= S.ms || !gia.insert(p.id).inserted { continue }
                v.append(voce(p.id, p.giro))
            }
            return v
        }
    }
    private func passa(_ p: GiroCielo) -> String {
        "\(sigla(p.da) == sigla(S.ms) ? "" : sigla(p.da) + " · ")\(ora(p.da)) · DA \(P.sigle[P.ott(p.az0)]) A \(P.sigle[P.ott(p.az1)]) · \(P.gradi(p.max))"
    }
    func dettaElenco(_ q: ElencoCielo) -> String {
        let nomi = { (v: [VoceCielo]) -> String in P.lista(v.prefix(3).compactMap { $0.astro.map { self.chiama($0) } }) }
        switch q {
        case .stelle: return "Le più luminose adesso, Sir: \(nomi(elenco(q)))."
        case .costellazioni: return "Adesso in cielo, Sir: \(nomi(elenco(q)))."
        case .pianeti:
            let v = inOrdine(S.corpi.filter { $0.id != .sole && !$0.id.invisibile && $0.alt > 3 }) { confronta($0.mag, $1.mag) }
            if !v.isEmpty { return "Adesso in cielo, Sir: \(P.lista(v.map { ilP($0.id) }))." }
            let arrivi: [(p: Pianeta, t: Double)] = [Pianeta.venere, .giove, .marte, .saturno, .mercurio, .luna].compactMap { p in sorge(.pianeta(p)).map { (p: p, t: $0) } }
            guard let s = inOrdine(arrivi, { confronta($0.t, $1.t) }).first else { return "Adesso nessuno, Sir." }
            return "Adesso nessuno, Sir: \(s.p == .luna ? "la prima è" : "il primo è") \(ilP(s.p)), sorge \(domani(s.t))\(oraVoce(s.t))."
        case .satelliti:
            guard !orbite.isEmpty else { return "Le orbite di oggi non le ho ancora, Sir." }
            let v = inOrdine(S.passanti) { a, b in
                let x = Orbita.case_.contains(a.id), y = Orbita.case_.contains(b.id)
                return x != y ? (x ? -1 : 1) : confronta(b.alt, a.alt)
            }
            if !v.isEmpty { return "Adesso \(v.count > 1 ? "passano" : "passa"), Sir: \(P.lista(v.prefix(2).map { orbite[$0.id]?.chi.dice ?? "" }))." }
            return dettaPassaggio(Orbita.stazione)
        }
    }

    // MARK: EVENTI · STANOTTE

    private func quando(_ f: FinestraCielo) -> String {
        if f.subito && f.finoAlba { return f.gia ? "fino all'alba" : "tutta la notte" }
        if f.subito { return "fino " + oraVoce(f.a) }
        return f.finoAlba ? daOra(f.da) + " all'alba" : "\(daOra(f.da)) \(oraVoce(f.a))"
    }

    func stanotte() -> NotizieCielo {
        let ms = S.ms
        return memo("n\(MotoreCielo.secchio(ms))") {
            let n = notte(ms)
            var voci: [VoceCielo] = [], frasi: [(String, String)] = []
            let P0 = prossimo(Orbita.stazione, ms), dentro = P0.map { $0.da < n.a } ?? false
            var vis: [(b: Pianeta, f: FinestraCielo, k: Int, az: Double)] = []
            for b in [Pianeta.luna, .venere, .giove, .marte, .saturno, .mercurio] {
                guard let f = finestra(b, n) else { continue }
                let t = f.subito ? n.da : f.da + 60e3
                vis.append((b: b, f: f, k: figuraDi(b, t), az: corpo(b, t).az))
            }
            if dentro, let p = P0 {
                let min = P.tondo((p.a - p.da) / 60e3), alta = p.max > 55 ? "ALTISSIMA" : p.max > 30 ? "ALTA" : "BASSA", o = ora(p.da)
                voci.append(VoceCielo(astro: .satellite(Orbita.stazione), nome: "Stazione spaziale · \(o.hasPrefix("0") ? String(o.dropFirst()) : o)",
                                      sotto: "\(alta), VERSO \(P.verso(p.az1).uppercased()) · \(max(1, min)) MINUT\(min > 1 ? "I" : "O")", su: false, lume: 1))
            }
            for x in vis {
                let e = x.b == .luna
                var s = nel(x.k)
                if e, let p = S.corpo(.luna) { s += " · \(P.tondo(p.fase * 100))%, \(fase(p))" } else { s += " · \(x.f.subito ? (n.buio ? "adesso " : "") : "sorge ")\(aVerso(x.az))" }
                voci.append(VoceCielo(astro: .pianeta(x.b), nome: "\(d.pianeti[x.b.rawValue][0]) · \(quando(x.f))", sotto: s.uppercased(), su: false, lume: 1))
            }
            let sc = sciami(ms).first { abs($0.t - (n.da + n.a) / 2) < 1.2 * MotoreCielo.GIORNO }
            if let s = sc { voci.insert(VoceCielo(astro: nil, nome: "\(s.nome) · stelle cadenti", sotto: "MASSIMO \(oraVoce(s.t).uppercased()) · FINO A \(s.zhr) ALL'ORA", su: false, lume: 1), at: 0) }
            var gruppi: [(k: Int, v: [Pianeta])] = []
            for x in vis { if let i = gruppi.firstIndex(where: { $0.k == x.k }) { gruppi[i].v.append(x.b) } else { gruppi.append((k: x.k, v: [x.b])) } }
            let gruppo = inOrdine(gruppi) { $1.v.count - $0.v.count }.first
            if dentro, let p = P0 { frasi.append((P.maiu(oraVoce(p.da)), "passa la Stazione spaziale\(p.max > 55 ? ", altissima" : "")")) }
            if let s = sc { frasi.append(("Stanotte", "ci sono le \(s.nome), stelle cadenti")) }
            if let g = gruppo, g.v.count > 1 { frasi.append((P.maiu(P.lista(g.v.map { ilP($0) })), "sono insieme \(nel(g.k))")) }
            else if !vis.isEmpty { frasi.append((P.maiu(P.lista(vis.prefix(3).map { ilP($0.b) })), "\(vis.count > 1 ? "si vedono" : "si vede") a occhio nudo")) }
            var detto = "Stanotte solo stelle, Sir: nessun pianeta in vista."
            if let f = frasi.first {
                detto = "\(f.0), Sir, \(f.1)."
                if frasi.count > 1 { detto += " \(frasi[1].0) \(frasi[1].1)." }
            }
            return NotizieCielo(detto: detto, voci: Array(voci.prefix(7)), da: n.da, a: n.a)
        }
    }

    // MARK: EVENTI · PROSSIMI

    /// Gli sciami: la longitudine del Sole al massimo (J2000, calendario dell'International Meteor Organization) e quante all'ora.
    nonisolated private static let sciami0: [(nome: String, l: Double, zhr: Int)] = [
        (nome: "Quadrantidi", l: 283.15, zhr: 80), (nome: "Liridi", l: 32.32, zhr: 18), (nome: "Eta Aquaridi", l: 45.5, zhr: 50),
        (nome: "Perseidi", l: 140, zhr: 100), (nome: "Orionidi", l: 208, zhr: 20), (nome: "Geminidi", l: 262.2, zhr: 150)]

    func sciami(_ ms: Double) -> [SciameCielo] {
        memo("m\(Int((ms / MotoreCielo.GIORNO).rounded(.down)))") {
            let v: [SciameCielo] = MotoreCielo.sciami0.map { s in
                let da = ms - 1.2 * MotoreCielo.GIORNO, qui = Astronomy_SunPosition(MotoreCielo.tempo(da)).elon
                func cerca(_ q: Double) -> Double {
                    let vuole = (s.l + (q - 946728e6) / (365.25 * MotoreCielo.GIORNO) * 0.013969).truncatingRemainder(dividingBy: 360)
                    let g = (vuole - qui + 360).truncatingRemainder(dividingBy: 360) / 0.98565
                    let r = Astronomy_SearchSunLongitude(vuole, MotoreCielo.tempo(da + max(0, g - 4) * MotoreCielo.GIORNO), 9)
                    return r.status == ASTRO_SUCCESS ? MotoreCielo.ms(r.time) : q
                }
                let t = cerca(cerca(ms))
                return SciameCielo(nome: s.nome, t: t, zhr: s.zhr, luna: Astronomy_Illumination(BODY_MOON, MotoreCielo.tempo(t)).phase_fraction)
            }
            return inOrdine(v) { confronta($0.t, $1.t) }
        }
    }

    func eventi() -> NotizieCielo {
        let ms = S.ms, GIORNO = MotoreCielo.GIORNO, ORA = MotoreCielo.ORA
        return memo("e\(Int((ms / GIORNO).rounded(.down)))") {
            var E: [EventoCielo] = []
            func vale(_ t: Double, _ g: Double) -> Bool { t > ms - 6 * ORA && t < ms + g * GIORNO }
            func anno(_ t: Double) -> String { t > ms + 330 * GIORNO ? " \(parti(t).a)" : "" }
            for s in sciami(ms) where vale(s.t, 150) {
                E.append(EventoCielo(t: s.t, nome: "\(s.nome) · stelle cadenti", sotto: "\(sigla(s.t))\(diNotte(s.t) ? " · " + ora(s.t) : "") · \(s.luna > 0.55 ? "CON LA LUNA" : "SENZA LUNA")",
                                frase: "le \(s.nome), stelle cadenti, \(notteDi(s.t))", astro: nil, forza: s.zhr > 40 ? 3 : 2))
            }
            // gli incontri: Luna e pianeti a meno di due gradi e mezzo, lontani dal Sole
            let B: [Pianeta] = [.luna, .mercurio, .venere, .marte, .giove, .saturno], passi = 24 * 45 / 2
            var pos: [[V3]] = B.map { _ in [] }
            for q in 0...passi {
                let t = MotoreCielo.tempo(ms + Double(q * 2) * ORA)
                for (i, b) in B.enumerated() { let v = Astronomy_GeoVector(b.corpo, t, ABERRATION); pos[i].append(V3(v.x, v.y, v.z).unitario) }
            }
            for i in 0..<B.count {
                for j in (i + 1)..<max(i + 1, B.count) {
                    for q in 1..<passi {
                        let x = MotoreCielo.angolo(pos[i][q], pos[j][q])
                        if x > 2.5 || x > MotoreCielo.angolo(pos[i][q - 1], pos[j][q - 1]) || x >= MotoreCielo.angolo(pos[i][q + 1], pos[j][q + 1]) { continue }
                        let t = ms + Double(q * 2) * ORA
                        if Astronomy_AngleFromSun(B[j].corpo, MotoreCielo.tempo(t)).angle < 18 { continue }
                        let a = d.pianeti[B[i].rawValue][0], b = d.pianeti[B[j].rawValue][0]
                        E.append(EventoCielo(t: t, nome: "\(a) accanto a \(b)", sotto: "\(sigla(t)) · \(P.virg(x))° DI DISTANZA", frase: "\(ilP(B[i])) accanto a \(b) \(ilGiorno(t))",
                                        astro: .pianeta(B[j]), forza: 2))
                    }
                }
            }
            for b in [Pianeta.marte, .giove, .saturno] {
                let r = Astronomy_SearchRelativeLongitude(b.corpo, 0, MotoreCielo.tempo(ms))
                guard r.status == ASTRO_SUCCESS else { continue }
                let t = MotoreCielo.ms(r.time), n = d.pianeti[b.rawValue][0]
                if vale(t, 120) { E.append(EventoCielo(t: t, nome: "\(n) al massimo", sotto: "\(sigla(t)) · PIÙ VICINO E LUMINOSO", frase: "\(n) al massimo \(ilGiorno(t))", astro: .pianeta(b), forza: 2)) }
            }
            let piena = Astronomy_SearchMoonPhase(180, MotoreCielo.tempo(ms), 40)
            if piena.status == ASTRO_SUCCESS {
                let t = MotoreCielo.ms(piena.time)
                E.append(EventoCielo(t: t, nome: "Luna piena", sotto: "\(sigla(t)) · \(ora(t))", frase: "la Luna piena \(ilGiorno(t))", astro: .pianeta(.luna), forza: 1))
            }
            var l = Astronomy_SearchLunarEclipse(MotoreCielo.tempo(ms))
            for _ in 0..<8 where l.status == ASTRO_SUCCESS {
                let t = MotoreCielo.ms(l.peak)
                if t > ms + 400 * GIORNO { break }
                if altezza(.luna, t) > 5 {
                    let c = l.kind == ECLIPSE_TOTAL ? "TOTALE" : l.kind == ECLIPSE_PARTIAL ? "PARZIALE" : "IN PENOMBRA"
                    E.append(EventoCielo(t: t, nome: "Eclissi di Luna", sotto: "\(sigla(t))\(anno(t)) · \(ora(t)) · \(c)", frase: "un'eclissi di Luna \(c.lowercased()) \(ilGiorno(t))\(anno(t))",
                                    astro: nil, forza: l.kind == ECLIPSE_PENUMBRAL ? 1 : 4))
                    break
                }
                l = Astronomy_NextLunarEclipse(l.peak)
            }
            let s = Astronomy_SearchLocalSolarEclipse(MotoreCielo.tempo(ms), oss)
            if s.status == ASTRO_SUCCESS {
                let t = MotoreCielo.ms(s.peak.time)
                if t < ms + 700 * GIORNO {
                    let giu = s.peak.altitude < 1, q = giu ? (s.partial_begin.altitude > 0 ? "al tramonto" : "all'alba") : "", p = P.tondo(s.obscuration * 100)
                    E.append(EventoCielo(t: t, nome: "Eclissi di Sole", sotto: "\(sigla(t))\(anno(t)) · \(giu ? q.uppercased() : "\(ora(t)) · COPERTO AL \(p)%")",
                                    frase: "l'eclissi \(delGiorno(t))\(anno(t)), \(giu ? q : "col Sole coperto al \(p) per cento")", astro: nil, forza: 4))
                }
            }
            var v = inOrdine(E) { confronta($0.t, $1.t) }
            while v.count > 7, let m = v.map(\.forza).min(), let i = v.lastIndex(where: { $0.forza == m }) { v.remove(at: i) }
            var detto = "Niente di speciale nei prossimi giorni, Sir."
            if let p = v.first {
                detto = "Il primo, Sir: \(p.frase)."
                let forte = inOrdine(Array(v.enumerated().dropFirst())) { a, b in a.element.forza != b.element.forza ? b.element.forza - a.element.forza : confronta(a.element.t, b.element.t) }.first
                if let f = forte { detto += " Il più bello: \(f.element.frase)." }
            }
            return NotizieCielo(detto: detto, voci: v.map { VoceCielo(astro: $0.astro, nome: $0.nome, sotto: $0.sotto, su: false, lume: 1) }, da: ms, a: ms)
        }
    }

    // MARK: Le nuvole (le ore del meteo vero: 0 sereno, 1 coperto)

    /// La prima riga di STANOTTE: quando è sereno. Nil se le ore non coprono la notte.
    func nuvole(_ ore: [(ms: Double, quanto: Double)]) -> VoceCielo? {
        let n = notte(), da0 = n.da - 40 * 60e3, a0 = n.a + 20 * 60e3
        let v: [(ms: Double, quanto: Double)] = ore.filter { $0.ms >= da0 && $0.ms <= a0 && $0.quanto.isFinite }.sorted { $0.ms < $1.ms }
        guard v.count >= 2 else { return nil }
        var somma = 0.0
        for x in v { somma += x.quanto }
        let media: Double = somma / Double(v.count) * 100, resto: String = n.buio ? "fino all'alba" : "tutta la notte"
        func ore24(_ ms: Double) -> Int { Int(ora(ms).prefix(2)) ?? 0 }
        func alle(_ ms: Double) -> String { let h = ore24(ms); return h == 0 ? "a mezzanotte" : h == 1 ? "all'1" : "alle \(h)" }
        func dalle(_ ms: Double) -> String { let h = ore24(ms); return h == 0 ? "da mezzanotte" : h == 1 ? "dall'1" : "dalle \(h)" }
        // il pezzo di sereno più lungo
        var da = 0, lungo = 0, i = 0
        while i < v.count {
            var j = i
            while j < v.count, v[j].quanto < 0.35 { j += 1 }
            if j - i > lungo { da = i; lungo = j - i }
            i = max(j, i + 1)
        }
        let nome: String
        if lungo == v.count { nome = "Sereno " + resto }
        else if lungo < 2 { nome = (media >= 75 ? "Coperto " : "Nuvoloso ") + resto }
        else if da == 0 { nome = "Sereno fino " + alle(v[lungo].ms) }
        else if da + lungo == v.count { nome = "Sereno \(dalle(v[da].ms)) all'alba" }
        else { nome = "Sereno \(dalle(v[da].ms)) \(alle(v[da + lungo].ms))" }
        return VoceCielo(astro: nil, nome: nome, sotto: "NUVOLE \(P.tondo(media))% · APPLE METEO", su: false, lume: 1)
    }

    // MARK: Cercare e allineare: le frasi

    /// «Ecco Giove, Sir, nel Leone.»
    func eccolo(_ a: Astro) -> String {
        switch a {
        case .costellazione, .satellite: return "Ecco \(chiama(a)), Sir."
        case .stella, .pianeta: return "Ecco \(chiama(a)), Sir, \(nel(casa(a)))."
        }
    }
    func segua(_ a: Astro) -> String { "\(P.maiu(chiama(a))), Sir: segua la freccia." }
    private func maschio(_ a: Astro) -> Bool { [.pianeta(.giove), .pianeta(.saturno), .pianeta(.marte), .pianeta(.mercurio), .pianeta(.sole)].contains(a) }
    /// «Allinea il cielo»: si tocca l'astro vero nella ripresa.
    func tocchi(_ a: Astro) -> String { "Inquadri \(chiama(a)) e \(maschio(a) ? "lo" : "la") tocchi sullo schermo, Sir." }
    func allineato(_ a: Astro) -> String { a == .pianeta(.luna) ? "Allineato sulla Luna, Sir." : "Allineato su \(nome(a)), Sir." }
    func altrove(_ a: Astro, piuSu: Bool) -> String { "Non è lì, Sir: \(chiama(a)) è più in \(piuSu ? "alto" : "basso")." }

    // MARK: Cercare per nome

    /// «Dov'è Giove?», «trovami la Stella Polare»: l'astro nominato nella frase (il nome più lungo vince).
    func trova(_ frase: String) -> Astro? {
        let f = " " + P.piega(frase) + " "
        if let q = d.indice.first(where: { f.contains(" \($0.nome) ") }) { return q.astro }
        for n in ordineOrbite { if let c = orbite[n]?.chi, f.contains(" \(P.piega(c.nome)) ") { return .satellite(n) } }
        return nil
    }
}
