import Foundation

// MARK: - 16.0 (35) · MARK XVI: «JARVIS, CHIAMAMI ALLE 8»
//
// Il signore, 21 dic: «aggiungiamo Jarvis che chiama al telefono»; mockup MARK XVI approvato («ok confermo»). Le frasi a voce
// della chiamata, uguali sull'iPhone e al polso: «chiamami tra un minuto», «chiamami alle 8 per la riunione», «annulla la chiamata
// delle 8». Qui solo testo e date (le prove della voce le provano sul codice vero); la chiamata la programma jarvis-app
// (ch_programma) e all'ora la fa squillare sull'iPhone. Gratis: niente cervello, niente modelli.
//
// 26 dic, il signore: «ottimizza e falle tutte quelle possibili». Si aggiungono «chiamami adesso», «ogni mattina alle 8» (o i giorni che dice,
// «tranne la domenica», «fino al 6 gennaio»), una data («il 28 alle 9»), «sposta la chiamata delle 8 alle 9», «domani non chiamarmi» (salta solo
// quel giorno) e, subito dopo la risposta di JARVIS, «no, alle 9», «spostala a lunedì», «annullala». Non le sa fare, e lo dice: ogni ora, ogni due
// settimane, ogni mese. Da jarvis-app: ch_voci, ch_programma (con `regola` o `adesso`), ch_annulla (con `ids` e `salta`), ch_sposta.

nonisolated enum ComandoChiamata {
    enum Richiesta: Equatable {
        /// `traMinuti`: detto «tra N minuti» (la frase dice solo l'ora); se no dice anche il giorno («domani alle 8:00»). `conData`: detto con la data.
        case chiama(Date, motivo: String, traMinuti: Bool, conData: Bool = false)
        /// 26 dic: «chiamami adesso»: l'iPhone squilla subito.
        case adesso(motivo: String)
        /// 26 dic: «chiamami ogni mattina alle 8», «dal lunedì al venerdì alle 7 e mezza», «ogni lunedì alle 9 fino al 31».
        case ogni(Fissa)
        /// L'ora detta (nil: «annulla la chiamata», vale se ce n'è una sola); i minuti solo se detti («delle 8 e mezza»).
        case annulla(ora: Int?, minuti: Int?)
        /// «Annulla tutte le chiamate»: tutte quelle in programma.
        case annullaTutte
        /// 26 dic: «domani non chiamarmi», «annulla la chiamata del 28», «annulla la chiamata di ogni mattina»: quella, o solo quei giorni.
        case togli(Quale)
        /// 26 dic: «sposta la chiamata delle 8 alle 9», «rimanda la chiamata di mezz'ora», «chiamami alle 9 invece che alle 8».
        case sposta(Quale, a: Dove)
        /// 22 dic (debug): «quando mi chiami?», «quali chiamate ho in programma?»: le dice l'app (il cervello non le conosce).
        case elenco
        /// 22 dic (debug): «chiamami», «chiamami stasera», «chiamami domani per la riunione»: manca l'ora, JARVIS la chiede. Prima andava
        /// al cervello, che le chiamate non le sa programmare (poteva dire di sì e non chiamare mai). Porta la frase, per completarla.
        case mancaOra(String)
        /// 26 dic: capita, ma JARVIS non la sa fare («chiamami ogni ora», «il 31 febbraio»): lo dice lui, il cervello non lo sa.
        case no(String)
    }

    /// Una chiamata fissa: i giorni (0 = domenica), la prima volta (da lì si legge l'ora), da quando e fino a quando se l'ha detto.
    nonisolated struct Fissa: Equatable, Sendable {
        var giorni: [Int]
        var prima: Date
        var dal = false
        var fino: Date? = nil
        var motivo = ""
    }

    /// Quale chiamata in programma: quello che ha detto per farla riconoscere (l'ora, il giorno, «di ogni mattina»). Vuoto: ce n'è una sola.
    nonisolated struct Quale: Equatable, Sendable {
        var ora: Int? = nil
        var minuti: Int? = nil
        /// L'inizio dei giorni detti: di una chiamata fissa si salta quel giorno e basta.
        var giorni: [Date] = []
        /// «Lunedì» detto di lunedì: è fra una settimana, ma se non c'è niente è oggi.
        var oOggi = false
        /// «Di ogni mattina», «fissa»: quella che si ripete, tutta. `nei`: solo se cade in questi giorni della settimana («del lunedì»).
        var fissa = false
        var nei: [Int] = []
        /// «La mattina», «di stasera»: a che punto della giornata.
        var parte: String? = nil
        /// Il giorno era in un'altra frase («domani ho la visita, non chiamarmi»): vale se quel giorno c'è una chiamata.
        var forse = false
        /// «Salta la chiamata»: di una fissa, solo la prossima.
        var salta = false
        /// «Le chiamate di domani»: tutte quelle che trova. Se no, più d'una: JARVIS chiede quale.
        var tutte = false
        /// Già scelta (dopo «Quale sposto?», o «spostala» appena programmata).
        var id: [Int] = []

        func con(_ x: Quale) -> Quale {
            Quale(ora: x.ora ?? ora, minuti: x.ora == nil ? minuti : x.minuti, giorni: giorni + x.giorni, oOggi: oOggi || x.oOggi, fissa: fissa || x.fissa, nei: nei + x.nei, parte: x.parte ?? parte,
                  forse: forse || x.forse, salta: salta || x.salta, tutte: tutte || x.tutte, id: id + x.id)
        }
    }

    /// Dove si sposta: un'ora, un giorno, tutti e due, o di quanto. `verso`: -1 «anticipa», +1 «rimanda», 0 non detto.
    nonisolated struct Dove: Equatable, Sendable {
        var ora: Int? = nil
        var minuti = 0
        /// «Alle 9 di sera», «alle 21», «alle 09:00»: non c'è da scegliere fra mattina e sera.
        var certa = false
        var giorno: Date? = nil
        /// Il giorno era un giorno della settimana («a martedì»): una chiamata di ogni lunedì passa al martedì.
        var settimana: Int? = nil
        /// «Di mezz'ora»: i minuti in più, o in meno.
        var di: Int? = nil
        /// «Tra un'ora»: i minuti da adesso.
        var tra: Int? = nil
        var verso = 0
        var parte: String? = nil
        /// «Chiamami alle 9 invece che alle 8»: se alle 8 non c'è niente, la chiamata si programma e basta.
        var seNo: Date? = nil
        var seNoFissa: Fissa? = nil
        var motivo = ""

        var detto: Bool { ora != nil || giorno != nil || di != nil || tra != nil }
        func con(_ x: Dove) -> Dove {
            var d = self
            if x.ora != nil { d.ora = x.ora; d.minuti = x.minuti; d.certa = x.certa }
            if x.giorno != nil { d.giorno = x.giorno; d.settimana = x.settimana }
            d.di = x.di ?? di
            d.tra = x.tra ?? tra
            d.parte = x.parte ?? parte
            if x.verso != 0 { d.verso = x.verso }
            return d
        }
        /// «Alle 9 di sera», «domani sera alle 9»: le 21, senza dubbi.
        var chiuso: Dove {
            guard let parte, let ora else { return self }
            var d = self
            d.ora = ComandoChiamata.diParte(ora, parte)
            d.certa = true
            d.parte = nil
            return d
        }
    }

    /// Una chiamata in programma, come la manda jarvis-app. `giorni` vuoto: una volta sola.
    nonisolated struct InProgramma: Equatable, Sendable {
        var id: Int
        var quando: Date
        var motivo = ""
        var giorni: [Int] = []
        var fino: String? = nil
        var salta: [String] = []

        init(id: Int, quando: Date, motivo: String = "", giorni: [Int] = [], fino: String? = nil, salta: [String] = []) {
            self.id = id
            self.quando = quando
            self.motivo = motivo
            self.giorni = giorni
            self.fino = fino
            self.salta = salta
        }

        init?(_ r: [String: Any]) {
            guard let id = (r["id"] as? NSNumber)?.intValue, let quando = ComandoChiamata.data(r["quando"]) else { return nil }
            let regola = r["regola"] as? [String: Any] ?? [:]
            self.init(id: id, quando: quando, motivo: r["motivo"] as? String ?? "", giorni: (regola["giorni"] as? [NSNumber] ?? []).map { $0.intValue },
                      fino: regola["fino"] as? String, salta: regola["salta"] as? [String] ?? [])
        }
    }

    static let frasiElenco: Set<String> = [
        "quando mi chiami", "a che ora mi chiami", "quando mi chiamerai", "a che ora mi chiamerai", "chiamate in programma",
        "le chiamate in programma", "quali chiamate ho in programma", "che chiamate ho in programma", "quali chiamate hai in programma",
        "che chiamate hai in programma", "quali chiamate ci sono in programma", "che chiamate ci sono in programma",
        "quali chiamate sono in programma", "ho chiamate in programma", "hai chiamate in programma", "ci sono chiamate in programma",
        "quali chiamate devi farmi", "che chiamate devi farmi", "quali chiamate mi devi fare", "che chiamate mi devi fare",
        "quando devi chiamarmi", "a che ora devi chiamarmi",
    ]

    static let imperativi: Set<String> = ["chiamami", "telefonami", "richiamami"]
    static let verbi: Set<String> = imperativi.union(["chiamarmi", "telefonarmi", "richiamarmi"])
    static let verbiConMi: Set<String> = ["chiami", "chiamerai", "chiamassi", "telefoni", "telefonerai", "telefonassi", "richiami", "richiamassi"]
    static let toglie: Set<String> = ["annulla", "cancella", "elimina", "togli", "disdici", "annullami", "cancellami", "salta", "saltami"]
    static let nomi: Set<String> = ["chiamata", "chiamate", "telefonata", "telefonate"]
    static let numeri: [String: Int] = [
        "un": 1, "uno": 1, "una": 1, "due": 2, "tre": 3, "quattro": 4, "cinque": 5, "sei": 6, "sette": 7, "otto": 8, "nove": 9,
        "dieci": 10, "undici": 11, "dodici": 12, "tredici": 13, "quattordici": 14, "quindici": 15, "sedici": 16, "diciassette": 17,
        "diciotto": 18, "diciannove": 19, "venti": 20, "trenta": 30, "quaranta": 40, "cinquanta": 50,
    ]
    static let cortesie: Set<String> = ["favore", "piacere", "cortesia"]
    static let giorni = ["domenica", "lunedi", "martedi", "mercoledi", "giovedi", "venerdi", "sabato"]
    static let giorniDetti: Set<String> = Set(giorni).union(["oggi", "stasera", "stanotte", "stamattina", "domani", "domattina", "dopodomani"])
    static let parti: Set<String> = ["mattina", "mattino", "pomeriggio", "sera", "notte"]

    /// Una parola che dice quando («domani», «alle», «8», «mezz'ora»): non dice chi chiama.
    static func diTempo(_ p: String) -> Bool {
        if eGiorno(p) || eRipetuta(p) || parti.contains(p) || p.contains(":") { return true }
        if numero(p) != nil { return !["un", "uno", "una"].contains(p) }
        return ["adesso", "ora", "ore", "subito", "alle", "all", "tra", "fra", "verso", "minuto", "minuti", "mezzogiorno", "mezzanotte", "mezza", "mezzo", "mezz",
                "mezzora", "quarto", "quarti"].contains(p)
    }

    /// Le parole della frase: minuscole, senza accenti né punteggiatura (restano solo i due punti di «8:30»), senza «Jarvis» davanti.
    /// `pause`: con un «§» dove c'è una virgola o un punto.
    static func parole(_ frase: String, pause: Bool = false) -> [String] {
        let nuda = frase.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased()
            .replacingOccurrences(of: "%", with: " percento ")
            .replacingOccurrences(of: #"(?<![0-9/])([0-3]?[0-9])/(0?[1-9]|1[0-2])(?![0-9/])"#, with: "$1 m$2", options: .regularExpression)      // «28/12»
        var t = (pause ? nuda.replacingOccurrences(of: "[,.;!?…]+(?![0-9])", with: " § ", options: .regularExpression) : nuda)
            .replacingOccurrences(of: pause ? "[^a-z0-9:§]+|(?<![0-9]):|:(?![0-9])" : "[^a-z0-9:]+|(?<![0-9]):|:(?![0-9])", with: " ", options: .regularExpression)
            .split(separator: " ").map(String.init)
        while let p = t.first, ["ehi", "ok", "hey", "jarvis", "giarvis", "jervis", "§"].contains(p) { t.removeFirst() }
        return t
    }

    /// A quale pezzo della frase appartiene ogni parola di `t` (i pezzi li dividono virgole e punti); tutte 0 se non torna il conto.
    static func pezzi(_ frase: String, _ t: [String], intervalli: Bool = true) -> [Int] {
        var n = 0, dove: [Int] = [], parole: [String] = []
        for p in comeChiamami(ComandoChiamata.parole(frase, pause: true), intervalli: intervalli) {
            if p == "§" { n += 1 } else { dove.append(n); parole.append(p) }
        }
        return parole == t ? dove : t.map { _ in 0 }
    }

    /// 22 dic (debug): «mi puoi chiamare tra venti minuti», «fammi una chiamata alle 9», «svegliami con una chiamata alle 7» sono
    /// «chiamami…» (andavano al cervello, che non le sa programmare). «Fammi una chiamata a Bea» no: è per lei. 26 dic: in qualunque punto
    /// della frase («domani mi puoi chiamare alle 8?», «svegliami alle 7 con una chiamata»).
    static func comeChiamami(_ frase: [String], intervalli: Bool = true) -> [String] {
        var t = frase
        func dove(_ modi: [String]) -> Range<Int>? {
            for m in modi {
                let p = m.split(separator: " ").map(String.init)
                if let i = t.indices.first(where: { t[$0...].starts(with: p) }) { return i..<(i + p.count) }
            }
            return nil
        }
        if let d = dove(["dopo domani", "domani l altro"]) { t.replaceSubrange(d, with: ["dopodomani"]) }
        if let d = dove(["subito dopo cena", "dopo cena"]) { t.replaceSubrange(d, with: ["stasera"]) }
        // «mi puoi chiamare», «non mi devi più chiamare», «non mi chiamare» → «puoi chiamarmi», «non devi più chiamarmi», «non chiamarmi»
        let aiuti: Set<String> = ["puoi", "potresti", "devi", "dovresti", "vuoi", "piu", "anche", "pure"]
        let conMi = ["chiamare": "chiamarmi", "telefonare": "telefonarmi", "richiamare": "richiamarmi"]
        for i in t.indices where t[i] == "mi" {
            guard let j = t[(i + 1)...].firstIndex(where: { !aiuti.contains($0) }), let v = conMi[t[j]] else { continue }
            t[j] = v
            t.remove(at: i)
            break
        }
        if let s = t.firstIndex(of: "svegliami"), let c = dove(["con una chiamata", "con una telefonata", "con uno squillo", "al telefono"]), c.lowerBound > s {
            t.removeSubrange(c)
            t[s] = "chiamami"
        }
        if let c = dove(["puoi farmi una chiamata", "puoi farmi una telefonata", "mi fai una chiamata", "mi fai una telefonata", "mi fai uno squillo",
                         "fammi una chiamata", "fammi una telefonata", "fammi uno squillo"]) {
            let a = c.upperBound
            if a < t.count, ["a", "ad", "al", "alla", "con"].contains(t[a]), ora(t, da: a + 1) == nil, dettaAParole(t, da: a + 1) == nil, dataDetta(t, da: a + 1) == nil { return conGiorni(t, intervalli: intervalli) }
            t.replaceSubrange(c, with: ["chiamami"])
        }
        return conGiorni(t, intervalli: intervalli)
    }

    // MARK: 26 dic: «ogni mattina», «il 28»
    //
    // Il signore: «falle tutte». Prima di guardare la frase, i giorni detti con più parole diventano una parola sola, così il resto del codice li tratta
    // come tratta «domani»: «il 28 dicembre» → «28/12», «il 28» → «28/», «lunedì 28» → «28/#1» (0 = domenica); «ogni lunedì e giovedì» → «@14»,
    // «ogni mattina» → «@0123456 mattina», «tranne la domenica» → «!0». «@s»: «ogni settimana», il giorno è a parte; «@?»: «ogni ora», «ogni mese».

    static let mesi = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"]

    /// Una parola che dice un giorno solo: «domani», «lunedì», «28/12».
    static func eGiorno(_ p: String) -> Bool { giorniDetti.contains(p) || p.contains("/") || p == "weekend" || p == "sett+" }
    /// «@12345», «!0»: i giorni di una chiamata che si ripete.
    static func eRipetuta(_ p: String) -> Bool { p.hasPrefix("@") || p.hasPrefix("!") }
    /// Il giorno della settimana, anche al plurale («i sabati», «le domeniche»).
    static func settimana(_ p: String) -> Int? { giorni.firstIndex(of: p) ?? ["domeniche": 0, "sabati": 6][p] }

    /// `intervalli`: «dal lunedì al venerdì» sono tutti quei giorni (no per «sposta la chiamata da lunedì a martedì»).
    static func conGiorni(_ frase: [String], intervalli: Bool = true) -> [String] {
        var t: [String] = [], i = 0
        while i < frase.count {
            if let d = dettaAParole(frase, da: i) ?? dataDetta(frase, da: i) {
                t.append(d.parola)
                i = d.fine
            } else if let r = ripetuta(frase, da: i, intervalli: intervalli) {
                t += r.parole
                i = r.fine
            } else if i + 1 < frase.count, ["week end", "fine settimana"].contains("\(frase[i]) \(frase[i + 1])") {
                t.append("weekend")
                i += 2
            } else {
                t.append(frase[i] == "finesettimana" ? "weekend" : frase[i])
                i += 1
            }
        }
        return t
    }

    /// «Il prossimo lunedì» → «lunedi»; «la prossima settimana» → «sett+» (il giorno è a parte); le feste: «a Capodanno» → «1/1».
    static func dettaAParole(_ t: [String], da i: Int) -> (parola: String, fine: Int)? {
        func p(_ k: Int) -> String { t.indices.contains(k) ? t[k] : "" }
        let k = ["il", "la", "nella", "della"].contains(p(i)) ? i + 1 : i
        if p(k) == "prossimo", giorni.contains(p(k + 1)) { return (p(k + 1), k + 2) }
        if giorni.contains(p(k)), p(k + 1) == "prossimo" { return (p(k), k + 2) }
        if [["prossima", "settimana"], ["settimana", "prossima"]].contains([p(k), p(k + 1)]) { return ("sett+", k + 2) }
        let g = t[i...].starts(with: ["il", "giorno", "di"]) ? i + 3 : i
        if t[g...].starts(with: ["il", "primo", "dell", "anno"]) { return ("1/1", g + 4) }
        if t[g...].starts(with: ["santo", "stefano"]) { return ("26/12", g + 2) }
        if t[g...].starts(with: ["san", "silvestro"]) { return ("31/12", g + 2) }
        // «a Natale», «di Natale», «per Capodanno»: con la preposizione («Natale» da solo può essere un nome)
        guard g > i || (i > 0 && ["a", "di", "per", "da", "entro"].contains(p(i - 1))) else { return nil }
        return ["natale": "25/12", "capodanno": "1/1", "epifania": "6/1", "befana": "6/1", "ferragosto": "15/8"][p(g)].map { ($0, g + 1) }
    }

    /// La data che comincia da `i`: «il 28», «28 dicembre», «il primo gennaio», «lunedì 28», «il 3 del mese prossimo». Senza il mese ci vuole l'articolo o
    /// il giorno della settimana, e che il numero non conti altro («prendo il 14», «il 20 per cento»).
    static func dataDetta(_ t: [String], da i: Int) -> (parola: String, fine: Int)? {
        func p(_ k: Int) -> String { t.indices.contains(k) ? t[k] : "" }
        var j = i
        let dow = giorni.firstIndex(of: p(j))
        if dow != nil { j += 1 }
        var articolo = i > 0 && ["del", "dell", "al", "dal", "dall", "giorno"].contains(p(i - 1))      // «all'8» senza il mese resta l'ora
        if ["il", "l"].contains(p(j)) { articolo = true; j += 1 }
        if p(j) == "giorno" { articolo = true; j += 1 }
        let primo = p(j) == "primo"
        guard let n = primo ? 1 : ["un", "uno", "una"].contains(p(j)) ? nil : numero(p(j)), (1...31).contains(n) else { return nil }
        var k = j + 1
        if p(k) == "di", mese(p(k + 1)) != nil { k += 1 }
        if let m = mese(p(k)) {
            k += 1
            if ["del", "dell"].contains(p(k)), p(k + 1).count == 4, Int(p(k + 1)) != nil { k += 1 }
            if p(k).count == 4, let anno = Int(p(k)), (2020...2100).contains(anno) { return ("\(n)/\(m)/\(anno)", k + 1) }
            return ("\(n)/\(m)", k)
        }
        guard articolo || dow != nil else { return nil }
        let resto = t[min(k, t.count)...]
        if resto.starts(with: ["del", "mese", "prossimo"]) || resto.starts(with: ["del", "prossimo", "mese"]) { return ("\(n)/+", k + 3) }
        if resto.starts(with: ["di", "questo", "mese"]) { return ("\(n)/", k + 3) }
        if resto.starts(with: ["del", "mese"]) { return ("\(n)/", k + 2) }
        if primo, !["", "§", "alle", "all"].contains(p(k)), !(p(k) == "a" && p(k + 1).hasPrefix("mezz")) { return nil }      // «il primo treno», «il primo a chiamarmi»
        let altro: Set<String> = ["per", "percento", "cento", "euro", "gradi", "minuti", "minuto", "ore", "ora", "volte", "persone", "su", "punti", "chili", "kg", "metri", "km", "anni", "piano", "livello"]
        if altro.contains(p(k)), p(k) != "per" || ["cento", "percento"].contains(p(k + 1)) { return nil }
        let mezzi: Set<String> = ["prendo", "prendere", "prendi", "prendiamo", "aspetto", "aspettiamo", "perso", "perdo", "passa", "tram", "autobus", "bus", "filobus", "metro", "numero",
                                  "treno", "linea", "volo", "stanza", "camera", "civico", "interno", "binario", "piano", "canale", "col", "con", "sul"]
        if i > 0, dow == nil, mezzi.contains(p(i - 1)) { return nil }
        if dow != nil, p(k) == "e" || p(k) == "meno" { return nil }                                       // «lunedì 8 e mezza»: è l'ora
        return ("\(n)/" + (dow.map { "#\($0)" } ?? ""), k)
    }

    static func mese(_ p: String) -> Int? {
        if let m = mesi.firstIndex(of: p) { return m + 1 }
        return p.hasPrefix("m") ? Int(p.dropFirst()).flatMap { (1...12).contains($0) ? $0 : nil } : nil
    }

    /// I giorni della settimana detti in fila: «lunedì», «lunedì, mercoledì e venerdì», «il sabato e la domenica», «weekend». La fila finisce con una «e»:
    /// in «ogni lunedì, venerdì ho l'esame» vale solo il primo.
    static func inFila(_ t: [String], da i: Int) -> (giorni: Set<Int>, fine: Int)? {
        func p(_ k: Int) -> String { t.indices.contains(k) ? t[k] : "" }
        var voci: [(giorni: Set<Int>, fine: Int, conE: Bool)] = []
        var j = i, conE = false
        while j < t.count {
            if let g = settimana(t[j]) { voci.append((giorni: [g], fine: j + 1, conE: conE)) }
            else if ["weekend", "finesettimana"].contains(t[j]) { voci.append((giorni: [0, 6], fine: j + 1, conE: conE)) }
            else if (t[j] == "week" && p(j + 1) == "end") || (t[j] == "fine" && p(j + 1) == "settimana") { voci.append((giorni: [0, 6], fine: j + 2, conE: conE)) }
            else if ["e", "ed"].contains(t[j]) { conE = true; j += 1; continue }
            else if ["il", "la", "i", "le", "ogni", "tutti", "tutte", "nel", "nei", "di", "§"].contains(t[j]) { j += 1; continue }
            else { break }
            j = voci[voci.count - 1].fine
            conE = false
        }
        guard !voci.isEmpty else { return nil }
        let ultima = voci.lastIndex(where: { $0.conE }) ?? 0
        return (voci[...ultima].reduce(into: Set<Int>()) { $0.formUnion($1.giorni) }, voci[ultima].fine)
    }

    /// Da `i` comincia un «ogni…», un «tranne…»? Le parole che lo sostituiscono e dove finisce. Nil: non è un tempo («ogni volta», «tutti i clienti»).
    static func ripetuta(_ t: [String], da i: Int, intervalli: Bool = true) -> (parole: [String], fine: Int)? {
        func p(_ k: Int) -> String { t.indices.contains(k) ? t[k] : "" }
        func parola(_ segno: String, _ g: Set<Int>) -> String { segno + g.sorted().map { String($0) }.joined() }
        let sempre = "@0123456", feriali = "@12345"
        func diLavoro(_ k: Int) -> Int? { ["ferial", "lavorativ"].contains(where: { p(k).hasPrefix($0) }) ? k + 1 : p(k) == "di" && p(k + 1) == "lavoro" ? k + 2 : nil }
        // «dal lunedì al venerdì», «da lunedì a venerdì»
        if intervalli, ["da", "dal", "dalla"].contains(p(i)), let a = settimana(p(i + 1)), ["a", "al", "alla"].contains(p(i + 2)), let b = settimana(p(i + 3)), dataDetta(t, da: i + 3) == nil {
            return ([parola("@", Set((0...((b - a + 7) % 7)).map { (a + $0) % 7 }))], i + 4)
        }
        // «tranne la domenica», «a parte il weekend», «sabato e domenica esclusi»
        let tranne = ["tranne", "eccetto", "salvo", "meno", "fuorche"].contains(p(i)) || p(i).hasPrefix("esclus") ? i + 1 : p(i) == "a" && p(i + 1) == "parte" ? i + 2 : -1
        if tranne > 0, let g = inFila(t, da: tranne) { return ([parola("!", g.giorni)], g.fine) }
        let articolo = ["il", "la", "i", "le"].contains(p(i))
        if settimana(p(articolo ? i + 1 : i)) != nil, let g = inFila(t, da: i), p(g.fine).hasPrefix("esclus") { return ([parola("!", g.giorni)], g.fine + 1) }
        // «nei giorni feriali», «i giorni lavorativi», «nei weekend»
        let k0 = ["nei", "i"].contains(p(i)) ? i + 1 : i
        if p(k0) == "giorni", let fine = diLavoro(k0 + 1) { return ([feriali], fine) }
        if k0 > i, settimana(p(k0)) == nil, let g = inFila(t, da: k0), g.giorni == [0, 6] { return ([parola("@", g.giorni)], g.fine) }
        // «il lunedì alle 9», «la domenica», «il sabato e la domenica»: di solito, cioè tutte le settimane. «Il lunedì prossimo» no
        if articolo, settimana(p(i + 1)) != nil, i == 0 || !["prossimo", "primo", "ultimo", "quel", "questo"].contains(p(i - 1)), let g = inFila(t, da: i),
           !["prossimo", "prossima", "successivo", "seguente", "dopo", "scorso", "scorsa", "passato", "di", "del", "che", "santo"].contains(p(g.fine)), numero(p(g.fine)) == nil {
            return ([parola("@", g.giorni)], g.fine)
        }
        // «chiamami la mattina alle 8», «la sera chiamami alle 10»: attaccato alla richiesta vuol dire tutte le mattine
        if ["la", "il"].contains(p(i)), parti.contains(p(i + 1)), !["di", "del", "dopo", "seguente", "successiva", "prima"].contains(p(i + 2)),
           imperativi.contains(p(i + 2)) || (i > 0 && (verbi.contains(p(i - 1)) || verbiConMi.contains(p(i - 1)))) { return ([sempre, p(i + 1)], i + 2) }
        if p(i) == "a", p(i + 1) == "giorni", p(i + 2) == "alterni" { return (["@?"], i + 3) }
        if t[i...].starts(with: ["un", "giorno", "si"]), let no = t[i...].prefix(8).lastIndex(of: "no") { return (["@?"], no + 1) }
        // «ogni…», «tutti i…», «tutte le…»
        var k = i + 1
        if p(i) == "ogni" { while ["singolo", "singola", "santo", "santa"].contains(p(k)) { k += 1 } }
        else if ["tutti", "tutte"].contains(p(i)) { if ["i", "le", "gli"].contains(p(k)) { k += 1 } }
        else { return nil }
        switch p(k) {
        case "giorno", "giorni": return diLavoro(k + 1).map { ([feriali], $0) } ?? ([sempre], k + 1)
        case "mattina", "mattine", "mattino", "mattini": return ([sempre, "mattina"], k + 1)
        case "pomeriggio", "pomeriggi": return ([sempre, "pomeriggio"], k + 1)
        case "sera", "sere": return ([sempre, "sera"], k + 1)
        case "notte", "notti": return ([sempre, "notte"], k + 1)
        case "settimana", "settimane": return (["@s"], k + 1)
        case "ora", "ore", "minuto", "minuti", "mezz", "mezzora", "quarto", "mese", "mesi", "anno", "anni": return (["@?"], k + 1)
        default:
            if let g = inFila(t, da: k) { return ([parola("@", g.giorni)], g.fine) }
            return numero(p(k)) != nil && ["giorno", "giorni", "settimana", "settimane", "ora", "ore", "minuti", "mesi"].contains(p(k + 1)) ? (["@?"], k + 2) : nil
        }
    }

    static func numero(_ p: String) -> Int? {
        if let n = Int(p) ?? numeri[p] { return n }
        // 26 dic: «ventiquattro», «trentadue», «quarantuno»
        for (d, n) in [("vent", 20), ("trent", 30), ("quarant", 40), ("cinquant", 50)] where p.hasPrefix(d) {
            if let u = numeri[String(p.dropFirst(d.count).drop(while: { $0 == "i" || $0 == "a" }))], u < 10 { return n + u }
        }
        return nil
    }

    /// L'ora detta a partire da `i`: «8», «8:30», «otto», «20», «8 e mezza», «8 e un quarto», «8 meno un quarto», «8 meno dieci», «8 e 30»,
    /// «mezzogiorno», «mezzanotte». `minuti` è nil se non li ha detti. `fine`: la parola dopo l'ora.
    static func ora(_ t: [String], da i: Int) -> (ora: Int, minuti: Int?, fine: Int)? {
        guard i < t.count else { return nil }
        let p = t[i]
        if p == "ore" { return ora(t, da: i + 1) }
        var h: Int, m: Int? = nil
        if p == "mezzogiorno" { h = 12 } else if p == "mezzanotte" { h = 0 }
        else if p.contains(":") {
            let x = p.split(separator: ":").map(String.init)
            guard x.count == 2, let a = Int(x[0]), let b = Int(x[1]), (0...59).contains(b) else { return nil }
            h = a; m = b
        } else if let n = numero(p), p != "un" { h = n } else { return nil }
        guard (0...23).contains(h) else { return nil }
        var j = i + 1
        if m == nil, j < t.count {
            let a = t[j], b = j + 1 < t.count ? t[j + 1] : "", c = j + 2 < t.count ? t[j + 2] : ""
            if a == "e", b == "mezza" || b == "mezzo" { m = 30; j += 2 }
            else if a == "e", b == "un" || b == "1", c == "quarto" { m = 15; j += 3 }
            else if a == "e", b == "quarto" { m = 15; j += 2 }
            else if a == "e", b == "tre", c == "quarti" { m = 45; j += 3 }
            else if a == "e", let n = numero(b), b != "un", (0...59).contains(n) { m = n; j += 2 }
            else if a == "meno", b == "un" || b == "1", c == "quarto" { h = (h + 23) % 24; m = 45; j += 3 }
            else if a == "meno", let n = numero(b), (1...59).contains(n) { h = (h + 23) % 24; m = 60 - n; j += 2 }      // 26 dic: «alle 8 meno dieci» (era alle 8)
            else if a.count == 2, let n = Int(a), (0...59).contains(n) { m = n; j += 1 }      // «alle 8 30»
            if m != nil, j < t.count, t[j] == "minuti" { j += 1 }
        }
        return (h, m, j)
    }

    /// «tra un minuto», «fra 10 minuti», «tra mezz'ora», «tra un quarto d'ora», «tra un'ora e mezza», «tra 2 ore»: i minuti. 26 dic: anche
    /// «tra un'ora e un quarto», «tra due ore e venti» (perdeva i minuti), «tra una mezz'ora», «tra un'oretta», «tra una decina di minuti».
    static func traQuanto(_ t: [String], da i: Int) -> Int? { durataDetta(t, da: i)?.minuti }

    /// La stessa, con la parola dove finisce.
    static func durataDetta(_ t: [String], da i: Int) -> (minuti: Int, fine: Int)? {
        var i = i
        if i < t.count, t[i] == "circa" { i += 1 }
        if i + 1 < t.count, t[i] == "una", t[i + 1].hasPrefix("mezz") { i += 1 }
        guard i < t.count else { return nil }
        let p = t[i], dopo = i + 1 < t.count ? t[i + 1] : "", terza = i + 3 < t.count ? t[i + 3] : ""
        if p == "mezzora" || p == "mezzoretta" { return (30, i + 1) }
        if p.hasPrefix("mezz") && (dopo == "ora" || dopo == "oretta") { return (30, i + 2) }
        let quarto = t[min(i + 2, t.count)...].starts(with: ["d", "ora"]) ? i + 4 : i + 2
        if (p == "un" || p == "1") && dopo == "quarto" { return (15, quarto) }
        if (p == "tre" || p == "3") && dopo == "quarti" { return (45, quarto) }
        if let n = ["paio": 2, "decina": 10, "quindicina": 15, "ventina": 20, "trentina": 30, "quarantina": 40][dopo] {
            return terza.hasPrefix("minut") ? (n, i + 4) : terza == "ore" ? (n * 60, i + 4) : nil
        }
        guard let n = numero(p), (1...100_000).contains(n), i + 1 < t.count else { return nil }      // 22 dic: un numero assurdo non fa traboccare il conto
        switch dopo {
        case "minuto", "minuti", "min", "minutino", "minutini": return (n, i + 2)
        case "ora", "ore", "oretta":
            guard i + 3 < t.count, t[i + 2] == "e" else { return (n * 60, i + 2) }
            let quarta = i + 4 < t.count ? t[i + 4] : ""
            if terza == "mezza" || terza == "mezzo" { return (n * 60 + 30, i + 4) }
            if quarta == "quarto" { return (n * 60 + 15, i + 5) }
            if quarta == "quarti" { return (n * 60 + 45, i + 5) }
            guard let m = numero(terza), (1...59).contains(m) else { return (n * 60, i + 2) }
            return (n * 60 + m, quarta.hasPrefix("minut") ? i + 5 : i + 4)
        default: return nil
        }
    }

    // MARK: 26 dic: chi deve chiamare, il «non», il giorno
    //
    // «Scrivi a Matteo di chiamarmi alle 9», «domani non chiamarmi alle 8» e «non adesso, chiamami alle 8» diventavano la cosa sbagliata.
    // Si guarda chi regge «chiamami». Nel dubbio la chiamata è di JARVIS, che la dice a voce: al cervello andrebbe persa in silenzio.

    /// Quello che segue è per un altro: «digli di chiamarmi», «rispondile che può chiamarmi».
    static let aUnAltro: Set<String> = [
        "digli", "dille", "diglielo", "scrivigli", "scrivile", "chiedigli", "chiedile", "domandagli", "domandale", "rispondigli", "rispondile", "mandagli",
        "mandale", "inviagli", "inviale", "avvisalo", "avvisala", "avvertilo", "avvertila", "ricordagli", "ricordale", "fagli", "falle",
    ]
    static let scrivere: Set<String> = ["scrivi", "rispondi", "chiedi", "manda", "invia", "avvisa", "avverti", "aggiungi", "aggiungici"]
    /// Parla a JARVIS: «puoi chiamarmi», «ricordati di chiamarmi».
    static let aJarvis: Set<String> = [
        "puoi", "potresti", "devi", "dovresti", "vuoi", "riesci", "provi", "prova", "vedi", "cerca", "ricordati", "ricordarti", "ricorda", "dimenticarti",
        "dimenticare", "scordarti", "scordare", "raccomando", "voglio", "vorrei", "prego", "chiedo", "serve", "bisogno", "va",
    ]
    static let unAltro: Set<String> = [
        "deve", "dovra", "dovrebbe", "doveva", "puo", "potra", "potrebbe", "poteva", "vuole", "vorrebbe", "voleva", "devono", "possono", "dovrebbero",
        "potrebbero", "vogliono",
    ]
    static let evita: Set<String> = ["evita", "evitare", "smetti", "smettila", "smettere", "basta", "dimentica", "dimenticati", "scorda", "scordati"]
    /// Saluti, cortesie, parolette: non dicono chi chiama.
    static let parolette: Set<String> = cortesie.union([
        "jarvis", "giarvis", "jervis", "sir", "tu", "te", "lei", "mi", "ti", "a", "di", "che", "e", "ma", "per", "poi", "anche", "pure", "piu", "almeno", "magari",
        "gentilmente", "senti", "senta", "scusa", "scusi", "ok", "bene", "allora", "si", "no", "grazie", "ciao", "buongiorno", "buonasera", "buonanotte",
        "le", "un", "una", "d", "meno", "circa", "del", "nel", "questa", "questo", "dopo", "tardi", "ancora", "diciamo", "direi", "facciamo",
    ])
    /// Parole che non fanno un'altra frase: saluti, «puoi», i quando.
    static func neutra(_ p: String) -> Bool {
        parolette.contains(p) || aJarvis.contains(p) || diTempo(p) || ["non", "se", "oretta", "mezzoretta", "paio", "decina", "ventina", "poco", "po"].contains(p)
    }

    /// Deve chiamare un altro («scrivi a Matteo di chiamarmi alle 9», «Matteo deve chiamarmi alle 9», «voglio che Bea mi chiami alle 9») o non è
    /// una richiesta («perché mi chiami alle 9?», «dovevi chiamarmi alle 8»). «Vado a dormire, chiamami alle 7» è per JARVIS.
    static func nonPerJarvis(_ t: [String], verbo v: Int, pezzo: [Int]) -> Bool {
        let imperativo = imperativi.contains(t[v])
        func p(_ k: Int) -> String { t.indices.contains(k) ? t[k] : "" }
        func aChi(_ k: Int) -> Bool { ["a", "ad", "al", "alla", "allo"].contains(p(k)) && k + 1 < v && !diTempo(p(k + 1)) }
        // `g`: la parola che regge la chiamata («puoi chiamarmi», «ricordati di chiamarmi», «Matteo deve chiamarmi»)
        let g = t[..<v].lastIndex(where: { !parolette.contains($0) && !diTempo($0) })
        // «scrivi a Bea che arrivo e chiamami alle 8», «…e non dimenticarti di chiamarmi alle 8»: due richieste, la seconda è per lui
        var capo = imperativo ? (p(v - 1) == "raccomando" ? v - 1 : v) : t[v] == "mi" ? v : -1
        if !imperativo, let g, aJarvis.contains(t[g]) { capo = g }
        while ["non", "ti", "mi", "ho"].contains(p(capo - 1)) { capo -= 1 }
        if ["e", "poi"].contains(p(capo - 1)) { return false }
        for k in 0..<v {
            if aUnAltro.contains(t[k]) || ((["di", "ricorda"].contains(t[k]) || (t[k] == "messaggio" && t[..<k].allSatisfy({ parolette.contains($0) }))) && aChi(k + 1)) { return true }      // «di' a Matteo…»
            if scrivere.contains(t[k]), !imperativo || k == v - 1 || (t[k] != "aggiungi" && (k..<v).contains(where: { aChi($0) })) { return true }      // «scrivi a Bea: chiamami alle 9»
        }
        // «Bea mi ha scritto chiamami domani» racconta quello che ha detto lei; con la virgola («Bea mi ha scritto, chiamami alle 8») sono due cose
        if imperativo {
            guard let g, pezzo[g] == pezzo[v] else { return false }
            return ["dice", "scrive", "risponde"].contains(t[g]) || (["detto", "scritto", "risposto"].contains(t[g]) && ["ha", "hanno", "aveva"].contains(p(g - 1)))
        }
        guard let g else { return false }
        if aJarvis.contains(t[g]) { return ["perche", "mai"].contains(p(g - 1)) }      // «perché devi chiamarmi alle 9?»
        if ["perche", "mai", "dovevi", "potevi"].contains(t[g]) { return true }
        if unAltro.contains(t[g]) { return t[..<g].contains(where: { !parolette.contains($0) && !diTempo($0) && !aJarvis.contains($0) }) }
        // «ha promesso di chiamarmi», «ti avevo detto di chiamarmi»; «fai sapere a Matteo di chiamarmi», «puoi dirle che mi chiami»
        if ["di", "che"].contains(p(g + 1)), ["ha", "hanno", "aveva", "avevano", "avevo", "avevi"].contains(p(g - 1)) || aChi(g - 1) || aChi(g - 2)
            || ["rgli", "rle", "rlo", "rla"].contains(where: { t[g].hasSuffix($0) }) { return true }
        // «voglio che Matteo mi chiami»: fra «che» e «mi» c'è un nome, non un'altra frase («so che ho la riunione, mi chiami alle 8?»)
        guard let c = t[..<g].lastIndex(of: "che"), pezzo[c] == pezzo[v] else { return false }
        let mezzo = t[(c + 1)...g].filter { !parolette.contains($0) && !diTempo($0) && $0 != "non" }
        let altraFrase: Set<String> = ["ho", "devo", "sono", "vado", "esco", "parto", "abbiamo", "c", "ce", "sta", "ha", "arriva", "comincia", "inizia", "parte"]
        return (1...3).contains(mezzo.count) && altraFrase.isDisjoint(with: mezzo)
    }

    /// Il «non» è della chiamata: «non chiamarmi alle 8», «per favore non chiamarmi», «non voglio che mi chiami». Non lo è in «non dimenticarti di
    /// chiamarmi», «non è che mi chiami alle 8?», «non adesso, chiamami alle 8», «non ho sonno, mi chiami alle 9?». Vale come un «non» anche
    /// «evita di chiamarmi alle 8». Restituisce dov'è.
    static func negata(_ t: [String], verbo v: Int, domanda: Bool) -> Int? {
        guard !imperativi.contains(t[v]) else { return nil }
        guard let n = t[..<v].lastIndex(of: "non") else {
            return t[..<v].lastIndex(where: { !parolette.contains($0) && !diTempo($0) }).flatMap { evita.contains(t[$0]) ? $0 : nil }
        }
        // «perché non mi chiami alle 8?», «se non mi chiami alle 8 non mi sveglio» chiedono; «è meglio se non mi chiami alle 8» no
        let davanti = n > 0 ? t[n - 1] : ""
        guard davanti != "perche", davanti != "se" || (n > 1 && t[n - 2] == "meglio"), n + 1 == v || !diTempo(t[n + 1]) else { return nil }
        let vuote: Set<String> = ["mi", "ti", "tu", "piu", "pure", "mica", "proprio", "assolutamente", "il"]
        var m = t[(n + 1)..<v].filter { !vuote.contains($0) && !diTempo($0) }
        if m.starts(with: ["e", "che"]) || m.contains(where: { $0 == "potresti" || $0.hasPrefix("dimentic") || $0.hasPrefix("scord") }) { return nil }
        guard let u = m.last else { return n }
        // fra «non» e la chiamata una parola sola la regge («non voglio che», «non c'è bisogno di»); di più è un'altra frase («non ho sonno, ricordati di»)
        let legata = ["a", "di", "che"].contains(u)
        if legata { m.removeLast() }
        while let a = m.first, ["ho", "c", "ce", "e"].contains(a) { m.removeFirst() }
        let regge = m.count == 1 && (legata || (["devi", "dovresti", "puoi", "serve", "occorre"].contains(u) && !(u == "puoi" && domanda)))
        return regge ? n : nil
    }

    /// L'ora che comincia dopo la parola `k` («alle 8»); se subito dopo ci ripensa («alle 8, no, alle 9») vale la seconda. `posto`: la sua parola.
    static func oraDopo(_ t: [String], _ k: Int, _ quali: Set<String>) -> (ora: Int, minuti: Int?, fine: Int, posto: Int)? {
        guard let o = ora(t, da: k + 1) else { return nil }
        if o.fine < t.count, ["no", "anzi", "meglio", "scusa"].contains(t[o.fine]),
           let j = (o.fine..<min(o.fine + 4, t.count)).first(where: { quali.contains(t[$0]) && ora(t, da: $0 + 1) != nil }) { return oraDopo(t, j, quali) }
        return (o.ora, o.minuti, o.fine, k)
    }

    /// 26 dic: se dice più di un'ora o di un giorno, l'ordine in cui contano le parole per la richiesta che sta fra `da` e `a`: attaccate (dopo,
    /// poi davanti), poi nel resto della frase (dopo, poi davanti). «Ho il treno alle 10, chiamami alle 8» (era alle 10) e «alle 8 chiamami, che
    /// alle 10 ho il treno» sono alle 8.
    static func inOrdine(_ t: [String], _ pezzo: [Int], da: Int, a: Int) -> [(posto: Int, zona: Int)] {
        let che = t[a...].firstIndex(where: { ["che", "perche"].contains($0) }) ?? t.count
        let dopo = Array(a..<t.count), davanti = Array((0..<da).reversed())
        func vicina(_ k: Int) -> Bool { pezzo[k] == pezzo[da] && k < che }
        return dopo.filter { vicina($0) }.map { (posto: $0, zona: 0) } + davanti.filter { vicina($0) }.map { (posto: $0, zona: 1) }
            + dopo.filter { !vicina($0) }.map { (posto: $0, zona: 2) } + davanti.filter { !vicina($0) }.map { (posto: $0, zona: 3) }
    }

    /// L'ora alla parola `x.posto` è della richiesta? No se in mezzo c'è un'altra frase («alle 9 ho la riunione, chiamami», «chiamami, ho il treno alle
    /// 10») o se è l'ora di adesso («sono le 5, chiamami domani»): allora JARVIS la chiede.
    static func eSua(_ t: [String], _ pezzo: [Int], _ x: (posto: Int, zona: Int), da: Int, a: Int) -> Bool {
        let k = x.posto
        if k > 0, ["sono", "erano", "fatto"].contains(t[k - 1]) { return false }
        if x.zona == 0 { return true }
        // il pezzo dove sta, dopo l'ultimo «che» e fino al motivo, non deve dire altro; davanti alla richiesta neanche quello che c'è fino a lei
        let inizio = (0..<k).last(where: { pezzo[$0] != pezzo[k] || ["che", "perche"].contains(t[$0]) }).map { $0 + 1 } ?? 0
        let fine = k < da ? da : (k..<t.count).first(where: { pezzo[$0] != pezzo[k] || t[$0] == "per" }) ?? t.count
        let prima = x.zona == 1 || t[inizio] == "per" ? k : max(inizio, k < da ? 0 : a)
        return t[prima..<fine].indices.allSatisfy { neutra(t[$0]) || (t[$0] == "ho" && $0 + 1 < t.count && t[$0 + 1] == "bisogno") }      // «domani alle 8 ho bisogno che mi chiami»
    }

    /// L'annullo, con l'ora detta dopo («annulla la chiamata delle 8») o prima («alle 8 non chiamarmi»). Senza l'ora solo la frase nuda
    /// («annulla la chiamata», «non chiamarmi più»): il resto va a JARVIS. La richiesta sta fra `da` e `a`; `tutta`: guarda anche nel resto
    /// della frase («non posso rispondere alle 8, annulla la chiamata»).
    static func annullo(_ t: [String], _ pezzo: [Int], da: Int, a: Int, tutta: Bool, adesso: Date, _ cal: Calendar) -> Richiesta? {
        let quali: Set<String> = ["delle", "dell", "alle", "all", "le"]
        let ordine = inOrdine(t, pezzo, da: da, a: a)
        let nude: Set<String> = ["la", "le", "mia", "programmata", "programmate", "tutte", "per", "favore", "quella", "non", "mi", "piu", "pure", "allora",
                                 "devi", "voglio", "serve", "c", "e", "bisogno", "di", "che", "grazie", "jarvis", "giarvis", "senti", "scusa", "ma", "no", "ok", "niente"]
        var q = Quale()
        var parteOra = -1                                                 // la parola di «alle 8 di sera»: dice l'ora, non quale chiamata
        for x in ordine where eSua(t, pezzo, x, da: da, a: a) || (tutta && x.zona == 3) {
            let k = x.posto, mezz = ["a", "di"].contains(t[k]) && k + 1 < t.count && ["mezzogiorno", "mezzanotte"].contains(t[k + 1])
            guard mezz || quali.contains(t[k]), let o = oraDopo(t, k, quali) else { continue }
            q.ora = o.ora
            q.minuti = o.minuti
            if o.fine + 1 < t.count, ["di", "del", "della"].contains(t[o.fine]), parti.contains(t[o.fine + 1]) {
                parteOra = o.fine + 1
                q.ora = diParte(o.ora, t[parteOra])                       // 26 dic: «quella delle 8 di sera» è delle 20
            }
            break
        }
        // 26 dic: «domani non chiamarmi», «annulla la chiamata del 28», «sabato e domenica non chiamarmi»; «di ogni mattina», «la chiamata fissa»
        let vicini = ordine.filter { $0.zona <= 1 }.map { $0.posto }
        let staccati = ordine.filter { $0.zona > 1 && eGiorno(t[$0.posto]) }
        let suoi = staccati.filter { eSua(t, pezzo, $0, da: da, a: a) }.map { $0.posto }      // «domani, non chiamarmi alle 8»
        let conGiorno = vicini.contains(where: { eGiorno(t[$0]) })
        q.forse = !conGiorno && suoi.isEmpty && !staccati.isEmpty
        for k in (vicini + (conGiorno ? [] : suoi.isEmpty ? staccati.prefix(1).map { $0.posto } : suoi)).sorted() {
            let prima = k > 0 ? t[k - 1] : ""
            if eRipetuta(t[k]), t[k].hasPrefix("@") {
                guard t[k] != "@?", t[k] != "@s" else { continue }
                q.fissa = true
                q.nei = t[k].count == 8 ? [] : t[k].dropFirst().compactMap { $0.wholeNumberValue }
            } else if ["fissa", "fisse", "giornaliera", "quotidiana", "ripetuta"].contains(t[k]) { q.fissa = true }
            else if let d = settimana(t[k]), ["del", "della", "dei", "delle"].contains(prima) { q.fissa = true; q.nei.append(d) }      // «la chiamata del lunedì»
            else if eGiorno(t[k]), let d = dataDi(t, k, prossimo: true, adesso: adesso, cal) {
                // «sabato non chiamarmi» detto di sabato: il prossimo; «sabato e domenica»: questi
                if let p = q.giorni.last, p > d, let prima = cal.date(byAdding: .day, value: -7, to: p) { q.giorni[q.giorni.count - 1] = prima }
                q.giorni.append(d)
                if giorni.contains(t[k]), giorniFra(adesso, d, cal) == 7 { q.oOggi = true }
                if t[k] == "weekend", cal.component(.weekday, from: d) == 7, let domenica = cal.date(byAdding: .day, value: 1, to: d) { q.giorni.append(domenica) }
                if let p = ["stasera": "sera", "stamattina": "mattina", "domattina": "mattina", "stanotte": "notte"][t[k]] { q.parte = p }
            } else if parti.contains(t[k]), k != parteOra { q.parte = t[k] }
        }
        if t[da..<a].contains(where: { $0.hasPrefix("salta") }), q.giorni.isEmpty, !q.fissa { q.salta = true }
        if q != Quale(ora: q.ora, minuti: q.minuti) {
            // «fino a lunedì non chiamarmi»
            if t.contains("fino") { return .no("Posso saltare un giorno alla volta, Sir: mi dica quale.") }
            // il giorno in un'altra frase: la richiesta dev'essere nuda («domani dormo, non chiamarmi»), se no non è per lui
            let sue = Array(da..<a) + vicini
            if q.forse, q.ora == nil, !sue.allSatisfy({ k in neutra(t[k]) || [nude, evita, nomi, toglie, verbi, verbiConMi].contains(where: { $0.contains(t[k]) }) }) { return nil }
            q.tutte = !tutta || t.contains("tutte") || t.contains("chiamate") || t.contains("telefonate")
            return .togli(q)
        }
        if let ora = q.ora { return .annulla(ora: ora, minuti: q.minuti) }
        // «non chiamarmi, sono in riunione»: conta il suo pezzo («non chiamarmi, Sir» è un'altra cosa)
        let altro = ordine.filter { $0.zona == 2 }.count
        let suo = (tutta ? 0..<t.count : da..<t.count).filter { k in altro < 3 || !ordine.contains(where: { $0.posto == k && $0.zona == 2 }) }
        guard suo.allSatisfy({ k in [nude, evita, nomi, toglie, verbi, verbiConMi].contains(where: { $0.contains(t[k]) }) }),
              !t[..<da].contains(where: { eGiorno($0) }) else { return nil }
        return t.contains("tutte") ? .annullaTutte : .annulla(ora: nil, minuti: nil)
    }

    /// L'ora con la sua parte del giorno: «le 8 di sera» sono le 20, «l'una di notte» resta l'una.
    static func diParte(_ h: Int, _ parte: String) -> Int {
        switch parte {
        case "sera", "stasera": return (5..<12).contains(h) ? h + 12 : h
        case "pomeriggio": return (1..<8).contains(h) ? h + 12 : h
        case "notte", "stanotte": return (9..<12).contains(h) ? h + 12 : h
        default: return h
        }
    }

    /// «La chiamata con Simonetti», «a Bea», «di lavoro»: è un impegno o una telefonata sua, non una chiamata di JARVIS.
    static func diUnAltro(_ t: [String], dopo c: Int) -> Bool {
        let conChi: Set<String> = ["con", "a", "ad", "al", "alla", "allo", "di", "da", "dal", "dalla"]
        return t.indices.contains(where: { $0 > c && $0 + 1 < t.count && conChi.contains(t[$0]) && !diTempo(t[$0 + 1]) && !parolette.contains(t[$0 + 1]) && t[$0 + 1] != "posto" })
    }

    /// 26 dic: «scrivi a Matteo: annulla la chiamata delle 8», «di' a Bea che spostiamo la chiamata» sono per un altro. Con una virgola o una «e» davanti
    /// («scrivi a Bea che arrivo e annulla la chiamata») sono due richieste.
    static func perUnAltro(_ t: [String], _ pezzo: [Int], prima v: Int) -> Bool {
        if v > 0, ["e", "poi"].contains(t[v - 1]) { return false }
        return (0..<v).contains(where: { k in
            guard pezzo[k] == pezzo[v] else { return false }
            if aUnAltro.contains(t[k]) || (scrivere.contains(t[k]) && !t[k].hasPrefix("aggiungi")) { return true }
            return ["di", "ricorda"].contains(t[k]) && k + 2 < v && ["a", "ad", "al", "alla", "allo"].contains(t[k + 1]) && !diTempo(t[k + 2])
        })
    }

    // MARK: 26 dic: «sposta la chiamata»

    /// I verbi, e da che parte vanno: -1 prima, +1 dopo, 0 non si sa. Con «la» in fondo vogliono la chiamata nella frase, o appena detta (`ripensa`).
    static let sposta: [String: Int] = [
        "sposta": 0, "spostami": 0, "spostiamo": 0, "spostare": 0, "spostarmi": 0, "spostala": 0, "spostarla": 0, "spostiamola": 0, "cambia": 0, "cambiami": 0, "cambiare": 0, "cambiala": 0,
        "anticipa": -1, "anticipami": -1, "anticipiamo": -1, "anticipare": -1, "anticipala": -1, "anticiparla": -1, "anticipiamola": -1,
        "posticipa": 1, "posticipami": 1, "posticipiamo": 1, "posticipare": 1, "posticipala": 1, "posticiparla": 1, "rimanda": 1, "rimandami": 1, "rimandiamo": 1, "rimandare": 1,
        "rimandala": 1, "rimandarla": 1, "rimandiamola": 1, "rinvia": 1, "rinviami": 1, "rinviare": 1, "rinviala": 1, "rinviarla": 1, "ritarda": 1, "ritardala": 1, "ritardare": 1,
    ]

    /// «Sposta la chiamata delle 8 alle 9», «anticipa la chiamata di domani di mezz'ora», «rimanda la chiamata a lunedì», «la chiamata delle 8 spostala alle 9».
    /// Nil: non parla di una chiamata di JARVIS («sposta la chiamata con Simonetti alle 15»).
    static func spostamento(_ frase: String, adesso: Date, _ cal: Calendar) -> Richiesta? {
        let t = comeChiamami(parole(frase), intervalli: false)              // «da lunedì a martedì» qui è uno spostamento, non tutti i giorni
        guard let v = t.firstIndex(where: { sposta[$0] != nil }), let c = t.firstIndex(where: { nomi.contains($0) }) else { return nil }
        // «puoi spostare la chiamata?» è chiesto a lui; «devo spostare», «Matteo sposta la chiamata» raccontano
        let chiede: Set<String> = aJarvis.union(["possiamo", "potremmo", "riusciamo"])
        let pezzo = pezzi(frase, t, intervalli: false)
        var inizio = min(v, c)
        while inizio > 0, chiede.contains(t[inizio - 1]) || (inizio == c && ["la", "le"].contains(t[inizio - 1])) { inizio -= 1 }
        if diUnAltro(t, dopo: c) || perUnAltro(t, pezzo, prima: inizio) { return nil }
        if ["are", "armi", "arla"].contains(where: { t[v].hasSuffix($0) }), !t[..<v].contains(where: { chiede.contains($0) }) { return nil }
        let conE = inizio > 0 && ["e", "poi"].contains(t[inizio - 1])
        guard conE || t[..<inizio].indices.allSatisfy({ pezzo[$0] != pezzo[inizio] || neutra(t[$0]) || chiede.contains(t[$0]) || ["la", "l"].contains(t[$0]) }) else { return nil }
        var q = Quale(), d = Dove(verso: sposta[t[v]] ?? 0)
        let fine = t[(max(v, c) + 1)...].firstIndex(where: { ["che", "perche", "cosi", "quando"].contains($0) }) ?? t.count
        let vuote: Set<String> = ["la", "le", "mia", "mie", "l", "in", "programma", "per", "favore", "grazie", "sir", "jarvis", "pure", "invece", "magari", "piuttosto", "ora", "orario", "della", "delle", "e", "tu", "gia",
                                  "a", "di", "anziche", "al", "posto"]
        // le parole fra il verbo e «la chiamata», poi quelle dopo; quale chiamata lo dice subito dopo «la chiamata»
        for (tratto, conQuale) in (c > v ? [(v + 1..<c, false), (c + 1..<fine, true)] : [(c + 1..<v, true), (v + 1..<fine, false)]) {
            var k = tratto.lowerBound, quale = conQuale
            while k < tratto.upperBound {
                if quale, let x = qualeDetta(t, k, tratto.upperBound, sola: c < v || d.detto, adesso: adesso, cal) {
                    q = q.con(x.quale)
                    k = x.fine
                } else if !(conQuale && c < v), let x = doveDetto(t, k, tratto.upperBound, dopoOra: d.ora != nil, adesso: adesso, cal) {
                    d = d.con(x.dove)
                    k = x.fine
                    quale = false
                } else if d.detto, ["invece", "anziche"].contains(t[k]) || t[k...].starts(with: ["al", "posto"]) { break }      // «alle 9 invece che alle 8» (`alPosto`)
                else if vuote.contains(t[k]) { k += 1 }
                else if d.detto, k > 0, pezzo[k] != pezzo[k - 1] { break }      // «sposta la chiamata alle 9, ho il treno»: il resto è un'altra frase
                else { return nil }
            }
        }
        if q.ora == nil, let da = alPosto(t) { q.ora = da.ora; q.minuti = da.minuti }                       // «… alle 9 invece che alle 8»
        return d.detto && (d.parte == nil || d.ora != nil) ? .sposta(q, a: d.chiuso) : .mancaOra(frase)      // «sposta la chiamata», «… a domani sera»: manca l'ora
    }

    /// Quale chiamata, dalla parola `k`: «delle 8», «di domani», «di domani alle 8», «del 28», «di ogni mattina», «fissa».
    static func qualeDetta(_ t: [String], _ k: Int, _ fine: Int, sola: Bool = false, adesso: Date, _ cal: Calendar) -> (quale: Quale, fine: Int)? {
        func p(_ j: Int) -> String { j < fine ? t[j] : "" }
        var q = Quale()
        if ["fissa", "giornaliera", "quotidiana", "ripetuta"].contains(p(k)) { return (Quale(fissa: true), k + 1) }
        if ["delle", "dell", "dalle", "dall"].contains(p(k)), let o = ora(t, da: k + 1), o.fine <= fine {
            q.ora = o.ora
            q.minuti = o.minuti
            guard ["di", "del", "della"].contains(p(o.fine)), parti.contains(p(o.fine + 1)) else { return (q, o.fine) }
            q.ora = diParte(o.ora, p(o.fine + 1))
            return (q, o.fine + 2)
        }
        guard ["di", "del", "dell", "della", "d", "da", "dal", "dalla"].contains(p(k)), k + 1 < fine, traQuanto(t, da: k + 1) == nil else { return nil }
        let x = p(k + 1)
        if ["mezzogiorno", "mezzanotte"].contains(x) { return (Quale(ora: x == "mezzogiorno" ? 12 : 0), k + 2) }
        if x.hasPrefix("@"), x.count > 1, x != "@?", x != "@s" {
            q.fissa = true
            q.nei = x.count == 8 ? [] : x.dropFirst().compactMap { $0.wholeNumberValue }
            guard parti.contains(p(k + 2)) else { return (q, k + 2) }
            q.parte = p(k + 2)
            return (q, k + 3)
        }
        if parti.contains(x) { return (Quale(parte: x), k + 2) }
        if let d = settimana(x), ["del", "della"].contains(p(k)) { return (Quale(fissa: true, nei: [d]), k + 2) }
        guard eGiorno(x), let giorno = dataDi(t, k + 1, prossimo: true, adesso: adesso, cal) else { return nil }
        q.giorni = [giorno]
        q.oOggi = giorni.contains(x) && giorniFra(adesso, giorno, cal) == 7
        q.parte = ["stasera": "sera", "stamattina": "mattina", "domattina": "mattina", "stanotte": "notte"][x]
        var j = k + 2
        if parti.contains(p(j)) { q.parte = p(j); j += 1 }
        // «la chiamata di domani alle 8 a lunedì», «la chiamata di domani alle 8 spostala…» (`sola`): le 8 dicono quale; «sposta la chiamata di domani alle 8» dove
        if ["alle", "all"].contains(p(j)), let o = ora(t, da: j + 1), o.fine <= fine, sola || doveDetto(t, o.fine, fine, dopoOra: false, adesso: adesso, cal) != nil {
            q.ora = o.ora
            q.minuti = o.minuti
            j = o.fine
        }
        return (q, j)
    }

    /// Dove va, dalla parola `k`: «alle 9», «alle 9 di sera», «a domani», «al 28», «di mezz'ora», «un'ora prima», «tra un'ora», «più tardi».
    static func doveDetto(_ t: [String], _ k: Int, _ fine: Int, dopoOra: Bool, adesso: Date, _ cal: Calendar) -> (dove: Dove, fine: Int)? {
        func p(_ j: Int) -> String { j < fine ? t[j] : "" }
        var d = Dove()
        let mezz = ["a", "per"].contains(p(k)) && ["mezzogiorno", "mezzanotte"].contains(p(k + 1))
        if mezz || ["alle", "all", "le", "verso"].contains(p(k)), let o = oraDopo(t, k, ["alle", "all", "le"]), o.fine <= fine {
            d.ora = o.ora
            d.minuti = o.minuti ?? 0
            d.certa = mezz || o.ora > 12 || p(o.posto + 1).hasPrefix("0")
            return (d, o.fine)
        }
        // da che parte: «prima», «più tardi», «in avanti»
        func parte(_ j: Int) -> (verso: Int, fine: Int)? {
            let i = ["in", "piu"].contains(p(j)) ? j + 1 : j
            if ["prima", "indietro", "anticipo", "presto"].contains(p(i)) { return (-1, i + 1) }
            return ["dopo", "avanti", "ritardo", "tardi"].contains(p(i)) ? (1, i + 1) : nil
        }
        if ["tra", "fra"].contains(p(k)), let n = durataDetta(t, da: k + 1), n.fine <= fine {
            d.tra = n.minuti
            return (d, n.fine)
        }
        let j = ["di", "d"].contains(p(k)) ? k + 1 : k
        if j < fine, let n = durataDetta(t, da: j), n.fine <= fine {
            let x = parte(n.fine)
            d.di = n.minuti
            d.verso = x?.verso ?? 0
            return (d, x?.fine ?? n.fine)
        }
        if let x = parte(k) { return (Dove(verso: x.verso), x.fine) }
        // il giorno: «a domani», «al 28», «per lunedì», «domani sera»; «alle 9 di domani» dopo l'ora
        if parti.contains(p(k)) { return (Dove(parte: p(k)), k + 1) }
        if dopoOra, ["di", "del", "della"].contains(p(k)), parti.contains(p(k + 1)) { return (Dove(parte: p(k + 1)), k + 2) }
        let g = ["a", "ad", "al", "all", "alla", "per"].contains(p(k)) || (dopoOra && ["di", "del", "dell"].contains(p(k))) ? k + 1 : k
        guard eGiorno(p(g)), let x = dataDi(t, g, prossimo: true, adesso: adesso, cal) else { return nil }
        d.giorno = x
        d.settimana = giorni.firstIndex(of: p(g))
        d.parte = ["stasera": "sera", "stanotte": "notte", "domattina": "mattina", "stamattina": "mattina"][p(g)]
        return (d, g + 1)
    }

    /// Dove comincia il motivo: «per la riunione» (non «per favore», «per le 8», «per domani alle 8»).
    static func inizioMotivo(_ t: [String]) -> Int? {
        t.indices.first(where: { $0 + 1 < t.count && t[$0] == "per" && !cortesie.union(giorniDetti).union(["mezzogiorno", "mezzanotte", "cento"]).contains(t[$0 + 1])
            && !eGiorno(t[$0 + 1]) && !eRipetuta(t[$0 + 1]) && durata(t, da: $0 + 1) == nil && !(["le", "l"].contains(t[$0 + 1]) && ora(t, da: $0 + 2) != nil) })
    }

    /// «Per tre giorni», «per una settimana», «per tutta la settimana» (`0`: fino a domenica): quanti giorni.
    static func durata(_ t: [String], da i: Int) -> Int? {
        if t[i...].starts(with: ["tutta", "la", "settimana"]) || t[i...].starts(with: ["tutta", "settimana"]) || t[i...].starts(with: ["questa", "settimana"]) { return 0 }
        guard i + 1 < t.count, let n = numero(t[i]), (1...365).contains(n) else { return nil }
        switch t[i + 1] {
        case "giorno", "giorni": return n
        case "settimana", "settimane": return n * 7
        case "mese", "mesi": return n * 30
        default: return nil
        }
    }

    /// La frase senza i giorni che non sono della chiamata: «alle 18 per la riunione di domani», «ieri sera ho fatto tardi». «Per la cena di
    /// stasera» è oggi, senza dire che l'ora è di sera. Le parole restano al loro posto.
    static func senzaAltriGiorni(_ t: [String], mattina: Bool) -> [String] {
        var m = t
        let per = inizioMotivo(t) ?? t.count
        let fine = t.indices.first(where: { $0 > per && ["alle", "all", "a", "verso", "tra", "fra"].contains(t[$0]) && (ora(t, da: $0 + 1) != nil || traQuanto(t, da: $0 + 1) != nil) }) ?? t.count
        for (k, p) in t.enumerated() {
            let parte = k + 1 < t.count && parti.contains(t[k + 1])
            if p == "ieri" || (p == "altra" && parte) || (p == "stamattina" && !mattina) {      // «l'altra sera»
                m[k] = ""
            } else if k > per, k < fine, eGiorno(p), ["di", "del", "della", "dell", "d"].contains(t[k - 1]),
                      giorni.contains(p) || fine == t.count || fine > k + (parte ? 2 : 1) {      // «per la riunione di domani alle 9» è domani alle 9
                m[k] = ["oggi", "stasera"].contains(p) ? "oggi" : ""
            } else { continue }
            if parte { m[k + 1] = "" }
        }
        return m
    }

    /// Il giorno detto alla parola `k`: fra quanti giorni, e di quanto si va avanti se quell'ora è già passata.
    static func giornoDetto(_ m: [String], _ k: Int, adesso: Date, _ cal: Calendar) -> (fra: Int, salto: Int)? {
        let oggi = cal.component(.weekday, from: adesso) - 1                 // 0 = domenica
        if m[k].contains("/") { return fraQuanto(m[k], adesso: adesso, cal) }
        if m[k].hasPrefix("@"), m[k].count == 2, let d = m[k].last?.wholeNumberValue { return ((d - oggi + 7) % 7, 7) }      // «il lunedì ho palestra, chiamami alle 8»
        switch m[k] {
        case "oggi", "stasera", "stanotte", "stamattina": return (0, 1)
        case "weekend": return oggi == 6 ? (0, 1) : oggi == 0 ? (0, 6) : (6 - oggi, 1)      // «nel weekend alle 10»: sabato; se è già passata, domenica
        case "domani", "domattina": return (1, 1)
        case "dopodomani": return (2, 1)
        case "tra", "fra":                                             // «tra due giorni alle 9»
            guard k + 2 < m.count, let n = numero(m[k + 1]), (1...365).contains(n) else { return nil }
            if ["giorno", "giorni"].contains(m[k + 2]) { return (n, 1) }
            if ["settimana", "settimane"].contains(m[k + 2]), n <= 52 { return (n * 7, 1) }      // 26 dic: «tra una settimana», «tra due mesi» (era domani)
            guard ["mese", "mesi"].contains(m[k + 2]), n <= 12, let q = cal.date(byAdding: .month, value: n, to: cal.startOfDay(for: adesso)) else { return nil }
            return (giorniFra(adesso, q, cal), 1)
        default:
            guard let d = giorni.firstIndex(of: m[k]) else { return nil }
            if m.contains("sett+") { return ((8 - oggi) % 7 + (oggi == 1 ? 7 : 0) + (d + 6) % 7, 7) }      // «mercoledì della prossima settimana»: da lunedì in poi
            return ((d - oggi + 7) % 7, 7)                                        // «venerdì alle 9»: il prossimo (oggi, se l'ora deve venire)
        }
    }

    /// Lo stesso, come data. Di notte (fra mezzanotte e le 6) «domani» è dopo aver dormito, come per il cervello; `prossimo`: «lunedì» detto di lunedì è fra una settimana.
    static func dataDi(_ t: [String], _ k: Int, prossimo: Bool, adesso: Date, _ cal: Calendar) -> Date? {
        guard let g = giornoDetto(t, k, adesso: adesso, cal) else { return nil }
        let notte = ["domani", "domattina"].contains(t[k]) && cal.component(.hour, from: adesso) < 6
        return cal.date(byAdding: .day, value: notte ? 0 : prossimo && g.fra == 0 && g.salto == 7 ? 7 : g.fra, to: cal.startOfDay(for: adesso))
    }

    static func giorniFra(_ a: Date, _ b: Date, _ cal: Calendar) -> Int {
        cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day ?? 0
    }

    /// Una data («28/12», «28/», «3/+», «28/#1», «3/1/2027»): fra quanti giorni viene, e quanto manca alla volta dopo. Nil: non esiste o è passata.
    static func fraQuanto(_ parola: String, adesso: Date, _ cal: Calendar) -> (fra: Int, salto: Int)? {
        let x = parola.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard x.count >= 2, let n = Int(x[0]), let primo = cal.dateInterval(of: .month, for: adesso)?.start else { return nil }
        func giorno(_ mese: Date) -> Date? {
            guard let quanti = cal.range(of: .day, in: .month, for: mese)?.count, n <= quanti else { return nil }
            return cal.date(byAdding: .day, value: n - 1, to: mese)
        }
        let anno = x.count > 2 ? Int(x[2]) : nil
        let dow = x[1].hasPrefix("#") ? Int(x[1].dropFirst()) : nil
        var trovate: [Int] = []
        for k in 0..<49 {
            guard let m = cal.date(byAdding: .month, value: k, to: primo), let g = giorno(m) else { continue }
            let fra = giorniFra(adesso, g, cal)
            if fra < 0 || (x[1] == "+" && k != 1) || (Int(x[1]).map { $0 != cal.component(.month, from: g) } ?? false) || (anno.map { $0 != cal.component(.year, from: g) } ?? false) { continue }
            if let dow, dow != cal.component(.weekday, from: g) - 1 { continue }
            trovate.append(fra)
            if trovate.count == 2 { break }
        }
        guard let a = trovate.first else { return nil }
        // «lunedì 8», ma l'8 non è un lunedì: conta il lunedì, il numero era l'ora
        if let dow, a > 62 { return ((dow - cal.component(.weekday, from: adesso) + 8) % 7, 7) }
        return (a, trovate.count > 1 ? trovate[1] - a : 0)
    }

    /// La data detta che non c'è («il 31 febbraio»), da ridire.
    static func inesistente(_ t: [String]) -> String? {
        for p in t where p.contains("/") {
            let x = p.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            guard x.count >= 2, let n = Int(x[0]), let m = Int(x[1]), (1...12).contains(m) else { continue }
            if n > [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1] { return "\(n) \(mesi[m - 1])" }
        }
        return nil
    }

    // MARK: 26 dic: «adesso», «ogni mattina»

    /// «Chiamami adesso», «mi chiami subito?», «ok, ora chiamami», «chiamami appena puoi». No: «subito dopo la riunione», «da adesso chiamami Ale».
    static func eAdesso(_ t: [String], _ pezzo: [Int], da v: Int, a dopo: Int) -> Bool {
        let ora: Set<String> = ["adesso", "ora", "subito", "immediatamente"]
        func p(_ k: Int) -> String { t.indices.contains(k) ? t[k] : "" }
        let modi = [["appena", "puoi"], ["appena", "riesci"], ["il", "prima", "possibile"], ["prima", "possibile"], ["al", "piu", "presto"], ["quanto", "prima"], ["al", "volo"],
                    ["in", "questo", "momento"], ["all", "istante"], ["un", "attimo"], ["un", "momento"], ["un", "secondo"]]
        let seguono: Set<String> = ["che", "per", "perche", "e", "o", "al", "sul", "sulla", "jarvis", "giarvis", "jervis", "sir", "grazie", "pure", "anche", "mentre", "cosi", "ho", "sono", "devo", "a", "dai", "su",
                                    "alle", "all", "tra", "fra"]
        let riempie: Set<String> = ["pure", "anche", "proprio", "gia", "jarvis", "giarvis", "jervis", "sir", "per", "favore", "tu", "gentilmente", "al", "telefono", "si"]
        var k = dopo
        while k < t.count {
            // «chiamami subito un taxi», «chiamami adesso Bea» non sono per lui; «subito dopo cena» non è adesso
            if ora.contains(t[k]) { return k + 1 >= t.count || pezzo[k + 1] != pezzo[k] || seguono.contains(t[k + 1]) }
            if let m = modi.first(where: { t[k...].starts(with: $0) }) { return m[0] != "un" || k + 2 >= t.count || pezzo[k + 2] != pezzo[k + 1] || cortesie.contains(p(k + 3)) }
            guard riempie.contains(t[k]) else { break }
            k += 1
        }
        // davanti: «adesso chiamami», «ora mi chiami?». «Non adesso», «da ora in poi», «è ora di chiamarmi» no
        guard dopo >= t.count || pezzo[dopo] != pezzo[v] || cortesie.contains(p(dopo + 1)) || ["sir", "jarvis"].contains(t[dopo]) else { return false }
        guard let a = t[..<v].lastIndex(where: { ora.contains($0) }), pezzo[a] == pezzo[v], a == 0 || !["non", "da", "d", "all", "che", "e", "un", "per"].contains(t[a - 1]) else { return false }
        return t[..<v].indices.allSatisfy { pezzo[$0] != pezzo[v] || $0 == a || neutra(t[$0]) }
    }

    enum Ripetizione { case fissa(Set<Int>, dal: Date?, fino: Fino?), no(String) }
    /// «Fino al 31», «per tre giorni» (contati dalla prima chiamata).
    enum Fino { case giorno(Date), giorni(Int) }
    static let troppoLontano = "È troppo lontano, Sir: le chiamate le tengo per un anno."
    static let ripetereNonSo = "Le chiamate fisse le so fare nei giorni della settimana, Sir: ogni mattina, o ogni lunedì."

    /// La frase chiede una chiamata che si ripete? «Ogni mattina», «dal lunedì al venerdì», «tranne la domenica», «da domani», «fino a venerdì», «per tre giorni».
    /// `.no`: si ripete in un modo che non sa fare («ogni ora», «ogni due settimane»).
    static func ripetizione(_ t: [String], _ pezzo: [Int], _ ordine: [(posto: Int, zona: Int)], da v: Int, a dopo: Int, adesso: Date, _ cal: Calendar) -> Ripetizione? {
        func sua(_ k: Int) -> Bool { ordine.first(where: { $0.posto == k }).map { eSua(t, pezzo, $0, da: v, a: dopo) } ?? false }
        func p(_ k: Int) -> String { t.indices.contains(k) ? t[k] : "" }
        func giorno(_ k: Int) -> Date? { k < t.count && eGiorno(t[k]) ? dataDi(t, k, prossimo: false, adesso: adesso, cal) : nil }
        let segni = t.indices.filter { eRipetuta(t[$0]) && sua($0) }
        if segni.contains(where: { t[$0] == "@?" }) { return .no(ripetereNonSo) }
        let ogni = !segni.isEmpty
        var base = Set(0..<7), dal: Date?, fino: Fino?
        for k in segni where t[k].hasPrefix("@") && t[k] != "@s" {
            let g = Set(t[k].dropFirst().compactMap { $0.wholeNumberValue })
            base = base.isDisjoint(with: g) ? base.union(g) : base.intersection(g)
        }
        // «ogni settimana»: il giorno è a parte
        if segni.contains(where: { t[$0] == "@s" }), base.count == 7 {
            guard let g = t.compactMap({ settimana($0) }).first else { return .no("In quale giorno, Sir? Mi dica per esempio: ogni lunedì alle 9.") }
            base = [g]
        }
        for k in segni where t[k].hasPrefix("!") { base.subtract(t[k].dropFirst().compactMap { $0.wholeNumberValue }) }
        if base.isEmpty { return .no(ripetereNonSo) }
        // da quando («da domani», «dal 7 gennaio») e fino a quando («fino a venerdì», «dal 2 al 6», «per tre giorni», «questa settimana»)
        if let k = t.indices.first(where: { ["da", "dal", "dall"].contains(t[$0]) && giorno($0 + 1) != nil && (ogni || sua($0 + 1)) }) {
            dal = giorno(k + 1)
            if ["a", "al", "all"].contains(p(k + 2)), let g = giorno(k + 3) { fino = .giorno(g) }
        }
        if let k = t.indices.first(where: { t[$0] == "fino" && (ogni || sua($0)) }) {
            let j = ["a", "al", "all"].contains(p(k + 1)) ? k + 2 : k + 1
            if let g = giorno(j) { fino = .giorno(g) }
            else if ogni, ora(t, da: j) == nil { return .no("Fino a quale giorno, Sir? Me lo ridica con la data, per esempio: fino al 6 gennaio.") }
        }
        if let k = t.indices.first(where: { (t[$0] == "per" && durata(t, da: $0 + 1) != nil && (ogni || sua($0 + 1))) || (ogni && t[$0] == "questa" && durata(t, da: $0) == 0) }),
           let n = durata(t, da: t[k] == "per" ? k + 1 : k) {
            let domenica = (8 - cal.component(.weekday, from: adesso)) % 7
            fino = n > 0 ? .giorni(n) : cal.date(byAdding: .day, value: domenica, to: cal.startOfDay(for: adesso)).map { .giorno($0) }
        }
        return ogni || dal != nil || fino != nil ? .fissa(base, dal: dal, fino: fino) : nil
    }

    /// La prima volta di una chiamata fissa: da `dal` in poi, il primo dei suoi giorni in cui quell'ora deve ancora venire.
    static func primaVolta(_ giorni: [Int], ora h: Int, minuti: Int, dal: Date, salta: [String] = [], adesso: Date, _ cal: Calendar) -> Date? {
        for k in 0..<400 {
            guard let g = cal.date(byAdding: .day, value: k, to: cal.startOfDay(for: dal)), giorni.contains(cal.component(.weekday, from: g) - 1), !salta.contains(giornoScritto(g, cal)),
                  let q = cal.date(bySettingHour: h, minute: minuti, second: 0, of: g), q > adesso else { continue }
            return q
        }
        return nil
    }

    /// «2026-12-28», come lo vuole jarvis-app.
    static func giornoScritto(_ d: Date, _ cal: Calendar) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func ogni(_ giorni: Set<Int>, ora h: Int, minuti: Int, mezzanotte: Bool, dal: Date?, fino: Fino?, motivo: String, adesso: Date, _ cal: Calendar) -> Richiesta {
        // «ogni venerdì a mezzanotte» è la mezzanotte in cui il venerdì finisce
        let g = (mezzanotte ? giorni.map { ($0 + 1) % 7 } : Array(giorni)).sorted()
        let inizio = mezzanotte ? dal.flatMap { cal.date(byAdding: .day, value: 1, to: $0) } : dal
        guard let prima = primaVolta(g, ora: h, minuti: minuti, dal: max(inizio ?? adesso, adesso), adesso: adesso, cal) else { return .no(ripetereNonSo) }
        if prima.timeIntervalSince(adesso) > 366 * 86_400 { return .no(troppoLontano) }      // «ogni mattina dal 28 dicembre 2028»
        var ultimo: Date?
        switch fino {
        case .giorno(let d)?: ultimo = mezzanotte ? cal.date(byAdding: .day, value: 1, to: d) : d
        case .giorni(let n)?: ultimo = cal.date(byAdding: .day, value: n - 1, to: cal.startOfDay(for: prima))
        case nil: break
        }
        if let ultimo, cal.startOfDay(for: prima) > ultimo { return .no("Non resta nessun giorno, Sir: mi dica da quando e fino a quando.") }
        let subito = primaVolta(g, ora: h, minuti: minuti, dal: adesso, adesso: adesso, cal)
        return .ogni(Fissa(giorni: g, prima: prima, dal: subito != prima, fino: ultimo, motivo: motivo))
    }

    /// «Invece che alle 8», «anziché alle 8», «al posto di quella delle 8», «e non alle 8»: l'ora di prima.
    static func alPosto(_ t: [String]) -> (ora: Int, minuti: Int?)? {
        guard let i = t.indices.first(where: { ["invece", "anziche", "posto"].contains(t[$0]) || t[$0...].starts(with: ["e", "non", "alle"]) || t[$0...].starts(with: ["e", "non", "all"]) }),
              let k = t[i...].prefix(5).firstIndex(where: { ["alle", "all", "delle", "dell"].contains($0) }), let da = ora(t, da: k + 1) else { return nil }
        return (da.ora, da.minuti)
    }

    /// «Chiamami alle 9 invece che alle 8», «… al posto di quella delle 8», «domani chiamami alle 9 anziché alle 8»: sposta quella delle 8, se c'è.
    static func scambio(_ t: [String], nuova q: Date, giorno: Date?, motivo: String, _ cal: Calendar) -> Richiesta? {
        guard let da = alPosto(t) else { return nil }
        let c = cal.dateComponents([.hour, .minute], from: q)
        guard da.ora != c.hour || (da.minuti ?? 0) != c.minute else { return nil }
        return .sposta(Quale(ora: da.ora, minuti: da.minuti, giorni: giorno.map { [$0] } ?? []), a: Dove(ora: c.hour, minuti: c.minute ?? 0, certa: true, seNo: q, motivo: motivo))
    }

    /// La frase è una delle sue? Nil: va a JARVIS come sempre («chiamami quando arrivi», «scrivi a Matteo di chiamarmi alle 9»).
    static func capisci(_ frase: String, adesso: Date = Date(), fuso: TimeZone = .current) -> Richiesta? {
        let t = comeChiamami(parole(frase))
        guard !t.isEmpty else { return nil }
        // «a che ora mi chiami domani?»: il giorno non conta, le dice tutte
        if frasiElenco.contains(t.filter { !["sir", "jarvis", "grazie", "senti", "scusa", "ma", "e"].contains($0) && !eGiorno($0) && !parti.contains($0) }.joined(separator: " ")) { return .elenco }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = fuso
        // «annulla la chiamata delle 8», «cancella le chiamate». «Annulla la chiamata a Bea», «quella delle 14:30 con Simonetti»: a JARVIS
        let pezzo = pezzi(frase, t)
        let niente = t.indices.first(where: { t[$0] == "niente" && $0 + 1 < t.count && nomi.contains(t[$0 + 1]) })      // 26 dic: «domani niente chiamata»
        if let i = t.firstIndex(where: { toglie.contains($0) }) ?? niente, let c = t.firstIndex(where: { nomi.contains($0) }) {
            if diUnAltro(t, dopo: c) || perUnAltro(t, pezzo, prima: min(i, c)) { return nil }
            if t.contains(where: { ["tranne", "eccetto", "salvo", "fuorche"].contains($0) || $0.hasPrefix("!") }) { return .no("Non so annullarle tutte tranne una, Sir: mi dica quale annullare.") }
            let r = annullo(t, pezzo, da: min(i, c), a: c + 1, tutta: true, adesso: adesso, cal)
            guard c > 0, numero(t[c - 1]) != nil, t[c - 1] != "una" else { return r }
            guard case .togli(var q)? = r else { return .annullaTutte }                          // «annulla le due chiamate»; «… di domani» solo quelle
            q.tutte = true
            return .togli(q)
        }
        // 26 dic: «sposta la chiamata delle 8 alle 9», «rimanda la chiamata di mezz'ora»
        if let s = spostamento(frase, adesso: adesso, cal) { return s }
        // il verbo: «chiamami», «telefonami», «mi chiami…»
        func eVerbo(_ k: Int) -> Bool { verbi.contains(t[k]) || (t[k] == "mi" && k + 1 < t.count && verbiConMi.contains(t[k + 1])) }
        guard var v = t.indices.first(where: { eVerbo($0) }) else { return nil }
        // 26 dic: «invece di chiamarmi alle 8, chiamami alle 9»: conta il secondo
        if v > 1, t[v - 1] == "di", ["invece", "posto"].contains(t[v - 2]), let w = t.indices.first(where: { $0 > v && eVerbo($0) }) { v = w }
        let dopo = t[v] == "mi" ? v + 2 : v + 1
        if nonPerJarvis(t, verbo: v, pezzo: pezzo) { return nil }
        // «non chiamarmi alle 8», «per favore non chiamarmi più»
        if let n = negata(t, verbo: v, domanda: frase.contains("?")) {
            let no = annullo(t, pezzo, da: n, a: dopo, tutta: false, adesso: adesso, cal)
            // 26 dic: «non chiamarmi alle 8 ma alle 9», «non chiamarmi domani, chiamami lunedì alle 9»: la sposta
            var quale: Quale?
            if case .annulla(let ora?, let minuti)? = no { quale = Quale(ora: ora, minuti: minuti) } else if case .togli(let q)? = no { quale = q }
            guard let w = t[dopo...].firstIndex(where: { imperativi.contains($0) || $0 == "ma" }), var quale else { return no }
            let seguito = t[w] == "ma" ? ["chiamami"] + t[(w + 1)...] : Array(t[w...])
            guard case .chiama(let q, let motivo, _, _)? = capisci(seguito.joined(separator: " "), adesso: adesso, fuso: fuso) else { return no }
            let o = cal.dateComponents([.hour, .minute], from: q)
            quale.tutte = false
            return .sposta(quale, a: Dove(ora: o.hour, minuti: o.minute ?? 0, certa: true, giorno: seguito.contains(where: { eGiorno($0) }) ? cal.startOfDay(for: q) : nil, seNo: q, motivo: motivo))
        }
        // dopo il verbo l'ora, il giorno o il motivo: «chiamami un taxi alle 8», «chiamami Bea» non sono per lui
        let ammessi: Set<String> = ["tra", "fra", "alle", "all", "le", "a", "ad", "verso", "per", "domani", "dopodomani", "domattina", "stasera", "oggi",
                                    "stamattina", "stanotte", "pure", "piu", "jarvis", "giarvis", "jervis", "sir", "poi", "ancora", "esattamente",
                                    "circa", "intorno", "mezzogiorno", "mezzanotte", "questa", "questo", "nel", "di", "al", "solo", "gentilmente", "tu", "anche",
                                    "lunedi", "martedi", "mercoledi", "giovedi", "venerdi", "sabato", "domenica"]
        let staccata = dopo < t.count && (pezzo[dopo] != pezzo[v] || t[dopo] == "che")      // «alle 8 chiamami, ho il treno»: quello che segue è un'altra frase
        // «chiamami dopo cena», «un'ora prima della riunione», «entro le 9»: quanto prima o dopo lo decide lui, JARVIS chiede l'ora («dopo che hai finito» no)
        let relativa = t[dopo...].firstIndex(where: { ["prima", "dopo", "entro"].contains($0) }).map { k in
            t[dopo..<k].allSatisfy { neutra($0) } && !(k + 1 < t.count && ["che", "di"].contains(t[k + 1]) && t[k] == "dopo") } ?? false
        let subito = eAdesso(t, pezzo, da: v, a: dopo)
        let daQuando = dopo + 1 < t.count && ["da", "dal", "dall", "fino"].contains(t[dopo]) && (eGiorno(t[dopo + 1]) || t[dopo] == "fino")      // «chiamami da domani alle 8»
        guard dopo >= t.count || staccata || relativa || subito || daQuando || ammessi.contains(t[dopo]) || eGiorno(t[dopo]) || eRipetuta(t[dopo]),
              !t[dopo...].starts(with: ["per", "nome"]) else { return nil }
        let ordine = inOrdine(t, pezzo, da: v, a: dopo)
        // 26 dic: «il 31 febbraio», «il 28 dicembre 2025», «la prossima settimana» senza il giorno
        let sue = ordine.filter { eGiorno(t[$0.posto]) && ($0.zona <= 1 || eSua(t, pezzo, $0, da: v, a: dopo)) }.map { t[$0.posto] }
        if let via = inesistente(sue) { return .no("Il \(via) non esiste, Sir.") }
        if sue.contains(where: { $0.contains("/") && fraQuanto($0, adesso: adesso, cal) == nil }) { return .no("Quel giorno è già passato, Sir.") }
        if sue.contains("sett+"), !t.contains(where: { giorni.contains($0) }) { return .no("In quale giorno, Sir? Mi dica per esempio: lunedì alle 9.") }
        let motivo = ComandoChiamata.motivo(frase)
        let oraAdesso = cal.component(.hour, from: adesso)
        let m = senzaAltriGiorni(t, mattina: oraAdesso < 12)
        let quali: Set<String> = ["alle", "all", "le", "a", "ad", "verso"]
        func fraMinuti(_ k: Int) -> Int? { t[k] == "tra" || t[k] == "fra" ? traQuanto(t, da: k + 1).flatMap { $0 <= 7 * 24 * 60 ? $0 : nil } : nil }
        func alle(_ k: Int) -> (ora: Int, minuti: Int?, fine: Int, posto: Int)? {
            let mezz = k + 1 < t.count && ["mezzogiorno", "mezzanotte"].contains(t[k + 1])      // «a mezzogiorno», «per mezzogiorno»; «sono a 10 minuti» no
            return mezz || (quali.contains(t[k]) && (k > v || !["a", "ad"].contains(t[k]))) ? oraDopo(t, k, quali) : nil
        }
        let ore = ordine.filter { fraMinuti($0.posto) != nil || alle($0.posto) != nil }
        let quando = ore.first(where: { eSua(t, pezzo, $0, da: v, a: dopo) })
        // 26 dic: «chiamami adesso», «chiamami subito, alle 8 ho la riunione»; «chiamami subito alle 8» è alle 8
        if subito, (quando?.zona ?? 9) > 1 { return .adesso(motivo: motivo) }
        // 26 dic: «ogni mattina», «dal lunedì al venerdì», «da domani», «fino al 31»: una chiamata che si ripete
        let fissa = ripetizione(t, pezzo, ordine, da: v, a: dopo, adesso: adesso, cal)
        if case .no(let perche)? = fissa { return .no(perche) }
        if let quando, let n = fraMinuti(quando.posto) {
            // al minuto pieno più vicino (la sveglia del server parte al minuto): «tra un minuto» squilla fra 30 e 90 secondi
            let q = adesso.timeIntervalSinceReferenceDate + Double(n) * 60 + 30
            return .chiama(Date(timeIntervalSinceReferenceDate: (q / 60).rounded(.down) * 60), motivo: motivo, traMinuti: true)
        }
        if let quando, let o = alle(quando.posto) {
            var h = o.ora
            // il momento: quello attaccato all'ora («alle 8 di sera»), se no quello detto nella frase (non quello di un'altra ora: «ho il volo alle 11 di sera»)
            func diQualcosa(_ k: Int) -> Bool { k > 0 && ["di", "del", "della"].contains(t[k - 1]) }
            let suo = o.fine + 1 < t.count && diQualcosa(o.fine + 1) && parti.contains(t[o.fine + 1])
            let parte = suo ? (posto: o.fine + 1, zona: quando.zona)
                : ordine.first(where: { (parti.contains(m[$0.posto]) && !diQualcosa($0.posto)) || ["stasera", "stanotte", "domattina"].contains(m[$0.posto]) })
            switch parte.map({ t[$0.posto] }) {
            case "sera"?, "stasera"?: if (5..<12).contains(h) { h += 12 }                    // «stasera all'una» è l'una di notte
            case "pomeriggio"?: if (1..<8).contains(h) { h += 12 }
            case "notte"?, "stanotte"?: if (9..<12).contains(h), parte?.zona != 3 || quando.zona == 3 { h += 12 }      // «alle 11 di notte»; «stanotte ho dormito male, chiamami alle 10» no
            default: break
            }
            if case .fissa(let giorni, let dal, let fino)? = fissa {
                if parte == nil, (1..<6).contains(h), !t[o.posto + 1].hasPrefix("0") { h += 12 }      // «ogni giorno alle 3» è alle 15:00
                let r = ogni(giorni, ora: h, minuti: o.minuti ?? 0, mezzanotte: t[o.posto + 1] == "mezzanotte", dal: dal, fino: fino, motivo: motivo, adesso: adesso, cal)
                // «chiamami ogni mattina alle 9 invece che alle 8»: sposta quella fissa, se c'è
                guard case .ogni(let x) = r, let da = alPosto(t), da.ora != h || (da.minuti ?? 0) != (o.minuti ?? 0) else { return r }
                return .sposta(Quale(ora: da.ora, minuti: da.minuti, fissa: true), a: Dove(ora: h, minuti: o.minuti ?? 0, certa: true, seNoFissa: x))
            }
            let giornoSuo = ordine.first(where: { giornoDetto(m, $0.posto, adesso: adesso, cal) != nil })
            let detto = giornoSuo.flatMap { giornoDetto(m, $0.posto, adesso: adesso, cal) }
            var fra = detto?.fra ?? 0
            let salto = detto?.salto ?? 1
            // 26 dic: «il 31 a mezzanotte», «domani a mezzanotte»: quella in cui il giorno finisce
            if t[o.posto + 1] == "mezzanotte", fra > 0 || salto != 1, giornoSuo.map({ m[$0.posto] }) != "1/1" { fra += 1 }      // Capodanno: quella in cui comincia
            // di notte «domani alle 10» è la mattina dopo aver dormito, come per il cervello (sarebbe arrivata un giorno dopo)
            if oraAdesso < 6, h >= 6, fra == 1, salto == 1 { fra = 0 }
            let giorno = cal.date(byAdding: .day, value: fra, to: cal.startOfDay(for: adesso)) ?? adesso
            // 22 dic (approvato dal signore): «chiamami alle 3» detto alle due del pomeriggio è alle 15:00, non alle 3 di notte. Solo dall'una
            // alle 6, senza «di notte», «mattina» o un altro giorno, e se le 3 di notte sono passate e le 15:00 devono ancora venire. 26 dic: con
            // «oggi» vale per tutta la mattina («chiamami oggi alle 8» detto alle 17)
            let parola = giornoSuo.map { m[$0.posto] } ?? ""
            let diOggi = detto?.fra == 0 && (salto == 1 || parola.contains("/")) && parola != "weekend" && (giornoSuo?.zona != 3 || quando.zona == 3), detta = t[o.posto + 1]
            if parte == nil, detto == nil || diOggi, h < (diOggi ? 12 : 7), h > 0 || ["una", "1"].contains(detta), !detta.hasPrefix("0"),
               let diNotte = cal.date(bySettingHour: h, minute: o.minuti ?? 0, second: 0, of: giorno), diNotte <= adesso,
               let delPomeriggio = cal.date(bySettingHour: h + 12, minute: o.minuti ?? 0, second: 0, of: giorno), delPomeriggio > adesso { h += 12 }
            guard var q = cal.date(bySettingHour: h, minute: o.minuti ?? 0, second: 0, of: giorno) else { return nil }
            if q <= adesso { q = cal.date(byAdding: .day, value: salto, to: q) ?? q }      // passata oggi: domani (come il mockup)
            if q <= adesso { return .no("Quel giorno è già passato, Sir.") }
            if q.timeIntervalSince(adesso) > 366 * 86_400 { return .no(troppoLontano) }
            let conGiorno = giornoSuo != nil ? cal.startOfDay(for: q) : nil
            return scambio(t, nuova: q, giorno: conGiorno, motivo: motivo, cal) ?? .chiama(q, motivo: motivo, traMinuti: false, conData: giornoSuo.map { m[$0.posto].contains("/") } ?? false)
        }
        // nessuna ora: se la frase dice solo quando (o il perché), manca l'ora; se no («chiamami quando arrivi») va a JARVIS
        let perche = inizioMotivo(t).map { max($0, dopo) } ?? t.count
        let fine = min(perche, (dopo..<t.count).first(where: { pezzo[$0] != pezzo[v] || ["che", "perche"].contains(t[$0]) }) ?? t.count)
        let fraGiorni = ordine.contains(where: { ["tra", "fra"].contains(t[$0.posto]) && $0.posto >= dopo && $0.posto < fine && giornoDetto(t, $0.posto, adesso: adesso, cal) != nil })      // «chiamami tra una settimana»
        guard relativa || fraGiorni || fissa != nil || t[dopo..<fine].allSatisfy({ soloQuando.contains($0) || eGiorno($0) || eRipetuta($0) || cortesie.contains($0) }) else { return nil }
        let dettoQuando = relativa || fissa != nil || t[dopo..<fine].contains(where: { eGiorno($0) || eRipetuta($0) || ["dopo", "tardi", "tra", "fra"].contains($0) })
        let soloLui = t[..<v].allSatisfy { neutra($0) }
        let nudo = fine == t.count || fine == perche                      // dopo non c'è un'altra frase
        // 26 dic: «vado a dormire, chiamami domattina», «domani mi chiami?», «alle 9 ho la riunione, chiamami». «Mi chiami?» e «quando arrivi chiamami»
        // sono un discorso
        if soloLui, nudo, verbi.contains(t[v]) || dettoQuando || t[..<v].contains(where: { eGiorno($0) || eRipetuta($0) }) { return .mancaOra(frase) }
        let chiede = imperativi.contains(t[v]) || ordine.allSatisfy { $0.zona != 1 || neutra(t[$0.posto]) }
        return chiede && (dettoQuando || !ore.isEmpty) ? .mancaOra(frase) : nil
    }

    static let soloQuando: Set<String> = ["domani", "dopodomani", "domattina", "stasera", "oggi", "stamattina", "stanotte", "mattina", "sera", "pomeriggio",
                                          "nel", "di", "al", "questa", "questo", "pure", "piu", "tardi", "dopo", "poi", "ancora", "per", "jarvis", "giarvis",
                                          "grazie", "tra", "fra", "un", "poco", "po", "attimo", "tu", "anche"]

    /// La risposta a «A che ora, Sir?»: «alle 8», «otto e mezza», «tra un'ora», «alle 9 di sera», «adesso», «il 28 alle 9». Nil: ha detto altro.
    static func completa(_ sospesa: String, con risposta: String, adesso: Date = Date(), fuso: TimeZone = .current) -> Richiesta? {
        // 22 dic: «facciamo alle 8», «va bene, alle 9»: conta quello che viene dopo
        let risposta = risposta.replacingOccurrences(of: #"^\s*(va bene|facciamo|diciamo|direi)[\s,]+"#, with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"^\s*l['’]una"#, with: "all'una", options: [.regularExpression, .caseInsensitive])
        let t = conGiorni(parole(risposta), intervalli: false)
        guard let prima = t.first, t.count <= 10 else { return nil }
        let frase = sospesa.trimmingCharacters(in: CharacterSet(charactersIn: " .!?,"))
        // 26 dic: «sposta la chiamata» → «A che ora, Sir?» → «alle 9», «a domani», «di mezz'ora»
        if parole(sospesa).contains(where: { sposta[$0] != nil }) {
            if case .sposta(let q, let d)? = capisci(frase + ", " + (ora(t, da: 0) != nil && durataDetta(t, da: 0) == nil ? "alle " : "") + risposta, adesso: adesso, fuso: fuso) { return .sposta(q, a: d) }
            return nil
        }
        // 26 dic: «adesso», «anche subito»
        let subito: Set<String> = ["adesso", "ora", "subito", "immediatamente"]
        if t.contains(where: { subito.contains($0) }), t.allSatisfy({ subito.contains($0) || parolette.contains($0) || ["va", "vuoi", "puoi", "dai"].contains($0) }) {
            return .adesso(motivo: motivo(sospesa))
        }
        let inizi: Set<String> = ["alle", "all", "le", "a", "ad", "tra", "fra", "verso", "per", "domani", "dopodomani", "domattina", "stasera", "stanotte", "stamattina", "oggi"]
        let minuti = traQuanto(t, da: 0) != nil                                  // 26 dic: «dieci minuti» (era alle 10), «mezz'ora»
        guard inizi.contains(prima) || eGiorno(prima) || eRipetuta(prima) || minuti || ora(t, da: 0) != nil else { return nil }
        let detta = minuti ? "tra " + risposta : ora(t, da: 0) != nil && prima != "a" ? "alle " + risposta : risposta
        switch capisci(frase + ", " + detta, adesso: adesso, fuso: fuso) {
        case .chiama(let q, let motivo, let tra, let conData)?: return .chiama(q, motivo: motivo, traMinuti: tra, conData: conData)
        case .ogni(let x)?: return .ogni(x)
        case .no(let perche)?: return .no(perche)
        default: return nil
        }
    }

    /// «… per la riunione» → «la riunione» (con gli accenti com'erano). Non «per le 8», «per domani» né «per favore».
    static func motivo(_ frase: String) -> String {
        var da = frase.startIndex
        while let r = frase.range(of: #"(^|[\s,])per\s+"#, options: [.regularExpression, .caseInsensitive], range: da..<frase.endIndex) {
            da = r.upperBound                                          // 22 dic: com'era detta («per Bea», prima «per bea»)
            var resto = String(frase[da...])
            guard inizioMotivo(["per"] + conGiorni(parole(resto))) == 0 else { continue }
            for fine in [" alle ", " all'", " tra ", " fra ", " domani", " dopodomani", " stasera", " oggi", " verso ", " per le ", ",", " chiamami", " telefonami",
                         " richiamami", " mi chiami", " ogni ", " tutti i ", " tutte le ", " invece ", " anziché ", " al posto ", " fino a", " tranne ", " da domani", " adesso", " subito"] {
                if let x = resto.range(of: fine, options: .caseInsensitive) { resto = String(resto[..<x.lowerBound]) }
            }
            // 26 dic: «per la visita il 28», «per il volo dal 2 gennaio», «per la palestra il lunedì», «per il corso lunedì 28»: il giorno è della chiamata.
            // «Per la riunione del 28» resta intera
            let giorno = "(luned[iì]|marted[iì]|mercoled[iì]|gioved[iì]|venerd[iì]|sabato|domenica)"
            if let x = resto.range(of: #"\s+((il|dal|dall['’]|l['’]|"# + giorno + #"(\s+il)?)\s*([0-9]{1,2}(?![0-9:])|primo\s)|(il|la|dal|dalla)\s+"# + giorno + "|nei (giorni|week))", options: [.regularExpression, .caseInsensitive]) {
                resto = String(resto[..<x.lowerBound])
            }
            resto = resto.trimmingCharacters(in: CharacterSet(charactersIn: " .!?;:«»\"")).replacingOccurrences(of: "  ", with: " ")
            // «per la riunione venerdì alle 9»: il venerdì è della chiamata; «la riunione di venerdì» resta intera
            resto = resto.replacingOccurrences(of: #"(?<! di)(?<! del) (lunedì|martedì|mercoledì|giovedì|venerdì|sabato|domenica)( mattina| sera| pomeriggio)?$"#,
                                               with: "", options: [.regularExpression, .caseInsensitive])
            // 26 dic: «per la riunione di domani»: al telefono diceva «per la riunione di.»
            resto = resto.replacingOccurrences(of: #"(\s+(di|del|della|e|che|a|con))+$"#, with: "", options: [.regularExpression, .caseInsensitive])
            return String(resto.prefix(80))
        }
        return ""
    }

    // MARK: le frasi di JARVIS (quelle del mockup)

    static func oraDetta(_ d: Date, fuso: TimeZone = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = fuso
        let c = cal.dateComponents([.hour, .minute], from: d)
        return "\(c.hour ?? 0):" + String(format: "%02d", c.minute ?? 0)
    }

    /// «alle 8:00», «all'1:10»; «delle 8:00», «dell'1:10» (25 dic, debug: di notte diceva «La chiamo alle 1:10, Sir.»).
    static func conPrep(_ prep: String, _ ora: String) -> String {
        ora == "1" || ora.hasPrefix("1:") ? "\(prep.dropLast())'\(ora)" : "\(prep) \(ora)"
    }

    static let nomiGiorni = ["domenica", "lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato"]

    /// «oggi», «domani», «lunedì»; con la data se l'ha detta lui o se è più in là di sei giorni: «lunedì 28 dicembre», «venerdì primo gennaio».
    static func giornoParlato(_ q: Date, conData: Bool = false, adesso: Date, _ cal: Calendar) -> String {
        let fra = giorniFra(adesso, q, cal)
        if fra == 0 { return "oggi" }
        if fra == 1 { return "domani" }
        let c = cal.dateComponents([.year, .month, .day, .weekday], from: q)
        let nome = nomiGiorni[(c.weekday ?? 1) - 1], n = c.day ?? 1
        guard conData || fra > 6 else { return nome }
        return "\(nome) \(n == 1 ? "primo" : String(n)) \(mesi[(c.month ?? 1) - 1])" + (fra > 180 ? " \(c.year ?? 0)" : "")
    }

    /// «domani alle 8:00». La mezzanotte è quella in cui il giorno finisce: «stanotte a mezzanotte», «giovedì 31 dicembre a mezzanotte».
    static func quandoParlato(_ q: Date, conData: Bool = false, adesso: Date, _ cal: Calendar) -> String {
        let ora = oraDetta(q, fuso: cal.timeZone)
        guard ora == "0:00", let sera = cal.date(byAdding: .day, value: -1, to: q) else { return "\(giornoParlato(q, conData: conData, adesso: adesso, cal)) \(conPrep("alle", ora))" }
        let g = giornoParlato(sera, conData: conData, adesso: adesso, cal)
        return "\(g == "oggi" ? "stanotte" : g) a mezzanotte"
    }

    /// «La chiamo alle 16:55, Sir.» (tra N minuti), «La chiamo domani alle 8:00, Sir.», «La chiamo lunedì 28 dicembre alle 9:30, Sir.»
    static func frasePresa(_ q: Date, traMinuti: Bool, conData: Bool = false, adesso: Date = Date(), fuso: TimeZone = .current) -> String {
        if traMinuti { return "La chiamo \(conPrep("alle", oraDetta(q, fuso: fuso))), Sir." }
        return "La chiamo \(quandoParlato(q, conData: conData, adesso: adesso, calendario(fuso))), Sir."
    }

    static func calendario(_ fuso: TimeZone) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = fuso
        return cal
    }

    /// I giorni di una chiamata fissa: «ogni mattina», «ogni sera», «ogni giorno», «dal lunedì al venerdì», «ogni lunedì e giovedì», «ogni giorno tranne la domenica».
    static func ogniDetto(_ giorni: [Int], ora h: Int) -> String {
        let g = Set(giorni)
        if g.count == 7 { return (4..<12).contains(h) ? "ogni mattina" : h >= 18 || h == 0 ? "ogni sera" : h < 4 ? "ogni notte" : "ogni giorno" }
        if g == [1, 2, 3, 4, 5] { return "dal lunedì al venerdì" }
        if g.count == 6, let via = (0..<7).first(where: { !g.contains($0) }) { return "ogni giorno tranne \(via == 0 ? "la" : "il") \(nomiGiorni[via])" }
        let nomi = [1, 2, 3, 4, 5, 6, 0].filter { g.contains($0) }.map { nomiGiorni[$0] }      // la settimana comincia dal lunedì
        return "ogni " + (nomi.count < 2 ? nomi.joined() : nomi.dropLast().joined(separator: ", ") + " e " + (nomi.last ?? ""))
    }

    /// «ogni mattina alle 8:00», «ogni venerdì a mezzanotte».
    static func ogniParlato(_ giorni: [Int], _ q: Date, _ cal: Calendar) -> String {
        let ora = oraDetta(q, fuso: cal.timeZone)
        if ora == "0:00" { return "\(ogniDetto(giorni.map { ($0 + 6) % 7 }, ora: 0)) a mezzanotte" }
        return "\(ogniDetto(giorni, ora: cal.component(.hour, from: q))) \(conPrep("alle", ora))"
    }

    /// Quello che si aggiunge a una chiamata fissa: «, da lunedì», «, fino a venerdì». `sera`: la mezzanotte è del giorno prima.
    static func daFino(dal: Date?, fino: Date?, mezzanotte: Bool, adesso: Date, _ cal: Calendar) -> String {
        func giorno(_ d: Date) -> String { giornoParlato(mezzanotte ? cal.date(byAdding: .day, value: -1, to: d) ?? d : d, adesso: adesso, cal) }
        let da = dal.map { ", da \(giorno($0))" } ?? ""
        return da + (fino.map { (da.isEmpty ? ", " : " ") + "fino a \(giorno($0))" } ?? "")
    }

    /// «La chiamo ogni mattina alle 8:00, Sir.», «La chiamo dal lunedì al venerdì alle 7:30, Sir, da giovedì 7 gennaio.»
    static func fraseFissa(_ x: Fissa, adesso: Date = Date(), fuso: TimeZone = .current) -> String {
        let cal = calendario(fuso), mezz = oraDetta(x.prima, fuso: fuso) == "0:00"
        return "La chiamo \(ogniParlato(x.giorni, x.prima, cal)), Sir\(daFino(dal: x.dal ? x.prima : nil, fino: x.fino, mezzanotte: mezz, adesso: adesso, cal))."
    }

    /// Una chiamata in programma, detta in fila con le altre: «domani alle 8:00», «ogni mattina alle 8:00». `coda`: da quando e fino a quando.
    static func detta(_ c: InProgramma, adesso: Date, _ cal: Calendar) -> (testo: String, coda: String) {
        guard !c.giorni.isEmpty else { return (quandoParlato(c.quando, adesso: adesso, cal), "") }
        let o = cal.dateComponents([.hour, .minute], from: c.quando)
        // se la prossima non è la prima che verrebbe (comincia più avanti, o ne ha saltata una), dice da quando
        let naturale = primaVolta(c.giorni, ora: o.hour ?? 0, minuti: o.minute ?? 0, dal: adesso, adesso: adesso, cal)
        let fino = c.fino.flatMap { giornoLetto($0, cal) }
        return (ogniParlato(c.giorni, c.quando, cal), daFino(dal: naturale.map { $0 < c.quando } ?? false ? c.quando : nil, fino: fino, mezzanotte: o.hour == 0 && o.minute == 0, adesso: adesso, cal))
    }

    static func giornoLetto(_ s: String, _ cal: Calendar) -> Date? {
        let x = s.split(separator: "-").compactMap { Int($0) }
        return x.count == 3 ? cal.date(from: DateComponents(year: x[0], month: x[1], day: x[2])) : nil
    }

    static func inFilaDetto(_ x: [String]) -> String { x.count < 2 ? x.joined() : x.dropLast().joined(separator: ", ") + " e " + (x.last ?? "") }

    static func quante(_ n: Int) -> String { [2: "due", 3: "tre", 4: "quattro", 5: "cinque"][n] ?? String(n) }

    /// Le chiamate in programma: «La chiamo domani alle 8:00, Sir, per la riunione.», «Ne ho due in programma, Sir: ogni mattina alle 8:00 e
    /// lunedì alle 9:00.»
    static func fraseElenco(_ c: [InProgramma], adesso: Date = Date(), fuso: TimeZone = .current) -> String {
        let cal = calendario(fuso)
        guard let prima = c.first else { return "Non ho chiamate in programma, Sir." }
        if c.count == 1 {
            let x = detta(prima, adesso: adesso, cal)
            return "La chiamo \(x.testo), Sir\(x.coda)\(prima.motivo.isEmpty ? "" : ", per \(prima.motivo)")."
        }
        return "Ne ho \(quante(c.count)) in programma, Sir: \(inFilaDetto(c.map { detta($0, adesso: adesso, cal).testo }))."
    }

    /// «Quale annullo?», «Quale sposto?»: le dice e aspetta la risposta (`scelta`).
    static func fraseQuale(_ c: [InProgramma], _ verbo: String, adesso: Date = Date(), fuso: TimeZone = .current) -> String {
        fraseElenco(c, adesso: adesso, fuso: fuso) + " Quale \(verbo)?"
    }

    /// Annullate (le ore), quelle che restano, cosa aveva chiesto.
    static func fraseAnnulla(ora: Int?, minuti: Int?, annullate: [InProgramma], restano: [InProgramma], adesso: Date = Date(), fuso: TimeZone = .current) -> String {
        let cal = calendario(fuso)
        // «delle 8:00»; se non è di oggi né di domani dice anche il giorno: «di lunedì alle 9:00»
        func quale(_ c: InProgramma) -> String {
            let g = giorniFra(adesso, c.quando, cal), ora = oraDetta(c.quando, fuso: fuso)
            return ora == "0:00" ? "di mezzanotte" : (0...1).contains(g) ? conPrep("delle", ora) : "di \(quandoParlato(c.quando, adesso: adesso, cal))"
        }
        if annullate.count == 1, let c = annullate.first {
            return c.giorni.isEmpty ? "Chiamata \(quale(c)) annullata, Sir." : "Annullata, Sir: non la chiamo più \(ogniParlato(c.giorni, c.quando, cal))."
        }
        if annullate.count > 1 {
            return annullate.allSatisfy({ $0.giorni.isEmpty }) ? "Chiamate \(inFilaDetto(annullate.map { quale($0) })) annullate, Sir."
                : "Annullate, Sir: \(inFilaDetto(annullate.map { detta($0, adesso: adesso, cal).testo }))."
        }
        if let ora { return "Non ho una chiamata \(conPrep("alle", "\(ora)" + (minuti.map { ":" + String(format: "%02d", $0) } ?? ""))), Sir." }
        return restano.count > 1 ? fraseQuale(restano, "annullo", adesso: adesso, fuso: fuso) : fraseElenco([], adesso: adesso, fuso: fuso)
    }

    /// Saltate solo in quei giorni: «Domani non la chiamo, Sir. Riprendo lunedì alle 8:00.» `dopo`: la chiamata fissa com'è adesso (nil: era l'ultima).
    static func fraseSaltata(_ giorni: [Date], dopo: InProgramma?, adesso: Date = Date(), fuso: TimeZone = .current) -> String {
        let cal = calendario(fuso), nomi = inFilaDetto(giorni.sorted().map { giornoParlato($0, adesso: adesso, cal) })
        return "\(nomi.prefix(1).uppercased() + nomi.dropFirst()) non la chiamo, Sir." + (dopo.map { " Riprendo \(quandoParlato($0.quando, adesso: adesso, cal))." } ?? "")
    }

    /// Non c'è: «Non ho chiamate domani, Sir.», «Non ho una chiamata lunedì alle 8, Sir.», «Non ho chiamate fisse, Sir.»
    static func fraseNiente(_ q: Quale, _ lista: [InProgramma], adesso: Date = Date(), fuso: TimeZone = .current) -> String {
        if lista.isEmpty { return fraseElenco([]) }
        let cal = calendario(fuso), giorni = q.giorni.isEmpty ? "" : " " + inFilaDetto(q.giorni.map { giornoParlato($0, conData: giorniFra(adesso, $0, cal) > 6, adesso: adesso, cal) })
        if let ora = q.ora { return "Non ho una chiamata\(giorni) \(conPrep("alle", "\(ora)" + (q.minuti.map { ":" + String(format: "%02d", $0) } ?? ""))), Sir." }
        if !giorni.isEmpty { return "Non ho chiamate\(giorni), Sir." }
        return q.fissa ? "Non ho chiamate fisse, Sir." : "Non ne ho una così, Sir. " + fraseElenco(lista, adesso: adesso, fuso: fuso)
    }

    /// «Spostata, Sir: la chiamo domani alle 9:00.» `fissa`: quella che resta com'era, spostata solo per una volta.
    static func fraseSpostata(_ c: InProgramma, fissa: InProgramma? = nil, conData: Bool = false, adesso: Date = Date(), fuso: TimeZone = .current) -> String {
        let cal = calendario(fuso)
        let dove = c.giorni.isEmpty ? quandoParlato(c.quando, conData: conData, adesso: adesso, cal) : ogniParlato(c.giorni, c.quando, cal)
        return "Spostata, Sir: la chiamo \(dove)\(fissa.map { ", e poi di nuovo \(ogniParlato($0.giorni, $0.quando, cal))" } ?? "")."
    }

    /// La riga in Impostazioni › Chiamate: «Oggi 16:55 · la riunione», «Domani 8:00», «Lunedì 4 gennaio 9:30», «Ogni mattina 8:00 · da lunedì».
    static func riga(_ c: InProgramma, adesso: Date = Date(), fuso: TimeZone = .current) -> String {
        let cal = calendario(fuso), ora = oraDetta(c.quando, fuso: fuso)
        let chi = c.giorni.isEmpty ? giornoParlato(c.quando, adesso: adesso, cal) : ogniDetto(c.giorni, ora: cal.component(.hour, from: c.quando))
        let coda = c.giorni.isEmpty ? "" : detta(c, adesso: adesso, cal).coda.replacingOccurrences(of: ", ", with: " · ")
        return chi.prefix(1).uppercased() + chi.dropFirst() + " " + ora + coda + (c.motivo.isEmpty ? "" : " · \(c.motivo)")
    }

    static let nonRiesco = "Non ci sono riuscito, Sir: non raggiungo il server."

    /// La data che arriva da jarvis-app («2026-12-22T07:00:00+00:00», a volte coi decimali).
    static func data(_ x: Any?) -> Date? {
        guard let s = x as? String else { return nil }
        let f = ISO8601DateFormatter()
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: s)
    }

    // MARK: 26 dic: quale chiamata, e dove va

    /// Quella chiamata cade nel giorno detto? Restituisce il giorno vero da saltare (la mezzanotte di venerdì sera è scritta sabato).
    static func cade(_ c: InProgramma, _ giorno: Date, _ cal: Calendar) -> Date? {
        let o = cal.dateComponents([.hour, .minute], from: c.quando)
        let vero = o.hour == 0 && o.minute == 0 ? cal.date(byAdding: .day, value: 1, to: giorno) ?? giorno : giorno
        if c.giorni.isEmpty { return cal.isDate(c.quando, inSameDayAs: vero) ? vero : nil }
        let scritto = giornoScritto(vero, cal)
        guard c.giorni.contains(cal.component(.weekday, from: vero) - 1), vero >= cal.startOfDay(for: c.quando), !c.salta.contains(scritto), c.fino.map({ scritto <= $0 }) ?? true else { return nil }
        return vero
    }

    /// Le chiamate che rispondono a quello che ha detto, e i giorni come valgono («lunedì» detto di lunedì è oggi, se la chiamata è oggi).
    static func scegli(_ lista: [InProgramma], _ q: Quale, adesso: Date, _ cal: Calendar) -> (chiamate: [InProgramma], giorni: [Date]) {
        if !q.id.isEmpty { return (lista.filter { q.id.contains($0.id) }, q.giorni) }
        var x = q
        let prime = trova(lista, x, cal)
        if !prime.isEmpty { return (prime, x.giorni) }
        if q.oOggi {
            x.giorni = q.giorni.map { giorniFra(adesso, $0, cal) == 7 ? cal.startOfDay(for: adesso) : $0 }
            let oggi = trova(lista, x, cal)
            if !oggi.isEmpty { return (oggi, x.giorni) }
        }
        // «domani dormo, non chiamarmi»: se domani non ce ne sono, le altre non c'entrano; «domani parto, annulla la chiamata delle 8» è quella delle 8
        guard q.forse, !q.tutte else { return ([], q.giorni) }
        x.giorni = []
        return (trova(lista, x, cal), [])
    }

    static func trova(_ lista: [InProgramma], _ q: Quale, _ cal: Calendar) -> [InProgramma] {
        return lista.filter { c in
            let o = cal.dateComponents([.hour, .minute], from: c.quando), h = o.hour ?? 0
            if q.fissa, c.giorni.isEmpty { return false }
            if !q.nei.isEmpty, Set(c.giorni).isDisjoint(with: q.nei) { return false }
            if let ora = q.ora, (h != ora && (ora == 0 || h != ora + 12)) || (q.minuti != nil && o.minute != q.minuti) { return false }      // «le 8» sono anche le 20, come per l'annullo
            switch q.parte {
            case "mattina"?, "mattino"?: if !(4..<13).contains(h) { return false }
            case "pomeriggio"?: if !(12..<19).contains(h) { return false }
            case "sera"?: if !(17..<24).contains(h) && h != 0 { return false }
            case "notte"?: if (6..<21).contains(h) { return false }
            default: break
            }
            return q.giorni.isEmpty || q.giorni.contains(where: { cade(c, $0, cal) != nil })
        }
    }

    /// «La chiamata del 28»: se il 28 ce n'è una programmata apposta e una di ogni mattina, è la prima.
    static func sceglieUna(_ lista: [InProgramma], _ q: Quale, adesso: Date, _ cal: Calendar) -> (chiamate: [InProgramma], giorni: [Date]) {
        let x = scegli(lista, q, adesso: adesso, cal), apposta = x.chiamate.filter { $0.giorni.isEmpty }
        return !q.tutte && !x.giorni.isEmpty && apposta.count == 1 ? (apposta, x.giorni) : x
    }

    enum Nuova: Equatable {
        /// La chiamata va lì. `giorni`: quelli nuovi di una fissa.
        case tutta(Date, giorni: [Int])
        /// Di una fissa si sposta una volta sola: quel giorno (`salta`) non chiama, chiama a quest'ora.
        case unaVolta(Date, salta: String)
        case no(String)
    }

    /// Dove finisce una chiamata spostata. `giorno`: quello detto per riconoscerla («la chiamata di domani»): di una fissa si sposta solo quella volta.
    static func nuova(_ c: InProgramma, _ d: Dove, giorno: Date?, adesso: Date, _ cal: Calendar) -> Nuova {
        let fissa = !c.giorni.isEmpty, vero = giorno.flatMap { cade(c, $0, cal) }
        let o = cal.dateComponents([.hour, .minute], from: c.quando), h0 = o.hour ?? 0, m0 = o.minute ?? 0
        let base = fissa ? vero.flatMap { cal.date(bySettingHour: h0, minute: m0, second: 0, of: $0) } ?? c.quando : c.quando
        // il giorno come lo direbbe lui: la mezzanotte è della sera prima
        func sera(_ q: Date) -> Date { cal.startOfDay(for: q.addingTimeInterval(-1)) }
        func alle(_ h: Int, _ m: Int, _ g: Date) -> Date? {
            let x = h == 0 && m == 0 ? cal.date(byAdding: .day, value: 1, to: g) ?? g : g
            return cal.date(bySettingHour: h, minute: m, second: 0, of: x)
        }
        var q: Date?
        if let n = d.di {
            q = base.addingTimeInterval(Double(d.verso < 0 ? -n : n) * 60)
        } else if let n = d.tra {
            q = Date(timeIntervalSinceReferenceDate: ((adesso.timeIntervalSinceReferenceDate + Double(n) * 60 + 30) / 60).rounded(.down) * 60)
        } else if let h = d.ora {
            let g = d.giorno ?? sera(base)
            if d.certa || h > 12 || h == 0 { q = alle(h, d.minuti, g) } else if d.giorno != nil {
                // «a lunedì alle 9»: come «chiamami lunedì alle 9»; se per oggi è passata, quella di sera
                q = alle(h, d.minuti, g)
                if let p = q, p <= adesso, h < 12 { q = alle(h + 12, d.minuti, g) }
            } else {
                // «alle 9»: di mattina o di sera? Quella più vicina all'ora di prima, dalla parte detta («anticipa» prima, «rimanda» dopo)
                let due = [alle(h % 24, d.minuti, g), alle(h + 12 > 23 ? h : h + 12, d.minuti, g)].compactMap { $0 }
                let rif = alle(h0, m0, g) ?? base
                let buone = due.filter { $0 > adesso && (d.verso == 0 || (d.verso < 0 ? $0 < base : $0 > base)) }
                q = (buone.isEmpty ? due : buone).min(by: { a, b in
                    let x = abs(a.timeIntervalSince(rif)), y = abs(b.timeIntervalSince(rif))
                    return x == y ? a > b : x < y
                })
            }
            if d.giorno == nil, d.verso >= 0, let p = q, p <= adesso { q = cal.date(byAdding: .day, value: 1, to: p) }      // oggi quell'ora è passata: domani
        } else if let g = d.giorno {
            q = alle(h0, m0, g)
        }
        guard let q, q > adesso else { return .no("Quell'ora è già passata, Sir.") }
        if q.timeIntervalSince(adesso) > 366 * 86_400 { return .no(troppoLontano) }
        guard fissa else { return .tutta(q, giorni: []) }
        let n = cal.dateComponents([.hour, .minute], from: q), scritto = giornoScritto(vero ?? base, cal)
        if giorno != nil || d.tra != nil { return .unaVolta(q, salta: scritto) }
        var giorni = c.giorni
        if d.giorno != nil {
            guard c.giorni.count == 1, let w = d.settimana else { return .unaVolta(q, salta: scritto) }      // «la chiamata di ogni lunedì a martedì»; se no solo la prossima
            giorni = [n.hour == 0 && n.minute == 0 ? (w + 1) % 7 : w]
        } else {
            let passo = giorniFra(base, q, cal)                                      // «di un'ora» oltre la mezzanotte: cambiano anche i giorni
            if passo != 0, d.di != nil { giorni = giorni.map { ($0 + passo + 7) % 7 }.sorted() }
        }
        guard let prima = primaVolta(giorni, ora: n.hour ?? 0, minuti: n.minute ?? 0, dal: d.giorno == nil ? min(q, max(cal.startOfDay(for: c.quando), adesso)) : adesso, salta: c.salta, adesso: adesso, cal)
        else { return .no("Quell'ora è già passata, Sir.") }
        return .tutta(prima, giorni: giorni)
    }

    /// La risposta a «Quale annullo?», «Quale sposto?»: «quella delle 8», «la prima», «di lunedì», «tutte e due». Nil: ha detto altro.
    static func scelta(_ r: Richiesta, con risposta: String, fra lista: [InProgramma], adesso: Date = Date(), fuso: TimeZone = .current) -> Richiesta? {
        let cal = calendario(fuso), t = comeChiamami(parole(risposta), intervalli: false)
        guard !t.isEmpty, t.count <= 9 else { return nil }
        let frase = t.joined(separator: " ")
        if ["nessuna", "niente", "lascia stare", "lascia perdere", "lasciamo stare", "lasciamo perdere", "come non detto", "non importa", "no niente", "no lascia stare"].contains(frase) { return .no("Va bene, Sir: resta tutto com'è.") }
        let vuote: Set<String> = parolette.union(["quella", "la", "l", "chiamata", "credo", "penso", "vada", "togli", "annulla", "cancella", "sposta", "per"])
        var scelte: [InProgramma] = []
        let ordine = ["prima": 0, "seconda": 1, "terza": 2, "quarta": 3, "quinta": 4]
        if let k = t.first(where: { ordine[$0] != nil || $0 == "ultima" }), t.allSatisfy({ $0 == k || vuote.contains($0) }) {
            let n = ordine[k] ?? lista.count - 1
            if lista.indices.contains(n) { scelte = [lista[n]] }
        } else if t.contains(where: { ["tutte", "entrambe"].contains($0) }), t.allSatisfy({ ["tutte", "entrambe", "due", "tre", "quattro"].contains($0) || vuote.contains($0) }) {
            if case .sposta = r { return nil }
            scelte = lista
        } else {
            // «alle 8» → «delle 8», «domani» → «di domani»: poi si legge come dopo «la chiamata»
            var x: [String] = []
            for (k, p) in t.enumerated() {
                let prima = k > 0 ? t[k - 1] : ""
                if ["alle", "all", "le"].contains(p), ora(t, da: k + 1) != nil { x.append("delle") }
                else if eGiorno(p) || p.hasPrefix("@"), !["di", "del", "dell", "della", "da", "dal"].contains(prima) { x += ["di", p] }
                else if k == 0, ora(t, da: 0) != nil { x += ["delle", p] }
                else { x.append(p) }
            }
            var q = Quale(), k = 0
            while k < x.count {
                if let y = qualeDetta(x, k, x.count, adesso: adesso, cal) {
                    q = q.con(y.quale)
                    k = y.fine
                } else if vuote.contains(x[k]) { k += 1 } else { return nil }
            }
            if q != Quale() { scelte = sceglieUna(lista, q, adesso: adesso, cal).chiamate }
        }
        guard !scelte.isEmpty else { return nil }
        let id = scelte.map { $0.id }
        switch r {
        case .sposta(let q, let d): return id.count == 1 ? .sposta(Quale(giorni: q.giorni, id: id), a: d) : nil
        case .togli(let q): return .togli(Quale(giorni: q.giorni, id: id))
        default: return .togli(Quale(id: id))
        }
    }

    /// Ci ripensa subito dopo «La chiamo domani alle 8:00, Sir.»: «no, alle 9», «facciamo alle 9 e mezza», «spostala a lunedì», «annullala», «no, chiamami alle 9».
    /// Vale solo per la frase che viene subito dopo. `c`: la chiamata appena detta (nil: ne ha appena sentite più d'una, «togli quella delle 8»).
    static func ripensa(_ frase: String, su c: InProgramma?, adesso: Date = Date(), fuso: TimeZone = .current) -> Richiesta? {
        let cal = calendario(fuso), t = comeChiamami(parole(frase), intervalli: false)
        let quella = c.map { Quale(id: [$0.id]) }
        let via: Set<String> = ["annullala", "cancellala", "toglila", "eliminala"]
        func vuota(_ p: String) -> Bool { parolette.contains(p) || ["pure", "gia", "adesso", "ora", "subito"].contains(p) }
        if let quella, t.contains(where: { via.contains($0) }), t.allSatisfy({ via.contains($0) || vuota($0) }) { return .togli(quella) }
        if let quella, ["lascia stare", "lascia perdere", "come non detto", "no lascia stare", "anzi lascia stare", "ma no lascia stare"].contains(t.joined(separator: " ")) { return .togli(quella) }
        // «togli quella delle 8», «sposta quella di domani alle 10»: come con «la chiamata»
        if let k = t.firstIndex(where: { ["quella", "quelle"].contains($0) }), k > 0, k + 1 < t.count, toglie.contains(t[k - 1]) || sposta[t[k - 1]] != nil {
            let x = frase.replacingOccurrences(of: #"\bquell([ae])\b"#, with: "la chiamata", options: [.regularExpression, .caseInsensitive])
            let r = capisci(x, adesso: adesso, fuso: fuso)
            switch r {
            case .annulla?, .togli?, .sposta?: return r
            default: return nil
            }
        }
        guard let quella, let c else { return nil }
        let correzione: Set<String> = ["no", "anzi", "meglio", "facciamo", "scusa", "scusi", "preferisco", "preferirei", "mettila", "falla", "fammela", "facciamola", "piuttosto"]
        guard let i = t.firstIndex(where: { correzione.contains($0) || (sposta[$0] != nil && $0.hasSuffix("la")) }) else { return nil }
        // «no, chiamami alle 9»: al posto di quella di prima
        if t.contains(where: { imperativi.contains($0) }) {
            guard case .chiama(let q, let motivo, _, _)? = capisci(frase, adesso: adesso, fuso: fuso), c.giorni.isEmpty else { return nil }
            let o = cal.dateComponents([.hour, .minute], from: q)
            return .sposta(quella, a: Dove(ora: o.hour, minuti: o.minute ?? 0, certa: true, giorno: o.hour == 0 && o.minute == 0 ? cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: q)) : cal.startOfDay(for: q), motivo: motivo))
        }
        var d = Dove(), k = 0
        if let v = t.first(where: { sposta[$0] != nil }) { d.verso = sposta[v] ?? 0 }
        while k < t.count {
            if k >= i, let x = doveDetto(t, k, t.count, dopoOra: d.ora != nil, adesso: adesso, cal) {
                d = d.con(x.dove)
                k = x.fine
            } else if vuota(t[k]) || correzione.contains(t[k]) || sposta[t[k]] != nil { k += 1 } else { return nil }
        }
        return d.detto && (d.parte == nil || d.ora != nil) ? .sposta(quella, a: d.chiuso) : nil
    }

    // MARK: al telefono: il congedo

    /// Al telefono con JARVIS: «grazie, Jarvis, a dopo», «ciao», «a dopo», «basta così», «è tutto», «niente, grazie». Solo parole di
    /// saluto (una domanda dopo il «grazie» va a JARVIS); «sì» o «no» da soli no.
    static func congedo(_ frase: String) -> Bool {
        let t = parole(frase)
        guard !t.isEmpty else { return false }
        let saluto: Set<String> = ["grazie", "mille", "a", "dopo", "ciao", "ok", "okay", "va", "bene", "perfetto", "ottimo", "benissimo", "basta", "cosi",
                                   "e", "tutto", "niente", "nient", "altro", "no", "piu", "tardi", "ci", "sentiamo", "chiudi", "pure", "riattacca",
                                   "metti", "giu", "buona", "buon", "giornata", "serata", "notte", "buonanotte", "sir", "allora", "si", "d", "accordo",
                                   "daccordo", "arrivederci", "jarvis", "giarvis", "jervis", "posto", "a posto", "apposto", "sono", "ho", "capito", "fatto"]
        guard t.allSatisfy({ saluto.contains($0) }) else { return false }
        let chiave: Set<String> = ["grazie", "ciao", "dopo", "basta", "niente", "riattacca", "buonanotte", "sentiamo", "tardi", "arrivederci"]
        if t.contains(where: { chiave.contains($0) }) { return true }
        // «metti giù» (non «più giù»), «buona serata» (non «serata»), «chiudi» (non «chiudi tutto»: sono le sezioni)
        for (a, b) in zip(t, t.dropFirst()) where (a == "metti" && b == "giu") || (["buona", "buon"].contains(a) && ["giornata", "serata", "notte"].contains(b)) {
            return true
        }
        if t.contains("chiudi"), !t.contains("tutto") { return true }
        let tutto = t.firstIndex(of: "tutto")
        return tutto.map { $0 > 0 && t[$0 - 1] == "e" } ?? false      // «è tutto», non «tutto bene»
    }
}

/// La richiesta capita, fatta con jarvis-app: restituisce la frase di JARVIS. `chiama`: la strada verso jarvis-app (iPhone o polso).
@MainActor
enum ChiamateAVoce {
    /// Quello che JARVIS ha appena chiesto (vale un minuto): «A che ora, Sir?», o quale fra più chiamate.
    private enum Attesa { case ora(String), quale(ComandoChiamata.Richiesta, fra: [ComandoChiamata.InProgramma]) }
    private static var attesa: (cosa: Attesa, quando: Date)?
    /// 26 dic: la frase di prima parlava delle chiamate: «no, alle 9», «spostala a lunedì», «annullala» sono per quella (nil: ne ha sentite più d'una).
    /// Vale per la frase dopo, entro un minuto e mezzo; qualunque altra cosa dica, finisce.
    private static var appena: (chiamata: ComandoChiamata.InProgramma?, quando: Date)?
    /// Quella programmata un attimo prima: «chiamami alle 8», poi «chiamami alle 9» → «… alle 9:00, Sir, oltre che alle 8:00.»
    private static var precedente: ComandoChiamata.InProgramma?

    /// La frase è una chiamata (o la risposta a quello che JARVIS ha appena chiesto)? `consuma`: la si sta facendo adesso: quello che era in sospeso
    /// finisce qui, anche se ha detto altro. Senza `consuma` si guarda soltanto (mentre il signore sta ancora parlando).
    static func capisci(_ frase: String, consuma: Bool) -> ComandoChiamata.Richiesta? {
        let a = attesa, prima = appena
        if consuma {
            attesa = nil
            appena = nil
            precedente = nil
        }
        if let a, Date().timeIntervalSince(a.quando) < 60 {
            switch a.cosa {
            case .ora(let sospesa): if let c = ComandoChiamata.completa(sospesa, con: frase) { return c }
            case .quale(let r, let fra):
                // una richiesta intera («annulla la chiamata di ogni mattina») vale da sola; «quella delle 8» è la risposta
                if let c = ComandoChiamata.capisci(frase) { return c }
                if let c = ComandoChiamata.scelta(r, con: frase, fra: fra) { return c }
            }
        }
        if let prima, Date().timeIntervalSince(prima.quando) < 90 {
            if let c = ComandoChiamata.ripensa(frase, su: prima.chiamata) { return c }
            if consuma { precedente = prima.chiamata }
        }
        return ComandoChiamata.capisci(frase)
    }

    static func esegui(_ r: ComandoChiamata.Richiesta, chiama: ([String: Any]) async -> [String: Any]?) async -> String {
        let cal = ComandoChiamata.calendario(.current), iso = ISO8601DateFormatter()
        func lista(_ x: Any?) -> [ComandoChiamata.InProgramma] {
            (x as? [[String: Any]] ?? []).compactMap { ComandoChiamata.InProgramma($0) }.sorted { $0.quando < $1.quando }
        }
        /// Programma e se la ricorda, per «no, alle 9».
        func programma(_ quando: Date, _ motivo: String, _ regola: [String: Any]? = nil) async -> Bool {
            var corpo: [String: Any] = ["azione": "ch_programma", "quando": iso.string(from: quando), "motivo": motivo]
            if let regola { corpo["regola"] = regola }
            guard let o = await chiama(corpo), let c = o["chiamata"] as? [String: Any] else { return false }
            appena = (ComandoChiamata.InProgramma(c), Date())
            return true
        }
        switch r {
        case .chiama(let quando, let motivo, let traMinuti, let conData):
            let prima = precedente
            guard await programma(quando, motivo) else { return ComandoChiamata.nonRiesco }
            let frase = ComandoChiamata.frasePresa(quando, traMinuti: traMinuti, conData: conData)
            // «chiamami alle 8» e subito dopo «chiamami alle 9»: restano tutte e due, e lo dice
            guard let prima, prima.giorni.isEmpty, prima.quando != quando, prima.quando > Date(), cal.isDate(prima.quando, inSameDayAs: quando) else { return frase }
            return frase.dropLast() + ", oltre che \(ComandoChiamata.conPrep("alle", ComandoChiamata.oraDetta(prima.quando)))."
        case .ogni(let x):
            let c = cal.dateComponents([.hour, .minute], from: x.prima)
            var regola: [String: Any] = ["giorni": x.giorni, "h": c.hour ?? 0, "m": c.minute ?? 0]
            if let fino = x.fino { regola["fino"] = ComandoChiamata.giornoScritto(fino, cal) }
            guard await programma(x.prima, x.motivo, regola) else { return ComandoChiamata.nonRiesco }
            return ComandoChiamata.fraseFissa(x)
        case .adesso(let motivo):
            #if os(iOS)
            if ChiamataJarvis.attiva { return "Siamo già al telefono, Sir." }
            #endif
            guard let o = await chiama(["azione": "ch_programma", "adesso": true, "motivo": motivo]), let n = (o["iphone"] as? NSNumber)?.intValue else { return ComandoChiamata.nonRiesco }
            return n > 0 ? "La chiamo subito, Sir." : "L'iPhone non è ancora registrato per le chiamate, Sir: apra JARVIS sull'iPhone e riprovi."
        case .annulla(let ora, let minuti):
            var corpo: [String: Any] = ["azione": "ch_annulla"]
            if let ora { corpo["ora"] = ora }
            if let minuti { corpo["minuti"] = minuti }
            guard let o = await chiama(corpo), o["annullate"] != nil else { return ComandoChiamata.nonRiesco }
            let via = lista(o["annullate"]), restano = lista(o["programmate"])
            if via.isEmpty, ora == nil, restano.count > 1 { attesa = (.quale(r, fra: restano), Date()) }
            return ComandoChiamata.fraseAnnulla(ora: ora, minuti: minuti, annullate: via, restano: restano)
        case .annullaTutte:
            guard let o = await chiama(["azione": "ch_annulla", "tutte": true]), o["annullate"] != nil else { return ComandoChiamata.nonRiesco }
            return ComandoChiamata.fraseAnnulla(ora: nil, minuti: nil, annullate: lista(o["annullate"]), restano: [])
        case .togli(let q):
            guard let o = await chiama(["azione": "ch_voci"]), o["programmate"] != nil else { return ComandoChiamata.nonRiesco }
            let tutte = lista(o["programmate"]), (trovate, detti) = ComandoChiamata.sceglieUna(tutte, q, adesso: Date(), cal)
            guard !trovate.isEmpty else { return ComandoChiamata.fraseNiente(q, tutte) }
            if trovate.count > 1, !q.tutte, q.id.isEmpty {
                attesa = (.quale(r, fra: trovate), Date())
                return ComandoChiamata.fraseQuale(trovate, "annullo")
            }
            // di una fissa, se ha detto il giorno, si salta quello e basta
            var salta = Set<String>(), giorni: [Date] = []
            for c in trovate where !c.giorni.isEmpty {
                if q.salta { salta.insert(ComandoChiamata.giornoScritto(c.quando, cal)); giorni.append(c.quando.addingTimeInterval(-1)) }
                for g in detti { if let vero = ComandoChiamata.cade(c, g, cal) { salta.insert(ComandoChiamata.giornoScritto(vero, cal)); giorni.append(g) } }
            }
            var corpo: [String: Any] = ["azione": "ch_annulla", "ids": trovate.map { $0.id }]
            if !salta.isEmpty { corpo["salta"] = salta.sorted() }
            guard let x = await chiama(corpo), x["annullate"] != nil else { return ComandoChiamata.nonRiesco }
            let saltate = lista(x["saltate"])
            if giorni.isEmpty { return ComandoChiamata.fraseAnnulla(ora: nil, minuti: nil, annullate: lista(x["annullate"]), restano: []) }
            return ComandoChiamata.fraseSaltata(Array(Set(giorni.map { cal.startOfDay(for: $0) })), dopo: saltate.first)
        case .sposta(let q, let dove):
            guard let o = await chiama(["azione": "ch_voci"]), o["programmate"] != nil else { return ComandoChiamata.nonRiesco }
            let tutte = lista(o["programmate"]), (trovate, detti) = ComandoChiamata.sceglieUna(tutte, q, adesso: Date(), cal)
            guard let c = trovate.first else {
                // «chiamami alle 9 invece che alle 8», e alle 8 non c'è niente
                if let x = dove.seNoFissa { return await esegui(.ogni(x), chiama: chiama) }
                guard let quando = dove.seNo else { return ComandoChiamata.fraseNiente(q, tutte) }
                return await programma(quando, dove.motivo) ? ComandoChiamata.frasePresa(quando, traMinuti: false) : ComandoChiamata.nonRiesco
            }
            if trovate.count > 1 {
                attesa = (.quale(r, fra: trovate), Date())
                return ComandoChiamata.fraseQuale(trovate, "sposto")
            }
            var corpo: [String: Any] = ["azione": "ch_sposta", "id": c.id]
            switch ComandoChiamata.nuova(c, dove, giorno: detti.first(where: { ComandoChiamata.cade(c, $0, cal) != nil }), adesso: Date(), cal) {
            case .no(let perche): return perche
            case .unaVolta(let quando, let salta):
                corpo["quando"] = iso.string(from: quando)
                corpo["salta"] = salta
            case .tutta(let quando, let giorni):
                corpo["quando"] = iso.string(from: quando)
                if !giorni.isEmpty { corpo["giorni"] = giorni }
            }
            guard let x = await chiama(corpo), let nuova = (x["chiamata"] as? [String: Any]).flatMap({ ComandoChiamata.InProgramma($0) }) else { return ComandoChiamata.nonRiesco }
            appena = (nuova, Date())
            return ComandoChiamata.fraseSpostata(nuova, fissa: (x["fissa"] as? [String: Any]).flatMap { ComandoChiamata.InProgramma($0) })
        case .mancaOra(let frase):
            attesa = (.ora(frase), Date())
            return "A che ora, Sir?"
        case .no(let perche):
            return perche
        case .elenco:
            guard let o = await chiama(["azione": "ch_voci"]), o["programmate"] is [[String: Any]] else { return ComandoChiamata.nonRiesco }
            let tutte = lista(o["programmate"])
            appena = (tutte.count == 1 ? tutte.first : nil, Date())
            return ComandoChiamata.fraseElenco(tutte)
        }
    }
}
