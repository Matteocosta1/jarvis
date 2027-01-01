#if DEBUG && os(iOS)
import ActivityKit
import Combine
import Foundation
import QuartzCore
import SwiftUI
import UIKit
import WebKit

// MARK: - IL BANCO DEL TOCCO · IL WORKSHOP CHE SI PROVA DA SOLO (30 dic 2026; solo ramo claude/tocco-dopo)
// Le risposte sono quelle vere di jarvis-app (RaccontoWorkshop.swift, scritte da tools/tocco/workshop/racconta.mjs), coi loro tempi: al posto della rete
// c'è FintoWorkshop. Le dita sono quelle del simulatore. Ogni riga ha «ok»: vero o falso.

/// La funzione jarvis-app, finta: quello che l'app chiede riceve quello che il server vero ha risposto a quel punto del lavoro.
nonisolated final class FintoWorkshop: URLProtocol, @unchecked Sendable {
    private struct Riga { let azione: String; let t: Double; let testo: String; let ora: Double }
    private struct Giro { let scena: String; let da: Double; let inizio: Date }
    private static let serratura = NSLock()
    nonisolated(unsafe) private static var scene: [String: [Riga]] = [:]
    nonisolated(unsafe) private static var giri: [String: Giro] = [:]                 // progetto → il lavoro in corso (o l'ultimo)
    nonisolated(unsafe) private static var prima: [String: Giro] = [:]                // progetto → l'ultimo lavoro finito
    nonisolated(unsafe) private static var ordine: [String] = []
    nonisolated(unsafe) private static var via: Set<String> = []
    nonisolated(unsafe) private static var pronti: [String: [String: Any]] = [:]
    nonisolated(unsafe) private static var voci: [String: Bool] = [:]
    nonisolated(unsafe) private static var leve: [Int: Bool] = [:]
    nonisolated(unsafe) private static var partito = Date()
    nonisolated(unsafe) private static var finisce: [String: Double] = [:]            // scena → il primo «stato» a lavoro finito
    nonisolated(unsafe) private static var richieste: [[String: Any]] = []
    private static let progetto = ["crea": "magazzino", "prova": "magazzino", "modifica": "magazzino", "rompe": "magazzino", "nonfinita": "listino", "correggi": "listino",
                                   "daprovare": "vetrina", "provadopo": "vetrina"]

    static func parti() {
        serratura.lock()
        defer { serratura.unlock() }
        guard scene.isEmpty else { return }
        for r in RaccontoWorkshop.testo.split(separator: "\n") {
            guard let d = (try? JSONSerialization.jsonObject(with: Data(r.utf8))) as? [String: Any], let s = d["scena"] as? String, let a = d["azione"] as? String, let o = d["risposta"],
                  let j = try? JSONSerialization.data(withJSONObject: o) else { continue }
            scene[s, default: []].append(Riga(azione: a, t: ((d["t"] as? NSNumber)?.doubleValue ?? 0) / 1000, testo: String(decoding: j, as: UTF8.self), ora: ((d["ora"] as? NSNumber)?.doubleValue ?? 0) / 1000))
            // 1 gen: il file nuovo si dà da quando il server dice finito, come quello vero (li scrive insieme). Prima c'erano 0,8 secondi in mezzo
            // e la pagina restava quella vecchia: `ws-modificata` rossa per questo (giro 53074753127)
            if a == "stato", finisce[s] == nil, let p = (o as? [String: Any])?["app"] as? [String: Any], !(p["lavora"] is [String: Any]), p["stato"] as? String != "costruzione" {
                finisce[s] = ((d["t"] as? NSNumber)?.doubleValue ?? 0) / 1000
            }
        }
        partito = Date()
        _ = URLProtocol.registerClass(FintoWorkshop.self)
    }
    /// Quello che l'app ha chiesto finora (per una sola azione).
    static func chieste(_ azione: String) -> [[String: Any]] {
        serratura.lock()
        defer { serratura.unlock() }
        return richieste.filter { $0["azione"] as? String == azione }
    }
    /// Un progetto tolto dal racconto (la FUCINA mostra prima quella di stanotte: per vedere l'arancione non deve esserci).
    static func togli(_ id: String) { serratura.lock(); defer { serratura.unlock() }; via.insert(id) }
    static func quanteScene() -> Int { serratura.lock(); defer { serratura.unlock() }; return scene.count }

    override class func canInit(with request: URLRequest) -> Bool { request.url?.path.hasSuffix("/functions/v1/jarvis-app") == true }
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
        Thread.sleep(forTimeInterval: 0.06)                                       // la rete
        let r = Self.rispondi(corpo), d = (try? JSONSerialization.data(withJSONObject: r)) ?? Data("{}".utf8)
        guard let u = request.url, let h = HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]) else { return }
        client?.urlProtocol(self, didReceive: h, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: d)
        client?.urlProtocolDidFinishLoading(self)
    }

    /// Le date del racconto spostate a oggi: il lavoro è cominciato quando l'app l'ha chiesto.
    private static func sposta(_ t: String, _ di: Double) -> String {
        guard let re = try? NSRegularExpression(pattern: "\\d{4}-\\d\\d-\\d\\dT\\d\\d:\\d\\d:\\d\\d\\.\\d{3}Z") else { return t }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let n = NSMutableString(string: t)
        for m in re.matches(in: t, range: NSRange(location: 0, length: n.length)).reversed() {
            guard let d = f.date(from: n.substring(with: m.range)) else { continue }
            n.replaceCharacters(in: m.range, with: f.string(from: d.addingTimeInterval(di)))
        }
        return n as String
    }
    /// La risposta di quell'azione, dopo tanti secondi di quel lavoro.
    private static func pezzo(_ scena: String, _ azione: String, _ secondi: Double, _ inizio: Date) -> [String: Any] {
        let v = (scene[scena] ?? []).enumerated().filter { $0.element.azione == azione }
        guard let q = v.last(where: { $0.element.t <= secondi }) ?? v.first else { return ["errore": "nel racconto non c'è"] }
        let chiave = "\(scena)/\(q.offset)/\(inizio.timeIntervalSince1970)"
        if let p = pronti[chiave] { return p }
        let r = q.element, t = sposta(r.testo, inizio.timeIntervalSince1970 - (r.ora - r.t))
        let o = (try? JSONSerialization.jsonObject(with: Data(t.utf8))) as? [String: Any] ?? [:]
        pronti[chiave] = o
        return o
    }
    private static func fine(_ g: Giro) -> Double { finisce[g.scena] ?? (scene[g.scena] ?? []).map(\.t).max() ?? 0 }
    private static func passati(_ g: Giro) -> Double { CACurrentMediaTime() - g.da }
    private static func finito(_ g: Giro) -> Bool { passati(g) >= fine(g) }
    /// Il lavoro coi file veri: quello di adesso se è finito, se no quello di prima.
    private static func fatto(_ id: String) -> Giro? { giri[id].flatMap { finito($0) ? $0 : prima[id] } }
    private static func comincia(_ scena: String) -> [String: Any] {
        guard let id = progetto[scena] else { return ["errore": "scena sconosciuta"] }
        if let g = giri[id], finito(g) { prima[id] = g }
        let g = Giro(scena: scena, da: CACurrentMediaTime(), inizio: Date())
        giri[id] = g
        via.remove(id)
        ordine.removeAll { $0 == id }
        ordine.append(id)
        return pezzo(scena, "avvio", 0, g.inizio)
    }

    private static func rispondi(_ c: [String: Any]) -> [String: Any] {
        serratura.lock()
        defer { serratura.unlock() }
        richieste.append(c)
        let azione = c["azione"] as? String ?? "", id = c["id"] as? String ?? "", testo = ((c["descrizione"] ?? c["richiesta"]) as? String ?? "").lowercased()
        switch azione {
        case "elenco":
            var o = pezzo("base", "elenco", 0, partito)
            var app = (o["app"] as? [[String: Any]] ?? []).filter { !via.contains($0["id"] as? String ?? "") }
            for k in ordine where !via.contains(k) {
                guard let g = giri[k], let v = pezzo(g.scena, "elenco", passati(g), g.inizio)["app"] as? [[String: Any]], let r = v.first(where: { $0["id"] as? String == k }) else { continue }
                app.insert(r, at: 0)
            }
            o["app"] = app
            o["automazioni"] = (o["automazioni"] as? [[String: Any]] ?? []).map { a in
                var x = a
                if let n = (a["id"] as? NSNumber)?.intValue, let su = leve[n] { x["accesa"] = su }
                return x
            }
            return o
        case "crea":
            return comincia(testo.contains("listino") ? "nonfinita" : testo.contains("vetrina") ? "daprovare" : "crea")
        case "prova": return comincia(id == "vetrina" ? "provadopo" : "prova")
        case "correggi": return comincia("correggi")
        case "modifica": return comincia(testo.contains("gigante") ? "rompe" : "modifica")
        case "stato":
            guard let g = giri[id] else { return pezzo("base", "leggi", 0, partito) }
            return pezzo(g.scena, "stato", passati(g), g.inizio)
        case "leggi", "versioni":
            if id == "mostra" { return pezzo("base", azione, 0, partito) }
            guard let g = fatto(id) else { return ["errore": "l'app non ha ancora una versione"] }
            return pezzo(g.scena, azione, 999, g.inizio)
        case "auto_prova": return pezzo("base", "auto_prova", 0, partito)
        case "auto_accendi":
            let n = (c["id"] as? NSNumber)?.intValue ?? 0
            leve[n] = c["accesa"] as? Bool ?? true
            let v = pezzo("base", "elenco", 0, partito)["automazioni"] as? [[String: Any]] ?? []
            guard var a = v.first(where: { ($0["id"] as? NSNumber)?.intValue == n }) else { return ["errore": "automazione non trovata"] }
            a["accesa"] = leve[n]
            return ["automazione": a]
        case "ch_voci", "ch_voce":
            var o = pezzo("base", "ch_voci", 0, partito)
            var v = o["voci"] as? [String: Any] ?? [:]
            if let k = c["voce"] as? String, let su = c["accesa"] as? Bool { voci[k] = su }
            for (k, su) in voci { v[k] = su }
            o["voci"] = v
            return o
        case "idee": return ["idee": [["nome": "Spese studio", "frase": "segnare le spese dello studio col totale del mese", "tipo": "APP"], ["nome": "Denim", "frase": "mostrare i custom su denim", "tipo": "PORTFOLIO"],
                                      ["nome": "Foto leggere", "frase": "ridurre le foto di una cartella", "tipo": "PROGRAMMA"]], "costo": 0.001]
        case "elimina": via.insert(id); return ["ok": true]
        case "salva_dati", "guarda", "isola": return ["ok": true]
        default: return ["errore": "il robot non risponde a «\(azione)»"]
        }
    }
}

private struct Pezzo { let tipo: Int, nome: String, rett: CGRect }
private final class Corre { var si = true }

/// Dove comincia la tastiera di iOS (infinito: chiusa).
private final class TastieraIOS {
    static let sola = TastieraIOS()
    private(set) var alto: CGFloat = .infinity
    private var segni: [any NSObjectProtocol] = []
    func guarda() {
        guard segni.isEmpty else { return }
        for n in [UIResponder.keyboardDidShowNotification, UIResponder.keyboardDidChangeFrameNotification, UIResponder.keyboardDidHideNotification] {
            segni.append(NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { q in
                let r = (q.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue, chiusa = q.name == UIResponder.keyboardDidHideNotification
                MainActor.assumeIsolated {
                    let sotto = FasciaAlta.finestra?.bounds.height ?? 852
                    TastieraIOS.sola.alto = chiusa || r == nil || (r?.minY ?? 0) >= sotto - 4 ? .infinity : (r?.minY ?? .infinity)
                }
            })
        }
    }
    static func chiudi() { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
}

extension RegistaTocco {
    private func attendi(_ massimo: Double, _ f: () -> Bool) async -> Double? {
        let t0 = CACurrentMediaTime()
        while CACurrentMediaTime() - t0 < massimo {
            if f() { return CACurrentMediaTime() - t0 }
            await dormi(0.02)
        }
        return nil
    }
    private func ms(_ s: Double?) -> Int { s.map { Int(($0 * 1000).rounded()) } ?? -1 }
    private func centro(_ r: CGRect) -> CGPoint { CGPoint(x: r.midX, y: r.midY) }
    private func zitto() async {
        guard let g = ganci else { return }
        if await attendi(6, { g.jarvis.fase == .attesa }) == nil { g.jarvis.interrompi(); _ = await attendi(3) { g.jarvis.fase == .attesa } }
    }
    /// Una frase detta a JARVIS con la sezione davanti: cosa risponde (nil: la sezione non l'ha presa).
    @discardableResult
    private func dico(_ frase: String, _ deve: String = "") async -> String? {
        await zitto()
        let t0 = CACurrentMediaTime(), risposta = await Regia.condivisa.subito(frase)
        esito("ws-voce", ["ok": risposta != nil && (deve.isEmpty || risposta?.range(of: deve, options: .caseInsensitive) != nil), "frase": frase, "risposta": risposta ?? "-", "ms": Int((CACurrentMediaTime() - t0) * 1000)])
        return risposta
    }
    private func censisci(_ nome: String) async -> [Pezzo] {
        await comanda(["censimento": nome], attesa: 60)
        guard let d = try? Data(contentsOf: Self.cartella.appendingPathComponent("censimento-\(nome).json")), let v = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]] else { return [] }
        return v.compactMap { e in
            guard let n = e["n"] as? String, let t = (e["t"] as? NSNumber)?.intValue, let f = (e["f"] as? [NSNumber])?.map({ $0.doubleValue }), f.count == 4 else { return nil }
            return Pezzo(tipo: t, nome: n, rett: CGRect(x: f[0], y: f[1], width: f[2], height: f[3]))
        }
    }
    private var schermo: CGRect { FasciaAlta.finestra?.bounds ?? CGRect(x: 0, y: 0, width: 393, height: 852) }
    /// Il più piccolo che si chiama così (intero, o l'inizio), dentro lo schermo.
    private func trova(_ v: [Pezzo], _ nome: String, inizio: Bool = false, tasto: Bool = true) -> CGRect? {
        let buoni: [Pezzo] = v.filter { p in
            guard !tasto || p.tipo == 9, p.rett.width > 4, schermo.contains(CGPoint(x: p.rett.midX, y: p.rett.midY)) else { return false }
            // i TastoComando si scrivono in maiuscolo: il nome si confronta senza guardarle
            return inizio ? p.nome.range(of: nome, options: [.anchored, .caseInsensitive]) != nil : p.nome.compare(nome, options: .caseInsensitive) == .orderedSame
        }
        return buoni.min { $0.rett.width * $0.rett.height < $1.rett.width * $1.rett.height }?.rett
    }
    private func ce(_ v: [Pezzo], _ testo: String) -> Bool { v.contains { $0.nome.range(of: testo, options: [.caseInsensitive, .diacriticInsensitive]) != nil && $0.rett.intersects(schermo) } }
    private func foto(_ nome: String) async { await comanda(["foto": "ws-" + nome]) }
    private func progetto(_ id: String) -> ProgettoApp? { OfficinaApp.condivisa.progetti.first { $0.id == id } }

    /// La pagina che scorre sotto il dito: quanto è scesa e se si muove ancora (31 dic: un tocco dato mentre si muove iOS lo usa per fermarla).
    private func scorre() -> (y: CGFloat, fondo: CGFloat, si: Bool)? {
        func cerca(_ v: UIView) -> UIScrollView? {
            if v.isHidden || v.alpha < 0.05 { return nil }
            if let s = v as? UIScrollView, s.bounds.height > 500, s.bounds.width > 300, s.contentSize.height > s.bounds.height + 40, s.panGestureRecognizer.isEnabled, s.window != nil {
                let r = s.convert(s.bounds, to: nil)
                if r.minX < 40, r.maxX > 300 { return s }
            }
            for x in v.subviews.reversed() { if let s = cerca(x) { return s } }
            return nil
        }
        guard let w = FasciaAlta.finestra, let s = cerca(w) else { return nil }
        let alto: CGFloat = s.adjustedContentInset.top, basso: CGFloat = s.adjustedContentInset.bottom
        let y: CGFloat = s.contentOffset.y + alto
        let lunga: CGFloat = s.contentSize.height + alto + basso
        let mossa: Bool = s.isDragging || s.isTracking || s.isDecelerating
        return (y, lunga - s.bounds.height, mossa)
    }
    /// Aspetta che la pagina sia ferma; dice quanto ci ha messo.
    private func pagFerma(_ dopo: String) async {
        let y0 = scorre()?.y ?? -1, t = await attendi(5) { !(self.scorre()?.si ?? false) }
        await dormi(0.15)
        let s = scorre()
        segna("R", "pagina ferma dopo \(dopo): \(ms(t)) ms, da \(Int(y0)) a \(Int(s?.y ?? -1)) di \(Int(s?.fondo ?? -1))")
    }

    /// Tocca un tasto per nome; se è più giù (o più su) scorre finché non lo vede. Falso: non c'è.
    @discardableResult
    private func premi(_ nome: String, inizio: Bool = false, tasto: Bool = true, scorri: Bool = false, _ prova: String) async -> Bool {
        for giro in 0..<(scorri ? 7 : 2) {
            let v = await censisci("ws")
            let alto = TastieraIOS.sola.alto
            if let r = trova(v, nome, inizio: inizio, tasto: tasto), r.midY >= alto {
                esito("ws-tocco", ["ok": false, "tasto": nome, "prova": prova, "perché": "sta sotto la tastiera", "dove": "\(Int(r.minX)),\(Int(r.minY)) \(Int(r.width))×\(Int(r.height))", "tastiera": Int(alto)])
                await foto("coperto-" + prova)
                TastieraIOS.chiudi()
                await dormi(0.8)
                continue
            }
            if var r = trova(v, nome, inizio: inizio, tasto: tasto), r.midY > (scorri ? 110 : 60), r.midY < schermo.height - 24 {     // la testata (‹ Workshop, Chiudi) sta a 80 punti
                for _ in 0..<5 where giro > 0 {                                     // 31 dic: dopo uno scorrimento la pagina si muoveva ancora: il dito cadeva 30 punti più in là, o la fermava e basta
                    await dormi(0.5)
                    guard let q = trova(await censisci("ws"), nome, inizio: inizio, tasto: tasto) else { break }
                    let ferma: Bool = abs(q.midY - r.midY) < 2
                    r = q
                    if ferma { break }
                }
                Self.fermoMax = 0
                await tocco(centro(r))
                await dormi(0.45)
                esito("ws-tocco", ["ok": Self.fermoMax < 0.45, "tasto": nome, "prova": prova, "dove": "\(Int(r.minX)),\(Int(r.minY)) \(Int(r.width))×\(Int(r.height))", "ferma-ms": ms(Self.fermoMax)])
                return true
            }
            guard scorri else { await dormi(0.5); continue }
            let giu: Bool = giro < 4
            await dita([Self.strada(CGPoint(x: 350, y: giu ? 640 : 300), CGPoint(x: 350, y: giu ? 400 : 640), durata: 0.35, fermo: (0.02, 0.3))])
            await pagFerma("trascinata")
        }
        esito("ws-tocco", ["ok": false, "tasto": nome, "prova": prova, "perché": "non lo trovo"])
        await foto("manca-" + prova)
        return false
    }
    private func inCima() async {
        if TastieraIOS.sola.alto < 9999 { segna("R", "la tastiera era ancora aperta"); TastieraIOS.chiudi(); await dormi(0.8) }
        for _ in 0..<5 {
            await dita([Self.strada(CGPoint(x: 350, y: 260), CGPoint(x: 350, y: 700), durata: 0.16)])
            await pagFerma("in cima")
            if (scorre()?.y ?? 0) < 4 { break }
        }
    }

    /// Chi ha la tastiera: ci si scrive dentro come farebbe lei.
    private static func primo(_ v: UIView) -> UIView? {
        if v.isFirstResponder { return v }
        for s in v.subviews { if let t = primo(s) { return t } }
        return nil
    }
    private func batti(_ testo: String) async -> Bool {
        var campo: (any UIKeyInput)?
        for _ in 0..<40 {
            for s in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) { for w in s.windows { if let c = Self.primo(w) as? any UIKeyInput { campo = c } } }
            if campo != nil { break }
            await dormi(0.05)
        }
        guard let campo else { return false }
        for c in testo { campo.insertText(String(c)); await dormi(0.012) }
        return true
    }

    /// Aspetta che il progetto arrivi in fondo, fotografando ogni passo nuovo. Restituisce i passi visti.
    private func segui(_ id: String, _ nome: String, massimo: Double, foto fotografa: Bool = true) async -> [String] {
        let t0 = CACurrentMediaTime()
        var visti: [String] = [], cominciato = false
        Self.fermoMax = 0
        while CACurrentMediaTime() - t0 < massimo {
            guard let a = progetto(id) else { await dormi(0.1); continue }
            if a.alLavoro { cominciato = true }
            let q = a.alLavoro ? a.passoOra : (a.pronta ? "Pronta" : a.daProvare ? "Da provare" : "Non finita")
            if cominciato || !a.alLavoro, visti.last != q {
                visti.append(q)
                await dormi(0.9)
                if fotografa { await foto(nome + "-" + String(visti.count) + "-" + q.lowercased().replacingOccurrences(of: " ", with: "-")) }
            }
            if cominciato, !a.alLavoro { break }
            await dormi(0.1)
        }
        esito("ws-segui", ["ok": cominciato && Self.fermoMax < 0.5, "lavoro": nome, "passi": visti, "secondi": Int(CACurrentMediaTime() - t0), "ferma-ms": ms(Self.fermoMax)])
        return visti
    }

    @discardableResult
    private func apriWorkshop(_ prova: String) async -> Bool {
        guard let g = ganci else { return false }
        await zitto()
        Self.fermoMax = 0
        let t0 = CACurrentMediaTime(), presa: Bool = g.jarvis.comandoScritto("apri il workshop")
        let su = await attendi(8) { g.pila.voceDavanti?.sezione.nome == "Workshop" }
        let pieno = await attendi(8) { OfficinaApp.condivisa.caricato && OfficinaApp.condivisa.errore == nil }
        await dormi(1.2)
        let ok: Bool = presa && su != nil && pieno != nil
        esito("ws-apre", ["ok": ok && Self.fermoMax < 0.5, "prova": prova, "presa": presa, "davanti": g.pila.voceDavanti?.sezione.nome ?? "-", "ms": Int((CACurrentMediaTime() - t0) * 1000), "ferma-ms": ms(Self.fermoMax),
                          "errore": OfficinaApp.condivisa.errore ?? "-"])
        return ok
    }
    private func chiudiWorkshop() async {
        ganci?.chiudiSezioni()
        await dormi(1)
    }
    private func ologramma(_ v: [Pezzo]) -> CGRect? { v.first { $0.nome.hasPrefix("Ologramma, prova") && $0.rett.height > 120 }?.rett }

    /// Tutto il giro, col dito.
    func provaWorkshop(_ quale: String) async {
        guard let g = ganci else { return }
        FintoWorkshop.parti()
        TastieraIOS.sola.guarda()
        esito("ws-racconto", ["ok": FintoWorkshop.quanteScene() == 9, "scene": FintoWorkshop.quanteScene()])
        UserDefaults.standard.set(0, forKey: SezioneOlo.app.chiave)
        guard await apriWorkshop("prima") else { await foto("non-si-apre"); return }
        await foto("a1-elenco")
        switch quale {
        case "corsa": await wsCorsa(); return
        case "isola": await wsIsola(); return
        case "fondo": await wsFondo(); return
        case "scorri": await wsScorri(); return
        case "nera": await wsNera(); return
        default: break
        }

        // 1 · CREA col dito: il campo, la tastiera, il tasto
        _ = await premi("Descrizione della nuova app", tasto: false, scorri: true, "campo")
        let scritto = await batti("un'app per i lotti in magazzino, con pezzi, prezzo e il totale in euro")
        await dormi(0.6)
        await foto("a2-scritta")
        var v = await censisci("ws-scritta")
        esito("ws-capito", ["ok": scritto && ce(v, "CAPITO APP"), "scritto": scritto])
        for n in ["Crea", "Detta", "Stanotte"] {
            let r = trova(v, n)
            esito("ws-sopra-tastiera", ["ok": r.map { $0.maxY <= TastieraIOS.sola.alto && $0.minY > 100 } ?? false, "tasto": n, "sotto": r.map { Int($0.maxY) } ?? -1, "tastiera": TastieraIOS.sola.alto.isFinite ? Int(TastieraIOS.sola.alto) : -1])
        }
        _ = await premi("Crea", scorri: true, "crea")
        esito("ws-richiesta", ["ok": FintoWorkshop.chieste("crea").count == 1, "crea": "\(FintoWorkshop.chieste("crea").first ?? [:])"])
        await dormi(0.6)
        await foto("a3-dopo-crea")
        v = await censisci("ws-dopo-crea")
        esito("ws-riquadro-in-vista", ["ok": ce(v, "Ci lavoro, Sir") && ce(v, "Passo: ") && !(TastieraIOS.sola.alto < 9999)])
        await inCima()
        _ = await premi("FUCINA", "fucina")                                          // FUCINA davanti mentre lavora
        let passi = await segui("magazzino", "b", massimo: 60)
        esito("ws-crea", ["ok": passi.last == "Pronta" && passi.contains(where: { $0.hasPrefix("Correggo") }), "passi": passi])
        await dormi(1)
        await foto("b-fine")
        v = await censisci("ws-fine")
        esito("ws-pronta", ["ok": ce(v, "Pronta: Magazzino. 11 prove su 11") && trova(v, "APRI") != nil, "apri": trova(v, "APRI") != nil])

        // 2 · la si apre dal tasto del riquadro; il dock ha sei tasti, tutti dentro e abbastanza grandi
        _ = await premi("APRI", scorri: true, "apri")
        _ = await attendi(6) { AppAperta.torna != nil }
        await dormi(1.6)
        await foto("c1-aperta")
        v = await censisci("ws-dock")
        for n in ["Voce", "Modifica", "Prove", "Versioni", "Pubblica", "Codice"] {
            let r = trova(v, n)
            esito("ws-dock", ["ok": r.map { $0.minX >= 4 && $0.maxX <= schermo.width - 4 && $0.height >= 44 && $0.width >= 44 } ?? false, "tasto": n, "dove": r.map { "\(Int($0.minX)),\(Int($0.minY)) \(Int($0.width))×\(Int($0.height))" } ?? "-"])
        }
        // PROVE: il foglio, una pillola toccata, PROVA
        _ = await premi("Prove", "prove")
        await dormi(0.6)
        await foto("c2-prove")
        v = await censisci("ws-prove")
        esito("ws-foglio-prove", ["ok": ce(v, "11 SU 11") && ce(v, "GIRI") && ce(v, "TEMPO") && ce(v, "COSTO") && trova(v, "Prova") != nil && trova(v, "Correggi") == nil, "correggi": trova(v, "Correggi") != nil])
        _ = await premi("Somma due lotti, passata", "pillola")
        await foto("c3-pillola")
        v = await censisci("ws-pillola")
        esito("ws-pillola", ["ok": ce(v, "Dalla sua richiesta: fatto e ricontrollato coi numeri")])
        _ = await premi("Prova", "prova")
        _ = await attendi(4) { self.progetto("magazzino")?.lavora != nil }
        await dormi(1.2)
        await foto("c4-riprova")
        v = await censisci("ws-riprova")
        esito("ws-riprova", ["ok": ce(v, "La provo, Sir.") && ce(v, "Passo: prova") && trova(v, "Prova") == nil, "lavora": progetto("magazzino")?.lavora != nil])
        _ = await attendi(20) { self.progetto("magazzino")?.lavora == nil }
        await dormi(2)
        await foto("c5-riprovata")
        await tocco(CGPoint(x: 196, y: 150))                                                    // fuori dal foglio: si chiude
        await dormi(0.7)

        // MODIFICA: il foglio si chiude mentre lavora, la versione di prima si usa, poi arriva quella nuova
        _ = await premi("Modifica", "modifica")
        let scritta = await batti("fondo chiaro")
        await dormi(0.4)
        await foto("d1-modifica")
        v = await censisci("ws-applica")
        let ap = trova(v, "Applica")
        esito("ws-sopra-tastiera", ["ok": ap.map { $0.maxY <= TastieraIOS.sola.alto } ?? false, "tasto": "Applica", "sotto": ap.map { Int($0.maxY) } ?? -1, "tastiera": TastieraIOS.sola.alto.isFinite ? Int(TastieraIOS.sola.alto) : -1])
        _ = await premi("Applica", "applica")
        _ = await attendi(4) { self.progetto("magazzino")?.lavora != nil }
        await dormi(1.2)
        await foto("d2-lavora")
        v = await censisci("ws-lavora")
        esito("ws-modifica-parte", ["ok": scritta && ce(v, "Ci lavoro, Sir.") && ce(v, "Passo: ") && FintoWorkshop.chieste("modifica").count == 1])
        await tocco(CGPoint(x: 196, y: 150))
        await dormi(0.8)
        await foto("d3-dietro")
        v = await censisci("ws-dietro")
        esito("ws-foglio-chiuso", ["ok": !ce(v, "Ci lavoro, Sir.") && ce(v, "v1 · "), "sotto": v.first { $0.nome.hasPrefix("v1 · ") }?.nome ?? "-"])
        _ = await attendi(25) { self.progetto("magazzino")?.versione == 2 && self.progetto("magazzino")?.lavora == nil }
        await dormi(3.2)
        await foto("d4-nuova")
        v = await censisci("ws-nuova")
        esito("ws-modificata", ["ok": progetto("magazzino")?.versione == 2 && ce(v, "app · v2"), "versione": progetto("magazzino")?.versione ?? 0])
        // una che rompe: resta com'era, e lo dice nel foglio rimasto aperto
        await dormi(3)
        _ = await premi("Modifica", "modifica2")
        _ = await batti("titolo gigante")
        _ = await premi("Applica", "applica2")
        _ = await attendi(4) { self.progetto("magazzino")?.lavora != nil }
        _ = await attendi(20) { self.progetto("magazzino")?.lavora?.fase == "correggo" }
        await dormi(1)
        await foto("d5-corregge")
        _ = await attendi(20) { self.progetto("magazzino")?.lavora == nil }
        await dormi(1.9)
        await foto("d6-resta")
        v = await censisci("ws-resta")
        esito("ws-resta", ["ok": ce(v, "la modifica rompe") && progetto("magazzino")?.versione == 2, "versione": progetto("magazzino")?.versione ?? 0])
        await dormi(3.5)
        if trova(await censisci("ws-ancora"), "Versioni") == nil { await tocco(CGPoint(x: 196, y: 150)); await dormi(0.6) }
        _ = await premi("Versioni", "versioni")
        await dormi(0.8)
        await foto("d7-versioni")
        v = await censisci("ws-versioni")
        esito("ws-versioni", ["ok": ce(v, "9 SU 11") && ce(v, "11 SU 11") && ce(v, "QUESTA") && trova(v, "TORNA") != nil])
        await tocco(CGPoint(x: 196, y: 150))
        await dormi(0.6)
        _ = await premi("Pubblica", "pubblica")
        await foto("d8-pubblica")
        v = await censisci("ws-pubblica")
        esito("ws-pubblica-dati", ["ok": ce(v, "Un'app coi dati resta in JARVIS")])
        await tocco(CGPoint(x: 196, y: 150))
        await dormi(0.6)
        _ = await premi("Torna al Workshop", "indietro")
        let tornata = await attendi(4) { AppAperta.torna == nil }
        esito("ws-indietro", ["ok": tornata != nil && g.pila.voceDavanti?.sezione.nome == "Workshop"])
        await dormi(0.8)

        // 3 · una che non riesce: arancione, si apre lo stesso, CORREGGI
        FintoWorkshop.togli("gestionale")
        await inCima()
        let presa: Bool = await dico("crea un sito col listino delle serigrafie", "Ci lavoro, Sir") != nil
        let passiL = await segui("listino", "e", massimo: 60)
        await dormi(1)
        await inCima()
        await foto("e-fine")
        v = await censisci("ws-listino")
        esito("ws-non-finita", ["ok": presa && passiL.last == "Non finita" && ce(v, "Non finita: Listino. 8 prove su 11") && trova(v, "APRI") != nil && trova(v, "PROVE") != nil, "presa": presa, "passi": passiL])
        _ = await premi("ORBITA", "orbita")
        await dormi(1.4)
        await foto("e-orbita")
        _ = await premi("ESPLOSO", "esploso")
        await dormi(1.6)
        await foto("e-esploso")
        _ = await premi("FUCINA", "fucina2")
        await dormi(1.4)
        await foto("e-fucina")
        // la FUCINA col dito: PROVA toccata due volte apre il foglio PROVE
        if let r = ologramma(await censisci("ws-olo")), let m = ManoOlo.ultima, let z = m.zone.first(where: { $0.id == 103 }) {
            let p = CGPoint(x: r.minX + CGFloat(z.x), y: r.minY + CGFloat(z.y))
            await tocco(p)
            await dormi(0.9)
            await foto("e-fucina-1")
            let q: ManoOlo.Zona = ManoOlo.ultima?.zone.first(where: { $0.id == 103 }) ?? z
            await tocco(CGPoint(x: r.minX + CGFloat(q.x), y: r.minY + CGFloat(q.y)))
            let su = await attendi(4) { AppAperta.torna != nil }
            await dormi(1.4)
            v = await censisci("ws-daolo")
            esito("ws-fucina-prove", ["ok": su != nil && ce(v, "8 SU 11") && trova(v, "Correggi") != nil, "aperta": su != nil])
            await foto("e-prove")
        } else { esito("ws-fucina-prove", ["ok": false, "perché": "la zona PROVA non c'è", "zone": ManoOlo.ultima?.zone.map(\.id) ?? []]) }
        if AppAperta.torna == nil { _ = await premi("PROVE", scorri: true, "prove-riquadro"); await dormi(1.4) }
        _ = await premi("Correggi", "correggi")
        _ = await attendi(20) { self.progetto("listino")?.lavora?.fase == "correggo" }
        await dormi(1)
        await foto("e-correggi")
        v = await censisci("ws-correggi")
        esito("ws-correggi", ["ok": ce(v, "La correggo, Sir.") && ce(v, "8 SU 11")])
        _ = await attendi(25) { self.progetto("listino")?.lavora == nil }
        await dormi(1.6)
        await foto("e-corretta")
        await tocco(CGPoint(x: 196, y: 130))
        await dormi(0.7)
        _ = await premi("Pubblica", "pubblica-storta")
        await foto("e-pubblica")
        v = await censisci("ws-pubblica-storta")
        esito("ws-pubblica-storta", ["ok": trova(v, "Sì") != nil && trova(v, "No") != nil && ce(v, "lo stesso"), "frase": v.first { $0.nome.hasPrefix("JARVIS: «") }?.nome ?? "-"])
        _ = await premi("No", "no")
        esito("ws-non-pubblicata", ["ok": FintoWorkshop.chieste("pubblica").isEmpty])
        _ = await premi("Torna al Workshop", "indietro2")
        await dormi(0.8)

        // 4 · GitHub fermo: scritta, non provata; la pillola PROVA sulla riga
        await inCima()
        let presaV: Bool = await dico("crea un sito vetrina per le tele", "Ci lavoro, Sir") != nil
        let passiV = await segui("vetrina", "f", massimo: 40)
        await dormi(0.8)
        await inCima()
        await foto("f-fine")
        esito("ws-da-provare", ["ok": presaV && passiV.last == "Da provare", "presa": presaV, "passi": passiV])
        _ = await premi("Prova Vetrina", scorri: true, "prova-riga")
        await dormi(0.6)
        await foto("f-riga")
        let passiD = await segui("vetrina", "f2", massimo: 30, foto: false)
        esito("ws-provata-dopo", ["ok": passiD.last == "Pronta", "passi": passiD])
        // quello che manca: la riga in PROVE, METTI apre MODIFICA già scritta
        await inCima()
        await foto("f2-pronta")
        _ = await premi("APRI", scorri: true, "apri-vetrina")
        _ = await attendi(6) { AppAperta.torna != nil }
        await dormi(1.2)
        _ = await premi("Prove", "prove-vetrina")
        await dormi(0.6)
        await foto("f3-manca")
        v = await censisci("ws-manca")
        esito("ws-manca", ["ok": ce(v, "Manca") && ce(v, "mail e orari") && trova(v, "METTI") != nil])
        _ = await premi("METTI", "metti")
        await dormi(1)
        await foto("f4-metti")
        v = await censisci("ws-metti")
        let campoMetti = v.first { $0.nome.hasPrefix("Metti la mail e gli orari") }
        esito("ws-metti", ["ok": trova(v, "Applica") != nil, "scritto": campoMetti?.nome ?? "-"])
        _ = await premi("Annulla", "annulla-metti")
        await dormi(0.5)
        if AppAperta.torna != nil { _ = await premi("Torna al Workshop", "indietro3") }
        await dormi(0.8)

        // a voce: a che punto è, la telefonata accesa e spenta, il progetto già a posto
        await dico("a che punto è Listino", "non è finita")
        await dico("a che punto è Magazzino", "11 prove su 11")
        await dico("correggi Vetrina", "a posto")
        await dico("chiamami quando hai finito", "la chiamo")
        await foto("g-voce")

        // 5 · le tre tessere, gli avvisi, le automazioni, l'eliminazione
        await inCima()
        for n in ["STATO", "IDEE", "COSTI"] {
            _ = await premi(n, inizio: true, "tessera")
            await dormi(0.8)
            await foto("g-" + n.lowercased())
        }
        for (nome, dopo) in [("Chiamata a lavoro finito, accesa", "Chiamata a lavoro finito, spenta"), ("Notifiche del Workshop, accese", "Notifiche del Workshop, spente"),
                             ("Chiamata a lavoro finito, spenta", "Chiamata a lavoro finito, accesa"), ("Notifiche del Workshop, spente", "Notifiche del Workshop, accese")] {
            _ = await premi(nome, scorri: true, "avvisi")
            await dormi(0.5)
            v = await censisci("ws-avvisi")
            esito("ws-avvisi", ["ok": ce(v, dopo), "leva": nome])
        }
        await foto("g-avvisi")
        esito("ws-avvisi-server", ["ok": FintoWorkshop.chieste("ch_voce").count == 5, "chieste": "\(FintoWorkshop.chieste("ch_voce"))"])
        _ = await premi("Acqua", tasto: false, scorri: true, "automazione")
        await inCima()
        await foto("g-automazione")
        v = await censisci("ws-automazione")
        esito("ws-automazione", ["ok": ce(v, "È ora di bere, Sir.") && ce(v, "domani 10:00") && trova(v, "PROVA") != nil && trova(v, "Elimina Acqua") != nil])
        _ = await premi("PROVA", scorri: true, "auto-prova")
        await dormi(1)
        await foto("g-auto-provata")
        _ = await premi("Denim", tasto: false, scorri: true, "automazione-spenta")
        await inCima()
        await foto("g-spenta")
        esito("ws-spenta", ["ok": ce(await censisci("ws-spenta"), "Denim è spenta, Sir")])
        // lo swipe sulla riga: JARVIS chiede, CONFERMA la toglie
        for _ in 0..<5 {
            if let r = trova(await censisci("ws-mostra"), "Mostra", tasto: false), r.midY > 130, r.midY < 760 {
                await dita([Self.strada(CGPoint(x: 330, y: r.midY), CGPoint(x: 110, y: r.midY), durata: 0.25)])
                break
            }
            await dita([Self.strada(CGPoint(x: 350, y: 640), CGPoint(x: 350, y: 400), durata: 0.35, fermo: (0.02, 0.3))])
            await dormi(0.5)
        }
        await dormi(1.1)
        await foto("g-elimina")
        v = await censisci("ws-elimina")
        let chiesta: Bool = ce(v, "Elimino «Mostra», Sir?")
        // CONFERMA dura tre secondi, poi torna ELIMINA: si tocca dov'è, senza un altro censimento in mezzo
        if let r = trova(v, "Conferma: elimina Mostra") ?? trova(v, "Elimina Mostra") {
            await tocco(centro(r))
            if await attendi(1.2, { self.progetto("mostra") == nil }) == nil { await tocco(centro(r)) }
        }
        let tolta = await attendi(4) { self.progetto("mostra") == nil }
        esito("ws-elimina", ["ok": chiesta && tolta != nil && FintoWorkshop.chieste("elimina").count == 1, "chiesta": chiesta, "tolta": tolta != nil])
        esito("ws-mai", ["ok": !robotMuto, "errori": OfficinaApp.condivisa.errore ?? "-", "chieste": FintoWorkshop.chieste("elenco").count])
        await chiudiWorkshop()
        esito("ws-chiuso", ["ok": g.pila.voceDavanti == nil && AppAperta.torna == nil, "davanti": g.pila.voceDavanti?.sezione.nome ?? "-", "progetto": AppAperta.torna != nil])
        await foto("z-fine")

        // 6 · Impostazioni › CHIAMATE: la quinta voce, «Lavori del Workshop»
        await zitto()
        _ = g.jarvis.comandoScritto("apri le impostazioni")
        _ = await attendi(8) { g.pila.voceDavanti?.sezione.nome == "Impostazioni" }
        await dormi(1.5)
        var vista = false
        for _ in 0..<14 where !vista && !robotMuto {
            vista = trova(await censisci("ws-impostazioni"), "Lavori del Workshop", tasto: false).map { $0.midY > 130 && $0.midY < 760 } ?? false
            if vista { break }
            await dita([Self.strada(CGPoint(x: 200, y: 640), CGPoint(x: 200, y: 300), durata: 0.35, fermo: (0.02, 0.3))])
            await dormi(0.5)
        }
        await foto("z-impostazioni")
        esito("ws-impostazioni", ["ok": vista])
        g.chiudiSezioni()
        await dormi(1)
    }

    /// L'isola: parte col lavoro, si guarda da fuori (piccola e aperta), «Nascondi» la toglie, finito il lavoro lo dice.
    private func wsIsola() async {
        esito("ws-isola-permesso", ["ok": ActivityAuthorizationInfo().areActivitiesEnabled])
        let presa: Bool = await dico("crea un'app per i lotti in magazzino", "Ci lavoro, Sir") != nil
        func isole() -> [AttivitaJarvis.ContentState] { Activity<AttivitaJarvis>.activities.map(\.content.state).filter { $0.tipo == "workshop" } }
        let nata = await attendi(8) { !isole().isEmpty }
        await dormi(2.5)
        esito("ws-isola-nata", ["ok": presa && nata != nil && isole().count == 1, "quante": isole().count, "stato": "\(isole().first.map { String(describing: $0) } ?? "-")"])
        await comanda(["isola": "ws-isola-codice", "secondi": 3.0], attesa: 60)
        await dormi(1)
        esito("ws-guarda", ["ok": FintoWorkshop.chieste("guarda").contains { $0["su"] as? Bool == false }, "chieste": "\(FintoWorkshop.chieste("guarda").count)"])
        _ = await attendi(25) { self.progetto("magazzino")?.faseOra == "correggo" }
        await dormi(1)
        await comanda(["isola": "ws-isola-correggo", "secondi": 2.0], attesa: 60)
        _ = await attendi(40) { self.progetto("magazzino")?.alLavoro == false }
        await dormi(2)
        esito("ws-isola-fine", ["ok": progetto("magazzino")?.pronta == true, "stato": "\(isole().first.map { String(describing: $0) } ?? "nessuna")"])
        await foto("isola-fine")
        // «Nascondi» (lo stesso comando del tasto dell'isola)
        await dico("prova magazzino", "Provo Magazzino")
        _ = await attendi(8) { !isole().isEmpty }
        await dormi(1)
        ComandiIsola.esegui?("nascondi")
        let via = await attendi(6) { isole().isEmpty }
        esito("ws-isola-nascosta", ["ok": via != nil, "gettone": "\(FintoWorkshop.chieste("isola").last ?? [:])"])
        await chiudiWorkshop()
    }

    /// 31 dic: in fondo alla pagina cinque swipe verso il basso da (350, 260) non l'hanno fatta risalire. Qui: da dove parte il dito, dove sta la pagina, con un
    /// tocco prima o no, veloce o piano; cosa c'è sotto il dito e quali gesti iOS ha fatto partire.
    private func wsFondo() async {
        guard let w = FasciaAlta.finestra else { return }
        await dico("crea un'app per i lotti in magazzino", "Ci lavoro, Sir")                 // abbastanza righe da scorrere
        _ = await attendi(50) { self.progetto("magazzino")?.pronta == true }
        await dico("crea un sito col listino delle serigrafie", "Ci lavoro, Sir")
        _ = await attendi(60) { self.progetto("listino")?.alLavoro == false }
        await dormi(1.5)
        /// Chi ascolta il dito in quel punto, dalla vista toccata fino alla finestra, e a che stato è (1 comincia, 2 si muove, 3 finito, 4 annullato, 5 no).
        func gesti(_ p: CGPoint, soloVivi: Bool) -> String {
            var v: UIView? = w.hitTest(p, with: nil), nomi: [String] = []
            while let x = v {
                for g in x.gestureRecognizers ?? [] {
                    let s: Int = g.state.rawValue
                    if soloVivi && s == 0 { continue }
                    nomi.append("\(type(of: g))=\(s)\(g.isEnabled ? "" : " spento")")
                }
                v = x.superview
            }
            return nomi.joined(separator: " ")
        }
        /// Le viste sotto il dito, dalla più dentro in su: se fra loro non c'è quella che scorre, la pagina il dito non lo vede.
        func catena(_ p: CGPoint) -> String {
            var v: UIView? = w.hitTest(p, with: nil), nomi: [String] = []
            while let x = v {
                if x is UIScrollView { nomi.append("SCORRE"); break }
                nomi.append(String(String(describing: type(of: x)).prefix(34)))
                v = x.superview
            }
            return nomi.joined(separator: " < ")
        }
        func inFondo() async {
            for _ in 0..<9 {
                if let s = scorre(), s.y >= s.fondo - 1 { break }
                await dita([Self.strada(CGPoint(x: 200, y: 640), CGPoint(x: 200, y: 340), durata: 0.3, fermo: (0.02, 0.12))])
                await pagFerma("giù")
            }
        }
        /// Uno swipe verso il basso: la pagina deve risalire.
        func su(_ nome: String, _ da: CGPoint, piano: Bool = false) async {
            let v = await censisci("ws-fondo")
            let sotto: String = v.filter { $0.rett.contains(da) && $0.rett.height < 200 }.min { $0.rett.width * $0.rett.height < $1.rett.width * $1.rett.height }?.nome ?? "niente"
            let prima = scorre()?.y ?? -1, fondo = scorre()?.fondo ?? -1
            let chi: String = String(describing: type(of: w.hitTest(da, with: nil) ?? w))
            var vivi: Set<String> = []
            let corre = Corre()
            let guarda = Task { @MainActor in
                while corre.si { for x in gesti(da, soloVivi: true).split(separator: " ") { vivi.insert(String(x)) }; await dormi(0.012) }
            }
            let a = CGPoint(x: da.x, y: min(da.y + 440, 760))
            await dita([piano ? Self.lenta(da, a, durata: 0.6, passi: 14) : Self.strada(da, a, durata: 0.16)])
            await dormi(0.25)
            corre.si = false
            _ = await guarda.value
            let subito = scorre()?.y ?? -1
            await pagFerma("su " + nome)
            let dopo = scorre()?.y ?? -1
            esito("ws-fondo", ["ok": prima - dopo > 60, "come": nome, "da": "\(Int(da.x)),\(Int(da.y))", "sotto": sotto, "vista": chi, "catena": catena(da), "prima": Int(prima), "subito": Int(subito), "dopo": Int(dopo), "fondo": Int(fondo), "gesti": vivi.sorted().joined(separator: " ")])
        }
        await inFondo()
        await foto("fondo-0")
        segna("R", "chi ascolta in 350,260: " + gesti(CGPoint(x: 350, y: 260), soloVivi: false))
        let punti: [(String, CGPoint)] = [("350-260", CGPoint(x: 350, y: 260)), ("350-260 bis", CGPoint(x: 350, y: 260)), ("200-260", CGPoint(x: 200, y: 260)), ("200-420", CGPoint(x: 200, y: 420)),
                                          ("60-600", CGPoint(x: 60, y: 600)), ("350-300", CGPoint(x: 350, y: 300)), ("350-235", CGPoint(x: 350, y: 235)), ("200-150", CGPoint(x: 200, y: 150))]
        for (n, p) in punti where !robotMuto { await inFondo(); await su("fondo " + n, p) }
        for (n, p) in punti.prefix(4) where !robotMuto {
            await inFondo()
            _ = await premi("Denim", tasto: false, "fondo-denim")
            await su("dopo il tocco " + n, p)
        }
        await inFondo()
        await su("piano", CGPoint(x: 350, y: 260), piano: true)
        await inFondo()
        await su("piano dal centro", CGPoint(x: 200, y: 420), piano: true)
        // le testate dei gruppi, a metà pagina: il dito ci parte sopra
        await inCima()
        for nome in ["APP, ", "SITI, ", "AUTOMAZIONI, "] where !robotMuto {
            await inFondo()
            if let r = trova(await censisci("ws-fondo"), nome, inizio: true, tasto: false) { await su("testata " + nome, CGPoint(x: r.maxX - 40, y: r.midY)) }
        }
        // le stesse testate con la pagina un po' più su del fondo: è la testata o è il fondo?
        for nome in ["APP, ", "SITI, "] where !robotMuto {
            await inFondo()
            await dita([Self.lenta(CGPoint(x: 200, y: 440), CGPoint(x: 200, y: 500), durata: 0.6)])
            await pagFerma("un po' su")
            if let r = trova(await censisci("ws-fondo"), nome, inizio: true, tasto: false) { await su("più su, testata " + nome, CGPoint(x: r.maxX - 40, y: r.midY)) }
        }
        await foto("fondo-1")
        await chiudiWorkshop()
    }

    /// 31 dic, dopo la correzione: i colpi svelti cominciati sulle righe, a ogni velocità; lo swipe di ELIMINA in tutti i modi; e la chat di JARVIS, che ha lo
    /// stesso gesto sui messaggi (non toccata: qui si misura e basta).
    private func wsScorri() async {
        guard let g = ganci, let w = FasciaAlta.finestra else { return }
        func cerca(_ v: UIView, _ si: (UIScrollView, CGRect) -> Bool) -> UIScrollView? {
            if v.isHidden || v.alpha < 0.05 { return nil }
            if let s = v as? UIScrollView, s.window != nil, s.panGestureRecognizer.isEnabled, s.contentSize.height > s.bounds.height + 40, si(s, s.convert(s.bounds, to: nil)) { return s }
            for x in v.subviews.reversed() { if let s = cerca(x, si) { return s } }
            return nil
        }
        func pagina() -> UIScrollView? { cerca(w) { s, r in s.bounds.height > 500 && r.minX < 40 && r.maxX > 300 } }
        func chat() -> UIScrollView? { cerca(w) { _, r in r.width > 300 && r.height < 260 && r.minY > 500 } }
        func fondo(_ s: UIScrollView) -> CGFloat { s.contentSize.height + s.adjustedContentInset.bottom - s.bounds.height }
        func metti(_ s: UIScrollView, _ y: CGFloat) async {
            s.setContentOffset(CGPoint(x: s.contentOffset.x, y: max(-s.adjustedContentInset.top, y)), animated: false)
            await dormi(0.15)
        }
        /// Un colpo di dito da `p`, lungo `dy`, alla velocità data (punti al secondo): di quanto si è mossa la pagina e come è finito il suo gesto.
        func colpo(_ nome: String, _ s: UIScrollView, _ p: CGPoint, _ dy: CGFloat, _ velocita: Double) async {
            let prima: CGFloat = s.contentOffset.y
            var stati: Set<Int> = []
            let corre = Corre()
            let guarda = Task { @MainActor in
                while corre.si { stati.insert(s.panGestureRecognizer.state.rawValue); await dormi(0.006) }
            }
            await dita([Self.strada(p, CGPoint(x: p.x, y: p.y + dy), durata: Double(abs(dy)) / velocita, fermo: (0, 0.02))])
            await dormi(0.12)
            corre.si = false
            _ = await guarda.value
            _ = await attendi(4) { !(s.isDragging || s.isTracking || s.isDecelerating) }
            await dormi(0.1)
            let fatti: CGFloat = s.contentOffset.y - prima
            let giusto: Bool = abs(fatti) > 30 && (fatti > 0) == (dy < 0)
            esito("ws-colpo", ["ok": giusto, "come": nome, "velocità": Int(velocita), "da": "\(Int(p.x)),\(Int(p.y))", "fatti": Int(fatti), "prima": Int(prima), "pan": stati.sorted().map { String($0) }.joined(separator: " ")])
        }
        let velocita: [Double] = [500, 800, 1200, 1800, 2600, 4000]

        // 1 · la pagina del Workshop, coi progetti fermi
        await dico("crea un'app per i lotti in magazzino", "Ci lavoro, Sir")
        _ = await attendi(50) { self.progetto("magazzino")?.pronta == true }
        await dico("crea un sito col listino delle serigrafie", "Ci lavoro, Sir")
        _ = await attendi(60) { self.progetto("listino")?.alLavoro == false }
        await dormi(1.5)
        guard let s = pagina() else { esito("ws-colpo", ["ok": false, "come": "la pagina non c'è"]); return }
        await metti(s, fondo(s))
        var v = await censisci("ws-scorri")
        await foto("s-fondo")
        let alta: CGRect = trova(v, "Magazzino", inizio: true) ?? CGRect(x: 16, y: 274, width: 361, height: 64)
        let bassa: CGRect = trova(v, "Mostra", inizio: true) ?? CGRect(x: 16, y: 526, width: 361, height: 64)
        esito("ws-scorri-righe", ["ok": trova(v, "Magazzino", inizio: true) != nil && trova(v, "Mostra", inizio: true) != nil, "alta": "\(alta)", "bassa": "\(bassa)"])
        for k in velocita where !robotMuto {
            for _ in 0..<2 {
                await metti(s, fondo(s))
                await colpo("in giù da una riga", s, CGPoint(x: 200, y: alta.midY), 240, k)
                await metti(s, fondo(s))
                await colpo("in giù da sopra una riga", s, CGPoint(x: 350, y: alta.minY - 12), 240, k)
                await metti(s, fondo(s) - 300)                                            // le righe scendono di 300: quella alta sta sotto, a metà schermo
                await colpo("in su da una riga", s, CGPoint(x: 200, y: min(780, alta.midY + 300)), -240, k)
            }
        }

        // 2 · lo swipe di ELIMINA: chiede solo se va di lato e abbastanza; la riga segue il dito e torna; il progetto non si apre
        func swipe(_ nome: String, _ riga: String, _ dx: CGFloat, _ dy: CGFloat, _ durata: Double, chiede: Bool, si: Bool = true) async {
            await dico("a che punto è Magazzino", "prove su")                             // toglie la domanda di prima
            await metti(s, fondo(s))
            guard let r = trova(await censisci("ws-swipe"), riga, inizio: true) else { esito("ws-swipe", ["ok": false, "come": nome, "perché": "la riga non c'è"]); return }
            let p = CGPoint(x: dx < 0 ? 330 : 90, y: r.midY)
            Self.traccia = []
            Self.registra = true
            await dita([Self.strada(p, CGPoint(x: p.x + dx, y: p.y + dy), durata: durata)])
            await dormi(0.7)
            Self.registra = false
            let passi: [Double] = Self.traccia.filter { $0.chi == "riga" }.map(\.x)
            let dopo: [Pezzo] = await censisci("ws-swipe")
            let chiesto: Bool = ce(dopo, "Elimino «" + riga), aperto: Bool = AppAperta.torna != nil
            let torna: CGFloat = trova(dopo, riga, inizio: true)?.minX ?? r.minX
            esito("ws-swipe", ["ok": chiesto == chiede && !aperto && abs(torna - r.minX) < 1 && (passi.isEmpty != si), "come": nome, "chiesto": chiesto, "aperto": aperto, "passi": passi.count,
                               "più a sinistra": Int(passi.min() ?? 0), "torna": Int(torna)])
        }
        await swipe("corto", "Mostra", -60, 0, 0.3, chiede: false)
        await swipe("lungo", "Mostra", -170, 0, 0.35, chiede: true)
        await foto("s-chiede")
        await swipe("svelto", "Mostra", -200, 0, 0.1, chiede: true)
        await swipe("piano", "Mostra", -150, 0, 1.2, chiede: true)
        await swipe("un po' storto", "Mostra", -170, 50, 0.35, chiede: true)
        await swipe("in diagonale", "Mostra", -110, 100, 0.35, chiede: false, si: false)             // 1 gen: la riga è rimasta ferma, non chiede (neanche su iOS 18)
        await swipe("a destra", "Mostra", 160, 0, 0.35, chiede: false, si: false)
        await swipe("un'altra riga", "Listino", -170, 0, 0.35, chiede: true)
        // il tocco sulla riga apre ancora il progetto; tornati, lo swipe funziona ancora
        await metti(s, fondo(s))
        _ = await premi("Magazzino", tasto: false, "apre")
        let aperta = await attendi(5) { AppAperta.torna != nil }
        esito("ws-tocco-riga", ["ok": aperta != nil])
        await dormi(1)
        _ = await premi("Torna al Workshop", "torna")
        _ = await attendi(4) { AppAperta.torna == nil }
        await dormi(0.8)
        await swipe("dopo il tocco", "Mostra", -170, 0, 0.35, chiede: true)
        v = await censisci("ws-scorri-2")
        esito("ws-conferma", ["ok": trova(v, "Conferma: elimina Mostra") != nil || ce(v, "Elimino «Mostra»")])
        // 1 gen: un'automazione toccata in fondo all'elenco: la risposta si vede
        for nome in ["Acqua", "Denim"] where !robotMuto {
            await dormi(3)
            await metti(s, fondo(s))
            _ = await premi(nome, tasto: false, "automazione-in-fondo")
            await dormi(1.2)
            let q: [Pezzo] = await censisci("ws-auto-vista")
            let dove: CGRect? = q.first { $0.nome.hasPrefix(nome) && ($0.nome.contains("ancora partita") || $0.nome.contains("è spenta")) }?.rett
            esito("ws-auto-vista", ["ok": dove.map { $0.minY > 100 && $0.maxY < schermo.height - 60 } ?? false, "chi": nome, "dove": dove.map { "\(Int($0.minY))" } ?? "-", "pagina": Int(s.contentOffset.y)])
            await foto("s-auto-" + nome)
        }
        // 1 gen: un progetto che non si apre ancora, toccato in fondo, poi il suo ORA: la risposta si vede
        for (nome, tasto, deve) in [("Gestionale", false, "stanotte"), ("Costruisci ora Gestionale", true, "Sir")] as [(String, Bool, String)] where !robotMuto {
            await dormi(1)
            await metti(s, fondo(s))
            _ = await premi(nome, tasto: tasto, "riga-in-fondo")
            await dormi(1.8)
            let q: [Pezzo] = await censisci("ws-riga-vista")
            let dove: CGRect? = q.filter { $0.nome.contains(deve) && ($0.nome.contains("lavoro") || $0.nome.contains("raggiungo")) }.min { $0.rett.height < $1.rett.height }?.rett
            esito("ws-riga-vista", ["ok": dove.map { $0.minY > 100 && $0.maxY < schermo.height - 60 } ?? false, "chi": nome, "dove": dove.map { "\(Int($0.minY))" } ?? "-", "pagina": Int(s.contentOffset.y)])
            await foto("s-riga-" + (tasto ? "ora" : "gestionale"))
        }
        await chiudiWorkshop()

        // OBIETTIVI: il campo toccato, CREA resta sopra la tastiera
        await dormi(0.6)
        if !g.jarvis.comandoScritto("apri gli obiettivi") { _ = await premi("Obiettivi", "obi-icona") }
        let obi = await attendi(8) { g.pila.voceDavanti?.sezione.nome == "Obiettivi" }
        await dormi(1.6)
        esito("ws-obiettivi", ["ok": obi != nil, "davanti": g.pila.voceDavanti?.sezione.nome ?? "-"])
        await foto("s-obiettivi")
        if obi != nil {
            _ = await premi("Cosa cerco", tasto: false, scorri: true, "obi-campo")
            await dormi(1.4)
            let q: [Pezzo] = await censisci("ws-obi")
            for n in ["Crea", "Detta"] {
                let r: CGRect? = trova(q, n)
                esito("ws-obi-tastiera", ["ok": r.map { $0.maxY <= TastieraIOS.sola.alto && $0.minY > 100 } ?? false, "tasto": n, "sotto": r.map { Int($0.maxY) } ?? -1, "tastiera": TastieraIOS.sola.alto < 9999 ? Int(TastieraIOS.sola.alto) : -1])
            }
            await foto("s-obi-tastiera")
            TastieraIOS.chiudi()
            await dormi(0.8)
        }
        await chiudiWorkshop()

        // 3 · la chat di JARVIS: gli stessi colpi, cominciati su un messaggio
        await dormi(1)
        g.jarvis.messaggi = (0..<18).map { k in
            Messaggio(ruolo: k % 2 == 0 ? "user" : "assistant", testo: k % 2 == 0 ? "Domanda numero \(k)" : "Risposta numero \(k), lunga abbastanza da prendere due righe nella chat, Sir.")
        }
        await dormi(1.5)
        await foto("s-chat")
        if let q = chat() {
            let r: CGRect = q.convert(q.bounds, to: nil)
            esito("ws-chat-c'è", ["ok": true, "dove": "\(r)", "lunga": Int(q.contentSize.height)])
            for k in velocita where !robotMuto {
                for _ in 0..<2 {
                    await metti(q, fondo(q) / 2)
                    await colpo("chat in giù", q, CGPoint(x: 200, y: r.minY + 34), 150, k)
                    await metti(q, fondo(q) / 2)
                    await colpo("chat in su", q, CGPoint(x: 200, y: r.maxY - 24), -150, k)
                }
            }
            // lo swipe che toglie un messaggio: solo di lato, oltre il 40 % della larghezza
            func via(_ nome: String, _ dx: CGFloat, _ dy: CGFloat, _ durata: Double, toglie: Bool) async {
                await metti(q, fondo(q) / 2)
                let prima: Int = g.jarvis.messaggi.filter { $0.tolto == true }.count, y: CGFloat = q.contentOffset.y
                // 1 gen: fra un messaggio e l'altro ci sono 12 punti vuoti; se il dito si appoggia lì non c'è niente da togliere: si riprova un po' più su e più giù
                var tolti = 0, colpi = 0
                for dove in toglie ? [CGFloat(0), -24, 24] : [CGFloat(0)] where tolti == 0 {
                    colpi += 1
                    let p = CGPoint(x: dx < 0 ? 330 : 60, y: r.midY + dove)
                    await dita([Self.strada(p, CGPoint(x: p.x + dx, y: p.y + dy), durata: durata)])
                    await dormi(0.9)
                    tolti = g.jarvis.messaggi.filter { $0.tolto == true }.count - prima
                }
                esito("ws-chat-swipe", ["ok": tolti == (toglie ? 1 : 0), "come": nome, "tolti": tolti, "colpi": colpi, "mossa": Int(q.contentOffset.y - y)])
            }
            await via("corto", -70, 0, 0.3, toglie: false)
            await via("lungo", -230, 0, 0.35, toglie: true)
            await via("svelto", -240, 0, 0.1, toglie: true)
            await via("piano", -220, 0, 1.2, toglie: true)
            await via("in diagonale", -110, 100, 0.3, toglie: false)
            await via("a destra", 220, 0, 0.35, toglie: false)
            await via("lungo, ancora", -230, 0, 0.35, toglie: true)
            await foto("s-chat-dopo")
            // una risposta con le foto: di lato scorrono loro e il messaggio resta
            func fila(_ v: UIView) -> UIScrollView? {
                if v.isHidden || v.alpha < 0.05 { return nil }
                if let s = v as? UIScrollView, s.window != nil, s.contentSize.width > s.bounds.width + 40, s.convert(s.bounds, to: nil).minY > 560 { return s }
                for x in v.subviews.reversed() { if let s = fila(x) { return s } }
                return nil
            }
            for (nome, durata) in [("piano", 0.5), ("svelto", 0.12)] as [(String, Double)] where !robotMuto {
                g.jarvis.messaggi = [Messaggio(ruolo: "assistant", testo: "Ecco le foto, Sir.", immagini: (0..<9).map { Immagine(titolo: "foto \($0)", miniatura: "https://esempio.invalid/\($0).jpg") })]
                await dormi(1.2)
                guard let h = fila(w) else { esito("ws-chat-foto", ["ok": false, "perché": "la fila delle foto non c'è"]); break }
                let f: CGRect = h.convert(h.bounds, to: nil), y: CGFloat = min(740, max(660, f.midY))
                await dita([Self.strada(CGPoint(x: 320, y: y), CGPoint(x: 100, y: y), durata: durata)])
                await dormi(1)
                let tolti: Int = g.jarvis.messaggi.filter { $0.tolto == true }.count
                esito("ws-chat-foto", ["ok": tolti == 0 && h.contentOffset.x > 60, "come": nome, "tolti": tolti, "foto-mosse": Int(h.contentOffset.x), "fila": "\(f)"])
                await foto("s-chat-foto-" + nome)
            }
        } else { esito("ws-chat-c'è", ["ok": false]) }
        g.jarvis.messaggi = []
        await dormi(0.6)

        // 4 · la tab FILO, che ha lo stesso gesto (non toccata: si misura e basta)
        for (k, nome) in ["Meteo", "Agenda", "Spesa", "Posta", "Musica", "Sonno"].enumerated() {
            Filo.condiviso.mostra("prova-\(k)", titolo: nome, riga: "una riga di prova\nuna seconda riga\nuna terza riga\nuna quarta riga\nuna quinta riga", sezione: nome, dura: 600, suono: false, resta: true)
        }
        await dormi(1.4)
        if !Filo.condiviso.aperta { _ = Filo.condiviso.richiama(muto: true); await dormi(1) }
        await foto("s-filo")
        if let q = cerca(w, { _, r in r.minY > 90 && r.minY < 280 && r.width < 345 && r.width > 120 && r.height > 60 }) {
            let r: CGRect = q.convert(q.bounds, to: nil)
            esito("ws-filo-c'è", ["ok": true, "dove": "\(r)", "lunga": Int(q.contentSize.height)])
            for k in velocita where !robotMuto {
                await metti(q, fondo(q) / 2)
                await colpo("FILO in giù", q, CGPoint(x: r.midX, y: r.minY + 24), 170, k)
                await metti(q, fondo(q) / 2)
                await colpo("FILO in su", q, CGPoint(x: r.midX, y: r.maxY - 16), -min(170, r.maxY - 90), k)
            }
        } else { esito("ws-filo-c'è", ["ok": false, "aperta": Filo.condiviso.aperta]) }
        for k in 0..<6 { _ = Filo.condiviso.togli("prova-\(k)") }
    }

    /// 31 dic: su iOS 27 un progetto aperto già sul foglio PROVE ha la pagina nera finché il foglio non si chiude (su iOS 18.6 no). Cosa ne sa WebKit, e cosa la
    /// sveglia.
    private func wsNera() async {
        guard let w = FasciaAlta.finestra else { return }
        func cerca(_ v: UIView) -> WKWebView? {
            if let q = v as? WKWebView { return q }
            for x in v.subviews.reversed() { if let q = cerca(x) { return q } }
            return nil
        }
        func stato(_ nome: String) async {
            await foto("nera-" + nome)
            guard let q = cerca(w) else { esito("ws-nera", ["ok": false, "come": nome, "perché": "niente pagina"]); return }
            let detto = try? await q.evaluateJavaScript("[document.readyState, document.visibilityState, document.hasFocus(), document.body ? document.body.innerText.length : -1, innerWidth, innerHeight].join(' ')")
            let js: String = (detto as? String) ?? "-"
            esito("ws-nera", ["ok": true, "come": nome, "js": js, "carica": q.isLoading, "dove": "\(q.convert(q.bounds, to: nil))", "nascosta": q.isHidden, "finestra": q.window != nil, "lunga": Int(q.scrollView.contentSize.height)])
        }
        func torna() async {
            _ = await premi("Torna al Workshop", "nera-torna")
            _ = await attendi(4) { AppAperta.torna == nil }
            await dormi(1)
        }
        await dico("crea un sito col listino delle serigrafie", "Ci lavoro, Sir")
        _ = await attendi(60) { self.progetto("listino")?.alLavoro == false }
        await dormi(1.5)
        await inCima()
        for giro in 1...2 where !robotMuto {
            // già sul foglio, dal tasto PROVE del riquadro
            _ = await premi("PROVE", scorri: true, "nera-prove")
            _ = await attendi(5) { AppAperta.torna != nil }
            await dormi(2)
            await stato("\(giro)a-foglio-2s")
            await dormi(4)
            await stato("\(giro)b-foglio-7s")
            if giro == 2, let q = cerca(w) {
                q.setNeedsLayout()
                q.layoutIfNeeded()
                await dormi(1.2)
                await stato("2c-dopo-layout")
                q.isHidden = true
                await dormi(0.1)
                q.isHidden = false
                await dormi(1.2)
                await stato("2d-dopo-nascosta")
            }
            await dormi(3)
            await stato("\(giro)e-foglio-fine")
            await tocco(CGPoint(x: 196, y: 130))
            await dormi(0.5)
            await stato("\(giro)f-chiuso")
            await dormi(1.5)
            await stato("\(giro)g-chiuso-2s")
            await torna()
            // aperto dalla riga, e il foglio subito dopo
            await inCima()
            _ = await premi("Listino", tasto: false, scorri: true, "nera-riga")
            _ = await attendi(5) { AppAperta.torna != nil }
            await dormi(giro == 1 ? 2.5 : 0.35)
            if giro == 1 { await stato("1h-riga") }
            _ = await premi("Prove", "nera-dock")
            await dormi(1.5)
            await stato("\(giro)i-riga-foglio")
            await dormi(4)
            await stato("\(giro)l-riga-foglio-6s")
            await tocco(CGPoint(x: 196, y: 130))
            await dormi(0.6)
            await torna()
            await inCima()
            guard giro == 1 else { break }
            // una correzione: finita, il riquadro ha di nuovo il tasto PROVE
            await dico("correggi Listino", "Correggo")
            _ = await attendi(8) { self.progetto("listino")?.lavora != nil }
            _ = await attendi(40) { self.progetto("listino")?.lavora == nil }
            await dormi(1.8)
            await inCima()
        }
        await chiudiWorkshop()
    }

    /// Aperta e chiusa di corsa, mentre lavora e da ferma: mai un secondo ferma, niente lasciato in giro.
    private func wsCorsa() async {
        guard let g = ganci else { return }
        await dico("crea un'app per i lotti in magazzino", "Ci lavoro, Sir")
        await dormi(1.5)
        let chiudi: CGRect? = trova(await censisci("ws-chiudi"), "Chiudi")
        esito("ws-chiudi", ["ok": chiudi != nil])
        for k in 0..<8 where !robotMuto {
            Self.fermoMax = 0
            if k % 2 == 0, let q = chiudi { await tocco(centro(q)) } else { g.chiudiSezioni() }
            let via = await attendi(5) { g.pila.voceDavanti == nil }
            await dormi(k < 4 ? 0.25 : 0.9)
            let chiude = Self.fermoMax
            Self.fermoMax = 0
            await zitto()
            let presa: Bool = g.jarvis.comandoScritto("apri il workshop")
            let su = await attendi(6) { g.pila.voceDavanti?.sezione.nome == "Workshop" }
            await dormi(k < 4 ? 0.3 : 1)
            esito("ws-corsa", ["ok": via != nil && presa && su != nil && chiude < 0.45 && Self.fermoMax < 0.45, "volta": k, "chiusa-ms": ms(via), "ferma-chiudendo-ms": ms(chiude), "ferma-aprendo-ms": ms(Self.fermoMax)])
        }
        _ = await attendi(50) { self.progetto("magazzino")?.pronta == true }
        await dormi(1)
        // aprire e chiudere il progetto col dito
        for k in 0..<4 where !robotMuto {
            guard await premi("Magazzino", tasto: false, scorri: true, "riga") else { break }
            let su = await attendi(5) { AppAperta.torna != nil }
            await dormi(0.8)
            Self.fermoMax = 0
            _ = await premi("Torna al Workshop", "corsa-indietro")
            let via = await attendi(4) { AppAperta.torna == nil }
            esito("ws-corsa-progetto", ["ok": su != nil && via != nil && Self.fermoMax < 0.45, "volta": k, "ferma-ms": ms(Self.fermoMax)])
            await dormi(0.6)
        }
        await foto("corsa-fine")
        // 31 dic: nel primo giro, chiuse le sezioni con un progetto aperto, dopo quasi due secondi la sua pagina era ancora sullo schermo. Quanto ci mette, a
        // tasti e a voce, e cosa si vede
        for come in ["tasto", "voce", "home"] where !robotMuto {
            if g.pila.voceDavanti?.sezione.nome != "Workshop" { guard await apriWorkshop("tutto-" + come) else { break } }
            if AppAperta.torna == nil {
                await inCima()
                guard await premi("Magazzino", tasto: false, scorri: true, "tutto-" + come) else { break }
                _ = await attendi(5) { AppAperta.torna != nil }
                await dormi(1.2)
            }
            await foto("tutto-" + come + "-0")
            let aperto: Bool = AppAperta.torna != nil
            await zitto()
            Self.fermoMax = 0
            switch come {
            case "voce": _ = g.jarvis.comandoScritto("chiudi tutto")
            case "home": _ = g.jarvis.comandoScritto("torna alla home")
            default: g.chiudiSezioni()
            }
            let vuota = await attendi(10) { g.pila.voceDavanti == nil }
            let via = await attendi(10) { AppAperta.torna == nil }
            esito("ws-chiude-tutto", ["ok": aperto && vuota != nil && (via ?? 99) < 4, "come": come, "aperto": aperto, "pila-ms": ms(vuota), "pagina-ms": ms(via), "ferma-ms": ms(Self.fermoMax), "voci": g.pila.voci.count])
            await foto("tutto-" + come + "-1")
            await dormi(1)
            await foto("tutto-" + come + "-2")
        }
        await chiudiWorkshop()
        esito("ws-corsa-chiusa", ["ok": g.pila.voceDavanti == nil && AppAperta.torna == nil])
    }
}
#endif
