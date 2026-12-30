#if DEBUG && os(iOS)
import AVFoundation
import Combine
import Foundation
import QuartzCore
import SwiftUI
import UIKit
import UserNotifications

// MARK: - IL BANCO DEL TOCCO · CIELO negli Occhi (29 dic 2026; solo ramo claude/tocco)
// Sull'iPhone virtuale la fotocamera e la bussola non ci sono: il cielo si apre con la frase, come sul Mac, e si gira col dito. Le dita sono quelle
// vere del simulatore; quello che è successo si legge dalla scena e dalla regia dell'app. Ogni riga ha «ok»: vero o falso.

// [foglio
/// Quello che c'è scritto sul foglio del pannello, coi nomi corti.
extension PannelloCieloVivo {
    var aperto: Bool { foglio.aperto }
    var pieno: Tasto? { foglio.pieno }
    var tasto: Tasto { foglio.tasto }
    var voci: [VoceCielo] { foglio.voci }
    var posizione: PosizioneCielo? { foglio.posizione }
    var mito: MitoCielo? { foglio.mito }
    var prossimi: Bool { foglio.prossimi }
    var agganciato: Astro? { foglio.agganciato }
    var dalSenso: Bool { foglio.dalSenso }
}
// foglio]

private struct Pezzo { let tipo: Int, nome: String, rett: CGRect }

/// Guarda se una regia resta in memoria, senza tenercela.
private final class Debole {
    weak var cosa: RegiaCielo?
    init(_ c: RegiaCielo?) { cosa = c }
}

/// Numeri a caso sempre uguali: la scimmia rifà lo stesso giro.
private struct Caso {
    var s: UInt64
    mutating func passo() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; return Double((s >> 33) & 0xFFFFFF) / Double(0xFFFFFF) }
    mutating func fra(_ a: Double, _ b: Double) -> Double { a + (b - a) * passo() }
}

extension RegistaTocco {
    private var regia: RegiaCielo? { RegiaCielo.inUso }
    private var scena: ScenaCielo? { RegiaCielo.inUso?.scena }
    private var pannello: PannelloCieloVivo? { RegiaCielo.inUso?.pannello }

    /// Aspetta che una cosa succeda: quanto ci ha messo (nil: mai).
    @discardableResult
    private func attendi(_ massimo: Double, _ f: () -> Bool) async -> Double? {
        let t0 = CACurrentMediaTime()
        while CACurrentMediaTime() - t0 < massimo {
            if f() { return CACurrentMediaTime() - t0 }
            await dormi(0.008)
        }
        return nil
    }
    private func ms(_ s: Double?) -> Int { s.map { Int(($0 * 1000).rounded()) } ?? -1 }
    private func dieci(_ v: Double) -> Double { v.isFinite ? (v * 10).rounded() / 10 : -9999 }

    /// JARVIS ha finito di parlare: solo allora una frase scritta vale come comando.
    private func zitto() async {
        guard let g = ganci else { return }
        if await attendi(5, { g.jarvis.fase == .attesa }) == nil { g.jarvis.interrompi(); await attendi(3) { g.jarvis.fase == .attesa } }
    }

    private func censisci(_ nome: String) async -> [Pezzo] {
        await comanda(["censimento": nome], attesa: 60)
        guard let d = try? Data(contentsOf: Self.cartella.appendingPathComponent("censimento-\(nome).json")),
              let v = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]] else { return [] }
        return v.compactMap { e in
            guard let n = e["n"] as? String, let t = (e["t"] as? NSNumber)?.intValue, let f = (e["f"] as? [NSNumber])?.map({ $0.doubleValue }), f.count == 4 else { return nil }
            return Pezzo(tipo: t, nome: n, rett: CGRect(x: f[0], y: f[1], width: f[2], height: f[3]))
        }
    }
    private func tasto(_ v: [Pezzo], _ nome: String) -> CGRect? { v.first { $0.tipo == 9 && $0.nome == nome }?.rett }
    private func centro(_ r: CGRect) -> CGPoint { CGPoint(x: r.midX, y: r.midY) }

    private static let nomiTasti: [(PannelloCieloVivo.Tasto, String)] = [(.stelle, "Stelle"), (.pianeti, "Pianeti"), (.satelliti, "Satelliti"), (.costellazioni, "Costellazioni"),
                                                                         (.eventi, "Eventi"), (.posizione, "Posizione"), (.mito, "Mito")]
    private static let cerchi: [String] = ["Flash", "Etichette", "Ologramma", "Cerca", "Manda allo Studio", "Aereo", "Cielo"]

    // MARK: aprire

    @discardableResult
    private func apriCielo(_ frase: String, _ prova: String) async -> Bool {
        guard let g = ganci else { return false }
        await zitto()
        let t0 = CACurrentMediaTime()
        let presa = g.jarvis.comandoScritto(frase)
        let acceso = await attendi(15) { self.regia?.acceso == true }
        let tAcceso = CACurrentMediaTime()
        let pronto = await attendi(25) { self.scena?.pronta == true && self.regia?.risorse != nil }
        let tPronto = CACurrentMediaTime()
        regia?.parla = { t, seguito in RegistaTocco.condiviso.segna("V", (seguito ? "[seguito] " : "") + t); RegistaTocco.detti.append(t) }
        let ok: Bool = presa && acceso != nil && pronto != nil
        esito(prova, ["ok": ok, "frase": frase, "presa": presa, "dalla-frase-ms": Int((tAcceso - t0) * 1000), "apertura-ms": Int((tPronto - tAcceso) * 1000),
                      "bussola": regia?.conBussola ?? true, "a-mano": scena?.aMano ?? false, "agganciato": nomeScelto()])
        return ok
    }
    /// Quello che JARVIS avrebbe detto.
    static var detti: [String] = []
    private func nomeScelto() -> String { guard let s = scena, let a = s.sel else { return "-" }; return s.nomeDi(a) }

    private func chiudiOcchi() async {
        let cera: Bool = regia?.acceso == true
        ganci?.chiudiSezioni()
        await guardaChiusura(cera ? "tutto insieme" : nil)
        await dormi(0.4)
    }
    /// Mentre la pagina scende: il cielo si spegne, e l'app non si ferma mai (nel giro delle 18:05 restava ferma un secondo, più volte: si chiedeva lo
    /// schermo a una pagina già scesa).
    private func guardaChiusura(_ come: String?) async {
        let t0 = CACurrentMediaTime()
        var ultimo = t0, buco = 0.0, vuota: Double?, spento: Double?
        while CACurrentMediaTime() - t0 < 5 {
            let t = CACurrentMediaTime()
            buco = max(buco, t - ultimo)
            ultimo = t
            if vuota == nil, ganci?.pila.voci.contains(where: { $0.sezione.nome == "Occhi" }) != true { vuota = t - t0 }     // un'altra sezione può restare aperta
            if spento == nil, regia?.acceso != true { spento = t - t0 }
            if vuota != nil, spento != nil, t - t0 > 1.2 { break }
            await dormi(0.008)
        }
        guard let come else { return }
        esito("cielo-chiusura", ["ok": vuota != nil && spento != nil && buco < 0.3, "come": come, "chiusa-ms": ms(vuota), "spento-ms": ms(spento), "fermo-ms": ms(buco)])
    }

    /// Il permesso della fotocamera iOS lo chiede una volta sola: prima, così l'apertura si misura pulita. Non si aspetta mai all'infinito.
    private func permessi() async {
        func chiesto() -> Bool { AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined }
        guard chiesto() else { return }
        Task { _ = await AVCaptureDevice.requestAccess(for: .video) }
        await dormi(1.2)
        for _ in 0..<3 {
            await comanda(["avvisi": 1], attesa: 40)
            if await attendi(2, { !chiesto() }) != nil { return }
        }
        await comanda(["foto": "permesso-rimasto"])
        esito("cielo-permesso", ["ok": false, "errore": "l'avviso della fotocamera non si è chiuso"])
    }

    /// Un pezzo solo, per rifarlo dopo una correzione: «cielo-dito», «cielo-tocca», «cielo-pizzico», «cielo-tasti»…
    func provaCieloUno(_ quale: String) async {
        RegiaCielo.sposta = 1798576200000 - Date().timeIntervalSince1970 * 1000
        await permessi()
        switch quale {
        case "telefono": await colTelefono(); RegiaCielo.sposta = 0; return
        case "incroci": await incroci(); RegiaCielo.sposta = 0; return
        case "pagine": await lePagine(); RegiaCielo.sposta = 0; return
        case "venti": await venti(); RegiaCielo.sposta = 0; return
        case "libera": await scimmiaLibera(); RegiaCielo.sposta = 0; return
        default: break
        }
        guard await apriCielo("guarda il cielo", "cielo-apre") else { await comanda(["foto": "cielo-non-si-apre"]); await chiudiOcchi(); return }
        await dormi(1.2)
        Self.misureCielo = []
        switch quale {
        case "dito": await ditoSulCielo()
        case "tocca": await toccaGliAstri()
        case "pizzico": await pizzicaIlCielo()
        case "tasti": await iTasti()
        case "corsa": await corsaDentro(8)
        case "elenchi": await gliElenchi()
        case "scheda": await laScheda()
        case "voce": await aVoceNelCielo()
        case "scimmia": await scimmia()
        case "dietro": await dietroUnAltra()
        case "fine": await fine()
        case "foto": await fotoSopra()
        case "notifica": await notifica()
        case "altri": await altriCerchi()
        case "fuori": await fuoriDallApp()
        default: segna("I", "pezzo sconosciuto " + quale)
        }
        lavoroDelCielo("cielo-lavoro-" + quale)
        await chiudiOcchi()
        RegiaCielo.sposta = 0
    }

    /// Dopo aver portato il disegno su un filo a parte: tutto quello che poteva cambiare.
    private func fine() async {
        guard let p = pannello, let g = ganci else { return }
        await comanda(["foto": "cielo-1-aperto"])
        await ditoSulCielo()
        scena?.vai(135, 42)
        regia?.apri(.stelle)
        await attendi(3) { p.aperto && p.pieno == .stelle }
        await dormi(0.6)
        await comanda(["foto": "cielo-4-stelle"])
        await dietroUnAltra()
        // chiusi a voce col cielo acceso
        await zitto()
        let presa: Bool = g.jarvis.comandoScritto("chiudi gli occhi")
        await guardaChiusura(presa ? "a voce" : "a voce, frase non presa")
        await riapre()
        // dalla X
        if await apriCielo("mostrami i pianeti", "cielo-apre-3") {
            await dormi(1)
            let x = await censisci("cielo-x")
            if let r = tasto(x, "Chiudi") { await tocco(centro(r)); await guardaChiusura("dalla X") } else { esito("cielo-chiusura", ["ok": false, "come": "dalla X", "errore": "X non trovata"]) }
        }
        // di corsa, col dito ancora in volo
        if await apriCielo("dov'è Saturno?", "cielo-apre-4") { await dormi(0.2) }
    }

    // MARK: tutto il giro

    func provaCielo() async {
        guard let g = ganci else { return }
        RegiaCielo.sposta = 1798576200000 - Date().timeIntervalSince1970 * 1000                // 29 dicembre 2026, 21:30 a Milano
        await permessi()
        // da zero, e subito la prima domanda: niente è ancora pronto
        guard await apriCielo("guarda il cielo", "cielo-apre-1") else { await comanda(["foto": "cielo-non-si-apre"]); await chiudiOcchi(); return }
        await dormi(1.2)
        await comanda(["foto": "cielo-1-aperto"])
        Self.misureCielo = []
        await ditoSulCielo()
        await toccaGliAstri()
        await pizzicaIlCielo()
        lavoroDelCielo("cielo-lavoro-dito")
        await iTasti()
        await corsaDentro(4)
        await gliElenchi()
        await laScheda()
        await aVoceNelCielo()
        await scimmia()
        lavoroDelCielo("cielo-lavoro-tutto")
        await dietroUnAltra()
        // l'icona: chiude, e prima che gli Occhi si chiudano riapre (così si prova anche l'accensione dal cerchio)
        if regia?.acceso != true { await apriCielo("apri il cielo", "cielo-apre-2") }
        await dormi(0.6)
        let v = await censisci("cielo-cerchi")
        if let r = tasto(v, "Cielo") {
            await tocco(centro(r))
            let spento = await attendi(2) { self.regia?.acceso == false }
            await dormi(0.5)
            await tocco(centro(r))
            let riacceso = await attendi(6) { self.regia?.acceso == true && self.scena?.pronta == true }
            esito("cielo-icona", ["ok": spento != nil && riacceso != nil, "spento-ms": ms(spento), "riacceso-ms": ms(riacceso)])
            await dormi(1)
            await comanda(["foto": "cielo-9-dall-icona"])
            // chiuso dall'icona e basta: senza fotocamera gli Occhi si chiudono da soli
            await tocco(centro(r))
            let via = await attendi(6) { !g.pila.voci.contains { $0.sezione.nome == "Occhi" } }
            esito("cielo-senza-camera", ["ok": via != nil, "chiusi-ms": ms(via), "acceso": regia?.acceso ?? false, "comando": ComandoCielo.acceso, "schermo-sveglio": UIApplication.shared.isIdleTimerDisabled])
        } else { esito("cielo-icona", ["ok": false, "errore": "cerchio Cielo non trovato"]) }
        await chiudiOcchi()
        // la X
        if await apriCielo("mostrami i pianeti", "cielo-apre-3") {
            let aperto = await attendi(4) { self.pannello?.aperto == true && self.pannello?.pieno == .pianeti }
            esito("cielo-apre-coi-pianeti", ["ok": aperto != nil, "ms": ms(aperto)])
            let x = await censisci("cielo-x")
            if let r = tasto(x, "Chiudi") {
                await tocco(centro(r))
                let via = await attendi(4) { g.pila.voceDavanti == nil }
                await dormi(0.6)
                esito("cielo-x", ["ok": via != nil && !ComandoCielo.acceso, "ms": ms(via), "acceso": regia?.acceso ?? false, "schermo-sveglio": UIApplication.shared.isIdleTimerDisabled])
            } else { esito("cielo-x", ["ok": false, "errore": "X non trovata"]) }
        }
        await chiudiOcchi()
        await colTelefono()
        await ottoCerchi()
        await riapre()
        // di giorno
        RegiaCielo.sposta = 1798541400000 - Date().timeIntervalSince1970 * 1000                // le 11:50 dello stesso giorno
        if await apriCielo("dov'è il Sole?", "cielo-apre-giorno") {
            await attendi(4) { self.nomeScelto() == "Sole" }
            await dormi(0.8)
            esito("cielo-giorno", ["ok": nomeScelto() == "Sole", "agganciato": nomeScelto(), "detto": Self.detti.last ?? "-"])
            await comanda(["foto": "cielo-10-giorno"])
        }
        await chiudiOcchi()
        RegiaCielo.sposta = 0
    }

    // MARK: il dito sul cielo

    private func ditoSulCielo() async {
        guard let s = scena else { return }
        // trascinato e tenuto fermo prima di alzarlo: il punto di cielo sotto il dito ci resta (iOS aspetta una decina di punti prima di dire che è un trascinamento)
        let strade: [(Double, Double, Double)] = [(120, 0, 0.35), (-120, 0, 0.35), (0, 90, 0.35), (0, -90, 0.35), (80, 60, 0.25), (-150, -40, 0.6), (30, 0, 0.2), (0, -25, 0.2), (170, 10, 0.12)]
        for (dx, dy, durata) in strade {
            s.vai(150, 45)
            await dormi(0.35)
            let da = CGPoint(x: dx > 0 ? 190 : 260, y: 470), q = s.raggio(P2(Double(da.x), Double(da.y)))
            await dita([Self.strada(da, CGPoint(x: Double(da.x) + dx, y: Double(da.y) + dy), durata: durata, fermo: (0.02, 0.14))])
            await dormi(0.25)
            let p = s.punto(q) ?? P2(-999, -999)
            let vx: Double = p.x - Double(da.x), vy: Double = p.y - Double(da.y), chiesta: Double = (dx * dx + dy * dy).squareRoot(), fatta: Double = (vx * vx + vy * vy).squareRoot()
            let dritta: Bool = (vx * dx + vy * dy) > 0.97 * chiesta * fatta || fatta < 6
            let ok: Bool = fatta <= chiesta + 2 && fatta >= chiesta - 16 && dritta
            esito("cielo-trascina", ["ok": ok, "chiesta": [dx, dy], "in": durata, "fatta": [dieci(vx), dieci(vy)]])
        }
        // lanciato: scivola nello stesso verso e si ferma da solo
        for verso in [-1.0, 1] {
            s.vai(150, 45)
            await dormi(0.35)
            let a0 = s.az
            await dita([Self.strada(CGPoint(x: 196 - verso * 70, y: 480), CGPoint(x: 196 + verso * 70, y: 480), durata: 0.1, fermo: (0.01, 0.0))])
            let a1 = s.az
            await dormi(2.6)
            let a2 = s.az
            await dormi(0.4)
            let col: Double = (a1 - a0) * -verso, dopo: Double = (a2 - a1) * -verso
            esito("cielo-lancio", ["ok": col > 2 && dopo > 2 && abs(s.az - a2) < 0.05, "verso": verso, "col-dito": dieci(col), "scivola": dieci(dopo), "poi-fermo": abs(s.az - a2) < 0.05])
        }
        // lanciato e fermato appoggiando il dito
        s.vai(150, 45)
        await dormi(0.35)
        await dita([Self.strada(CGPoint(x: 280, y: 480), CGPoint(x: 120, y: 480), durata: 0.1, fermo: (0.01, 0.0))])
        await dita([Self.strada(CGPoint(x: 300, y: 420), CGPoint(x: 300, y: 420), durata: 0.3)])
        let f = s.az
        await dormi(0.5)
        esito("cielo-ferma", ["ok": abs(s.az - f) < 0.05, "ancora": dieci(s.az - f)])
        // in alto e in basso ci si ferma ai limiti
        for (dy, n) in [(-150.0, "in basso"), (150, "in alto")] {
            for _ in 0..<7 { await dita([Self.strada(CGPoint(x: 230, y: 430), CGPoint(x: 230, y: 430 + dy), durata: 0.12, fermo: (0.01, 0.02))]) }
            await dormi(1)
            esito("cielo-limite", ["ok": s.alt >= -12.01 && s.alt <= 89.01, "verso": n, "alzo": dieci(s.alt)])
        }
        s.vai(150, 45)
        await dormi(0.5)
    }

    /// Le stelle e i pianeti col dito un po' storto, poi i nomi.
    private func toccaGliAstri() async {
        guard let s = scena, let d = regia?.risorse?.dati else { return }
        let nomi: [String] = ["Betelgeuse", "Rigel", "Sirio", "Aldebaran", "Capella", "Procione", "Castore", "Polluce", "Bellatrix", "Alcione"]
        for n in nomi {
            guard let i = d.stellaDi[n], let v = s.vettore(.stella(i)), v.z > 0.12 else { esito("cielo-tocca", ["ok": true, "nome": n, "saltata": "sotto l'orizzonte"]); continue }
            let a = MotoreCielo.azAlt(v)
            s.vai(a.az - 11, a.alt - 9)                                            // in alto a destra: a sinistra c'è la scheda
            await dormi(0.6)
            guard let w = s.vettore(.stella(i)), let p = s.punto(w) else { continue }
            Self.detti = []
            await tocco(CGPoint(x: p.x + 5, y: p.y - 5))
            await dormi(0.12)
            let subito: Bool = s.sel == .stella(i), preso = nomeScelto()
            await dormi(1.1)                                                      // e resta: non scappa a quello che sta al centro
            esito("cielo-tocca", ["ok": subito && s.sel == .stella(i), "nome": n, "dove": [dieci(p.x), dieci(p.y)], "preso": preso, "dopo-un-secondo": nomeScelto()])
        }
        for (q, n) in [(Pianeta.giove, "Giove"), (.saturno, "Saturno"), (.marte, "Marte"), (.luna, "Luna")] {
            guard let v = s.vettore(.pianeta(q)), v.z > 0.05 else { esito("cielo-tocca", ["ok": true, "nome": n, "saltata": "sotto l'orizzonte"]); continue }
            let a = MotoreCielo.azAlt(v)
            s.vai(a.az - 8, a.alt + 4)
            await dormi(0.6)
            guard let w = s.vettore(.pianeta(q)), let p = s.punto(w) else { continue }
            await tocco(CGPoint(x: p.x - 5, y: p.y + 4))
            await dormi(0.12)
            let subito: Bool = s.sel == .pianeta(q), preso = nomeScelto()
            await dormi(1.1)
            esito("cielo-tocca", ["ok": subito && s.sel == .pianeta(q), "nome": n, "dove": [dieci(p.x), dieci(p.y)], "preso": preso, "dopo-un-secondo": nomeScelto()])
        }
        await comanda(["foto": "cielo-2-toccato"])
        // i nomi scritti: ognuno prende il suo
        for (az, alt) in [(135.0, 45.0), (75, 40), (230, 50), (0, 45), (300, 55)] {
            s.vai(az, alt)
            await dormi(0.9)
            var provati: [Astro] = []
            for _ in 0..<3 {
                s.vai(az, alt)
                await dormi(0.6)
                guard let y = s.etichette.first(where: { !provati.contains($0.astro) }) else { break }
                let a = y.astro
                provati.append(a)
                await tocco(CGPoint(x: (y.rett.x + y.rett.z) / 2, y: (y.rett.y + y.rett.w) / 2))
                await dormi(0.1)
                let subito: Bool = s.sel == a, preso = nomeScelto()
                await dormi(1)
                esito("cielo-nome", ["ok": subito && s.sel == a, "nome": s.nomeDi(a), "preso": preso, "dopo-un-secondo": nomeScelto(), "dove": [dieci(y.rett.x), dieci(y.rett.y)]])
            }
        }
    }

    private func pizzicaIlCielo() async {
        guard let s = scena, let r = regia else { return }
        for (da, a, durata) in [(80.0, 220.0, 0.45), (230.0, 90.0, 0.45), (120.0, 260.0, 0.2), (200.0, 60.0, 0.3)] {
            s.vai(150, 45)
            await dormi(0.4)
            let z0 = r.zoom(), az0 = s.az, al0 = s.alt
            await pizzico(CGPoint(x: 200, y: 470), da: da, a: a, durata: durata)
            await attendi(2) { abs(s.cam.fov - s.campo) < 0.05 }
            let z1 = r.zoom(), giusto: Bool = a > da ? z1 > z0 * 1.2 : z1 < z0 * 0.85 || z1 <= 0.51
            let storto: Double = abs(ParoleCielo.svolta(s.az - az0)) + abs(s.alt - al0)
            esito("cielo-pizzico", ["ok": giusto && storto < 14 && abs(s.cam.fov - s.campo) < 0.1, "da": da, "a": a, "zoom-prima": dieci(z0), "zoom-dopo": dieci(z1), "campo": dieci(s.cam.fov), "spostato": dieci(storto)])
        }
        await comanda(["foto": "cielo-3-pizzico"])
        // i tasti dello zoom
        let v = await censisci("cielo-zoom")
        for (n, atteso) in [("0,5", 0.5), ("2", 2.0), ("3", 3.0), ("1", 1.0)] {
            let c = v.first { $0.tipo == 9 && ($0.nome == n || $0.nome.hasPrefix(n + "×") || $0.nome == n + ",0×") }
            guard let c else { esito("cielo-tasto-zoom", ["ok": false, "tasto": n, "errore": "non trovato", "ci-sono": v.filter { $0.tipo == 9 }.map(\.nome)]); continue }
            await tocco(centro(c.rett))
            await dormi(0.7)
            esito("cielo-tasto-zoom", ["ok": abs(r.zoom() - atteso) < 0.06, "tasto": n, "zoom": dieci(r.zoom()), "campo": dieci(s.cam.fov)])
        }
        r.metteZoom(1)
        await dormi(0.4)
    }

    // MARK: i sette tasti

    /// La parte che scorre sotto i tasti, se c'è: le celle più in là ci sono ma non si vedono.
    private func finestrella(_ v: [Pezzo], sotto y: Double) -> CGRect? { v.first { $0.tipo == 46 && Double($0.rett.minY) > y - 14 && $0.rett.height > 40 }?.rett }

    /// Niente deve stare sopra la scheda, fuori dallo schermo o sotto i cerchi.
    private func posti(_ v: [Pezzo], _ dove: String) {
        guard let r = regia, let w = FasciaAlta.finestra else { return }
        let cima: Double = r.bordoBasso + 10, sotto: Double = ScenaCielo.scheda.y + ScenaCielo.scheda.h
        let c: [CGRect] = Self.cerchi.compactMap { tasto(v, $0) }, k: [CGRect] = Self.nomiTasti.compactMap { tasto(v, $0.1) }
        let largo = Double(w.bounds.width), alto = Double(w.bounds.height)
        let dentro: Bool = (c + k).allSatisfy { Double($0.minX) >= -0.5 && Double($0.maxX) <= largo + 0.5 && Double($0.maxY) <= alto }
        let cerchiSu: Double = c.map { Double($0.minY) }.min() ?? 0, tastiGiu: Double = k.map { Double($0.maxY) }.max() ?? 9999
        // quello che si apre: le celle fra i tasti e i cerchi
        let taglio: Double = finestrella(v, sotto: tastiGiu).map { Double($0.maxY) } ?? 9999
        // solo le celle del pannello: dietro agli Occhi ci sono anche le icone della ruota («Bea», «Satellite»), che non sono del cielo
        let mie: [String] = pannello?.voci.map(\.nome) ?? []
        let ultima: Double = pannello?.aperto != true ? tastiGiu : v.filter { z in z.tipo == 9 && Double(z.rett.minY) > tastiGiu - 1 && Double(z.rett.minY) < min(taglio, cerchiSu - 4) && mie.contains { z.nome.hasPrefix($0) } }
            .map { min(Double($0.rett.maxY), taglio) }.max() ?? tastiGiu
        esito("cielo-posti", ["ok": c.count == 7 && k.count == 7 && dentro && cima >= sotto + 9 && ultima <= cerchiSu + 1, "dove": dove, "cerchi": c.count, "tasti": k.count, "cima": dieci(cima), "scheda-fino-a": dieci(sotto),
                              "ultima-cella": dieci(ultima), "cerchi-da": dieci(cerchiSu), "dentro": dentro])
    }

    private func iTasti() async {
        guard let p = pannello, let s = scena else { return }
        s.vai(135, 42)
        await dormi(1.2)
        var v = await censisci("cielo-chiuso")
        posti(v, "chiuso")
        for (k, nome) in Self.nomiTasti {
            guard let r = tasto(v, nome) else { esito("cielo-tasto", ["ok": false, "tasto": nome, "errore": "non trovato"]); continue }
            await tocco(centro(r))
            let aperto = await attendi(3) { p.aperto && p.tasto == k && p.pieno == k }
            await dormi(0.45)
            esito("cielo-tasto", ["ok": aperto != nil, "tasto": nome, "ms": ms(aperto), "voci": p.voci.count])
            await comanda(["foto": "cielo-4-\(k.rawValue)"])
            v = await censisci("cielo-\(k.rawValue)")
            posti(v, nome)
            // tutto quello che ha un tasto si legge: nessuna cella vuota
            let vuote = v.filter { $0.tipo == 9 && $0.nome.trimmingCharacters(in: .whitespaces).isEmpty }.map { Self.quadro($0.rett) }
            esito("cielo-celle", ["ok": vuote.allSatisfy { $0[1] > 740 }, "dove": nome, "senza-nome": vuote])                  // sotto i cerchi c'è un tasto di JARVIS, non del cielo
        }
        // lo stesso tasto lo richiude, la freccia lo riapre e lo richiude
        if let r = tasto(v, "Mito") {
            await tocco(centro(r))
            let chiuso = await attendi(2) { !p.aperto }
            await dormi(0.4)
            esito("cielo-richiude", ["ok": chiuso != nil, "ms": ms(chiuso)])
        }
        v = await censisci("cielo-freccia")
        if let r = tasto(v, "Apri il pannello") {
            await tocco(centro(r))
            let su = await attendi(2) { p.aperto }
            await dormi(0.4)
            let w = await censisci("cielo-freccia-giu")
            var giu: Double?
            if let q = tasto(w, "Chiudi il pannello") { await tocco(centro(q)); giu = await attendi(2) { !p.aperto } }
            esito("cielo-freccia", ["ok": su != nil && giu != nil, "su-ms": ms(su), "giu-ms": ms(giu)])
        } else { esito("cielo-freccia", ["ok": false, "errore": "freccia non trovata"]) }
        await dormi(0.4)
        // i sette tasti toccati di corsa, senza aspettare che si aprano: vince l'ultimo, col suo contenuto
        for (k, _) in Self.nomiTasti { regia?.tocca(k) }
        for k: PannelloCieloVivo.Tasto in [.stelle, .eventi, .satelliti] { regia?.tocca(k); await dormi(0.03) }
        await attendi(3) { p.aperto && p.pieno == .satelliti }
        await dormi(0.4)
        esito("cielo-corsa", ["ok": p.aperto && p.tasto == .satelliti && p.pieno == .satelliti && !p.voci.isEmpty, "aperto": p.aperto, "tasto": p.tasto.rawValue, "pieno": p.pieno?.rawValue ?? "-", "voci": p.voci.count])
        regia?.chiudiPannello()
        await dormi(0.4)
        // negli spazi fra un tasto e l'altro il cielo non sente niente
        v = await censisci("cielo-spazi")
        if let a = tasto(v, "Eventi"), let b = tasto(v, "Posizione"), let c = tasto(v, "Stelle") {
            for (che, q) in [("fra due tasti", CGPoint(x: (a.maxX + b.minX) / 2, y: a.midY)), ("fra le due file", CGPoint(x: a.midX, y: (c.maxY + a.minY) / 2)), ("sopra il primo", CGPoint(x: c.midX, y: c.minY - 1.5)),
                             ("accanto alla freccia", CGPoint(x: (tasto(v, "Mito")?.maxX ?? 330) + 1, y: a.midY))] {
                let prima = s.sel, az0 = s.az
                await tocco(q)
                await dormi(0.3)
                esito("cielo-spazi", ["ok": abs(s.az - az0) < 0.01 && s.sel == prima, "dove": che, "aperto": p.aperto, "agganciato": nomeScelto()])
                if p.aperto { regia?.chiudiPannello(); await dormi(0.35) }
            }
        }
        await diCorsa()
    }

    /// Chiuso e riaperto di corsa, con ogni attesa: quello che si apre si vede sempre tutto (il primo giro del robot lo ha trovato vuoto).
    private func diCorsa() async {
        guard let p = pannello, let r = regia, let s = scena else { return }
        if let i = r.risorse?.dati.stellaDi["Betelgeuse"] { s.aggancia(.stella(i)) }
        r.chiudiPannello()
        await dormi(0.7)
        let chiuso: Double = r.bordoBasso
        for attesa in [0.0, 0.01, 0.03, 0.06, 0.1, 0.14, 0.18, 0.24, 0.3] {
            r.apri(.posizione)
            await attendi(2) { p.aperto && p.pieno == .posizione }
            await dormi(0.5)
            let su: Double = r.bordoBasso
            r.chiudiPannello()
            if attesa > 0 { await dormi(attesa) }
            r.apri(.mito)
            await attendi(2) { p.aperto && p.pieno == .mito }
            await dormi(0.6)
            let dopo: Double = r.bordoBasso
            if attesa == 0 { await comanda(["foto": "cielo-4-di-corsa"]) }
            r.apri(.stelle)
            await dormi(0.03)
            r.chiudiPannello()
            await dormi(0.8)
            esito("cielo-di-corsa", ["ok": su < chiuso - 20 && dopo < chiuso - 20 && abs(r.bordoBasso - chiuso) < 1.5 && !p.aperto && p.pieno == nil, "attesa-ms": Int(attesa * 1000), "chiuso": dieci(chiuso), "aperto": dieci(su), "riaperto": dieci(dopo), "richiuso": dieci(r.bordoBasso)])
        }
    }

    /// Il pannello che si apre e si chiude, fotogramma per fotogramma: cresce, non salta.
    private func mossa() async {
        guard let p = pannello, let r = regia else { return }
        func segui(_ quanto: Double) async -> [Double] {
            var v: [Double] = []
            let t0 = CACurrentMediaTime()
            var cambiato = t0                                                          // finché si muove: su un Mac lento ci mette di più
            while CACurrentMediaTime() - t0 < quanto || CACurrentMediaTime() - cambiato < 0.35, CACurrentMediaTime() - t0 < 3 {
                let b = dieci(r.bordoBasso)
                if v.last != b { v.append(b); cambiato = CACurrentMediaTime() }
                await dormi(0.004)
            }
            return v
        }
        r.chiudiPannello()
        await dormi(0.7)
        r.apri(.costellazioni)
        let su: [Double] = await segui(0.5)
        r.chiudiPannello()
        let giu: [Double] = await segui(0.45)
        r.apri(.costellazioni)
        await attendi(2) { p.aperto }
        await dormi(0.06)
        r.chiudiPannello()
        await dormi(0.05)
        r.apri(.costellazioni)
        let ripreso: [Double] = await segui(0.5)
        r.chiudiPannello()
        await dormi(0.5)
        esito("cielo-mossa", ["ok": su.count > 3 && giu.count > 3 && su.last == ripreso.last && su.first == giu.last, "su": su, "giu": giu, "ripreso": ripreso])
    }

    /// Aperto, chiuso e riaperto di corsa col cielo spento e riacceso ogni volta: a ogni accensione le viste si iscrivono da capo, e la sera del 29
    /// dicembre in certe accensioni si riapriva sempre vuoto, in altre mai.
    private func corsaDentro(_ volte: Int) async {
        guard let p = pannello, let r = regia, let s = scena else { return }
        await mossa()
        for volta in 0..<volte {
            if volta > 0 {
                r.spegni()
                await dormi(0.4)
                let su: Bool = await r.accendi()
                guard su else { esito("cielo-corsa-riacceso", ["ok": false, "volta": volta, "errore": "non si è riacceso"]); return }
                await dormi(0.4)
            }
            if let i = r.risorse?.dati.stellaDi["Betelgeuse"] { s.aggancia(.stella(i)) }
            r.chiudiPannello()
            await dormi(0.6)
            let chiuso: Double = r.bordoBasso
            var vuoti = 0, bordi: [Double] = []
            for attesa in [0.0, 0.04, 0.12, 0.2] {
                r.apri(.posizione)
                await attendi(2) { p.aperto && p.pieno == .posizione }
                await dormi(0.3)
                r.chiudiPannello()
                if attesa > 0 { await dormi(attesa) }
                r.apri(.mito)
                await attendi(2) { p.aperto && p.pieno == .mito }
                await dormi(0.4)
                let dopo: Double = r.bordoBasso
                bordi.append(dieci(dopo))
                if dopo > chiuso - 20 { vuoti += 1; if vuoti == 1 { await comanda(["foto": "cielo-4-vuoto-\(volta)"]) } }
                r.chiudiPannello()
                await dormi(0.5)
            }
            esito("cielo-corsa-riacceso", ["ok": vuoti == 0 && abs(r.bordoBasso - chiuso) < 1.5, "volta": volta, "vuoti": vuoti, "su": bordi.count, "chiuso": dieci(chiuso), "riaperti": bordi])
        }
    }

    // MARK: quello che si apre

    private func gliElenchi() async {
        guard let p = pannello, let s = scena, let r = regia else { return }
        for (k, nome) in Self.nomiTasti.prefix(4) {
            s.vai(135, 42)
            await dormi(0.4)
            r.apri(k)
            await attendi(3) { p.aperto && p.pieno == k }
            await dormi(0.5)
            let v = await censisci("cielo-elenco-\(k.rawValue)")
            // scorre senza muovere il cielo
            if let q = tasto(v, "Mito"), let w = FasciaAlta.finestra {
                let zona = CGRect(x: 0, y: q.maxY - 6, width: w.bounds.width, height: 210)
                if let l = listaIn(zona) {
                    let y0 = Double(l.contentOffset.y), az0 = s.az, al0 = s.alt, c = l.convert(CGPoint(x: l.bounds.midX, y: l.bounds.maxY - 22), to: nil)
                    await dita([Self.strada(c, CGPoint(x: c.x + 2, y: c.y - 90), durata: 0.25, fermo: (0.01, 0.06))])
                    let ferma = await attendi(3) { !l.isDecelerating && !l.isDragging && !l.isTracking }
                    await dormi(0.15)
                    let y1 = Double(l.contentOffset.y), corsa = Double(l.contentSize.height - l.bounds.height)
                    esito("cielo-scorre", ["ok": (y1 - y0 > 30 || corsa < 45) && abs(s.az - az0) + abs(s.alt - al0) < 0.01, "elenco": nome, "ferma-ms": ms(ferma), "punti": dieci(y1 - y0), "corsa": dieci(corsa), "cielo-mosso": dieci(abs(s.az - az0) + abs(s.alt - al0))])
                    let z = await censisci("cielo-elenco-giu-\(k.rawValue)")
                    let su = Double(tasto(z, "Mito")?.maxY ?? 0), f = finestrella(z, sotto: su)
                    if let voce = p.voci.last(where: { x in x.astro != nil && z.contains { $0.tipo == 9 && $0.nome.hasPrefix(x.nome) && Double($0.rett.minY) > su && $0.rett.maxY <= (f?.maxY ?? 9999) + 1 } }), let c = z.first(where: { $0.tipo == 9 && $0.nome.hasPrefix(voce.nome) && Double($0.rett.minY) > su }) {
                        Self.detti = []
                        let prima = s.sel
                        await tocco(centro(c.rett))
                        await attendi(4) { voce.su ? s.sel == voce.astro && !p.aperto : !Self.detti.isEmpty }
                        await dormi(0.3)
                        esito("cielo-scorso-e-toccato", ["ok": voce.su ? s.sel == voce.astro && !p.aperto : p.aperto && !Self.detti.isEmpty, "elenco": nome, "voce": voce.nome, "adesso-c-e": voce.su, "prima": prima.map { s.nomeDi($0) } ?? "-", "preso": nomeScelto(), "aperto": p.aperto, "detto": Self.detti.last ?? "-"])
                    }
                    r.chiudiPannello()
                    await dormi(0.5)
                    s.vai(135, 42)
                    r.apri(k)
                    await attendi(3) { p.aperto && p.pieno == k }
                    await dormi(0.5)
                } else { esito("cielo-scorre", ["ok": p.voci.count <= 12, "elenco": nome, "voci": p.voci.count, "nota": "sta tutto senza scorrere"]) }
            }
            // la prima che adesso c'è: ci si va, e il pannello si chiude
            // (sotto i tasti: anche la scheda in alto comincia col nome dell'astro)
            let tasti: Double = Double(tasto(v, "Mito")?.maxY ?? 0)
            if let voce = p.voci.first(where: { $0.su && $0.astro != nil }), let c = v.first(where: { $0.tipo == 9 && $0.nome.hasPrefix(voce.nome) && Double($0.rett.minY) > tasti }) {
                Self.detti = []
                await tocco(centro(c.rett))
                let arrivato = await attendi(4) { s.sel == voce.astro }
                await dormi(0.3)
                esito("cielo-vai", ["ok": arrivato != nil && !p.aperto, "elenco": nome, "voce": voce.nome, "ms": ms(arrivato), "preso": nomeScelto(), "aperto": p.aperto, "detto": Self.detti.last ?? "-"])
            } else { esito("cielo-vai", ["ok": k == .satelliti, "elenco": nome, "nota": "nessuna voce adesso in cielo"]) }
            // una che adesso non c'è: JARVIS dice quando torna, l'elenco resta
            r.apri(k)
            await attendi(3) { p.aperto && p.pieno == k }
            await dormi(0.5)
            let u = await censisci("cielo-elenco2-\(k.rawValue)"), alto = Double(r.bordoBasso) + 10
            let giu: Double = finestrella(u, sotto: Double(tasto(u, "Mito")?.maxY ?? 0)).map { Double($0.maxY) } ?? Double(tasto(u, "Cielo")?.minY ?? 700)
            if let voce = p.voci.first(where: { x in !x.su && x.astro != nil && u.contains { $0.tipo == 9 && $0.nome.hasPrefix(x.nome) && Double($0.rett.minY) > alto && Double($0.rett.maxY) <= giu + 1 } }),
               let c = u.first(where: { $0.tipo == 9 && $0.nome.hasPrefix(voce.nome) && Double($0.rett.minY) > alto }) {
                Self.detti = []
                await tocco(centro(c.rett))
                await attendi(2) { !Self.detti.isEmpty }
                esito("cielo-non-ce", ["ok": p.aperto && !Self.detti.isEmpty, "elenco": nome, "voce": voce.nome, "detto": Self.detti.last ?? "-", "aperto": p.aperto])
            }
            r.chiudiPannello()
            await dormi(0.35)
        }
        // EVENTI: stanotte e i prossimi
        r.apri(.eventi)
        await attendi(3) { p.aperto && p.pieno == .eventi }
        await dormi(0.6)
        let v = await censisci("cielo-eventi2")
        for (nome, atteso) in [("Prossimi", true), ("Stanotte", false)] {
            guard let q = tasto(v, nome) else { esito("cielo-eventi", ["ok": false, "tasto": nome, "errore": "non trovato"]); continue }
            let prima = p.voci
            await tocco(centro(q))
            let fatto = await attendi(8) { p.prossimi == atteso && p.voci != prima }
            await dormi(0.4)
            esito("cielo-eventi", ["ok": fatto != nil && !p.voci.isEmpty, "tasto": nome, "ms": ms(fatto), "voci": p.voci.map { $0.nome + " · " + $0.sotto }])
            await comanda(["foto": "cielo-5-\(nome.lowercased())"])
        }
        r.chiudiPannello()
        await dormi(0.4)
    }

    private func laScheda() async {
        guard let p = pannello, let s = scena, let r = regia, let d = r.risorse?.dati else { return }
        if let i = d.stellaDi["Betelgeuse"] { s.vai(135, 42); await dormi(0.4); s.aggancia(.stella(i)) }
        await attendi(3) { r.scheda.visibile }
        await dormi(0.6)
        let S = ScenaCielo.scheda
        esito("cielo-scheda", ["ok": r.scheda.visibile && r.scheda.dati != nil, "titolo": r.scheda.dati?.titolo ?? "-", "sotto": r.scheda.dati?.sotto ?? "-", "righe": (r.scheda.dati?.righe ?? []).map { "\($0.k) \($0.v)" }])
        await tocco(CGPoint(x: S.x + S.w / 2, y: S.y + S.h / 2))
        let su = await attendi(3) { p.aperto && p.pieno == .posizione }
        await dormi(0.5)
        await tocco(CGPoint(x: S.x + S.w / 2, y: S.y + S.h - 20))
        let giu = await attendi(3) { !p.aperto }
        esito("cielo-scheda-toccata", ["ok": su != nil && giu != nil, "apre-ms": ms(su), "chiude-ms": ms(giu)])
        await dormi(0.4)
        // trascinare partendo dalla scheda non deve bloccare niente
        await dita([Self.strada(CGPoint(x: S.x + 60, y: S.y + 80), CGPoint(x: S.x + 200, y: S.y + 160), durata: 0.25)])
        await dormi(0.4)
        esito("cielo-dalla-scheda", ["ok": r.acceso, "aperto": p.aperto])
        r.chiudiPannello()
        // MITO: il testo intero scorre
        if let k = d.figuraDi["Ori"] { s.aggancia(.costellazione(k)) }
        r.apri(.mito)
        await attendi(3) { p.aperto && p.pieno == .mito }
        await dormi(0.6)
        await comanda(["foto": "cielo-6-orione-mito"])
        r.apri(.mito, dalSenso: true)
        await dormi(0.6)
        await comanda(["foto": "cielo-6-orione-senso"])
        esito("cielo-mito", ["ok": p.aperto && r.bordoBasso < 545 && p.mito != nil && !(p.mito?.mito.isEmpty ?? true) && !(p.mito?.senso.isEmpty ?? true), "mito": p.mito?.sopra ?? "-", "senso": p.mito?.sotto ?? "-"])
        r.chiudiPannello()
        await dormi(0.4)
    }

    // MARK: le frasi, con la strada vera

    private func aVoceNelCielo() async {
        guard let g = ganci, let p = pannello, let s = scena, let r = regia else { return }
        s.vai(135, 42)
        await dormi(1)
        func e(_ k: PannelloCieloVivo.Tasto) -> Bool { p.aperto && p.tasto == k && p.pieno == k }
        let frasi: [(String, () -> Bool)] = [
            ("mostrami i pianeti", { e(.pianeti) }), ("costellazioni", { e(.costellazioni) }), ("satelliti", { e(.satelliti) }), ("mostrami le stelle", { e(.stelle) }),
            ("cosa si vede stanotte?", { e(.eventi) && !p.prossimi }), ("che eventi ci sono in cielo?", { e(.eventi) && p.prossimi }), ("chiudi il pannello", { !p.aperto }),
            ("dov'è Orione?", { s.sel == r.risorse?.dati.figuraDi["Ori"].map { Astro.costellazione($0) } }), ("raccontami il mito", { e(.mito) && !p.dalSenso }), ("che senso ha?", { e(.mito) && p.dalSenso }),
            ("quando tramonta?", { e(.posizione) }), ("quanto è lontana?", { e(.posizione) }), ("chiudi la scheda", { !p.aperto }),
            ("dov'è Betelgeuse?", { s.sel == r.risorse?.dati.stellaDi["Betelgeuse"].map { Astro.stella($0) } }), ("quanto è lontana?", { e(.posizione) }), ("un'altra", { s.sel?.specie == .stella && s.sel != r.risorse?.dati.stellaDi["Betelgeuse"].map { Astro.stella($0) } && p.agganciato == s.sel }),
            ("che costellazione è?", { if case .costellazione? = s.sel { return true }; return false }), ("dov'è Giove?", { s.sel == .pianeta(.giove) }), ("dov'è Saturno?", { s.sel == .pianeta(.saturno) }),
            ("quanto è lontana Vega?", { true }), ("quando passa la Stazione spaziale?", { true }), ("segui il telefono", { s.aMano }), ("allinea il cielo", { true }),
            ("dov'è Venere?", { true }), ("che stella è quella?", { s.sel != nil }), ("cosa sto guardando?", { s.sel != nil }),
        ]
        for (frase, giusto) in frasi {
            await zitto()
            Self.detti = []
            let presa = g.jarvis.comandoScritto(frase)
            let fatto = await attendi(3.5, giusto), detto = await attendi(2.5) { !Self.detti.isEmpty || frase.hasPrefix("chiudi") }
            esito("cielo-frase", ["ok": presa && fatto != nil && detto != nil && r.acceso, "frase": frase, "presa": presa, "ms": ms(fatto), "detto": Self.detti.last ?? "-", "agganciato": nomeScelto(), "tasto": p.aperto ? p.tasto.rawValue : "-"])
            await dormi(0.25)
        }
        // le frasi degli altri: il cielo non le prende (non si mandano: andrebbero al cervello)
        for f in ["che tempo fa domani?", "metti la musica", "raccontami la storia di Roma", "dov'è Bea?", "un'altra birra", "chiama Matteo", "zoom", "scatta"] {
            var suo = false
            if case .cielo? = ComandoOcchi.riconosci(f) { suo = true }
            esito("cielo-non-sue", ["ok": !suo, "frase": f])
        }
        // lo zoom a voce, come nella fotocamera
        for (f, atteso) in [("zoom", true), ("allarga", false)] {
            await zitto()
            let z0 = r.zoom(), presa = g.jarvis.comandoScritto(f)
            await dormi(0.8)
            let z1 = r.zoom()
            esito("cielo-zoom-voce", ["ok": presa && r.acceso && (atteso ? z1 > z0 : z1 < z0), "frase": f, "prima": dieci(z0), "dopo": dieci(z1)])
        }
        r.metteZoom(1)
        r.chiudiPannello()
        await dormi(0.4)
    }

    // MARK: la scimmia

    /// Duecento gesti a caso, anche a due dita: il cielo resta in piedi e i numeri restano numeri.
    private func scimmia() async {
        guard let p = pannello, let s = scena, let r = regia, let w = FasciaAlta.finestra else { return }
        var c = Caso(s: 29_12_2026), fatti = 0, rotti = 0
        let v = await censisci("cielo-scimmia")
        let vietati: [CGRect] = [tasto(v, "Cielo"), tasto(v, "Chiudi"), tasto(v, "Manda allo Studio")].compactMap { $0?.insetBy(dx: -14, dy: -14) }
        let W = Double(w.bounds.width), H = Double(w.bounds.height)
        func punto() -> CGPoint {
            for _ in 0..<20 { let q = CGPoint(x: c.fra(26, W - 42), y: c.fra(112, H - 104)); if !vietati.contains(where: { $0.contains(q) }) { return q } }
            return CGPoint(x: W / 2, y: 460)
        }
        for i in 0..<200 where !robotMuto {
            let che = c.passo(), a = punto()
            if che < 0.5 { await tocco(a, durata: c.fra(0.02, 0.12)) }
            else if che < 0.85 {
                let b = CGPoint(x: max(26, min(W - 26, Double(a.x) + c.fra(-190, 190))), y: max(110, min(H - 60, Double(a.y) + c.fra(-220, 220))))
                await dita([Self.strada(a, b, durata: c.fra(0.06, 0.4), fermo: (0.01, c.fra(0, 0.08)))])
            } else { await pizzico(CGPoint(x: c.fra(150, 240), y: c.fra(400, 520)), da: c.fra(60, 200), a: c.fra(60, 260), durata: c.fra(0.1, 0.4)) }
            fatti += 1
            let q: [Double] = [s.az, s.alt, s.cam.fov, s.cam.F.x, s.cam.F.y, s.cam.F.z, r.zoom()]
            if q.contains(where: { !$0.isFinite }) { rotti += 1 }
            if !r.acceso { esito("cielo-scimmia", ["ok": false, "gesto": i, "errore": "il cielo si è spento", "dove": [Double(a.x), Double(a.y)]]); break }
        }
        await dormi(1.2)
        await comanda(["foto": "cielo-7-dopo-la-scimmia"])
        esito("cielo-scimmia", ["ok": fatti == 200 && rotti == 0 && r.acceso && s.pronta && p.aperto == (p.aperto && p.pieno != nil), "gesti": fatti, "numeri-rotti": rotti, "tasto": p.tasto.rawValue, "aperto": p.aperto, "agganciato": nomeScelto()])
        // dopo tutto quel giro risponde ancora
        r.chiudiPannello()
        r.metteZoom(1)
        s.vai(135, 42)
        await dormi(0.8)
        let az0 = s.az
        await dita([Self.strada(CGPoint(x: 260, y: 470), CGPoint(x: 160, y: 470), durata: 0.3, fermo: (0.02, 0.12))])
        await dormi(0.3)
        esito("cielo-dopo-la-scimmia", ["ok": abs(s.az - az0) > 6, "girato": dieci(s.az - az0)])
    }

    /// Un'altra sezione davanti: il cielo si ferma; tornati, riparte.
    private func dietroUnAltra() async {
        guard let g = ganci, let r = regia else { return }
        let prima = Self.misureCielo.count
        await apri(.meteo)
        let dietro: Bool = r.inPausa, comando: Bool = ComandoCielo.acceso
        let m0 = Self.misureCielo.count
        await dormi(1)
        let fermo: Bool = Self.misureCielo.count == m0
        // gli Occhi tornano davanti, come dalle pagine olografiche
        if let id = g.pila.voci.first(where: { $0.sezione.nome == "Occhi" })?.id { g.naviga.chiesta = .porta(id) }
        let torna = await attendi(6) { g.pila.voceDavanti?.sezione.nome == "Occhi" && !r.inPausa }
        await dormi(0.6)
        let m1 = Self.misureCielo.count
        await dormi(1)
        esito("cielo-dietro", ["ok": dietro && !comando && fermo && torna != nil && Self.misureCielo.count > m1, "in-pausa": dietro, "comando-acceso": comando, "fermo": fermo, "torna-ms": ms(torna),
                               "fotogrammi-prima": prima, "davanti": g.pila.voceDavanti?.sezione.nome ?? "-", "fotogrammi-dopo": Self.misureCielo.count - m1])
        await comanda(["foto": "cielo-8-tornato"])
    }

    // MARK: col telefono che punta (finto: sull'iPhone virtuale la bussola non c'è)

    /// Il cielo segue il telefono; col dito si stacca e compare SEGUI; «dov'è Saturno?» mette la freccia; «allinea» corregge la bussola.
    private func colTelefono() async {
        SensiCielo.finto = { t in (az: 135 + 0.12 * sin(t * 9), alt: 42 + 0.1 * sin(t * 7.3), rollio: 0.02) }        // la mano trema un poco
        defer { SensiCielo.finto = nil }
        guard await apriCielo("guarda il cielo", "cielo-telefono-apre"), let r = regia, let s = scena else { await chiudiOcchi(); return }
        await dormi(1)
        func guarda() -> (az: Double, alt: Double) { MotoreCielo.azAlt(s.cam.F) }
        func vicino(_ a: Double, _ h: Double) -> Bool { let g = guarda(); return abs(ParoleCielo.svolta(g.az - a)) < 1 && abs(g.alt - h) < 1 }
        esito("cielo-telefono", ["ok": r.conBussola && !r.aMano && vicino(135, 42), "guarda": [dieci(guarda().az), dieci(guarda().alt)], "righe": r.righe.righe.map { $0.testo }])
        // si gira di 60 gradi in un secondo: il cielo gli sta dietro
        let t0 = CACurrentMediaTime()
        SensiCielo.finto = { t in let u = max(0, min(1, t - t0)); return (az: 135 + 60 * u, alt: 42 - 12 * u, rollio: 0) }
        await dormi(1.6)
        esito("cielo-telefono-gira", ["ok": vicino(195, 30), "guarda": [dieci(guarda().az), dieci(guarda().alt)]])
        // col dito si stacca dal telefono e compare SEGUI; toccato, il cielo torna dove punta il telefono e SEGUI sparisce
        await dita([Self.strada(CGPoint(x: 260, y: 470), CGPoint(x: 120, y: 470), durata: 0.3, fermo: (0.02, 0.12))])
        let mano = await attendi(2) { r.aMano }
        await dormi(0.5)
        let lontano = abs(ParoleCielo.svolta(guarda().az - 195))
        await comanda(["foto": "cielo-11-segui"])
        let v = await censisci("cielo-segui")
        if let b = tasto(v, "Segui il telefono") {
            let miei: Set<String> = Set(Self.cerchi + Self.nomiTasti.map { $0.1 } + ["Apri il pannello", "Chiudi il pannello", "0,5", "1", "2", "3", "0,5×", "1×", "2×", "3×"])
            let sopra: [String] = v.filter { $0.tipo == 9 && miei.contains($0.nome) && $0.rett.insetBy(dx: 1, dy: 1).intersects(b) }.map { $0.nome }
            await tocco(centro(b))
            let torna = await attendi(3) { !r.aMano }
            await dormi(0.5)
            let w = await censisci("cielo-segui-dopo")
            esito("cielo-segui", ["ok": mano != nil && lontano > 5 && torna != nil && vicino(195, 30) && tasto(w, "Segui il telefono") == nil && sopra.isEmpty, "staccato-ms": ms(mano), "girato": dieci(lontano),
                                  "torna-ms": ms(torna), "guarda": [dieci(guarda().az), dieci(guarda().alt)], "sopra-altri-tasti": sopra, "sparito": tasto(w, "Segui il telefono") == nil])
        } else { esito("cielo-segui", ["ok": false, "errore": "SEGUI non trovato", "a-mano": r.aMano]) }
        // la freccia; girandosi da quella parte lo si trova
        func punta(_ a: Astro) {
            guard let q = s.vettore(a) else { return }
            let x = MotoreCielo.azAlt(q), da = guarda(), t1 = CACurrentMediaTime()
            SensiCielo.finto = { t in let u = max(0, min(1, (t - t1) / 0.8)); return (az: da.az + ParoleCielo.svolta(x.az - da.az) * u, alt: da.alt + (x.alt - da.alt) * u, rollio: 0) }
        }
        await zitto()
        Self.detti = []
        let presa: Bool = ganci?.jarvis.comandoScritto("dov'è Saturno?") ?? false
        let freccia = await attendi(3) { s.guida == .pianeta(.saturno) }
        await dormi(0.7)
        await comanda(["foto": "cielo-12-freccia"])
        punta(.pianeta(.saturno))
        let arrivato = await attendi(4) { s.sel == .pianeta(.saturno) }
        await dormi(0.5)
        esito("cielo-freccia-telefono", ["ok": presa && freccia != nil && arrivato != nil && !r.aMano, "freccia-ms": ms(freccia), "arrivato-ms": ms(arrivato), "detto": Self.detti])
        // la bussola è storta: l'astro vero sta 40 punti più a destra di dove lo si disegna, e lo si tocca lì
        await zitto()
        _ = ganci?.jarvis.comandoScritto("allinea il cielo")
        await attendi(3) { s.daAllineare != nil }
        if let x = s.daAllineare {
            punta(x)
            await dormi(1.5)
            if let w = s.vettore(x), let p = s.punto(w) {
                let prima = s.correzione
                await tocco(CGPoint(x: p.x + 40, y: p.y))
                await dormi(0.5)
                let k = abs(s.correzione - prima)
                esito("cielo-allinea", ["ok": k > 2 && k < 8 && s.sel == x && s.daAllineare == nil, "chi": s.nomeDi(x), "gradi": dieci(s.correzione - prima)])
            } else { esito("cielo-allinea", ["ok": false, "errore": "l'astro non è sullo schermo", "chi": s.nomeDi(x)]) }
        } else { esito("cielo-allinea", ["ok": false, "errore": "non chiede di allineare"]) }
        await chiudiOcchi()
    }

    // MARK: otto cerchi (sul telefono vero c'è anche X-RAY; sull'iPhone virtuale ARKit non c'è e sarebbero sette)

    static var otto = false
    private func ottoCerchi() async {
        Self.otto = true
        defer { Self.otto = false }
        guard await apriCielo("guarda il cielo", "cielo-otto-apre"), let s = scena, let p = pannello, let w = FasciaAlta.finestra else { await chiudiOcchi(); return }
        s.vai(135, 42)
        await dormi(1.2)
        var v = await censisci("cielo-otto")
        await comanda(["foto": "cielo-13-otto"])
        let nomi: [String] = ["Flash", "Etichette", "Ologramma", "Cerca", "Manda allo Studio", "Aereo", "X-Ray", "Cielo"]
        let c: [CGRect] = nomi.compactMap { tasto(v, $0) }
        let spazi: [Double] = zip(c, c.dropFirst()).map { Double($1.minX - $0.maxX) }
        let dentro: Bool = c.allSatisfy { $0.minX >= 0 && $0.maxX <= w.bounds.width && $0.maxY <= w.bounds.height }, fila: Bool = c.allSatisfy { abs($0.minY - (c.first?.minY ?? 0)) < 1 }
        esito("cielo-otto", ["ok": c.count == 8 && dentro && fila && spazi.allSatisfy { $0 >= -0.6 }, "cerchi": c.count, "mancano": nomi.filter { tasto(v, $0) == nil }, "da": dieci(Double(c.first?.minX ?? -1)),
                             "a": dieci(Double(c.last?.maxX ?? -1)), "largo": dieci(Double(w.bounds.width)), "spazi": spazi.map { dieci($0) }, "in-fila": fila])
        // coi tasti aperti, e ogni cerchio toccato in mezzo è il suo: il cielo si chiude dal suo cerchio, che adesso è l'ottavo
        if let r = tasto(v, "Stelle") { await tocco(centro(r)); await attendi(3) { p.aperto && p.pieno == .stelle } }
        await dormi(0.5)
        await comanda(["foto": "cielo-13-otto-aperto"])
        v = await censisci("cielo-otto-aperto")
        if let r = tasto(v, "Cielo") {
            await tocco(centro(r))
            let spento = await attendi(2) { self.regia?.acceso == false }
            esito("cielo-otto-spegne", ["ok": spento != nil, "ms": ms(spento)])
        } else { esito("cielo-otto-spegne", ["ok": false, "errore": "cerchio Cielo non trovato"]) }
        await chiudiOcchi()
    }

    // MARK: chiusi e riaperti di corsa

    /// Senza fotocamera, chiuso il cielo dal suo cerchio gli Occhi si chiudono dopo due secondi. Se intanto lui li ha chiusi e riaperti, quelli nuovi
    /// restano (il giro delle 10:55 li ha trovati chiusi). E di quelli vecchi non resta niente: né in memoria, né lo schermo tenuto acceso.
    private func riapre() async {
        guard let g = ganci else { return }
        guard await apriCielo("guarda il cielo", "cielo-riapre-1") else { await chiudiOcchi(); return }
        await dormi(0.8)
        let vecchia = Debole(regia)
        let v = await censisci("cielo-riapre")
        if let r = tasto(v, "Cielo") { await tocco(centro(r)) } else { esito("cielo-riapre", ["ok": false, "errore": "cerchio Cielo non trovato"]) }
        await attendi(2) { self.regia?.acceso == false }
        await chiudiOcchi()
        let aperti = await apriCielo("dov'è Giove?", "cielo-riapre-2")
        await attendi(4) { self.nomeScelto() == "Giove" }
        await dormi(2.4)
        let ancora: Bool = g.pila.voci.contains { $0.sezione.nome == "Occhi" }
        esito("cielo-riapre", ["ok": aperti && ancora && regia?.acceso == true && nomeScelto() == "Giove", "occhi-aperti": ancora, "acceso": regia?.acceso ?? false, "agganciato": nomeScelto()])
        let libera = await attendi(20) { vecchia.cosa == nil }                                       // le orbite chieste a CelesTrak la tengono al massimo 15 secondi
        esito("cielo-in-memoria", ["ok": libera != nil, "ms": ms(libera)])
        // chiusi appena il cielo comincia ad accendersi: non si accende più niente
        await chiudiOcchi()
        await zitto()
        _ = g.jarvis.comandoScritto("guarda il cielo")
        let acceso = await attendi(8) { self.regia?.acceso == true }
        g.chiudiSezioni()
        await dormi(2.6)
        esito("cielo-chiuso-di-corsa", ["ok": acceso != nil && !ComandoCielo.acceso && !UIApplication.shared.isIdleTimerDisabled && regia?.acceso != true, "comando": ComandoCielo.acceso,
                                         "schermo-sveglio": UIApplication.shared.isIdleTimerDisabled, "resta": regia != nil, "acceso": regia?.acceso ?? false])
        await chiudiOcchi()
    }

    // MARK: gli incroci (29 dic, 18:51: «facciamo un ricontrollo a fondo di nuovo su anche su tutto»)

    /// Il cielo insieme al resto dell'app: FOTO sopra, una notifica che arriva, gli altri cerchi, una domanda che non è sua, fuori dall'app, le pagine
    /// che girano, venti aperture di fila, la scimmia che tocca dappertutto.
    private func incroci() async {
        guard await apriCielo("guarda il cielo", "cielo-incroci-apre") else { await comanda(["foto": "cielo-non-si-apre"]); await chiudiOcchi(); return }
        await dormi(1.2)
        Self.misureCielo = []
        await fotoSopra()
        await notifica()
        await altriCerchi()
        await fuoriDallApp()
        lavoroDelCielo("cielo-lavoro-incroci")
        await chiudiOcchi()
        await lePagine()
        await venti()
        await scimmiaLibera()
    }

    /// Una foto finta da scegliere: sull'iPhone virtuale la fotocamera non c'è.
    private func fotoFinta(_ k: Int) -> Data? {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let c: [UIColor] = [UIColor.systemRed, UIColor.systemGreen, UIColor.systemOrange]
        let i = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 800), format: f).image { x in
            c[k % c.count].setFill()
            x.fill(CGRect(x: 0, y: 0, width: 600, height: 800))
        }
        return i.jpegData(compressionQuality: 0.7)
    }

    /// Le foto da scegliere col cielo aperto: la miniatura non copre niente, FOTO sopra ferma il cielo, il dito gira le foto e non le stelle, e tornati riparte.
    private func fotoSopra() async {
        guard let g = ganci, let s = scena, let r = regia, let p = pannello, let w = FasciaAlta.finestra else { return }
        let mie: [UUID] = (0..<3).compactMap { k in fotoFinta(k).flatMap { FotoOcchi.condivise.aggiungi([$0]) } }
        let W = Double(w.bounds.width)
        s.vai(135, 42)
        await dormi(1)
        await comanda(["foto": "cielo-14-miniatura"])
        posti(await censisci("cielo-miniatura"), "con la miniatura")
        r.apri(.stelle)
        await attendi(3) { p.aperto && p.pieno == .stelle }
        await dormi(0.6)
        await comanda(["foto": "cielo-14-miniatura-stelle"])
        posti(await censisci("cielo-miniatura-stelle"), "con la miniatura e le stelle")
        for giro in 0..<2 {
            Self.fermoMax = 0
            var presa = true
            if giro == 0 {
                await zitto()
                presa = g.jarvis.comandoScritto("fammi vedere le foto")
            } else {
                let v = await censisci("cielo-miniatura-2")
                if let c = v.first(where: { $0.tipo == 9 && $0.nome.contains("da scegliere") }) { await tocco(centro(c.rett)) } else { presa = false }
            }
            let su = await attendi(3) { r.inPausa }
            await dormi(0.7)
            if giro == 0 { await comanda(["foto": "cielo-14-foto"]) }
            let az0 = s.az, al0 = s.alt, m0 = Self.misureCielo.count
            for (da, a) in [(300.0, 110.0), (110.0, 300.0)] { await dita([Self.strada(CGPoint(x: da, y: 430), CGPoint(x: a, y: 430), durata: 0.2)]); await dormi(0.4) }
            let fermo: Bool = Self.misureCielo.count == m0 && abs(s.az - az0) + abs(s.alt - al0) < 0.01
            await tocco(CGPoint(x: W / 2, y: 96))                                          // fuori dalla foto: si torna negli Occhi
            let giu = await attendi(3) { !r.inPausa }
            let m1 = Self.misureCielo.count
            await dormi(1)
            let riparte = Self.misureCielo.count - m1
            esito("cielo-foto-sopra", ["ok": mie.count == 3 && presa && su != nil && fermo && giu != nil && riparte > 15 && r.acceso && Self.fermoMax < 0.3, "come": giro == 0 ? "a voce" : "dalla miniatura", "presa": presa,
                                       "apre-ms": ms(su), "cielo-fermo": fermo, "torna-ms": ms(giu), "fotogrammi-dopo": riparte, "fermo-max-ms": ms(Self.fermoMax)])
        }
        // scartate tutte da dentro FOTO: si chiude da solo e il cielo riparte
        await zitto()
        _ = g.jarvis.comandoScritto("fammi vedere le foto")
        await attendi(3) { r.inPausa }
        await dormi(0.6)
        for id in mie { _ = FotoOcchi.condivise.scarta(id); await dormi(0.35) }
        let solo = await attendi(4) { !r.inPausa }
        let m2 = Self.misureCielo.count
        await dormi(1)
        esito("cielo-foto-finite", ["ok": solo != nil && Self.misureCielo.count - m2 > 15 && r.acceso, "ms": ms(solo), "fotogrammi-dopo": Self.misureCielo.count - m2])
        r.chiudiPannello()
        await dormi(0.4)
    }

    /// Una notifica mentre guarda il cielo: arriva sopra e il cielo va avanti; toccata, JARVIS la ripete e il cielo resta com'era.
    private func notifica() async {
        guard let g = ganci, let s = scena, let r = regia else { return }
        let centroNotifiche = UNUserNotificationCenter.current()
        let stato = await centroNotifiche.notificationSettings().authorizationStatus
        guard stato == .authorized else { esito("cielo-notifica", ["ok": false, "errore": "notifiche non permesse", "stato": stato.rawValue]); return }
        func manda(_ testo: String) async {
            let c = UNMutableNotificationContent()
            c.title = "JARVIS"
            c.body = testo
            c.sound = .default
            c.userInfo = ["jarvis_azione": "leggi", "jarvis_testo": testo]
            try? await centroNotifiche.add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)))
        }
        await zitto()
        s.vai(150, 45)
        await dormi(0.8)
        Self.fermoMax = 0
        var m0 = Self.misureCielo.count
        await manda("Sir, una notifica di prova sopra il cielo.")
        await dormi(2.2)
        await comanda(["foto": "cielo-15-notifica"])
        let az0 = s.az, durante = Self.misureCielo.count - m0
        await dita([Self.strada(CGPoint(x: 270, y: 470), CGPoint(x: 150, y: 470), durata: 0.3, fermo: (0.02, 0.12))])
        await dormi(0.3)
        esito("cielo-notifica", ["ok": r.acceso && !r.inPausa && durante > 40 && abs(ParoleCielo.svolta(s.az - az0)) > 6 && Self.fermoMax < 0.3, "fotogrammi": durante, "girato": dieci(s.az - az0), "fermo-max-ms": ms(Self.fermoMax)])
        await dormi(5.5)                                                                   // il primo avviso se n'è andato
        if let i = r.risorse?.dati.stellaDi["Betelgeuse"] { s.vai(135, 42); await dormi(0.4); s.aggancia(.stella(i)) }
        await dormi(0.6)
        let prima = nomeScelto()
        Self.fermoMax = 0
        await manda("Sir, tocchi questa notifica di prova.")
        await comanda(["notifica": 8], attesa: 25)                                          // aspetta l'avviso di iOS e lo tocca (29 dic: a tempo fisso a volte arrivava prima lui)
        let letta = await attendi(6) { g.jarvis.fase == .parlo || g.jarvis.messaggi.last?.testo.contains("notifica di prova") == true }
        await dormi(0.6)
        await comanda(["foto": "cielo-15-notifica-toccata"])
        m0 = Self.misureCielo.count
        await dormi(1)
        esito("cielo-notifica-toccata", ["ok": letta != nil && r.acceso && !r.inPausa && Self.misureCielo.count - m0 > 15 && nomeScelto() == prima && Self.fermoMax < 0.3, "letta-ms": ms(letta), "acceso": r.acceso, "in-pausa": r.inPausa,
                                         "davanti": g.pila.voceDavanti?.sezione.nome ?? "-", "agganciato": nomeScelto(), "prima": prima, "fermo-max-ms": ms(Self.fermoMax)])
        // e dopo la voce il cielo risponde ancora
        await zitto()
        if g.jarvis.fase != .attesa { g.jarvis.interrompi(); await dormi(0.5) }
        Self.detti = []
        let presa = g.jarvis.comandoScritto("dov'è Giove?")
        let trovato = await attendi(4) { self.nomeScelto() == "Giove" }
        esito("cielo-dopo-la-notifica", ["ok": presa && trovato != nil && r.acceso, "presa": presa, "ms": ms(trovato), "fase": "\(g.jarvis.fase)", "detto": Self.detti.last ?? "-"])
        await dormi(0.5)
    }

    /// Gli altri cerchi col cielo acceso, dove la fotocamera non c'è: JARVIS lo dice, il cielo resta. Poi una domanda che non è del cielo, senza rete.
    private func altriCerchi() async {
        guard let g = ganci, let r = regia, let s = scena else { return }
        s.vai(135, 42)
        await dormi(0.8)
        let dice = OcchiAperti.parla
        var detti: [String] = []
        OcchiAperti.parla = { detti.append($0) }
        for n in ["Flash", "Etichette", "Ologramma", "Cerca", "Manda allo Studio", "Aereo"] {
            detti = []
            Self.fermoMax = 0
            guard let c = tasto(await censisci("cielo-altri"), n) else { esito("cielo-altri-cerchi", ["ok": false, "cerchio": n, "errore": "non trovato"]); continue }
            await tocco(centro(c))
            await dormi(1)
            let m = Self.misureCielo.count
            await dormi(0.6)
            esito("cielo-altri-cerchi", ["ok": r.acceso && !r.inPausa && Self.misureCielo.count > m && Self.fermoMax < 0.3, "cerchio": n, "detto": detti, "acceso": r.acceso, "fermo-max-ms": ms(Self.fermoMax)])
        }
        OcchiAperti.parla = dice
        // «che tempo fa domani?» va al cervello, che qui non risponde: il cielo non se ne accorge
        await zitto()
        Self.fermoMax = 0
        let lontana = Task { await g.jarvis.inviaScritto("che tempo fa domani a Roma?") }
        await dormi(0.4)
        let m1 = Self.misureCielo.count
        await attendi(20) { g.jarvis.fase == .attesa }
        await dormi(0.6)
        lontana.cancel()
        await zitto()
        Self.detti = []
        let presa = g.jarvis.comandoScritto("dov'è Saturno?")
        let c = await attendi(4) { !Self.detti.isEmpty }
        esito("cielo-senza-rete", ["ok": r.acceso && !r.inPausa && Self.misureCielo.count > m1 && presa && c != nil && Self.fermoMax < 0.3, "acceso": r.acceso, "presa": presa, "detto": Self.detti.last ?? "-", "fermo-max-ms": ms(Self.fermoMax),
                                   "ultimo-messaggio": String((g.jarvis.messaggi.last?.testo ?? "-").prefix(120))])
        await dormi(0.5)
    }

    /// Uscendo dall'app il cielo si è fermato davvero.
    static var fermatoFuori = false
    /// Esce dall'app col cielo acceso e torna: si ferma, riparte da dov'era, il dito e la voce rispondono. Poi iOS chiede memoria.
    private func fuoriDallApp() async {
        guard let g = ganci, let r = regia, let s = scena, let p = pannello else { return }
        for giro in 0..<3 {
            s.vai(135, 42)
            if let i = r.risorse?.dati.stellaDi["Betelgeuse"] { await dormi(0.3); s.aggancia(.stella(i)) }
            if giro == 1 { r.apri(.pianeti); await attendi(3) { p.aperto && p.pieno == .pianeti } } else { r.chiudiPannello() }
            await dormi(0.7)
            let prima = nomeScelto(), aperto = p.aperto
            Self.fermatoFuori = false
            let guarda = NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { RegistaTocco.fermatoFuori = RegiaCielo.inUso?.inPausa == true }
            }
            await comanda(["casa": giro == 2 ? 6.0 : 2.5], attesa: 60)
            let torna = await attendi(8) { UIApplication.shared.applicationState == .active && !r.inPausa }
            NotificationCenter.default.removeObserver(guarda)
            let m = Self.misureCielo.count
            await dormi(1)
            let vivi = Self.misureCielo.count - m, resta: Bool = nomeScelto() == prima && p.aperto == aperto
            let az0 = s.az
            await dita([Self.strada(CGPoint(x: 270, y: 500), CGPoint(x: 150, y: 500), durata: 0.3, fermo: (0.02, 0.12))])
            await dormi(0.3)
            let girato = abs(ParoleCielo.svolta(s.az - az0))
            esito("cielo-fuori-e-dentro", ["ok": Self.fermatoFuori && torna != nil && r.acceso && vivi > 15 && resta && (aperto || girato > 6) && UIApplication.shared.isIdleTimerDisabled, "giro": giro, "fermato": Self.fermatoFuori, "torna-ms": ms(torna),
                                           "fotogrammi-dopo": vivi, "agganciato": nomeScelto(), "prima": prima, "pannello": p.aperto, "girato": dieci(girato), "schermo-sveglio": UIApplication.shared.isIdleTimerDisabled])
            if giro == 0 { await comanda(["foto": "cielo-16-tornato-da-fuori"]) }
        }
        r.chiudiPannello()
        await dormi(0.4)
        // iOS chiede memoria a tutti, più volte
        Self.fermoMax = 0
        for _ in 0..<3 { _ = UIApplication.shared.perform(Selector(("_performMemoryWarning"))); await dormi(0.4) }
        await zitto()
        let m = Self.misureCielo.count, presa = g.jarvis.comandoScritto("dov'è Orione?")
        let trovato = await attendi(4) { self.nomeScelto() == "Orione" }
        await dormi(0.6)
        esito("cielo-poca-memoria", ["ok": presa && trovato != nil && r.acceso && Self.misureCielo.count > m && Self.fermoMax < 0.3, "ms": ms(trovato), "agganciato": nomeScelto(), "fermo-max-ms": ms(Self.fermoMax)])
        await comanda(["foto": "cielo-16-poca-memoria"])
    }

    /// Le mosse delle pagine: le stesse con un'altra sezione davanti e col cielo. Deve succedere la stessa cosa, e il cielo non deve girare col dito.
    private func lePagine() async {
        guard let g = ganci, let w = FasciaAlta.finestra else { return }
        let W = Double(w.bounds.width), H = Double(w.bounds.height)
        typealias Mossa = (nome: String, da: CGPoint, a: CGPoint, durata: Double, fermo: Double)
        let mosse: [Mossa] = [
            (nome: "dal bordo destro", da: CGPoint(x: W - 4, y: 430), a: CGPoint(x: W - 204, y: 430), durata: 0.14, fermo: 0.01),
            (nome: "dal bordo sinistro", da: CGPoint(x: 4, y: 430), a: CGPoint(x: 204, y: 430), durata: 0.14, fermo: 0.01),
            (nome: "dal bordo, poco", da: CGPoint(x: W - 4, y: 430), a: CGPoint(x: W - 34, y: 430), durata: 0.2, fermo: 0.08),
            (nome: "dal bordo in alto", da: CGPoint(x: W - 4, y: 200), a: CGPoint(x: W - 204, y: 200), durata: 0.14, fermo: 0.01),
            (nome: "su, poco", da: CGPoint(x: 196, y: H - 66), a: CGPoint(x: 196, y: H - 100), durata: 0.3, fermo: 0.04),
            (nome: "su, fermo a metà", da: CGPoint(x: 196, y: H - 66), a: CGPoint(x: 196, y: H - 366), durata: 0.5, fermo: 0.25),
            (nome: "su, lanciato", da: CGPoint(x: 196, y: H - 66), a: CGPoint(x: 196, y: H - 266), durata: 0.12, fermo: 0.0)]
        for dietro in [true, false] {
            for m in mosse {
                var esiti: [String] = [], mosso = 0.0, fermo = 0.0, fermoMeteo = 0.0
                for cielo in [false, true] {
                    if g.naviga.modo == .sfoglio { await naviga(.esci) }
                    if Pagine.condivisa.su { Pagine.condivisa.chiudi(muto: true) }
                    if Filo.condiviso.aperta { Filo.condiviso.rimandaVia() }
                    await chiudiOcchi()
                    if dietro { await apri(.costi) }
                    if cielo { guard await apriCielo("guarda il cielo", "cielo-pagine-apre") else { continue } } else { await apri(.meteo) }
                    await dormi(0.5)
                    await self.fermo(per: 0.4)
                    let davanti = g.pila.voceDavanti?.sezione.nome ?? "-", s = cielo ? scena : nil, az0 = s?.az ?? 0, al0 = s?.alt ?? 0
                    Self.fermoMax = 0
                    await dita([Self.strada(m.da, m.a, durata: m.durata, fermo: (0.01, m.fermo))])
                    await dormi(0.1)
                    await navigaFerma()
                    await self.fermo(per: 0.3, massimo: 4)
                    let ora = g.pila.voceDavanti?.sezione.nome ?? "-"
                    esiti.append("\(g.naviga.modo) · \(ora == davanti ? "la stessa" : ora == "-" ? "nessuna" : "l'altra") · tab \(Pagine.condivisa.su ? 1 : 0)\(Filo.condiviso.aperta ? 1 : 0)")
                    if let s { mosso = abs(ParoleCielo.svolta(s.az - az0)) + abs(s.alt - al0); fermo = Self.fermoMax } else { fermoMeteo = Self.fermoMax }
                }
                let uguali: Bool = esiti.count == 2 && esiti[0] == esiti[1]
                // senza un'altra sezione accanto il bordo non è di nessuno: lì il cielo gira col dito, come dappertutto
                let suo: Bool = !dietro && m.nome.hasPrefix("dal bordo") && esiti.first?.contains("la stessa · tab 00") == true
                esito("cielo-pagine", ["ok": uguali && (suo || mosso < 1.5) && fermo < max(0.3, fermoMeteo * 1.5), "fermo-meteo-ms": ms(fermoMeteo), "mossa": m.nome, "un-altra-dietro": dietro, "meteo": esiti.first ?? "-", "cielo": esiti.last ?? "-", "cielo-girato": dieci(mosso), "fermo-max-ms": ms(fermo)])
            }
        }
        // le pagine tutte insieme col cielo in mezzo: toccata, torna e va avanti; messa da parte nel reattore e richiamata, anche
        if g.naviga.modo == .sfoglio { await naviga(.esci) }
        await chiudiOcchi()
        await apri(.costi)
        guard await apriCielo("guarda il cielo", "cielo-pila-apre"), let r = regia else { return }
        await dormi(0.8)
        Self.fermoMax = 0
        await naviga(.sfoglio)
        let inPila: Bool = g.naviga.modo == .sfoglio
        await comanda(["foto": "cielo-17-pila"])
        await tocco(CGPoint(x: 230, y: 430))
        let torna = await attendi(5) { g.naviga.modo == .normale && g.pila.voceDavanti?.sezione.nome == "Occhi" && !r.inPausa }
        await dormi(0.4)
        var m = Self.misureCielo.count
        await dormi(1)
        esito("cielo-in-pila", ["ok": inPila && torna != nil && r.acceso && Self.misureCielo.count - m > 15 && Self.fermoMax < 0.3, "pila": inPila, "torna-ms": ms(torna), "davanti": g.pila.voceDavanti?.sezione.nome ?? "-", "in-pausa": r.inPausa,
                                "fotogrammi-dopo": Self.misureCielo.count - m, "fermo-max-ms": ms(Self.fermoMax)])
        Self.fermoMax = 0
        await navigaFerma(per: 0.05)
        g.naviga.chiesta = .aggancio
        let via = await attendi(6) { g.pila.voceDavanti?.sezione.nome != "Occhi" && r.inPausa }
        await navigaFerma()
        await dormi(0.6)
        let sveglio: Bool = UIApplication.shared.isIdleTimerDisabled
        if let id = g.pila.voci.first(where: { $0.sezione.nome == "Occhi" })?.id { g.naviga.chiesta = .porta(id) }
        let richiamata = await attendi(6) { g.pila.voceDavanti?.sezione.nome == "Occhi" && !r.inPausa }
        await dormi(0.5)
        m = Self.misureCielo.count
        await dormi(1)
        esito("cielo-da-parte", ["ok": via != nil && !sveglio && richiamata != nil && r.acceso && Self.misureCielo.count - m > 15 && Self.fermoMax < 0.3, "via-ms": ms(via), "schermo-sveglio-dietro": sveglio, "torna-ms": ms(richiamata),
                                 "fotogrammi-dopo": Self.misureCielo.count - m, "fermo-max-ms": ms(Self.fermoMax)])
        await chiudiOcchi()
    }

    private func memoria() -> Double {
        #if canImport(Darwin)
        var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &i) { p in p.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
        return r == KERN_SUCCESS ? Double(i.phys_footprint) / 1_048_576 : -1
        #else
        return 0
        #endif
    }

    /// Venti volte aperto e chiuso di fila, in tre modi: l'ultima è svelta come le prime, la memoria non cresce, l'app non si ferma mai.
    private func venti() async {
        guard let g = ganci else { return }
        var aperture: [Double] = [], pesa: [Double] = [], storte = 0, vecchie: [Debole] = []
        for k in 0..<20 where !robotMuto {
            await zitto()
            let t0 = CACurrentMediaTime()
            Self.fermoMax = 0
            guard g.jarvis.comandoScritto(k % 2 == 0 ? "guarda il cielo" : "mostrami i pianeti"), await attendi(15, { self.regia?.acceso == true && self.scena?.pronta == true && self.regia?.risorse != nil }) != nil else { storte += 1; await chiudiOcchi(); continue }
            aperture.append(CACurrentMediaTime() - t0)
            regia?.parla = { t, _ in RegistaTocco.detti.append(t) }
            vecchie.append(Debole(regia))
            if k % 4 == 3 { await dita([Self.strada(CGPoint(x: 280, y: 480), CGPoint(x: 120, y: 480), durata: 0.1, fermo: (0.01, 0.0))]) } else { await dormi(0.35) }
            switch k % 3 {
            case 0: g.chiudiSezioni()
            case 1: await zitto(); _ = g.jarvis.comandoScritto("chiudi gli occhi")
            default:
                if let r = tasto(await censisci("cielo-venti"), "Chiudi") { await tocco(centro(r)) } else { storte += 1; g.chiudiSezioni() }
            }
            let chiusa = await attendi(4) { !g.pila.voci.contains { $0.sezione.nome == "Occhi" } && self.regia?.acceso != true }
            await dormi(0.5)
            if chiusa == nil || Self.fermoMax > 0.3 || ComandoCielo.acceso || UIApplication.shared.isIdleTimerDisabled {
                storte += 1
                esito("cielo-venti-storta", ["ok": false, "volta": k, "chiusa-ms": ms(chiusa), "fermo-max-ms": ms(Self.fermoMax), "comando": ComandoCielo.acceso, "schermo-sveglio": UIApplication.shared.isIdleTimerDisabled])
                await chiudiOcchi()
            }
            pesa.append(memoria())
        }
        await attendi(20) { vecchie.filter { $0.cosa != nil }.count <= 1 }
        let vive = vecchie.filter { $0.cosa != nil }.count
        func meta(_ v: ArraySlice<Double>) -> Double { let x = v.sorted(); return x.isEmpty ? -1 : x[x.count / 2] }
        let prime = meta(aperture.prefix(6).dropFirst()), ultime = meta(aperture.suffix(5)), cresce: Double = pesa.count > 8 ? meta(pesa.suffix(4)) - meta(pesa.dropFirst(3).prefix(4)) : -1
        esito("cielo-venti", ["ok": aperture.count == 20 && storte == 0 && vive <= 1 && ultime < prime * 1.5 + 0.15 && cresce < 40, "aperture": aperture.count, "storte": storte, "prime-ms": ms(prime), "ultime-ms": ms(ultime),
                              "tutte-ms": aperture.map { ms($0) }, "memoria-mb": pesa.map { dieci($0) }, "cresce-mb": dieci(cresce), "in-memoria": vive])
    }

    /// Duecentocinquanta gesti a caso dappertutto, anche sui bordi e sui cerchi, con altre due sezioni dietro: il cielo si chiude, va dietro, torna. Alla
    /// fine l'app è in piedi e il cielo si apre come sempre.
    private func scimmiaLibera() async {
        guard let g = ganci, let w = FasciaAlta.finestra else { return }
        await chiudiOcchi()
        await apri(.costi)
        await apri(.meteo)
        guard await apriCielo("guarda il cielo", "cielo-libera-apre") else { return }
        let W = Double(w.bounds.width), H = Double(w.bounds.height)
        var c = Caso(s: 30_12_2026), fatti = 0, richiamato = 0, riaperto = 0, rotti = 0, fermate: [Int] = []
        Self.fermoMax = 0
        for i in 0..<250 where !robotMuto {
            // solo gli Occhi: le altre sezioni hanno tasti che escono dall'app
            if g.pila.voceDavanti?.sezione.nome != "Occhi" || regia?.acceso != true || g.naviga.modo == .sfoglio {
                if g.naviga.modo == .sfoglio { await naviga(.esci) }
                if g.tastiera() { g.scrivi(false); await dormi(0.4) }
                if Pagine.condivisa.su { Pagine.condivisa.chiudi(muto: true) }
                if Filo.condiviso.aperta { Filo.condiviso.rimandaVia() }
                if regia?.acceso == true, let id = g.pila.voci.first(where: { $0.sezione.nome == "Occhi" })?.id {
                    g.naviga.chiesta = .porta(id)
                    if await attendi(5, { g.pila.voceDavanti?.sezione.nome == "Occhi" && self.regia?.inPausa == false }) != nil { richiamato += 1 }
                } else {
                    await dormi(2.2)                                                      // senza fotocamera gli Occhi si chiudono da soli dopo due secondi
                    await zitto()
                    _ = g.jarvis.comandoScritto("guarda il cielo")
                    if await attendi(12, { self.regia?.acceso == true && self.scena?.pronta == true && self.regia?.risorse != nil }) != nil { riaperto += 1; regia?.parla = { t, _ in RegistaTocco.detti.append(t) } }
                }
                await dormi(0.2)
                guard g.pila.voceDavanti?.sezione.nome == "Occhi", regia?.acceso == true else { continue }
            }
            let a = CGPoint(x: c.fra(2, W - 2), y: c.fra(64, H - 46)), che = c.passo()
            if che < 0.45 { await tocco(a, durata: c.fra(0.02, 0.12)) }
            else if che < 0.88 {
                let b = CGPoint(x: max(2, min(W - 2, Double(a.x) + c.fra(-260, 260))), y: max(62, min(H - 40, Double(a.y) + c.fra(-320, 320))))
                await dita([Self.strada(a, b, durata: c.fra(0.05, 0.4), fermo: (0.01, c.fra(0, 0.1)))])
            } else { await pizzico(CGPoint(x: c.fra(150, 240), y: c.fra(380, 540)), da: c.fra(60, 200), a: c.fra(60, 260), durata: c.fra(0.1, 0.4)) }
            fatti += 1
            if let s = scena, [s.az, s.alt, s.cam.fov, s.cam.F.x, s.cam.F.y, s.cam.F.z].contains(where: { !$0.isFinite }) { rotti += 1 }
            if Self.fermoMax > 0.3 { fermate.append(Int(Self.fermoMax * 1000)); segna("I", "fermata alla mossa \(i)") }
            Self.fermoMax = 0
        }
        await comanda(["foto": "cielo-18-dopo-la-scimmia-libera"])
        await pulito()
        await chiudiOcchi()
        let torna = await apriCielo("dov'è Giove?", "cielo-libera-dopo")
        await attendi(4) { self.nomeScelto() == "Giove" }
        await dormi(0.6)
        await comanda(["foto": "cielo-18-riaperto"])
        esito("cielo-libera", ["ok": fatti > 150 && rotti == 0 && fermate.isEmpty && torna && nomeScelto() == "Giove", "gesti": fatti, "numeri-rotti": rotti, "tornato-davanti": richiamato, "riaperto": riaperto, "fermate-ms": fermate, "alla-fine": nomeScelto()])
        await chiudiOcchi()
    }

    // MARK: quanto pesa

    private func lavoroDelCielo(_ nome: String) {
        let v = Self.misureCielo
        guard v.count > 30 else { esito(nome, ["ok": false, "fotogrammi": v.count]); return }
        let l = v.map { $0.lavoro * 1000 }.sorted(), d = v.filter { $0.svelto && $0.dt < 1 }.map { $0.dt * 1000 }.sorted()
        func a(_ x: [Double], _ q: Double) -> Double { x.isEmpty ? -1 : (x[min(x.count - 1, Int(Double(x.count) * q))] * 100).rounded() / 100 }
        esito(nome, ["ok": true, "fotogrammi": v.count, "lavoro-meta-ms": a(l, 0.5), "lavoro-99-ms": a(l, 0.99), "lavoro-max-ms": a(l, 1), "fra-uno-e-l-altro-meta-ms": a(d, 0.5), "fra-uno-e-l-altro-99-ms": a(d, 0.99),
                     "atteso-ms": (v[v.count / 2].atteso * 100_000).rounded() / 100])
    }

    // MARK: solo le fotografie (iPad, schermi grandi)

    func provaCieloFoto() async {
        RegiaCielo.sposta = 1798576200000 - Date().timeIntervalSince1970 * 1000
        await permessi()
        guard await apriCielo("guarda il cielo", "cielofoto-apre"), let r = regia, let p = pannello, let s = scena else { await comanda(["foto": "cielofoto-non-si-apre"]); return }
        await comanda(["avvisi": 1], attesa: 40)                                             // quello delle notifiche può arrivare tardi
        s.vai(135, 42)
        await dormi(1.4)
        await comanda(["foto": "cielofoto-aperto"])
        posti(await censisci("cielofoto-aperto"), "chiuso")
        for (k, nome) in Self.nomiTasti {
            r.apri(k)
            await attendi(4) { p.aperto && p.pieno == k }
            await dormi(0.6)
            await comanda(["foto": "cielofoto-\(k.rawValue)"])
            posti(await censisci("cielofoto-\(k.rawValue)"), nome)
        }
        r.chiudiPannello()
        // quanto si vede: col dito, il cielo segue anche qui
        let az0 = s.az
        await dita([Self.strada(CGPoint(x: s.W * 0.6, y: s.H * 0.55), CGPoint(x: s.W * 0.4, y: s.H * 0.55), durata: 0.3, fermo: (0.02, 0.12))])
        await dormi(0.4)
        esito("cielofoto-dito", ["ok": abs(s.az - az0) > 3, "girato": dieci(s.az - az0), "schermo": [s.W, s.H]])
        await chiudiOcchi()
        RegiaCielo.sposta = 0
    }
}

// MARK: - le pagine che si aprono dentro IMPOSTAZIONI (30 dic)

extension RegistaTocco {
    /// La scelta della voce e «La mia voce» si aprono dentro una pila di Apple, come Vitals al polso, che ha fermato l'app: qui si aprono e si chiudono col dito.
    func provaStrade() async {
        guard let g = ganci else { return }
        await zitto()
        // EDITH: la riga sotto il titolo, intera
        let edith: Bool = g.jarvis.comandoScritto("apri edith")
        let sopra = await attendi(8) { g.pila.voceDavanti?.sezione.nome == "EDITH" }
        await dormi(3)
        await comanda(["foto": "strade-edith"])
        esito("strade-edith", ["ok": edith && sopra != nil, "davanti": g.pila.voceDavanti?.sezione.nome ?? "-"])
        g.chiudiSezioni()
        await dormi(1)
        UserDefaults.standard.set("", forKey: "idVoceCloud")
        VoceDelSignore.impronta = nil
        UserDefaults.standard.set(true, forKey: "voceCloud")                                   // la riga «Voce cloud» c'è solo con la voce del cloud accesa
        await zitto()                                                                          // EDITH si è annunciata: mentre parla, un comando scritto è un messaggio
        let presa: Bool = g.jarvis.comandoScritto("apri le impostazioni")
        let aperta = await attendi(8) { g.pila.voceDavanti?.sezione.nome == "Impostazioni" }
        await dormi(2)
        await comanda(["foto": "strade-impostazioni"])
        esito("strade-impostazioni", ["ok": presa && aperta != nil, "davanti": g.pila.voceDavanti?.sezione.nome ?? "-"])
        /// La testata di Impostazioni c'è solo nella pagina di partenza: nelle pagine dentro se ne va con lei.
        func inPartenza(_ v: [Pezzo]) -> Bool { v.contains { $0.nome.uppercased() == "CONFIGURAZIONE NUCLEO" && $0.rett.minX > 20 && $0.rett.minX < 200 } }
        for nome in ["Voce cloud", "La mia voce"] {
            for _ in 0..<5 { await dita([Self.strada(CGPoint(x: 330, y: 250), CGPoint(x: 330, y: 700), durata: 0.18)]); await dormi(0.4) }      // in cima
            await dormi(0.8)
            for volta in 0..<4 where !robotMuto {
                if nome == "La mia voce", volta == 2 { VoceDelSignore.impronta = [Float](repeating: 0.1, count: 192) }
                var dove: CGRect?
                var visti: [String] = []
                for _ in 0..<14 {
                    let v = await censisci("strade-" + (nome == "La mia voce" ? "b" : "a"))
                    for e in v where !e.nome.isEmpty && e.rett.minY > 100 && e.rett.maxY < 830 && e.rett.minX >= 0 && e.rett.width > 60 && !visti.contains(String(e.nome.prefix(28))) { visti.append(String(e.nome.prefix(28))) }
                    let righe: [Pezzo] = v.filter { $0.nome.range(of: nome, options: .caseInsensitive) != nil && $0.rett.height > 8 && $0.rett.midY > 150 && $0.rett.midY < 700 && $0.rett.midX > 0 && $0.rett.midX < 393 }
                    let trovata = righe.sorted { $0.rett.width > $1.rett.width }.first?.rett
                    // l'elenco dev'essere fermo: un tocco mentre scorre lo ferma e basta (è di iOS), e la riga non si apre
                    if let t = trovata {
                        if let d = dove, abs(d.minY - t.minY) < 0.6 { break }
                        dove = t
                        await dormi(0.6)
                        continue
                    }
                    dove = nil
                    await dita([Self.strada(CGPoint(x: 330, y: 600), CGPoint(x: 330, y: 380), durata: 0.4, fermo: (0.02, 0.3))])
                    await dormi(0.5)
                }
                guard let d = dove else { esito("strade-pagina", ["ok": false, "pagina": nome, "volta": volta, "perché": "non la trovo", "visti": visti]); break }
                Self.fermoMax = 0
                await tocco(centro(d))
                await dormi(1.8)
                let apre = Self.fermoMax
                if volta == 0 || volta == 2 { await comanda(["foto": "strade-" + (nome == "La mia voce" ? "mia-voce" : "voce-cloud") + "-\(volta)"]) }
                if nome == "La mia voce", volta == 3 {
                    await dita([Self.strada(CGPoint(x: 330, y: 640), CGPoint(x: 330, y: 260), durata: 0.4, fermo: (0.02, 0.3))])
                    await dormi(0.6)
                    await comanda(["foto": "strade-mia-voce-sotto"])
                }
                let dentro = await censisci("strade-dentro")
                let ce: Bool = !inPartenza(dentro)
                // la voce scelta con un tocco: la pagina torna indietro da sola e la riga cambia
                if nome == "Voce cloud", volta == 1 || volta == 3 {
                    let voluta = volta == 1 ? "Voce uno" : "Predefinita"
                    let r = dentro.filter { $0.nome.hasPrefix(voluta) && $0.rett.minY > 100 && $0.rett.height > 20 }.sorted { $0.rett.width > $1.rett.width }.first?.rett
                    if let r { await tocco(centro(r)) }
                    await dormi(1.4)
                    let dopo = await censisci("strade-scelta")
                    let riga = dopo.first { $0.nome.hasPrefix("Voce cloud") }?.nome ?? "-"
                    let id = UserDefaults.standard.string(forKey: "idVoceCloud") ?? "-"
                    if volta == 1 { await comanda(["foto": "strade-voce-scelta"]) }
                    esito("strade-scelta", ["ok": r != nil && inPartenza(dopo) && id == (volta == 1 ? "prova-1" : ""), "voluta": voluta, "id": id, "tornata-da-sola": inPartenza(dopo), "riga": riga])
                    continue
                }
                Self.fermoMax = 0
                // il tasto indietro di iOS: in alto a sinistra e stretto (la prima riga dell'elenco comincia lì sotto ed è larga quanto la pagina)
                let indietro = dentro.filter { $0.tipo == 9 && $0.rett.minY > 40 && $0.rett.minY < 130 && $0.rett.minX > -5 && $0.rett.minX < 90 && $0.rett.height > 12 && $0.rett.width < 180 }.sorted { $0.rett.minY < $1.rett.minY }.first?.rett
                if let i = indietro { await tocco(centro(i)) } else if volta == 2 { await tocco(CGPoint(x: 26, y: 78)) } else { await dita([Self.strada(CGPoint(x: 2, y: 420), CGPoint(x: 300, y: 420), durata: 0.25)]) }
                await dormi(1.3)
                let torna = Self.fermoMax
                let tornata: Bool = inPartenza(await censisci("strade-tornata"))
                let sopra: [Pezzo] = dentro.filter { !$0.nome.isEmpty && $0.rett.minY > 40 && $0.rett.maxY < 132 }
                let alto: [String] = sopra.prefix(8).map { p in "\(p.tipo) \(p.nome.prefix(24)) \(Int(p.rett.minX)),\(Int(p.rett.minY)) \(Int(p.rett.width))×\(Int(p.rett.height))" }
                esito("strade-pagina", ["ok": ce && tornata && apre < 0.6 && torna < 0.6, "pagina": nome, "volta": volta, "riga": "\(Int(d.minX)),\(Int(d.minY)) \(Int(d.width))×\(Int(d.height))",
                                        "aperta": ce, "tornata": tornata, "tasto-indietro": indietro != nil, "in-alto": alto, "ferma-aprendo-ms": ms(apre), "ferma-tornando-ms": ms(torna)])
            }
        }
        VoceDelSignore.impronta = nil
        UserDefaults.standard.set("", forKey: "idVoceCloud")
        g.chiudiSezioni()
        await dormi(1)
        esito("strade-chiuse", ["ok": g.pila.voceDavanti == nil, "davanti": g.pila.voceDavanti?.sezione.nome ?? "-"])
    }
}
#endif
