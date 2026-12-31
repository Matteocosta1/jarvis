import Foundation
import SwiftUI
import Combine
import UIKit

// MARK: - APP (15.0 (10), 12 dic 2026, pezzo 2) — la sezione App, identica al mockup MARK XV («JARVIS App», modello2.html)
// Il signore (11-12 dic): «siti web… e-commerce, mini siti, portfoli, siti personali… mini app, dove gli descrivi l'app e lui te la
// crea». La prima icona in alto (la bacchetta). Come tutte le sezioni: anello, «Chiudi», i 3 ologrammi ORBITA · FUCINA · ESPLOSO
// (OlogrammiApp.swift); poi STATO · IDEE · COSTI coi numeri a schermo, CREA (il tipo lo capisce JARVIS mentre scrive o detta),
// l'elenco diviso per tipo. Le app le costruisce la funzione jarvis-app su Supabase (a parte dal cervello); «Pronta» arriva come
// notifica e, toccata, apre questa sezione. Pezzi dopo: l'app aperta a schermo pieno (VOCE · MODIFICA · VERSIONI · PUBBLICA ·
// CODICE), orologio e tab, le automazioni, la pubblicazione su GitHub Pages.

// MARK: - I dati (ProgettoApp e la bacchetta stanno in ModelloApp.swift: li usa anche l'orologio)

/// Un'automazione (jarvis_automazioni). 15.0 (13), pezzo 6: l'orario capito («ogni giorno 9:00»), la prossima volta, l'ultimo esito;
/// la leva la accende e la spegne.
nonisolated struct AutomazioneApp: Identifiable, Equatable {
    let id: String
    var nome: String
    var frase: String
    var orario: String
    var ogni: String             // ora, giorno, settimana, mese
    var accesa: Bool
    var prossima: Date?
    var ultima: Date?
    var esito: String
    /// 30 dic · il laboratorio: com'è andato il giro di prova (con la notifica che arriverà), le prossime tre volte già scritte, se chiama
    /// invece di avvisare, e perché è spenta («denim.it non risponde (404)»; vuoto: l'ha spenta lui).
    var prove: EsitoProve?
    var prossime: [String]
    var chiama: Bool
    var spenta: String

    init(_ d: [String: Any]) {
        id = (d["id"] as? NSNumber)?.stringValue ?? (d["id"] as? String ?? UUID().uuidString)
        nome = d["nome"] as? String ?? ""
        frase = d["frase"] as? String ?? ""
        orario = d["orario"] as? String ?? ""
        ogni = (d["regola"] as? [String: Any])?["ogni"] as? String ?? ""
        accesa = d["accesa"] as? Bool ?? false
        prossima = ProgettoApp.data(d["prossima"] as? String)
        ultima = ProgettoApp.data(d["ultima"] as? String)
        let detto = d["esito"] as? String ?? ""
        esito = detto
        prove = EsitoProve(d["prove"])
        prossime = d["prossime"] as? [String] ?? []
        chiama = (d["passi"] as? [[String: Any]] ?? []).contains(where: { $0["fai"] as? String == "chiama" })
        spenta = d["accesa"] as? Bool != true && detto.hasPrefix("spenta: ") ? String(detto.dropFirst(8)) : ""
    }

    /// La prossima volta come nel mockup: «oggi 9:00», «domani 9:00», «lun 14 dic 9:00»; ogni ora «fra 23 min».
    func quando(_ ora: Date = Date()) -> String {
        guard let p = prossima else { return "" }
        if ogni == "ora" { return "fra \(max(1, Int((p.timeIntervalSince(ora) / 60).rounded()))) min" }
        return AutomazioneApp.giorno(p, ora)
    }

    /// «oggi 9:00», «ieri 9:00», «domani 9:00», «lun 14 dic 9:00» (l'ora di Roma).
    static func giorno(_ d: Date, _ ora: Date = Date()) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Rome") ?? .current
        let c = cal.dateComponents([.day, .month, .weekday, .hour, .minute], from: d)
        let orario = "\(c.hour ?? 0):" + String(format: "%02d", c.minute ?? 0)
        if cal.isDate(d, inSameDayAs: ora) { return "oggi \(orario)" }
        if let dom = cal.date(byAdding: .day, value: 1, to: ora), cal.isDate(d, inSameDayAs: dom) { return "domani \(orario)" }
        if let ieri = cal.date(byAdding: .day, value: -1, to: ora), cal.isDate(d, inSameDayAs: ieri) { return "ieri \(orario)" }
        let giorni = ["dom", "lun", "mar", "mer", "gio", "ven", "sab"], mesi = ["gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic"]
        return "\(giorni[max(0, min(6, (c.weekday ?? 1) - 1))]) \(c.day ?? 1) \(mesi[max(0, min(11, (c.month ?? 1) - 1))]) \(orario)"
    }
}

/// Quanto è costata la sezione App questo mese (dalla funzione: jarvis_consumi, servizio «app»).
nonisolated struct CostiMeseApp: Equatable {
    var totale: Double = 0
    var create = 0
    var costoCreate: Double = 0
    var altro = 0
    var costoAltro: Double = 0
    var cara: (nome: String, costo: Double)?
    var avvii = 0                  // 15.0 (13): i programmi avviati su GitHub questo mese
    var minuti = 0
    var corse = 0                  // 30 dic: le prove del Workshop su GitHub, e i loro minuti
    var minutiProve = 0

    init() {}
    init(_ d: [String: Any]) {
        totale = (d["totale"] as? NSNumber)?.doubleValue ?? 0
        let c = d["create"] as? [String: Any] ?? [:], a = d["altro"] as? [String: Any] ?? [:]
        create = (c["n"] as? NSNumber)?.intValue ?? 0
        costoCreate = (c["costo"] as? NSNumber)?.doubleValue ?? 0
        altro = (a["n"] as? NSNumber)?.intValue ?? 0
        costoAltro = (a["costo"] as? NSNumber)?.doubleValue ?? 0
        if let k = d["cara"] as? [String: Any], let n = k["nome"] as? String { cara = (n, (k["costo"] as? NSNumber)?.doubleValue ?? 0) }
        let p = d["programmi"] as? [String: Any] ?? [:]
        avvii = (p["avvii"] as? NSNumber)?.intValue ?? 0
        minuti = (p["minuti"] as? NSNumber)?.intValue ?? 0
        let l = d["prove"] as? [String: Any] ?? [:]
        corse = (l["corse"] as? NSNumber)?.intValue ?? 0
        minutiProve = (l["minuti"] as? NSNumber)?.intValue ?? 0
    }

    static func == (a: CostiMeseApp, b: CostiMeseApp) -> Bool {
        a.totale == b.totale && a.create == b.create && a.costoCreate == b.costoCreate && a.altro == b.altro && a.costoAltro == b.costoAltro
            && a.cara?.nome == b.cara?.nome && a.cara?.costo == b.cara?.costo && a.avvii == b.avvii && a.minuti == b.minuti
            && a.corse == b.corse && a.minutiProve == b.minutiProve
    }
}

/// Un'idea di JARVIS: il nome (una parola), la frase che continua «Un'app per …», il tipo.
nonisolated struct IdeaApp: Identifiable, Equatable {
    var id: String { nome + frase }
    let nome: String
    let frase: String
    let tipo: String
}

/// L'officina: parla con la funzione jarvis-app e tiene l'elenco (uno solo per tutta l'app: sezione, e poi tab e orologio).
@MainActor
final class OfficinaApp: ObservableObject {
    static let condivisa = OfficinaApp()

    @Published private(set) var progetti: [ProgettoApp] = []
    @Published private(set) var automazioni: [AutomazioneApp] = []
    @Published private(set) var mese = CostiMeseApp()
    @Published private(set) var caricato = false
    @Published private(set) var errore: String?
    /// 15.0 (13): l'app da aprire appena la sezione la vede (la notifica «Pronta: … La apro, Sir?» toccata).
    @Published var daAprire: String?

    private static var indirizzo: URL? {
        URL(string: Impostazioni.indirizzo.replacingOccurrences(of: "/functions/v1/jarvis", with: "/functions/v1/jarvis-app"))
    }

    /// Una chiamata alla funzione (POST, x-jarvis-token). Nil: non risponde.
    func chiamaApp(_ corpo: [String: Any], attesa: TimeInterval = 20) async -> [String: Any]? {
        guard let url = Self.indirizzo, let dati = try? JSONSerialization.data(withJSONObject: corpo) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = attesa
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(Portachiavi.leggi(), forHTTPHeaderField: "x-jarvis-token")
        req.httpBody = dati
        guard let (d, _) = try? await URLSession.shared.data(for: req) else { return nil }
        return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
    }

    /// L'elenco da capo (progetti, automazioni, costi del mese).
    /// 30 dic: `guarda` falso, la sezione è dietro o si aggiorna da sola: il server non lo prende per uno che sta guardando il lavoro.
    func aggiorna(guarda: Bool = true) async {
        var corpo: [String: Any] = ["azione": "elenco"]
        if !guarda { corpo["guarda"] = false }
        guard let o = await chiamaApp(corpo) else {
            if !caricato { errore = "Non raggiungo il workshop, Sir."; caricato = true }
            return
        }
        if let e = o["errore"] as? String {
            if errore != e { errore = e }
            if !caricato { caricato = true }
            return
        }
        let nuovi = (o["app"] as? [[String: Any]] ?? []).map { ProgettoApp($0) }.filter { !$0.id.isEmpty }
        if nuovi != progetti { progetti = nuovi }
        let auto = (o["automazioni"] as? [[String: Any]] ?? []).map { AutomazioneApp($0) }
        if auto != automazioni { automazioni = auto }
        // 15.0 (16) (debug, fluidità): si scrive solo quello che è cambiato. Ogni scrittura di un @Published ridisegna tutta la
        // sezione (e la scheda della 3V): con un'app in costruzione l'elenco arriva ogni 2 secondi, quasi sempre uguale
        if let m = o["mese"] as? [String: Any] { let nuovo = CostiMeseApp(m); if nuovo != mese { mese = nuovo } }
        if errore != nil { errore = nil }
        if !caricato { caricato = true }
    }

    /// 30 dic · un progetto o un'automazione cambiati da un'altra parte (Laboratorio.swift): solo se cambia davvero qualcosa.
    func cambia(_ id: String, _ come: (ProgettoApp) -> ProgettoApp) {
        guard let i = progetti.firstIndex(where: { $0.id == id }) else { return }
        let nuovo = come(progetti[i])
        if nuovo != progetti[i] { progetti[i] = nuovo }
    }
    func sostituisci(_ a: AutomazioneApp) {
        if let i = automazioni.firstIndex(where: { $0.id == a.id }), automazioni[i] != a { automazioni[i] = a }
    }

    /// Crea un progetto: la riga arriva subito, la costruzione continua sul server (o stanotte alle 3). 30 dic: `scelto` falso, il tipo
    /// l'ha capito JARVIS dalle parole: chi scrive le prove può correggerlo.
    func crea(descrizione: String, tipo: String, nome: String, stanotte: Bool, scelto: Bool = true) async -> ProgettoApp? {
        guard let o = await chiamaApp(["azione": "crea", "descrizione": descrizione, "tipo": tipo, "nome": nome, "stanotte": stanotte, "scelto": scelto]),
              let a = o["app"] as? [String: Any] else { return nil }
        let p = ProgettoApp(a)
        progetti.removeAll { $0.id == p.id }
        progetti.insert(p, at: 0)
        return p
    }

    /// 15.0 (13) · un'automazione dalla frase: l'orario e i passi li capisce la funzione (modello veloce, circa 0,001 $; se serve un
    /// programma, lo costruisce: circa 0,04 $). Nil + motivo: la frase di JARVIS quando non si può fare.
    func creaAutomazione(_ frase: String, nome: String) async -> (automazione: AutomazioneApp?, detta: String, prima: String, costo: Double, programma: String?, motivo: String?) {
        guard let o = await chiamaApp(["azione": "crea", "descrizione": frase, "tipo": "AUTOMAZIONE", "nome": nome], attesa: 120) else {
            return (nil, "", "", 0, nil, nil)
        }
        let costo = (o["costo"] as? NSNumber)?.doubleValue ?? 0
        segnaSpesa(costo)
        // 13 dic (debug): un errore della funzione (il modello che non risponde) si dice col motivo, non «Non raggiungo il workshop»
        guard let d = o["automazione"] as? [String: Any] else {
            // 30 dic: scritta ma con una prova che non passa: resta spenta, nell'elenco, e il riquadro dice perché
            if let sp = o["spenta"] as? [String: Any] {
                let a = AutomazioneApp(sp)
                automazioni.removeAll { $0.id == a.id }
                automazioni.insert(a, at: 0)
                return (a, "", "", costo, nil, o["frase"] as? String ?? "L'ho scritta ma resta spenta, Sir: \(a.spenta).")
            }
            return (nil, "", "", costo, nil, o["frase"] as? String ?? (o["errore"] as? String).map { "Non ci sono riuscito, Sir: \($0)." })
        }
        let a = AutomazioneApp(d)
        automazioni.removeAll { $0.id == a.id }
        automazioni.insert(a, at: 0)
        var programma: String?
        if let p = o["programma"] as? [String: Any] {
            let pr = ProgettoApp(p)
            progetti.removeAll { $0.id == pr.id }
            progetti.insert(pr, at: 0)
            programma = pr.nome
        }
        return (a, o["detta"] as? String ?? a.orario, o["prima"] as? String ?? a.quando(), costo, programma, nil)
    }

    /// 15.0 (14) · ELIMINA › CONFERMA nel riquadro: l'automazione via per sempre (gli avvii già fatti restano nei costi). Gratis.
    /// Nil: eliminata, anche se un altro dispositivo (il Mac) l'aveva già tolta; "" se l'officina non risponde; se no il motivo.
    func eliminaAutomazione(_ a: AutomazioneApp) async -> String? {
        guard let n = Int(a.id) else { return "numero dell'automazione non valido" }   // mai uno 0: il 404 vorrebbe dire «già tolta»
        guard let o = await chiamaApp(["azione": "auto_elimina", "id": n]) else { return "" }
        let errore = o["errore"] as? String
        guard o["ok"] as? Bool == true || errore == "automazione non trovata" else { return errore ?? "" }
        automazioni.removeAll { $0.id == a.id }
        return nil
    }

    /// 14 dic · lo swipe sulla riga, poi CONFERMA nel riquadro: il progetto via per sempre (versioni, dati e avvii con lui; se è
    /// online, anche da GitHub Pages). Gratis. Nil: eliminato, anche se un altro dispositivo l'aveva già tolto; "" se l'officina non
    /// risponde; se no il motivo («la usa l'automazione «Backup»: elimini prima quella»).
    func eliminaProgetto(_ a: ProgettoApp) async -> String? {
        guard let o = await chiamaApp(["azione": "elimina", "id": a.id]) else { return "" }
        let errore = o["errore"] as? String
        guard o["ok"] as? Bool == true || errore == "progetto non trovato" else { return errore ?? "" }
        progetti.removeAll { $0.id == a.id }
        if daAprire == a.id { daAprire = nil }       // una notifica di questo progetto toccata prima: non aspetta più di aprirlo
        return nil
    }

    /// La leva di un'automazione: accesa riparte dalla prossima volta da adesso. Gratis.
    func accendi(_ a: AutomazioneApp, _ accesa: Bool) async -> Bool {
        if let i = automazioni.firstIndex(where: { $0.id == a.id }) { automazioni[i].accesa = accesa }   // subito sullo schermo
        guard let o = await chiamaApp(["azione": "auto_accendi", "id": Int(a.id) ?? 0, "accesa": accesa]),
              let d = o["automazione"] as? [String: Any] else {
            if let i = automazioni.firstIndex(where: { $0.id == a.id }) { automazioni[i].accesa = a.accesa }   // non è andata: com'era
            return false
        }
        let nuova = AutomazioneApp(d)
        if let i = automazioni.firstIndex(where: { $0.id == a.id }) { automazioni[i] = nuova }
        return true
    }

    /// «Ora»: un progetto di stanotte (o finito in errore) costruito subito.
    func ora(_ id: String) async -> Bool {
        guard let o = await chiamaApp(["azione": "ora", "id": id]), o["app"] != nil else { return false }
        if let i = progetti.firstIndex(where: { $0.id == id }) {
            progetti[i].stato = "costruzione"; progetti[i].pct = 0; progetti[i].passo = "Capisco"; progetti[i].aggiornata = Date()
            progetti[i].fase = "capisco"; progetti[i].prove = nil
            progetti[i].passi = PassoLavoro.primi(["CAPISCO", "PROGETTO", "CODICE", "PROVA", "PRONTA"])
        }
        return true
    }

    /// Le tre idee del giorno (la prima volta del giorno costa circa 0,001 $; poi sono quelle salvate, gratis). 30 dic: con un errore il
    /// motivo (prima «non mi viene niente di buono» anche a credito finito).
    func idee() async -> (idee: [IdeaApp], costo: Double, motivo: String)? {
        guard let o = await chiamaApp(["azione": "idee"], attesa: 40) else { return nil }
        if let e = o["errore"] as? String { return ([], 0, e) }
        let lista = (o["idee"] as? [[String: Any]] ?? []).compactMap { d -> IdeaApp? in
            guard let n = d["nome"] as? String, let f = d["frase"] as? String else { return nil }
            return IdeaApp(nome: n, frase: f, tipo: d["tipo"] as? String ?? "APP")
        }
        let costo = (o["costo"] as? NSNumber)?.doubleValue ?? 0
        segnaSpesa(costo)
        return (lista, costo, "")
    }

    /// Una spesa della sezione fuori dalle creazioni (idee, voce, modifiche): subito nel riquadro COSTI.
    func segnaSpesa(_ costo: Double) {
        guard costo > 0 else { return }
        mese.totale += costo; mese.altro += 1; mese.costoAltro += costo
    }
}

// MARK: - 15.0 (16) · i progetti detti a voce («apri Lavori», «fallo ora la seconda»)

extension OfficinaApp {
    /// «Apri Lavori», «aprimi il progetto Rinomina foto»: dopo «apri» c'è il nome intero di un progetto? Nel Workshop la frase è
    /// allora sua anche se il nome contiene una sezione («apri Rinomina foto» non apre la Foto).
    func nomeDetto(_ frase: String) -> Bool {
        var p = Regia.paroleComando(frase)
        guard p.count >= 2, ["apri", "aprimi"].contains(p[0]) else { return false }
        p.removeFirst()
        // il nome di una sezione resta la sezione («apri il meteo» apre il Meteo anche se c'è un progetto chiamato Meteo), come nella regia
        let senzaArticoli = Array(p.drop { OfficinaApp.articoli.contains($0) })
        guard Regia.destinazione(senzaArticoli.joined(separator: " ")) == nil else { return false }
        return !OfficinaApp.interi(p, fra: progetti).isEmpty
    }

    /// I progetti detti a voce, fra quelli della `lista` (nell'ordine dello schermo): prima il nome intero («Lavori», «il progetto
    /// Lavori», «l'app Lavori»), poi la posizione («la seconda», «l'ultima»), poi le parole del nome («rinomina» → «Rinomina foto»,
    /// «il sito di Bea» → «Sito Bea»): tutte quelle dette devono stare nel nome, al singolare o al plurale; «sito», «negozio»,
    /// «portfolio», «programma», «app» valgono anche come tipo («apri il portfolio»). Più di uno: JARVIS chiede quale.
    static func detti(_ detto: String, fra lista: [ProgettoApp]) -> [ProgettoApp] {
        let p = FineFrase.paroleNude(detto)
        guard !p.isEmpty else { return [] }
        let esatti = interi(p, fra: lista)
        if !esatti.isEmpty { return esatti }
        if let n = Regia.ordinale(detto) {
            let i = n > 0 ? n - 1 : lista.count + n
            return lista.indices.contains(i) ? [lista[i]] : []
        }
        let vuote = articoli.union(["progetto", "progetti", "di", "da", "del", "dello", "della", "dei", "degli", "delle", "per", "con", "e", "a", "al", "alla"])
        let dette = p.filter { !vuote.contains($0) }
        guard !dette.isEmpty else { return [] }
        return lista.filter { a in
            let nome = FineFrase.paroleNude(a.nome)
            return dette.allSatisfy { d in nome.contains { stessaParola(d, $0) } || tipi[d] == a.tipo }
        }
    }

    private static let articoli: Set<String> = ["il", "lo", "la", "l", "i", "gli", "le", "un", "uno", "una"]
    /// Le parole del genere davanti al nome («il progetto Lavori», «l'app Lavori», «il sito Mostra»).
    private static let generi: Set<String> = ["progetto", "app", "applicazione", "sito", "negozio", "portfolio", "programma"]
    /// Il tipo detto a voce («il sito», «i programmi»).
    private static let tipi: [String: String] = ["app": "APP", "applicazione": "APP", "applicazioni": "APP", "sito": "SITO", "siti": "SITO",
                                                 "negozio": "NEGOZIO", "negozi": "NEGOZIO", "portfolio": "PORTFOLIO",
                                                 "programma": "PROGRAMMA", "programmi": "PROGRAMMA"]

    /// I progetti col nome intero detto, senza gli articoli davanti (e anche senza «progetto», «app», «sito»… davanti).
    private static func interi(_ p: [String], fra lista: [ProgettoApp]) -> [ProgettoApp] {
        func nudo(_ p: [String], genere: Bool) -> String {
            var p = p
            while p.count > 1, let f = p.first, articoli.contains(f) || (genere && generi.contains(f)) { p.removeFirst() }
            return p.joined()
        }
        let chiavi = Set([nudo(p, genere: false), nudo(p, genere: true)])
        return lista.filter { chiavi.contains(nudo(FineFrase.paroleNude($0.nome), genere: false)) }
    }

    /// «Lavoro» e «lavori», «sito» e «siti»: la stessa parola (al più l'ultima lettera diversa; le parole corte uguali).
    private static func stessaParola(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        let comune = zip(a, b).prefix(while: { $0.0 == $0.1 }).count
        return comune >= max(3, min(a.count, b.count) - 1)
    }
}

// MARK: - CAPISCI: il tipo e il nome dalla descrizione (come `capisci` del mockup)

enum CapisciApp {
    static let vuote: Set<String> = Set(("un una uno il lo la i gli le l di da del della dello dei degli delle per con su che e ed a al alla allo ai agli alle in nel nella "
        + "nei mi me ti mio mia miei mie suo sua dell dall nell sull all coi col tutti tutte nuovo nuova nuovi nuove app applicazione sito negozio portfolio "
        + "programma script automazione jarvis python javascript codice mattina sera pomeriggio notte giorno giorni settimana mese ora ore oggi domani")
        .split(separator: " ").map(String.init))
    private static let doppi = #"^(rinomina|riduce|riduci|converte|converti|scarica|carica|sposta|ordina|conta|calcola|pulisce|pulisci|unisce|unisci|comprime|traduce|traduci|copia|backup|riassunto|elenco|lista|controllo|registro)$"#
    // 13 dic (debug): anche «tutti i giorni», «ogni pomeriggio», «ogni notte», «ogni 2 ore» (la funzione dice che non si può, invece
    // di costruire un'app a pagamento); «ogni servizio», «ogni ordine» no. Uguale ad AUTO_C della funzione e del mockup
    static let auto = #"(ogni|tutti i|tutte le)\s+(\d+\s+(minut|or[ae]|giorn|settiman|mes)|giorn[oi]\b|mattin[ae]\b|ser[ae]\b|pomerigg|nott[ei]\b|or[ae]\b|settiman[ae]\b|mes[ei]\b|luned|marted|mercoled|gioved|venerd|sabat[oi]\b|domenic)"#
    /// 30 dic: anche gli orari detti senza «ogni» («dal lunedì al venerdì», «il lunedì e il giovedì», «ogni due ore», «il 15 del mese», «a fine
    /// mese»), ma solo se c'è qualcosa da fare («controlla», «ricordami»…): «un sito per il bar aperto dal lunedì al venerdì» resta un
    /// sito. Uguali ad AUTO2_C e FARE_C della funzione.
    private static let giorni = "(?:luned|marted|mercoled|gioved|venerd|sabat|domenic)[a-zì]*"
    private static let auto2 = #"\bda(?:l|lla)?\s+\#(giorni)\s+a(?:l|lla)?\s+\#(giorni)|\b(?:il|la)\s+\#(giorni)(?:\s*,\s*(?:il\s+|la\s+)?\#(giorni))*\s+e\s+(?:il|la)\s+\#(giorni)"#
        + #"|giorn[oi]\s+(?:ferial|lavorativ)|weekend|fine ?settimana|ogni\s+(?:due|tre|quattro|sei|otto|dodici)\s+(?:ore|minut|giorn|settiman|mes)"#
        + #"|(?:il|ogni|l')\s*(?:\d{1,2}|primo|ultimo)\s+(?:giorno\s+)?(?:del|di\s+ogni)\s+mese|fine\s+mese"#
    private static let fare = #"\b(avvisami|avvertimi|ricordami|mandami|inviami|controlla|controllami|guarda|verifica|dimmi|riassumimi?|riassumi|aggiornami|chiamami|telefonami|scrivimi|avvia|fai girare|lancia)\b"#
    static func automazione(_ t: String) -> Bool { c(auto, t) || (c(auto2, t) && c(fare, t)) }
    private static let comandi = #"\b(fammi|fai|crea|creami|costruisci|costruiscimi|voglio|vorrei|serve|servirebbe|mandami|manda|inviami|controlla|controllami|segna|segnami|tieni|tenere|fare|avvisami|ricordami|dimmi|riassumi|riassumimi|avvisa|scrivimi|guarda|verifica|aggiornami)\b"#

    /// 15.0 (16) (debug, fluidità): ogni lettera scritta o dettata nel CREA rifà `capisci` (il tipo che si accende): prima ogni
    /// volta si ricompilavano una decina di espressioni regolari; ora una volta sola, poi si riusano.
    private static var compilate: [String: NSRegularExpression] = [:]
    private static func espressione(_ schema: String) -> NSRegularExpression? {
        if let r = compilate[schema] { return r }
        guard let r = try? NSRegularExpression(pattern: schema, options: [.caseInsensitive]) else { return nil }
        compilate[schema] = r
        return r
    }

    private static func trova(_ schema: String, _ testo: String, gruppo: Int = 1) -> String? {
        guard let r = espressione(schema),
              let m = r.firstMatch(in: testo, range: NSRange(testo.startIndex..., in: testo)),
              m.numberOfRanges > gruppo, let g = Range(m.range(at: gruppo), in: testo) else { return nil }
        return String(testo[g])
    }
    private static func c(_ schema: String, _ testo: String) -> Bool { trova(schema, testo, gruppo: 0) != nil }
    private static func maiuscola(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    /// Il tipo (o quello scelto col dito) e il nome.
    static func capisci(_ desc: String, scelto: String = "") -> (tipo: String, nome: String) {
        let t = desc.lowercased()
        let ti: String = !scelto.isEmpty ? scelto
            : automazione(t) ? "AUTOMAZIONE"
            : c(#"negozi|e-?commerce|vend[eo]r|shop"#, t) ? "NEGOZIO"
            : c(#"portfoli|i miei lavori|galleria"#, t) ? "PORTFOLIO"
            : c(#"python|script|programm"#, t) ? "PROGRAMMA"
            : c(#"\bapp\b|lista|tracker|gestional|tenere il conto|segnare|scorte|lotti|spese"#, t) ? "APP" : "SITO"
        // 1. il nome detto: «…» o «si chiama …»
        if let m = trova(#"[«"“]([^»"”]{2,30})[»"”]"#, desc) ?? trova(#"(?:chiamat[oa]|si chiama)\s+([A-Za-zÀ-ÿ0-9][\wÀ-ÿ' ]{1,24})"#, desc) {
            return (ti, maiuscola(m.trimmingCharacters(in: .whitespaces)))
        }
        // 2. la cosa dopo «per» (saltando un verbo all'infinito e gli articoli): «un'app per segnare le spese…» → Spese
        if let q = trova(#"\bper\s+(?:[a-zà-ù]{2,}(?:are|ere|ire)\s+)?(?:(?:il|la|lo|i|le|gli|un|una|mio|mia|miei|mie)\s+|l['’])*([A-Za-zÀ-ÿ][A-Za-zÀ-ÿ0-9_]{2,20})"#, desc),
           !vuote.contains(q.lowercased()) {
            return (ti, maiuscola(q))
        }
        // 3. senza «per»: tolti orari, comandi e tipo, la prima parola che conta (con la seguente se è un verbo da solo)
        var s = t.replacingOccurrences(of: #"ogni\s+\S+"#, with: " ", options: .regularExpression)
        // 30 dic: il nome è la cosa da fare, non il giorno («ogni lunedì e giovedì controlla gli ordini» → Ordini, non «Giovedì»)
        s = s.replacingOccurrences(of: #"\b\#(giorni)|\bferial\w*|\blavorativ\w*|\bweekend|\bprimo\b|\bultimo\b"#, with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: #"\balle?\s+\d{1,2}(?:[:.]\d{2})?"#, with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: comandi, with: " ", options: .regularExpression)
        let parole = s.components(separatedBy: CharacterSet.letters.union(.decimalDigits).inverted).filter { $0.count > 2 && !vuote.contains($0) }
        guard let p0 = parole.first else { return (ti, "App nuova") }
        if parole.count > 1, c(doppi, p0) { return (ti, maiuscola("\(p0) \(parole[1])")) }
        return (ti, maiuscola(p0))
    }

    /// La stima a creazione (col kit di JARVIS), come il mockup: i costi veri misurati il 31 dic, con le prove scritte dalla sua richiesta e,
    /// quando serve, le correzioni; oltre `massimo` JARVIS si ferma e tiene il giro migliore.
    static let costo: [String: Double] = ["SITO": 0.07, "NEGOZIO": 0.16, "PORTFOLIO": 0.07, "APP": 0.08, "PROGRAMMA": 0.04, "AUTOMAZIONE": 0.001]
    static let massimo = 0.40
    /// La stima di una modifica o di una correzione (con le prove).
    static let ritocco = 0.03

    /// Un lavoro lungo (lo fa stanotte): «completo», «gestionale», tante pagine, login, pagamenti, o una descrizione lunga.
    static func lungo(_ d: String) -> Bool {
        c(#"complet|gestional|tante pagine|molte pagine|con (?:login|accesso|pagamenti)"#, d.lowercased()) || d.count > 180
    }
}

/// I dollari all'italiana come il mockup (toLocaleString «it-IT», da 2 a 3 decimali): «0,10 $», «0,098 $», «0,001 $».
func dollariApp(_ v: Double) -> String {
    if v > 0 && v < 0.001 { return "< 0,001 $" }          // 15.0 (13): una spesa minuscola non è «0,00 $»
    return (FormatoDollariApp.f.string(from: NSNumber(value: v)) ?? String(format: "%.2f", v)) + " $"
}

/// 15.0 (16) (debug, fluidità): il formato creato una volta sola (prima uno nuovo a ogni riquadro ridisegnato).
private enum FormatoDollariApp {
    static let f: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 3
        return f
    }()
}

// MARK: - Le icone: i segni dei tipi (righe, CREA, ologrammi); la bacchetta in ModelloApp.swift

/// Il segno di un tipo (APP, SITO, NEGOZIO, PORTFOLIO, PROGRAMMA, AUTOMAZIONE), come `SEGNO` del mockup.
struct SegnoApp: View {
    let tipo: String
    var body: some View {
        Canvas { gc, size in
            let k = min(size.width, size.height) / 24
            gc.stroke(SegnoApp.percorso(tipo, k: k, dx: (size.width - 24 * k) / 2, dy: (size.height - 24 * k) / 2), with: .foreground,
                      style: StrokeStyle(lineWidth: 1.6 * k, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }

    /// 30 dic: il disegno sta in AttivitaJarvis.swift (lo usa anche l'isola, che è un'altra app).
    static func percorso(_ tipo: String, k: CGFloat, dx: CGFloat = 0, dy: CGFloat = 0) -> Path { DisegnoTipo.percorso(tipo, k: k, dx: dx, dy: dy) }
}

// MARK: - La sezione

struct VistaApp: View {
    let chiedi: (String) -> Void
    private let tinta = Color.ciano
    private static let bordo = Color.ciano.opacity(0.22)

    @ObservedObject private var officina = OfficinaApp.condivisa
    @StateObject private var dettatura = Wiretap()
    @State private var prove = ProveApp()
    @State private var desc = ""
    @State private var baseDettatura = ""
    @State private var tipo = ""                 // il tipo acceso nel CREA
    @State private var tipoMano = false          // scelto col dito (non capito da JARVIS)
    @State private var esito = ""                // quello che dice JARVIS nel riquadro
    @State private var esitoCosto = ""
    @State private var idee: [IdeaApp] = []
    @State private var hudScelto = ""
    @State private var lampi: [String: Int] = [:]
    @State private var scelta: String?           // l'app scelta (ORBITA, ESPLOSO)
    @State private var orologio = Date()         // le percentuali che salgono durante «Codice»
    @State private var lavoro = false            // una chiamata in corso (CREA, ORA, IDEE)
    @State private var aperta: ProgettoApp?      // 15.0 (11): l'app aperta a schermo pieno (AppAperta.swift)
    // 15.0 (12): la scheda nella 3V (CREA A VOCE, come «TAB» del mockup): la dettatura partita da lì, la frase, l'app creata da lì
    @State private var daTab = false
    @State private var tabTesto = VistaApp.tabInizio
    @State private var tabApp: String?
    // 15.0 (14): l'automazione di cui parla il riquadro (il tasto ELIMINA) e la conferma di 3 secondi, come Studio, Satellite e Lidar
    @State private var autoRiquadro: String?
    @State private var appRiquadro: String?          // 14 dic: il progetto di cui chiede (lo swipe sulla riga), il tasto CONFERMA
    @State private var eliminaSicuro = false
    @State private var giroElimina = 0
    // 30 dic · il laboratorio: il progetto di cui il riquadro mostra i passi, i tasti sotto la frase (APRI, PROVE), la prova toccata,
    // l'automazione che sta provando, il foglio con cui aprire un progetto (PROVE, dalla FUCINA o da un tasto)
    @State private var segue: String?
    @State private var tasti: [TastoLab] = []
    @State private var guardata = ""
    @State private var provo: String?
    @State private var foglioApri = ""
    @FocusState private var scrive: Bool
    @State private var chiede = false                     // 30 dic: Crea senza descrizione: il campo si apre con la domanda di JARVIS in vista
    @Environment(\.sezioneDietro) private var dietro
    @Environment(\.accessibilityReduceMotion) private var riduci

    /// Un tasto sotto la frase di JARVIS.
    private struct TastoLab: Identifiable {
        let id: String
        let azione: () -> Void
    }

    private var progetti: [ProgettoApp] { officina.progetti }
    /// 30 dic: JARVIS sta lavorando su qualcosa (costruisce, cambia, prova, corregge).
    private var alLavoro: Bool { progetti.contains { $0.alLavoro } }

    // 15.0 (13) (debug): il corpo diviso in tre pezzi (la pagina, i lavori di sottofondo, il resto): con tutti i modificatori in una catena
    // sola il compilatore rischiava di non finire il controllo dei tipi
    var body: some View {
        conLavori
            .onChange(of: desc) { _, _ in leggiTipo() }
            // 15.0 (13): la notifica toccata apre l'app di cui parla (pronta) o dice com'è andata (errore), come il mockup
            .onChange(of: officina.daAprire, initial: true) { _, _ in apriDaNotifica() }
            .onChange(of: progetti) { prima, ora in apriDaNotifica(); finiti(prima, ora) }
            .regia("Workshop", stato: testoSchermo, azioni: azioniRegia)
            .schedaTab("Workshop", perLaTab) { await toccoTab($0) }              // 15.0 (12): la scheda nella 3V
            // 15.0 (11): l'app aperta sale dal basso sopra la sezione (come `#appF` del mockup: 0,35 s, la curva dei fogli)
            .overlay {
                if let a = aperta {
                    AppAperta(progetto: a, foglio: foglioApri) { aperta = nil; Task { await officina.aggiorna() } }
                        .id(a.id)
                        .transition(.move(edge: .bottom))
                }
            }
            .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.35), value: aperta?.id)
    }

    private var pagina: some View {
        CorniceScheda(titolo: "Workshop", sottotitolo: sottotitolo, icona: "bacchetta", tinta: tinta, pronto: officina.caricato) {
            ProveOloVista(sezione: .app, altezza: 260, crea: { prove.crea($0) }) { k, gc, W, H, t, M in
                prove.disegna(k, &gc, W, H, t, M, datiOlo, piccolo: false)
            }
            .corniceOlo(tinta)
            hud
            if !esito.isEmpty { riquadroJarvis }
            crea
            AvvisiWorkshop(tinta: tinta)
            if let e = officina.errore {
                AvvisoJarvis(testo: e, errore: true)                        // 15.0 (20): l'errore nel riquadro JARVIS
            }
            elenco
        }
    }

    /// La pagina coi lavori di sottofondo: l'elenco che si rilegge, le automazioni, la dettatura della tab.
    private var conLavori: some View {
        pagina
        .task { await officina.aggiorna() }
        // 15.0 (13): le automazioni davanti agli occhi restano vere: ogni minuto l'ora della riga («fra 23 min», «oggi» → «domani») e,
        // passata l'ora di una accesa, l'elenco da capo (la prossima volta e l'ultimo esito); dietro, fermo
        .task(id: dietro) {
            guard !dietro else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard !Task.isCancelled else { return }
                if officina.errore != nil { await officina.aggiorna(); continue }     // 25 dic (debug): aperta senza rete, si riprova da sola
                guard !officina.automazioni.isEmpty else { continue }
                orologio = Date()
                if officina.automazioni.contains(where: { $0.accesa && ($0.prossima ?? .distantFuture) < Date() }) { await officina.aggiorna() }
            }
        }
        // mentre JARVIS lavora: l'elenco ogni 2 secondi (la percentuale, il passo, Pronta). 15.0 (12): dietro (anche nella 3V, dove
        // la scheda mostra le percentuali) ogni 4 secondi; senza lavori fermo. Solo letture del database: niente crediti.
        // 30 dic: davanti il server sa che lui guarda, e non chiama né avvisa; dietro, o uscito, sì
        .task(id: alLavoro ? (dietro ? 2 : 1) : 0) {
            guard alLavoro else { return }
            if dietro { officina.esco() }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(dietro ? 4 : 2))
                guard !Task.isCancelled else { return }
                orologio = Date()
                await officina.aggiorna(guarda: !dietro)
                if !officina.progetti.contains(where: { $0.alLavoro }) { return }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            if alLavoro { officina.esco() }
        }
        .onDisappear {
            daTab = false
            dettatura.ferma()
            if alLavoro { officina.esco() }
        }
        .onChange(of: dettatura.testo) { _, nuovo in
            guard dettatura.attivo, !daTab else { return }          // dalla tab la frase non va nel campo CREA di qui
            desc = (baseDettatura + " " + nuovo).trimmingCharacters(in: .whitespaces)
        }
        // 30 dic (il robot sull'iPhone virtuale): con la tastiera aperta il tasto Crea ci restava sotto. Come nelle altre sezioni (12 nov,
        // CampoInAlto) CREA sale in cima coi suoi tasti; se manca la descrizione sale anche la frase di JARVIS che la chiede
        .onChange(of: scrive) { _, su in
            guard su else { return }
            CampoInAlto.porta(chiede ? "riquadroWorkshop" : "creaWorkshop")
            chiede = false
        }
        // 15.0 (12) · CREA A VOCE dalla tab: la frase finisce quando lui si ferma (1,4 s senza parole nuove, come VOCE nell'app aperta)
        .task(id: daTab && dettatura.attivo ? dettatura.testo : "") {
            guard daTab, dettatura.attivo, !dettatura.testo.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(1400))
            guard !Task.isCancelled, daTab, dettatura.attivo else { return }
            // a parte: creaDaTab spegne l'ascolto, che cambia l'id di questo compito e lo cancellerebbe a metà
            Task { await creaDaTab() }
        }
        // l'ascolto finito da solo (iOS, un'altra sezione col microfono): quello che ha detto si crea lo stesso
        .onChange(of: dettatura.attivo) { _, acceso in
            if !acceso && daTab { Task { await creaDaTab() } }
        }
        // l'app creata dalla tab: «Pronta» (o l'errore) arriva anche lì
        .onChange(of: statoTabApp) { _, _ in
            guard let id = tabApp, let a = progetti.first(where: { $0.id == id }) else { return }
            if a.pronta { tabTesto = "Pronta: \(a.nome). La trova nel Workshop."; tabApp = nil }
            else if a.storta { tabTesto = "\(a.daProvare ? "Da provare" : "Non finita"): \(a.nome). Si apre lo stesso, nel Workshop."; tabApp = nil }
            else if a.inErrore { tabTesto = "Non sono riuscito a finire \(a.nome), Sir: la trova nel Workshop."; tabApp = nil }
        }
    }

    private var sottotitolo: String {
        let on = progetti.filter { $0.online != nil }.count
        return "\(Battute.quanti(progetti.count, "progetto", "progetti")) · \(on) online"
    }

    // MARK: STATO · IDEE · COSTI

    /// 30 dic: chi lavora adesso (col passo da solo: col nome davanti si tagliava), chi è di stanotte, poi chi non è finito (arancione).
    private struct StatoHUD {
        let grande: String
        let sotto: String
        let pct: Int
        var gira = false
        var no = false
    }

    private var statoHUD: StatoHUD {
        if let l = progetti.first(where: { $0.inCostruzione }) ?? progetti.first(where: { $0.lavora != nil }) {
            let pct = l.pctOra(orologio)
            return StatoHUD(grande: "\(pct)%", sotto: l.faseOra == "correggo" ? "correggo" : l.passoOra, pct: pct, gira: true)
        }
        if progetti.contains(where: { $0.inAttesa }) { return StatoHUD(grande: "7:00", sotto: "stanotte", pct: 0) }
        let z = progetti.filter { $0.storta }
        guard let a = z.first else { return StatoHUD(grande: "100%", sotto: "tutto pronto", pct: 100) }
        guard z.count == 1 else { return StatoHUD(grande: "\(z.count)", sotto: "non finite", pct: 50, no: true) }
        guard let p = a.prove, p.tot > 0 else { return StatoHUD(grande: "?", sotto: "da provare", pct: 0, no: true) }
        return StatoHUD(grande: "\(p.ok)/\(p.tot)", sotto: "non finita", pct: p.ok * 100 / p.tot, no: true)
    }

    private var hud: some View {
        let q = statoHUD
        return HStack(spacing: 10) {
            tessera("stato", "STATO", grande: q.grande, sotto: q.sotto, no: q.no) { IconaStatoHUD(pct: q.pct, lavora: q.gira, ferma: dietro || riduci, no: q.no) }
            tessera("idee", "IDEE", grande: "3", sotto: "nuove") { IconaIdeeHUD(ferma: dietro || riduci) }
            tessera("costi", "COSTI", grande: dollariApp(officina.mese.totale), sotto: meseOggi) { IconaCostiHUD() }
        }
    }

    private var meseOggi: String {
        ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"][
            max(0, min(11, Calendar.current.component(.month, from: Date()) - 1))]
    }

    private func tessera<Icona: View>(_ k: String, _ titolo: String, grande: String, sotto: String, no: Bool = false, @ViewBuilder icona: () -> Icona) -> some View {
        let scelto = hudScelto == k
        let disegno = icona()
        return Button { toccaHUD(k) } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(titolo).font(.system(size: 9.5, weight: .bold, design: .monospaced)).tracking(2.2).foregroundStyle(tinta)
                    Spacer(minLength: 4)
                    disegno.frame(width: 22, height: 22).foregroundStyle(tinta)
                }
                Spacer(minLength: 0)
                Text(grande)
                    .font(.system(size: 21, weight: .bold, design: .monospaced)).tracking(-0.5)
                    .foregroundStyle(ColoriHUD.chiaro).shadow(color: tinta.opacity(0.35), radius: 6)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(sotto.uppercased())
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced)).tracking(0.6)
                    .foregroundStyle(no ? Color.arancioLab : OP.c(0.6)).lineLimit(1).truncationMode(.tail)
            }
            .padding(.top, 11).padding(.horizontal, 14).padding(.bottom, 12)
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
            .background(LinearGradient(colors: [tinta.opacity(0.08), tinta.opacity(0.012)], startPoint: .top, endPoint: .bottom))
            .overlay { StaffeHUD(tinta: tinta) }
            .overlay { ScansioneHUD(colpo: lampi[k] ?? 0, tinta: tinta) }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(scelto ? tinta.opacity(0.7) : Self.bordo, lineWidth: 1))
            .shadow(color: scelto ? tinta.opacity(0.18) : .clear, radius: 8)
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(StileStark())
        .accessibilityLabel("\(titolo): \(grande), \(sotto)")
        .accessibilityAddTraits(scelto ? .isSelected : [])
    }

    private func toccaHUD(_ k: String) {
        Suoni.tocco()
        lampi[k, default: 0] += 1
        if hudScelto == k { hudScelto = ""; dice(""); return }
        hudScelto = k
        switch k {
        case "stato": statoJ()
        case "idee": Task { await ideeJ() }
        default: costiJ()
        }
    }

    /// STATO: cosa si sta costruendo, cosa stanotte, cosa è online (scritto dal codice: gratis).
    private func statoJ() {
        if progetti.isEmpty, let e = officina.errore { dice(e, tieniHUD: true); return }     // 25 dic (debug): senza rete diceva «Niente in costruzione»
        let c = progetti.filter({ $0.inCostruzione })
        let n = progetti.filter({ $0.inAttesa })
        let on = progetti.filter({ $0.online != nil })
        // 30 dic: anche quelle che sta cambiando o provando, quelle non finite e quelle mai provate, l'automazione spenta da una prova
        let l = progetti.filter({ $0.lavora != nil })
        let z = progetti.filter({ $0.storta && $0.lavora == nil })
        let nonFinite = z.filter({ !$0.daProvare }).map { "\($0.nome) (\($0.prove?.detto ?? ""))" }
        let daProvare = z.filter({ $0.daProvare }).map(\.nome)
        var parti: [String] = c.map { "\($0.nome) è al \($0.pctOra(orologio))%, pronta fra poco" }
        parti += l.map { "\($0.nome) è al \($0.pctOra(orologio))%, la sto \($0.lavora?.cosa == "riprova" ? "provando" : "sistemando")" }
        parti += n.map { "\($0.nome) la faccio stanotte, alle 7 è pronta" }
        let accese = officina.automazioni.filter { $0.accesa }.count
        var t = parti.isEmpty ? "Niente in costruzione, Sir. " : parti.joined(separator: "; ") + ". "
        if !nonFinite.isEmpty { t += "Non \(nonFinite.count == 1 ? "finita" : "finite"): \(Battute.elenco(nonFinite)). " }
        if !daProvare.isEmpty { t += "Da provare: \(Battute.elenco(daProvare)). " }
        t += "Online: \(on.isEmpty ? "nessuna" : on.map(\.nome).joined(separator: ", ")). "
        t += accese == 0 ? "Nessuna automazione accesa." : accese == 1 ? "C'è un'automazione accesa." : "Le automazioni accese sono \(accese)."
        if let sp = officina.automazioni.first(where: { !$0.spenta.isEmpty }) { t += " \(sp.nome) è spenta: \(sp.spenta)." }
        dice(t, tieniHUD: true)
    }

    /// IDEE: tre app prese dalle sue giornate (la funzione: modello veloce, una volta al giorno).
    private func ideeJ() async {
        dice("Ci penso, Sir…", tieniHUD: true)
        let risposta = await officina.idee()
        guard let r = risposta, !r.idee.isEmpty else {
            guard hudScelto == "idee" else { return }
            // 30 dic: il motivo vero («il credito è finito»), non sempre «non mi viene niente di buono»
            let motivo = risposta?.motivo ?? "non raggiungo il workshop"
            dice(motivo.isEmpty ? "Oggi non mi viene niente di buono, Sir. Riprovi più tardi." : "Non ci sono riuscito, Sir: \(motivo).", tieniHUD: true)
            return
        }
        guard hudScelto == "idee" else { return }
        dice("Tre idee dalle sue giornate, Sir. Ne tocchi una e la scrivo qui sotto.", costo: r.costo > 0 ? dollariApp(r.costo) : "", idee: r.idee, tieniHUD: true)
    }

    /// COSTI: il conto del mese della sezione.
    private func costiJ() {
        if progetti.isEmpty, let e = officina.errore { dice(e, tieniHUD: true); return }
        let m = officina.mese
        let nomeMese: String = meseOggi.prefix(1).uppercased() + String(meseOggi.dropFirst())
        var t = "\(nomeMese): \(dollariApp(m.totale)), Sir. "
        t += m.create == 0 ? "Nessuna app creata questo mese" : "\(Battute.quanti(m.create, "app creata", "app create")) (\(dollariApp(m.costoCreate)))"
        if m.altro > 0 { t += ", \(m.altro) tra modifiche, voce, domande e automazioni (\(dollariApp(m.costoAltro)))" }
        t += "."
        if m.avvii > 0 { t += " Programmi: \(m.avvii) \(m.avvii == 1 ? "avvio" : "avvii") su GitHub, \(m.minuti) \(m.minuti == 1 ? "minuto" : "minuti") (dentro i gratis)." }
        if m.corse > 0 { t += " Prove: \(Battute.quanti(m.corse, "giro", "giri")) su GitHub, \(Battute.quanti(m.minutiProve, "minuto", "minuti")) (dentro i gratis)." }
        if let c = m.cara { t += " La più cara: \(c.nome), \(dollariApp(c.costo))." }
        dice(t, tieniHUD: true)
    }

    private func dice(_ t: String, costo: String = "", idee nuove: [IdeaApp] = [], tieniHUD: Bool = false) {
        if !tieniHUD { hudScelto = "" }
        autoRiquadro = nil                                    // 15.0 (14): una frase nuova toglie il tasto ELIMINA
        appRiquadro = nil
        eliminaSicuro = false
        segue = nil                                           // 30 dic: e i passi e i tasti della frase di prima
        tasti = []
        guardata = ""
        esito = t
        esitoCosto = costo
        idee = nuove
    }

    // MARK: il riquadro di JARVIS

    private var riquadroJarvis: some View {
        Pannello(titolo: "JARVIS", tinta: tinta) {
            (Text(esito).font(.system(size: 14)).foregroundStyle(ColoriHUD.chiaro)
             + Text(esitoCosto.isEmpty ? "" : " · \(esitoCosto)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Color.tenue))
                .fixedSize(horizontal: false, vertical: true)
            if !idee.isEmpty {
                VStack(spacing: 6) {
                    ForEach(idee) { i in
                        Button {
                            Suoni.tocco()
                            tipoMano = false
                            desc = "Un'app per " + i.frase
                            scrive = true
                        } label: { rigaIdea(i) }
                        .buttonStyle(StileStark())
                    }
                }
            }
            // 30 dic · il laboratorio: i passi del lavoro dal vivo, o il giro di prova dell'automazione toccata
            if let id = segue, let a = progetti.first(where: { $0.id == id }), a.alLavoro {
                PassiLab(passi: a.passi, ferma: dietro)
            }
            let auto: AutomazioneApp? = autoRiquadro.flatMap { id in officina.automazioni.first(where: { $0.id == id }) }
            let daTogliere: ProgettoApp? = auto != nil ? nil : appRiquadro.flatMap { id in progetti.first(where: { $0.id == id }) }
            if let a = auto { bloccoAutomazione(a) }
            // 15.0 (14): toccata la riga di un'automazione, sotto la frase ELIMINA › CONFERMA (3 secondi), come Studio, Satellite e Lidar.
            // 14 dic: lo stesso tasto per un progetto, dopo lo swipe sulla sua riga (parte già da CONFERMA: lo swipe è il primo tocco)
            if !tasti.isEmpty || auto != nil || daTogliere != nil {
                HStack(spacing: 8) {
                    ForEach(tasti) { t in tastoPiccolo(t.id) { Suoni.tocco(); t.azione() } }
                    if let a = auto {
                        tastoPiccolo("PROVA") { Suoni.tocco(); Task { await provaAutomazione(a) } }.disabled(provo != nil)
                        tastoElimina(a.nome) { toccaElimina(a) }
                    } else if let p = daTogliere {
                        tastoElimina(p.nome) { toccaEliminaProgetto(p) }
                    }
                }
                .padding(.top, 2)
            }
        }
        .id("riquadroWorkshop")
    }

    private func tastoPiccolo(_ testo: String, _ colore: Color = .ciano, _ azione: @escaping () -> Void) -> some View {
        Button(action: azione) {
            Text(testo)
                .font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1)
                .foregroundStyle(colore)
                .padding(.horizontal, 10).frame(minWidth: 72, minHeight: 34)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(colore.opacity(colore == .ciano ? 0.3 : 0.6), lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(StileStark())
    }

    private func tastoElimina(_ nome: String, _ azione: @escaping () -> Void) -> some View {
        let rosso = Color(red: 1, green: 107 / 255, blue: 107 / 255)                                            // #ff6b6b
        return tastoPiccolo(eliminaSicuro ? "CONFERMA" : "ELIMINA", eliminaSicuro ? rosso : .ciano, azione)
            .accessibilityLabel(eliminaSicuro ? "Conferma: elimina \(nome)" : "Elimina \(nome)")
    }

    /// 30 dic · quello che si sa di un'automazione dal giro di prova: la notifica (o la telefonata) che arriverà, le prossime tre volte,
    /// quello che non va, quello che passa (toccato, dice cosa guarda).
    @ViewBuilder private func bloccoAutomazione(_ a: AutomazioneApp) -> some View {
        if let p = a.prove, !p.notifica.isEmpty { AnteprimaAvviso(testo: p.notifica, chiama: a.chiama) }
        if a.accesa, !a.prossime.isEmpty { RegoleObiettivo(voci: a.prossime, tinta: tinta) }
        if let p = a.prove {
            ForEach(p.no) { RigaNonPassa(prova: $0) }
            ProvePassate(prove: p.elenco, guardata: $guardata)
        }
    }

    /// PROVA: un giro finto (niente mandato, niente avviato).
    private func provaAutomazione(_ a: AutomazioneApp) async {
        guard provo == nil else { return }
        provo = a.id
        defer { provo = nil }
        dice("Provo \(a.nome), Sir: niente parte davvero.")
        let r = await officina.provaAutomazione(a)
        guard let nuova = r, let p = nuova.prove else { dice("Non raggiungo il workshop, Sir. Riprovi fra poco."); return }
        if let no = p.no.first { dice("\(nuova.nome) non va, Sir: \(no.detto).") } else { dice("\(nuova.nome): \(p.detto), Sir.") }
        autoRiquadro = nuova.id
    }

    /// Il primo tocco chiede CONFERMA per 3 secondi, il secondo elimina (come l'archivio del Lidar). Lo stato cambia subito, nel
    /// tocco stesso, e al secondo tocco il tasto sparisce: un doppio tocco su CONFERMA non manda due richieste (la seconda diceva
    /// «Non raggiungo il workshop» su un'automazione appena eliminata).
    private func toccaElimina(_ a: AutomazioneApp) {
        giroElimina += 1
        guard eliminaSicuro else {
            Suoni.tocco()
            eliminaSicuro = true
            let mio = giroElimina
            Task { try? await Task.sleep(for: .seconds(3)); if giroElimina == mio { eliminaSicuro = false } }
            return
        }
        eliminaSicuro = false
        autoRiquadro = nil
        Task {
            if let motivo = await officina.eliminaAutomazione(a) {
                Suoni.errore()
                dice(motivo.isEmpty ? "Non raggiungo il workshop, Sir: «\(a.nome)» resta." : "Non l'ho eliminata, Sir: «\(a.nome)» resta (\(motivo)).")
            } else {
                Suoni.pronto()
                dice("«\(a.nome)» eliminata, Sir.")
            }
        }
    }

    private func rigaIdea(_ i: IdeaApp) -> some View {
        HStack(spacing: 10) {
            SegnoApp(tipo: i.tipo).frame(width: 16, height: 16).foregroundStyle(tinta)
            VStack(alignment: .leading, spacing: 2) {
                Text(i.nome).font(.system(size: 14, weight: .semibold)).foregroundStyle(ColoriHUD.chiaro)
                Text(i.frase.prefix(1).uppercased() + String(i.frase.dropFirst())).font(.system(size: 12)).foregroundStyle(ColoriHUD.chiaro.opacity(0.6))
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 9).padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tinta.opacity(0.04))
        .overlay(alignment: .leading) { Rectangle().fill(tinta).frame(width: 2) }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Self.bordo, lineWidth: 1))
        .contentShape(Rectangle())
    }

    // MARK: CREA

    private static let tipi: [(String, String)] = [("APP", "app"), ("SITO", "sito"), ("NEGOZIO", "negozio"), ("PORTFOLIO", "portfolio"),
                                                   ("PROGRAMMA", "programma"), ("AUTOMAZIONE", "automazione")]

    private var crea: some View {
        Pannello(tinta: tinta) {
            HStack(alignment: .firstTextBaseline) {
                Text("CREA").font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(2).foregroundStyle(tinta)
                Spacer()
                if !tipo.isEmpty {
                    (Text(tipoMano ? "SCELTO " : "CAPITO ").foregroundStyle(Color.tenue) + Text(tipo).foregroundStyle(ColoriHUD.chiaro))
                        .font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(2.4)
                        .shadow(color: tinta.opacity(0.6), radius: 5)
                }
            }
            TextField("Descriva l'app (es. spese di casa con il totale del mese)", text: $desc, axis: .vertical)
                .lineLimit(2...6)
                .focused($scrive)
                .campoRegia("descrizione", testo: $desc)
                .textFieldStyle(.plain).font(.system(size: 16)).foregroundStyle(.white)
                .padding(10)
                .frame(minHeight: 66, alignment: .topLeading)
                .background(Color.white.opacity(0.06)).clipShape(RoundedRectangle(cornerRadius: 10))
                .accessibilityLabel("Descrizione della nuova app")
            HStack(spacing: 7) {
                ForEach(Self.tipi.indices, id: \.self) { i in
                    let k = Self.tipi[i].0, nome = Self.tipi[i].1
                    let acceso = tipo == k
                    Button { toccaTipo(k) } label: {
                        SegnoApp(tipo: k).frame(width: 19, height: 19)
                            .foregroundStyle(acceso ? tinta : tinta.opacity(0.45))
                            .shadow(color: acceso ? tinta.opacity(0.8) : .clear, radius: 3)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(tinta.opacity(acceso ? 0.09 : 0.03))
                            .clipShape(RoundedRectangle(cornerRadius: 11))
                            .overlay(RoundedRectangle(cornerRadius: 11).stroke(acceso ? tinta : Self.bordo, lineWidth: 1))
                            .shadow(color: acceso ? tinta.opacity(0.32) : .clear, radius: 8)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(StileStark())
                    .accessibilityLabel(nome)
                    .accessibilityAddTraits(acceso ? .isSelected : [])
                }
            }
            HStack(spacing: 8) {
                TastoComando(testo: "Crea", attivo: !lavoro) { Suoni.tocco(); Task { await creaApp(stanotte: false) } }
                TastoComando(testo: "Detta") { detta() }
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(tinta, lineWidth: dettatura.attivo ? 1 : 0))
                    .shadow(color: dettatura.attivo ? tinta.opacity(0.45) : .clear, radius: 8)
                    .accessibilityValue(dettatura.attivo ? "in ascolto" : "")
                TastoComando(testo: "Stanotte", attivo: !lavoro) { Suoni.tocco(); Task { await creaApp(stanotte: true) } }
            }
        }
        .id("creaWorkshop")
    }

    /// 30 dic: quello che JARVIS risponde a Crea (coi passi del lavoro) sta sopra CREA: si porta in vista.
    private func mostraRiquadro(_ dalCampo: Bool) {
        if dalCampo { CampoInAlto.porta("riquadroWorkshop") }
    }

    private func leggiTipo() {
        guard !tipoMano else { return }
        let d = desc.trimmingCharacters(in: .whitespacesAndNewlines)
        let nuovo = d.count > 3 ? CapisciApp.capisci(d).tipo : ""
        if nuovo != tipo { withAnimation(.easeOut(duration: 0.15)) { tipo = nuovo } }
    }

    private func toccaTipo(_ k: String) {
        Suoni.tocco()
        if tipoMano && tipo == k { tipoMano = false; tipo = ""; leggiTipo(); return }
        tipoMano = true
        withAnimation(.easeOut(duration: 0.15)) { tipo = k }
    }

    private func detta() {
        Suoni.tocco()
        if daTab { daTab = false; tabTesto = VistaApp.tabInizio }      // la dettatura della tab finisce qui, senza creare
        if dettatura.attivo { dettatura.ferma(); Suoni.pronto(); return }
        baseDettatura = desc
        tipoMano = false
        Suoni.ascolto()
        Task { await dettatura.avvia() }
    }

    /// CREA e STANOTTE: il tipo, il nome (mai uno già usato), la stima; il lavoro lungo va stanotte.
    /// 15.0 (12): `campo` false dalla tab (la frase detta lì): il campo CREA di qui e il tipo scelto col dito restano come sono.
    @discardableResult
    private func creaApp(stanotte: Bool, detta: String? = nil, campo: Bool = true) async -> ProgettoApp? {
        // 13 dic (debug): un secondo Crea mentre parte il primo non ne costruisce due (due spese)
        guard !lavoro else { dice("Un momento, Sir: sto già creando l'altra."); return nil }
        if dettatura.attivo { dettatura.ferma() }
        let d = (detta ?? desc).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !d.isEmpty else {
            dice("Cosa le costruisco, Sir? Me lo descriva qui sotto o lo detti.")
            if scrive { mostraRiquadro(campo) } else { chiede = true; scrive = true }
            return nil
        }
        let c = CapisciApp.capisci(d, scelto: campo && tipoMano ? tipo : "")
        // 30 dic: la stima e il massimo (oltre, JARVIS smette di correggere e tiene il giro migliore)
        let ti = c.tipo, costo = "stima \(dollariApp(CapisciApp.costo[ti] ?? 0.08)), massimo \(dollariApp(CapisciApp.massimo))"
        // un nome già usato non si ripete: «Lavori» c'è già → «Sito lavori»
        let usati = Set(progetti.map { $0.nome.lowercased() } + officina.automazioni.map { $0.nome.lowercased() })
        var nome = c.nome
        if usati.contains(nome.lowercased()) {
            let doppio: String = ti.lowercased() + " " + nome.lowercased()
            nome = doppio.prefix(1).uppercased() + String(doppio.dropFirst())
        }
        // 15.0 (13) · le automazioni: l'orario e i passi li capisce la funzione; JARVIS dice quando parte (come il mockup)
        if ti == "AUTOMAZIONE" {
            lavoro = true
            defer { lavoro = false }
            dice("La scrivo e la provo, Sir.")
            if scrive { scrive = false }                       // la tastiera si chiude e si vede cosa risponde
            mostraRiquadro(campo)
            let r = await officina.creaAutomazione(d, nome: nome)
            guard let nuova = r.automazione else {
                dice(r.motivo ?? "Non raggiungo il workshop, Sir: la descrizione resta qui, riprovi fra poco.", costo: r.costo > 0 ? dollariApp(r.costo) : "")
                return nil
            }
            if campo { desc = ""; tipo = ""; tipoMano = false; scrive = false }
            if let spenta = r.motivo {
                // 30 dic: una prova non passa: c'è, ma spenta, e il riquadro dice perché
                dice(spenta, costo: dollariApp(r.costo))
                Suoni.errore()
            } else if let pr = r.programma {
                dice("Fatta, Sir: per questa scrivo il programma «\(pr)» (circa \(dollariApp(CapisciApp.costo["PROGRAMMA"] ?? 0.04))); parte \(r.detta), la prima volta \(r.prima).",
                     costo: dollariApp(r.costo))
                segue = officina.progetti.first(where: { $0.nome == pr })?.id
            } else {
                dice("Fatta, Sir: parte \(r.detta), la prima volta \(r.prima).", costo: dollariApp(r.costo))
                Suoni.pronto()
            }
            if r.programma == nil { autoRiquadro = nuova.id }                    // la notifica che arriverà, le prossime volte, le prove
            return nil
        }
        let lungo = stanotte || CapisciApp.lungo(d)
        lavoro = true
        defer { lavoro = false }
        defer { mostraRiquadro(campo) }                        // partito o no, la risposta è lì
        guard let p = await officina.crea(descrizione: d, tipo: ti, nome: nome, stanotte: lungo, scelto: campo && tipoMano) else {
            dice("Non raggiungo il workshop, Sir: la descrizione resta qui, riprovi fra poco.")
            return nil
        }
        if campo { desc = ""; tipo = ""; tipoMano = false; scrive = false }
        scelta = p.id
        if lungo {
            dice(stanotte ? "Va bene, Sir: ci lavoro stanotte e alle 7 la trova pronta."
                 : "È un lavoro lungo, Sir: ci lavoro stanotte e alle 7 la trova pronta. Se la vuole subito, tocchi Ora.", costo: costo)
        } else {
            orologio = Date()
            dice("Ci lavoro, Sir: di solito un paio di minuti. Può fare altro, Le dico io quando è pronta.", costo: costo)
            segue = p.id                                       // 30 dic: i passi dal vivo, qui sotto e nell'isola quando esce
            IsolaJarvis.workshop(p)
        }
        return p
    }

    // MARK: 15.0 (12) · la scheda nella 3V (come «TAB» del mockup): CREA A VOCE e le app in costruzione con la percentuale

    static let tabInizio = "Tocchi e dica cosa le serve"

    /// Lo stato dell'app creata dalla tab (nil: nessuna).
    private var statoTabApp: String? { tabApp.flatMap { id in progetti.first { $0.id == id }?.stato } }

    private var perLaTab: MiniSezioni.Dati {
        var d = MiniSezioni.Dati()
        d.voci = progetti.filter { $0.alLavoro || $0.inAttesa }.map {
            MiniSezioni.Voce(id: $0.id, testo: $0.nome, coda: $0.inAttesa ? "stanotte" : "\($0.pctOra(orologio))%")
        }
        let sente = daTab && dettatura.attivo
        d.tasti = [MiniSezioni.Tasto(id: "crea", testo: "CREA A VOCE", acceso: sente, frasi: ["crea a voce", "crea un'app", "crea una nuova app", "nuova app"])]
        if sente {
            let t = dettatura.testo.trimmingCharacters(in: .whitespacesAndNewlines)
            d.nota = "«\(t.isEmpty ? "…" : t)»"
        } else {
            d.nota = tabTesto
        }
        return d
    }

    private func toccoTab(_ id: String) async -> String? {
        guard id == "crea" else {
            // una app in costruzione: dove è arrivata
            guard let a = progetti.first(where: { $0.id == id }) else { return nil }
            return a.inAttesa ? "Stanotte: alle 7 la trova pronta." : a.lavora != nil ? "La sistemo · \(a.passoOra)" : "In costruzione · \(a.passo)"
        }
        // di nuovo il tasto mentre ascolta: la frase è finita
        if daTab && dettatura.attivo { Task { await creaDaTab() }; return nil }
        guard !lavoro else { return "Un momento, Sir: sto già creando l'altra." }
        if dettatura.attivo { dettatura.ferma() }          // la dettatura del CREA di qui
        daTab = true
        Suoni.ascolto()
        // l'avvio non tiene occupata la scheda (come REC del Wiretap): il tasto resta libero per finire la frase
        Task {
            await dettatura.avvia(da: "scheda")
            if daTab && !dettatura.attivo {
                daTab = false
                tabTesto = dettatura.problema ?? "Il microfono non parte, Sir: riprovi."
            }
        }
        return nil
    }

    /// CREA A VOCE dalla tab: finita la frase, la crea come il CREA di qui (il tipo e il nome li capisce JARVIS).
    private func creaDaTab() async {
        guard daTab else { return }
        daTab = false
        let d = dettatura.testo.trimmingCharacters(in: .whitespacesAndNewlines)
        if dettatura.attivo { dettatura.ferma() }
        guard !d.isEmpty else { tabTesto = "Non ho sentito niente, Sir: tocchi e ripeta."; return }
        Suoni.pronto()
        tabTesto = "«\(d)»"
        if let p = await creaApp(stanotte: false, detta: d, campo: false) {
            tabApp = p.id
            tabTesto = p.inAttesa ? "È un lavoro lungo, Sir: alle 7 la trova pronta." : "Ci lavoro, Sir: la vede qui sopra."
        } else {
            tabTesto = esito.isEmpty ? "Non raggiungo il workshop, Sir: riprovi fra poco." : esito
        }
    }

    // MARK: l'elenco, diviso per tipo

    private static let gruppi: [(String, String)] = [("APP", "APP"), ("SITO", "SITI"), ("NEGOZIO", "NEGOZI"), ("PORTFOLIO", "PORTFOLIO"), ("PROGRAMMA", "PROGRAMMI")]

    private var elenco: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Self.gruppi.indices, id: \.self) { i in
                let v = progetti.filter { $0.tipo == Self.gruppi[i].0 }
                if !v.isEmpty {
                    testaGruppo(Self.gruppi[i].1, v.count)
                    ForEach(v) { a in riga(a) }
                }
            }
            if !officina.automazioni.isEmpty {
                testaGruppo("AUTOMAZIONI", officina.automazioni.count)
                ForEach(officina.automazioni) { a in rigaAutomazione(a) }
            }
        }
    }

    private func testaGruppo(_ nome: String, _ n: Int) -> some View {
        HStack(spacing: 10) {
            Text(nome).font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(2.8).foregroundStyle(tinta)
            LinearGradient(colors: [tinta.opacity(0.5), tinta.opacity(0.04)], startPoint: .leading, endPoint: .trailing).frame(height: 1)
            Text("\(n)").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(OP.c(0.55))
        }
        .padding(.top, 8).padding(.horizontal, 2)
        .accessibilityElement(children: .combine)
    }

    private func sottoDi(_ a: ProgettoApp) -> String {
        if a.inAttesa { return "pronta alle 7:00" }
        if a.alLavoro { return a.passoOra }
        if a.daProvare { return "da provare" }                 // 30 dic: scritta, mai provata
        if a.storta { return "non finita · \(a.nonPassano)" }
        if a.inErrore { return a.passo.isEmpty ? "non finita" : a.passo }
        if let o = a.online { return o.replacingOccurrences(of: "matteocosta1.github.io/", with: "online · /") }
        return a.doveScritto
    }

    private func riga(_ a: ProgettoApp) -> some View {
        let cantiere = !a.pronta, pct = a.pctOra(orologio)
        return HStack(spacing: 12) {
            SegnoApp(tipo: a.tipo).frame(width: 20, height: 20).foregroundStyle(tinta).shadow(color: tinta.opacity(0.6), radius: 3)
                .frame(width: 42, height: 42)
                .background(RadialGradient(colors: [tinta.opacity(0.16), tinta.opacity(0.02)], center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: 30))
                .clipShape(RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(tinta.opacity(0.38), style: StrokeStyle(lineWidth: 1, dash: cantiere ? [3, 3] : [])))
            VStack(alignment: .leading, spacing: 3) {
                Text(a.nome).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                Text(sottoDi(a).uppercased()).font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(0.8)
                    .foregroundStyle(a.storta && !a.alLavoro ? Color.arancioLab : Color.tenue).lineLimit(1).truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            destra(a, pct: pct)
        }
        .padding(.vertical, 11).padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [tinta.opacity(0.06), tinta.opacity(0.015)], startPoint: .leading, endPoint: .trailing))
        .overlay(alignment: .leading) {
            if a.online != nil { Capsule().fill(tinta).frame(width: 2).padding(.vertical, 10).shadow(color: tinta, radius: 5) }
        }
        .overlay(alignment: .bottom) {
            if a.alLavoro {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(tinta.opacity(0.12))
                        Rectangle().fill(tinta).frame(width: g.size.width * CGFloat(pct) / 100).shadow(color: tinta, radius: 5)
                            .animation(.timingCurve(0.2, 0.7, 0.2, 1, duration: 0.4), value: pct)
                    }
                }
                .frame(height: 2)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(a.online != nil ? tinta.opacity(0.42) : Self.bordo, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture { toccaRiga(a) }
        .modifier(ScorriElimina(attivo: !dietro) { chiediElimina(a) })         // 14 dic: lo swipe chiede se eliminarla
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(a.nome), \(sottoDi(a))")
        .accessibilityAction(named: "Elimina") { chiediElimina(a) }
    }

    @ViewBuilder private func destra(_ a: ProgettoApp, pct: Int) -> some View {
        let etichetta = Font.system(size: 10, weight: .bold, design: .monospaced)
        if a.alLavoro {
            Text("\(pct)%").font(.system(size: 15, weight: .bold, design: .monospaced)).foregroundStyle(ColoriHUD.chiaro)
                .contentTransition(.numericText(value: Double(pct)))
        } else if a.inAttesa || a.inErrore {
            pillolaRiga("ORA", "Costruisci ora \(a.nome)") { Task { await oraApp(a) } }
        } else if a.daProvare {
            pillolaRiga("PROVA", "Prova \(a.nome)") { Task { await riprova(a, correggi: false) } }      // 30 dic: GitHub era fermo
        } else if a.storta {
            Text("\(a.prove?.ok ?? 0) SU \(a.prove?.tot ?? 0)").font(etichetta).tracking(1.4).foregroundStyle(Color.arancioLab)
        } else {
            HStack(spacing: 6) {
                if a.prove?.tutte == true {                    // 30 dic: la spunta, tutte le prove passate
                    SegnoLab(si: true).stroke(tinta, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round)).frame(width: 12, height: 12)
                        .accessibilityLabel("Prove passate")
                }
                if a.online != nil { PuntoVivo(tinta: tinta, fermo: dietro || riduci) }
                Text(a.online != nil ? "ONLINE" : a.quando.uppercased()).font(etichetta).tracking(1.4).foregroundStyle(OP.c(0.7))
            }
        }
    }

    /// Il tasto a pillola in fondo a una riga (ORA, PROVA).
    private func pillolaRiga(_ testo: String, _ voce: String, _ azione: @escaping () -> Void) -> some View {
        Button { Suoni.tocco(); azione() } label: {
            Text(testo).font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(1.4).foregroundStyle(tinta)
                .padding(.vertical, 5).padding(.horizontal, 12)
                .overlay(Capsule().stroke(tinta, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(StileStark())
        .disabled(lavoro)
        .accessibilityLabel(voce)
    }

    /// 15.0 (13): come `rigaAuto` del mockup: l'orario e la prossima volta (o «spenta»), la leva a destra; toccata, JARVIS dice
    /// com'è andato l'ultimo giro.
    private func rigaAutomazione(_ a: AutomazioneApp) -> some View {
        HStack(spacing: 12) {
            SegnoApp(tipo: "AUTOMAZIONE").frame(width: 20, height: 20).foregroundStyle(tinta)
                .frame(width: 42, height: 42)
                .clipShape(RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(tinta.opacity(0.38), lineWidth: 1))
            VStack(alignment: .leading, spacing: 3) {
                Text(a.nome).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                Text(sottoAutomazione(a).uppercased())
                    .font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(0.8)
                    .foregroundStyle(a.spenta.isEmpty ? Color.tenue : Color.arancioLab).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            LevaApp(accesa: a.accesa, tinta: tinta) { Task { await leva(a) } }
        }
        .padding(.vertical, 11).padding(.horizontal, 12)
        .background(LinearGradient(colors: [tinta.opacity(0.06), tinta.opacity(0.015)], startPoint: .leading, endPoint: .trailing))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Self.bordo, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture { Suoni.tocco(); diceAutomazione(a) }
        .accessibilityAction(named: "Ultimo giro") { diceAutomazione(a) }   // la leva resta un tasto a sé per VoiceOver
    }

    /// L'orario e la prossima volta; spenta da una prova che non passa, il motivo (arancione).
    private func sottoAutomazione(_ a: AutomazioneApp) -> String {
        if !a.spenta.isEmpty { return "spenta · \(a.spenta)" }
        let quando = a.orario.isEmpty ? a.frase : a.orario
        guard a.accesa else { return quando + " · spenta" }
        return a.prossima == nil ? quando : quando + " · " + a.quando(orologio)
    }

    /// 14 dic (il signore: «si fa uno swipe e ci chiede se dobbiamo eliminare il progetto»): JARVIS chiede nel riquadro, e il riquadro
    /// sale in cima alla pagina (la riga può essere più giù, fuori dalla vista). CONFERMA per 3 secondi, poi ELIMINA, come le automazioni.
    private func chiediElimina(_ a: ProgettoApp) {
        Suoni.tocco()
        if a.alLavoro { dice("La sto \(a.inCostruzione ? "costruendo" : "sistemando"), Sir: la elimino quando ha finito."); CampoInAlto.porta("riquadroWorkshop"); return }
        let perso = a.kit || a.tipo == "NEGOZIO" ? "Codice, versioni e dati vanno persi per sempre." : "Codice e versioni vanno persi per sempre."
        dice("Elimino «\(a.nome)», Sir? \(perso)" + (a.online != nil ? " La tolgo anche da internet." : ""))
        appRiquadro = a.id
        giroElimina += 1
        eliminaSicuro = true
        let mio = giroElimina
        Task { try? await Task.sleep(for: .seconds(3)); if giroElimina == mio { eliminaSicuro = false } }
        CampoInAlto.porta("riquadroWorkshop")
    }

    /// Come `toccaElimina`: ELIMINA chiede CONFERMA per 3 secondi, CONFERMA elimina (il tasto sparisce subito: niente doppie richieste).
    private func toccaEliminaProgetto(_ p: ProgettoApp) {
        giroElimina += 1
        guard eliminaSicuro else {
            Suoni.tocco()
            eliminaSicuro = true
            let mio = giroElimina
            Task { try? await Task.sleep(for: .seconds(3)); if giroElimina == mio { eliminaSicuro = false } }
            return
        }
        eliminaSicuro = false
        appRiquadro = nil
        Task {
            if let motivo = await officina.eliminaProgetto(p) {
                Suoni.errore()
                dice(motivo.isEmpty ? "Non raggiungo il workshop, Sir: «\(p.nome)» resta." : "Non l'ho eliminata, Sir: «\(p.nome)» resta (\(motivo)).")
            } else {
                Suoni.pronto()
                if scelta == p.id { scelta = nil }
                dice("«\(p.nome)» eliminata, Sir.")
            }
        }
    }

    /// L'ultimo giro di un'automazione, scritto nel riquadro di JARVIS, col giro di prova sotto (30 dic).
    private func diceAutomazione(_ a: AutomazioneApp) {
        if !a.spenta.isEmpty {
            dice("\(a.nome) è spenta, Sir: \(a.spenta).")
        } else if let u = a.ultima {
            let esito = a.esito.isEmpty ? "fatto" : a.esito
            dice("\(a.nome), ultimo giro \(AutomazioneApp.giorno(u, orologio)): \(esito)." + (a.accesa ? " La prossima \(a.quando(orologio))." : " Ora è spenta."))
        } else {
            dice(a.accesa ? "\(a.nome) non è ancora partita, Sir: la prima volta \(a.quando(orologio))." : "\(a.nome) è spenta, Sir: la riaccende con la leva.")
        }
        autoRiquadro = a.id                                   // 15.0 (14): sotto, il tasto ELIMINA
    }

    /// La leva: accesa o spenta subito sullo schermo; se la funzione non risponde torna com'era e JARVIS lo dice.
    private func leva(_ a: AutomazioneApp) async {
        Suoni.tocco()
        orologio = Date()
        if !(await officina.accendi(a, !a.accesa)) { dice("Non raggiungo il workshop, Sir: \(a.nome) resta \(a.accesa ? "accesa" : "spenta").") }
    }

    private func toccaRiga(_ a: ProgettoApp) {
        Suoni.tocco()
        scelta = a.id
        if let s = nonPronta(a) {
            dice(s)
            if a.inCostruzione { segue = a.id }                // 30 dic: coi passi sotto la frase
            return
        }
        apri(a)
    }

    /// Com'è un progetto che non si apre ancora (in costruzione, di stanotte, non finito), come lo dice JARVIS; nil: si apre.
    private func nonPronta(_ a: ProgettoApp) -> String? {
        if a.inCostruzione { return "La sto costruendo, Sir: è al \(a.pctOra(orologio))%. Le dico io quando è pronta." }
        if a.inAttesa { return "Ci lavoro stanotte, Sir: alle 7 la trova pronta. Se la vuole subito, tocchi Ora." }
        if a.inErrore { return "Non sono riuscito a finirla, Sir: \(a.passo.isEmpty ? "il file non era completo" : a.passo). Tocchi Ora per riprovare." }
        return nil
    }

    /// 15.0 (16): i progetti nell'ordine dello schermo (divisi per tipo, come l'elenco): «la seconda» detta a voce è la seconda che vede.
    private var visibili: [ProgettoApp] { Self.gruppi.flatMap { g in progetti.filter { $0.tipo == g.0 } } }

    /// 15.0 (16): «Quale apro, Sir: Sito Bea o Regali Bea?» (al massimo tre nomi).
    private static func quale(_ verbo: String, _ lista: [ProgettoApp]) -> String {
        let nomi = lista.prefix(3).map(\.nome)
        return "Quale \(verbo), Sir: \(nomi.dropLast().joined(separator: ", ")) o \(nomi.last ?? "")?"
    }

    /// L'app della notifica toccata: appena è nell'elenco (si apre la sezione e intanto arriva l'elenco).
    private func apriDaNotifica() {
        guard let id = officina.daAprire, let a = progetti.first(where: { $0.id == id }) else { return }
        officina.daAprire = nil
        if a.siApre { scelta = a.id; apri(a) } else { toccaRiga(a) }
    }

    /// L'app pronta (o non finita: si apre lo stesso), a schermo pieno (VOCE · MODIFICA · PROVE · VERSIONI · PUBBLICA · CODICE):
    /// AppAperta.swift. `foglio`: già su quel foglio (PROVE).
    private func apri(_ a: ProgettoApp, foglio: String = "") {
        dice("")
        foglioApri = foglio
        aperta = a
    }

    // MARK: 30 dic · i lavori finiti, le prove

    /// Un lavoro finito mentre guarda: JARVIS lo dice nel riquadro, coi tasti (fuori da qui lo chiama o lo avvisa il server). Il progetto
    /// aperto lo dice la sua pagina; con un altro aperto, l'avviso in alto.
    private func finiti(_ prima: [ProgettoApp], _ ora: [ProgettoApp]) {
        for v in prima where v.alLavoro {
            guard let a = ora.first(where: { $0.id == v.id }), !a.alLavoro else { continue }
            guard !dietro else { continue }                    // non davanti: l'isola la chiude il server, che lo chiama
            IsolaJarvis.chiudiWorkshop(a.id)
            guard aperta?.id != a.id else { continue }
            let nuova = v.inCostruzione
            Task { await raccontaFine(a, nuova: nuova) }
        }
    }

    private func raccontaFine(_ a: ProgettoApp, nuova: Bool) async {
        var frase = nuova ? FrasiLab.finita(a) : ""
        // finito da pochi secondi: se no l'ha già saputo al telefono o da una notifica (era fuori), e qui si scrive e basta
        var appena = nuova && Date().timeIntervalSince(a.aggiornata ?? .distantPast) < 12
        if a.inErrore { frase = "Non sono riuscito a finire \(a.nome), Sir. Tocchi Ora per riprovare." }
        if !nuova, let e = (await officina.stato(a.id))?.esito { frase = e.frase; appena = e.appena }
        if frase.isEmpty { frase = FrasiLab.punto(a) }
        if appena { if a.inErrore || a.storta { Suoni.errore() } else { Suoni.pronto() } }
        guard aperta == nil else { if appena { PonteJarvis.avviso(frase) }; return }
        dice(frase)
        guard a.siApre else { return }
        tasti = [TastoLab(id: "APRI") { scelta = a.id; apri(a) }]
        if a.storta { tasti.append(TastoLab(id: "PROVE") { scelta = a.id; apri(a, foglio: "prove") }) }
    }

    /// PROVA e CORREGGI dalla riga o a voce: partono e il riquadro mostra i passi. Nil: partita; se no quello che ha detto JARVIS.
    @discardableResult
    private func riprova(_ a: ProgettoApp, correggi: Bool) async -> String? {
        if a.alLavoro { dice("Ci sto già lavorando, Sir."); segue = a.id; return esito }
        if correggi, let p = a.prove, p.tutte { dice("\(a.nome) è a posto, Sir: \(p.detto)."); return esito }
        lavoro = true
        defer { lavoro = false }
        scelta = a.id
        dice(correggi ? "Correggo \(a.nome), Sir." : "Provo \(a.nome), Sir.", costo: correggi ? "stima \(dollariApp(CapisciApp.ritocco))" : "")
        if let motivo = await officina.riprova(a.id, correggi: correggi) {
            dice(motivo.isEmpty ? "Non raggiungo il workshop, Sir. Riprovi fra poco." : "Non è partita, Sir: \(motivo).")
            return esito
        }
        orologio = Date()
        segue = a.id
        if let p = progetti.first(where: { $0.id == a.id }) { IsolaJarvis.workshop(p) }
        return nil
    }

    private func oraApp(_ a: ProgettoApp) async {
        lavoro = true
        defer { lavoro = false }
        scelta = a.id
        if await officina.ora(a.id) {
            orologio = Date()
            dice("Allora ci lavoro adesso, Sir. Le dico io quando è pronta.")
            segue = a.id
            if let p = progetti.first(where: { $0.id == a.id }) { IsolaJarvis.workshop(p) }
        } else {
            dice("Non raggiungo il workshop, Sir. Riprovi fra poco.")
        }
    }

    // MARK: gli ologrammi

    private var datiOlo: DatiAppOlo {
        DatiAppOlo(app: progetti, scelta: scelta, ora: orologio,
                   scegli: { id in scelta = id },
                   apri: { id in if let a = progetti.first(where: { $0.id == id }), a.siApre { apri(a) } },
                   costruisciOra: { id in if let a = progetti.first(where: { $0.id == id }) { Task { await oraApp(a) } } },
                   vediProve: { id in if let a = progetti.first(where: { $0.id == id }), a.siApre { apri(a, foglio: "prove") } })
    }

    // MARK: la regia (JARVIS vede la pagina e la usa a voce)

    /// Com'è un progetto, per JARVIS (30 dic: anche le prove).
    private func comeSta(_ a: ProgettoApp) -> String {
        if a.inCostruzione { return "in costruzione \(a.pctOra(orologio))%, \(a.passo.lowercased())" }
        if a.lavora != nil { return "la sta sistemando \(a.pctOra(orologio))%, \(a.passoOra.lowercased())" }
        if a.inAttesa { return "stanotte" }
        if a.inErrore { return "non riuscita" }
        if a.daProvare { return "scritta ma non provata" }
        if a.storta { return "non finita, \(a.prove?.detto ?? ""), non passano: \(a.nonPassano)" }
        let prove = a.prove?.tutte == true ? ", \(a.prove?.detto ?? "")" : ""
        return (a.online != nil ? "online" : "pronta") + prove
    }

    private var testoSchermo: String {
        let righe = visibili.prefix(15).map { a in                        // 15.0 (16): nell'ordine dello schermo
            "\(a.nome) (\(a.tipo.lowercased()), \(comeSta(a)))"
        }
        return Schermo.unisci("Workshop", [righe.isEmpty ? "nessun progetto" : "progetti: " + righe.joined(separator: "; "),
                                      Schermo.campo("descrizione nel campo CREA (non ancora creata)", desc),
                                      tipo.isEmpty ? nil : "tipo acceso: \(tipo.lowercased())",
                                      esito.isEmpty ? nil : "JARVIS a schermo: \(esito)",
                                      "costi del mese: \(dollariApp(officina.mese.totale))"])
    }

    private var azioniRegia: [AzioneRegia] {
        [
            azioneCrea,
            // 15.0 (16): solo col verbo («stanotte creami…», «fallo stanotte…»): prima bastava cominciare con «stanotte» e «stanotte ho
            // dormito poco» diventava un progetto da costruire alle 3
            AzioneRegia("stanotte", "crea un progetto lungo da costruire stanotte (pronto alle 7)", valore: "cosa",
                        frasi: ["stanotte crea *", "stanotte creami *", "stanotte costruisci *", "stanotte costruiscimi *", "stanotte fammi *",
                                "fallo stanotte *"]) { v in
                let d = (v["cosa"] ?? "").trimmingCharacters(in: .whitespaces)
                guard !d.isEmpty else { return .no("manca la descrizione") }
                await creaApp(stanotte: true, detta: d, campo: false)
                return .fatto(esito, battuta: { esito })
            },
            // 15.0 (16): a voce JARVIS le dice anche (prima le scriveva soltanto e taceva)
            AzioneRegia("idee", "tre idee di app prese dalle sue giornate", frasi: ["dammi delle idee", "che idee hai", "idee"]) { _ in
                hudScelto = "idee"
                await ideeJ()
                let dette = idee.isEmpty ? esito : "Tre idee dalle sue giornate, Sir: \(Battute.elenco(idee.map(\.nome))). Ne tocchi una e la scrivo qui sotto."
                return .fatto(esito + " " + idee.map { "\($0.nome): \($0.frase)" }.joined(separator: "; "), battuta: { dette })
            },
            azioneOra,
            azioneApri,
            azionePunto,
            azioneProva,
            azioneCorreggi,
            // 30 dic: la telefonata a lavoro finito, accesa e spenta anche a voce (la leva di AVVISI, la stessa di Impostazioni)
            AzioneRegia("chiama", "lo chiama al telefono quando un lavoro del Workshop è finito",
                        frasi: ["chiamami quando è pronta", "chiamami quando è pronto", "chiamami quando hai finito", "chiamami a lavoro finito"]) { _ in
                chiamata(true)
            },
            AzioneRegia("non_chiamare", "niente telefonate dal Workshop: resta la notifica",
                        frasi: ["non chiamarmi per il workshop", "non chiamarmi quando è pronta", "non chiamarmi quando è pronto", "non chiamarmi quando hai finito",
                                "non chiamarmi a lavoro finito", "niente chiamate dal workshop", "niente telefonate dal workshop"]) { _ in
                chiamata(false)
            },
        ]
    }

    private func chiamata(_ su: Bool) -> EsitoRegia {
        VociChiamate.condivise.cambia(VociChiamate.workshop, su)
        let notifiche = VociChiamate.condivise.accese[VociChiamate.workshopAvvisi] ?? true
        let frase = su ? (alLavoro ? "La chiamo quando è pronta, Sir." : "D'accordo, Sir: la chiamo a ogni lavoro finito.")
            : "Va bene, Sir: niente telefonate dal Workshop.\(notifiche ? " Le mando la notifica." : "")"
        dice(frase)
        return .fatto(frase, battuta: { frase })
    }

    /// 30 dic · «a che punto è Magazzino?», «com'è messa Mostra?».
    private var azionePunto: AzioneRegia {
        AzioneRegia("punto", "dice a che punto è un progetto e com'è andata alle prove", valore: "nome",
                    frasi: ["a che punto è *", "a che punto sei con *", "com'è messa *", "com'è messo *"]) { v in
            await attendiElenco()
            let trovati = OfficinaApp.detti(v["nome"] ?? "", fra: visibili)
            guard let a = trovati.first else { return .no("nessun progetto con quel nome") }
            orologio = Date()
            let frase = FrasiLab.punto(a, orologio)
            dice(frase)
            if a.alLavoro { segue = a.id }
            return .fatto(frase, battuta: { frase })
        }
        .solo { !OfficinaApp.detti($0, fra: visibili).isEmpty }
    }

    /// 30 dic · «prova Mostra» (gratis).
    private var azioneProva: AzioneRegia {
        AzioneRegia("prova", "riprova un progetto davvero (una macchina lo apre e lo usa)", valore: "nome",
                    frasi: ["prova *", "riprova *", "collauda *"]) { v in await riprovaAVoce(v["nome"] ?? "", correggi: false) }
        .solo { !OfficinaApp.detti($0, fra: visibili.filter { $0.siApre }).isEmpty }
    }

    /// 30 dic · «correggi Mostra» (circa 0,03 $).
    private var azioneCorreggi: AzioneRegia {
        AzioneRegia("correggi", "corregge quello che non passa le prove in un progetto", valore: "nome",
                    frasi: ["correggi *", "sistema *", "aggiusta *"]) { v in await riprovaAVoce(v["nome"] ?? "", correggi: true) }
        .solo { !OfficinaApp.detti($0, fra: visibili.filter { $0.siApre }).isEmpty }
    }

    /// Il progetto detto si prova o si corregge; con più progetti con quelle parole chiede quale.
    private func riprovaAVoce(_ nome: String, correggi: Bool) async -> EsitoRegia {
        await attendiElenco()
        let trovati = OfficinaApp.detti(nome, fra: visibili.filter { $0.siApre })
        guard let a = trovati.first else { return .no("nessun progetto finito con quel nome") }
        if trovati.count > 1 {
            let domanda = Self.quale(correggi ? "correggo" : "provo", trovati)
            dice(domanda)
            return .no("più progetti con quelle parole: \(trovati.map(\.nome).joined(separator: ", ")); chiedigli quale", battuta: { domanda })
        }
        let no = await riprova(a, correggi: correggi)
        let frase = no ?? (correggi ? "Correggo \(a.nome), Sir." : "Provo \(a.nome), Sir.")
        return .fatto(frase, battuta: { frase })
    }

    /// 15.0 (16): detta a voce, come dalla tab (`campo` falso): quello che c'è scritto nel campo CREA e il tipo scelto col dito
    /// restano. «Crea stanotte …» va a stanotte; «costruisci ora Lavori» è «Ora» (qui sotto), non un progetto nuovo chiamato «ora
    /// Lavori»; «crea ora un sito …» resta una creazione (una costruzione costa: mai per una frase capita male)
    private var azioneCrea: AzioneRegia {
        AzioneRegia("crea", "crea un'app, un sito, un negozio, un portfolio o un programma dalla descrizione", valore: "cosa",
                    frasi: ["crea *", "creami *", "costruisci *", "costruiscimi *"]) { v in
            let detta = v["cosa"] ?? ""
            // «costruisci ora la prima», «costruisci ora il negozio» con un negozio in attesa: è «Ora» (qui sotto)
            if let primo = detta.split(separator: " ").first?.lowercased(), ["ora", "adesso", "subito"].contains(primo),
               !OfficinaApp.detti(String(detta.drop { $0 != " " }), fra: daCostruire).isEmpty {
                return .no("è «Ora» per un progetto che c'è già")
            }
            guard let r = Self.descrizione(detta) else {
                return .no("manca la descrizione, o non è una creazione («costruisci ora …» è per un progetto che c'è già)")
            }
            await creaApp(stanotte: r.notte, detta: r.testo, campo: false)
            return .fatto(esito, battuta: { esito })
        }
    }

    /// 15.0 (16): «costruisci ora …», «fallo ora …»: il progetto si sceglie come in «apri» (nome intero, posizione sullo schermo, parole
    /// del nome); con più progetti JARVIS chiede quale: una costruzione costa, mai quella sbagliata.
    private var azioneOra: AzioneRegia {
        AzioneRegia("ora", "costruisce subito un progetto di stanotte (o non finito)", valore: "nome", frasi: ["costruisci ora *", "fallo ora *"]) { v in
            await attendiElenco()
            let trovati = OfficinaApp.detti(v["nome"] ?? "", fra: daCostruire)
            guard let a = trovati.first else { return .no("nessun progetto in attesa con quel nome") }
            if trovati.count > 1 {
                let domanda = Self.quale("costruisco", trovati)
                dice(domanda)
                return .no("più progetti in attesa con quelle parole: \(trovati.map(\.nome).joined(separator: ", ")); chiedigli quale", battuta: { domanda })
            }
            await oraApp(a)
            return .fatto(esito, battuta: { esito })
        }
        .solo { !OfficinaApp.detti($0, fra: daCostruire).isEmpty }
    }

    /// 15.0 (16) (il signore, 13 dic: «SI»): «apri Lavori», «aprimi il progetto Rinomina foto», «apri la seconda»: il progetto si apre
    /// come col dito (non pronto: JARVIS dice a che punto è). È sua solo col nome o la posizione di un progetto: «apri il meteo» resta
    /// la sezione Meteo.
    private var azioneApri: AzioneRegia {
        AzioneRegia("apri", "apre un progetto a schermo pieno (non pronto: dice a che punto è)", valore: "nome", frasi: ["apri *", "aprimi *"]) { v in
            await attendiElenco()
            let trovati = OfficinaApp.detti(v["nome"] ?? "", fra: visibili)
            guard let a = trovati.first else { return .no("nessun progetto con quel nome") }
            if trovati.count > 1 {
                let domanda = Self.quale("apro", trovati)
                dice(domanda)
                return .no("più progetti con quelle parole: \(trovati.map(\.nome).joined(separator: ", ")); chiedigli quale", battuta: { domanda })
            }
            scelta = a.id
            if let s = nonPronta(a) {
                dice(s)
                return .fatto("\(a.nome): \(s)", battuta: { s })
            }
            if Regia.condivisa.davantiNome != "Workshop" { Regia.condivisa.porta("Workshop") }   // dietro o nella tab: prima davanti
            apri(a)
            return .fatto("\(a.nome) aperta a schermo pieno", battuta: { Battute.appAperta(a.nome) })
        }
        .solo { !OfficinaApp.detti($0, fra: visibili).isEmpty }
    }

    /// 15.0 (16): la descrizione detta dopo «crea» e se va stanotte («crea stanotte un sito…»). Nil: vuota, o non è una creazione
    /// («costruisci ora Lavori» è «Ora» di un progetto che c'è già; «crea ora un sito…» sì).
    private static func descrizione(_ detta: String) -> (testo: String, notte: Bool)? {
        var p = detta.split(separator: " ").map(String.init)
        guard let primo = p.first?.lowercased() else { return nil }
        let articoli: Set<String> = ["un", "una", "uno", "il", "lo", "la", "l", "i", "gli", "le", "dei", "degli", "delle"]
        var notte = false
        if primo == "stanotte" {
            notte = true
            p.removeFirst()
        } else if ["ora", "adesso", "subito"].contains(primo) {
            guard p.count > 1, articoli.contains(p[1].lowercased()) else { return nil }
            p.removeFirst()
        }
        // «la prima», «l'ultima»: una posizione, non una descrizione (magari una delle idee: decide il cervello)
        if Regia.ordinale(p.joined(separator: " ")) != nil { return nil }
        while let f = p.first, articoli.contains(f.lowercased()) { p.removeFirst() }
        let d = p.joined(separator: " ").trimmingCharacters(in: .whitespaces)
        guard !d.isEmpty else { return nil }
        return (testo: d, notte: notte)
    }

    /// Il Workshop appena aperto dal cervello (o dopo l'avvio) può non avere ancora l'elenco: lo si aspetta (al massimo 3 secondi).
    private func attendiElenco() async {
        var giri = 0
        while !officina.caricato, giri < 30 {
            try? await Task.sleep(for: .milliseconds(100))
            giri += 1
        }
    }

    /// I progetti che «Ora» può costruire (di stanotte o non finiti), nell'ordine dello schermo.
    private var daCostruire: [ProgettoApp] { visibili.filter { $0.inAttesa || $0.inErrore } }
}

// MARK: - I pezzi dell'HUD

/// Le staffe agli angoli dei riquadri STATO · IDEE · COSTI (in alto a destra e in basso a sinistra, come il mockup).
private struct StaffeHUD: View {
    let tinta: Color
    var body: some View {
        Canvas { gc, size in
            var p = Path()
            let w = size.width, h = size.height, l: CGFloat = 8
            p.move(to: CGPoint(x: w - 5 - l, y: 4.75)); p.addLine(to: CGPoint(x: w - 4.75, y: 4.75)); p.addLine(to: CGPoint(x: w - 4.75, y: 5 + l))
            p.move(to: CGPoint(x: 5 + l, y: h - 4.75)); p.addLine(to: CGPoint(x: 4.75, y: h - 4.75)); p.addLine(to: CGPoint(x: 4.75, y: h - 5 - l))
            gc.stroke(p, with: .color(tinta.opacity(0.85)), lineWidth: 1.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Il lampo del tocco: una banda di luce scende nel riquadro (0,32 s), come `.hud3 button.lampo::after`.
private struct ScansioneHUD: View {
    let colpo: Int
    let tinta: Color
    @State private var y: CGFloat = -1.1
    var body: some View {
        GeometryReader { g in
            LinearGradient(colors: [.clear, tinta.opacity(0.22), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: g.size.height * 0.4)
                .offset(y: g.size.height * 0.4 * y)
        }
        .allowsHitTesting(false)
        .onChange(of: colpo) { _, _ in
            var senza = Transaction()
            senza.disablesAnimations = true
            withTransaction(senza) { y = -1.1 }
            withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.32)) { y = 2.6 }
        }
        .accessibilityHidden(true)
    }
}

/// STATO: l'anello della percentuale e, mentre costruisce, la tacca che gira.
private struct IconaStatoHUD: View {
    let pct: Int
    let lavora: Bool
    let ferma: Bool
    var no = false                    // 30 dic: qualcosa non è finito: l'arco arancione
    var body: some View {
        ZStack {
            Circle().stroke(Color.ciano.opacity(0.2), lineWidth: 2).padding(3)
            Circle().trim(from: 0, to: CGFloat(pct) / 100).stroke(no ? Color.arancioLab : Color.ciano, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90)).padding(3)
                .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.45), value: pct)
            if lavora {
                TimelineView(.animation(minimumInterval: nil, paused: ferma)) { t in
                    Canvas { gc, size in
                        let k = size.width / 24
                        var p = Path()
                        p.move(to: CGPoint(x: 12 * k, y: 1.6 * k)); p.addLine(to: CGPoint(x: 12 * k, y: 4.2 * k))
                        gc.stroke(p, with: .color(Color.ciano), style: StrokeStyle(lineWidth: 1.6 * k, lineCap: .round))
                    }
                    .rotationEffect(.degrees(t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.4) / 1.4 * 360))
                }
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: lavora)
    }
}

/// IDEE: la scintilla che respira (2,4 s) e la piccola accanto.
private struct IconaIdeeHUD: View {
    let ferma: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: ferma)) { t in
            let f = (1 - cos(t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.4) / 2.4 * 2 * .pi)) / 2
            Canvas { gc, size in
                let k = size.width / 24
                func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
                func stella(_ v: [(CGFloat, CGFloat)]) -> Path {
                    var q = Path(); q.move(to: p(v[0].0, v[0].1)); for (x, y) in v.dropFirst() { q.addLine(to: p(x, y)) }; q.closeSubpath(); return q
                }
                let stile = StrokeStyle(lineWidth: 1.6 * k, lineCap: .round, lineJoin: .round)
                let s = 0.9 + 0.16 * f
                var g = gc
                g.translateBy(x: 12 * k, y: 12 * k); g.scaleBy(x: s, y: s); g.translateBy(x: -12 * k, y: -12 * k)
                g.opacity = 0.55 + 0.45 * f
                g.stroke(stella([(12, 3.5), (13.9, 8.6), (19, 10.5), (13.9, 12.4), (12, 17.5), (10.1, 12.4), (5, 10.5), (10.1, 8.6)]), with: .foreground, style: stile)
                var piccola = gc
                piccola.opacity = 0.7
                piccola.stroke(stella([(18.5, 16.5), (19.2, 18.3), (21, 19), (19.2, 19.7), (18.5, 21.5), (17.8, 19.7), (16, 19), (17.8, 18.3)]), with: .foreground, style: stile)
            }
        }
    }
}

/// COSTI: la base e quattro barre.
private struct IconaCostiHUD: View {
    var body: some View {
        Canvas { gc, size in
            let k = size.width / 24
            let stile = StrokeStyle(lineWidth: 1.6 * k, lineCap: .round)
            var base = Path(); base.move(to: CGPoint(x: 4 * k, y: 19.5 * k)); base.addLine(to: CGPoint(x: 20 * k, y: 19.5 * k))
            var tenue = gc
            tenue.opacity = 0.35
            tenue.stroke(base, with: .foreground, style: stile)
            var barre = Path()
            for (x, h) in [(7.0, 5.0), (11, 8), (15, 3), (19, 10)] as [(CGFloat, CGFloat)] {
                barre.move(to: CGPoint(x: x * k, y: 19.5 * k)); barre.addLine(to: CGPoint(x: x * k, y: (19.5 - h) * k))
            }
            gc.stroke(barre, with: .foreground, style: stile)
        }
    }
}

/// Il punto che respira delle app online (1,6 s).
private struct PuntoVivo: View {
    let tinta: Color
    let fermo: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: fermo)) { t in
            let f = (1 + cos(t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6 * 2 * .pi)) / 2
            Circle().fill(tinta).frame(width: 6, height: 6).shadow(color: tinta, radius: 4).opacity(0.35 + 0.65 * f)
        }
        .frame(width: 6, height: 6)
    }
}

/// 15.0 (13) · la leva delle automazioni, come `.leva` del mockup: 40 × 24, bordo ciano e pallino pieno che si accende quando è accesa.
struct LevaApp: View {
    let accesa: Bool
    let tinta: Color
    let tocca: () -> Void

    var body: some View {
        Button(action: tocca) {
            ZStack(alignment: .leading) {
                Capsule().fill(tinta.opacity(0.03))
                Capsule().stroke(accesa ? tinta : Color.ciano.opacity(0.22), lineWidth: 1)
                Circle()
                    .fill(accesa ? tinta : Color.clear)
                    .overlay(Circle().stroke(accesa ? tinta : Color.tenue, lineWidth: 1.5))
                    .frame(width: 14, height: 14)
                    .shadow(color: accesa ? tinta : .clear, radius: 5)
                    .offset(x: accesa ? 21 : 5)
            }
            .frame(width: 40, height: 24)
            .shadow(color: accesa ? tinta.opacity(0.25) : .clear, radius: 6)
            .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.2), value: accesa)
            .frame(width: 44, height: 44)                                  // il tocco largo come vuole Apple, la leva resta 40 × 24
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accesa ? "Accesa" : "Spenta")
        .accessibilityAddTraits(accesa ? .isSelected : [])
    }
}

// MARK: - 14 dic · ELIMINA un progetto con lo swipe (il signore: «si fa uno swipe e ci chiede se dobbiamo eliminare il progetto»)

/// La riga trascinata verso sinistra scopre ELIMINA (bordo rosso e cestino, come CONFERMA); lasciata oltre la soglia torna al suo
/// posto e JARVIS chiede nel riquadro. Conta solo il trascinamento orizzontale: in verticale la pagina scorre come sempre.
/// 31 dic (il robot, iOS 27): un colpo svelto in su o in giù cominciato su una riga, o appena sopra, non faceva scorrere la pagina. Se il dito passa
/// i 18 punti in un fotogramma solo, il trascinamento di SwiftUI parte insieme allo scorrimento e iOS annulla quest'ultimo. Lì lo swipe è quello di
/// iOS (`SwipeSinistra`) e comincia solo se il dito va di lato: in verticale non parte mai e la pagina è libera. Su iOS 18 (il suo) non succede, provato
/// con gli stessi colpi: resta com'era.
private struct ScorriElimina: ViewModifier {
    let attivo: Bool
    let chiedi: () -> Void
    /// Fino a iOS 18 · 14 dic (debug): il trascinamento in uno stato di gesto, non in @State: se lo scorrimento della pagina prende il dito a metà,
    /// iOS annulla il gesto senza chiamare `onEnded` e la riga restava spostata con ELIMINA scoperto. Così torna da sola al suo posto.
    @GestureState(resetTransaction: Transaction(animation: ScorriElimina.ritorno)) private var tiro = Tiro()
    /// Dopo iOS 18: di quanto è spostata la riga.
    @State private var spostata: CGFloat = 0
    private static let soglia: CGFloat = 76
    private static let ritorno: Animation = .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.3)
    private static let rosso = Color(red: 1, green: 107 / 255, blue: 107 / 255)          // #ff6b6b

    private struct Tiro {
        var dx: CGFloat = 0
        var orizzontale: Bool?
    }

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            scoperta(content, spostata)
                .gesture(SwipeSinistra(attivo: attivo) { x in
                    spostata = Self.elastico(x)
                    #if DEBUG && targetEnvironment(simulator)
                    RegistaTocco.posto("riga", spostata)
                    #endif
                } fine: { s in
                    // lasciata oltre la soglia, ancora di lato: chiede. La riga torna al suo posto, anche se iOS interrompe lo swipe
                    if let s, s.x <= -Self.soglia, abs(s.x) > abs(s.y) { chiedi() }
                    withAnimation(Self.ritorno) { spostata = 0 }
                })
        } else {
            scoperta(content, tiro.dx)
                .simultaneousGesture(trascina, including: attivo ? .all : .subviews)
        }
    }

    private func scoperta(_ content: Content, _ dx: CGFloat) -> some View {
        content
            .offset(x: dx)
            .background(alignment: .trailing) {
                if dx < -1 { zona(dx) }
            }
    }

    /// Oltre la soglia, elastico.
    private static func elastico(_ x: CGFloat) -> CGFloat {
        let t = min(0, x)
        return t < -soglia ? -soglia - (-t - soglia) * 0.25 : t
    }

    private func zona(_ dx: CGFloat) -> some View {
        let largo = max(0, -dx - 6), oltre = -dx >= Self.soglia
        return ZStack {
            RoundedRectangle(cornerRadius: 14).fill(Self.rosso.opacity(oltre ? 0.12 : 0.05))
            RoundedRectangle(cornerRadius: 14).stroke(Self.rosso.opacity(oltre ? 0.75 : 0.35), lineWidth: 1)
            VStack(spacing: 3) {
                Image(systemName: "trash").font(.system(size: 14, weight: .semibold))
                Text("ELIMINA").font(.system(size: 8, weight: .bold, design: .monospaced)).tracking(1.2)
            }
            .foregroundStyle(Self.rosso.opacity(oltre ? 1 : 0.6))
            .fixedSize()
            .opacity(largo > 46 ? 1 : 0)
        }
        .frame(width: largo)
        .accessibilityHidden(true)
    }

    private var trascina: some Gesture {
        DragGesture(minimumDistance: 18)
            .updating($tiro) { v, s, _ in
                let x = v.translation.width, y = v.translation.height
                if s.orizzontale == nil { s.orizzontale = x < 0 && abs(x) > abs(y) * 2 }
                guard s.orizzontale == true else { return }
                s.dx = Self.elastico(x)
            }
            .onEnded { v in
                // lasciato oltre la soglia, ancora di lato: chiede (la riga torna da sola al suo posto)
                let x = v.translation.width, y = v.translation.height
                if x <= -Self.soglia, abs(x) > abs(y) { chiedi() }
            }
    }
}

/// Lo swipe verso sinistra di una riga dentro una pagina che scorre. `muove`: di quanto il dito è a sinistra di dove si è appoggiato; `fine`: alzato,
/// lo spostamento intero (nil se iOS l'ha interrotto).
@available(iOS 18.0, *)
private struct SwipeSinistra: UIGestureRecognizerRepresentable {
    let attivo: Bool
    let muove: (CGFloat) -> Void
    let fine: (CGPoint?) -> Void

    func makeUIGestureRecognizer(context: Context) -> DitoSinistra { DitoSinistra() }
    func updateUIGestureRecognizer(_ g: DitoSinistra, context: Context) {
        if g.isEnabled != attivo { g.isEnabled = attivo }
    }
    func handleUIGestureRecognizerAction(_ g: DitoSinistra, context: Context) {
        let s = g.spostamento(da: g.partenza, in: nil)
        switch g.state {
        case .began, .changed: muove(s.x)
        case .ended: fine(s)
        case .cancelled, .failed: fine(nil)
        default: break
        }
    }
}

/// Comincia solo se il dito va a sinistra, almeno il doppio di quanto va in su o in giù (contato da dove si è appoggiato: vedi `direzione` in
/// GestoFasce). Con gli altri gesti convive, come prima.
private final class DitoSinistra: UIPanGestureRecognizer, UIGestureRecognizerDelegate {
    private(set) var partenza = CGPoint.zero
    private var appoggiato = false

    init() {
        super.init(target: nil, action: nil)
        maximumNumberOfTouches = 1
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if !appoggiato, let t = touches.first { appoggiato = true; partenza = t.location(in: nil) }       // conta il primo dito
        super.touchesBegan(touches, with: event)
    }
    override func reset() {
        super.reset()
        appoggiato = false
    }

    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        let d = direzione(da: partenza, in: nil)
        return d.x < 0 && abs(d.x) > abs(d.y) * 2
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith altro: UIGestureRecognizer) -> Bool { true }
}
