#if DEBUG && os(iOS)
import Foundation
import QuartzCore
import SwiftUI
import UIKit

// MARK: - 2 gen 2027 · LA FLUIDITÀ, MISURATA
// Il signore: «massima fluidità dell'animazione… dando l'impressione di maggiore velocità nonostante la stessa durata». Qui si disegna tutto com'è sul telefono (le altre
// prove tengono fermi reattore e sfondo) e si conta, a ogni fotogramma, quanto ha lavorato il filo dello schermo e quanto è rimasto fermo.
//  · primo lancio: permessi di iOS e 60 messaggi in chat; secondo lancio: l'avvio vero, misurato; poi casa, fasi, rullo, menu e sezioni; terzo lancio: le fotografie.

/// Il filo principale fotografato 250 volte al secondo: da qui si vede chi lavora, pezzo per pezzo, anche quando non si ferma.
nonisolated final class Campioni: @unchecked Sendable {
    static let solo = Campioni()
    private let coda = DispatchQueue(label: "banco.campioni", qos: .userInteractive)
    private var orologio: (any DispatchSourceTimer)?
    private var visti: [(t: Double, pila: [UInt])] = []
    /// Chi ha la serratura quando il filo dello schermo l'aspetta: le pile degli altri fili.
    private var altri: [(t: Double, pile: [[UInt]])] = []

    func parti() {
        guard orologio == nil else { return }
        let t = DispatchSource.makeTimerSource(queue: coda)
        t.schedule(deadline: .now(), repeating: 0.004)
        t.setEventHandler { [self] in
            var dove = [UInt](repeating: 0, count: 90)
            let n = Int(guardia_guarda(&dove, 90))
            if n > 0, visti.count < 60_000 { visti.append((t: CACurrentMediaTime(), pila: Array(dove.prefix(n)))) }
            if n > 0, altri.count < 400, guardia_serratura(dove[0]) != 0 {
                var tutti = [UInt](repeating: 0, count: 60 * 40)
                let f = Int(guardia_altri(&tutti, 40, 60))
                altri.append((t: CACurrentMediaTime(), pile: (0..<f).map { k in Array(tutti[(k * 40)..<(k * 40 + 40)].prefix { $0 != 0 }) }))
            }
        }
        t.resume()
        orologio = t
    }
    /// Ferma e racconta: «N numero nome» per ogni funzione, «Q» e i numeri della pila (0 da solo: il filo aspettava).
    func ferma() -> [(tipo: String, testo: String, t: Double)] {
        coda.sync { orologio?.cancel(); orologio = nil }
        var numeri: [UInt: Int] = [:], nomi: [String: Int] = [:], fermo: Set<Int> = [], giro: Set<Int> = []
        var fuori: [(tipo: String, testo: String, t: Double)] = []
        for v in visti {
            var p: [Int] = []
            for a in v.pila {
                if let k = numeri[a] { p.append(k); continue }
                var b = [CChar](repeating: 0, count: 400)
                guardia_nome(a, &b, 400)
                let nome = String(cString: b)
                let k: Int
                if let c = nomi[nome] { k = c } else {
                    k = nomi.count + 1
                    nomi[nome] = k
                    fuori.append((tipo: "N", testo: "\(k) \(nome)", t: v.t))
                    if nome.hasSuffix("mach_msg2_trap") { fermo.insert(k) }
                    if nome.contains("__CFRunLoopServiceMachPort") { giro.insert(k) }
                }
                numeri[a] = k
                p.append(k)
            }
            let aspetta = p.first.map { fermo.contains($0) } == true && p.prefix(8).contains { giro.contains($0) }
            fuori.append((tipo: "Q", testo: aspetta ? "0" : p.map(String.init).joined(separator: " "), t: v.t))
        }
        visti = []
        func nome(_ a: UInt) -> String {
            var b = [CChar](repeating: 0, count: 400)
            guardia_nome(a, &b, 400)
            return String(cString: b)
        }
        var detti: [UInt: String] = [:]
        for x in altri {
            for p in x.pile {
                let n = p.map { a -> String in if let c = detti[a] { return c }; let c = nome(a); detti[a] = c; return c }
                guard n.contains(where: { $0.contains("QuartzCore`") || $0.contains("Metal") || $0.contains("RenderBox`") || $0.contains("IOSurface`") }) else { continue }
                fuori.append((tipo: "P", testo: n.prefix(26).joined(separator: " < "), t: x.t))
            }
        }
        altri = []
        return fuori
    }
}

extension RegistaTocco {
    /// Disegna tutto com'è sul telefono.
    static let vero: Bool = ((try? String(contentsOf: cartella.appendingPathComponent("prove.txt"), encoding: .utf8)) ?? "").contains("fluido")
    nonisolated(unsafe) static var battiti: [(t: Double, filo: Double, tutto: Double)] = []
    /// I fotogrammi del reattore, che lavora su un filo suo.
    nonisolated private static let chiaveLuci = NSLock()
    nonisolated(unsafe) private static var luci: [Double] = []
    nonisolated static func luce(_ t: Double) { chiaveLuci.lock(); luci.append(t); chiaveLuci.unlock() }
    nonisolated static func luciFra(_ a: Double, _ b: Double) -> [Double] { chiaveLuci.lock(); defer { chiaveLuci.unlock() }; return luci.filter { $0 >= a && $0 <= b } }
    private static var segno: URL { cartella.appendingPathComponent("lancio.txt") }
    /// 2 gen 2027 · «fluidogrande»: fotografie sullo schermo grande (iPhone 16 Pro Max, iPad in orizzontale) e, al terzo lancio, la misura del Mac sull'iPad.
    static let grandi: Bool = ((try? String(contentsOf: cartella.appendingPathComponent("prove.txt"), encoding: .utf8)) ?? "").contains("fluidogrande")
    static let fintoMac: Bool = acceso && grandi && lancio == 3
    static var lancio: Int { Int((try? String(contentsOf: segno, encoding: .utf8)) ?? "") ?? 1 }

    /// Ogni tela (Canvas) che si ridisegna, col suo nome.
    nonisolated(unsafe) private static var tele: [(t: Double, nome: String)] = []
    nonisolated(unsafe) private static var spiaTele = false
    nonisolated static func tela(_ nome: String) {
        guard spiaTele else { return }
        chiaveLuci.lock()
        if tele.count < 200_000 { tele.append((t: CACurrentMediaTime(), nome: nome)) }
        chiaveLuci.unlock()
    }
    /// Ogni strato che iOS fa ridisegnare alla scheda grafica (RBLayer) o a mano (CGDrawingLayer): misura, dove sta, dentro chi. Le tele hanno un nome, questi no.
    nonisolated(unsafe) private static var strati: [(t: Double, nome: String)] = []
    nonisolated static func strato(_ tipo: String, _ l: CALayer) {
        guard spiaTele else { return }
        func m(_ x: CALayer) -> String { "\(Int(x.bounds.width.rounded()))x\(Int(x.bounds.height.rounded()))" }
        var su: [String] = [], p = l.superlayer
        while let q = p, su.count < 4 { let z = m(q); if z != su.last { su.append(z) }; p = q.superlayer }
        let c = l.convert(CGPoint(x: l.bounds.midX, y: l.bounds.midY), to: nil)
        let nome = "\(tipo) \(m(l)) a \(Int(c.x / 10) * 10),\(Int(c.y / 10) * 10) in \(su.joined(separator: "<"))"
        chiaveLuci.lock()
        if strati.count < 200_000 { strati.append((t: CACurrentMediaTime(), nome: nome)) }
        chiaveLuci.unlock()
    }
    nonisolated private static func spiaStrati() {
        typealias Mostra = @convention(c) (CALayer, Selector) -> Void
        typealias Disegna = @convention(c) (CALayer, Selector, CGContext) -> Void
        if let c: AnyClass = NSClassFromString("RBLayer"), let m = class_getInstanceMethod(c, #selector(CALayer.display)) {
            let prima = unsafeBitCast(method_getImplementation(m), to: Mostra.self)
            let fai: @convention(block) (CALayer) -> Void = { l in RegistaTocco.strato("RB", l); prima(l, #selector(CALayer.display)) }
            method_setImplementation(m, imp_implementationWithBlock(fai))
        }
        var n: UInt32 = 0
        guard let tutte = objc_copyClassList(&n) else { return }
        defer { free(UnsafeMutableRawPointer(tutte)) }
        // letti come puntatori nudi: passando da AnyClass Swift chiede qualcosa a ogni classe, e qualcuna di iOS non risponde (l'app del robot cadeva all'avvio)
        let nude = UnsafeRawPointer(tutte).assumingMemoryBound(to: UnsafeRawPointer.self)
        for i in 0..<Int(n) {
            let c: AnyClass = unsafeBitCast(nude[i], to: AnyClass.self)
            guard String(cString: class_getName(c)).contains("CGDrawingLayer"), let m = class_getInstanceMethod(c, #selector(CALayer.draw(in:))) else { continue }
            let prima = unsafeBitCast(method_getImplementation(m), to: Disegna.self)
            let fai: @convention(block) (CALayer, CGContext) -> Void = { l, g in RegistaTocco.strato("CG", l); prima(l, #selector(CALayer.draw(in:)), g) }
            method_setImplementation(m, imp_implementationWithBlock(fai))
        }
    }
    /// «T quante nome» per ogni decimo di secondo («L» per gli strati senza nome).
    private func scriviTele(_ da: Double, _ a: Double) {
        Self.chiaveLuci.lock()
        let v = Self.tele.filter { $0.t >= da && $0.t <= a }
        Self.chiaveLuci.unlock()
        var per: [Int: [String: Int]] = [:]
        for x in v { per[Int((x.t - da) * 10), default: [:]][x.nome, default: 0] += 1 }
        Self.chiaveLuci.lock()
        let w = Self.strati.filter { $0.t >= da && $0.t <= a }
        Self.chiaveLuci.unlock()
        var pes: [Int: [String: Int]] = [:]
        for x in w { pes[Int((x.t - da) * 10), default: [:]][x.nome, default: 0] += 1 }
        for k in pes.keys.sorted() { segna("L", pes[k, default: [:]].sorted { $0.value > $1.value }.prefix(14).map { "\($0.value) \($0.key)" }.joined(separator: " ; "), da + Double(k) / 10) }
        for k in per.keys.sorted() { segna("T", per[k, default: [:]].sorted { $0.value > $1.value }.map { "\($0.value) \($0.key)" }.joined(separator: ", "), da + Double(k) / 10) }
    }
    /// Da quando iOS ha fatto partire l'app (secondi).
    static func daPartenza() -> Double {
        var i = kinfo_proc(), n = MemoryLayout<kinfo_proc>.stride, chi: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&chi, 4, &i, &n, nil, 0) == 0 else { return -1 }
        let p = i.kp_proc.p_un.__p_starttime
        return Date().timeIntervalSince1970 - Double(p.tv_sec) - Double(p.tv_usec) / 1e6
    }
    /// Dal primo istante dell'app, solo nel lancio che si misura.
    static func partiSubito() {
        guard acceso, vero, lancio == 2 else { return }
        guardia_prepara()
        spiaTele = true
        spiaStrati()
        Campioni.solo.parti()
    }

    /// I secondi di lavoro del filo principale fin qui.
    static func lavoroFilo() -> Double {
        var i = thread_basic_info(), n = mach_msg_type_number_t(MemoryLayout<thread_basic_info>.size / MemoryLayout<integer_t>.size)
        let quale = pthread_mach_thread_np(pthread_self())
        let k = withUnsafeMutablePointer(to: &i) { p in
            p.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { thread_info(quale, thread_flavor_t(THREAD_BASIC_INFO), $0, &n) }
        }
        guard k == KERN_SUCCESS else { return 0 }
        return Double(i.user_time.seconds + i.system_time.seconds) + Double(i.user_time.microseconds + i.system_time.microseconds) / 1e6
    }
    /// E di tutta l'app.
    static func lavoroTutto() -> Double {
        var u = rusage()
        guard getrusage(RUSAGE_SELF, &u) == 0 else { return 0 }
        return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
    }
    static func battito(_ ora: Double) { battiti.append((t: ora, filo: lavoroFilo(), tutto: lavoroTutto())) }

    /// Le righe di un pezzo: fotogrammi, buchi (quando e quanto), lavoro del filo per secondo e per fotogramma.
    func riassunto(_ cosa: String, _ da: Double, _ a: Double, _ altro: [String: Any] = [:]) {
        let v = Self.battiti.filter { $0.t >= da && $0.t <= a }
        guard v.count > 2, let primo = v.first, let ultimo = v.last else { esito("fluido", ["ok": false, "cosa": cosa, "fotogrammi": v.count]); return }
        var buchi: [[Int]] = [], lavori: [Double] = [], persi = 0.0, massimo = 0.0
        for i in 1..<v.count {
            let d = v[i].t - v[i - 1].t
            lavori.append((v[i].filo - v[i - 1].filo) * 1000)
            massimo = max(massimo, d)
            if d > 0.0255 { persi += d - 1.0 / 60; buchi.append([Int((v[i - 1].t - da) * 1000), Int(d * 1000)]) }
        }
        let s = lavori.sorted(), durata = ultimo.t - primo.t
        var r: [String: Any] = ["ok": true, "cosa": cosa, "durata": Int(durata * 1000), "fotogrammi": v.count, "persi_ms": Int(persi * 1000), "buco": Int(massimo * 1000),
                                "buchi": Array(buchi.sorted { $0[1] > $1[1] }.prefix(12).sorted { $0[0] < $1[0] }),
                                "filo_ms_s": Int((ultimo.filo - primo.filo) / max(0.001, durata) * 1000), "tutto_ms_s": Int((ultimo.tutto - primo.tutto) / max(0.001, durata) * 1000),
                                "medio": (s.reduce(0, +) / Double(s.count) * 100).rounded() / 100, "p95": (s[min(s.count - 1, Int(Double(s.count) * 0.95))] * 100).rounded() / 100, "max": (s[s.count - 1] * 100).rounded() / 100]
        let l = Self.luciFra(da, a)
        r["reattore"] = l.count
        r["reattore_buco"] = Int((zip(l, l.dropFirst()).map { $1 - $0 }.max() ?? 0) * 1000)
        for (k, x) in altro { r[k] = x }
        esito("fluido", r)
    }
    private func misura(_ cosa: String, _ secondi: Double, pile: Bool = false, _ fai: () async -> Void = {}) async {
        if pile { Campioni.solo.parti(); await dormi(0.05) }
        let t0 = CACurrentMediaTime()
        await fai()
        let resta = t0 + secondi - CACurrentMediaTime()
        if resta > 0 { await dormi(resta) }
        let t1 = CACurrentMediaTime()
        riassunto(cosa, t0, t1)
        guard pile else { return }
        segna("K", cosa, t0)
        for r in Campioni.solo.ferma() { segna(r.tipo, r.testo, r.t) }
        scriviTele(t0, t1)
        scarica()
    }

    /// Sessanta messaggi, lunghi come quelli veri.
    private func semina() {
        let frasi = ["Che impegni ho domani?", "Domani ha due impegni, Sir: alle dieci il fornitore e alle diciassette la palestra. Nel mezzo c'è tempo per passare in ferramenta, che chiude alle sedici.",
                     "Ricordami di chiamare l'idraulico", "Fatto, Sir. Glielo ricordo alle nove.", "Che tempo fa stasera?",
                     "Sereno fino alle ventidue, poi qualche nuvola da ovest. Undici gradi, vento debole: una giacca leggera basta. Se resta fuori fino a tardi la temperatura scende a sette."]
        let m: [Messaggio] = (0..<60).map { i in Messaggio(ruolo: i % 2 == 0 ? "user" : "assistant", testo: frasi[i % frasi.count], data: Date(timeIntervalSinceNow: Double(i - 60) * 300)) }
        if let d = try? JSONEncoder().encode(m) { UserDefaults.standard.set(d, forKey: "messaggi"); UserDefaults.standard.synchronize() }
    }
    private func rilancia(_ n: Int) async {
        try? Data("\(n)".utf8).write(to: Self.segno)
        scarica()
        try? Data("{\"rilancia\":1}".utf8).write(to: Self.cartella.appendingPathComponent("cmd-\(prossimo()).json"), options: .atomic)
        await dormi(60)
    }

    /// Tutto il giro: al posto di `giro()`.
    func giroFluido() async {
        if Self.grandi { await giroGrande(); return }
        segna("I", "fluido, lancio \(Self.lancio)")
        switch Self.lancio {
        case 1:
            await dormi(3)
            await comanda(["avvisi": 1], attesa: 60)
            await dormi(20)
            await comanda(["avvisi": 1], attesa: 60)
            semina()
            await rilancia(2)
        case 2:
            await avvioMisurato()
            await filoFermo()
            await casaMisurata()
            await sezioniMisurate()
            segna("I", "misure finite")
            await rilancia(3)
        default:
            await fotografie()
            segna("I", "fine")
            scarica()
            try? Data("fine".utf8).write(to: Self.cartella.appendingPathComponent("fine.txt"))
        }
    }

    private func avvioMisurato() async {
        let t0 = CACurrentMediaTime()
        let partenza = Self.daPartenza(), primo = Self.battiti.first?.t ?? t0
        segna("I", "dalla partenza dell'app: primo fotogramma \(Int((partenza - (t0 - primo)) * 1000)) ms, qui \(Int(partenza * 1000)) ms")
        Campioni.solo.parti()
        while CACurrentMediaTime() - t0 < 40, ganci?.jarvis.avvioInCorso != false { await dormi(0.1) }
        let fine = CACurrentMediaTime()
        await dormi(2.5)
        riassunto("avvio intero", t0, CACurrentMediaTime(), ["finito": Int((fine - t0) * 1000), "zero": t0])
        for r in Campioni.solo.ferma() { segna(r.tipo, r.testo, r.t) }
        scriviTele(t0, t0 + 20)
        scarica()
        for (nome, da, a) in [("avvio: reattore e corona", 0.0, 3.1), ("avvio: chat che carica", 3.1, 3.8), ("avvio: chat che si stampa", 3.8, 5.2), ("avvio: voce, niente di nuovo", 5.2, 10.2),
                              ("avvio: ologrammi e tab", 10.2, 16.6), ("avvio: fine", 16.6, 21.0)] { riassunto(nome, t0 + da, t0 + a) }
    }

    /// Il filo dello schermo si ferma apposta per due secondi, come quando iOS accende il microfono: reattore e sfondo devono andare avanti lo stesso.
    private func filoFermo() async {
        await dormi(1)
        for k in 0..<4 { try? JSONSerialization.data(withJSONObject: ["foto": "fermo-\(k)"]).write(to: Self.cartella.appendingPathComponent("cmd-\(prossimo()).json"), options: .atomic) }
        let t0 = CACurrentMediaTime()
        while CACurrentMediaTime() - t0 < 2 { usleep(2000) }
        let l = Self.luciFra(t0, CACurrentMediaTime())
        esito("fluido", ["ok": l.count > 40, "cosa": "filo fermo due secondi", "reattore": l.count, "reattore_buco": Int((zip(l, l.dropFirst()).map { $1 - $0 }.max() ?? 0) * 1000)])
        await dormi(3)
    }

    private func casaMisurata() async {
        guard let g = ganci else { return }
        await comanda(["avvisi": 1], attesa: 60)
        await dormi(2)
        await misura("casa ferma", 5)
        for (n, f) in [("ascolto", Fase.ascolto), ("elaboro", .elaboro), ("parlo", .parlo), ("attesa", .attesa)] {
            g.jarvis.fase = f
            await dormi(0.1)
            await misura("casa in \(n)", 3, pile: n == "ascolto")
        }
        // il rullo: si apre, scorre da un capo all'altro e torna, si chiude
        for k in 0..<3 {
            await misura("rullo si apre \(k)", 0.6, pile: k == 1) { g.dock.mostra(3) }
            let c = g.dock.fila
            await misura("rullo scorre \(k)", 2.4, pile: k == 1) {
                for i in 0...130 { let p = Double(i) / 130, q = p < 0.5 ? p * 2 : 2 - p * 2; g.dock.segui(c[0] + (c[c.count - 1] - c[0]) * CGFloat(q)); await dormi(0.016) }
            }
            await misura("rullo si chiude \(k)", 0.8) { g.dock.lascia() }
        }
    }

    private func sezioniMisurate() async {
        guard let g = ganci else { return }
        FintoCervello.parti()
        FintoWorkshop.parti()
        let frasi: [(String, String)] = [("Sistemi", "apri sistemi"), ("Workshop", "apri il workshop"), ("Obiettivi", "apri gli obiettivi"), ("Musica", "apri la musica"), ("Meteo", "apri il meteo"), ("Spesa", "apri la spesa"),
                                         ("Posta", "apri la posta"), ("Impostazioni", "apri le impostazioni"), ("Diario", "apri il diario"), ("Vitals", "apri i vitals")]
        for giro in 0..<2 {
            for (nome, frase) in frasi {
                g.chiudiSezioni()
                await dormi(1)
                await comanda(["avvisi": 1], attesa: 60)
                await misura("apre \(nome) \(giro)", 1.4, pile: true) { if nome == "Sistemi" { g.jarvis.repartoRichiesto = .sistemi } else { _ = g.jarvis.comandoScritto(frase) } }
                await dormi(0.6)
                await misura("chiude \(nome) \(giro)", 0.9, pile: giro == 1) { g.chiudiSezioni() }
            }
        }
    }

    /// Lo schermo grande: l'avvio e la casa fotografati, e il tasto della vista sulla riga della fase, che si tocca.
    private func giroGrande() async {
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        segna("I", "fluidogrande, lancio \(Self.lancio)\(Self.fintoMac ? ", come sul Mac" : "")")
        if Self.lancio == 1 {
            await dormi(3)
            await comanda(["avvisi": 1], attesa: 60)
            await dormi(17)
            await comanda(["avvisi": 1], attesa: 60)
            semina()
            await rilancia(2)
        }
        if Self.fintoMac {                                                      // il robot può metterci mezzo minuto a tornare: la prima domanda aspetta
            await comanda(["avvisi": 1], attesa: 150)
            while ganci?.jarvis.avvioInCorso != false { await dormi(0.2) }
            await dormi(2)
            await vistaGrande("mac")
            await puntatore()
            await rulloGrande("mac")
        } else {
            await fotografie()
            await vistaGrande(pad ? "ipad" : "telefono")
            await rulloGrande(pad ? "ipad" : "telefono")
            if pad {
                await comanda(["gira": "verticale"], attesa: 30)
                await dormi(3)
                await vistaGrande("ipad-verticale")
                await comanda(["gira": "orizzontale"], attesa: 30)
                await dormi(2)
                await rilancia(3)
            }
        }
        segna("I", "fine")
        scarica()
        try? Data("fine".utf8).write(to: Self.cartella.appendingPathComponent("fine.txt"))
    }
    /// Il puntatore del Mac: sulle icone in alto si apre tutto, passa sul rullo e resta aperto, va via e si chiude; un clic su un'icona la apre subito.
    private func puntatore() async {
        guard let g = ganci, let posto = g.dock.posto, g.dock.fila.count > 3 else { esito("puntatore", ["ok": false, "errore": "icone non trovate"]); return }
        func passa(_ x: CGFloat, _ y: CGFloat) async { await comanda(["passa": [Double(x), Double(y)]], attesa: 30) }
        func zona() -> CGRect { ManoRullo.attuale.map { $0.convert($0.bounds, to: nil) } ?? .zero }
        let w = FasciaAlta.finestra?.bounds ?? .zero
        for giro in 0..<2 {
            await passa(w.midX, w.midY)
            await dormi(0.8)
            let prima = g.dock.x != nil
            await passa(g.dock.fila[2], posto.midY)
            await dormi(0.7)
            let sopra = g.dock.x != nil, z = zona()
            if giro == 0 { await comanda(["foto": "puntatore-icone"]) }
            await passa(z.midX, z.midY)
            await dormi(1.5)
            let sulRullo = g.dock.x != nil
            if giro == 0 { await comanda(["foto": "puntatore-rullo"]) }
            await passa(w.midX, w.midY)
            await dormi(1)
            let dopo = g.dock.x != nil
            esito("puntatore", ["ok": !prima && sopra && sulRullo && !dopo, "giro": giro, "prima": prima, "sopra": sopra, "sulRullo": sulRullo, "dopo": dopo, "zona": Self.quadro(z), "icona": Double(g.dock.fila[2])])
        }
    }
    /// Le icone in alto ingrandite, il rullo sotto, un tocco su un nome: la sezione si apre. Poi SISTEMI, e un tocco fuori che lo chiude.
    private func rulloGrande(_ dove: String) async {
        guard let g = ganci else { return }
        FintoCervello.parti()
        g.dock.mostra(2)
        await dormi(0.5)
        g.dock.prendi()                                                        // resta aperto finché non si tocca
        let z = ManoRullo.attuale.map { $0.convert($0.bounds, to: nil) } ?? .zero
        await comanda(["foto": "rullo-\(dove)"])
        await comanda(["tappa": [Double(z.midX), Double(z.midY)]], attesa: 30)
        await dormi(1.2)
        let aperta = g.pila.voceDavanti?.sezione.nome ?? "-"
        esito("rullo-grande", ["ok": aperta != "-", "dove": dove, "zona": Self.quadro(z), "aperta": aperta])
        g.chiudiSezioni()
        await dormi(1.2)
        g.jarvis.repartoRichiesto = .sistemi
        await dormi(1.5)
        await comanda(["foto": "sistemi-\(dove)"])
        let w = FasciaAlta.finestra?.bounds ?? .zero
        await comanda(["tappa": [Double(w.midX), Double(w.height) * 0.72]], attesa: 30)      // fuori dal menu: si chiude
        await dormi(0.8)
        await comanda(["foto": "sistemi-\(dove)-dopo"])
        g.chiudiSezioni()
        await dormi(0.8)
    }
    private func vistaGrande(_ dove: String) async {
        guard let g = ganci else { return }
        let schermo = FasciaAlta.finestra?.bounds ?? .zero
        /// Il tasto come lo vede iOS: un pulsante che si chiama «Vista a …».
        func tasto(_ quale: String) async -> CGRect? {
            await comanda(["censimento": "vista-\(dove)-\(quale)"], attesa: 60)
            let f = Self.cartella.appendingPathComponent("censimento-vista-\(dove)-\(quale).json")
            guard let d = try? Data(contentsOf: f), let v = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]] else { return nil }
            for e in v where (e["n"] as? String)?.hasPrefix("Vista a ") == true {
                guard let r = (e["f"] as? [NSNumber])?.map({ $0.doubleValue }), r.count == 4, r[2] > 10 else { continue }
                return CGRect(x: r[0], y: r[1], width: r[2], height: r[3])
            }
            return nil
        }
        _ = g.palco.comando(.icone)
        await dormi(1.2)
        for (quale, meta) in [("icone", 1.0), ("cerchi", 0.0)] {
            let t = await tasto(quale), riga = Pagine.condivisa.fase
            await comanda(["foto": "vista-\(dove)-\(quale)"])
            guard let t else { esito("vista-grande", ["ok": false, "dove": dove, "quale": quale, "errore": "tasto non trovato", "schermo": [Double(schermo.width), Double(schermo.height)]]); continue }
            await comanda(["tappa": [Double(t.midX), Double(t.midY)]], attesa: 30)
            await dormi(0.25)
            let cambiata = g.palco.fisica.metaVista == meta
            await dormi(1.4)
            // coi cerchi la misura della scritta resta quella di prima: lei e il tasto scendono di 42 punti (sul Mac le scritte sono più grandi)
            let atteso: Double = quale == "cerchi" ? 42 * (Self.fintoMac ? 1.25 : 1) : 0
            esito("vista-grande", ["ok": abs(Double(t.midY - riga.midY) - atteso) < 2 && cambiata, "dove": dove, "quale": quale, "tasto": Self.quadro(t), "scritta": Self.quadro(riga),
                                   "scarto": Double(t.midY - riga.midY), "cambia": cambiata, "schermo": [Double(schermo.width), Double(schermo.height)]])
        }
        _ = g.palco.comando(.icone)
        await dormi(1)
        await comanda(["foto": "vista-\(dove)-fine"])
    }

    private func fotografie(_ prima: String = "") async {
        guard let g = ganci else { return }
        let t0 = CACurrentMediaTime()
        for (n, q) in [("avvio-1", 1.2), ("avvio-2", 2.2), ("avvio-3", 3.0), ("avvio-3b", 3.4), ("avvio-3c", 3.8), ("avvio-4", 4.3), ("avvio-4b", 4.6), ("avvio-4c", 4.9), ("avvio-5", 5.6),
                       ("avvio-10", 10.5), ("avvio-10b", 10.9), ("avvio-11", 11.4), ("avvio-12", 12.3), ("avvio-13", 13.3), ("avvio-14", 14.3), ("avvio-15", 15.7), ("avvio-16", 16.1),
                       ("avvio-16b", 16.4), ("avvio-18", 18.5)] {
            let manca = t0 + q - CACurrentMediaTime()
            if manca > 0 { await dormi(manca) }
            await comanda(["foto": prima + n])
        }
        await dormi(3)
        await comanda(["avvisi": 1], attesa: 60)
        for (n, f) in [("attesa", Fase.attesa), ("ascolto", .ascolto), ("elaboro", .elaboro), ("parlo", .parlo)] { g.jarvis.fase = f; await dormi(2); await comanda(["foto": prima + "casa-" + n]) }
        g.jarvis.fase = .attesa
        await dormi(1)
        g.dock.mostra(3)
        await dormi(0.7)
        await comanda(["foto": prima + "rullo"])
        g.dock.lascia()
        await dormi(1)
        g.jarvis.repartoRichiesto = .sistemi
        await dormi(1.5)
        await comanda(["foto": prima + "sistemi"])
        g.chiudiSezioni()
        await dormi(1)
        g.scrivi(true)
        await dormi(1.5)
        await comanda(["foto": prima + "tastiera"])
        g.scrivi(false)
        await dormi(1.5)
        await comanda(["foto": prima + "fine"])
    }

    /// 2 gen 2027: la tab dell'avvio è pronta, invisibile, 1,8 secondi prima di nascere. In quel tempo: da sola nasce al suo istante; lo swipe dal bordo e la voce
    /// aprono la Sua; l'avvio interrotto la toglie; se alla partenza c'era una sezione davanti e poi no nasce lo stesso, e al contrario non nasce.
    func provaTabAvvio() async {
        let p = Pagine.condivisa, carte = Pagine.carteAvvio, icone: [String] = carte.map { Pagine.iconeAvvio[$0] ?? "square.grid.2x2" }
        func parti(_ fra: Double, vivo: @escaping () -> Bool = { true }) -> Double {
            p.avvio(zero: Date().addingTimeInterval(fra - AvvioOlo.importing), nomi: carte, icone: icone, vivo: vivo)
            return CACurrentMediaTime() + fra
        }
        func finoA(_ t: Double) async { let m = t - CACurrentMediaTime(); if m > 0 { await dormi(m) } }
        func dillo(_ caso: String, _ ok: Bool, _ giro: Int, _ manca: Double = 0) {
            esito("tabavvio", ["caso": caso, "ok": ok, "giro": giro, "manca": manca, "su": p.su, "avvio": p.avvio != nil, "mini": p.miniAvvio.count])
        }
        for giro in 0..<3 {
            await pulito()
            var n = parti(2.6)
            await finoA(n - 1.2)
            dillo("pronta", !p.su && p.avvio != nil && p.miniAvvio.count > 30, giro)
            await finoA(n - 0.12)
            dillo("non ancora", !p.su && p.avvio != nil, giro)
            await finoA(n + 0.3)
            dillo("nata", p.su && p.avvio != nil, giro)
            if giro == 0 { await comanda(["foto": "tabavvio-nata"]); await finoA(n + 1.2); await comanda(["foto": "tabavvio-corre"]) }
            p.interrompiAvvio()
            await dormi(1.2)
            dillo("finita", !p.su && p.avvio == nil && p.miniAvvio.isEmpty, giro)
            for manca in [1.5, 1.0, 0.6, 0.4] {
                await pulito()
                await dormi(0.4)
                n = parti(2.6)
                await finoA(n - manca)
                await dita([Self.strada(CGPoint(x: 2, y: 500), CGPoint(x: 92, y: 500), durata: 0.2)])
                await dormi(0.1)
                let subito = p.su && p.avvio == nil
                await finoA(n + 0.5)
                dillo("swipe", subito && p.su && p.avvio == nil && p.miniAvvio.isEmpty, giro, manca)
                if giro == 0, manca == 1.0 { await comanda(["foto": "tabavvio-sua"]) }
            }
            await pulito()
            await dormi(0.4)
            n = parti(2.6)
            await finoA(n - 1)
            p.apri(davanti: 0)
            await finoA(n + 0.5)
            dillo("voce", p.su && p.avvio == nil && p.miniAvvio.isEmpty, giro)
            await pulito()
            await dormi(0.4)
            n = parti(2.6)
            await finoA(n - 1)
            p.interrompiAvvio()
            await finoA(n + 0.5)
            dillo("interrotta", !p.su && p.avvio == nil && p.miniAvvio.isEmpty, giro)
            var viva = false
            n = parti(2.6, vivo: { viva })
            await finoA(n - 1)
            let prima = p.avvio == nil
            viva = true
            await finoA(n + 0.4)
            dillo("viva dopo", prima && p.su && p.avvio != nil, giro)
            p.interrompiAvvio()
            await dormi(1.2)
            n = parti(2.6, vivo: { viva })
            await finoA(n - 0.6)
            let pronta = p.avvio != nil
            viva = false
            await finoA(n + 0.4)
            dillo("viva prima", pronta && !p.su && p.avvio == nil && p.miniAvvio.isEmpty, giro)
        }
        await pulito()
    }
}
#endif
