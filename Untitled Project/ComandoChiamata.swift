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
    ]

    static let verbi: Set<String> = ["chiamami", "telefonami", "richiamami", "chiamarmi", "telefonarmi", "richiamarmi"]
    static let verbiConMi: Set<String> = ["chiami", "chiamerai", "telefoni", "telefonerai", "richiami"]
    static let toglie: Set<String> = ["annulla", "cancella", "elimina", "togli", "disdici", "annullami", "cancellami"]
    static let numeri: [String: Int] = [
        "un": 1, "uno": 1, "una": 1, "due": 2, "tre": 3, "quattro": 4, "cinque": 5, "sei": 6, "sette": 7, "otto": 8, "nove": 9,
        "dieci": 10, "undici": 11, "dodici": 12, "tredici": 13, "quattordici": 14, "quindici": 15, "sedici": 16, "diciassette": 17,
        "diciotto": 18, "diciannove": 19, "venti": 20, "ventuno": 21, "ventidue": 22, "ventitre": 23, "venticinque": 25,
        "trenta": 30, "trentacinque": 35, "quaranta": 40, "quarantacinque": 45, "cinquanta": 50, "cinquantacinque": 55,
    ]

    /// Le parole della frase: minuscole, senza accenti né punteggiatura (i due punti di «8:30» restano), senza «Jarvis» davanti.
    static func parole(_ frase: String) -> [String] {
        var t = frase.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased()
            .replacingOccurrences(of: "[^a-z0-9:]+", with: " ", options: .regularExpression)
            .split(separator: " ").map(String.init)
        while let p = t.first, ["ehi", "ok", "hey", "jarvis", "giarvis", "jervis"].contains(p) { t.removeFirst() }
        return t
    }

    /// 22 dic (debug): «mi puoi chiamare tra venti minuti», «fammi una chiamata alle 9», «svegliami con una chiamata alle 7» sono
    /// «chiamami…» (andavano al cervello, che non le sa programmare). «Fammi una chiamata a Bea» no: è per lei.
    static func comeChiamami(_ t: [String]) -> [String] {
        let modi: [[String]] = ["mi puoi chiamare", "mi puoi telefonare", "mi potresti chiamare", "mi potresti telefonare", "mi devi chiamare",
                                "fammi una chiamata", "fammi una telefonata", "puoi farmi una chiamata", "puoi farmi una telefonata", "fammi uno squillo",
                                "svegliami con una chiamata", "svegliami con una telefonata", "svegliami al telefono"].map { $0.split(separator: " ").map(String.init) }
        for m in modi where t.starts(with: m) {
            let resto = Array(t.dropFirst(m.count))
            if let p = resto.first, ["a", "ad", "al", "alla", "con"].contains(p), ora(resto, da: 1) == nil { return t }
            return ["chiamami"] + resto
        }
        return t
    }

    static func numero(_ p: String) -> Int? {
        if let n = Int(p) { return n }
        return numeri[p]
    }

    /// L'ora detta a partire da `i`: «8», «8:30», «otto», «20», «8 e mezza», «8 e un quarto», «8 meno un quarto», «8 e 30»,
    /// «mezzogiorno», «mezzanotte». `minuti` è nil se non li ha detti. `fine`: la parola dopo l'ora.
    static func ora(_ t: [String], da i: Int) -> (ora: Int, minuti: Int?, fine: Int)? {
        guard i < t.count else { return nil }
        let p = t[i]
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
            else if a == "e", b == "tre", c == "quarti" { m = 45; j += 3 }
            else if a == "e", let n = numero(b), b != "un", (0...59).contains(n) { m = n; j += 2 }
            else if a == "meno", b == "un" || b == "1", c == "quarto" { h = (h + 23) % 24; m = 45; j += 3 }
            else if a.count == 2, let n = Int(a), (0...59).contains(n) { m = n; j += 1 }      // «alle 8 30»
        }
        return (h, m, j)
    }

    /// «tra un minuto», «fra 10 minuti», «tra mezz'ora», «tra un quarto d'ora», «tra un'ora e mezza», «tra 2 ore»: i minuti.
    static func traQuanto(_ t: [String], da i: Int) -> Int? {
        guard i < t.count else { return nil }
        let p = t[i], dopo = i + 1 < t.count ? t[i + 1] : ""
        if p == "mezzora" || (p == "mezz" && dopo == "ora") || (p == "mezza" && dopo == "ora") { return 30 }
        if (p == "un" || p == "1") && dopo == "quarto" { return 15 }
        guard let n = numero(p), (1...100_000).contains(n), i + 1 < t.count else { return nil }      // 22 dic: un numero assurdo non fa traboccare il conto
        switch dopo {
        case "minuto", "minuti", "min": return n
        case "ora", "ore":
            let mezza = i + 3 < t.count && t[i + 2] == "e" && (t[i + 3] == "mezza" || t[i + 3] == "mezzo")
            return n * 60 + (mezza ? 30 : 0)
        default: return nil
        }
    }

    /// La frase è una delle sue? Nil: va a JARVIS come sempre (anche «chiamami» senza un'ora).
    static func capisci(_ frase: String, adesso: Date = Date(), fuso: TimeZone = .current) -> Richiesta? {
        let t = comeChiamami(parole(frase))
        guard !t.isEmpty else { return nil }
        if frasiElenco.contains(t.filter { !["sir", "jarvis", "grazie", "senti", "scusa", "ma", "e"].contains($0) }.joined(separator: " ")) { return .elenco }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = fuso
        // «annulla la chiamata delle 8», «cancella le chiamate», «non chiamarmi alle 8»
        // «non chiamarmi», «non mi chiamare» (lui): «non chiamare» da solo no (può essere la telefonata a qualcun altro)
        let suMe = t.contains(where: { verbi.contains($0) })
            || zip(t, t.dropFirst()).contains(where: { $0.0 == "mi" && (verbiConMi.contains($0.1) || $0.1 == "chiamare" || $0.1 == "telefonare") })
        let nega = t.first == "non" && suMe
        if nega || (t.contains(where: { toglie.contains($0) }) && t.contains(where: { $0 == "chiamata" || $0 == "chiamate" })) {
            for (k, p) in t.enumerated() where ["delle", "dell", "alle", "all", "le"].contains(p) {
                if let o = ora(t, da: k + 1) { return .annulla(ora: o.ora, minuti: o.minuti) }
            }
            // senza l'ora solo la frase nuda («annulla la chiamata», «non chiamarmi più»): «annulla la chiamata a Bea» va a JARVIS
            let nude: Set<String> = ["la", "le", "mia", "chiamata", "chiamate", "programmata", "programmate", "tutte", "per", "favore", "quella",
                                     "non", "mi", "piu", "chiamare", "telefonare", "pure", "allora"]
            guard t.allSatisfy({ nude.contains($0) || toglie.contains($0) || verbi.contains($0) || verbiConMi.contains($0) }) else { return nil }
            return t.contains("tutte") ? .annullaTutte : .annulla(ora: nil, minuti: nil)
        }
        // il verbo: «chiamami», «telefonami», «mi chiami…»
        guard let v = t.indices.first(where: { verbi.contains(t[$0]) || (t[$0] == "mi" && $0 + 1 < t.count && verbiConMi.contains(t[$0 + 1])) })
        else { return nil }
        // dopo il verbo l'ora, il giorno o il motivo: «chiamami un taxi alle 8», «chiamami Bea» non sono per lui
        let dopo = t[v] == "mi" ? v + 2 : v + 1
        let ammessi: Set<String> = ["tra", "fra", "alle", "all", "le", "a", "ad", "verso", "per", "domani", "dopodomani", "domattina", "stasera", "oggi",
                                    "stamattina", "stanotte", "pure", "piu", "jarvis", "giarvis", "jervis", "sir", "poi", "ancora", "esattamente",
                                    "circa", "intorno", "mezzogiorno", "mezzanotte", "questa", "questo", "nel", "di", "al", "solo", "gentilmente",
                                    "lunedi", "martedi", "mercoledi", "giovedi", "venerdi", "sabato", "domenica"]
        guard dopo >= t.count || ammessi.contains(t[dopo]) || Array(t[dopo...]) == ["dopo"] else { return nil }
        let motivo = ComandoChiamata.motivo(frase)
        for (k, p) in t.enumerated() where p == "tra" || p == "fra" {
            if let n = traQuanto(t, da: k + 1), n <= 7 * 24 * 60 {
                // al minuto pieno più vicino (la sveglia del server parte al minuto): «tra un minuto» squilla fra 30 e 90 secondi
                let q = adesso.timeIntervalSinceReferenceDate + Double(n) * 60 + 30
                return .chiama(Date(timeIntervalSinceReferenceDate: (q / 60).rounded(.down) * 60), motivo: motivo, traMinuti: true)
            }
        }
        for (k, p) in t.enumerated() where ["alle", "all", "le", "a", "ad", "verso"].contains(p) {
            guard let o = ora(t, da: k + 1) else { continue }
            var h = o.ora
            let sera = t.contains(where: { ["sera", "stasera", "pomeriggio"].contains($0) })
            if sera, h < 12, h != 0 { h += 12 }
            var giorno = cal.startOfDay(for: adesso)
            if t.contains("dopodomani") { giorno = cal.date(byAdding: .day, value: 2, to: giorno) ?? giorno }
            else if t.contains("domani") || t.contains("domattina") { giorno = cal.date(byAdding: .day, value: 1, to: giorno) ?? giorno }
            var salto = 1                                      // passata oggi: domani (come il mockup)
            if !t.contains("dopodomani"), !t.contains("domani"), !t.contains("domattina"), let g = giornoDetto(t) {
                let oggi = cal.component(.weekday, from: adesso) - 1       // «venerdì alle 9»: il prossimo venerdì (oggi, se l'ora deve venire)
                giorno = cal.date(byAdding: .day, value: (g - oggi + 7) % 7, to: giorno) ?? giorno
                salto = 7
            }
            // 22 dic (approvato dal signore): «chiamami alle 3» detto alle due del pomeriggio è alle 15:00, non alle 3 di notte. Solo dall'una
            // alle 6, senza «di notte», «mattina» o un altro giorno, e se le 3 di notte sono passate e le 15:00 devono ancora venire
            let altroMomento: Set<String> = ["notte", "stanotte", "mattina", "stamattina", "mattino", "domani", "dopodomani", "domattina"]
            if !sera, (1...6).contains(h), !t[k + 1].hasPrefix("0"), !t.contains(where: { altroMomento.contains($0) }), giornoDetto(t) == nil,
               let diNotte = cal.date(bySettingHour: h, minute: o.minuti ?? 0, second: 0, of: giorno), diNotte <= adesso,
               let delPomeriggio = cal.date(bySettingHour: h + 12, minute: o.minuti ?? 0, second: 0, of: giorno), delPomeriggio > adesso { h += 12 }
            guard var q = cal.date(bySettingHour: h, minute: o.minuti ?? 0, second: 0, of: giorno) else { return nil }
            if q <= adesso { q = cal.date(byAdding: .day, value: salto, to: q) ?? q }
            return .chiama(q, motivo: motivo, traMinuti: false)
        }
        // nessuna ora: se la frase dice solo quando (o il perché), manca l'ora; se no («chiamami quando arrivi») va a JARVIS
        let cortesie: Set<String> = ["favore", "piacere", "cortesia"]
        let perche = t.indices.first(where: { $0 >= dopo && t[$0] == "per" && !($0 + 1 < t.count && cortesie.contains(t[$0 + 1])) }) ?? t.count
        let davanti: Set<String> = ["puoi", "potresti", "devi", "mi", "allora", "senti", "ok", "poi", "e", "si", "giarvis", "jarvis"]
        guard verbi.contains(t[v]), t[..<v].allSatisfy({ davanti.contains($0) }),
              dopo > perche || t[dopo..<perche].allSatisfy({ soloQuando.contains($0) || giorni.contains($0) || cortesie.contains($0) }) else { return nil }
        return .mancaOra(frase)
    }

    static let soloQuando: Set<String> = ["domani", "dopodomani", "domattina", "stasera", "oggi", "stamattina", "stanotte", "mattina", "sera", "pomeriggio",
                                          "nel", "di", "al", "questa", "questo", "pure", "piu", "tardi", "dopo", "poi", "ancora", "per", "jarvis", "giarvis",
                                          "grazie"]

    /// La risposta a «A che ora, Sir?»: «alle 8», «otto e mezza», «tra un'ora», «alle 9 di sera». Nil: ha detto altro.
    static func completa(_ sospesa: String, con risposta: String, adesso: Date = Date(), fuso: TimeZone = .current) -> Richiesta? {
        // 22 dic: «facciamo alle 8», «va bene, alle 9»: conta quello che viene dopo
        let risposta = risposta.replacingOccurrences(of: #"^\s*(va bene|facciamo|diciamo|direi)[\s,]+"#, with: "", options: [.regularExpression, .caseInsensitive])
        let t = parole(risposta)
        guard let prima = t.first, t.count <= 10 else { return nil }
        let inizi: Set<String> = ["alle", "all", "a", "ad", "tra", "fra", "verso", "per", "domani", "dopodomani", "domattina", "stasera", "stanotte", "stamattina", "oggi"]
        guard inizi.contains(prima) || giorni.contains(prima) || ora(t, da: 0) != nil else { return nil }
        let detta = ora(t, da: 0) != nil && prima != "a" ? "alle " + risposta : risposta
        guard case .chiama(let q, let motivo, let tra)? = capisci(sospesa.trimmingCharacters(in: CharacterSet(charactersIn: " .!?,")) + " " + detta,
                                                                  adesso: adesso, fuso: fuso) else { return nil }
        return .chiama(q, motivo: motivo, traMinuti: tra)
    }

    static let giorni = ["domenica", "lunedi", "martedi", "mercoledi", "giovedi", "venerdi", "sabato"]

    /// Il giorno della settimana della chiamata (0 = domenica). Quello dentro il motivo non conta: «chiamami alle 8 per la riunione di
    /// lunedì» è domani alle 8; «chiamami per la riunione venerdì alle 9» è venerdì.
    static func giornoDetto(_ t: [String]) -> Int? {
        let per = t.indices.first(where: { t[$0] == "per" && !($0 + 1 < t.count && ["favore", "piacere", "cortesia"].contains(t[$0 + 1])) }) ?? t.count
        for (k, p) in t.enumerated() {
            guard let g = giorni.firstIndex(of: p) else { continue }
            if k < per { return g }
            var j = k + 1
            if j < t.count, ["mattina", "sera", "pomeriggio"].contains(t[j]) { j += 1 }
            if j < t.count, ["alle", "all", "a", "verso"].contains(t[j]), !["di", "del"].contains(t[k - 1]) { return g }
        }
        return nil
    }

    /// «… per la riunione» → «la riunione» (con gli accenti com'erano). Non «per le 8» né «per favore».
    static func motivo(_ frase: String) -> String {
        guard let r = frase.range(of: #"(^|[\s,])per\s+(?!le\s+\d)(?!l'una)"#, options: [.regularExpression, .caseInsensitive]) else { return "" }
        var resto = String(frase[r.upperBound...])                     // 22 dic: com'era detta («per Bea», prima «per bea»)
        for fine in [" alle ", " all'", " tra ", " fra ", " domani", " dopodomani", " stasera", " oggi", " verso ", " per le ", ","] {
            if let x = resto.range(of: fine, options: .caseInsensitive) { resto = String(resto[..<x.lowerBound]) }
        }
        resto = resto.trimmingCharacters(in: CharacterSet(charactersIn: " .!?;:«»\"")).replacingOccurrences(of: "  ", with: " ")
        // «per la riunione venerdì alle 9»: il venerdì è della chiamata; «la riunione di venerdì» resta intera
        resto = resto.replacingOccurrences(of: #"(?<! di)(?<! del) (lunedì|martedì|mercoledì|giovedì|venerdì|sabato|domenica)( mattina| sera| pomeriggio)?$"#,
                                           with: "", options: [.regularExpression, .caseInsensitive])
        if ["favore", "piacere", "cortesia"].contains(where: { resto.lowercased().hasPrefix($0) }) { return "" }
        return String(resto.prefix(80))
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
