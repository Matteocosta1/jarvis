import Foundation
import SwiftUI

// MARK: - APP · IL MODELLO CONDIVISO (15.0 (12), 12 dic 2026, pezzo 5)
// Il progetto (una riga di jarvis_app) e la bacchetta: li usano la sezione App dell'iPhone (SezioneApp.swift), i tre ologrammi
// (OlogrammiApp.swift) e la sezione App dell'orologio (AppOrologio.swift). Spostati qui da SezioneApp.swift, uguali.

extension Color {
    /// 30 dic · l'arancione di quello che non passa (#ff9f0a), lo stesso ovunque: elenco, ologrammi, isola, orologio.
    static let arancioLab = Color(red: 1, green: 159 / 255, blue: 10 / 255)
}

// MARK: 30 dic · il laboratorio: quello che dicono le prove (una macchina di GitHub apre l'app e la usa davvero; funzione jarvis-app)

/// Una prova: il nome («SCHERMO», «Somma due pezzi»), passata o no, e cosa non va («il menu esce dallo schermo a destra»).
nonisolated struct ProvaFatta: Equatable, Identifiable {
    var id: String { nome }
    let nome: String
    let ok: Bool
    let detto: String
}

/// Com'è andato un giro di prove: di una versione, o di un'automazione prima di accenderla.
nonisolated struct EsitoProve: Equatable {
    var ok: Int
    var tot: Int
    var giri: Int
    var secondi: Int
    var costo: Double
    /// Quello che JARVIS non ha inventato e gli manca («mail», «telefono»).
    var manca: [String]
    /// Perché si è fermato («lo stesso errore è tornato», «GitHub non è partito»).
    var motivo: String
    var elenco: [ProvaFatta]
    /// Automazioni: la notifica (o la telefonata) che arriverà.
    var notifica: String

    /// Nil: mai provata (le costruite prima del 30 dic).
    init?(_ d: Any?) {
        guard let d = d as? [String: Any] else { return nil }
        func n(_ k: String) -> Double { (d[k] as? NSNumber)?.doubleValue ?? 0 }
        ok = Int(n("ok")); tot = Int(n("tot")); giri = Int(n("giri")); secondi = Int(n("secondi")); costo = n("costo")
        manca = d["manca"] as? [String] ?? []
        motivo = d["motivo"] as? String ?? ""
        notifica = d["notifica"] as? String ?? ""
        elenco = (d["elenco"] as? [[String: Any]] ?? []).compactMap { e -> ProvaFatta? in
            guard let nome = e["n"] as? String, !nome.isEmpty else { return nil }
            return ProvaFatta(nome: nome, ok: e["ok"] as? Bool ?? false, detto: e["detto"] as? String ?? "")
        }
    }

    var tutte: Bool { tot > 0 && ok == tot }
    var no: [ProvaFatta] { elenco.filter { !$0.ok } }
    /// Una casella per prova (la FUCINA): passata o no. L'elenco porta solo quelle che non passano: vanno in fondo.
    var caselle: [Bool] {
        if elenco.count == tot { return elenco.map(\.ok) }
        return Array(repeating: true, count: max(0, ok)) + Array(repeating: false, count: max(0, tot - ok))
    }
    /// «10 prove su 12», «1 prova su 3».
    var detto: String { "\(ok) \(ok == 1 ? "prova" : "prove") su \(tot)" }
}

/// Un passo di un lavoro, scritto dal server uguale per tutti (sezione, foglio, isola, orologio): «CODICE», «10 SU 12»; stato: ok (fatto),
/// fa (adesso), no (con prove non passate), vuoto (da fare).
nonisolated struct PassoLavoro: Equatable, Identifiable {
    let id: Int
    let testo: String
    let stato: String

    /// I passi di un lavoro appena partito: il primo acceso.
    static func primi(_ nomi: [String]) -> [PassoLavoro] {
        nomi.enumerated().map { PassoLavoro(id: $0.offset, testo: $0.element, stato: $0.offset == 0 ? "fa" : "") }
    }

    static func lista(_ d: Any?) -> [PassoLavoro] {
        (d as? [[String: Any]] ?? []).enumerated().map { PassoLavoro(id: $0.offset, testo: $0.element["t"] as? String ?? "", stato: $0.element["s"] as? String ?? "") }
    }
}

/// Un lavoro su un progetto che c'è già: una modifica, una riprova, una correzione.
nonisolated struct LavoroInCorso: Equatable {
    let cosa: String             // modifica, riprova, correggi
    let fase: String             // capisco, codice, prova, correggo
    let passo: String
    let pct: Int
    let dal: Date?
    let prove: EsitoProve?

    /// Appena partito da qui, prima che il server lo racconti.
    init(cosa: String, fase: String, passo: String, pct: Int) {
        self.cosa = cosa
        self.fase = fase
        self.passo = passo
        self.pct = pct
        dal = Date()
        prove = nil
    }

    init?(_ d: Any?) {
        guard let d = d as? [String: Any], let c = d["cosa"] as? String else { return nil }
        cosa = c
        fase = d["fase"] as? String ?? ""
        passo = d["passo"] as? String ?? ""
        pct = (d["pct"] as? NSNumber)?.intValue ?? 0
        dal = ProgettoApp.data(d["dal"] as? String)
        prove = EsitoProve(d["prove"])
    }
}

/// Un progetto della sezione App (una riga di jarvis_app).
nonisolated struct ProgettoApp: Identifiable, Equatable {
    let id: String
    var nome: String
    var tipo: String            // APP, SITO, NEGOZIO, PORTFOLIO, PROGRAMMA
    var descrizione: String
    var stato: String           // costruzione, notte, pronta, parziale (30 dic: non finita o da provare, si apre lo stesso), errore
    var pct: Int
    var passo: String
    var versione: Int
    var online: String?
    var pubblicataVersione: Int?     // la versione messa online (GitHub Pages)
    var dove: String
    var lingua: String
    var costo: Double
    var creata: Date?
    var aggiornata: Date?
    /// 15.0 (16) (debug): quante voci hanno i suoi dati (gli elementi delle liste: funzione voci() di Postgres), per l'ESPLOSO.
    var voci: Int
    /// 30 dic · il laboratorio: a che punto è (capisco, codice, prova, correggo, pronta, nonfinita, daprovare), com'è andata alle prove, il
    /// lavoro in corso su una versione che c'è già, i passi da disegnare, la pagina online riletta e uguale.
    var fase: String
    var prove: EsitoProve?
    var lavora: LavoroInCorso?
    var passi: [PassoLavoro]
    var onlineControllata: Bool

    init(_ d: [String: Any]) {
        id = d["id"] as? String ?? ""
        nome = d["nome"] as? String ?? ""
        tipo = (d["tipo"] as? String ?? "APP").uppercased()
        descrizione = d["descrizione"] as? String ?? ""
        stato = d["stato"] as? String ?? "pronta"
        pct = (d["pct"] as? NSNumber)?.intValue ?? 0
        passo = d["passo"] as? String ?? ""
        versione = (d["versione"] as? NSNumber)?.intValue ?? 0
        let o = (d["online"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        online = o.isEmpty ? nil : o
        pubblicataVersione = (d["pubblicata"] as? NSNumber)?.intValue
        dove = d["dove"] as? String ?? ""
        lingua = d["lingua"] as? String ?? ""
        costo = (d["costo"] as? NSNumber)?.doubleValue ?? 0
        creata = ProgettoApp.data(d["creata"] as? String)
        aggiornata = ProgettoApp.data(d["aggiornata"] as? String)
        voci = (d["voci"] as? NSNumber)?.intValue ?? 0
        fase = d["fase"] as? String ?? ""
        prove = EsitoProve(d["prove"])
        lavora = LavoroInCorso(d["lavora"])
        passi = PassoLavoro.lista(d["passi"])
        onlineControllata = ProgettoApp.data(d["online_ok"] as? String) != nil
    }

    var inCostruzione: Bool { stato == "costruzione" }
    var inAttesa: Bool { stato == "notte" }
    var inErrore: Bool { stato == "errore" }
    var pronta: Bool { stato == "pronta" }
    /// 30 dic: ha una versione e si apre, ma qualcosa non passa le prove (NON FINITA) o non si è potuta provare (DA PROVARE).
    var storta: Bool { stato == "parziale" }
    var daProvare: Bool { storta && (prove?.tot ?? 0) == 0 }
    var siApre: Bool { pronta || storta }
    /// JARVIS ci sta lavorando: la costruisce, la cambia, la riprova o la corregge.
    var alLavoro: Bool { inCostruzione || lavora != nil }
    /// Lo strumento col kit di JARVIS (i colori di JARVIS, i dati salvati da JARVIS).
    var kit: Bool { tipo == "APP" }

    /// La percentuale a schermo: quella del server; durante «Codice» (la chiamata al modello, circa un minuto, senza passi intermedi)
    /// sale col tempo da 30 a 88, poi «Prova» 90, le correzioni e «Pronta» 100. Anche per una modifica (30 dic), da 35 a 86.
    func pctOra(_ ora: Date = Date()) -> Int {
        if let l = lavora {
            guard l.fase == "codice", let da = l.dal else { return l.pct }
            return max(l.pct, 35 + Int((51 * min(1, max(0, ora.timeIntervalSince(da) / 40))).rounded()))
        }
        guard inCostruzione else { return siApre ? 100 : 0 }
        guard passo == "Codice", let da = aggiornata else { return pct }
        let f = min(1, max(0, ora.timeIntervalSince(da) / 60))
        return max(pct, 30 + Int((58 * f).rounded()))
    }

    /// Il passo da scrivere: «Codice», «Correggo 1 di 3»; di una versione che c'è già, quello della modifica in corso.
    var passoOra: String { lavora?.passo ?? passo }
    /// La fase di adesso (anche di una modifica): sulla FUCINA e nel riquadro.
    var faseOra: String { lavora?.fase ?? fase }
    /// Le prove da mostrare adesso: mentre corregge quelle del giro appena fatto.
    var proveOra: EsitoProve? { alLavoro ? (lavora == nil ? prove : lavora?.prove) : prove }

    /// Quando è stata toccata l'ultima volta: «oggi», «ieri», «mar», «5 dic».
    var quando: String {
        guard let d = aggiornata ?? creata else { return "" }
        let cal = Calendar.current
        if cal.isDateInToday(d) { return "oggi" }
        if cal.isDateInYesterday(d) { return "ieri" }
        if let giorni = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: Date())).day, giorni < 7 {
            return ["dom", "lun", "mar", "mer", "gio", "ven", "sab"][max(0, min(6, cal.component(.weekday, from: d) - 1))]
        }
        let mesi = ["gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic"]
        return "\(cal.component(.day, from: d)) \(mesi[max(0, min(11, cal.component(.month, from: d) - 1))])"
    }

    /// Dove stanno codice e dati («Supabase · mostra», «GitHub», «Archivio»).
    var doveScritto: String { kit || tipo == "NEGOZIO" ? "\(dove) · \(id)" : dove }

    /// Le date della funzione («2026-12-12T11:10:13.243054+00:00»): i decimali dei secondi via, poi ISO 8601.
    static func data(_ s: String?) -> Date? {
        guard let s, !s.isEmpty else { return nil }
        let senza = s.replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression)
        return ISO8601DateFormatter().date(from: senza)
    }
}

/// L'icona del Workshop (SVG 24×24, tratto 1,6, punte tonde), stesso tratto delle altre icone in alto. 15.0 (16) (il signore, 13 dic,
/// scelta fra 30 proposte: «crei app, crei siti, crei automazioni»): CODICE, le graffe { } con la stella a quattro punte in mezzo.
/// Il nome resta IconaBacchetta (e la chiave "bacchetta"): la usano dock, avvio, testata, pila e orologio.
struct IconaBacchetta: View {
    var body: some View {
        Canvas { gc, size in
            let k = min(size.width, size.height) / 24
            let dx = (size.width - 24 * k) / 2, dy = (size.height - 24 * k) / 2
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: dx + x * k, y: dy + y * k) }
            var d = Path()
            // la graffa sinistra
            d.move(to: p(7.6, 3.8))
            d.addCurve(to: p(5.1, 6.2), control1: p(5.7, 3.8), control2: p(5.1, 4.7))
            d.addLine(to: p(5.1, 9.1))
            d.addCurve(to: p(3, 12), control1: p(5.1, 10.3), control2: p(4.3, 11.3))
            d.addCurve(to: p(5.1, 14.9), control1: p(4.3, 12.7), control2: p(5.1, 13.7))
            d.addLine(to: p(5.1, 17.8))
            d.addCurve(to: p(7.6, 20.2), control1: p(5.1, 19.3), control2: p(5.7, 20.2))
            // la graffa destra (la stessa, specchiata)
            d.move(to: p(16.4, 3.8))
            d.addCurve(to: p(18.9, 6.2), control1: p(18.3, 3.8), control2: p(18.9, 4.7))
            d.addLine(to: p(18.9, 9.1))
            d.addCurve(to: p(21, 12), control1: p(18.9, 10.3), control2: p(19.7, 11.3))
            d.addCurve(to: p(18.9, 14.9), control1: p(19.7, 12.7), control2: p(18.9, 13.7))
            d.addLine(to: p(18.9, 17.8))
            d.addCurve(to: p(16.4, 20.2), control1: p(18.9, 19.3), control2: p(18.3, 20.2))
            // la stella a quattro punte, lati curvi
            d.move(to: p(12, 8.4))
            d.addCurve(to: p(15.6, 12), control1: p(12.43, 10.49), control2: p(13.51, 11.57))
            d.addCurve(to: p(12, 15.6), control1: p(13.51, 12.43), control2: p(12.43, 13.51))
            d.addCurve(to: p(8.4, 12), control1: p(11.57, 13.51), control2: p(10.49, 12.43))
            d.addCurve(to: p(12, 8.4), control1: p(10.49, 11.57), control2: p(11.57, 10.49))
            d.closeSubpath()
            gc.stroke(d, with: .foreground, style: StrokeStyle(lineWidth: 1.6 * k, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}
