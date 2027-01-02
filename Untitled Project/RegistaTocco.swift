#if DEBUG && os(iOS)
import Combine
import Foundation
import QuartzCore
import SwiftUI
import UIKit

// MARK: - IL BANCO DEL TOCCO (26 dic, il signore: «usa un iPhone virtuale e testalo a fondo»)
// Solo nella versione di prova e solo sul ramo claude/tocco: non va mai nella build. L'app decide i gesti (sa dove sta ogni cosa), un robot
// (tools/tocco/DitoRobot.m, un test di interfaccia) appoggia le dita vere sul simulatore di Apple, e qui si scrive cosa è successo.
//  · un comando = un file cmd-N.json nella cartella comune; fatto = ok-N.txt;
//  · la spia scrive a ogni fotogramma lo stato di chi risponde al dito (solo quando cambia) e ogni tocco che arriva alla finestra.

/// Quello che il regista può leggere e rimettere a posto.
struct GanciTocco {
    let palco: PalcoIcone
    let dock: LenteDock
    let naviga: NavigaSezioni
    let pila: PilaSezioni
    let jarvis: Jarvis
    let chiudiSezioni: () -> Void
    let tendina: () -> (aperta: Bool, tira: CGFloat)
    let chiudiTendina: () -> Void
    let tastiera: () -> Bool
    let scrivi: (Bool) -> Void
    let sistemi: () -> Bool
    /// Le sezioni accese nello stato della schermata: se non è quella davanti nella pila, qualcosa è rimasto indietro (1 gen 2027).
    let accese: () -> [String]
}

/// La guardia dei blocchi (29 dic sera: in un giro l'app è rimasta ferma 14,8 secondi chiudendo la tastiera, e non si sapeva su cosa). Un filo a parte
/// guarda se quello principale batte ancora: fermo da più di due secondi lascia un segno, e il Mac fotografa cosa stanno facendo i fili dell'app.
nonisolated final class BattitoPrincipale: @unchecked Sendable {
    static let solo = BattitoPrincipale()
    private let serratura = NSLock()
    private var ultimo = CACurrentMediaTime(), segnato = false
    private var orologio: (any DispatchSourceTimer)?
    /// Dov'era il filo principale mentre l'app era ferma: guardato a 0,3, 0,7 e 1,5 secondi. Lo scrive nella spia lui stesso quando riparte.
    private var passo = 0, pile: [String] = []
    private static let soglie: [Double] = RegistaTocco.vero ? [0.03, 0.07, 0.15, 0.3, 0.7, 1.5, 5, 20] : [0.3, 0.7, 1.5, 5, 20]
    /// Se non riparte più, la spia non lo può raccontare: dal secondo e mezzo in su lo scrive da sola la guardia.
    private var diretto: URL?
    private static let quanti = 64

    /// Un fotogramma: il filo principale c'è. Restituisce quello che la guardia ha visto mentre era fermo.
    @discardableResult func batte() -> [String] {
        serratura.lock()
        defer { serratura.unlock() }
        ultimo = CACurrentMediaTime()
        segnato = false
        passo = 0
        guard !pile.isEmpty else { return [] }
        let p = pile
        pile = []
        return p
    }
    private func guarda(_ fermo: Double) {
        var dove = [UInt](repeating: 0, count: Self.quanti)
        let n = Int(guardia_guarda(&dove, Int32(Self.quanti)))
        guard n > 0 else { return }
        var nomi: [String] = []
        for a in dove.prefix(n) {
            var b = [CChar](repeating: 0, count: 400)
            guardia_nome(a, &b, 400)
            nomi.append(String(cString: b))
        }
        let riga = String(format: "%.0f ", fermo * 1000) + nomi.joined(separator: " < ")
        serratura.lock()
        pile.append(riga)
        serratura.unlock()
        guard fermo > 1.4, let f = diretto else { return }
        let testo = Data((String(format: "%.1f ", CACurrentMediaTime()) + riga + "\n").utf8)
        if let h = try? FileHandle(forWritingTo: f) { _ = try? h.seekToEnd(); try? h.write(contentsOf: testo); try? h.close() } else { try? testo.write(to: f) }
    }
    func parti(_ cartella: URL) {
        guardia_prepara()
        diretto = cartella.appendingPathComponent("controllo-blocchi.txt")
        let segno = cartella.appendingPathComponent("bloccato.txt")
        let t = DispatchSource.makeTimerSource(queue: DispatchQueue(label: "banco.guardia", qos: .userInteractive))
        t.schedule(deadline: .now() + (RegistaTocco.vero ? 0.2 : 2), repeating: RegistaTocco.vero ? 0.005 : 0.04)
        t.setEventHandler { [self] in
            serratura.lock()
            let fermo = CACurrentMediaTime() - ultimo, nuovo = fermo > 2 && !segnato, ora = passo < Self.soglie.count && fermo > Self.soglie[passo]
            if nuovo { segnato = true }
            if ora { passo += 1 }
            serratura.unlock()
            if ora { guarda(fermo) }
            if nuovo { try? Data(String(format: "%.1f", fermo).utf8).write(to: segno) }
        }
        t.resume()
        orologio = t
    }
}

/// 2 gen 2027: i fili in comune di Swift sono pochi. Se restano tutti fermi ad aspettare qualcosa lo schermo si muove, ma l'app non fa più niente (due volte, su
/// iOS 27, con le voci). Qui c'è un battito che gira proprio lì, uno per priorità: il filo dello schermo guarda da quanto tace, e il Mac fotografa i fili.
nonisolated final class BattitoComune: @unchecked Sendable {
    static let solo = BattitoComune()
    private let serratura = NSLock()
    private var ultimi: [String: Double] = [:], detti: Set<String> = [], partito = false

    func parti() {
        serratura.lock()
        let gia = partito
        partito = true
        serratura.unlock()
        guard !gia else { return }
        let tutti: [(String, TaskPriority)] = [("alta", .userInitiated), ("media", .medium), ("bassa", .utility)]
        for (nome, quanto) in tutti {
            Task.detached(priority: quanto) { [self] in
                while true { batte(nome); try? await Task.sleep(for: .milliseconds(500)) }
            }
        }
    }
    private func batte(_ nome: String) {
        serratura.lock()
        ultimi[nome] = CACurrentMediaTime()
        serratura.unlock()
    }
    /// Chi tace da più di otto secondi, una volta per silenzio.
    func guarda(_ ora: Double) -> [(String, Int)] {
        serratura.lock()
        defer { serratura.unlock() }
        var v: [(String, Int)] = []
        for (nome, t) in ultimi {
            if ora - t > 8 { if detti.insert(nome).inserted { v.append((nome, Int(ora - t))) } } else { detti.remove(nome) }
        }
        return v
    }
}

final class RegistaTocco: NSObject, ObservableObject {
    static let condiviso = RegistaTocco()
    static let acceso: Bool = UserDefaults.standard.bool(forKey: "bancoTocco")
    static let cartella = URL(fileURLWithPath: UserDefaults.standard.string(forKey: "bancoCartella") ?? "/tmp/tocco")

    var ganci: GanciTocco?
    /// Il campione da misurare a schermo pieno (nil: niente).
    @Published var campione: Int?
    var rettCampione: CGRect = .zero

    // quello che ha risposto al dito
    var presi: [String] = []
    func preso(_ chi: String) { presi.append(chi); segna("P", chi) }
    /// Il Dock: invece di aprire la sezione si segna quale.
    func dockPreso(_ i: Int) { preso("dock\(i)") }

    // MARK: il registro

    private var righe: [String] = []
    private var ultimo = ""
    private var cambiato: Double = 0
    private var collegamento: CADisplayLink?
    private var fotogrammi = 0
    private var ultimoFotogramma: Double = 0

    func segna(_ tipo: String, _ testo: String, _ t: Double = CACurrentMediaTime()) {
        righe.append(String(format: "%.4f", t) + " " + tipo + " " + testo)
    }

    func scarica() {
        guard !righe.isEmpty else { return }
        let testo = righe.joined(separator: "\n") + "\n"
        righe = []
        let f = Self.cartella.appendingPathComponent("spia.log")
        if let h = try? FileHandle(forWritingTo: f) {
            _ = try? h.seekToEnd()
            try? h.write(contentsOf: Data(testo.utf8))
            try? h.close()
        } else {
            try? Data(testo.utf8).write(to: f)
        }
    }

    /// Un esito: una riga JSON.
    func esito(_ prova: String, _ v: [String: Any]) {
        var r = v
        r["prova"] = prova
        guard JSONSerialization.isValidJSONObject(r), let d = try? JSONSerialization.data(withJSONObject: r, options: [.sortedKeys]) else {
            segna("R", "esito non scrivibile: " + prova)
            return
        }
        segna("E", String(decoding: d, as: UTF8.self))
        scarica()                                                             // 29 dic: subito su disco, così si vede mentre gira e non si perde niente se si ferma
    }

    private static func due(_ v: Double) -> String { String(format: "%.2f", v) }

    /// Lo stato di chi risponde al dito.
    private func stato() -> String {
        guard let g = ganci else { return "" }
        let f = g.palco.fisica, p = Pagine.condivisa, filo = Filo.condiviso, t = g.tendina()
        var s: [String] = []
        s.append("lib\(g.palco.libero ? 1 : 0)")
        s.append("dita\(g.palco.dita)")
        s.append("prem\(g.palco.premuta)")
        s.append("att\(f.attiva ? 1 : 0)")
        s.append("v" + Self.due(f.vista))
        s.append("m" + (f.metaVista.map { Self.due($0) } ?? "-"))
        s.append("fu\(f.fuori ? 1 : 0)")
        s.append("pr" + Self.due(f.presenza.reduce(0, +) / Double(max(1, f.presenza.count))))
        s.append("e" + f.cerchi.map { Self.due($0.e) }.joined(separator: ","))
        s.append("rv\(g.palco.ruota.vivo ? 1 : 0)")
        s.append("rs\(g.palco.ruota.scelta)")
        s.append("rg" + Self.due(g.palco.ruota.giro))
        s.append("dx" + (g.dock.x.map { Self.due(Double($0)) } ?? "-"))
        s.append("dt\(g.dock.trattenuta ? 1 : 0)")
        s.append("ds\(g.dock.sopra ?? -1)")
        s.append("te\(t.aperta ? 1 : 0)")
        s.append("tt" + Self.due(Double(t.tira)))
        s.append("ba\(p.su ? 1 : 0)\(p.piccola ? 1 : 0)\(p.chiusura == nil ? 0 : 1)\(p.avvio == nil ? 0 : 1)")
        s.append("bo" + Self.due(p.off))
        s.append("al\(filo.aperta ? 1 : 0)\(filo.fuoco ? 1 : 0)")
        s.append("as" + Self.due(Double(filo.scala)))
        s.append("sez" + (g.pila.voceDavanti?.sezione.nome ?? "-"))
        s.append("n\(g.pila.voci.count)")
        s.append("acc" + g.accese().joined(separator: "+"))
        s.append("nav\(g.naviga.modo)")
        s.append("bor" + Self.due(Double(g.naviga.bordo)))
        s.append("P" + Self.due(g.naviga.P))
        s.append("riv" + Self.due(g.naviga.rivela))
        s.append("ks\(g.tastiera() ? 1 : 0)")
        s.append("si\(g.sistemi() ? 1 : 0)")
        s.append("fa\(Int(GestoFascia.filo.rett.height)),\(Int(GestoFascia.pagine.rett.height))")
        return s.joined(separator: " ")
    }

    private var ultimoScarico = 0.0
    @objc private func passo(_ l: CADisplayLink) {
        fotogrammi += 1
        let ora = CACurrentMediaTime()
        if ultimoFotogramma > 0, ora - ultimoFotogramma > 0.045 { segna("F", String(format: "%.0f", (ora - ultimoFotogramma) * 1000)) }
        if ultimoFotogramma > 0 {
            Self.fermoMax = max(Self.fermoMax, ora - ultimoFotogramma)
            if ora - ultimoFotogramma > 0.045 { Self.fermoTot += ora - ultimoFotogramma }
        }
        ultimoFotogramma = ora
        if Self.vero { Self.battito(ora) }
        for r in BattitoPrincipale.solo.batte() { segna("B", r) }
        for (nome, quanto) in BattitoComune.solo.guarda(ora) {
            segna("C", "i fili in comune (\(nome)) tacciono da \(quanto) s")
            try? Data("comune".utf8).write(to: Self.cartella.appendingPathComponent("bloccato.txt"))
        }
        if ora - ultimoScarico > 3 { ultimoScarico = ora; scarica() }                      // se si ferma tutto, la spia dice dove (29 dic, sull'iPad non lo diceva)
        if Self.guardaTab, let g = ganci {
            let q = TabDaParte.condivise
            Self.strisce.append((t: ora, alta: q.alta, bassa: q.bassa, via: q.viaBassa, viva: g.palco.ruota.vivo))
        }
        if Self.vero { return }                                               // la spia stessa non deve pesare sulla misura
        let s = stato()
        guard s != ultimo else { return }
        ultimo = s
        cambiato = ora
        segna("S", s, ora)
    }

    // MARK: il robot

    private var numero = 0
    private(set) var robotMuto = false

    typealias Punto = (t: Double, x: Double, y: Double)

    @discardableResult
    func comanda(_ corpo: [String: Any], attesa: Double = 15) async -> Bool {
        guard !robotMuto else { return false }
        numero += 1
        let f = Self.cartella.appendingPathComponent("cmd-\(numero).json"), ok = Self.cartella.appendingPathComponent("ok-\(numero).txt")
        guard let d = try? JSONSerialization.data(withJSONObject: corpo) else { return false }
        try? d.write(to: f, options: .atomic)
        let fine = CACurrentMediaTime() + attesa
        while CACurrentMediaTime() < fine {
            if let t = try? String(contentsOf: ok, encoding: .utf8), t.hasSuffix(";") {
                if t.contains("errore") { segna("R", "comando \(numero): " + t) }
                try? FileManager.default.removeItem(at: ok)
                return true
            }
            try? await Task.sleep(for: .milliseconds(3))
        }
        segna("R", "robot muto al comando \(numero)")
        robotMuto = true
        return false
    }

    /// Quanti dita si sono appoggiate finora (le conta la spia): se il robot dice «fatto» e qui non è arrivato niente, davanti c'è un avviso di iOS.
    var appoggiate = 0
    private var sordi = 0

    @discardableResult
    func dita(_ v: [[Punto]]) async -> Bool {
        let corpo: [String: Any] = ["dita": v.map { d in d.map { p in [p.t, p.x, p.y] } }]
        func manda() async -> Bool {
            let prima = appoggiate
            guard await comanda(corpo) else { return false }
            let fine = CACurrentMediaTime() + 0.6
            while appoggiate == prima, CACurrentMediaTime() < fine { await dormi(0.005) }
            return appoggiate != prima
        }
        if await manda() { return true }
        guard !robotMuto else { return false }
        // la tastiera aperta copre il punto: si chiude e si riprova (non è un avviso di iOS)
        if ganci?.tastiera() == true {
            segna("R", "c'era la tastiera davanti")
            ganci?.scrivi(false); await dormi(0.8)
            if await manda() { return true }
        }
        sordi += 1
        segna("R", "dita mai arrivate (\(sordi))")
        if sordi <= 5 { await comanda(["foto": "sordo-\(sordi)"]) }
        // un avviso di iOS davanti: si accetta col suo tasto; se XCTest non lo sa leggere, si tocca dove sta «Consenti» (il primo tasto, poi il secondo)
        for y in [542.0, 598, 0] {
            if y > 0 { await comanda(["dita": [[[0.0, 196.5, y], [0.06, 196.5, y]]]]) } else { await comanda(["avvisi": 1], attesa: 40) }
            await dormi(0.7)
            if await manda() { return true }
        }
        return false
    }

    /// Un dito che va da `a` a `b` in `durata` secondi partendo a `da`, un punto ogni 16 ms; `fermo`: quanto resta fermo prima e dopo.
    static func strada(_ a: CGPoint, _ b: CGPoint, durata: Double, da: Double = 0, fermo: (Double, Double) = (0.02, 0.02)) -> [Punto] {
        var v: [Punto] = [(t: da, x: Double(a.x), y: Double(a.y))]
        let n = max(3, Int((durata / (veri ? 0.04 : 0.016)).rounded()))      // coi passi larghi il simulatore rispetta la durata; un punto ogni 16 ms lo consegna sempre in 83 ms
        if a != b {
            for i in 1...n {
                let u = Double(i) / Double(n)
                v.append((t: da + fermo.0 + durata * u, x: Double(a.x) + Double(b.x - a.x) * u, y: Double(a.y) + Double(b.y - a.y) * u))
            }
            v.append((t: da + fermo.0 + durata + fermo.1, x: Double(b.x), y: Double(b.y)))
        } else {
            v.append((t: da + durata, x: Double(b.x), y: Double(b.y)))
        }
        return v
    }

    /// La stessa strada a passi larghi: con un punto ogni 16 ms il simulatore la consegna sempre in 83 ms, qualunque durata le si chieda.
    static func lenta(_ a: CGPoint, _ b: CGPoint, durata: Double, passi: Int = 10) -> [Punto] {
        var v: [Punto] = [(t: 0, x: Double(a.x), y: Double(a.y))]
        for i in 1...passi {
            let u = Double(i) / Double(passi)
            v.append((t: durata * u, x: Double(a.x) + Double(b.x - a.x) * u, y: Double(a.y) + Double(b.y - a.y) * u))
        }
        v.append((t: durata + 0.08, x: Double(b.x), y: Double(b.y)))
        return v
    }
    /// I gesti alla velocità vera (26 dic, notte).
    static var veri = true
    /// Quello che si sposta mentre il dito corre: «bassa», «alta» il bordo sinistro della tab sullo schermo, «dito» quanto dice il gesto.
    static var traccia: [(t: Double, chi: String, x: Double)] = []
    static var registra = false
    static var presaVista = false
    static func posto(_ chi: String, _ x: CGFloat) {
        guard registra else { return }
        traccia.append((t: CACurrentMediaTime(), chi: chi, x: Double(x)))
    }
    /// Quanti passi, quanto è tornata indietro al massimo in un passo rispetto al verso del dito, quante volte ha cambiato verso, dove è arrivata.
    static func riassunto(_ chi: String, verso: Double) -> [String: Any] {
        let v = traccia.filter { $0.chi == chi }.map(\.x)
        var indietro = 0.0, cambi = 0, ultimoVerso = 0.0
        for (a, b) in zip(v, v.dropFirst()) {
            let d = b - a
            if d * verso < 0 { indietro = max(indietro, abs(d)) }
            if abs(d) > 2 { let q: Double = d > 0 ? 1 : -1; if ultimoVerso != 0, q != ultimoVerso { cambi += 1 }; ultimoVerso = q }
        }
        return ["passi": v.count, "indietro": (indietro * 10).rounded() / 10, "cambi": cambi, "valori": v.prefix(26).map { ($0 * 10).rounded() / 10 }]
    }
    /// 29 dic · CIELO: ogni fotogramma del cielo (quanto è durato, quanto doveva, il lavoro dell'app, se il cielo si muoveva).
    /// Il buco più lungo fra due fotogrammi dell'app (secondi); chi prova lo azzera quando vuole.
    static var fermoMax = 0.0
    /// Quante volte si è ridisegnata ogni vista (le conta ogni `body`, solo in questo ramo).
    static var corpi: [String: Int] = [:]
    static func conta(_ v: String) { corpi[v, default: 0] += 1 }
    static var fermoTot = 0.0          // la somma dei buchi sopra i 45 ms
    static var misureCielo: [(dt: Double, atteso: Double, lavoro: Double, svelto: Bool)] = []
    /// 28 dic: quanto le due tab si fanno da parte, a ogni fotogramma (la alta sparita, la bassa piccola, la bassa sparita, la ruota accesa).
    static var strisce: [(t: Double, alta: Double, bassa: Double, via: Double, viva: Bool)] = []
    static var guardaTab = false
    /// Di quanto si sono allontanate fra loro, se la bassa è mai diventata piccola, in quanti millisecondi sono sparite e tornate.
    static func riassuntoTab() -> [String: Any] {
        let v = strisce
        guard let primo = v.firstIndex(where: { $0.viva }) else { return ["errore": "la ruota non si è accesa", "fotogrammi": v.count] }
        var diversa: Double = 0, piccola: Double = 0, alta: Double = 0, via: Double = 0
        for q in v {
            diversa = max(diversa, abs(q.alta - q.via))
            piccola = max(piccola, q.bassa)
            alta = max(alta, q.alta)
            via = max(via, q.via)
        }
        let t0: Double = v[primo].t
        var sparite: Double = -1, spenta: Double = -1, tornate: Double = -1
        for q in v[primo...] {
            if sparite < 0, q.alta > 0.98, q.via > 0.98 { sparite = q.t }
            if spenta < 0, !q.viva { spenta = q.t }
            if spenta >= 0, tornate < 0, q.alta < 0.02, q.via < 0.02 { tornate = q.t }
        }
        func ms(_ a: Double, _ b: Double) -> Int { a < 0 || b < 0 ? -1 : Int(((a - b) * 1000).rounded()) }
        return ["fotogrammi": v.count, "diversa": (diversa * 1000).rounded() / 1000, "piccolaMax": (piccola * 1000).rounded() / 1000, "altaVia": (alta * 100).rounded() / 100,
                "bassaVia": (via * 100).rounded() / 100, "spariteMs": ms(sparite, t0), "accesaMs": ms(spenta, t0), "tornateMs": ms(tornate, spenta)]
    }
    /// Prove su iOS 27: quali gesti della tab alta si spengono (1: il trascinamento della tab, 2: quello dell'argomento, 4: la pressione lunga).
    static var senzaGesti = 0

    /// Un tocco: il dito si appoggia in `p` e, alzandosi, è scivolato di (dx, dy).
    @discardableResult
    func tocco(_ p: CGPoint, scivola d: CGPoint = .zero, durata: Double = 0.06) async -> Bool {
        if d == .zero { return await dita([Self.strada(p, p, durata: durata)]) }
        return await dita([Self.strada(p, CGPoint(x: p.x + d.x, y: p.y + d.y), durata: durata, fermo: (0.012, 0.004))])
    }

    func dormi(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }

    /// Aspetta che niente si muova più (lo stato fermo da `per` secondi).
    func fermo(per: Double = 0.12, massimo: Double = 2.5) async {
        let fine = CACurrentMediaTime() + massimo
        while CACurrentMediaTime() < fine {
            if CACurrentMediaTime() - cambiato > per { return }
            await dormi(0.02)
        }
    }

    /// La navigazione ha finito davvero: nessuna richiesta in attesa, niente tirate né voli a metà, da almeno `per` secondi.
    func navigaFerma(per: Double = 0.45, massimo: Double = 5) async {
        guard let g = ganci else { return }
        let t0 = CACurrentMediaTime()
        var da = t0
        while CACurrentMediaTime() - t0 < massimo {
            let m = g.naviga.modo
            if g.naviga.chiesta != nil || m == .tira || m == .aggancio || m == .bordo { da = CACurrentMediaTime() }
            if CACurrentMediaTime() - da > per { return }
            await dormi(0.02)
        }
    }
    /// Una richiesta di navigazione alla volta, aspettando che finisca: due nello stesso fotogramma (il Mac di GitHub ne fa anche da 350 millesimi) e
    /// SwiftUI scarta la seconda, che poi non parte più (29 dic: metà delle prove delle tab con una sezione rimasta davanti).
    func naviga(_ c: NavigaSezioni.Chiesta) async {
        guard let g = ganci else { return }
        await navigaFerma(per: 0.05)
        g.naviga.chiesta = c
        await dormi(0.05)
        await navigaFerma()
    }

    /// Tutto com'era all'inizio: JARVIS davanti, le icone attorno al reattore, niente tab.
    func pulito() async {
        guard let g = ganci else { return }
        if g.tendina().aperta || g.tendina().tira != 0 { g.chiudiTendina() }
        if g.tastiera() { g.scrivi(false) }
        if g.naviga.modo != .normale { await naviga(.esci) }
        if !g.pila.voci.isEmpty { g.chiudiSezioni(); await dormi(0.5) }
        if g.dock.x != nil { g.dock.lascia() }
        if Filo.condiviso.aperta { Filo.condiviso.rimandaVia(); await dormi(0.25) }
        if Pagine.condivisa.su { Pagine.condivisa.chiudi(muto: true); await dormi(0.25) }
        g.palco.ruota.azzera()
        if g.palco.fisica.attiva || !g.palco.fisica.fuori { _ = g.palco.comando(.icone) }
        await fermo()
        presi = []
    }

    // MARK: dove stanno le cose

    /// Un punto del disegno del palco (dal centro del reattore) nella finestra.
    func sulPalco(_ x: Double, _ y: Double) -> CGPoint {
        guard let g = ganci else { return .zero }
        let k = g.palco.rett.height / max(1, g.palco.lato)
        return CGPoint(x: g.palco.rett.midX + CGFloat(x) * k, y: g.palco.rett.midY + CGFloat(y) * k)
    }
    func icona(_ k: Int) -> CGPoint {
        guard let g = ganci, g.palco.angoli.indices.contains(k) else { return .zero }
        let a = g.palco.angoli[k]
        return sulPalco(160 * cos(a), 160 * sin(a))
    }

    // MARK: il giro

    func parti() {
        guard Self.acceso, collegamento == nil, let w = FasciaAlta.finestra else {
            if Self.acceso, collegamento == nil { Task { await dormi(0.3); parti() } }
            return
        }
        let l = CADisplayLink(target: self, selector: #selector(passo(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        collegamento = l
        BattitoPrincipale.solo.parti(Self.cartella)
        BattitoComune.solo.parti()
        w.addGestureRecognizer(SpiaDita())
        Task { if Self.vero { await giroFluido() } else { await giro() } }
    }
    func prossimo() -> Int { numero += 1; return numero }

    private func quali() -> [String] {
        let t = (try? String(contentsOf: Self.cartella.appendingPathComponent("prove.txt"), encoding: .utf8)) ?? ""
        return t.split(whereSeparator: { $0 == "\n" || $0 == "," || $0 == " " }).map(String.init)
    }

    /// Il controllo dei fili funziona davvero? Due fili scrivono apposta lo stesso numero: col controllo acceso il suo registro deve avere questa contesa, e
    /// solo questa. Senza, un registro vuoto non direbbe niente (29 dic).
    nonisolated(unsafe) private static var contesa = 0
    nonisolated private static func contesaVoluta() {
        for _ in 0..<2 { Thread.detachNewThread { for _ in 0..<5_000 { contesa += 1 } } }
    }

    private func giro() async {
        segna("I", "regista partito")
        Self.contesaVoluta()
        scarica()
        await dormi(3)
        await comanda(["avvisi": 1], attesa: 40)
        Suoni.sfumaAvvio()                                                    // la voce dell'avvio sfuma: le icone in alto arrivano subito
        let fine = CACurrentMediaTime() + 40
        while CACurrentMediaTime() < fine {
            if let g = ganci, g.palco.fisica.avviata, !g.jarvis.avvioInCorso, g.dock.fila.count == ContentView.postoTesta.totale { break }
            await dormi(0.2)
        }
        await dormi(1)
        geometria()
        await comanda(["foto": "inizio"])
        scarica()
        for p in quali() where !robotMuto {
            segna("I", "prova " + p)
            let t0 = CACurrentMediaTime()
            await pulito()
            switch p {
            case "campioni": await provaCampioni()
            case "icone": await provaIcone()
            case "dock": await provaDock()
            case "vista": await provaVista()
            case "rullo": await provaRullo()
            case "sistemi": await provaSistemi()
            case "tabavvio": await provaTabAvvio()
            case "reattore": await provaReattore()
            case "pizzico": await provaPizzico()
            case "cerchi": await provaCerchi()
            case "bordi": await provaBordi()
            case "pagina": await provaPagina()
            case "chiudi": await provaChiudi()
            case "fasce": await provaFasce()
            case "subito": await provaSubito()
            case "sezione": await provaSezione()
            case "svelta": await provaSvelta()
            case "pila": await provaPila()
            case "tab": await provaTab()
            case "mano": await provaMano()
            case "tasti": await provaTasti(); await pulito(); await provaPiccoli()
            case "piccoli": await provaPiccoli()
            case "mail": await provaMail()
            case "alta": await provaAlta()
            case "lenta": await provaLenta()
            case "chat": await provaChat()
            case "tastiera": await provaTastiera()
            case "tendina": await provaTendina()
            case "censimento": await censimento()
            case "griglia": await provaGriglia()
            case "raggi": await provaRaggi()
            case "strade": await provaStrade()
            case "cielo": await provaCielo()
            case "cielofoto": await provaCieloFoto()
            case let q where q.hasPrefix("cielo-"): await provaCieloUno(String(q.dropFirst(6)))
            case "scorri-tutto": await provaScorriTutto()
            case "reattorino": await provaReattorino()
            case "filo": await provaFilo()
            case "olo": await provaOlo(nil)
            case "olo-ios": await provaOlo(true)
            case "filo-svelto": await provaFiloSvelto(nil)
            case "filo-svelto-ios": await provaFiloSvelto(true)
            case let q where q.hasPrefix("tocca-"): await provaTocca(Int(q.dropFirst(6)) ?? 1)
            case "incroci": await provaIncroci()
            case "aperture": await provaAperture()
            case "volo": await provaVolo()
            case "raffica": await provaRaffica()
            case "dietro": await provaRiposoDietro()
            case "detta": await provaDetta()
            case "riposo": await provaRiposo()
            case let q where q.hasPrefix("scimmia-"): await provaScimmia(Int(q.dropFirst(8)) ?? 1)
            case "voci": await provaVoci()
            case "workshop": await provaWorkshop("")
            case let q where q.hasPrefix("workshop-"): await provaWorkshop(String(q.dropFirst(9)))
            default: segna("I", "prova sconosciuta " + p)
            }
            segna("I", String(format: "finita %@ in %.1f s, fotogrammi %d", p, CACurrentMediaTime() - t0, fotogrammi))
            scarica()
        }
        await pulito()
        segna("I", "fine")
        scarica()
        try? Data("fine".utf8).write(to: Self.cartella.appendingPathComponent("fine.txt"))
    }

    private func geometria() {
        guard let g = ganci, let w = FasciaAlta.finestra else { return }
        var v: [String: Any] = [:]
        v["schermo"] = [Double(w.bounds.width), Double(w.bounds.height)]
        v["sicura"] = [Double(w.safeAreaInsets.top), Double(w.safeAreaInsets.bottom)]
        v["corona"] = Self.quadro(g.palco.rett)
        v["lato"] = Double(g.palco.lato)
        v["dock"] = Self.quadro(g.dock.posto ?? .zero)
        v["fila"] = g.dock.fila.map { Double($0) }
        v["bassa"] = Self.quadro(Pagine.condivisa.zona())
        v["fasciaAlta"] = Self.quadro(GestoFascia.filo.rett)
        v["fasciaPagine"] = Self.quadro(GestoFascia.pagine.rett)
        v["chat"] = [Double(Pagine.condivisa.chatAlto ?? 0), Double(Pagine.condivisa.chatBasso ?? 0)]
        v["sottoIcone"] = Double(Filo.condiviso.sottoIcone)
        v["nomi"] = g.palco.nomi
        v["angoli"] = g.palco.angoli
        esito("geometria", v)
    }

    static func quadro(_ r: CGRect) -> [Double] {
        r.isNull || r.isInfinite ? [0, 0, 0, 0] : [Double(r.minX), Double(r.minY), Double(r.width), Double(r.height)]
    }
}

/// Ogni tocco che arriva alla finestra, con l'ora del tocco. Non riconosce mai niente.
private final class SpiaDita: UIGestureRecognizer, UIGestureRecognizerDelegate {
    init() {
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }
    private func scrivi(_ che: String, _ touches: Set<UITouch>) {
        for t in touches {
            let p = t.location(in: nil)
            RegistaTocco.condiviso.segna("T", che + String(format: " %.1f %.1f arrivato %.4f", Double(p.x), Double(p.y), CACurrentMediaTime()), t.timestamp)
        }
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { RegistaTocco.condiviso.appoggiate += touches.count; scrivi("giu", touches) }
    private var mosse = 0
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) { mosse += 1 }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { scrivi("su", touches); RegistaTocco.condiviso.segna("M", "\(mosse)"); mosse = 0; if numberOfTouches <= touches.count { state = .failed } }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { scrivi("annullato", touches); state = .failed }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith altro: UIGestureRecognizer) -> Bool { true }
}
#endif
