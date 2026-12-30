import Foundation
import SwiftUI

func prove(_ d: [(String, Bool, String)], giri: Int = 1, manca: [String] = []) -> [String: Any] {
    ["ok": d.filter(\.1).count, "tot": d.count, "giri": giri, "secondi": 41, "costo": 0.11, "manca": manca, "elenco": d.map { ["n": $0.0, "ok": $0.1, "detto": $0.2] as [String: Any] }]
}
let nomi = ["APERTURA", "SCHERMO", "TOCCO", "RETE", "CONTATTI", "MEMORIA", "PESO", "AGGIUNTA", "TOTALE", "MODIFICA", "ELIMINA", "RICERCA"]
let tutte = prove(nomi.map { ($0, true, "") })
let male = prove(nomi.map { ($0, $0 != "SCHERMO" && $0 != "TOTALE", $0 == "SCHERMO" ? "il menu esce dallo schermo a destra" : $0 == "TOTALE" ? "TOTALE dice 15 invece di 50" : "") })
let iso = ISO8601DateFormatter()
func fa(_ s: Double) -> String { iso.string(from: Date().addingTimeInterval(-s)) }
func app(_ nome: String, _ tipo: String, _ stato: String, fase: String = "", passo: String = "", pct: Int = 100, prove p: Any? = nil, lavora: [String: Any]? = nil, online: String? = nil, fa s: Double = 90000, voci: Int = 3) -> ProgettoApp {
    var d: [String: Any] = ["id": nome.lowercased(), "nome": nome, "tipo": tipo, "stato": stato, "fase": fase, "passo": passo, "pct": pct, "versione": stato == "costruzione" ? 0 : 2, "aggiornata": fa(s), "creata": fa(s), "voci": voci, "dove": "Supabase", "lingua": "HTML · JS"]
    if let p { d["prove"] = p }; if let lavora { d["lavora"] = lavora }; if let online { d["online"] = online }
    return ProgettoApp(d)
}
let altre = [app("Lavori", "APP", "pronta", fase: "pronta", prove: tutte), app("Meteo", "APP", "pronta", fase: "pronta", prove: tutte), app("Denim", "SITO", "pronta", fase: "pronta", prove: tutte, online: "matteocosta1.github.io/denim"),
             app("Regali", "NEGOZIO", "pronta"), app("King", "PORTFOLIO", "parziale", fase: "nonfinita", prove: male), app("Rinomina", "PROGRAMMA", "pronta", fase: "pronta", prove: tutte)]

func disegna(_ file: String, _ k: Int, _ A: [ProgettoApp], scelta: String? = nil, tocca: Int? = nil, W: Double = 362, H: Double = 300, piccolo: Bool = false, secondi: Double = 6) {
    let P = ProveApp(), M = ManoOlo(); var foglio = Foglio()
    var aperte: [String] = []
    let D = DatiAppOlo(app: A, scelta: scelta, ora: Date(), scegli: { _ in }, apri: { aperte.append("apre \($0)") }, costruisciOra: { aperte.append("ora \($0)") }, vediProve: { aperte.append("prove \($0)") })
    var t = 0.0
    while t < secondi {                                       // i fotogrammi prima, a 60 al secondo: gli strati scendono come dal vero
        t += 1.0 / 60; foglio = Foglio()
        var gc = GraphicsContext(foglio)
        MotoreOlo.fotogramma(&gc, CGSize(width: W, height: H), t, M, aiuto: nil) { g, w, h in P.disegna(k, &g, w, h, t, M, D, piccolo: piccolo) }
        if let id = tocca, M.scelta == nil, t > secondi - 1.5 { M.scelta = id; M.sceltaT = t }
    }
    let svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(Int(W * 2))\" height=\"\(Int(H * 2))\" viewBox=\"0 0 \(W) \(H)\" style=\"background:#03080c;isolation:isolate\"><defs>\(foglio.defs)</defs>\(foglio.svg)</svg>"
    try! svg.write(toFile: "\(CommandLine.arguments[1])/\(file).svg", atomically: true, encoding: .utf8)
    // il tocco sullo strato PROVA già scelto apre le prove; quanto ci mette a disegnare
    if k == 1, let z = M.zone.first(where: { $0.id == 103 }) { M.scelta = 103; let e = M.tocca(CGPoint(x: z.x, y: z.y)); print(file, "· secondo tocco su PROVA:", e, aperte) }
    let inizio = Date(); for _ in 0..<60 { let f = Foglio(); var gc = GraphicsContext(f); P.disegna(k, &gc, W, H, t, M, D, piccolo: piccolo) }
    print(file, "· zone", M.zone.count, "· numeri guasti", Path.guasti, "·", String(format: "%.2f ms a fotogramma (col testo SVG)", Date().timeIntervalSince(inizio) / 60 * 1000))
}
disegna("fucina-codice", 1, [app("Magazzino", "APP", "costruzione", fase: "codice", passo: "Codice", pct: 30, fa: 34)] + altre)
disegna("fucina-prova", 1, [app("Magazzino", "APP", "costruzione", fase: "prova", passo: "Prova", pct: 90, fa: 8)] + altre)
disegna("fucina-correggo", 1, [app("Magazzino", "APP", "costruzione", fase: "correggo", passo: "Correggo 1 di 3", pct: 93, prove: male, fa: 8)] + altre)
disegna("fucina-pronta", 1, altre, scelta: "lavori")
disegna("fucina-nonfinita", 1, altre, scelta: "king", tocca: 103)
disegna("fucina-daprovare", 1, [app("Scorte", "APP", "parziale", fase: "daprovare", passo: "Da provare", prove: ["ok": 0, "tot": 0, "giri": 0, "motivo": "GitHub non è partito", "elenco": []] as [String: Any])] + altre, scelta: "scorte")
disegna("fucina-notte", 1, [app("Gestionale", "APP", "notte", passo: "", pct: 0)] + altre)
disegna("fucina-modifica", 1, [app("Lavori", "APP", "pronta", fase: "pronta", prove: tutte, lavora: ["cosa": "modifica", "fase": "codice", "passo": "Codice", "pct": 35, "dal": fa(18)])] + altre.dropFirst())
disegna("orbita", 0, altre, tocca: 1003)
disegna("esploso", 2, altre, scelta: "king", tocca: 1)
disegna("esploso-pronta", 2, altre, scelta: "denim")
disegna("polso-fucina", 1, [app("Magazzino", "APP", "costruzione", fase: "correggo", passo: "Correggo 1 di 3", pct: 93, prove: male, fa: 8)] + altre, W: 46, H: 46, piccolo: true)
disegna("polso-orbita", 0, altre, W: 46, H: 46, piccolo: true)
