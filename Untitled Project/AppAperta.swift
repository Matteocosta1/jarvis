import Foundation
import SwiftUI
import UIKit
import WebKit

// MARK: - APP · L'APP APERTA (15.0 (11), 12 dic 2026, pezzo 3) — `#appF` del mockup MARK XV / «JARVIS App»
// A schermo pieno sopra la sezione: la riga in alto come tutte le sezioni (anello col segno del tipo, nome, «tipo · vN · kit jarvis»,
// «Chiudi»), la pagina vera che si usa con le dita (i dati li salva JARVIS: jarvis_app_dati), in basso i cinque tasti VOCE · MODIFICA ·
// VERSIONI · PUBBLICA · CODICE; ognuno apre il foglio dal basso col velo (`.giu`, `.velo-a`).
// La pagina gira in una WKWebView chiusa: niente rete (Content-Security-Policy, solo immagini), niente salvataggi del browser; i dati
// entrano come window.JARVIS_DATI e tornano con parent.postMessage({ app, dati }) → il ponte «jarvisApp» → la funzione jarvis-app.
// 15.0 (15) (strada 1): window.JARVIS (scansiona, excel, web, promemoria) → il ponte «jarvisPonte» → PonteApp.swift.

/// 15.0 (13) · un avvio di un programma su GitHub (jarvis_avvii): coda → corsa → fatto o errore, il registro, i minuti.
nonisolated struct AvvioApp: Equatable {
    let id: String
    let stato: String
    let log: String
    let caricati: Int
    let minuti: Int?
    let creato: Date?
    let inizio: Date?
    let fine: Date?

    init(_ d: [String: Any]) {
        id = d["id"] as? String ?? ""
        stato = d["stato"] as? String ?? "coda"
        log = d["log"] as? String ?? ""
        caricati = (d["caricati"] as? NSNumber)?.intValue ?? 0
        minuti = (d["minuti"] as? NSNumber)?.intValue
        creato = ProgettoApp.data(d["creato"] as? String)
        inizio = ProgettoApp.data(d["inizio"] as? String)
        fine = ProgettoApp.data(d["fine"] as? String)
    }

    var inCorso: Bool { stato == "coda" || stato == "corsa" }

    /// Quello che si legge nel riquadro del programma (come il mockup: in coda, gira coi secondi, poi il registro).
    func testo(_ ora: Date = Date(), precedente: Bool = false) -> String {
        switch stato {
        case "coda": return "In coda su GitHub…"
        case "corsa": return "Gira su GitHub · \(max(0, Int(ora.timeIntervalSince(inizio ?? ora)))) s"
        default:
            let registro = log.trimmingCharacters(in: .whitespacesAndNewlines)
            var t = registro.isEmpty ? (stato == "fatto" ? "Fatto." : "") : registro
            if stato != "fatto" && !id.isEmpty { t += (t.isEmpty ? "" : "\n") + "Non è finito, Sir." }   // id vuoto: non è nemmeno partito
            if precedente, let quando = fine ?? creato { t = "Ultimo avvio · \(AutomazioneApp.giorno(quando, ora))\n" + t }
            return t
        }
    }
}

/// Una versione di un progetto (jarvis_app_versioni).
nonisolated struct VersioneApp: Identifiable, Equatable {
    var id: Int { numero }
    let numero: Int
    let nota: String
}

extension OfficinaApp {
    /// La versione in uso e i dati (gratis).
    func leggi(_ id: String) async -> (progetto: ProgettoApp, codice: String, dati: String)? {
        guard let o = await chiamaApp(["azione": "leggi", "id": id]), let a = o["app"] as? [String: Any] else { return nil }
        let dati = o["dati"].flatMap { try? JSONSerialization.data(withJSONObject: $0) }.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return (ProgettoApp(a), o["codice"] as? String ?? "", dati)
    }

    /// I dati toccati con le dita (gratis).
    func salvaDati(_ id: String, json: String) async -> Bool {
        guard let d = json.data(using: .utf8), let dati = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return false }
        return await chiamaApp(["azione": "salva_dati", "id": id, "dati": dati])?["ok"] as? Bool ?? false
    }

    /// VOCE: la frase detta → la risposta di JARVIS e, se sono cambiati, i dati nuovi (JSON).
    func voce(_ id: String, frase: String) async -> (risposta: String, dati: String?, costo: Double)? {
        guard let o = await chiamaApp(["azione": "voce", "id": id, "frase": frase], attesa: 60) else { return nil }
        if let e = o["errore"] as? String { return ("Non ci sono riuscito, Sir: \(e).", nil, 0) }
        let dati = (o["dati"] as? [String: Any]).flatMap { try? JSONSerialization.data(withJSONObject: $0) }.flatMap { String(data: $0, encoding: .utf8) }
        let costo = (o["costo"] as? NSNumber)?.doubleValue ?? 0
        segnaSpesa(costo)
        return (o["risposta"] as? String ?? "Fatto, Sir.", dati, costo)
    }

    /// MODIFICA: la versione nuova (o l'errore, col costo comunque speso).
    func modifica(_ id: String, richiesta: String) async -> (versione: Int?, testo: String, costo: Double)? {
        guard let o = await chiamaApp(["azione": "modifica", "id": id, "richiesta": richiesta], attesa: 170) else { return nil }
        let costo = (o["costo"] as? NSNumber)?.doubleValue ?? 0
        segnaSpesa(costo)
        if let e = o["errore"] as? String { return (nil, e, costo) }
        return ((o["versione"] as? NSNumber)?.intValue, o["fatto"] as? String ?? "fatto", costo)
    }

    func versioni(_ id: String) async -> [VersioneApp] {
        let lista = await chiamaApp(["azione": "versioni", "id": id])?["versioni"] as? [[String: Any]] ?? []
        return lista.compactMap { d in (d["numero"] as? NSNumber).map { VersioneApp(numero: $0.intValue, nota: d["nota"] as? String ?? "") } }
    }

    func torna(_ id: String, numero: Int) async -> Bool {
        (await chiamaApp(["azione": "torna", "id": id, "numero": numero])?["versione"] as? NSNumber) != nil
    }

    /// 15.0 (13) · AVVIA: il programma parte su GitHub (repository privato jarvis-programmi). Gratis (minuti dentro i gratis del piano).
    func avvia(_ id: String) async -> (avvio: AvvioApp?, errore: String?) {
        guard let o = await chiamaApp(["azione": "avvia", "id": id], attesa: 30) else { return (nil, "non raggiungo il workshop") }
        if let a = o["avvio"] as? [String: Any] { return (AvvioApp(a), nil) }
        return (nil, o["errore"] as? String ?? "non è partito")
    }

    /// L'ultimo avvio di un programma (nil: mai avviato). `ok` falso: la funzione non ha risposto.
    func avvio(_ id: String) async -> (avvio: AvvioApp?, ok: Bool) {
        guard let o = await chiamaApp(["azione": "avvio", "id": id]) else { return (nil, false) }
        return ((o["avvio"] as? [String: Any]).map { AvvioApp($0) }, true)
    }

    /// PUBBLICA: l'indirizzo online o l'errore.
    func pubblica(_ id: String) async -> (online: String?, errore: String?) {
        guard let o = await chiamaApp(["azione": "pubblica", "id": id], attesa: 60) else { return (nil, "non raggiungo il workshop") }
        if let on = o["online"] as? String { return (on, nil) }
        return (nil, o["errore"] as? String ?? "non è andata")
    }
}

// MARK: - La pagina (WKWebView chiusa, col ponte dei dati)

struct PaginaApp: UIViewRepresentable {
    let html: String
    /// Cambia: la pagina si ricarica (dati nuovi dalla voce, versione nuova).
    let giro: Int
    /// 15.0 (13): uno script da far girare nella pagina quando cambia `jsGiro` (il registro di AVVIA), anche a pagina appena caricata.
    var js = ""
    var jsGiro = 0
    /// 15.0 (15): l'app (i promemoria riaprono questa) e lo scanner a schermo pieno, che apre AppAperta.
    var idApp = ""
    var suScanner: (@escaping (String?) -> Void) -> Void = { $0(nil) }
    let suDati: (String) -> Void

    func makeCoordinator() -> Coordinatore { Coordinatore(suDati: suDati) }

    func makeUIView(context: Context) -> WKWebView {
        let conf = WKWebViewConfiguration()
        conf.websiteDataStore = .nonPersistent()                     // niente localStorage né cookie che restano
        conf.userContentController.add(PonteApp(context.coordinator), name: "jarvisApp")
        conf.userContentController.add(PonteApp(context.coordinator, strumenti: true), name: "jarvisPonte")
        let w = WKWebView(frame: .zero, configuration: conf)
        w.isOpaque = false
        w.backgroundColor = UIColor(red: 3 / 255, green: 8 / 255, blue: 12 / 255, alpha: 1)
        w.scrollView.backgroundColor = w.backgroundColor
        w.navigationDelegate = context.coordinator
        context.coordinator.giro = giro
        context.coordinator.js = js
        context.coordinator.jsGiro = jsGiro
        context.coordinator.idApp = idApp
        context.coordinator.suScanner = suScanner
        w.loadHTMLString(html, baseURL: nil)
        return w
    }

    func updateUIView(_ w: WKWebView, context: Context) {
        let c = context.coordinator
        c.suDati = suDati
        c.suScanner = suScanner
        c.idApp = idApp
        c.js = js
        if c.giro != giro {
            c.giro = giro
            c.jsGiro = jsGiro
            w.loadHTMLString(html, baseURL: nil)                  // lo script lo fa girare didFinish, a pagina pronta
        } else if c.jsGiro != jsGiro {
            c.jsGiro = jsGiro
            if c.pronta, !js.isEmpty { w.evaluateJavaScript(js) }
        }
    }

    static func dismantleUIView(_ w: WKWebView, coordinator: Coordinatore) {
        w.configuration.userContentController.removeScriptMessageHandler(forName: "jarvisApp")
        w.configuration.userContentController.removeScriptMessageHandler(forName: "jarvisPonte")
        w.navigationDelegate = nil
    }

    final class Coordinatore: NSObject, WKNavigationDelegate {
        var suDati: (String) -> Void
        var giro = -1
        var js = ""
        var jsGiro = 0
        var pronta = false
        var idApp = ""
        var suScanner: (@escaping (String?) -> Void) -> Void = { $0(nil) }
        private var avvisatoGrandi = false
        init(suDati: @escaping (String) -> Void) { self.suDati = suDati }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { pronta = false }
        /// La pagina pronta: lo script dell'ultimo stato (il registro di AVVIA), se c'è.
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            pronta = true
            if !js.isEmpty { webView.evaluateJavaScript(js) }
        }

        func ricevi(_ m: WKScriptMessage) {
            guard let s = m.body as? String else { return }
            // 13 dic (debug): la misura come la conta la funzione (512.000 unità JSON); oltre, prima si perdeva in silenzio: ora lo dice
            // (una volta per apertura) e la modifica resta solo nella pagina
            guard s.utf16.count <= 512_000 else {
                if !avvisatoGrandi { avvisatoGrandi = true; PonteJarvis.avviso("I dati di questa app sono troppi da salvare, Sir: l'ultima modifica resta solo qui.") }
                return
            }
            suDati(s)
        }

        /// 15.0 (15) · window.JARVIS: scansiona (lo scanner di AppAperta), excel, web, promemoria (PonteApp.swift). Gratis tutti e quattro.
        func chiede(_ m: WKScriptMessage) {
            guard let s = m.body as? String, s.utf16.count <= 4_000_000, let d = s.data(using: .utf8),
                  let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
                  let n = (o["n"] as? NSNumber)?.intValue, let cosa = o["chiede"] as? String else { return }
            let w = m.webView
            let rispondi: (Any?) -> Void = { [weak w] r in PonteJarvis.rispondi(w, n, r) }
            switch cosa {
            case "scansiona": suScanner { codice in rispondi(codice) }
            case "excel": PonteJarvis.excel(o, da: w, rispondi)
            case "web": Task { rispondi(await PonteJarvis.web(o["url"] as? String ?? "")) }
            case "promemoria":
                let id = idApp
                Task { rispondi(await PonteJarvis.promemoria(o, app: id)) }
            default: rispondi(nil)
            }
        }

        /// Dentro la pagina tutto (le ancore, i suoi tasti); un link verso fuori si apre in Safari e la pagina resta.
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url,
                  let schema = url.scheme?.lowercased(), ["http", "https", "mailto", "tel"].contains(schema) else { return .allow }
            _ = await UIApplication.shared.open(url)
            return .cancel
        }
    }

    /// La pagina pronta: il permesso di sicurezza (niente rete), l'app e i dati, il ponte; poi il file dell'app com'è.
    static func prepara(_ codice: String, id: String, dati: String) -> String {
        func js(_ s: String) -> String {
            let d = (try? JSONSerialization.data(withJSONObject: [s], options: [.fragmentsAllowed])).flatMap { String(data: $0, encoding: .utf8) } ?? "[\"\"]"
            return String(d.dropFirst().dropLast()).replacingOccurrences(of: "</", with: "<\\/")
        }
        let testa = """
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data: blob: https:; media-src data: blob: https:; font-src data:; connect-src 'none'; form-action 'none'">
        <script>window.JARVIS_APP=\(js(id));window.JARVIS_DATI=\(dati.replacingOccurrences(of: "</", with: "<\\/"));\(PonteJarvis.script)
        window.addEventListener("message",function(e){var m=e.data;if(m&&typeof m==="object"&&m.app===window.JARVIS_APP&&m.dati&&typeof m.dati==="object"){try{window.webkit.messageHandlers.jarvisApp.postMessage(JSON.stringify(m.dati))}catch(x){}}});</script>
        """
        if let r = codice.range(of: "<head>", options: .caseInsensitive) {
            var c = codice
            c.insert(contentsOf: testa, at: r.upperBound)
            return c
        }
        if let r = codice.range(of: #"<html[^>]*>"#, options: [.regularExpression, .caseInsensitive]) {
            var c = codice
            c.insert(contentsOf: "<head>" + testa + "</head>", at: r.upperBound)
            return c
        }
        return testa + codice
    }

    /// Un programma (Python): il codice in una pagina coi colori di JARVIS, come il mockup. 15.0 (13): AVVIA lo fa partire su GitHub
    /// (il messaggio «avvia» al ponte); il registro lo scrive `JARVIS_LOG(stato, testo)` chiamata dall'app.
    static func programma(_ codice: String, nome: String) -> String {
        func esc(_ s: String) -> String { s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;") }
        return """
        <!doctype html><html lang="it"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
        <style>*{box-sizing:border-box}body{margin:0;background:#03080c;color:#e6f4f8;font:15px/1.45 -apple-system,system-ui,sans-serif;-webkit-font-smoothing:antialiased}
        header{display:flex;justify-content:space-between;align-items:baseline;padding:14px 16px 10px}header b{font:700 1.05em ui-monospace,Menlo,monospace;letter-spacing:3px;color:#48e2e8}
        header span{font:.8em ui-monospace,Menlo,monospace;color:rgba(138,242,242,.62)}main{padding:0 16px 20px;display:grid;gap:10px}
        pre{margin:0;font:12px/1.55 ui-monospace,Menlo,monospace;white-space:pre-wrap;word-break:break-word;color:#e6f4f8}
        button{font:700 .74em ui-monospace,Menlo,monospace;letter-spacing:1.3px;color:#48e2e8;background:none;border:1px solid #48e2e8;border-radius:10px;padding:10px 12px;min-height:40px;-webkit-tap-highlight-color:transparent}
        button:disabled{opacity:.45}.log{border:1px solid rgba(72,226,232,.25);border-radius:12px;padding:12px;min-height:120px;font:12px/1.7 ui-monospace,Menlo,monospace;color:#48e2e8;white-space:pre-wrap;word-break:break-word}
        .log.err{color:#ff9f0a;border-color:rgba(255,159,10,.35)}</style></head>
        <body><header><b>\(esc(nome.uppercased()))</b><span>Python</span></header><main><pre>\(esc(codice))</pre><button id="go">AVVIA</button>
        <div class="log" id="log">pronto</div></main>
        <script>function JARVIS_LOG(s,t){var g=document.getElementById("log"),b=document.getElementById("go");g.textContent=t;g.className="log"+(s==="errore"?" err":"");b.disabled=(s==="coda"||s==="corsa"||s==="parte");}
        document.getElementById("go").onclick=function(){JARVIS_LOG("parte","In coda su GitHub…");try{window.webkit.messageHandlers.jarvisApp.postMessage("avvia")}catch(e){}};</script></body></html>
        """
    }
}

/// Il ponte non trattiene il coordinatore (niente cicli: la pagina si chiude davvero). `strumenti`: window.JARVIS (15.0 (15)).
private final class PonteApp: NSObject, WKScriptMessageHandler {
    weak var c: PaginaApp.Coordinatore?
    let strumenti: Bool
    init(_ c: PaginaApp.Coordinatore, strumenti: Bool = false) { self.c = c; self.strumenti = strumenti }
    func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
        if strumenti { c?.chiede(m) } else { c?.ricevi(m) }
    }
}

// MARK: - L'app aperta

struct AppAperta: View {
    let chiudi: () -> Void
    private let tinta = Color.ciano
    private static let bordo = Color.ciano.opacity(0.22)

    @ObservedObject private var officina = OfficinaApp.condivisa
    @StateObject private var dettatura = Wiretap()
    @State private var app: ProgettoApp
    @State private var html: String?
    @State private var codice = ""
    @State private var datiJSON = "{}"
    @State private var giro = 0
    @State private var errore: String?
    @State private var daSalvare: String?
    @State private var salvato = "{}"               // 13 dic (debug): l'ultimo JSON salvato davvero sul server
    // il foglio dal basso
    @State private var foglio: String?               // voce, modifica, versioni, pubblica, codice
    @State private var lavora = false
    @State private var testoFoglio = ""              // la frase di JARVIS nel foglio
    @State private var costoFoglio = ""
    @State private var richiesta = ""
    @State private var versioni: [VersioneApp] = []
    @State private var chiedePubblica = false
    @State private var sente = false                 // VOCE: in ascolto
    @State private var detto = ""
    // 15.0 (13) · AVVIA (i programmi): l'ultimo avvio, lo script del registro per la pagina
    @State private var avvio: AvvioApp?
    @State private var avvioPrecedente = false       // aperta la pagina: l'ultimo avvio di prima
    @State private var registroJS = ""
    @State private var registroGiro = 0
    // 15.0 (15) · SCANSIONA (window.JARVIS.scansiona): lo scanner a schermo pieno e la risposta che aspetta la pagina
    @State private var scanner: ((String?) -> Void)?
    @State private var scannerGiro = 0
    @State private var avvisatoRete = false           // 13 dic (debug): «non è salvata» una volta sola, finché un salvataggio riesce
    @FocusState private var scrive: Bool
    @Environment(\.accessibilityReduceMotion) private var riduci
    @Environment(\.sezioneDietro) private var dietro

    /// 15.0 (16) (debug): «Jarvis, torna», «indietro», «chiudi» con un progetto aperto tornano al Workshop, come il tasto
    /// «‹ Workshop» (prima chiudevano tutta la sezione). Vale solo col Workshop davanti; «torna alla home» chiude come sempre.
    static var torna: (() -> Void)?
    /// 14 dic (debug): la pagina che ha registrato `torna`. Da un progetto aperto a un altro («apri Lavori», una notifica) la pagina
    /// vecchia esce dopo che la nuova si è registrata: senza questo segno la cancellava e «Jarvis, torna» non andava più.
    private static var tornaDi: UUID?
    @State private var mio = UUID()

    init(progetto: ProgettoApp, chiudi: @escaping () -> Void) {
        self.chiudi = chiudi
        _app = State(initialValue: progetto)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            SfondoSezione(tinta: tinta)
            VStack(spacing: 0) {
                // 15.0 (16): dal progetto si torna al Workshop («‹ Workshop» al posto di «Chiudi», che resta solo sulla pagina Workshop)
                BarraSezione(testata: DatiTestata(titolo: app.nome, sottotitolo: sottotitolo, icona: "segno:\(app.tipo)", tinta: tinta),
                             tinta: tinta, testo: "Workshop", indietro: true, chiudi: { Suoni.tocco(); dettatura.ferma(); chiudi() })
                pagina
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                dock
            }
            if foglio != nil {
                Color.black.opacity(0.35).ignoresSafeArea()
                    .onTapGesture { if !lavora { chiudiFoglio() } }
                    .transition(.opacity)
                vistaFoglio
                    .transition(.move(edge: .bottom))
            }
            // 15.0 (15): lo scanner sopra tutta l'app (come `#camJ` del mockup), finché legge o si tocca la X
            if let fine = scanner {
                ScannerApp { r in scanner = nil; fine(r) }
                    .id(scannerGiro)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .zIndex(3)
            }
        }
        .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.3), value: foglio)
        .task { await carica() }
        // i dati toccati con le dita: si salvano 0,8 s dopo l'ultimo tocco (uno solo, il più recente). 13 dic (debug): se la rete non
        // risponde si riprova dopo 3 e dopo 8 secondi, invece di perdere la modifica in silenzio
        .task(id: daSalvare) {
            guard let json = daSalvare else { return }
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled, json == daSalvare else { return }
            datiJSON = json
            for attesa in [0, 3, 8] {
                if attesa > 0 { try? await Task.sleep(for: .seconds(attesa)) }
                guard !Task.isCancelled else { return }
                if await officina.salvaDati(app.id, json: json) { salvato = json; avvisatoRete = false; return }
            }
            // 13 dic (debug): tre tentativi andati a vuoto: lo dice (prima in silenzio). La modifica dopo manda di nuovo tutti i dati
            guard !Task.isCancelled, !avvisatoRete else { return }
            avvisatoRete = true
            PonteJarvis.avviso("Non raggiungo il workshop, Sir: l'ultima modifica non è ancora salvata.")
        }
        // VOCE: la frase finisce quando lui si ferma (1,4 s senza parole nuove), o al tocco sull'onda
        .task(id: sente ? detto : "") {
            guard sente, !detto.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(1400))
            guard !Task.isCancelled, sente else { return }
            // a parte: mandaVoce spegne l'ascolto, che cambia l'id di questo compito e lo cancellerebbe a metà chiamata
            Task { await mandaVoce() }
        }
        .onChange(of: dettatura.testo) { _, nuovo in if sente { detto = nuovo } }
        .onAppear { registraTorna() }
        .onChange(of: dietro) { registraTorna() }
        .onDisappear {
            if AppAperta.tornaDi == mio { AppAperta.torna = nil; AppAperta.tornaDi = nil }
            dettatura.ferma()
            // 13 dic (debug): chiusa (o cambiata sezione) entro 0,8 s dall'ultimo tocco, l'ultima modifica si perdeva: si salva qui,
            // in un compito che non muore con la pagina
            if let j = daSalvare, j != salvato {
                let id = app.id
                Task { _ = await OfficinaApp.condivisa.salvaDati(id, json: j) }
            }
        }
        // 15.0 (13) · AVVIA: mentre il programma è in coda o gira, lo stato ogni 2 secondi (solo letture del database, gratis)
        .task(id: avvio?.inCorso == true ? avvio?.id : nil) {
            guard avvio?.inCorso == true else { return }
            let partito = Date()
            while !Task.isCancelled, Date().timeIntervalSince(partito) < 25 * 60 {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                let r = await officina.avvio(app.id)
                guard r.ok, let nuovo = r.avvio else { scriviRegistro(); continue }      // la rete torna: si riprova
                let finito = !nuovo.inCorso
                avvio = nuovo
                avvioPrecedente = false
                scriviRegistro()
                if finito {
                    if nuovo.stato == "fatto" { Suoni.pronto() } else { Suoni.errore() }
                    return
                }
            }
        }
    }

    private func registraTorna() {
        AppAperta.torna = dietro ? nil : { Suoni.tocco(); dettatura.ferma(); chiudi() }
        AppAperta.tornaDi = mio
    }

    /// Il registro di AVVIA nella pagina del programma (`JARVIS_LOG` della pagina).
    private func scriviRegistro() {
        guard let a = avvio else { return }
        let testo = a.testo(Date(), precedente: avvioPrecedente)
        let js = (try? JSONSerialization.data(withJSONObject: [a.stato, testo])).flatMap { String(data: $0, encoding: .utf8) } ?? "[\"\",\"\"]"
        registroJS = "JARVIS_LOG.apply(null,\(js))"
        registroGiro += 1
    }

    /// AVVIA: parte su GitHub; se gira già, si segue quello.
    private func avviaProgramma() async {
        Suoni.tocco()
        let r = await officina.avvia(app.id)
        guard let a = r.avvio else {
            avvio = AvvioApp(["id": "", "stato": "errore", "log": "Non è partito: \(r.errore ?? "non so perché").", "caricati": 0])
            avvioPrecedente = false
            scriviRegistro()
            Suoni.errore()
            return
        }
        avvio = a
        avvioPrecedente = false
        scriviRegistro()
    }

    private var sottotitolo: String { "\(app.tipo.lowercased()) · v\(max(1, app.versione))\(app.kit ? " · kit jarvis" : "")" }

    /// 15.0 (15) · JARVIS.scansiona(): lo scanner a schermo pieno (solo uno alla volta: una seconda chiamata riceve null).
    private func apriScanner(_ fine: @escaping (String?) -> Void) {
        guard scanner == nil else { fine(nil); return }
        if foglio != nil, !lavora { chiudiFoglio() }
        scannerGiro += 1
        scanner = fine
    }

    @ViewBuilder private var pagina: some View {
        Group {
            if let html {
                PaginaApp(html: html, giro: giro, js: registroJS, jsGiro: registroGiro, idApp: app.id, suScanner: { apriScanner($0) }) { messaggio in
                    if app.tipo == "PROGRAMMA" {
                        if messaggio == "avvia" { Task { await avviaProgramma() } }   // il tasto AVVIA della pagina
                    } else if messaggio.hasPrefix("{") {                          // solo l'oggetto dei dati
                        daSalvare = messaggio
                    }
                }
            } else if let errore {
                VStack {
                    AvvisoJarvis(testo: errore, errore: true).padding(16)   // 15.0 (20)
                    Spacer()
                }
            } else {
                CaricamentoHUD(titolo: app.nome, tinta: tinta).padding(.top, 80).frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 3 / 255, green: 8 / 255, blue: 12 / 255))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Self.bordo, lineWidth: 1))
    }

    private func carica() async {
        guard let l = await officina.leggi(app.id) else { errore = "Non raggiungo il workshop, Sir."; return }
        app = l.progetto
        codice = l.codice
        datiJSON = l.dati
        salvato = l.dati
        prepara()
        // 15.0 (13): un programma mostra l'ultimo avvio (o lo segue, se sta girando: l'ha fatto partire un'automazione)
        if app.tipo == "PROGRAMMA", let a = await officina.avvio(app.id).avvio {
            avvio = a
            avvioPrecedente = !a.inCorso
            scriviRegistro()
        }
    }

    private func prepara() {
        guard !codice.isEmpty else { errore = "L'app non ha ancora una versione, Sir."; return }
        html = app.tipo == "PROGRAMMA" ? PaginaApp.programma(codice, nome: app.nome) : PaginaApp.prepara(codice, id: app.id, dati: datiJSON)
        giro += 1
    }

    // MARK: il dock

    private var dock: some View {
        HStack(spacing: 6) {
            tastoDock("voce", "VOCE") { IconaDock.mic() }
            tastoDock("modifica", "MODIFICA") { IconaDock.matita() }
            tastoDock("versioni", "VERSIONI") { IconaDock.ore() }
            tastoDock("pubblica", "PUBBLICA") { IconaDock.globo() }
            tastoDock("codice", "CODICE") { IconaDock.codice() }
        }
        .padding(.top, 10).padding(.horizontal, 12).padding(.bottom, 10)
    }

    private func tastoDock(_ k: String, _ testo: String, disegno: () -> Path) -> some View {
        let forma = disegno()
        return Button { toccaDock(k) } label: {
            VStack(spacing: 4) {
                Canvas { gc, size in
                    let s = min(size.width, size.height) / 24
                    gc.scaleBy(x: s, y: s)
                    gc.stroke(forma, with: .color(tinta), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                }
                .frame(width: 20, height: 20)
                Text(testo).font(.system(size: 8.5, weight: .semibold, design: .monospaced)).tracking(1).foregroundStyle(tinta).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(tinta.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Self.bordo, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(StileStark())
        .accessibilityLabel(testo.capitalized)
        .disabled(html == nil)
    }

    private func toccaDock(_ k: String) {
        Suoni.tocco()
        guard !lavora else { return }
        testoFoglio = ""; costoFoglio = ""; chiedePubblica = false
        switch k {
        case "voce":
            guard app.kit || app.tipo == "NEGOZIO" else {
                // 15.0 (13) (debug): un programma non è «una pagina da leggere»
                testoFoglio = app.tipo == "PROGRAMMA" ? "È un programma, Sir: lo fa partire AVVIA, qui sopra." : "Questa è una pagina da leggere, Sir: non ha dati da segnare."
                foglio = k
                return
            }
            foglio = k
            detto = ""
            sente = true
            Suoni.ascolto()
            Task {
                await dettatura.avvia()
                // 15.0 (13) (debug): il microfono non parte (permessi, un'altra app): lo dice, invece di restare su «LA ASCOLTO»
                if sente && !dettatura.attivo {
                    sente = false
                    testoFoglio = dettatura.problema ?? "Il microfono non parte, Sir: riprovi."
                }
            }
        case "modifica":
            richiesta = ""
            foglio = k
            scrive = true
        case "versioni":
            versioni = []
            foglio = k
            Task { versioni = await officina.versioni(app.id) }
        case "pubblica":
            if app.tipo == "PROGRAMMA" { testoFoglio = "Un programma non va online, Sir: gira su GitHub e lo avvia da qui." }
            else if app.tipo == "NEGOZIO" { testoFoglio = "Un negozio non può andare su GitHub Pages, Sir: le regole di GitHub non lo permettono. Va su Shopify, il pezzo che faremo più avanti." }
            // 15.0 (14) (il signore: «SI»): un'app coi dati non va online: i dati vivono in JARVIS, online si aprirebbe vuota
            else if app.kit { testoFoglio = "Un'app coi dati resta in JARVIS, Sir: online si aprirebbe vuota e non salverebbe niente. La usa da qui, anche a voce." }
            else if app.online != nil, app.pubblicataVersione == app.versione { testoFoglio = "" }
            else {
                chiedePubblica = true
                testoFoglio = app.online == nil ? "La metto online su GitHub Pages, gratis: la vedrà chiunque abbia il link. Procedo?"
                    : "Online c'è la versione \(app.pubblicataVersione ?? 1), qui è la \(max(1, app.versione)). Aggiorno quella online?"
            }
            foglio = k
        default:
            foglio = k
        }
    }

    private func chiudiFoglio() {
        if sente { sente = false; dettatura.ferma() }
        scrive = false
        foglio = nil
    }

    // MARK: il foglio dal basso

    private var vistaFoglio: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch foglio ?? "" {
            case "voce": foglioVoce
            case "modifica": foglioModifica
            case "versioni": foglioVersioni
            case "pubblica": foglioPubblica
            default: foglioCodice
            }
        }
        .padding(.top, 16).padding(.horizontal, 18).padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        // il foglio arriva fino al bordo dello schermo (sotto la barra di iOS), il contenuto resta sopra
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22)
                .fill(Color(red: 6 / 255, green: 14 / 255, blue: 18 / 255).opacity(0.98))
                .overlay(alignment: .top) { Rectangle().fill(tinta.opacity(0.35)).frame(height: 1).padding(.horizontal, 22) }
                .shadow(color: .black.opacity(0.5), radius: 20, y: -10)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func titoloFoglio(_ t: String) -> some View {
        Text(t).font(.system(size: 11, weight: .bold, design: .monospaced)).tracking(2.4).foregroundStyle(tinta)
    }

    private func fraseJarvis(_ t: String, costo: String = "") -> some View {
        (Text("JARVIS: «\(t)»").font(.system(size: 14)).foregroundStyle(ColoriHUD.chiaro)
         + Text(costo.isEmpty ? "" : " · \(costo)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Color.tenue))
            .fixedSize(horizontal: false, vertical: true)
    }

    private var etichettaVoce: String {
        if sente { return "LA ASCOLTO" }
        if lavora { return "CI PENSO" }
        return costoFoglio.isEmpty ? "JARVIS" : "JARVIS · " + costoFoglio
    }

    // VOCE: l'onda che ascolta, la frase, poi la risposta di JARVIS
    @ViewBuilder private var foglioVoce: some View {
        if !testoFoglio.isEmpty && !sente && !lavora && costoFoglio.isEmpty && detto.isEmpty {
            titoloFoglio("VOCE")
            Text(testoFoglio).font(.system(size: 14)).foregroundStyle(ColoriHUD.chiaro)
        } else {
            VStack(spacing: 10) {
                Button { if sente, !detto.isEmpty { Task { await mandaVoce() } } } label: {
                    IconaDock.vista(IconaDock.mic(), tinta: tinta, lato: 24)
                        .frame(width: 62, height: 62)
                        .overlay(Circle().stroke(tinta, lineWidth: 1.5))
                        .contentShape(Circle())                                            // tutto il cerchio, non solo il microfono
                        .modifier(PulsaAscolto(acceso: sente && !riduci, tinta: tinta))
                }
                .buttonStyle(StileStark())
                .accessibilityLabel(sente ? "Manda la frase" : "Ascolto finito")
                Text(etichettaVoce)
                    .font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(2.4).foregroundStyle(tinta)
                Text(sente || lavora ? (detto.isEmpty ? "" : "«\(detto)»") : testoFoglio)
                    .font(.system(size: 15, weight: .medium)).foregroundStyle(ColoriHUD.chiaro)
                    .multilineTextAlignment(.center).frame(minHeight: 42).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
    }

    private func mandaVoce() async {
        guard sente else { return }
        sente = false
        dettatura.ferma()
        let frase = detto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !frase.isEmpty else { chiudiFoglio(); return }
        lavora = true
        // 13 dic (debug): una modifica col dito ancora da salvare va prima sul server: se no la voce lavora sui dati vecchi e,
        // finito, il salvataggio rimasto indietro le cancellava
        if let j = daSalvare, j != salvato {
            daSalvare = nil
            datiJSON = j
            if await officina.salvaDati(app.id, json: j) { salvato = j }
        }
        let r = await officina.voce(app.id, frase: frase)
        lavora = false
        guard foglio == "voce" else { return }
        guard let r else { testoFoglio = "Non raggiungo il workshop, Sir. Riprovi fra poco."; return }
        testoFoglio = r.risposta
        costoFoglio = dollariApp(r.costo)
        if let nuovi = r.dati {
            datiJSON = nuovi
            salvato = nuovi                          // la voce li ha già scritti sul server
            prepara()
        }
        try? await Task.sleep(for: .milliseconds(2600))
        if foglio == "voce", !sente { chiudiFoglio() }
    }

    // MODIFICA: cosa cambiare, Applica, «Fatto: … È la versione N.»
    @ViewBuilder private var foglioModifica: some View {
        titoloFoglio("MODIFICA")
        if lavora || !testoFoglio.isEmpty {
            fraseJarvis(lavora ? "Ci lavoro, Sir." : testoFoglio, costo: costoFoglio)
        } else {
            TextField("Es. fondo chiaro, tasti rossi, testi più grandi", text: $richiesta, axis: .vertical)
                .lineLimit(2...5)
                .focused($scrive)
                .textFieldStyle(.plain).font(.system(size: 16)).foregroundStyle(.white)
                .padding(10).frame(minHeight: 66, alignment: .topLeading)
                .background(Color.white.opacity(0.06)).clipShape(RoundedRectangle(cornerRadius: 10))
                .accessibilityLabel("Cosa cambio")
            HStack(spacing: 8) {
                TastoComando(testo: "Annulla") { Suoni.tocco(); chiudiFoglio() }
                TastoComando(testo: "Applica") { Suoni.tocco(); Task { await applica() } }
            }
        }
    }

    private func applica() async {
        guard !lavora else { return }                 // 13 dic (debug): un doppio tocco su Applica non manda due modifiche (due spese)
        let t = richiesta.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { scrive = true; return }
        scrive = false
        lavora = true
        let r = await officina.modifica(app.id, richiesta: t)
        lavora = false
        guard let r else { testoFoglio = "Non raggiungo il workshop, Sir: la modifica non è partita."; return }
        costoFoglio = r.costo > 0 ? dollariApp(r.costo) : ""
        guard let v = r.versione else { testoFoglio = "Non ci sono riuscito, Sir: \(r.testo)."; return }
        testoFoglio = "Fatto: \(r.testo). È la versione \(v)."
        await carica()
        await officina.aggiorna()
        try? await Task.sleep(for: .milliseconds(1800))
        if foglio == "modifica" { chiudiFoglio() }
    }

    // VERSIONI: dalla più nuova; QUESTA o TORNA
    @ViewBuilder private var foglioVersioni: some View {
        titoloFoglio("VERSIONI")
        if !testoFoglio.isEmpty { fraseJarvis(testoFoglio) }          // 15.0 (13) (debug): TORNA non riuscito lo dice
        if versioni.isEmpty {
            Text("…").font(.system(size: 13, design: .monospaced)).foregroundStyle(Color.tenue)
        } else {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(versioni) { v in
                        HStack(spacing: 10) {
                            Text("v\(v.numero)").font(.system(size: 13, weight: .medium, design: .monospaced)).foregroundStyle(ColoriHUD.chiaro)
                            Text(v.nota).font(.system(size: 11)).foregroundStyle(Color.tenue).lineLimit(1)
                            Spacer(minLength: 6)
                            if v.numero == app.versione {
                                Text("QUESTA").font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(1.4).foregroundStyle(tinta)
                            } else {
                                Button { Suoni.tocco(); Task { await torna(v.numero) } } label: {
                                    Text("TORNA").font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(1.4).foregroundStyle(tinta)
                                        .frame(minWidth: 52, minHeight: 30).padding(.horizontal, 12)
                                        .overlay(Capsule().stroke(tinta, lineWidth: 1)).contentShape(Capsule())
                                }
                                .buttonStyle(StileStark())
                                .disabled(lavora)
                            }
                        }
                        .padding(.vertical, 8)
                        .overlay(alignment: .bottom) { Rectangle().fill(tinta.opacity(0.1)).frame(height: 1) }
                    }
                }
            }
            .frame(maxHeight: 300)
        }
    }

    private func torna(_ numero: Int) async {
        guard !lavora else { return }
        lavora = true
        let ok = await officina.torna(app.id, numero: numero)
        lavora = false
        guard ok else {
            testoFoglio = "Non raggiungo il workshop, Sir: resta la versione \(max(1, app.versione))."
            Suoni.errore()
            return
        }
        await carica()
        await officina.aggiorna()
        chiudiFoglio()
    }

    // PUBBLICA: GitHub Pages (gratis), col sì
    @ViewBuilder private var foglioPubblica: some View {
        titoloFoglio("PUBBLICA")
        if let on = app.online, !chiedePubblica, !lavora, testoFoglio.isEmpty {
            (Text("Online: ").font(.system(size: 14)).foregroundStyle(ColoriHUD.chiaro) + Text(on).font(.system(size: 14)).foregroundStyle(tinta))
                .textSelection(.enabled)
            if let url = URL(string: "https://\(on)/") {
                TastoComando(testo: "Apri") { Suoni.tocco(); UIApplication.shared.open(url) }
            }
        } else {
            fraseJarvis(lavora ? "La pubblico, Sir." : testoFoglio)
            if chiedePubblica && !lavora {
                HStack(spacing: 8) {
                    TastoComando(testo: "No") { Suoni.tocco(); chiudiFoglio() }
                    TastoComando(testo: "Sì") { Suoni.tocco(); Task { await pubblica() } }
                }
            }
        }
    }

    private func pubblica() async {
        guard !lavora else { return }                 // 13 dic (debug): un doppio tocco su Sì non pubblica due volte
        chiedePubblica = false
        lavora = true
        let r = await officina.pubblica(app.id)
        lavora = false
        if let on = r.online {
            app.online = on
            app.pubblicataVersione = app.versione
            testoFoglio = ""
            await officina.aggiorna()
        } else {
            testoFoglio = "Non l'ho pubblicata, Sir: \(r.errore ?? "non è andata")."
        }
    }

    // CODICE: i primi 1.600 caratteri, come il mockup
    @ViewBuilder private var foglioCodice: some View {
        titoloFoglio("CODICE · \(app.lingua.uppercased())")
        ScrollView {
            Text(codice.count > 1600 ? String(codice.prefix(1600)) + "\n…" : codice)
                .font(.system(size: 10.5, design: .monospaced)).foregroundStyle(ColoriHUD.chiaro.opacity(0.85))
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .frame(maxHeight: 300)
    }
}

/// L'onda di VOCE che pulsa mentre ascolta (1 s), come `.ascolto.sente .onda`.
private struct PulsaAscolto: ViewModifier {
    let acceso: Bool
    let tinta: Color
    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: nil, paused: !acceso)) { t in
            let f = acceso ? (1 - cos(t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1) * 2 * .pi)) / 2 : 0
            content
                .background(Circle().stroke(tinta.opacity(0.08), lineWidth: 10 * f).padding(-5 * f))
                .shadow(color: tinta.opacity(0.35 + 0.15 * f), radius: 12 + 3 * f)
        }
    }
}

/// Le icone del dock (SVG 24×24 del mockup, `SV`).
enum IconaDock {
    static func mic() -> Path {
        var p = Path()
        p.addRoundedRect(in: CGRect(x: 9, y: 3, width: 6, height: 11), cornerSize: CGSize(width: 3, height: 3))
        p.move(to: CGPoint(x: 5.5, y: 11))
        p.addArc(center: CGPoint(x: 12, y: 11), radius: 6.5, startAngle: .radians(.pi), endAngle: .radians(0), clockwise: true)
        p.move(to: CGPoint(x: 12, y: 17.5)); p.addLine(to: CGPoint(x: 12, y: 21))
        return p
    }
    static func matita() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 4, y: 20)); p.addLine(to: CGPoint(x: 5, y: 16)); p.addLine(to: CGPoint(x: 16, y: 5))
        p.addLine(to: CGPoint(x: 19, y: 8)); p.addLine(to: CGPoint(x: 8, y: 19)); p.closeSubpath()
        p.move(to: CGPoint(x: 14, y: 7)); p.addLine(to: CGPoint(x: 17, y: 10))
        return p
    }
    static func ore() -> Path {
        var p = Path()
        p.addEllipse(in: CGRect(x: 3.5, y: 3.5, width: 17, height: 17))
        p.move(to: CGPoint(x: 12, y: 7.5)); p.addLine(to: CGPoint(x: 12, y: 12)); p.addLine(to: CGPoint(x: 15, y: 14))
        p.move(to: CGPoint(x: 3.5, y: 7)); p.addLine(to: CGPoint(x: 2.5, y: 4.5))
        p.move(to: CGPoint(x: 3.5, y: 7)); p.addLine(to: CGPoint(x: 6, y: 6))
        return p
    }
    static func globo() -> Path { SegnoApp.percorso("SITO", k: 1) }
    static func codice() -> Path { SegnoApp.percorso("PROGRAMMA", k: 1) }

    /// Un'icona del dock disegnata a misura `lato`.
    static func vista(_ forma: Path, tinta: Color, lato: CGFloat) -> some View {
        Canvas { gc, size in
            let s = min(size.width, size.height) / 24
            gc.translateBy(x: (size.width - 24 * s) / 2, y: (size.height - 24 * s) / 2)
            gc.scaleBy(x: s, y: s)
            gc.stroke(forma, with: .color(tinta), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        }
        .frame(width: lato, height: lato)
    }
}
