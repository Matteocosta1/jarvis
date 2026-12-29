#if DEBUG && targetEnvironment(simulator)
import Foundation
import SwiftUI
import Combine
import WatchKit
import Dispatch
import Darwin

// Banco dell'orologio (29 dic 2026, sera): solo sul simulatore, mai nell'app che va su TestFlight. Con POLSO=1 l'app apre da sé ogni schermata del polso,
// si ferma per farsi fotografare da fuori (scrive foto.txt e aspetta che sparisca) e la richiude; poi aperture e chiusure di corsa, e tre giri svelti per
// vedere se resta qualcosa in memoria. Un filo a parte chiede la mano al filo principale ogni 6 millesimi: quanto aspetta è quanto l'app è ferma.

@MainActor final class ProvaPolso {
    nonisolated static let accesa: Bool = ProcessInfo.processInfo.environment["POLSO"] != nil
    /// Per cercare una causa: la stessa schermata con una cosa sola diversa (0: com'è nell'app).
    nonisolated static let variante: Int = ProcessInfo.processInfo.environment["POLSO_VARIANTE"].flatMap { Int($0) } ?? 0
    /// 4 e 17: tasti e strade fuori dalla lista; 5 e 18: senza la scelta del periodo; 7 e 19: collegamenti col solo nome.
    nonisolated static let tasti: Bool = variante == 4 || variante == 17
    nonisolated static let senzaScelta: Bool = variante == 5 || variante == 18
    nonisolated static let nomi: Bool = variante == 7 || variante == 19
    nonisolated static let attesa: Double = ProcessInfo.processInfo.environment["POLSO_ATTESA"].flatMap { Double($0) } ?? 5
    /// Una schermata sola, appena l'app è partita: «vitals» o «cuore,vitals» (la prima si apre e si chiude, l'ultima si misura).
    nonisolated static let sole: [String] = (ProcessInfo.processInfo.environment["POLSO_SOLE"] ?? "").split(separator: ",").map(String.init)
    static let condivisa = ProvaPolso()
    private let cartella: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSTemporaryDirectory())
    private var partita = false
    private let inizio = Date()
    private var numero = 0

    nonisolated private static let chiave = NSLock()
    nonisolated(unsafe) private static var piuFermo = 0.0

    nonisolated private static func fermo() -> Double {
        chiave.lock(); defer { chiave.unlock() }
        let x = piuFermo
        piuFermo = 0
        return (x * 10).rounded() / 10
    }

    nonisolated private static func battito() {
        let t = Thread {
            while true {
                let a = DispatchTime.now().uptimeNanoseconds
                let s = DispatchSemaphore(value: 0)
                DispatchQueue.main.async { s.signal() }
                s.wait()
                let ms = Double(DispatchTime.now().uptimeNanoseconds - a) / 1_000_000
                chiave.lock(); piuFermo = max(piuFermo, ms); chiave.unlock()
                usleep(6_000)
            }
        }
        t.qualityOfService = .userInteractive
        t.start()
    }

    nonisolated private static func memoria() -> Double {
        var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &i) { p in p.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
        return r == KERN_SUCCESS ? (Double(i.phys_footprint) / 104_857.6).rounded() / 10 : -1
    }

    private func scrivi(_ t: String) {
        let riga = String(format: "%8.2f  ", Date().timeIntervalSince(inizio)) + t + "\n"
        let f = cartella.appendingPathComponent("registro.txt")
        if let h = try? FileHandle(forWritingTo: f) { h.seekToEndOfFile(); h.write(Data(riga.utf8)); try? h.close() } else { try? Data(riga.utf8).write(to: f) }
    }

    private func dormi(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }

    private func foto(_ nome: String) async {
        numero += 1
        let pulito = nome.lowercased().filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let f = cartella.appendingPathComponent("foto.txt")
        try? Data(String(format: "%02d-%@", numero, pulito).utf8).write(to: f, options: .atomic)
        for _ in 0..<160 {
            if !FileManager.default.fileExists(atPath: f.path) { return }
            await dormi(0.05)
        }
        scrivi("nessuno ha fotografato \(nome)")
        try? FileManager.default.removeItem(at: f)
    }

    func parti() {
        guard Self.accesa, !partita else { return }
        partita = true
        try? FileManager.default.removeItem(at: cartella.appendingPathComponent("registro.txt"))
        Self.battito()
        Task { @MainActor in if Self.sole.isEmpty { await giro() } else { await unaSola() } }
    }

    /// L'app appena partita apre una schermata e basta, poi si chiude: da fuori si rilancia tante volte e si conta quante volte non torna più.
    private func unaSola() async {
        for _ in 0..<100 { if RegiaPolso.condivisa.apri != nil { break }; await dormi(0.05) }
        await dormi(Self.attesa)
        let r = RegiaPolso.condivisa
        var x = Self.sole
        guard let ultima = x.popLast(), let u = Reparto(rawValue: ultima) else { return }
        for p in x.compactMap({ Reparto(rawValue: $0) }) { r.apri?(p); await dormi(1.7); r.chiudi?(); await dormi(0.8) }
        _ = Self.fermo()
        scrivi("apro \(ultima)")
        r.apri?(u)
        await dormi(Self.variante == 11 || Self.variante == 12 ? 5.6 : 3.2)
        let f = Self.fermo()
        try? Data("\(f)".utf8).write(to: cartella.appendingPathComponent("fatto.txt"), options: .atomic)
        await dormi(0.3)
    }

    private var schermate: [(nome: String, apri: () -> Void)] {
        let r = RegiaPolso.condivisa
        let schede: [Reparto] = [.briefing, .meteo, .email, .spesa, .diario, .sonno, .cuore, .vitals, .sentinella, .ricordi, .serata, .musica, .archivio, .github, .supabase,
                                 .costi, .sistemi, .impostazioni, .app, .obiettivi, .bea]
        let polso: [SchermataPolso] = [.protocolli(nil), .traccia, .radar, .priorita, .organismo, .satellite(nil), .social(nil), .travel("", "")]
        return schede.map { s in (nome: RegiaPolso.nome(s), apri: { r.apri?(s) }) } + polso.map { s in (nome: RegiaPolso.nome(s), apri: { r.apriPolso?(s) }) }
    }

    private func giro() async {
        scrivi("partita · schermo \(WKInterfaceDevice.current().screenBounds.size) · watchOS \(WKInterfaceDevice.current().systemVersion)")
        for _ in 0..<100 { if RegiaPolso.condivisa.apri != nil { break }; await dormi(0.1) }
        // l'avvio lo fotografano da fuori, di continuo; dura circa venti secondi con la voce
        for k in 1...6 { await dormi(4); scrivi("avvio, dopo \(k * 4) s: fermo al massimo \(Self.fermo()) ms, memoria \(Self.memoria()) MB") }
        await foto("principale")
        let r = RegiaPolso.condivisa
        var storte = 0
        for x in schermate {
            _ = Self.fermo()
            x.apri()
            await dormi(1.2)
            let a = Self.fermo()
            await foto(x.nome + "-presto")
            _ = Self.fermo()
            await dormi(3.2)
            let b = Self.fermo(), davanti = r.davanti ?? "-"
            await foto(x.nome)
            _ = Self.fermo()
            r.chiudi?()
            await dormi(0.8)
            let c = Self.fermo(), dopo = r.davanti ?? "-"
            let bene: Bool = davanti == x.nome && dopo == "-"
            if !bene { storte += 1 }
            scrivi("\(bene ? "bene " : "ROSSA") \(x.nome): davanti \(davanti), chiusa \(dopo) · fermo: apre \(a) ms, aperta \(b) ms, chiude \(c) ms · memoria \(Self.memoria()) MB")
        }
        await foto("principale-dopo")

        // di corsa: aperta e subito chiusa, due aperture di fila, chiusa e riaperta
        r.apri?(.meteo); await dormi(0.05); r.chiudi?(); await dormi(1.2)
        let uno = r.davanti ?? "-"
        r.apri?(.meteo); await dormi(0.1); r.apri?(.spesa); await dormi(1.4)
        let due = r.davanti ?? "-"
        await foto("di-corsa-spesa")
        r.chiudi?(); await dormi(0.05); r.apri?(.costi); await dormi(1.4)
        let tre = r.davanti ?? "-"
        await foto("di-corsa-costi")
        r.chiudi?(); await dormi(1)
        let corsa: Bool = uno == "-" && due == RegiaPolso.nome(Reparto.spesa) && tre == RegiaPolso.nome(Reparto.costi) && r.davanti == nil
        if !corsa { storte += 1 }
        scrivi("\(corsa ? "bene " : "ROSSA") di corsa: aperta e chiusa \(uno), due di fila \(due), chiusa e riaperta \(tre)")

        // tre giri svelti: la memoria non deve salire a ogni giro
        var mb: [Double] = [Self.memoria()]
        for _ in 0..<3 {
            _ = Self.fermo()
            for x in schermate { x.apri(); await dormi(0.75); r.chiudi?(); await dormi(0.45) }
            mb.append(Self.memoria())
            scrivi("giro svelto: fermo al massimo \(Self.fermo()) ms, memoria \(mb.last ?? 0) MB")
        }
        let cresce: Double = mb.count > 3 ? mb[3] - mb[1] : -1
        if cresce > 12 { storte += 1 }
        scrivi("\(cresce > 12 ? "ROSSA" : "bene ") memoria dopo i giri: \(mb), fra il primo e il terzo \((cresce * 10).rounded() / 10) MB")
        await dormi(0.6)
        await foto("alla-fine")
        scrivi("fine · schermate \(schermate.count), storte \(storte)")
        try? Data("fine".utf8).write(to: cartella.appendingPathComponent("fine.txt"))
    }
}
#else
nonisolated enum ProvaPolso { static let accesa = false, variante = 0, tasti = false, senzaScelta = false, nomi = false }
#endif
