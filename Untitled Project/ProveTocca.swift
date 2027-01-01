#if DEBUG && os(iOS)
import Foundation
import QuartzCore
import SwiftUI
import UIKit

// MARK: - 1 gen 2027 · OGNI TASTO DI OGNI SEZIONE, E LA SCIMMIA FRA LE SEZIONI (solo ramo claude/tocco-dopo)
// Il signore: «cerca conflitti ed errori, nuovamente sui comandi touch provando con macchine virtuali e robot, conflitti fra comandi vocali ed interazioni fra sezioni».
// · `tocca-1…4`: ogni sezione coi dati finti del cervello (FintoCervello), ogni tasto toccato col dito: fa qualcosa? l'app resta ferma? si resta in una sezione giusta?
// · `scimmia-N`: comandi a voce e gesti uno sull'altro, anche a metà delle animazioni; poi, a riposo, lo schermo deve essere coerente e «chiudi tutto» deve riportare a casa.

/// Quanti suoni e vibrazioni ha chiesto l'app (Suoni e Aptica del ramo del robot): un tasto che non fa niente non ne chiede.
enum Rumori { static var quanti = 0 }

/// La funzione `jarvis`, finta: le letture delle schede con dati inventati. Il resto (chat, voce) resta senza rete, come nelle altre prove.
nonisolated final class FintoCervello: URLProtocol, @unchecked Sendable {
    private static let serratura = NSLock()
    nonisolated(unsafe) private static var via: Set<Int> = []
    nonisolated(unsafe) private(set) static var chieste: [String] = []
    nonisolated(unsafe) private static var partito = false

    static func parti() {
        serratura.lock()
        defer { serratura.unlock() }
        guard !partito else { return }
        partito = true
        _ = URLProtocol.registerClass(FintoCervello.self)
    }
    static func azzera() { serratura.lock(); via = []; chieste = []; serratura.unlock() }

    override class func canInit(with request: URLRequest) -> Bool { request.url?.path.hasSuffix("/functions/v1/jarvis") == true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        var dati = request.httpBody ?? Data()
        if dati.isEmpty, let s = request.httpBodyStream {
            s.open()
            var b = [UInt8](repeating: 0, count: 65_536)
            while true { let n = s.read(&b, maxLength: b.count); if n <= 0 { break }; dati.append(contentsOf: b.prefix(n)) }
            s.close()
        }
        let corpo = (try? JSONSerialization.jsonObject(with: dati)) as? [String: Any] ?? [:]
        Thread.sleep(forTimeInterval: 0.05)
        guard let r = Self.rispondi(corpo), let u = request.url, let d = try? JSONSerialization.data(withJSONObject: r),
              let h = HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost))
            return
        }
        client?.urlProtocol(self, didReceive: h, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: d)
        client?.urlProtocolDidFinishLoading(self)
    }

    private static func giorno(_ fa: Int) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date().addingTimeInterval(Double(-fa) * 86_400))
    }
    private static func voci(_ da: Int, _ testi: [String]) -> [[String: Any]] {
        testi.enumerated().map { ["id": da + $0.offset, "testo": $0.element] as [String: Any] }.filter { !via.contains(($0["id"] as? Int) ?? 0) }
    }

    /// Nil: non è una lettura delle schede (la chat, la voce): senza rete, come sempre nel banco.
    private static func rispondi(_ c: [String: Any]) -> [String: Any]? {
        serratura.lock()
        defer { serratura.unlock() }
        chieste.append(c.keys.sorted().joined(separator: "+"))
        func c_(_ k: String) -> Bool { c[k] != nil }
        for k in ["ricordo_elimina", "ricordo_fatto", "memoria_dimentica_id", "bea_elimina", "bea_fatto"] {
            if let n = (c[k] as? NSNumber)?.intValue { via.insert(n); return ["ok": true] }
        }
        if let n = (c["ricordo_ripristina"] as? NSNumber)?.intValue { via.remove(n); return ["ok": true] }
        if c_("ricordi") {
            let luoghi: [(String, Double, Double)] = [("Magazzino di prova", 45.47, 9.18), ("Sala prove", 45.45, 9.21), ("Casa di prova", 45.48, 9.2)]
            var posti: [[String: Any]] = []
            for (k, p) in luoghi.enumerated() {
                let riga: [String: Any] = ["id": 21 + k, "tipo": "posto", "testo": p.0, "lat": p.1, "lon": p.2, "luogo": "Via Prova \(k + 1)", "quando_leggibile": "ieri alle 18"]
                posti.append(riga)
            }
            let detti: [(String, String)] = [("oggetto", "Le chiavi sono sul mobile"), ("persona", "Anna ama i vinili"), ("idea", "Una tavola con tre colori"), ("nota", "Il codice del garage è nel cassetto")]
            var ricordi: [[String: Any]] = []
            for (k, p) in detti.enumerated() {
                var riga: [String: Any] = ["id": 31 + k, "tipo": p.0, "testo": p.1, "quando_leggibile": "lunedì"]
                if k == 1 { riga["persona"] = "Anna" }
                ricordi.append(riga)
            }
            return ["spesa": voci(1, ["latte", "uova", "pane", "pasta", "caffè"]), "spesa_comprata": voci(11, ["acqua", "burro", "mele"]),
                    "posti": posti.filter { !via.contains($0["id"] as? Int ?? 0) }, "ricordi": ricordi.filter { !via.contains($0["id"] as? Int ?? 0) }]
        }
        if c_("vitals") {
            var serie: [[String: Any]] = []
            for k in 0..<24 {
                let sonno: Double = 6.0 + Double(k % 4) * 0.5, umore: Int = 5 + k % 5, cuore: Int = 58 + k % 7
                let riga: [String: Any] = ["giorno": giorno(k), "punteggio": umore, "sonno_ore": sonno, "battito_riposo": cuore]
                serie.append(riga)
            }
            return ["serie": serie, "giorni_con_diario": 24, "andamento_umore": 0.7, "correlazione_sonno_umore": 0.4, "medie": ["umore": 7.1, "sonno_ore": 6.8, "battito_riposo": 61],
                    "pagine": (0..<4).map { ["id": 41 + $0, "giorno": giorno($0), "domanda": "Com'è andata oggi?", "risposta": "Una giornata di prova, numero \($0 + 1).", "umore": "sereno"] as [String: Any] }]
        }
        if c_("bea") {
            return ["date": [["id": 51, "testo": "Compleanno di prova", "prossima": giorno(-20), "tra_giorni": 20, "anni": 30] as [String: Any]],
                    "promesse": voci(52, ["Una cena al mare"]), "gusti": voci(53, ["Il sushi", "I fiori gialli"]), "non_piace": voci(56, ["Il freddo"]),
                    "idee": voci(57, ["Un pomeriggio al museo"]), "regali": voci(58, ["Una borsa rossa"]), "note": voci(59, ["Portare le scarpe"]), "fatte": voci(60, ["Il cinema"]),
                    "lavoro": ["collegato": true, "clienti": 12, "incassato_mese": 840, "lezioni": [["ora": "10:00", "cliente": "Anna", "tipo": "Reformer", "fatta": true] as [String: Any],
                                                                                                   ["ora": "18:30", "cliente": "Luca", "tipo": "Mat", "fatta": false]]] as [String: Any]]
        }
        if c_("bea_pensiero") { return ["testo": "Un pensiero di prova, per vedere la riga."] }
        if c_("posta_testo") {
            return ["da": "Anna Prova <anna@prova.it>", "a": "lui@prova.it", "cc": "", "oggetto": "Preventivo di prova", "data": "oggi alle 9:12",
                    "testo": (0..<14).map { "Riga \($0 + 1) di una mail di prova, abbastanza lunga da andare a capo sullo schermo del telefono." }.joined(separator: "\n\n"), "messaggio": "prova@prova.it"]
        }
        if c_("posta_priorita") {
            return ["importanti": [["id": "p1", "mittente": "Anna Prova", "oggetto": "Preventivo", "quando": "09:12", "riassunto": "Chiede conferma del preventivo.", "risposta": "Confermo, grazie.", "serve_risposta": true] as [String: Any],
                                   ["id": "p2", "mittente": "Banca di prova", "oggetto": "Estratto", "quando": "ieri", "riassunto": "L'estratto conto è pronto.", "risposta": "Nessuna risposta serve.", "serve_risposta": false]],
                    "altre": ["conteggio": 7, "nota": "pubblicità e avvisi"] as [String: Any]]
        }
        if c_("posta") {
            let chi = ["Anna Prova", "Banca di prova", "Negozio di prova", "Luca Prova", "Comune di prova", "Corriere di prova", "Marta Prova", "Studio di prova"]
            var mail: [[String: Any]] = []
            for (k, n) in chi.enumerated() {
                let quando: String = k < 3 ? "oggi 0\(8 - k):1\(k)" : "ieri 1\(k):20", letta: Bool = k > 2
                let riga: [String: Any] = ["id": "m\(k)", "da": "\(n) <p\(k)@prova.it>", "oggetto": "Oggetto di prova \(k + 1)", "data": quando, "letta": letta, "a": "lui@prova.it"]
                mail.append(riga)
            }
            return ["email": mail]
        }
        if c_("posta_rispondi") { return ["ok": true] }
        if c_("serate") {
            var serate: [[String: Any]] = []
            for (k, n) in ["Notte Uno", "Notte Due", "Notte Tre", "Notte Quattro", "Notte Cinque"].enumerated() {
                let d: String = giorno(7 * (k + 1))
                let riga: [String: Any] = ["id": "s\(k)", "nome": n, "data": d, "chiusa_il": d]
                serate.append(riga)
            }
            return ["serate": serate]
        }
        if c_("serata") {
            return ["totali": ["incasso_lordo": 8450, "incasso_netto_iva": 6926, "margine_netto_iva": 2310, "ingressi_lordo": 3900, "bar_lordo": 4550] as [String: Any],
                    "ingressi": ["biglietti_totali": 260, "contanti": 1900, "pos": 1200, "resident_advisor": 800, "biglietti_per_prezzo": [["prezzo": 15, "quantita": 180], ["prezzo": 20, "quantita": 80]]] as [String: Any],
                    "bar": ["contanti": 1850, "pos": 2700, "venduti": ["drink": 320, "birra": 140, "acqua": 90, "chupito": 60]] as [String: Any],
                    "spese": ["totale": 4616, "per_categoria": ["artisti": 2100, "staff": 1400, "affitto": 900, "stampa": 216]] as [String: Any], "note": "Dati di prova."]
        }
        if c_("github") {
            var repo: [[String: Any]] = []
            let lingue: [String] = ["Swift", "TypeScript", "HTML", "Python"]
            for (k, n) in ["prova-uno", "prova-due", "prova-tre", "prova-quattro"].enumerated() {
                let ultimo: [String: Any] = ["messaggio": "Un commit di prova", "da": "\(k + 1) ore fa", "autore": "Prova", "sha": "abc123\(k)"]
                let riga: [String: Any] = ["nome": n, "da": "\(k + 1) ore fa", "linguaggio": lingue[k], "url": "https://esempio.it/\(n)", "issue_aperte": k, "privato": k % 2 == 0, "descrizione": "Repository di prova",
                                           "ultimo_commit": ultimo]
                repo.append(riga)
            }
            guard let n = c["repo"] as? String else { return ["repository": repo] }
            return ["repository": repo.first { $0["nome"] as? String == n } ?? repo[0], "readme": "Un testo di prova.",
                    "commit": (0..<6).map { ["messaggio": "Commit di prova \($0 + 1)", "da": "\($0 + 1) ore fa", "autore": "Prova", "sha": "abc12\($0)", "url": "https://esempio.it/c\($0)"] as [String: Any] },
                    "issue": [["titolo": "Una issue di prova", "numero": 3, "da": "ieri", "url": "https://esempio.it/i3"] as [String: Any]], "pull_request": [[String: Any]](),
                    "attivita": (0..<14).map { ["giorno": giorno($0), "commit": ($0 * 7) % 5] as [String: Any] }]
        }
        if c_("pulsazione") { return ["minuti": (0..<60).map { ["i": $0, "richieste": ($0 * 13) % 9, "errori": $0 % 17 == 0 ? 1 : 0] as [String: Any] }] }
        if c_("supabase") {
            return ["progetto": ["nome": "Prova", "stato": "ACTIVE_HEALTHY"], "database_mb": "41", "righe_totali": 3200,
                    "tabelle": (0..<6).map { ["tabella": "prova_\($0)", "righe": 900 - $0 * 120, "mb": "\(6 - $0)"] as [String: Any] },
                    "funzioni": (0..<3).map { ["nome": "funzione-\($0)", "versione": 40 + $0, "stato": "ACTIVE"] as [String: Any] },
                    "storage": [["nome": "foto", "mb": "120", "file": 320] as [String: Any]], "log": ["richieste": [["quando": "10:02", "messaggio": "Errore di prova", "funzione": "funzione-0", "livello": "error"] as [String: Any]], "console": [[String: Any]]()] as [String: Any]]
        }
        if c_("memoria") { return ["memoria": (0..<5).map { ["id": 71 + $0, "fatto": "Un ricordo di prova numero \($0 + 1)", "categoria": "PROVA", "quando": "ieri"] as [String: Any] }.filter { !via.contains($0["id"] as? Int ?? 0) }] }
        if c_("consumi") {
            var modelli: [[String: Any]] = []
            for (k, m) in ["claude-opus-x", "claude-sonnet-x", "claude-haiku-x"].enumerated() {
                let riga: [String: Any] = ["modello": m, "dollari": "\(12 - k * 4)", "chiamate": 300 - k * 80, "token_in": 900_000, "token_cache": 700_000, "token_out": 80_000]
                modelli.append(riga)
            }
            return ["dollari_oggi": "0.42", "dollari_ieri": "1.10", "dollari_7_giorni": "7.85", "dollari_mese": "31.20", "chiamate_oggi": 41, "chiamate_mese": 1200, "caratteri_voce_mese": 84000, "mese": "gennaio",
                    "modelli": modelli,
                    "credito": ["impostato": true, "residuo": "168.80", "saldo_iniziale": "200", "percento": 84, "dal": "30 dicembre"] as [String: Any],
                    "voce": ["piano": "creator", "usati": 42_000, "limite": 100_000, "percento": 42, "rinnovo": "12 gennaio"] as [String: Any], "fissi": [["nome": "Abbonamento", "costo": "25", "quando": "mese"] as [String: Any]]]
        }
        if c_("archivio_link") { return ["errore": "non trovato"] }
        if c_("archivio_elimina") { return ["ok": true] }
        if c_("archivio") {
            return ["cartelle": [["nome": "occhi", "file": 12] as [String: Any], ["nome": "wiretap", "file": 3], ["nome": "documenti", "file": 5]],
                    "file": (0..<6).map { ["nome": "prova-\($0).pdf", "percorso": "documenti/prova-\($0).pdf", "cartella": "documenti", "tipo": "application/pdf", "kb": 220 + $0, "quando": "ieri", "descrizione": "Un file di prova"] as [String: Any] }]
        }
        if c_("luogo_salva") || c_("ricordo_aggiungi") || c_("bea_aggiungi") || c_("diario_cancella") || c_("jarvis_azione") { return ["ok": true, "id": 900] }
        if c_("prodotto") { return ["errore": "prodotto non trovato"] }
        if c_("edith") { return ["esito": "ok", "righe": ["Controllo di prova: tutto a posto."], "ok": true] }
        return nil
    }
}

/// Un pezzo dello schermo come lo vede iOS.
private struct Tasto {
    let tipo: Int, nome: String, acceso: Bool, rett: CGRect
    /// I numeri che cambiano da soli (l'ora, i battiti) non contano.
    var firma: String { "\(tipo)|" + nome.filter { !$0.isNumber } + "|\(Int(rett.midX / 6))|\(Int(rett.midY / 6))" }
}

private struct Sorte {
    var s: UInt64
    mutating func passo() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; return Double((s >> 33) & 0xFFFFFF) / Double(0xFFFFFF) }
    mutating func fra(_ a: Double, _ b: Double) -> Double { a + (b - a) * passo() }
    mutating func uno<T>(_ v: [T]) -> T { v[min(v.count - 1, Int(passo() * Double(v.count)))] }
}

extension RegistaTocco {
    private func censito(_ nome: String) async -> [Tasto] {
        await comanda(["censimento": nome], attesa: 60)
        let f = Self.cartella.appendingPathComponent("censimento-\(nome).json")
        defer { try? FileManager.default.removeItem(at: f) }
        guard let d = try? Data(contentsOf: f), let v = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]] else { return [] }
        return v.compactMap { e in
            guard let n = e["n"] as? String, let t = (e["t"] as? NSNumber)?.intValue, let r = (e["f"] as? [NSNumber])?.map({ $0.doubleValue }), r.count == 4 else { return nil }
            return Tasto(tipo: t, nome: n, acceso: (e["s"] as? NSNumber)?.boolValue ?? true, rett: CGRect(x: r[0], y: r[1], width: r[2], height: r[3]))
        }
    }
    private var davanti: String { ganci?.pila.voceDavanti?.sezione.nome ?? "-" }
    private func foglio() -> UIViewController? { FasciaAlta.finestra?.rootViewController?.presentedViewController }
    private func aspetta(_ massimo: Double, _ f: () -> Bool) async -> Bool {
        let t0 = CACurrentMediaTime()
        while CACurrentMediaTime() - t0 < massimo { if f() { return true }; await dormi(0.02) }
        return f()
    }
    private func taci() async {
        guard let g = ganci else { return }
        if !(await aspetta(4) { g.jarvis.fase == .attesa }) { g.jarvis.interrompi(); _ = await aspetta(3) { g.jarvis.fase == .attesa } }
    }
    /// La pagina che scorre, la più grande.
    private func pagina() -> UIScrollView? {
        guard let w = FasciaAlta.finestra else { return nil }
        var v: [UIScrollView] = []
        func cerca(_ x: UIView) {
            if x.isHidden || x.alpha < 0.05 { return }
            if let s = x as? UIScrollView, s.window != nil, s.isScrollEnabled, s.contentSize.height > s.bounds.height + 40 {
                let r = s.convert(s.bounds, to: nil)
                if r.width > 250, r.height > 260, r.minX > -20, r.maxX < 430, r.intersects(w.bounds) { v.append(s) }
            }
            for y in x.subviews { cerca(y) }
        }
        cerca(w)
        return v.max { $0.bounds.height < $1.bounds.height }
    }
    private func riapri(_ r: Reparto, giu: CGFloat) async {
        guard let g = ganci else { return }
        foglio()?.dismiss(animated: false)
        await dormi(0.15)
        await taci()
        g.chiudiSezioni()
        await dormi(0.5)
        if g.naviga.modo != .normale { await naviga(.esci) }
        if Filo.condiviso.aperta { Filo.condiviso.rimandaVia(); await dormi(0.2) }
        if Pagine.condivisa.su { Pagine.condivisa.chiudi(muto: true); await dormi(0.2) }
        await apri(r, attesa: 2.2)
        await dormi(0.5)
        if giu > 1, let s = pagina() { s.setContentOffset(CGPoint(x: 0, y: min(giu, s.contentSize.height - s.bounds.height + s.adjustedContentInset.bottom)), animated: false); await dormi(0.35) }
    }

    static let gruppiTocca: [[Reparto]] = [
        [.impostazioni, .meteo, .spesa, .costi, .briefing, .email, .messaggi],
        [.telefono, .diario, .confidente, .ricordi, .bea, .serata, .musica, .foto],
        [.app, .obiettivi, .satellite, .github, .supabase, .archivio, .edith, .vitals],
        [.sonno, .cuore, .interprete, .shazam, .wiretap, .scanner, .sentinella, .profiler, .allenatore, .occhi, .lidar],
    ]

    /// Ogni tasto in vista, schermata per schermata (fino a quattro schermate di scorrimento), toccato una volta al centro.
    func provaTocca(_ quale: Int) async {
        guard let g = ganci, let w = FasciaAlta.finestra, Self.gruppiTocca.indices.contains(quale - 1) else { return }
        FintoCervello.parti()
        FintoWorkshop.parti()
        // quelli che aprono la fotocamera di iOS (sul simulatore non c'è e l'app si ferma) e il Chiudi, già provato
        let mai = ["chiudi", "scatta", "scatta una foto", "fai una foto", "chiudi la sezione"]
        // quello che si vede in casa (icone, dock, scie) resta nell'elenco anche con una sezione sopra: sotto di lei non si tocca
        g.chiudiSezioni()
        await dormi(0.8)
        let casa: [Tasto] = await censito("casa")
        func diCasa(_ t: Tasto) -> Bool { casa.contains { $0.tipo == t.tipo && $0.nome == t.nome && abs($0.rett.midX - t.rett.midX) < 9 && abs($0.rett.midY - t.rett.midY) < 9 } }
        for r in Self.gruppiTocca[quale - 1] where !robotMuto {
            FintoCervello.azzera()
            await riapri(r, giu: 0)
            await comanda(["avvisi": 1], attesa: 40)
            await dormi(0.6)
            let nome = davanti
            await comanda(["foto": "tocca-" + r.rawValue])
            esito("tocca-sezione", ["ok": nome != "-", "reparto": r.rawValue, "davanti": nome, "chieste": FintoCervello.chieste.suffix(6).joined(separator: " ")])
            var fatti: [String: Int] = [:], contati = 0, schermata = 0
            var giu: CGFloat = 0
            while schermata < 4, !robotMuto, contati < 44 {
                let prima = await censito("tocca")
                let sopra = Set(prima.filter { $0.tipo == 9 && $0.nome.lowercased().hasPrefix("chiudi") }.map(\.nome))
                let buoni = prima.filter { t in
                    [9, 40, 75].contains(t.tipo) && t.acceso && t.rett.width > 8 && t.rett.height > 8 && t.rett.midY > 58 && t.rett.midY < w.bounds.height - 30 && t.rett.midX > 4 && t.rett.midX < w.bounds.width - 4
                        && !mai.contains(t.nome.lowercased()) && !sopra.contains(t.nome) && !diCasa(t)
                }
                for t in buoni where !robotMuto && contati < 44 {
                    let chiave = "\(t.tipo) " + (t.nome.isEmpty ? "senza nome \(Int(t.rett.midX)),\(Int(t.rett.midY + giu))" : t.nome)
                    // una riga ripetuta (Elimina, Spunta…) si prova due volte, poi basta
                    guard fatti[chiave, default: 0] < (t.nome.isEmpty ? 1 : 2) else { continue }
                    fatti[chiave, default: 0] += 1
                    contati += 1
                    let ora: [Tasto] = await censito("tocca-prima")
                    let firme = Set(ora.map(\.firma))
                    // una riga arrivata dopo sposta le altre: si tocca dov'è adesso (se non c'è più, si salta)
                    func lontano(_ x: Tasto) -> CGFloat { abs(x.rett.midX - t.rett.midX) + abs(x.rett.midY - t.rett.midY) }
                    let uguali = ora.filter { $0.tipo == t.tipo && $0.nome == t.nome && abs($0.rett.width - t.rett.width) < 30 && abs($0.rett.height - t.rett.height) < 30 }
                    guard let adesso = uguali.min(by: { lontano($0) < lontano($1) }), lontano(adesso) < 220, adesso.rett.midY > 58, adesso.rett.midY < w.bounds.height - 30 else { continue }
                    Rumori.quanti = 0
                    Self.fermoMax = 0
                    let s0 = g.pila.voci.count, chieste0 = FintoCervello.chieste.count, detti0 = g.jarvis.messaggi.count
                    let arrivato = await tocco(CGPoint(x: adesso.rett.midX, y: adesso.rett.midY))
                    await dormi(0.75)
                    let fermo = Self.fermoMax, rumori = Rumori.quanti
                    let attiva = UIApplication.shared.applicationState == .active
                    if !attiva { await comanda(["davanti": 1], attesa: 30); await dormi(0.6) }
                    let sopraTutto = foglio().map { "\(type(of: $0))".prefix(34).description }
                    let dopo = await censito("tocca-dopo"), firmeDopo = Set(dopo.map(\.firma))
                    let nuove = firmeDopo.subtracting(firme).count, tolte = firme.subtracting(firmeDopo).count
                    let chieste = FintoCervello.chieste.count - chieste0, detti = g.jarvis.messaggi.count - detti0
                    let effetto = rumori > 0 || nuove + tolte > 1 || sopraTutto != nil || davanti != nome || !attiva || chieste > 0 || detti > 0 || g.pila.voci.count != s0
                    esito("tocca", ["ok": effetto && arrivato && fermo < 0.7, "sez": r.rawValue, "tasto": String(t.nome.prefix(60)), "tipo": t.tipo, "dove": "\(Int(t.rett.minX)),\(Int(t.rett.minY)) \(Int(t.rett.width))×\(Int(t.rett.height))",
                                    "rumori": rumori, "nuove": nuove, "tolte": tolte, "foglio": sopraTutto ?? "", "davanti": davanti, "fuori": !attiva, "chieste": chieste, "detti": detti, "fermo": Int(fermo * 1000), "arrivato": arrivato])
                    if !effetto || fermo >= 0.7 { await comanda(["foto": "tocca-\(r.rawValue)-\(contati)"]) }
                    // com'era: se lo schermo è cambiato davvero si riapre la sezione, al punto di prima
                    if sopraTutto != nil || davanti != nome || !attiva || nuove + tolte > 6 || g.pila.voci.count != s0 {
                        await riapri(r, giu: giu)
                        if davanti != nome { esito("tocca-ritorno", ["ok": false, "sez": r.rawValue, "tasto": String(t.nome.prefix(60)), "davanti": davanti]); await pulito(); await riapri(r, giu: giu) }
                    }
                    scarica()
                }
                schermata += 1
                guard let s = pagina() else { break }
                let ultimo = s.contentSize.height - s.bounds.height + s.adjustedContentInset.bottom
                guard s.contentOffset.y < ultimo - 30 else { break }
                giu = min(ultimo, s.contentOffset.y + s.bounds.height * 0.62)
                s.setContentOffset(CGPoint(x: 0, y: giu), animated: false)
                await dormi(0.5)
            }
            esito("tocca-finita", ["ok": true, "sez": r.rawValue, "tasti": contati, "schermate": schermata])
            await riapri(r, giu: 0)
            g.chiudiSezioni()
            await dormi(0.7)
            scarica()
        }
    }

    // MARK: quanto pesa aprire ogni sezione

    /// Ogni sezione aperta due volte, la prima volta dopo l'avvio e poi ancora: quanto sta fermo lo schermo (il buco più lungo e la somma).
    func provaAperture() async {
        guard let g = ganci else { return }
        FintoCervello.parti()
        FintoWorkshop.parti()
        for r in Self.gruppiTocca.flatMap({ $0 }) where !robotMuto {
            var riga: [String: Any] = ["ok": true, "sez": r.rawValue]
            for giro in ["prima", "poi"] {
                FintoCervello.azzera()
                foglio()?.dismiss(animated: false)
                g.chiudiSezioni()
                await taci()
                await pulito()
                await dormi(1)
                Self.fermoMax = 0
                Self.fermoTot = 0
                let t0 = CACurrentMediaTime()
                _ = g.jarvis.comandoScritto("apri " + (["app": "il workshop", "bea": "Bea", "allenatore": "il trainer", "serata": "la serata", "email": "la posta", "foto": "le foto", "spesa": "la spesa"][r.rawValue] ?? r.rawValue))
                let su = await aspetta(4) { self.davanti != "-" }
                let ms = (CACurrentMediaTime() - t0) * 1000
                await dormi(1.6)
                riga[giro + "-max"] = Int(Self.fermoMax * 1000)
                riga[giro + "-tot"] = Int(Self.fermoTot * 1000)
                riga[giro + "-su"] = Int(ms)
                if !su { riga["ok"] = false }
            }
            esito("apertura", riga)
            await comanda(["avvisi": 1], attesa: 120)
            scarica()
        }
    }

    // MARK: cosa lavora a vuoto

    /// La casa e ogni sezione aperte e ferme: in cinque secondi senza toccare niente, quali viste si ridisegnano e quante volte.
    func provaRiposo() async {
        guard let g = ganci else { return }
        FintoCervello.parti()
        FintoWorkshop.parti()
        let tutte: [Reparto?] = [nil] + Self.gruppiTocca.flatMap({ $0 }).map { Optional($0) }
        for r in tutte where !robotMuto {
            FintoCervello.azzera()
            foglio()?.dismiss(animated: false)
            g.chiudiSezioni()
            await taci()
            await pulito()
            await dormi(1)
            Self.corpi = [:]
            if let r {
                _ = g.jarvis.comandoScritto("apri " + (["app": "il workshop", "bea": "Bea", "allenatore": "il trainer", "serata": "la serata", "email": "la posta", "foto": "le foto", "spesa": "la spesa"][r.rawValue] ?? r.rawValue))
                _ = await aspetta(4) { self.davanti != "-" }
            }
            await dormi(4)
            let apre = Self.corpi.filter { ["ContentView", "StratoSezioniVista", "CorniceScheda", "StratoFilo", "StratoPagine"].contains($0.key) }
            Self.corpi = [:]
            Self.fermoMax = 0
            await dormi(5)
            let v = Self.corpi.sorted { $0.value > $1.value }.prefix(14).map { "\($0.key)×\($0.value)" }.joined(separator: " ")
            esito("riposo", ["ok": true, "sez": r?.rawValue ?? "casa", "davanti": davanti, "apre": apre.sorted { $0.value > $1.value }.map { "\($0.key)×\($0.value)" }.joined(separator: " "),
                             "fermo": Int(Self.fermoMax * 1000), "corpi": v])
            await comanda(["avvisi": 1], attesa: 120)
            scarica()
        }
    }

    /// Tutte le sezioni aperte e lasciate dietro, JARVIS davanti: chi si ridisegna lo stesso lavora a vuoto.
    func provaRiposoDietro() async {
        guard let g = ganci else { return }
        FintoCervello.parti()
        FintoWorkshop.parti()
        g.chiudiSezioni()
        await taci()
        await pulito()
        for f in ["apri il meteo", "apri la spesa", "apri la posta", "apri i messaggi", "apri GitHub", "apri Supabase", "apri i costi", "apri il briefing", "apri la serata", "apri Bea",
                  "apri il diario", "apri i vitals", "apri il sonno", "apri il cuore", "apri il satellite", "apri i ricordi", "apri gli obiettivi", "apri il workshop", "apri l'archivio", "apri il telefono",
                  "apri la musica", "apri lo shazam", "apri il confidente", "apri Edith", "apri le impostazioni"] where !robotMuto {
            _ = g.jarvis.comandoScritto(f)
            _ = await aspetta(4) { self.davanti != "-" }
            await dormi(1.2)
        }
        await comanda(["avvisi": 1], attesa: 120)
        _ = g.jarvis.comandoScritto("torna alla home")
        _ = await aspetta(4) { self.davanti == "-" }
        await dormi(6)
        for k in 0..<2 {
            Self.corpi = [:]
            Self.fermoMax = 0
            await dormi(10)
            let v = Self.corpi.sorted { $0.value > $1.value }.prefix(20).map { "\($0.key)×\($0.value)" }.joined(separator: " ")
            esito("riposo-dietro", ["ok": true, "giro": k, "aperte": g.pila.voci.count, "davanti": davanti, "fermo": Int(Self.fermoMax * 1000), "corpi": v])
        }
        g.chiudiSezioni()
        scarica()
    }

    // MARK: aperte e chiuse al volo

    /// Le sezioni col microfono coperte da un'altra (o chiuse) in vari momenti dopo l'apertura: il microfono non deve restare loro; tornate davanti sì.
    func provaVolo() async {
        guard let g = ganci else { return }
        FintoCervello.parti()
        FintoWorkshop.parti()
        let casi: [(nome: String, frase: String, torna: Bool)] = [("Trainer", "apri il trainer", true), ("Scanner", "apri lo scanner", true),
                                                                  ("Interprete", "traduci in inglese", true), ("Profiler", "apri il profiler", false),
                                                                  ("Sentinella", "attiva la sentinella", false)]
        // prima una volta per sezione, coi permessi di iOS accettati: con l'avviso della fotocamera su, il Trainer aspetta la risposta e non ascolta
        for c in casi where !robotMuto {
            g.chiudiSezioni()
            await taci()
            await pulito()
            _ = g.jarvis.comandoScritto(c.frase)
            await dormi(1.5)
            await comanda(["avvisi": 1], attesa: 120)
            await dormi(3)
            await comanda(["avvisi": 1], attesa: 120)
            esito("volo-prima", ["ok": true, "sez": c.nome, "davanti": davanti, "microfono": MicrofonoSezioni.occupato])
        }
        for c in casi where !robotMuto {
            for attesa in [0.1, 0.5, 1.1, 1.6] {
                for modo in ["dietro", "chiusa", "sua"] {
                    FintoCervello.azzera()
                    foglio()?.dismiss(animated: false)
                    g.chiudiSezioni()
                    await taci()
                    await pulito()
                    _ = g.jarvis.comandoScritto(c.frase)
                    let su = await aspetta(4) { self.davanti != "-" }
                    segna("I", "volo \(c.nome) \(modo) \(attesa): davanti \(davanti)")
                    await dormi(attesa)
                    // «sua»: «Jarvis, apri il meteo» sentito dal microfono della sezione (OrecchioComandi)
                    if modo == "dietro" { g.jarvis.repartoRichiesto = .meteo } else if modo == "sua" { ComandiSezioni.invia(.apri(.meteo)) } else { g.chiudiSezioni() }
                    await dormi(3)
                    let suo = MicrofonoSezioni.occupato, accesa = Sentinella.condiviso.attiva
                    var riga: [String: Any] = ["ok": su && !suo && !accesa, "sez": c.nome, "attesa": attesa, "modo": modo, "microfono": suo, "sentinella": accesa,
                                               "davanti": davanti, "accese": g.accese().joined(separator: "+")]
                    if davanti != (modo == "chiusa" ? "-" : "Meteo") { riga["ok"] = false }
                    if modo != "chiusa", c.torna {
                        await taci()                                          // mentre JARVIS parla un comando scritto va al cervello
                        _ = g.jarvis.comandoScritto(c.frase)
                        await dormi(3)
                        riga["tornata"] = davanti
                        riga["ascolta"] = MicrofonoSezioni.occupato
                        if !MicrofonoSezioni.occupato || davanti != c.nome { riga["ok"] = false }
                    }
                    esito("volo", riga)
                }
            }
            await comanda(["avvisi": 1], attesa: 120)
            scarica()
        }
    }

    // MARK: DETTA e il microfono

    /// DETTA acceso col dito (CREA del Workshop e degli Obiettivi) e poi via: un'altra sezione, la sezione chiusa, un progetto aperto, anche mentre si sta
    /// ancora accendendo. Dopo, il microfono è di JARVIS.
    func provaDetta() async {
        guard let g = ganci else { return }
        FintoCervello.parti()
        FintoWorkshop.parti()
        for r in [Reparto.app, .obiettivi] where !robotMuto {
            var primo = true
            for (attesa, modo) in [(2.5, "dietro"), (0.05, "dietro"), (0.3, "dietro"), (1.6, "dietro"), (0.05, "chiusa"), (1.6, "chiusa"), (0.05, "progetto"), (1.6, "progetto")] where !robotMuto {
                await riapri(r, giu: 0)
                var tasto: Tasto?
                for _ in 0..<6 {
                    tasto = (await censito("detta")).first { $0.nome.lowercased() == "detta" && $0.rett.midY > 130 && $0.rett.midY < 740 }
                    if tasto != nil { break }
                    guard let s = pagina() else { break }
                    s.setContentOffset(CGPoint(x: 0, y: min(s.contentOffset.y + 320, s.contentSize.height - s.bounds.height + s.adjustedContentInset.bottom)), animated: false)
                    await dormi(0.4)
                }
                guard let t = tasto else { esito("detta", ["ok": false, "sez": r.rawValue, "modo": modo, "manca": true]); continue }
                await tocco(CGPoint(x: t.rett.midX, y: t.rett.midY))
                if primo { await dormi(1.5); await comanda(["avvisi": 1], attesa: 120); await dormi(1); await comanda(["avvisi": 1], attesa: 120); primo = false }
                await dormi(attesa)
                let accesa = WiretapAperto.inRegistrazione
                switch modo {
                case "dietro": g.jarvis.repartoRichiesto = .meteo
                case "chiusa": g.chiudiSezioni()
                default:
                    // aperto da solo, come dopo una notifica toccata o una telefonata: il dito non passa da FINE
                    if r == .app { OfficinaApp.condivisa.daAprire = OfficinaApp.condivisa.progetti.first(where: { $0.siApre })?.id } else { RegistroObiettivi.condiviso.daAprire = RegistroObiettivi.condiviso.obiettivi.first?.id }
                }
                await dormi(2.5)
                esito("detta", ["ok": !WiretapAperto.inRegistrazione && !UIApplication.shared.isIdleTimerDisabled, "sez": r.rawValue, "modo": modo, "attesa": attesa, "accesa": accesa,
                                "resta": WiretapAperto.inRegistrazione, "davanti": davanti, "foglio": foglio() != nil])
            }
            scarica()
        }
    }

    // MARK: comandi a raffica

    /// Due o tre comandi a pochissima distanza, anche con lo schermo fermo in mezzo: vince l'ultimo, davanti c'è la sua sezione, e dopo «chiudi» e la
    /// stessa sezione richiesta di nuovo vanno ancora.
    func provaRaffica() async {
        guard let g = ganci else { return }
        FintoCervello.parti()
        FintoWorkshop.parti()
        // per la strada che fa ogni comando a voce (`repartoRichiesto`, `chiudiChiesto`): detti davvero, il secondo lo ferma JARVIS che risponde al primo
        let nomi: [(r: Reparto?, nome: String)] = [(.meteo, "Meteo"), (.spesa, "Spesa"), (.github, "GitHub"), (.messaggi, "Messaggi"), (.app, "Workshop"),
                                                   (.sonno, "Sonno"), (.costi, "Costi"), (.diario, "Diario"), (.vitals, "Vitals"), (.ricordi, "Ricordi")]
        let via: (r: Reparto?, nome: String) = (nil, "-")
        func chiedi(_ x: (r: Reparto?, nome: String)) {
            if let r = x.r { g.jarvis.repartoRichiesto = r } else { g.jarvis.chiudiChiesto += 1 }
        }
        var giro = 0
        for blocco in [0.0, 0.12] {
            for attesa in [0.0, 0.004, 0.012, 0.03, 0.08] {
                for modo in ["due", "tre", "apri-chiudi", "chiudi-apri"] where !robotMuto {
                    giro += 1
                    foglio()?.dismiss(animated: false)
                    g.chiudiSezioni()
                    await taci()
                    await pulito()
                    let a = nomi[giro % nomi.count], b = nomi[(giro * 3 + 4) % nomi.count], c = nomi[(giro * 7 + 2) % nomi.count]
                    var fila: [(r: Reparto?, nome: String)] = []
                    switch modo {
                    case "due": fila = [a, b]
                    case "tre": fila = [a, b, c]
                    case "apri-chiudi": fila = [a, via]
                    default:
                        chiedi(a)
                        _ = await aspetta(4) { self.davanti == a.nome }
                        await dormi(0.8)
                        fila = [via, b]
                    }
                    for f in fila {
                        chiedi(f)
                        if blocco > 0 { usleep(useconds_t(blocco * 1_000_000)) }
                        if attesa > 0 { await dormi(attesa) } else { await Task.yield() }
                    }
                    await dormi(1.6)
                    let voluta = fila.last?.nome ?? "-", prima = davanti, accese = g.accese().joined(separator: "+")
                    // dopo: la stessa richiesta di nuovo, poi «chiudi»
                    let ancora = voluta == "-" ? a : (fila.last ?? a)
                    chiedi(ancora)
                    let dinuovo = await aspetta(3) { self.davanti == ancora.nome }
                    await dormi(0.7)
                    chiedi(via)
                    let chiusa = await aspetta(3) { self.davanti == "-" }
                    esito("raffica", ["ok": prima == voluta && dinuovo && chiusa, "modo": modo, "attesa": attesa, "blocco": blocco, "frasi": fila.map(\.nome).joined(separator: " · "),
                                      "voluta": voluta, "davanti": prima, "accese": accese, "dinuovo": dinuovo, "chiusa": chiusa])
                }
            }
            await comanda(["avvisi": 1], attesa: 120)
            scarica()
        }
    }

    // MARK: gli incroci a voce, nell'app vera

    private struct Incrocio { let davanti: Reparto?; let frase: String; let chi: String; let resta: String; var stato = ""; var si = false }

    /// Le frasi che una sezione rubava all'altra (tools/controlli/incroci/attese.txt), dette nell'app vera: chi le prende («app» o «cervello»), che
    /// sezione resta davanti e, dove serve, cosa mostra. `si`: c'è una proposta che aspetta un sì.
    func provaIncroci() async {
        guard let g = ganci else { return }
        FintoCervello.parti()
        FintoWorkshop.parti()
        var casi: [Incrocio] = []
        func c(_ d: Reparto?, _ f: String, _ chi: String, _ resta: String, _ stato: String = "", si: Bool = false) { casi.append(Incrocio(davanti: d, frase: f, chi: chi, resta: resta, stato: stato, si: si)) }
        c(nil, "Jarvis, apri la spesa", "app", "Spesa")
        c(.meteo, "Ok Jarvis, apri la posta", "app", "Email")
        c(.cuore, "riapri la spesa", "app", "Spesa")
        c(nil, "apri la rubrica", "app", "Telefono", "pagina Rubrica")
        c(.meteo, "apri le chiamate recenti", "app", "Telefono", "pagina Recenti")
        c(.telefono, "apri la rubrica", "app", "Telefono", "pagina Rubrica")
        c(.telefono, "vai in fondo", "app", "Telefono")
        c(.telefono, "cerca su internet le serate di sabato", "cervello", "Telefono")
        c(.meteo, "apri la mappa", "app", "Satellite")
        c(.email, "apri i documenti", "app", "Archivio")
        c(.serata, "apri gli incassi", "app", "Serata")
        c(.email, "vai in fondo", "app", "Email")
        c(.email, "mostrami i fascicoli", "app", "Email")
        c(.email, "apri la posta in arrivo", "app", "Email", "Arrivo")
        c(.email, "apri la cartella inviata", "app", "Email", "Inviata")
        c(.email, "apri la serata di sabato", "app", "Serata")
        c(.serata, "mostrami le torri", "app", "Serata")
        c(.ricordi, "vai ai posti", "app", "Ricordi", "Posti")
        c(.ricordi, "vai in fondo", "app", "Ricordi")
        c(.ricordi, "cerca su internet le serate", "cervello", "Ricordi")
        c(.satellite, "mostrami gli incassi", "cervello", "Satellite")
        c(.spesa, "togli l'audio del Mac", "cervello", "Spesa")
        c(.spesa, "manca qualcosa?", "cervello", "Spesa")
        c(.spesa, "aggiungi un evento", "cervello", "Spesa")
        c(.spesa, "aggiungi il burro", "app", "Spesa", "burro")
        c(.spesa, "apri WhatsApp", "app", "Messaggi")
        c(.spesa, "sì, mandala", "app", "Spesa", si: true)
        c(.cuore, "va bene", "app", "Cuore", si: true)
        c(.briefing, "vai", "app", "Briefing", si: true)
        c(.meteo, "spegni la sentinella", "app", "Meteo")
        c(.meteo, "chiudi la sentinella", "app", "Meteo")
        c(.github, "indietro", "app", "-")
        c(.github, "apri la prima", "app", "GitHub", "repository aperto")
        c(.supabase, "ultimi commit", "cervello", "Supabase")
        c(.supabase, "ultimi 3 giorni", "app", "Supabase")
        c(.vitals, "ultimi commit di JARVIS", "cervello", "Vitals")
        c(.allenatore, "metti in pausa la musica", "cervello", "Trainer")
        c(.profiler, "vai al meteo", "app", "Meteo")
        c(.profiler, "apri le foto", "app", "Foto")
        c(.meteo, "apri la playlist allenamento", "cervello", "Meteo")
        c(.meteo, "guidami passo passo", "cervello", "Meteo")
        c(nil, "come vado vestito stasera", "cervello", "-")
        c(nil, "come arrivo allo studio", "app", "Satellite")
        c(.meteo, "rispondi alla mail di Marco", "cervello", "Meteo")
        c(.meteo, "scrivile un messaggio d'auguri", "cervello", "Meteo")
        c(.meteo, "apri il laboratorio", "app", "Studio")
        c(.spesa, "vai in traccia", "app", "Ricordi")
        c(nil, "non ora", "app", "-")
        c(.meteo, "togli tutto", "app", "-")
        c(.spesa, "togli tutto", "app", "-")
        for x in casi where !robotMuto {
            await pulito()
            FintoCervello.azzera()
            if let r = x.davanti { await riapri(r, giu: 0) } else { foglio()?.dismiss(animated: false); g.chiudiSezioni(); await taci(); await dormi(0.8) }
            var fatta = false
            if x.si { Regia.condivisa.proposta = ("prova", Date(), { fatta = true; return "" }) }
            Self.fermoMax = 0
            let chi = await g.jarvis.provaFrase(x.frase)
            _ = await aspetta(2.5) { self.davanti == x.resta }
            await dormi(0.9)
            let attiva = UIApplication.shared.applicationState == .active
            let d = davanti, stato = Regia.condivisa.statoDi(d) ?? ""
            let ok = attiva && chi == x.chi && d == x.resta && (x.stato.isEmpty || stato.lowercased().contains(x.stato.lowercased())) && (!x.si || fatta)
            esito("incrocio", ["ok": ok, "frase": x.frase, "con": x.davanti?.rawValue ?? "-", "chi": chi, "attesa": x.chi, "davanti": d, "resta": x.resta, "attiva": attiva, "si": x.si ? (fatta ? "fatta" : "NON FATTA") : "",
                               "fermo": Int(Self.fermoMax * 1000), "stato": x.stato.isEmpty ? "" : String(stato.prefix(160))])
            if !ok { await comanda(["foto": "incrocio-" + x.frase.prefix(24).replacingOccurrences(of: " ", with: "_")]) }
            if !attiva { await comanda(["davanti": 1], attesa: 30); await dormi(0.8) }
            g.jarvis.interrompi()
            scarica()
        }
    }

    // MARK: la scimmia

    /// Comandi a voce e dita uno sull'altro, anche a metà delle animazioni. Poi si aspetta e si guarda se lo schermo è coerente.
    func provaScimmia(_ seme: Int) async {
        guard let g = ganci, let w = FasciaAlta.finestra else { return }
        FintoCervello.parti()
        FintoWorkshop.parti()
        var c = Sorte(s: UInt64(seme) &* 7919 &+ 12345)
        for _ in 0..<5 { _ = c.passo() }
        let nomi = ["il meteo", "la spesa", "la posta", "i messaggi", "il diario", "il sonno", "il cuore", "la serata", "i ricordi", "i costi", "Edith", "GitHub", "Supabase", "l'archivio", "i vitals", "il workshop", "gli obiettivi", "il satellite",
                    "Bea", "la musica", "le impostazioni", "il briefing", "il telefono"]
        let mosse = ["chiudi", "indietro", "quella di prima", "mettila da parte", "chiudi tutto", "sezioni aperte", "torna alla home", "chiudi la tab", "riapri la tab", "apri la tab bassa", "apri i cerchi", "solo il reattore", "mostra le icone", "cambia vista",
                     "scendi", "torna su", "in fondo", "passa al globo", "compatta la tab", "tab grande", "apri Perception", "chiudi i cerchi", "mandala giù"]
        let W = w.bounds.width, H = w.bounds.height
        for giro in 0..<34 where !robotMuto {
            var storia: [String] = []
            Self.fermoMax = 0
            let passi = 4 + Int(c.fra(0, 7))
            for _ in 0..<passi where !robotMuto {
                switch c.passo() {
                case ..<0.34:
                    let f = "apri " + c.uno(nomi)
                    storia.append("«\(f)»\(g.jarvis.comandoScritto(f) ? "" : "✗")")
                case ..<0.56:
                    let f = c.uno(mosse)
                    storia.append("«\(f)»\(g.jarvis.comandoScritto(f) ? "" : "✗")")
                case ..<0.66:                                                                             // dal bordo sinistro: indietro
                    let y = c.fra(200, 640)
                    storia.append("bordo-sx")
                    await dita([Self.strada(CGPoint(x: 3, y: y), CGPoint(x: c.fra(120, 330), y: y + c.fra(-20, 20)), durata: c.fra(0.08, 0.3))])
                case ..<0.72:                                                                             // dal bordo destro
                    let y = c.fra(200, 640)
                    storia.append("bordo-dx")
                    await dita([Self.strada(CGPoint(x: W - 3, y: y), CGPoint(x: c.fra(60, 270), y: y), durata: c.fra(0.08, 0.3))])
                case ..<0.8:                                                                              // dal basso
                    storia.append("dal-basso")
                    await dita([Self.strada(CGPoint(x: c.fra(60, W - 60), y: H - 24), CGPoint(x: c.fra(60, W - 60), y: c.fra(H * 0.3, H * 0.8)), durata: c.fra(0.08, 0.35))])
                case ..<0.9:                                                                              // scorrere
                    let x = c.fra(60, W - 60), su = c.passo() < 0.6
                    storia.append(su ? "scorre↑" : "scorre↓")
                    await dita([Self.strada(CGPoint(x: x, y: su ? 620 : 300), CGPoint(x: x, y: su ? 300 : 620), durata: c.fra(0.07, 0.3))])
                case ..<0.96:                                                                             // «Chiudi» col dito, dov'è di solito
                    storia.append("tocco-chiudi")
                    await tocco(CGPoint(x: W - 42, y: 76))
                default:
                    let p = CGPoint(x: c.fra(40, W - 40), y: c.fra(120, H - 120))
                    storia.append("tocco \(Int(p.x)),\(Int(p.y))")
                    await tocco(p)
                }
                await dormi(c.passo() < 0.55 ? c.fra(0.02, 0.35) : c.fra(0.35, 1.1))
            }
            // a riposo
            await dormi(0.6)
            foglio()?.dismiss(animated: false)
            await navigaFerma(per: 0.6, massimo: 6)
            await fermo(per: 0.5, massimo: 5)
            await dormi(0.5)
            let attiva = UIApplication.shared.applicationState == .active
            if !attiva { await comanda(["davanti": 1], attesa: 30); await dormi(0.8) }
            let d = davanti, v = await censito("scimmia")
            let chiudi = v.contains { $0.tipo == 9 && $0.nome.lowercased().hasPrefix("chiudi") && $0.rett.midY < 150 && $0.rett.midY > 30 && $0.rett.width > 10 }
            let modo = g.naviga.modo, sfoglia = modo == .sfoglio, inTab = Pagine.condivisa.su || Filo.condiviso.aperta
            // davanti c'è una sezione ⇔ c'è il suo Chiudi; niente resta a metà (tirata, aggancio, bordo); il palco non resta occupato
            let coerente = sfoglia || ((d != "-") == chiudi) || inTab
            let meta = modo == .tira || modo == .aggancio || modo == .bordo
            let fermoS = Self.fermoMax
            let ok = coerente && !meta && attiva && fermoS < 0.9
            if !ok { await comanda(["foto": "scimmia-\(seme)-\(giro)"]) }
            // e da qui «chiudi tutto» riporta a casa
            await taci()
            _ = g.jarvis.comandoScritto("chiudi tutto")
            let casa = await aspetta(4) { g.pila.voci.isEmpty }
            await navigaFerma(per: 0.4, massimo: 4)
            let libero = await aspetta(3) { g.naviga.modo == .normale && g.palco.dita == 0 }
            if !(casa && libero) { await comanda(["foto": "scimmia-\(seme)-\(giro)-casa"]) }
            esito("scimmia", ["ok": ok && casa && libero, "giro": giro, "davanti": d, "chiudi": chiudi, "modo": "\(modo)", "tab": inTab, "attiva": attiva, "fermo": Int(fermoS * 1000), "casa": casa, "libero": libero,
                              "voci": g.pila.voci.count, "storia": storia.joined(separator: " · ")])
            await pulito()
            scarica()
        }
    }
}
#endif
