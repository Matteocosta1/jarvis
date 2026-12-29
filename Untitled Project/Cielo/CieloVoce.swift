import Foundation

// MARK: - CIELO · i comandi a voce (29 dic 2026)
// La frase → il comando. Come gli altri comandi di JARVIS: una domanda o un ordine corto, non un racconto. A cielo spento valgono solo le frasi che
// parlano chiaramente del cielo; a cielo acceso anche quelle corte («quanto è lontana?», «raccontami il mito», «un'altra»). Attorno al comando
// possono starci solo parole di contorno: «che senso ha?» sì, «che senso ha la vita» no; «raccontami il mito» sì, «raccontami la storia di Roma» no.
// «Com'è il cielo?» resta del Meteo, «scansiona il cielo» di AEREO, «mostrami il satellite» di SATELLITE. Le prove: .github/prove/ProvaVoce.swift.

nonisolated enum ComandoCielo: Equatable, Sendable {
    case apri, stella, pianeta, satellite, costellazione
    case elenco(ElencoCielo)
    case stanotte, eventi
    case passa(cinese: Bool)
    /// «Dov'è Giove?»: il nome detto.
    case dove(String)
    /// Quello agganciato, o quello nominato («quanto è lontana Vega?»).
    case posizione(String?), quanto(String?), mito(String?), senso(String?)
    case altra, segui, allinea, chiudi, spegni

    /// Il cielo è acceso negli Occhi: lo tengono aggiornato loro.
    nonisolated(unsafe) static var acceso = false

    /// La risposta quando gli Occhi si stanno ancora aprendo.
    var annuncio: String? {
        switch self {
        case .spegni, .chiudi, .segui: return nil
        default: return "Guardo il cielo, Sir."
        }
    }

    // nomi che dicono solo il cielo
    private static let propri = ["stazione spaziale cinese", "stazione cinese", "stazione spaziale", "iss", "tiangong", "stella polare", "polare", "pleiadi", "grande carro", "piccolo carro",
                                 "orsa maggiore", "orsa minore", "cane maggiore", "cane minore", "orione", "cassiopea", "cefeo", "ofiuco", "auriga", "boote", "eridano", "sirio", "betelgeuse",
                                 "aldebaran", "altair", "antares", "arturo", "rigel", "procione", "polluce", "regolo", "deneb", "fomalhaut", "algol", "mizar", "alcor", "bellatrix", "alnilam",
                                 "alnitak", "mintaka", "dubhe", "merak", "alcione", "albireo", "vega", "capella", "castore", "spica", "saturno", "giove", "marte", "venere", "mercurio", "urano",
                                 "nettuno", "luna", "sole"]
    // nomi che dicono anche altro: a cielo spento ci vuole una parola del cielo accanto
    private static let comuni = ["cigno", "lira", "aquila", "leone", "toro", "gemelli", "vergine", "scorpione", "sagittario", "bilancia", "cancro", "ariete", "capricorno", "acquario", "pesci",
                                 "pegaso", "andromeda", "perseo", "ercole", "dragone", "balena", "idra", "corvo", "lepre", "delfino", "unicorno", "triangolo"]
    private static let nomi = (propri + comuni).sorted { $0.count > $1.count }
    /// Persone, cani e negozi che si chiamano come le stelle: queste parole dicono che si parla d'altro.
    private static let altro: Set<String> = ["foto", "fotografia", "immagine", "immagini", "video", "film", "serie", "google", "youtube", "spotify", "netflix", "wikipedia", "instagram", "internet",
                                             "web", "browser", "canzone", "canzoni", "musica", "disco", "dischi", "album", "volo", "ristorante", "hotel", "negozio", "bar", "via", "viale", "piazza",
                                             "strada", "mail", "messaggio", "messaggi", "numero", "telefono", "chiamata", "appuntamento", "impegno", "nota", "documento", "file", "prezzo", "comprare"]
    private static let contorno: Set<String> = ["la", "il", "lo", "l", "i", "gli", "le", "un", "una", "di", "del", "dello", "della", "dell", "dei", "delle", "a", "ad", "al", "alla", "da", "in", "nel", "con",
                                                "e", "ma", "ora", "adesso", "qui", "li", "la", "su", "lassu", "questa", "questo", "quella", "quello", "quel", "quelle", "quelli", "queste", "questi", "sua", "suo", "mi", "me", "per", "favore", "sir",
                                                "stella", "stelle", "costellazione", "pianeta", "satellite", "cielo", "dimmi", "raccontami", "racconta", "leggimi", "parlami", "sai", "puoi", "vorrei", "sapere",
                                                "stanotte", "stasera", "allora", "invece", "poi", "ok", "bene", "grazie", "noi", "terra", "dalla", "qual", "quale", "che", "esattamente"]

    static func riconosci(_ frase: String, acceso on: Bool) -> ComandoCielo? {
        var w = ParoleCielo.piega(frase).split(separator: " ").map(String.init)
        while let p = w.first, ["ehi", "ok", "hey", "jarvis", "giarvis", "jervis"].contains(p) { w.removeFirst() }
        guard !w.isEmpty, w.count <= 11 else { return nil }
        let nudo = w.joined(separator: " "), t = " \(nudo) "
        func ha(_ v: String...) -> Bool { v.contains { t.contains(" \($0) ") } }
        /// La frase è tutta qui: il nucleo e solo parole di contorno (o il nome di un astro).
        func tutta(_ nuclei: [String]) -> Bool {
            for n in nuclei {
                guard let r = t.range(of: " \(n) ") else { continue }
                var resto = t.replacingCharacters(in: r, with: " ")
                if let a = astro(resto) { resto = resto.replacingOccurrences(of: " \(a) ", with: " ") }
                if resto.split(separator: " ").allSatisfy({ contorno.contains(String($0)) }) { return true }
            }
            return false
        }
        let nome = astro(t), chiaro = ha("cielo", "costellazione", "costellazioni", "stella", "stelle", "pianeta", "pianeti", "astro", "stanotte", "stasera")
        let daAltro = w.contains { altro.contains($0) }

        // spegnere, allineare, seguire
        if ["spegni il cielo", "chiudi il cielo", "togli il cielo", "basta cielo", "basta col cielo", "basta con il cielo", "spegni cielo", "chiudi cielo", "spegni le stelle", "chiudi le stelle", "togli le stelle",
            "basta stelle", "basta con le stelle", "spegni le costellazioni", "togli le costellazioni", "chiudi le costellazioni", "esci dal cielo"].contains(nudo) { return .spegni }
        if ["allinea il cielo", "allinea cielo", "calibra il cielo", "raddrizza il cielo", "allinea le stelle", "calibra la bussola"].contains(nudo) || (on && ["allinea", "allineati", "allineali", "calibra"].contains(nudo)) { return .allinea }
        if on, ["segui il telefono", "segui", "torna al telefono", "segui la bussola", "seguimi", "torna a seguire il telefono"].contains(nudo) { return .segui }
        if on, ["chiudi l elenco", "chiudi la lista", "chiudi i tasti", "chiudi la scheda", "chiudi la posizione", "chiudi il mito", "chiudi gli eventi", "chiudi il pannello"].contains(nudo) { return .chiudi }
        if daAltro { return nil }

        // quando passa la Stazione
        if ha("passa la stazione", "passa la iss", "passa iss", "passa l iss", "passa tiangong", "passa la tiangong", "passa la stazione spaziale"), ha("quando", "a che ora", "ora", "stasera", "stanotte", "dimmi quando") {
            if ha("treno", "autobus", "metro", "bus") { return nil }
            return .passa(cinese: ha("cinese", "tiangong"))
        }
        // gli eventi
        if ha("eventi in cielo", "eventi nel cielo", "eventi del cielo", "eventi ci sono in cielo", "eventi ci sono nel cielo", "eventi celesti", "eventi astronomici", "prossima eclissi", "prossime eclissi",
              "prossime stelle cadenti", "prossima pioggia di stelle") { return .eventi }
        if on, ["eventi", "prossimi eventi", "i prossimi eventi", "che eventi ci sono", "quali eventi ci sono", "mostrami gli eventi", "apri gli eventi", "cosa succede nei prossimi giorni"].contains(nudo) { return .eventi }
        // gli elenchi: come i quattro tasti
        if let e = ElencoCielo.allCases.first(where: { ha($0.rawValue) }) {
            let q: String = e.rawValue, coi: [String] = ["le \(q)", "i \(q)"]             // «le stelle», «i pianeti»
            var domanda = false, ordine = false, corta = false
            for d: String in ["che", "quali", "quante", "quanti"] {
                for v: String in ["ci sono", "si vedono", "vedo", "passano", "sono visibili", "posso vedere", "c e", "si vede"] where t.contains(" \(d) \(q) \(v) ") { domanda = true }
            }
            for m: String in ["mostrami", "fammi vedere", "elencami", "dimmi"] {
                for x in coi { for fine: String in ["", " in cielo", " di stanotte"] where nudo == "\(m) \(x)\(fine)" { ordine = true } }
            }
            if on { for x: String in [q] + coi where nudo == x || nudo == "apri \(x)" { corta = true } }
            let luminose = q == "stelle" && ha("stelle piu luminose", "stelle piu brillanti")
            // «mostrami le stelle» a cielo spento è aprire il cielo; «mostrami i satelliti» senza cielo potrebbe essere la sezione SATELLITE
            let certo = on || e == .pianeti || e == .costellazioni || ha("in cielo", "di stanotte")
            if luminose || corta || domanda || (ordine && certo) { return .elenco(e) }
        }
        // stanotte
        if ha("in cielo", "nel cielo") || on, ha("stanotte", "stasera", "questa notte") || ha("si vede in cielo", "c e in cielo", "vedo in cielo", "succede in cielo") {
            if ha("cosa", "che", "dimmi", "mostrami"), !ha("tempo", "piove", "nuvole", "meteo", "pioggia", "faccio", "facciamo", "fai", "fate", "mangio", "mangiamo", "cucino", "devo", "ho", "guardo in televisione", "televisione", "tv", "cena") { return .stanotte }
        }
        if ["cosa si vede stanotte", "cosa si vede stasera", "cosa si vede questa notte", "cosa vedo stanotte", "che si vede stanotte", "cosa c e da vedere stanotte"].contains(nudo) { return .stanotte }
        if on, ["stanotte", "cosa c e stanotte", "cosa succede stanotte", "e stanotte", "stasera", "cosa c e stasera"].contains(nudo) { return .stanotte }
        // che cos'è quella?
        if tutta(["che stella e", "quale stella e", "che stelle sono", "quali stelle sono", "come si chiama quella stella", "come si chiama questa stella", "che stella sto guardando",
                  "quale stella sto guardando", "che stelle sto guardando"]) { return .stella }
        if tutta(["che pianeta e", "quale pianeta e", "come si chiama quel pianeta", "che pianeta sto guardando", "quale pianeta sto guardando"]) { return .pianeta }
        if tutta(["che satellite e", "quale satellite e", "che satellite sto guardando", "quale satellite sto guardando"]) { return .satellite }
        if tutta(["che costellazione e", "quale costellazione e", "che costellazione sto guardando", "che costellazioni sono", "che costellazione vedo", "come si chiama quella costellazione",
                  "quale costellazione sto guardando", "quale costellazione vedo", "quali costellazioni sono", "che costellazioni sto guardando"]) { return .costellazione }
        if on, ["cos e", "cos e quella", "cos e quello", "cos e questa", "cos e questo", "che cos e", "che cos e quella", "che cos e quello", "che cos e questa", "che cos e questo", "cosa sto guardando", "cosa vedi",
                "cosa e quella", "cosa e quello", "dimmi cos e", "chi e quella", "e quella", "e quello"].contains(nudo) { return .stella }
        // quello agganciato, o quello nominato
        if on {
            if tutta(["quanto e lontana", "quanto e lontano", "quanto lontana e", "quant e lontana", "quant e lontano", "quanto dista", "a che distanza e", "a che distanza si trova", "distanza"]) { return .quanto(nome) }
            if tutta(["mito", "leggenda", "storia", "mitologia"]) { return .mito(nome) }
            if tutta(["senso ha", "senso", "cosa significa", "cosa vuol dire", "significato", "astrosofia", "che significa"]) { return .senso(nome) }
            if tutta(["quando sorge", "quando tramonta", "a che ora sorge", "a che ora tramonta", "posizione", "quanto e alta", "quanto e alto", "fino a quando si vede", "quando si vede"]) { return .posizione(nome) }
            if nome == nil, tutta(["dov e", "dove sta", "dove si trova"]) { return .posizione(nil) }
            if tutta(["un altra", "un altro", "la prossima", "quella accanto", "quello accanto", "aggancia un altra", "aggancia un altro", "mostrami un altra", "prendi un altra"]) { return .altra }
        }
        // dov'è Giove?
        if let nome {
            let cerca = ha("dov e", "dove sta", "dove si trova", "dove vedo", "dove posso vedere", "trovami", "trova", "indicami", "mostrami", "fammi vedere", "portami su", "vai su", "punta", "inquadra")
            let certo = propri.contains(nome) || chiaro || on
            var resto = t.replacingOccurrences(of: " \(nome) ", with: " ")
            for x in ["dov e", "dove sta", "dove si trova", "dove vedo", "dove posso vedere", "trovami", "trova", "indicami", "mostrami", "fammi vedere", "portami su", "vai su", "punta", "inquadra", "cerca", "cercami"] {
                resto = resto.replacingOccurrences(of: " \(x) ", with: " ")
            }
            let sola = resto.split(separator: " ").allSatisfy { contorno.contains(String($0)) }
            if sola, certo, cerca || (ha("cerca", "cercami") && (on || chiaro)) || (on && w.count <= 4) { return .dove(nome) }
        }
        // aprire il cielo
        for v in ["guarda", "guardiamo", "leggi", "osserva", "osserviamo", "mostrami", "fammi vedere", "apri", "riconosci", "accendi", "attiva"] {
            for q in ["il cielo", "cielo", "le stelle", "le costellazioni", "il cielo stellato", "il cielo notturno", "il cielo di stanotte", "la volta celeste"] where nudo == "\(v) \(q)" { return .apri }
        }
        if ["modalita cielo", "occhi cielo", "occhi al cielo", "guarda le stelle con me", "leggi le stelle", "che cielo c e stanotte"].contains(nudo) { return .apri }
        return nil
    }

    /// Il nome di un astro nella frase (il più lungo).
    private static func astro(_ t: String) -> String? { nomi.first { t.contains(" \($0) ") } }
}
