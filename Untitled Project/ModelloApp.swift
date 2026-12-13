import Foundation
import SwiftUI

// MARK: - APP · IL MODELLO CONDIVISO (15.0 (12), 12 dic 2026, pezzo 5)
// Il progetto (una riga di jarvis_app) e la bacchetta: li usano la sezione App dell'iPhone (SezioneApp.swift), i tre ologrammi
// (OlogrammiApp.swift) e la sezione App dell'orologio (AppOrologio.swift). Spostati qui da SezioneApp.swift, uguali.

/// Un progetto della sezione App (una riga di jarvis_app).
nonisolated struct ProgettoApp: Identifiable, Equatable {
    let id: String
    var nome: String
    var tipo: String            // APP, SITO, NEGOZIO, PORTFOLIO, PROGRAMMA
    var descrizione: String
    var stato: String           // costruzione, notte, pronta, errore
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
    }

    var inCostruzione: Bool { stato == "costruzione" }
    var inAttesa: Bool { stato == "notte" }
    var inErrore: Bool { stato == "errore" }
    var pronta: Bool { stato == "pronta" }
    /// Lo strumento col kit di JARVIS (i colori di JARVIS, i dati salvati da JARVIS).
    var kit: Bool { tipo == "APP" }

    /// La percentuale a schermo: quella del server; durante «Codice» (la chiamata al modello, circa un minuto, senza passi intermedi)
    /// sale col tempo da 30 a 88, poi «Prova» 90 e «Pronta» 100.
    func pctOra(_ ora: Date = Date()) -> Int {
        guard inCostruzione else { return pronta ? 100 : 0 }
        guard passo == "Codice", let da = aggiornata else { return pct }
        let f = min(1, max(0, ora.timeIntervalSince(da) / 60))
        return max(pct, 30 + Int((58 * f).rounded()))
    }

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
