#if DEBUG && targetEnvironment(simulator)
import Foundation

// Scritto da tools/tocco/workshop/racconta.mjs: la pagina Workshop del polso in ogni momento di un lavoro, con le risposte vere di jarvis-app. Solo per il banco.
nonisolated enum DatiPolso {
    static let testo = ##"""
{"nome":"codice","app":[{"id":"magazzino","nome":"Magazzino","tipo":"APP","descrizione":"un'app per i lotti in magazzino, con pezzi, prezzo e il totale in euro","stato":"costruzione","pct":30,"passo":"Codice","versione":0,"pubblicata":null,"online":null,"dove":"Supabase","lingua":"HTML · JS","costo":0,"creata":"@-4320","aggiornata":"@-80","fase":"codice","prove":null,"lavora":null,"inizio":"@-4280","online_ok":null,"passi":[{"t":"CAPISCO","s":"ok"},{"t":"PROGETTO","s":"ok"},{"t":"CODICE","s":"fa"},{"t":"PROVA","s":""},{"t":"PRONTA","s":""}]},{"id":"mostra","nome":"Mostra","tipo":"SITO","descrizione":"x","stato":"pronta","pct":100,"passo":"Pronta","versione":1,"pubblicata":null,"online":null,"dove":"GitHub","lingua":"HTML","costo":0.08,"creata":"@-120","aggiornata":"@-120","fase":null,"prove":null,"lavora":null,"inizio":null,"online_ok":null}]}
{"nome":"prova","app":[{"id":"magazzino","nome":"Magazzino","tipo":"APP","descrizione":"un'app per i lotti in magazzino, con pezzi, prezzo e il totale in euro","stato":"costruzione","pct":90,"passo":"Prova","versione":0,"pubblicata":null,"online":null,"dove":"Supabase","lingua":"HTML · JS","costo":0,"creata":"@-13480","aggiornata":"@-200","fase":"prova","prove":null,"lavora":null,"inizio":"@-13440","online_ok":null,"passi":[{"t":"CAPISCO","s":"ok"},{"t":"PROGETTO","s":"ok"},{"t":"CODICE","s":"ok"},{"t":"PROVA","s":"fa"},{"t":"PRONTA","s":""}]},{"id":"mostra","nome":"Mostra","tipo":"SITO","descrizione":"x","stato":"pronta","pct":100,"passo":"Pronta","versione":1,"pubblicata":null,"online":null,"dove":"GitHub","lingua":"HTML","costo":0.08,"creata":"@-120","aggiornata":"@-120","fase":null,"prove":null,"lavora":null,"inizio":null,"online_ok":null}]}
{"nome":"correggo","app":[{"id":"magazzino","nome":"Magazzino","tipo":"APP","descrizione":"un'app per i lotti in magazzino, con pezzi, prezzo e il totale in euro","stato":"costruzione","pct":93,"passo":"Correggo 1 di 3","versione":0,"pubblicata":null,"online":null,"dove":"Supabase","lingua":"HTML · JS","costo":0,"creata":"@-19480","aggiornata":"@-80","fase":"correggo","prove":{"ok":10,"tot":11,"giri":1,"secondi":19,"costo":0.0115,"elenco":[{"n":"Somma due lotti","ok":false,"detto":"dopo AGGIUNGI il totale dice 50 invece di 70"}]},"lavora":null,"inizio":"@-19440","online_ok":null,"passi":[{"t":"CAPISCO","s":"ok"},{"t":"PROGETTO","s":"ok"},{"t":"CORREGGO","s":"fa"},{"t":"10 SU 11","s":"no"},{"t":"PRONTA","s":""}]},{"id":"mostra","nome":"Mostra","tipo":"SITO","descrizione":"x","stato":"pronta","pct":100,"passo":"Pronta","versione":1,"pubblicata":null,"online":null,"dove":"GitHub","lingua":"HTML","costo":0.08,"creata":"@-120","aggiornata":"@-120","fase":null,"prove":null,"lavora":null,"inizio":null,"online_ok":null}]}
{"nome":"modifica","app":[{"id":"magazzino","nome":"Magazzino","tipo":"APP","descrizione":"un'app per i lotti in magazzino, con pezzi, prezzo e il totale in euro","stato":"pronta","pct":100,"passo":"Pronta","versione":1,"pubblicata":null,"online":null,"dove":"Supabase","lingua":"HTML · JS","costo":0.015606,"creata":"@-45680","aggiornata":"@-4680","fase":"pronta","prove":{"ok":11,"tot":11,"giri":1,"secondi":11,"costo":0,"elenco":[]},"lavora":{"cosa":"modifica","fase":"codice","passo":"Codice","pct":35,"corsa":"c9ebacc9-c2e7-4915-875f-94b551537c36","dal":"@-320"},"inizio":"@-45640","online_ok":null,"passi":[{"t":"CAPISCO","s":"ok"},{"t":"CODICE","s":"fa"},{"t":"PROVA","s":""},{"t":"PRONTA","s":""}]},{"id":"mostra","nome":"Mostra","tipo":"SITO","descrizione":"x","stato":"pronta","pct":100,"passo":"Pronta","versione":1,"pubblicata":null,"online":null,"dove":"GitHub","lingua":"HTML","costo":0.08,"creata":"@-120","aggiornata":"@-120","fase":null,"prove":null,"lavora":null,"inizio":null,"online_ok":null}]}
{"nome":"correggi","app":[{"id":"listino","nome":"Listino","tipo":"SITO","descrizione":"un sito col listino delle serigrafie","stato":"parziale","pct":100,"passo":"Non finita · 8 su 11","versione":1,"pubblicata":null,"online":null,"dove":"GitHub","lingua":"HTML · JS","costo":0.013961999999999999,"creata":"@-40960","aggiornata":"@-11560","fase":"nonfinita","prove":{"ok":8,"tot":11,"giri":2,"secondi":29,"costo":0.014,"motivo":"lo stesso errore è tornato","elenco":[{"n":"SCHERMO","ok":false,"detto":"sul telefono «Contatti» esce dallo schermo"},{"n":"TOCCO","ok":false,"detto":"«Contatti» non si tocca: è fuori dallo schermo"},{"n":"Somma due lotti","ok":false,"detto":"dopo AGGIUNGI il totale dice 50 invece di 70"}]},"lavora":{"cosa":"correggi","fase":"correggo","passo":"Correggo 1 di 3","pct":93,"corsa":"b6ccd15f-94e5-4d8f-8637-e972c2cc144d","dal":"@-120","prove":{"ok":8,"tot":11,"giri":1,"secondi":11,"costo":0,"elenco":[{"n":"SCHERMO","ok":false,"detto":"sul telefono «Contatti» esce dallo schermo"},{"n":"TOCCO","ok":false,"detto":"«Contatti» non si tocca: è fuori dallo schermo"},{"n":"Somma due lotti","ok":false,"detto":"dopo AGGIUNGI il totale dice 50 invece di 70"}]}},"inizio":"@-40920","online_ok":null,"passi":[{"t":"8 SU 11","s":"no"},{"t":"CORREGGO","s":"fa"},{"t":"PRONTA","s":""}]},{"id":"mostra","nome":"Mostra","tipo":"SITO","descrizione":"x","stato":"pronta","pct":100,"passo":"Pronta","versione":1,"pubblicata":null,"online":null,"dove":"GitHub","lingua":"HTML","costo":0.08,"creata":"@-120","aggiornata":"@-120","fase":null,"prove":null,"lavora":null,"inizio":null,"online_ok":null}]}
{"nome":"tutte","app":[{"id":"listino","nome":"Listino","tipo":"SITO","descrizione":"un sito col listino delle serigrafie","stato":"parziale","pct":100,"passo":"Non finita · 8 su 11","versione":2,"pubblicata":null,"online":null,"dove":"GitHub","lingua":"HTML · JS","costo":0.017162,"creata":"@-51240","aggiornata":"@-240","fase":"nonfinita","prove":{"ok":8,"tot":11,"giri":2,"secondi":21,"costo":0.0032,"motivo":"lo stesso errore è tornato","elenco":[{"n":"SCHERMO","ok":false,"detto":"sul telefono «Contatti» esce dallo schermo"},{"n":"TOCCO","ok":false,"detto":"«Contatti» non si tocca: è fuori dallo schermo"},{"n":"Somma due lotti","ok":false,"detto":"dopo AGGIUNGI il totale dice 50 invece di 70"}]},"lavora":null,"inizio":"@-51200","online_ok":null},{"id":"vetrina","nome":"Vetrina","tipo":"SITO","descrizione":"una vetrina per le tele","stato":"parziale","pct":100,"passo":"Da provare","versione":1,"pubblicata":null,"online":null,"dove":"GitHub","lingua":"HTML · JS","costo":0.010839999999999999,"creata":"@-13320","aggiornata":"@-160","fase":"daprovare","prove":{"ok":0,"tot":0,"giri":0,"secondi":13,"costo":0.0108,"manca":["mail","orari"],"motivo":"la chiave di GitHub non vede jarvis-programmi","elenco":[]},"lavora":null,"inizio":"@-13320","online_ok":null},{"id":"gestionale","nome":"Gestionale","tipo":"NEGOZIO","descrizione":"un gestionale per i clienti","stato":"notte","pct":0,"passo":"Stanotte","versione":0,"pubblicata":null,"online":null,"dove":"Supabase","lingua":"HTML · JS","costo":0,"creata":"@-120","aggiornata":"@-120","fase":null,"prove":null,"lavora":null,"inizio":null,"online_ok":null},{"id":"magazzino","nome":"Magazzino","tipo":"APP","descrizione":"un'app per i lotti in magazzino, con pezzi, prezzo e il totale in euro","stato":"pronta","pct":100,"passo":"Pronta","versione":1,"pubblicata":null,"online":null,"dove":"Supabase","lingua":"HTML · JS","costo":0.015606,"creata":"@-29840","aggiornata":"@-240","fase":"pronta","prove":{"ok":11,"tot":11,"giri":2,"secondi":30,"costo":0.0156,"elenco":[]},"lavora":null,"inizio":"@-29800","online_ok":null},{"id":"mostra","nome":"Mostra","tipo":"SITO","descrizione":"x","stato":"pronta","pct":100,"passo":"Pronta","versione":1,"pubblicata":null,"online":"matteocosta1.github.io/mostra","dove":"GitHub","lingua":"HTML","costo":0.08,"creata":"@-120","aggiornata":"@-120","fase":null,"prove":null,"lavora":null,"inizio":null,"online_ok":null}]}
{"nome":"errore","app":[{"id":"magazzino","nome":"Magazzino","tipo":"APP","descrizione":"un'app per i lotti in magazzino, con pezzi, prezzo e il totale in euro","stato":"errore","pct":0,"passo":"si è interrotta a metà","versione":1,"pubblicata":null,"online":null,"dove":"Supabase","lingua":"HTML · JS","costo":0.015606,"creata":"@-29840","aggiornata":"@-240","fase":null,"prove":null,"lavora":null,"inizio":"@-29800","online_ok":null},{"id":"mostra","nome":"Mostra","tipo":"SITO","descrizione":"x","stato":"pronta","pct":100,"passo":"Pronta","versione":1,"pubblicata":null,"online":null,"dove":"GitHub","lingua":"HTML","costo":0.08,"creata":"@-120","aggiornata":"@-120","fase":null,"prove":null,"lavora":null,"inizio":null,"online_ok":null}]}
"""##
}

/// Con POLSO_LAB ogni richiesta dell'orologio finisce qui: a jarvis-app il momento scelto, a tutte le altre niente (non esce una richiesta vera).
nonisolated final class FintoPolso: URLProtocol, @unchecked Sendable {
    private static let serratura = NSLock()
    nonisolated(unsafe) private static var riga = "{}"
    nonisolated(unsafe) private static var quante = 0
    static let momenti: [(nome: String, riga: String)] = DatiPolso.testo.split(separator: "\n").compactMap { r in
        guard let o = (try? JSONSerialization.jsonObject(with: Data(r.utf8))) as? [String: Any], let n = o["nome"] as? String else { return nil }
        return (nome: n, riga: String(r))
    }
    static func metti(_ nome: String) { serratura.lock(); riga = momenti.first { $0.nome == nome }?.riga ?? "{}"; serratura.unlock() }
    static func chieste() -> Int { serratura.lock(); defer { serratura.unlock() }; return quante }

    /// Le date «@millesimi» diventano vere, da adesso.
    private static func adesso() -> String {
        serratura.lock()
        let t = riga
        quante += 1
        serratura.unlock()
        guard let re = try? NSRegularExpression(pattern: "@(-?[0-9]+)") else { return t }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let n = NSMutableString(string: t)
        for m in re.matches(in: t, range: NSRange(location: 0, length: n.length)).reversed() {
            let ms = Double(n.substring(with: m.range(at: 1))) ?? 0
            n.replaceCharacters(in: m.range, with: f.string(from: Date().addingTimeInterval(ms / 1000)))
        }
        return n as String
    }

    override class func canInit(with request: URLRequest) -> Bool { request.url?.scheme?.hasPrefix("http") == true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let sua: Bool = request.url?.path.hasSuffix("/jarvis-app") == true
        let d = Data((sua ? Self.adesso() : "{}").utf8)
        guard let u = request.url, let h = HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]) else { return }
        client?.urlProtocol(self, didReceive: h, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: d)
        client?.urlProtocolDidFinishLoading(self)
    }
}
#endif
