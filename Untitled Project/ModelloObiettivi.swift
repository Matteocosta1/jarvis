import Foundation
import SwiftUI

// MARK: - OBIETTIVI · IL MODELLO CONDIVISO (15.0 (35), 21 dic 2026) — come la pagina e gli ologrammi del mockup MARK XV
// Il signore (20-21 dic): «mi piace come sezione, producila». Le ricerche che JARVIS porta avanti da solo nel tempo (una riga di
// jarvis_obiettivi, la funzione jarvis-app, azioni obi_*). Qui l'obiettivo, quello che ha trovato, i giri e le frasi di JARVIS:
// li usano la sezione dell'iPhone (SezioneObiettivi.swift), i tre ologrammi (OlogrammiObiettivi.swift) e il polso
// (ObiettiviOrologio.swift). Le frasi sono quelle del mockup (fraseObi, fraseTutti, regolaObi, perche…), riportate uguali.

/// Una cosa trovata da un giro: il nome, il numero (prezzo in euro o giorni), perché non va, le righe del riquadro, il link.
nonisolated struct VoceObiettivo: Identifiable, Equatable {
    var id: Int { indice }
    let indice: Int               // il posto nell'elenco del server (obi_voce lo usa così)
    var n: String
    var v: Double?
    var no: String?
    var r: [[String]]             // [["Offerta", "2.904 €"], ["Scade", "ven 26 dic"], ["Fonte", "…"]]
    var url: String
    var nuova: Bool
    var via: Bool                 // scartata da Lei
    var vista: Bool
    var quando: Date?

    init(_ d: [String: Any], indice: Int) {
        self.indice = indice
        n = d["n"] as? String ?? ""
        v = (d["v"] as? NSNumber)?.doubleValue
        let x = (d["no"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        no = x.isEmpty ? nil : x
        r = (d["r"] as? [[Any]] ?? []).compactMap { q in
            guard q.count >= 2 else { return nil }
            return ["\(q[0])", "\(q[1])"]
        }
        url = d["url"] as? String ?? ""
        nuova = d["nuova"] as? Bool ?? false
        via = d["via"] as? Bool ?? false
        vista = d["vista"] as? Bool ?? false
        quando = ProgettoApp.data(d["quando"] as? String)
    }

    /// La stessa voce anche quando un giro ne mette altre in cima e il posto cambia (22 dic, debug).
    var chiave: String { n + "|" + url }
    /// Nuova e non ancora vista (aperta la sua scheda, uscendo dalla pagina non lo è più: come `fuoriObi` del mockup).
    var nuovaDaVedere: Bool { nuova && !vista }
    /// Il valore di una riga («Scade», «Fonte»).
    func riga(_ k: String) -> String? { r.first { $0.first == k }.flatMap { $0.count > 1 ? $0[1] : nil } }
}

/// Un giro: quando, quante buone, quante trovate, quanto è costato.
nonisolated struct GiroObiettivo: Equatable {
    let q: Date?
    let b: Int
    let t: Int
    let c: Double

    init(_ d: [String: Any]) {
        q = ProgettoApp.data(d["q"] as? String)
        b = (d["b"] as? NSNumber)?.intValue ?? 0
        t = (d["t"] as? NSNumber)?.intValue ?? 0
        c = (d["c"] as? NSNumber)?.doubleValue ?? 0
    }
}

/// Un obiettivo (una riga di jarvis_obiettivi, come la manda `perIPhoneObi` di jarvis-app).
nonisolated struct Obiettivo: Identifiable, Equatable {
    let id: Int
    var nome: String
    var descrizione: String
    var cerca: String
    var soglia: Double?
    var meglio: String            // sotto, sopra
    var unita: String             // €, giorni, ""
    var regole: [String]
    var frase: String             // l'orario detto («ogni giorno alle 8:00»)
    var orario: String            // come si scrive nella riga («ogni giorno 8:00»)
    var ogni: String              // ora, giorno, settimana, mese
    var accesa: Bool
    var gira: Bool
    var prossima: Date?
    var ultima: Date?
    var giri: Int
    var costo: Double
    var voci: [VoceObiettivo]
    var log: [GiroObiettivo]
    var esito: String
    var prossimaDetta: String     // «oggi 9:00», «domani 8:00», «fra 23 min» (quando della funzione)
    var alMese: Double            // la stima al mese (mese della funzione)

    init(_ d: [String: Any]) {
        id = (d["id"] as? NSNumber)?.intValue ?? 0
        nome = d["nome"] as? String ?? ""
        descrizione = d["descrizione"] as? String ?? ""
        cerca = d["cerca"] as? String ?? ""
        soglia = (d["soglia"] as? NSNumber)?.doubleValue
        meglio = d["meglio"] as? String ?? "sotto"
        unita = d["unita"] as? String ?? ""
        regole = (d["regole"] as? [Any] ?? []).map { "\($0)" }
        frase = d["frase"] as? String ?? ""
        orario = d["orario"] as? String ?? ""
        ogni = (d["regola"] as? [String: Any])?["ogni"] as? String ?? "giorno"
        accesa = d["accesa"] as? Bool ?? false
        gira = d["gira"] as? Bool ?? false
        prossima = ProgettoApp.data(d["prossima"] as? String)
        ultima = ProgettoApp.data(d["ultima"] as? String)
        giri = (d["giri"] as? NSNumber)?.intValue ?? 0
        costo = (d["costo"] as? NSNumber)?.doubleValue ?? 0
        voci = (d["voci"] as? [[String: Any]] ?? []).enumerated().map { VoceObiettivo($0.element, indice: $0.offset) }
        log = (d["log"] as? [[String: Any]] ?? []).map { GiroObiettivo($0) }
        esito = d["esito"] as? String ?? ""
        prossimaDetta = d["quando"] as? String ?? ""
        alMese = (d["mese"] as? NSNumber)?.doubleValue ?? 0
    }

    // MARK: la regola (dentroSoglia, buona, regolaObi, perche del mockup)

    var lotti: Bool { cerca.lowercased().contains("lott") }

    func dentroSoglia(_ v: VoceObiettivo) -> Bool {
        guard let s = soglia, let x = v.v else { return true }
        return meglio == "sopra" ? x >= s : x <= s
    }
    func buona(_ v: VoceObiettivo) -> Bool { v.no == nil && !v.via && dentroSoglia(v) }

    var buone: [VoceObiettivo] { voci.filter { buona($0) } }
    var scartate: [VoceObiettivo] { voci.filter { !buona($0) } }
    /// Le buone nuove (nuove e non ancora viste).
    var nuoveBuone: [VoceObiettivo] { voci.filter { $0.nuovaDaVedere && buona($0) } }

    /// «2.904 €», «12 giorni», «1 giorno» (vuoto senza unità), come `numObi`.
    func num(_ v: Double) -> String {
        if unita == "€" { return TestiObiettivi.euro(v) }
        if unita.isEmpty { return "" }
        let n = Int(v.rounded())
        return "\(n) \(n == 1 ? "giorno" : "giorni")"
    }

    /// La regola nella riga REGOLA: «sotto 300 € l'uno», «almeno 10 giorni» (vuota senza numero).
    var regolaBreve: String {
        guard let s = soglia else { return "" }
        if unita == "€" { return "\(meglio == "sopra" ? "sopra" : "sotto") \(TestiObiettivi.euro(s))\(lotti ? " l'uno" : "")" }
        return unita.isEmpty ? "" : "almeno \(num(s))"
    }

    /// Perché una voce non va: «scartata da Lei», «Intel, non chip M», «sopra 300 €», «mancano 4 giorni».
    func perche(_ v: VoceObiettivo) -> String {
        if v.via { return "scartata da Lei" }
        if let no = v.no { return no }
        guard let s = soglia else { return "fuori regola" }
        if unita == "€" { return "\(meglio == "sopra" ? "sotto" : "sopra") \(TestiObiettivi.euro(s))" }
        return v.v.map { "mancano \(num($0))" } ?? "fuori regola"
    }

    /// Per gli ologrammi: «SOTTO 300 € · DA 5 PEZZI».
    var regolaCorta: String {
        var p: [String] = []
        if let s = soglia, !unita.isEmpty {
            p.append("\(meglio == "sopra" ? (unita == "giorni" ? "ALMENO" : "SOPRA") : "SOTTO") \(num(s).uppercased())")
        }
        p += regole.map { $0.uppercased() }
        return p.joined(separator: " · ")
    }

    /// Per gli ologrammi: perché una voce resta sopra il setaccio.
    func percheNo(_ v: VoceObiettivo) -> String {
        if let no = v.no { return no.uppercased() }
        guard let s = soglia, !unita.isEmpty else { return "FUORI REGOLA" }
        return "\(meglio == "sopra" ? "SOTTO" : "SOPRA") \(num(s).uppercased())"
    }

    /// Il numero di una voce col suo «l'uno» (i lotti), come nelle frasi del mockup.
    func valore(_ v: VoceObiettivo) -> String? {
        guard let x = v.v, soglia != nil, !unita.isEmpty else { return nil }
        return num(x) + (unita == "€" && lotti ? " l'uno" : "")
    }

    // MARK: le frasi di JARVIS

    /// Com'è andata (fraseObi del mockup).
    var fraseJarvis: String {
        if gira { return "Ci lavoro, Sir." }
        let b = buone, n = nuoveBuone
        if !n.isEmpty {
            let elenco = n.map { v in v.n + (valore(v).map { ", \($0)" } ?? "") }.joined(separator: "; ")
            return "\(n.count == 1 ? "Una buona" : "\(n.count) buone"), Sir: \(elenco)."
        }
        if giri == 0 { return accesa ? "Parto \(prossimaDetta), Sir." : "È spento, Sir: non cerco niente." }
        // 25 dic (debug): messo in PAUSA diceva «continuo a cercare»
        guard !b.isEmpty else { return accesa ? "Niente di buono finora, Sir: continuo a cercare." : "Niente di buono finora, Sir. È spento: non cerco." }
        return "Niente di nuovo, Sir. \(b.count == 1 ? "Resta buona" : "Restano buone") \(TestiObiettivi.elenco(b.map { "«\($0.n)»" }))."
    }

    /// Il giro in corso: CERCO, LEGGO, CONFRONTO, SCELGO (1…4). La funzione non manda i passi: si contano dal tempo del giro
    /// (circa un minuto: le ricerche, la lettura, il confronto coi giri prima, la regola).
    func passo(_ ora: Date) -> Int {
        guard gira else { return 0 }
        let s = ora.timeIntervalSince(ultima ?? ora)
        return s < 15 ? 1 : s < 32 ? 2 : s < 45 ? 3 : 4
    }

    /// I giri dal più recente («oggi 8:00», buone), al massimo sei.
    func giriDetti(_ ora: Date = Date()) -> [(q: String, b: Int)] {
        log.prefix(6).map { g in (g.q.map { TestiObiettivi.quando($0, ora) } ?? "—", g.b) }
    }
}

/// Le scritte comuni (iPhone e polso).
nonisolated enum TestiObiettivi {
    static let passi = ["CERCO", "LEGGO", "CONFRONTO", "SCELGO"]
    static let giro = 0.05                       // un giro: 4 ricerche e il modello veloce (GIRO_OBI di jarvis-app)

    /// Gli euro all'italiana: «2.904 €», «287,5 €». 16.0 (35) (debug, fluidità): il formato creato una volta sola (gli ologrammi
    /// FILTRO e RADAR scrivono la regola a ogni fotogramma), come `dollariApp`.
    static func euro(_ v: Double) -> String {
        (formatoEuro.string(from: NSNumber(value: v)) ?? String(format: "%.0f", v)) + " €"
    }
    private static let formatoEuro: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 2
        return f
    }()
    /// Il calendario di Roma (una volta sola: GIRI lo usa a ogni fotogramma per ogni giro).
    private static let calendarioRoma: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Rome") ?? .current
        return cal
    }()

    /// «a», «a e b», «a, b e c».
    static func elenco(_ v: [String]) -> String {
        guard v.count > 1 else { return v.first ?? "" }
        return v.dropLast().joined(separator: ", ") + " e " + (v.last ?? "")
    }

    /// «oggi 9:00», «ieri 9:00», «domani 9:00», «lun 14 dic 9:00» (l'ora di Roma), come giornoDi + oraDi del mockup.
    static func quando(_ d: Date, _ ora: Date = Date()) -> String {
        let cal = calendarioRoma
        let c = cal.dateComponents([.day, .month, .weekday, .hour, .minute], from: d)
        let orario = "\(c.hour ?? 0):" + String(format: "%02d", c.minute ?? 0)
        if cal.isDate(d, inSameDayAs: ora) { return "oggi \(orario)" }
        if let dom = cal.date(byAdding: .day, value: 1, to: ora), cal.isDate(d, inSameDayAs: dom) { return "domani \(orario)" }
        if let ieri = cal.date(byAdding: .day, value: -1, to: ora), cal.isDate(d, inSameDayAs: ieri) { return "ieri \(orario)" }
        let giorni = ["dom", "lun", "mar", "mer", "gio", "ven", "sab"], mesi = ["gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic"]
        return "\(giorni[max(0, min(6, (c.weekday ?? 1) - 1))]) \(c.day ?? 1) \(mesi[max(0, min(11, (c.month ?? 1) - 1))]) \(orario)"
    }

    /// Tutte le buone nuove (fraseTutti del mockup).
    static func fraseTutti(_ lista: [Obiettivo]) -> String {
        let N = lista.flatMap { o in o.nuoveBuone.map { (o, $0) } }
        if !N.isEmpty {
            let e = N.map { o, v in "\(o.nome), \(v.n)" + (o.valore(v).map { " a \($0)" } ?? "") }.joined(separator: "; ")
            return "\(N.count == 1 ? "Una buona nuova" : "\(N.count) buone nuove"), Sir: \(e)."
        }
        return lista.contains { $0.accesa } ? "Niente di nuovo, Sir: continuo a cercare." : "Nessun obiettivo acceso, Sir."
    }

    /// «2 attivi · 1 nuova», «1 attivo · 0 nuove» (16.0 (35), debug: con un obiettivo solo diceva «1 attivi»).
    static func sotto(_ lista: [Obiettivo]) -> String {
        let n = lista.reduce(0) { $0 + $1.nuoveBuone.count }
        let a = lista.filter { $0.accesa }.count
        return "\(a) \(a == 1 ? "attivo" : "attivi") · \(n) \(n == 1 ? "nuova" : "nuove")"
    }
}

/// Obiettivi a voce, solo testo (si prova a ogni controllo di compilazione: .github/prove/ProvaVoce.swift): l'obiettivo detto per
/// nome e, nella pagina, se la frase di VOCE cambia l'obiettivo (MODIFICA, il modello veloce: circa 0,001 $) o è una domanda (la
/// risposta dall'elenco, gratis), come i due esempi del mockup («c'è qualcosa di buono?» · «alza a 350 euro»).
nonisolated enum VoceObiettivi {
    /// L'obiettivo detto: il nome intero o le sue parole («lotti mac», «i lotti», «il lotto»). Nessuno o più di uno: nil.
    static func detto(_ frase: String, fra lista: [Obiettivo]) -> Obiettivo? {
        let via: Set<String> = ["il", "lo", "la", "i", "gli", "le", "l", "obiettivo", "di", "del", "dei", "delle", "su", "sul", "sullo",
                                "sull", "sui", "sugli", "sulle", "per", "nel", "nei", "negli", "nelle"]
        let p = FineFrase.paroleNude(frase).filter { !via.contains($0) }
        guard !p.isEmpty else { return nil }
        if let esatto = lista.first(where: { FineFrase.paroleNude($0.nome).joined() == p.joined() }) { return esatto }
        let trovati = lista.filter { o in
            let nome = FineFrase.paroleNude(o.nome)
            return p.allSatisfy { d in nome.contains { $0.hasPrefix(String(d.prefix(max(3, d.count - 1)))) } }
        }
        return trovati.count == 1 ? trovati.first : nil
    }

    /// VOCE nella pagina: la frase cambia l'obiettivo («alza a 350 euro», «bastano 5 giorni», «ogni lunedì alle 9»)? Una domanda
    /// («c'è qualcosa di buono?», «quanto costa il primo?», «sono tutte buone?») no: la risposta è dall'elenco, gratis.
    static func cambia(_ frase: String) -> Bool {
        let p = FineFrase.paroleNude(frase)
        guard let prima = p.first else { return false }
        let domande: Set<String> = ["c", "ce", "cosa", "che", "quale", "quali", "qual", "quanto", "quanta", "quanti", "quante", "quando",
                                    "come", "dove", "perche", "chi", "sono", "e", "hai", "ci", "novita", "dimmi", "leggimi"]
        if domande.contains(prima) || frase.contains("?") { return false }
        let verbi: Set<String> = ["alza", "alzala", "alzalo", "abbassa", "abbassala", "abbassalo", "porta", "portala", "portalo", "metti",
                                  "mettila", "mettilo", "cambia", "cambiala", "cambialo", "togli", "aggiungi", "bastano", "cerca", "cercami",
                                  "sotto", "sopra", "almeno", "massimo", "minimo", "ogni", "tutti", "tutte"]
        return p.contains { verbi.contains($0) } || p.contains { $0.contains(where: \.isNumber) }
    }
}

/// L'icona di Obiettivi (SVG 24×24 del mockup, tratto 1,6, punte tonde): il mirino, due cerchi e le quattro tacche. Stesso tratto
/// delle altre icone in alto; la usano testata, avvio, anello delle sezioni, pila, tab e orologio.
struct IconaObiettivi: View {
    var body: some View {
        Canvas { gc, size in
            let k = min(size.width, size.height) / 24
            let dx = (size.width - 24 * k) / 2, dy = (size.height - 24 * k) / 2
            gc.stroke(IconaObiettivi.percorso(k: k, dx: dx, dy: dy), with: .foreground,
                      style: StrokeStyle(lineWidth: 1.6 * k, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }

    nonisolated static func percorso(k: CGFloat, dx: CGFloat = 0, dy: CGFloat = 0) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: dx + x * k, y: dy + y * k) }
        var d = Path()
        d.addEllipse(in: CGRect(x: dx + 4.5 * k, y: dy + 4.5 * k, width: 15 * k, height: 15 * k))
        d.addEllipse(in: CGRect(x: dx + 8.8 * k, y: dy + 8.8 * k, width: 6.4 * k, height: 6.4 * k))
        d.move(to: p(12, 2.2)); d.addLine(to: p(12, 5.8))
        d.move(to: p(12, 18.2)); d.addLine(to: p(12, 21.8))
        d.move(to: p(2.2, 12)); d.addLine(to: p(5.8, 12))
        d.move(to: p(18.2, 12)); d.addLine(to: p(21.8, 12))
        return d
    }
}
