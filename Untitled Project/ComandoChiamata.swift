import Foundation

// MARK: - 16.0 (35) · MARK XVI: «JARVIS, CHIAMAMI ALLE 8»
//
// Il signore, 21 dic: «aggiungiamo Jarvis che chiama al telefono»; mockup MARK XVI approvato («ok confermo»). Le frasi a voce
// della chiamata, uguali sull'iPhone e al polso: «chiamami tra un minuto», «chiamami alle 8 per la riunione», «annulla la chiamata
// delle 8». Qui solo testo e date (le prove della voce le provano sul codice vero); la chiamata la programma jarvis-app
// (ch_programma) e all'ora la fa squillare sull'iPhone. Gratis: niente cervello, niente modelli.

nonisolated enum ComandoChiamata {
    enum Richiesta: Equatable {
        /// `traMinuti`: detto «tra N minuti» (la frase dice solo l'ora); se no dice anche il giorno («domani alle 8:00»).
        case chiama(Date, motivo: String, traMinuti: Bool)
        /// L'ora detta (nil: «annulla la chiamata», vale se ce n'è una sola); i minuti solo se detti («delle 8 e mezza»).
        case annulla(ora: Int?, minuti: Int?)
        /// «Annulla tutte le chiamate»: tutte quelle in programma.
        case annullaTutte
        /// 22 dic (debug): «quando mi chiami?», «quali chiamate ho in programma?»: le dice l'app (il cervello non le conosce).
        case elenco
        /// 22 dic (debug): «chiamami», «chiamami stasera», «chiamami domani per la riunione»: manca l'ora, JARVIS la chiede. Prima andava
        /// al cervello, che le chiamate non le sa programmare (poteva dire di sì e non chiamare mai). Porta la frase, per completarla.
        case mancaOra(String)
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
    static let toglie: Set<String> = ["annulla", "cancella", "elimina", "togli", "disdici", "annullami", "cancellami"]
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
        if giorniDetti.contains(p) || parti.contains(p) || p.contains(":") { return true }
        if numero(p) != nil { return !["un", "uno", "una"].contains(p) }
        return ["adesso", "ora", "ore", "subito", "alle", "all", "tra", "fra", "verso", "minuto", "minuti", "mezzogiorno", "mezzanotte", "mezza", "mezzo", "mezz",
                "mezzora", "quarto", "quarti"].contains(p)
    }

    /// Le parole della frase: minuscole, senza accenti né punteggiatura (restano solo i due punti di «8:30»), senza «Jarvis» davanti.
    /// `pause`: con un «§» dove c'è una virgola o un punto.
    static func parole(_ frase: String, pause: Bool = false) -> [String] {
        let nuda = frase.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased()
        var t = (pause ? nuda.replacingOccurrences(of: "[,.;!?…]+(?![0-9])", with: " § ", options: .regularExpression) : nuda)
            .replacingOccurrences(of: pause ? "[^a-z0-9:§]+|(?<![0-9]):|:(?![0-9])" : "[^a-z0-9:]+|(?<![0-9]):|:(?![0-9])", with: " ", options: .regularExpression)
            .split(separator: " ").map(String.init)
        while let p = t.first, ["ehi", "ok", "hey", "jarvis", "giarvis", "jervis", "§"].contains(p) { t.removeFirst() }
        return t
    }

    /// A quale pezzo della frase appartiene ogni parola di `t` (i pezzi li dividono virgole e punti); tutte 0 se non torna il conto.
    static func pezzi(_ frase: String, _ t: [String]) -> [Int] {
        var n = 0, dove: [Int] = [], parole: [String] = []
        for p in comeChiamami(ComandoChiamata.parole(frase, pause: true)) {
            if p == "§" { n += 1 } else { dove.append(n); parole.append(p) }
        }
        return parole == t ? dove : t.map { _ in 0 }
    }

    /// 22 dic (debug): «mi puoi chiamare tra venti minuti», «fammi una chiamata alle 9», «svegliami con una chiamata alle 7» sono
    /// «chiamami…» (andavano al cervello, che non le sa programmare). «Fammi una chiamata a Bea» no: è per lei. 26 dic: in qualunque punto
    /// della frase («domani mi puoi chiamare alle 8?», «svegliami alle 7 con una chiamata»).
    static func comeChiamami(_ frase: [String]) -> [String] {
        var t = frase
        func dove(_ modi: [String]) -> Range<Int>? {
            for m in modi {
                let p = m.split(separator: " ").map(String.init)
                if let i = t.indices.first(where: { t[$0...].starts(with: p) }) { return i..<(i + p.count) }
            }
            return nil
        }
        if let d = dove(["dopo domani", "domani l altro"]) { t.replaceSubrange(d, with: ["dopodomani"]) }
        if let d = dove(["dopo cena"]) { t.replaceSubrange(d, with: ["stasera"]) }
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
            if a < t.count, ["a", "ad", "al", "alla", "con"].contains(t[a]), ora(t, da: a + 1) == nil { return t }
            t.replaceSubrange(c, with: ["chiamami"])
        }
        return t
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
    static func traQuanto(_ t: [String], da i: Int) -> Int? {
        var i = i
        if i < t.count, t[i] == "circa" { i += 1 }
        if i + 1 < t.count, t[i] == "una", t[i + 1].hasPrefix("mezz") { i += 1 }
        guard i < t.count else { return nil }
        let p = t[i], dopo = i + 1 < t.count ? t[i + 1] : "", terza = i + 3 < t.count ? t[i + 3] : ""
        if p == "mezzora" || p == "mezzoretta" || (p.hasPrefix("mezz") && (dopo == "ora" || dopo == "oretta")) { return 30 }
        if (p == "un" || p == "1") && dopo == "quarto" { return 15 }
        if (p == "tre" || p == "3") && dopo == "quarti" { return 45 }
        if let n = ["paio": 2, "decina": 10, "quindicina": 15, "ventina": 20, "trentina": 30, "quarantina": 40][dopo] {
            return terza.hasPrefix("minut") ? n : terza == "ore" ? n * 60 : nil
        }
        guard let n = numero(p), (1...100_000).contains(n), i + 1 < t.count else { return nil }      // 22 dic: un numero assurdo non fa traboccare il conto
        switch dopo {
        case "minuto", "minuti", "min", "minutino", "minutini": return n
        case "ora", "ore", "oretta":
            guard i + 3 < t.count, t[i + 2] == "e" else { return n * 60 }
            let quarta = i + 4 < t.count ? t[i + 4] : ""
            if terza == "mezza" || terza == "mezzo" { return n * 60 + 30 }
            if quarta == "quarto" { return n * 60 + 15 }
            if quarta == "quarti" { return n * 60 + 45 }
            return n * 60 + (numero(terza).flatMap { (1...59).contains($0) ? $0 : nil } ?? 0)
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
        return t[prima..<fine].allSatisfy { neutra($0) }
    }

    /// L'annullo, con l'ora detta dopo («annulla la chiamata delle 8») o prima («alle 8 non chiamarmi»). Senza l'ora solo la frase nuda
    /// («annulla la chiamata», «non chiamarmi più»): il resto va a JARVIS. La richiesta sta fra `da` e `a`; `tutta`: guarda anche nel resto
    /// della frase («non posso rispondere alle 8, annulla la chiamata»).
    static func annullo(_ t: [String], _ pezzo: [Int], da: Int, a: Int, tutta: Bool) -> Richiesta? {
        let quali: Set<String> = ["delle", "dell", "alle", "all", "le"]
        let ordine = inOrdine(t, pezzo, da: da, a: a)
        for x in ordine where eSua(t, pezzo, x, da: da, a: a) || (tutta && x.zona == 3) {
            let k = x.posto, mezz = ["a", "di"].contains(t[k]) && k + 1 < t.count && ["mezzogiorno", "mezzanotte"].contains(t[k + 1])
            guard mezz || quali.contains(t[k]), let o = oraDopo(t, k, quali) else { continue }
            return .annulla(ora: o.ora, minuti: o.minuti)
        }
        let nude: Set<String> = ["la", "le", "mia", "programmata", "programmate", "tutte", "per", "favore", "quella", "non", "mi", "piu", "pure", "allora",
                                 "devi", "voglio", "serve", "c", "e", "bisogno", "di", "che", "grazie", "jarvis", "giarvis", "senti", "scusa", "ma", "no", "ok"]
        // «non chiamarmi, sono in riunione»: conta il suo pezzo («non chiamarmi, Sir» è un'altra cosa)
        let altro = ordine.filter { $0.zona == 2 }.count
        let suo = (tutta ? 0..<t.count : da..<t.count).filter { k in altro < 3 || !ordine.contains(where: { $0.posto == k && $0.zona == 2 }) }
        guard suo.allSatisfy({ k in [nude, evita, nomi, toglie, verbi, verbiConMi].contains(where: { $0.contains(t[k]) }) }),
              !t[..<da].contains(where: { giorniDetti.contains($0) }) else { return nil }
        return t.contains("tutte") ? .annullaTutte : .annulla(ora: nil, minuti: nil)
    }

    /// Dove comincia il motivo: «per la riunione» (non «per favore», «per le 8», «per domani alle 8»).
    static func inizioMotivo(_ t: [String]) -> Int? {
        t.indices.first(where: { $0 + 1 < t.count && t[$0] == "per" && !cortesie.union(giorniDetti).union(["mezzogiorno", "mezzanotte"]).contains(t[$0 + 1])
            && !(["le", "l"].contains(t[$0 + 1]) && ora(t, da: $0 + 2) != nil) })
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
            } else if k > per, k < fine, giorniDetti.contains(p), ["di", "del", "della", "d"].contains(t[k - 1]),
                      giorni.contains(p) || fine == t.count || fine > k + (parte ? 2 : 1) {      // «per la riunione di domani alle 9» è domani alle 9
                m[k] = ["oggi", "stasera"].contains(p) ? "oggi" : ""
            } else { continue }
            if parte { m[k + 1] = "" }
        }
        return m
    }

    /// Il giorno detto alla parola `k`: fra quanti giorni, e di quanto si va avanti se quell'ora è già passata. `oggi`: 0 = domenica.
    static func giornoDetto(_ m: [String], _ k: Int, oggi: Int) -> (fra: Int, salto: Int)? {
        switch m[k] {
        case "oggi", "stasera", "stanotte", "stamattina": return (0, 1)
        case "domani", "domattina": return (1, 1)
        case "dopodomani": return (2, 1)
        case "tra", "fra":                                             // «tra due giorni alle 9»
            guard k + 2 < m.count, ["giorno", "giorni"].contains(m[k + 2]), let n = numero(m[k + 1]), (1...7).contains(n) else { return nil }
            return (n, 1)
        default: return giorni.firstIndex(of: m[k]).map { (($0 - oggi + 7) % 7, 7) }      // «venerdì alle 9»: il prossimo (oggi, se l'ora deve venire)
        }
    }

    /// La frase è una delle sue? Nil: va a JARVIS come sempre («chiamami quando arrivi», «scrivi a Matteo di chiamarmi alle 9»).
    static func capisci(_ frase: String, adesso: Date = Date(), fuso: TimeZone = .current) -> Richiesta? {
        let t = comeChiamami(parole(frase))
        guard !t.isEmpty else { return nil }
        // «a che ora mi chiami domani?»: il giorno non conta, le dice tutte
        if frasiElenco.contains(t.filter { !["sir", "jarvis", "grazie", "senti", "scusa", "ma", "e"].contains($0) && !giorniDetti.contains($0) && !parti.contains($0) }.joined(separator: " ")) { return .elenco }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = fuso
        // «annulla la chiamata delle 8», «cancella le chiamate». «Annulla la chiamata a Bea», «quella delle 14:30 con Simonetti»: a JARVIS
        let pezzo = pezzi(frase, t)
        if let i = t.firstIndex(where: { toglie.contains($0) }), let c = t.firstIndex(where: { nomi.contains($0) }) {
            let conChi: Set<String> = ["con", "a", "ad", "al", "alla", "allo", "di", "da", "dal", "dalla"]
            if t.indices.contains(where: { $0 > c && $0 + 1 < t.count && conChi.contains(t[$0]) && !diTempo(t[$0 + 1]) && !parolette.contains(t[$0 + 1]) }) { return nil }
            if c > 0, numero(t[c - 1]) != nil, t[c - 1] != "una" { return .annullaTutte }          // «annulla le due chiamate»
            return annullo(t, pezzo, da: min(i, c), a: c + 1, tutta: true)
        }
        // il verbo: «chiamami», «telefonami», «mi chiami…»
        guard let v = t.indices.first(where: { verbi.contains(t[$0]) || (t[$0] == "mi" && $0 + 1 < t.count && verbiConMi.contains(t[$0 + 1])) })
        else { return nil }
        let dopo = t[v] == "mi" ? v + 2 : v + 1
        if nonPerJarvis(t, verbo: v, pezzo: pezzo) { return nil }
        // «non chiamarmi alle 8», «per favore non chiamarmi più»
        if let n = negata(t, verbo: v, domanda: frase.contains("?")) { return annullo(t, pezzo, da: n, a: dopo, tutta: false) }
        // dopo il verbo l'ora, il giorno o il motivo: «chiamami un taxi alle 8», «chiamami Bea» non sono per lui
        let ammessi: Set<String> = ["tra", "fra", "alle", "all", "le", "a", "ad", "verso", "per", "domani", "dopodomani", "domattina", "stasera", "oggi",
                                    "stamattina", "stanotte", "pure", "piu", "jarvis", "giarvis", "jervis", "sir", "poi", "ancora", "esattamente",
                                    "circa", "intorno", "mezzogiorno", "mezzanotte", "questa", "questo", "nel", "di", "al", "solo", "gentilmente", "tu", "anche",
                                    "lunedi", "martedi", "mercoledi", "giovedi", "venerdi", "sabato", "domenica"]
        let staccata = dopo < t.count && (pezzo[dopo] != pezzo[v] || t[dopo] == "che")      // «alle 8 chiamami, ho il treno»: quello che segue è un'altra frase
        // «chiamami dopo cena», «un'ora prima della riunione», «entro le 9»: quanto prima o dopo lo decide lui, JARVIS chiede l'ora («dopo che hai finito» no)
        let relativa = t[dopo...].firstIndex(where: { ["prima", "dopo", "entro"].contains($0) }).map { k in
            t[dopo..<k].allSatisfy { neutra($0) } && !(k + 1 < t.count && ["che", "di"].contains(t[k + 1]) && t[k] == "dopo") } ?? false
        guard dopo >= t.count || staccata || relativa || ammessi.contains(t[dopo]), !t[dopo...].starts(with: ["per", "nome"]) else { return nil }
        let ordine = inOrdine(t, pezzo, da: v, a: dopo)
        let motivo = ComandoChiamata.motivo(frase)
        let oraAdesso = cal.component(.hour, from: adesso), oggi = cal.component(.weekday, from: adesso) - 1
        let m = senzaAltriGiorni(t, mattina: oraAdesso < 12)
        let quali: Set<String> = ["alle", "all", "le", "a", "ad", "verso"]
        func fraMinuti(_ k: Int) -> Int? { t[k] == "tra" || t[k] == "fra" ? traQuanto(t, da: k + 1).flatMap { $0 <= 7 * 24 * 60 ? $0 : nil } : nil }
        func alle(_ k: Int) -> (ora: Int, minuti: Int?, fine: Int, posto: Int)? {
            let mezz = k + 1 < t.count && ["mezzogiorno", "mezzanotte"].contains(t[k + 1])      // «a mezzogiorno», «per mezzogiorno»; «sono a 10 minuti» no
            return mezz || (quali.contains(t[k]) && (k > v || !["a", "ad"].contains(t[k]))) ? oraDopo(t, k, quali) : nil
        }
        let ore = ordine.filter { fraMinuti($0.posto) != nil || alle($0.posto) != nil }
        let quando = ore.first(where: { eSua(t, pezzo, $0, da: v, a: dopo) })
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
            let giornoSuo = ordine.first(where: { giornoDetto(m, $0.posto, oggi: oggi) != nil })
            let detto = giornoSuo.flatMap { giornoDetto(m, $0.posto, oggi: oggi) }
            var fra = detto?.fra ?? 0
            let salto = detto?.salto ?? 1
            // di notte «domani alle 10» è la mattina dopo aver dormito, come per il cervello (sarebbe arrivata un giorno dopo)
            if oraAdesso < 6, h >= 6, fra == 1, salto == 1 { fra = 0 }
            let giorno = cal.date(byAdding: .day, value: fra, to: cal.startOfDay(for: adesso)) ?? adesso
            // 22 dic (approvato dal signore): «chiamami alle 3» detto alle due del pomeriggio è alle 15:00, non alle 3 di notte. Solo dall'una
            // alle 6, senza «di notte», «mattina» o un altro giorno, e se le 3 di notte sono passate e le 15:00 devono ancora venire. 26 dic: con
            // «oggi» vale per tutta la mattina («chiamami oggi alle 8» detto alle 17)
            let diOggi = detto?.fra == 0 && salto == 1 && (giornoSuo?.zona != 3 || quando.zona == 3), detta = t[o.posto + 1]
            if parte == nil, detto == nil || diOggi, h < (diOggi ? 12 : 7), h > 0 || ["una", "1"].contains(detta), !detta.hasPrefix("0"),
               let diNotte = cal.date(bySettingHour: h, minute: o.minuti ?? 0, second: 0, of: giorno), diNotte <= adesso,
               let delPomeriggio = cal.date(bySettingHour: h + 12, minute: o.minuti ?? 0, second: 0, of: giorno), delPomeriggio > adesso { h += 12 }
            guard var q = cal.date(bySettingHour: h, minute: o.minuti ?? 0, second: 0, of: giorno) else { return nil }
            if q <= adesso { q = cal.date(byAdding: .day, value: salto, to: q) ?? q }      // passata oggi: domani (come il mockup)
            return .chiama(q, motivo: motivo, traMinuti: false)
        }
        // nessuna ora: se la frase dice solo quando (o il perché), manca l'ora; se no («chiamami quando arrivi») va a JARVIS
        let perche = inizioMotivo(t).map { max($0, dopo) } ?? t.count
        let fine = min(perche, (dopo..<t.count).first(where: { pezzo[$0] != pezzo[v] || ["che", "perche"].contains(t[$0]) }) ?? t.count)
        guard relativa || t[dopo..<fine].allSatisfy({ soloQuando.contains($0) || giorni.contains($0) || cortesie.contains($0) }) else { return nil }
        let dettoQuando = relativa || t[dopo..<fine].contains(where: { giorniDetti.contains($0) || ["dopo", "tardi", "tra", "fra"].contains($0) })
        let soloLui = t[..<v].allSatisfy { neutra($0) }
        let nudo = fine == t.count || fine == perche                      // dopo non c'è un'altra frase
        // 26 dic: «vado a dormire, chiamami domattina», «domani mi chiami?», «alle 9 ho la riunione, chiamami». «Mi chiami?» e «quando arrivi chiamami»
        // sono un discorso
        if soloLui, nudo, verbi.contains(t[v]) || dettoQuando || t[..<v].contains(where: { giorniDetti.contains($0) }) { return .mancaOra(frase) }
        let chiede = imperativi.contains(t[v]) || ordine.allSatisfy { $0.zona != 1 || neutra(t[$0.posto]) }
        return chiede && (dettoQuando || !ore.isEmpty) ? .mancaOra(frase) : nil
    }

    static let soloQuando: Set<String> = ["domani", "dopodomani", "domattina", "stasera", "oggi", "stamattina", "stanotte", "mattina", "sera", "pomeriggio",
                                          "nel", "di", "al", "questa", "questo", "pure", "piu", "tardi", "dopo", "poi", "ancora", "per", "jarvis", "giarvis",
                                          "grazie", "tra", "fra", "un", "poco", "po", "attimo", "tu", "anche"]

    /// La risposta a «A che ora, Sir?»: «alle 8», «otto e mezza», «tra un'ora», «alle 9 di sera». Nil: ha detto altro.
    static func completa(_ sospesa: String, con risposta: String, adesso: Date = Date(), fuso: TimeZone = .current) -> Richiesta? {
        // 22 dic: «facciamo alle 8», «va bene, alle 9»: conta quello che viene dopo
        let risposta = risposta.replacingOccurrences(of: #"^\s*(va bene|facciamo|diciamo|direi)[\s,]+"#, with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"^\s*l['’]una"#, with: "all'una", options: [.regularExpression, .caseInsensitive])
        let t = parole(risposta)
        guard let prima = t.first, t.count <= 10 else { return nil }
        let inizi: Set<String> = ["alle", "all", "le", "a", "ad", "tra", "fra", "verso", "per", "domani", "dopodomani", "domattina", "stasera", "stanotte", "stamattina", "oggi"]
        let minuti = traQuanto(t, da: 0) != nil                                  // 26 dic: «dieci minuti» (era alle 10), «mezz'ora»
        guard inizi.contains(prima) || giorni.contains(prima) || minuti || ora(t, da: 0) != nil else { return nil }
        let detta = minuti ? "tra " + risposta : ora(t, da: 0) != nil && prima != "a" ? "alle " + risposta : risposta
        guard case .chiama(let q, let motivo, let tra)? = capisci(sospesa.trimmingCharacters(in: CharacterSet(charactersIn: " .!?,")) + ", " + detta,
                                                                  adesso: adesso, fuso: fuso) else { return nil }
        return .chiama(q, motivo: motivo, traMinuti: tra)
    }

    /// «… per la riunione» → «la riunione» (con gli accenti com'erano). Non «per le 8», «per domani» né «per favore».
    static func motivo(_ frase: String) -> String {
        var da = frase.startIndex
        while let r = frase.range(of: #"(^|[\s,])per\s+"#, options: [.regularExpression, .caseInsensitive], range: da..<frase.endIndex) {
            da = r.upperBound                                          // 22 dic: com'era detta («per Bea», prima «per bea»)
            var resto = String(frase[da...])
            guard inizioMotivo(["per"] + parole(resto)) == 0 else { continue }
            for fine in [" alle ", " all'", " tra ", " fra ", " domani", " dopodomani", " stasera", " oggi", " verso ", " per le ", ",", " chiamami", " telefonami",
                         " richiamami", " mi chiami"] {
                if let x = resto.range(of: fine, options: .caseInsensitive) { resto = String(resto[..<x.lowerBound]) }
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

    /// «La chiamo alle 16:55, Sir.» (tra N minuti), «La chiamo domani alle 8:00, Sir.», «La chiamo lunedì alle 9:30, Sir.»
    static func frasePresa(_ q: Date, traMinuti: Bool, adesso: Date = Date(), fuso: TimeZone = .current) -> String {
        let ora = oraDetta(q, fuso: fuso)
        if traMinuti { return "La chiamo \(conPrep("alle", ora)), Sir." }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = fuso
        let giorni = cal.dateComponents([.day], from: cal.startOfDay(for: adesso), to: cal.startOfDay(for: q)).day ?? 0
        let nomi = ["domenica", "lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato"]
        let giorno = giorni == 0 ? "oggi" : giorni == 1 ? "domani" : nomi[(cal.component(.weekday, from: q) + 6) % 7]
        return "La chiamo \(giorno) \(conPrep("alle", ora)), Sir."
    }

    /// Le chiamate in programma: «La chiamo domani alle 8:00, Sir, per la riunione.», «Ne ho due in programma, Sir: oggi alle 16:55 e
    /// domani alle 8:00.»
    static func fraseElenco(_ c: [(quando: Date, motivo: String)], adesso: Date = Date(), fuso: TimeZone = .current) -> String {
        guard let prima = c.first else { return "Non ho chiamate in programma, Sir." }
        if c.count == 1 {
            let detta = frasePresa(prima.quando, traMinuti: false, adesso: adesso, fuso: fuso)
            return prima.motivo.isEmpty ? detta : detta.dropLast() + ", per \(prima.motivo)."
        }
        let quante = [2: "due", 3: "tre", 4: "quattro", 5: "cinque"][c.count] ?? String(c.count)
        let ore = c.map { x -> String in
            let f = frasePresa(x.quando, traMinuti: false, adesso: adesso, fuso: fuso)
            return String(f.dropFirst("La chiamo ".count).dropLast(", Sir.".count))
        }
        return "Ne ho \(quante) in programma, Sir: \(ore.dropLast().joined(separator: ", ")) e \(ore.last ?? "")."
    }

    /// Annullate (le ore), quelle che restano, cosa aveva chiesto.
    static func fraseAnnulla(ora: Int?, minuti: Int?, annullate: [Date], restano: [Date], fuso: TimeZone = .current) -> String {
        let ore = annullate.map { oraDetta($0, fuso: fuso) }
        if ore.count == 1 { return "Chiamata \(conPrep("delle", ore[0])) annullata, Sir." }
        let tutte = ore.map { conPrep("delle", $0) }
        if ore.count > 1 { return "Chiamate \(tutte.dropLast().joined(separator: ", ")) e \(tutte.last ?? "") annullate, Sir." }
        if let ora { return "Non ho una chiamata \(conPrep("alle", "\(ora)" + (minuti.map { ":" + String(format: "%02d", $0) } ?? ""))), Sir." }
        if restano.isEmpty { return "Non ho chiamate in programma, Sir." }
        let elenco = restano.map { conPrep("alle", oraDetta($0, fuso: fuso)) }
        let quante = [2: "due", 3: "tre", 4: "quattro", 5: "cinque"][restano.count] ?? String(restano.count)
        return "Ne ho \(quante) in programma, Sir: \(elenco.dropLast().joined(separator: ", ")) e \(elenco.last ?? ""). Mi dica l'ora di quella da annullare."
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
    /// La chiamata a cui manca l'ora, dopo «A che ora, Sir?» (vale un minuto).
    private static var sospesa: (frase: String, quando: Date)?

    /// La frase è una chiamata (o l'ora di quella rimasta in sospeso)? `consuma`: la si sta facendo adesso: quella in sospeso finisce qui,
    /// anche se ha detto altro. Senza `consuma` si guarda soltanto (mentre il signore sta ancora parlando).
    static func capisci(_ frase: String, consuma: Bool) -> ComandoChiamata.Richiesta? {
        if let s = sospesa {
            if consuma { sospesa = nil }
            if Date().timeIntervalSince(s.quando) < 60, let c = ComandoChiamata.completa(s.frase, con: frase) { return c }
        }
        return ComandoChiamata.capisci(frase)
    }

    static func esegui(_ r: ComandoChiamata.Richiesta, chiama: ([String: Any]) async -> [String: Any]?) async -> String {
        switch r {
        case .chiama(let quando, let motivo, let traMinuti):
            let iso = ISO8601DateFormatter().string(from: quando)
            guard let o = await chiama(["azione": "ch_programma", "quando": iso, "motivo": motivo]), o["chiamata"] is [String: Any] else {
                return ComandoChiamata.nonRiesco
            }
            return ComandoChiamata.frasePresa(quando, traMinuti: traMinuti)
        case .annulla(let ora, let minuti):
            var corpo: [String: Any] = ["azione": "ch_annulla"]
            if let ora { corpo["ora"] = ora }
            if let minuti { corpo["minuti"] = minuti }
            guard let o = await chiama(corpo), o["annullate"] != nil else { return ComandoChiamata.nonRiesco }
            let via = (o["annullate"] as? [[String: Any]] ?? []).compactMap { ComandoChiamata.data($0["quando"]) }
            let restano = (o["programmate"] as? [[String: Any]] ?? []).compactMap { ComandoChiamata.data($0["quando"]) }
            return ComandoChiamata.fraseAnnulla(ora: ora, minuti: minuti, annullate: via, restano: restano)
        case .annullaTutte:
            guard let o = await chiama(["azione": "ch_annulla", "tutte": true]), o["annullate"] != nil else { return ComandoChiamata.nonRiesco }
            let via = (o["annullate"] as? [[String: Any]] ?? []).compactMap { ComandoChiamata.data($0["quando"]) }
            return ComandoChiamata.fraseAnnulla(ora: nil, minuti: nil, annullate: via, restano: [])
        case .mancaOra(let frase):
            sospesa = (frase, Date())
            return "A che ora, Sir?"
        case .elenco:
            guard let o = await chiama(["azione": "ch_voci"]), let p = o["programmate"] as? [[String: Any]] else { return ComandoChiamata.nonRiesco }
            let tutte = p.compactMap { r -> (quando: Date, motivo: String)? in
                ComandoChiamata.data(r["quando"]).map { (quando: $0, motivo: r["motivo"] as? String ?? "") }
            }
            return ComandoChiamata.fraseElenco(tutte.sorted { $0.quando < $1.quando })
        }
    }
}
