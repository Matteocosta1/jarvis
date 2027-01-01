import Foundation
import SwiftUI
import UIKit
import WebKit
import Vision
import VisionKit
import AVFoundation
import UserNotifications

// MARK: - 15.0 (15) · IL PONTE DELLE MINI APP (13 dic 2026, il signore: «la 1» · «prepara») — `ponte` del mockup MARK XV / «JARVIS Workshop»
// Le app del Workshop chiamano window.JARVIS (messo da JARVIS in testa a ogni pagina, prima del codice dell'app):
//   await JARVIS.scansiona()                  → il codice letto (a barre o QR), null se chiuso con la X
//   await JARVIS.excel(nome, colonne, righe)  → { ok }: un file .xlsx vero e «Condividi» di iOS (Salva in File, Mail, WhatsApp…)
//   await JARVIS.web(url)                     → il testo della pagina (o del JSON), null se non risponde; la pagina da sola non va in rete
//   await JARVIS.promemoria(testo, quando)    → { ok, detto }: la notifica di JARVIS all'ora data, anche ad app chiusa; toccata riapre l'app
// Tutti e quattro gratis: niente Claude, niente server (l'iPhone fa da sé). La pagina manda {chiede, n, …} al ponte «jarvisPonte»;
// la risposta torna con window.__jarvisRisposta(n, r).

enum PonteJarvis {
    /// window.JARVIS, uguale a `PONTE` del mockup (stessi nomi, stesse risposte).
    static let script = """
    window.JARVIS=(function(){var n=0,att={};window.__jarvisRisposta=function(k,r){var f=att[k];if(f){delete att[k];f(r)}};\
    function chiedi(cosa,o){return new Promise(function(fine){var k=++n,m={chiede:cosa,n:k};if(o){for(var x in o){m[x]=o[x]}}att[k]=fine;\
    try{window.webkit.messageHandlers.jarvisPonte.postMessage(JSON.stringify(m))}catch(e){delete att[k];fine(null)}})}\
    return{scansiona:function(){return chiedi("scansiona")},excel:function(nome,colonne,righe){return chiedi("excel",{nome:nome,colonne:colonne,righe:righe})},\
    web:function(url){return chiedi("web",{url:url})},promemoria:function(testo,quando){return chiedi("promemoria",{testo:testo,quando:quando})}}})();
    """

    /// La risposta alla promessa `n` della pagina (stringa, oggetto o null).
    static func rispondi(_ w: WKWebView?, _ n: Int, _ r: Any?) {
        guard let w else { return }
        let valore = r.flatMap { try? JSONSerialization.data(withJSONObject: $0, options: [.fragmentsAllowed]) }
            .flatMap { String(data: $0, encoding: .utf8) } ?? "null"
        w.evaluateJavaScript("window.__jarvisRisposta&&window.__jarvisRisposta(\(n),\(valore))")
    }

    // MARK: INTERNET (gratis): la pagina chiesta, letta dall'iPhone

    /// Il testo che risponde l'indirizzo (anche con un 404: un sito di prodotti dice così «non lo conosco»), al massimo 2 MB.
    /// Nil: indirizzo non valido o nessuna risposta in 15 secondi.
    static func web(_ indirizzo: String) async -> String? {
        guard let url = URL(string: indirizzo.trimmingCharacters(in: .whitespacesAndNewlines)), let s = url.scheme?.lowercased(),
              s == "https" || s == "http", url.host != nil else { return nil }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        req.setValue("JARVIS", forHTTPHeaderField: "User-Agent")
        guard let (d, _) = try? await URLSession.shared.data(for: req) else { return nil }
        return String(decoding: d.prefix(2_000_000), as: UTF8.self)
    }

    // MARK: PROMEMORIA (gratis): la notifica di JARVIS, anche ad app chiusa

    /// La notifica all'ora data. Toccata riapre l'app (come «Pronta»: jarvis_azione «app»). Lo stesso promemoria (testo e ora)
    /// non si ripete; al massimo 30 in attesa per tutte le app (iOS ne tiene 64 in tutto, e servono anche a Bea e agli impegni).
    static func promemoria(_ o: [String: Any], app: String) async -> [String: Any] {
        let testo = (o["testo"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !testo.isEmpty, let q = data(o["quando"]) else { return ["ok": false] }
        let fra = q.timeIntervalSinceNow
        guard fra > 0, fra < 366 * 86400 else { return ["ok": false] }
        let centro = UNUserNotificationCenter.current()
        let permesso = await centro.notificationSettings().authorizationStatus
        guard permesso == .authorized || permesso == .provisional || permesso == .ephemeral else { return ["ok": false, "motivo": "notifiche spente"] }
        let id = "app.\(app).\(Int(q.timeIntervalSince1970)).\(impronta(testo))"
        let attese = await centro.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("app.") }
        guard attese.contains(id) || attese.count < 30 else { return ["ok": false, "motivo": "troppi promemoria"] }
        let c = UNMutableNotificationContent()
        c.title = "JARVIS"
        c.body = String(testo.prefix(300))
        c.sound = .default
        c.userInfo = ["jarvis_azione": "app", "jarvis_app": app, "jarvis_testo": c.body]
        let quando = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: q)
        guard (try? await centro.add(UNNotificationRequest(identifier: id, content: c,
                                                            trigger: UNCalendarNotificationTrigger(dateMatching: quando, repeats: false)))) != nil else {
            return ["ok": false]
        }
        return ["ok": true, "detto": fra < 3600 ? "fra \(max(1, Int((fra / 60).rounded()))) min" : AutomazioneApp.giorno(q)]
    }

    /// Un avviso di JARVIS subito, dentro l'app (come «Luogo salvato»: toccato non si ripete).
    static func avviso(_ testo: String) {
        let c = UNMutableNotificationContent()
        c.title = "JARVIS"
        c.body = testo
        c.sound = .default
        c.userInfo = ["jarvis_azione": "avviso"]
        Task { try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "app-avviso-\(UUID().uuidString)", content: c, trigger: nil)) }
    }

    /// L'ora che manda la pagina: un testo ISO 8601 (Date.toISOString, con o senza i millesimi) o i millisecondi.
    private static func data(_ v: Any?) -> Date? {
        if let n = v as? NSNumber { return Date(timeIntervalSince1970: n.doubleValue / 1000) }
        guard let s = (v as? String)?.trimmingCharacters(in: .whitespaces), !s.isEmpty else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }

    /// Un'impronta stabile del testo (la stessa a ogni avvio, a differenza di hashValue).
    private static func impronta(_ s: String) -> String {
        var h: UInt32 = 2_166_136_261
        for b in s.utf8 { h = (h ^ UInt32(b)) &* 16_777_619 }
        return String(h, radix: 36)
    }

    // MARK: EXCEL (gratis): il file e «Condividi» di iOS

    /// Il file .xlsx nella cartella temporanea e il foglio «Condividi» sopra la pagina. { ok }: condiviso o salvato (false: annullato).
    static func excel(_ o: [String: Any], da w: WKWebView?, _ rispondi: @escaping (Any?) -> Void) {
        let nome = nomeFile(o["nome"] as? String ?? "")
        let colonne = o["colonne"] as? [Any] ?? []
        let righe = (o["righe"] as? [Any] ?? []).map { ($0 as? [Any]) ?? [$0] }
        guard !colonne.isEmpty, let w, let sopra = inCima(w) else { rispondi(["ok": false]); return }
        let cartella = FileManager.default.temporaryDirectory.appendingPathComponent("Excel", isDirectory: true)
        try? FileManager.default.createDirectory(at: cartella, withIntermediateDirectories: true)
        let url = cartella.appendingPathComponent("\(nome).xlsx")
        guard (try? FoglioExcel.file(nome: nome, colonne: colonne, righe: righe).write(to: url, options: .atomic)) != nil else {
            rispondi(["ok": false]); return
        }
        let foglio = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        foglio.popoverPresentationController?.sourceView = w                  // iPad e Mac: il foglio parte dal centro della pagina
        foglio.popoverPresentationController?.sourceRect = CGRect(x: w.bounds.midX, y: w.bounds.midY, width: 1, height: 1)
        foglio.completionWithItemsHandler = { _, fatto, _, _ in rispondi(["ok": fatto]) }
        sopra.present(foglio, animated: true)
    }

    /// Il nome del file: senza «/» e «:», al massimo 60 caratteri («Foglio» se vuoto).
    private static func nomeFile(_ s: String) -> String {
        let n = s.components(separatedBy: CharacterSet(charactersIn: "/:\\\0")).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? "Foglio" : String(n.prefix(60))
    }

    /// Il controller più in alto della finestra della pagina (da lì si presenta «Condividi»).
    private static func inCima(_ v: UIView) -> UIViewController? {
        var c = v.window?.rootViewController
        while let p = c?.presentedViewController, !p.isBeingDismissed { c = p }
        return c
    }
}

// MARK: - Il file Excel (uguale a `xlsx` del mockup): intestazione in grassetto, le colonne in € col punto delle migliaia, il totale

enum FoglioExcel {
    /// colonne: "Nome" o {nome, euro}; righe: liste di valori (numeri come numeri). Uno zip senza compressione, che Excel e Numbers aprono.
    static func file(nome: String, colonne: [Any], righe: [[Any]]) -> Data {
        let c: [(nome: String, euro: Bool)] = colonne.map { v in
            if let d = v as? [String: Any] { return (testo(d["nome"]), (d["euro"] as? Bool) ?? false) }
            return (testo(v), false)
        }
        let dec = righe.contains { r in c.indices.contains { i in c[i].euro && numero(i < r.count ? r[i] : nil).map { $0 != $0.rounded() } == true } }
        func cella(_ v: Any?, _ r: Int, _ i: Int, _ st: Int) -> String {
            let s = st > 0 ? " s=\"\(st)\"" : ""
            if let n = numero(v) { return "<c r=\"\(lettera(i))\(r)\"\(s)><v>\(numeroXML(n))</v></c>" }
            return "<c r=\"\(lettera(i))\(r)\" t=\"inlineStr\"\(s)><is><t xml:space=\"preserve\">\(xml(testo(v)))</t></is></c>"
        }
        var x = "<row r=\"1\">" + c.indices.map { cella(c[$0].nome, 1, $0, 1) }.joined() + "</row>"
        for (j, rg) in righe.enumerated() {
            x += "<row r=\"\(j + 2)\">" + c.indices.map { i in
                let v: Any? = i < rg.count ? rg[i] : nil
                return cella(v, j + 2, i, c[i].euro && numero(v) != nil ? 2 : 0)
            }.joined() + "</row>"
        }
        if c.contains(where: \.euro), !righe.isEmpty {
            let n = righe.count + 2, et = c.firstIndex { !$0.euro }
            x += "<row r=\"\(n)\">" + c.indices.map { i in
                c[i].euro ? "<c r=\"\(lettera(i))\(n)\" s=\"3\"><f>SUM(\(lettera(i))2:\(lettera(i))\(n - 1))</f></c>" : i == et ? cella("Totale", n, i, 1) : ""
            }.joined() + "</row>"
        }
        let formato = dec ? "#,##0.00\" €\"" : "#,##0\" €\""
        var foglio = nome.components(separatedBy: CharacterSet(charactersIn: "[]:*?/\\")).joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: "' ").union(.whitespacesAndNewlines))
        foglio = foglio.isEmpty ? "Foglio" : String(foglio.prefix(31))
        let larghe = c.indices.map { i in
            min(48, max(10, c[i].nome.count + 2, righe.map { r in (i < r.count ? testo(r[i]) : "").count + 2 }.max() ?? 0))
        }
        let testa = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>"
        let parti: [(String, String)] = [
            ("[Content_Types].xml", testa + "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/><Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/><Override PartName=\"/xl/styles.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml\"/></Types>"),
            ("_rels/.rels", testa + "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>"),
            ("xl/workbook.xml", testa + "<workbook xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"><sheets><sheet name=\"\(xml(foglio))\" sheetId=\"1\" r:id=\"rId1\"/></sheets></workbook>"),
            ("xl/_rels/workbook.xml.rels", testa + "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet1.xml\"/><Relationship Id=\"rId2\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles\" Target=\"styles.xml\"/></Relationships>"),
            ("xl/styles.xml", testa + "<styleSheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\"><numFmts count=\"1\"><numFmt numFmtId=\"164\" formatCode=\"\(xml(formato))\"/></numFmts><fonts count=\"2\"><font><sz val=\"11\"/><name val=\"Calibri\"/></font><font><b/><sz val=\"11\"/><name val=\"Calibri\"/></font></fonts><fills count=\"2\"><fill><patternFill patternType=\"none\"/></fill><fill><patternFill patternType=\"gray125\"/></fill></fills><borders count=\"1\"><border/></borders><cellStyleXfs count=\"1\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\"/></cellStyleXfs><cellXfs count=\"4\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\"/><xf numFmtId=\"0\" fontId=\"1\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyFont=\"1\"/><xf numFmtId=\"164\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyNumberFormat=\"1\"/><xf numFmtId=\"164\" fontId=\"1\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyNumberFormat=\"1\" applyFont=\"1\"/></cellXfs><cellStyles count=\"1\"><cellStyle name=\"Normal\" xfId=\"0\" builtinId=\"0\"/></cellStyles></styleSheet>"),
            ("xl/worksheets/sheet1.xml", testa + "<worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\"><cols>" + larghe.enumerated().map { "<col min=\"\($0.offset + 1)\" max=\"\($0.offset + 1)\" width=\"\($0.element)\" customWidth=\"1\"/>" }.joined() + "</cols><sheetData>\(x)</sheetData></worksheet>"),
        ]
        return zip(parti)
    }

    /// La colonna come la scrive Excel: A … Z, AA, AB … (13 dic, debug: nel mockup dopo la Z venivano «[», «\»…).
    static func lettera(_ i: Int) -> String {
        var n = i + 1, s = ""
        while n > 0 { let r = (n - 1) % 26; s = String(Character(Unicode.Scalar(UInt8(65 + r)))) + s; n = (n - 1) / 26 }
        return s
    }

    /// Un numero vero (non un sì/no, non infinito né NaN).
    private static func numero(_ v: Any?) -> Double? {
        guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue.isFinite else { return nil }
        return n.doubleValue
    }
    private static func numeroXML(_ d: Double) -> String {
        if d == d.rounded(), abs(d) < 1e15 { return String(Int64(d)) }
        return String(d)
    }
    /// Il testo di una cella: i sì/no come «sì»/«no», null vuoto.
    private static func testo(_ v: Any?) -> String {
        guard let v, !(v is NSNull) else { return "" }
        if let s = v as? String { return s }
        if let n = v as? NSNumber { return CFGetTypeID(n) == CFBooleanGetTypeID() ? (n.boolValue ? "sì" : "no") : n.stringValue }
        return String(describing: v)
    }
    /// Il testo dentro l'XML: & < > " e via i caratteri di controllo (Excel non apre un file che li contiene).
    private static func xml(_ s: String) -> String {
        var o = ""
        for u in s.unicodeScalars {
            switch u {
            case "&": o += "&amp;"
            case "<": o += "&lt;"
            case ">": o += "&gt;"
            case "\"": o += "&quot;"
            case "\t", "\n", "\r": o.unicodeScalars.append(u)
            default: if u.value >= 0x20 && u.value != 0xFFFE && u.value != 0xFFFF { o.unicodeScalars.append(u) }
            }
        }
        return o
    }

    /// Lo zip più semplice (senza compressione), come `zipStore` del mockup.
    private static func zip(_ parti: [(String, String)]) -> Data {
        var tavola = [UInt32](repeating: 0, count: 256)
        for n in 0..<256 { var c = UInt32(n); for _ in 0..<8 { c = c & 1 != 0 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }; tavola[n] = c }
        func crc(_ d: Data) -> UInt32 { var c: UInt32 = 0xFFFF_FFFF; for b in d { c = tavola[Int((c ^ UInt32(b)) & 0xFF)] ^ (c >> 8) }; return c ^ 0xFFFF_FFFF }
        func u16(_ v: Int) -> [UInt8] { [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF)] }
        func u32(_ v: UInt32) -> [UInt8] { [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF), UInt8((v >> 16) & 0xFF), UInt8((v >> 24) & 0xFF)] }
        // a pezzi (una catena lunga di «+» fa penare il controllo dei tipi del compilatore)
        func scrivi(_ d: inout Data, _ pezzi: [[UInt8]]) { for p in pezzi { d.append(contentsOf: p) } }
        var corpo = Data(), centro = Data()
        for (nome, testo) in parti {
            let n = Data(nome.utf8), d = Data(testo.utf8), c = crc(d), dim = UInt32(d.count), pos = UInt32(corpo.count)
            scrivi(&corpo, [u32(0x0403_4B50), u16(20), u16(0x0800), u16(0), u16(0), u16(0x21), u32(c), u32(dim), u32(dim), u16(n.count), u16(0)])
            corpo.append(n)
            corpo.append(d)
            scrivi(&centro, [u32(0x0201_4B50), u16(20), u16(20), u16(0x0800), u16(0), u16(0), u16(0x21), u32(c), u32(dim), u32(dim)])
            scrivi(&centro, [u16(n.count), u16(0), u16(0), u16(0), u16(0), u32(0), u32(pos)])
            centro.append(n)
        }
        var fine = Data()
        scrivi(&fine, [u32(0x0605_4B50), u16(0), u16(0), u16(parti.count), u16(parti.count), u32(UInt32(centro.count)), u32(UInt32(corpo.count)), u16(0)])
        return corpo + centro + fine
    }
}

// MARK: - SCANSIONA: la fotocamera a schermo pieno sopra l'app (come `#camJ` del mockup), la X nel cerchio per chiudere

struct ScannerApp: View {
    /// Il codice letto, o nil (X).
    let fine: (String?) -> Void
    private let tinta = Color.ciano
    @State private var letto: String?
    @State private var pronto = false                // il permesso della fotocamera chiesto (la prima volta)
    @State private var chiuso = false
    @Environment(\.sezioneDietro) private var dietro

    var body: some View { let _ = RegistaTocco.conta("ScannerApp");
        VStack(spacing: 0) {
            HStack {
                Text("SCANSIONA").font(.system(size: 13, weight: .bold, design: .monospaced)).tracking(3).foregroundStyle(tinta)
                Spacer()
                Button { Suoni.tocco(); chiudi(nil) } label: { TondoX(tinta: tinta) }
                    .buttonStyle(StileStark())
                    .accessibilityLabel("Chiudi")
            }
            .padding(.horizontal, 16)
            .frame(height: 44)
            mirino
                .padding(.top, 6).padding(.horizontal, 16).padding(.bottom, 24)
        }
        .background(Color(red: 5 / 255, green: 8 / 255, blue: 9 / 255).ignoresSafeArea())
        .task {
            if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined { _ = await AVCaptureDevice.requestAccess(for: .video) }
            pronto = true
        }
    }

    private var puoLeggere: Bool { DataScannerViewController.isSupported && DataScannerViewController.isAvailable }

    private var mirino: some View {
        ZStack {
            RadialGradient(colors: [Color(red: 26 / 255, green: 42 / 255, blue: 46 / 255), Color(red: 7 / 255, green: 11 / 255, blue: 12 / 255)],
                           center: UnitPoint(x: 0.4, y: 0.35), startRadius: 0, endRadius: 420)
            if pronto && puoLeggere {
                LettoreCodici(attivo: letto == nil && !chiuso && !dietro, simbologie: LettoreCodici.tutte) { codice in leggi(codice) }
            } else if pronto {
                AvvisoJarvis(testo: "La fotocamera non può leggere i codici qui, Sir: permesso negato o dispositivo senza fotocamera.", errore: true)
                    .padding(24)                                                     // 15.0 (20)
            }
            GeometryReader { g in
                AngoliScanner()
                    .stroke(tinta, style: StrokeStyle(lineWidth: 2))
                    .padding(.horizontal, g.size.width * 0.22).padding(.vertical, g.size.height * 0.22)
                    .shadow(color: letto != nil ? tinta : .clear, radius: 8)
            }
            .allowsHitTesting(false)
            VStack {
                Spacer()
                Text(letto.map { "LETTO · \($0)" } ?? "INQUADRI IL CODICE")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced)).tracking(2).foregroundStyle(tinta)
                    .lineLimit(1).truncationMode(.middle).padding(.horizontal, 16)
                    .padding(.bottom, 18)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(red: 18 / 255, green: 35 / 255, blue: 42 / 255), lineWidth: 1))
    }

    /// Letto: il bagliore e «LETTO · …», poi (0,65 s) si torna all'app col codice, come il mockup.
    private func leggi(_ codice: String) {
        guard letto == nil, !chiuso else { return }
        letto = codice
        Suoni.pronto()
        Task {
            try? await Task.sleep(for: .milliseconds(650))
            chiudi(codice)
        }
    }

    private func chiudi(_ r: String?) {
        guard !chiuso else { return }
        chiuso = true
        fine(r)
    }
}

/// Gli angoli del mirino dello scanner: 22 punti per lato, come `.cam-v::before` del mockup (`.mirino .angoli` di MARK XV).
private struct AngoliScanner: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let l: CGFloat = 22
        p.move(to: CGPoint(x: r.minX, y: r.minY + l)); p.addLine(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + l, y: r.minY))
        p.move(to: CGPoint(x: r.maxX - l, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + l))
        p.move(to: CGPoint(x: r.maxX, y: r.maxY - l)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX - l, y: r.maxY))
        p.move(to: CGPoint(x: r.minX + l, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY - l))
        return p
    }
}
