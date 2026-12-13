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

/// La bacchetta del mockup (SVG 24×24, tratto 1,6, punte tonde), stesso tratto delle altre icone in alto. 15.0 (16) (il signore, 13 dic:
/// «la bacchetta ci stava, ma falla più bella»): il bastone pieno con la fascia in punta, la stella a quattro punte, una scintilla e un punto.
struct IconaBacchetta: View {
    var body: some View {
        Canvas { gc, size in
            let k = min(size.width, size.height) / 24
            let dx = (size.width - 24 * k) / 2, dy = (size.height - 24 * k) / 2
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: dx + x * k, y: dy + y * k) }
            var d = Path()
            // il bastone (M3.4 18.9 12.8 9.5l1.7 1.7-9.4 9.4z) e la fascia in punta
            d.move(to: p(3.4, 18.9)); d.addLine(to: p(12.8, 9.5)); d.addLine(to: p(14.5, 11.2)); d.addLine(to: p(5.1, 20.6)); d.closeSubpath()
            d.move(to: p(11, 11.3)); d.addLine(to: p(12.7, 13))
            // la stella a quattro punte, lati curvi
            d.move(to: p(17, 3.4))
            d.addCurve(to: p(20.6, 7), control1: p(17.4, 5.5), control2: p(18.5, 6.6))
            d.addCurve(to: p(17, 10.6), control1: p(18.5, 7.4), control2: p(17.4, 8.5))
            d.addCurve(to: p(13.4, 7), control1: p(16.6, 8.5), control2: p(15.5, 7.4))
            d.addCurve(to: p(17, 3.4), control1: p(15.5, 6.6), control2: p(16.6, 5.5))
            d.closeSubpath()
            // la scintilla e il punto
            d.move(to: p(20.6, 12.2)); d.addLine(to: p(20.6, 14.8))
            d.move(to: p(19.3, 13.5)); d.addLine(to: p(21.9, 13.5))
            d.addEllipse(in: CGRect(x: dx + 10.1 * k, y: dy + 4.1 * k, width: 1 * k, height: 1 * k))
            gc.stroke(d, with: .foreground, style: StrokeStyle(lineWidth: 1.6 * k, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}
