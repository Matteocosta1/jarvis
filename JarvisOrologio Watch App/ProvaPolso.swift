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
    /// 0: com'è nell'app; 22: Vitals com'era prima della correzione del 30 dic; 8: Vitals aperta con «item:»; 12: SATELLITE apre da sola la guida.
    nonisolated static let variante: Int = ProcessInfo.processInfo.environment["POLSO_VARIANTE"].flatMap { Int($0) } ?? 0
    nonisolated static let attesa: Double = ProcessInfo.processInfo.environment["POLSO_ATTESA"].flatMap { Double($0) } ?? 5
    /// Una schermata sola, appena l'app è partita: «vitals» o «cuore,vitals» (la prima si apre e si chiude, l'ultima si misura).
    nonisolated static let sole: [String] = (ProcessInfo.processInfo.environment["POLSO_SOLE"] ?? "").split(separator: ",").map(String.init)
    /// 31 dic: solo la pagina Workshop, in ogni momento di un lavoro (ProvaPolsoDati.swift), senza rete.
    nonisolated static let lab: Bool = ProcessInfo.processInfo.environment["POLSO_LAB"] != nil
    /// Le pagine si aprono già scorse fin qui (nil: dall'alto), per fotografare quello che sta sotto.
    static var ancora: UnitPoint?
    static let condivisa = ProvaPolso()
    /// Col robot (DitoPolso.m) le due parti si parlano in una cartella del Mac; da sola, nei suoi documenti.
    nonisolated static let cartella: URL = ProcessInfo.processInfo.environment["POLSO_CARTELLA"].map { URL(fileURLWithPath: $0) }
        ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSTemporaryDirectory())
    private var cartella: URL { Self.cartella }
    /// Aperta la schermata resta lì: i tasti dentro li tocca il robot.
    nonisolated static let resta: Bool = ProcessInfo.processInfo.environment["POLSO_RESTA"] != nil
    private var partita = false
    private let inizio = Date()
    private var numero = 0

    nonisolated private static let chiave = NSLock()
    nonisolated(unsafe) private static var piuFermo = 0.0
    nonisolated(unsafe) private static var chiesto: UInt64 = 0          // da quando il filo principale non ha ancora risposto (0: ha risposto)

    /// Con il robot: ogni 0,2 s quanto è rimasta ferma dall'ultima volta che il robot ha azzerato, e quanto lo è adesso (un filo suo: scrive anche se l'app è bloccata).
    nonisolated private static func racconta() {
        let t = Thread {
            let f = cartella.appendingPathComponent("fermo.txt"), z = cartella.appendingPathComponent("azzera.txt")
            var massimo = 0.0
            while true {
                if FileManager.default.fileExists(atPath: z.path) { massimo = 0; _ = fermo(); try? FileManager.default.removeItem(at: z) }
                chiave.lock()
                let da = chiesto, m = piuFermo
                chiave.unlock()
                let adesso: Double = da == 0 ? 0 : Double(DispatchTime.now().uptimeNanoseconds &- da) / 1_000_000
                massimo = max(massimo, m, adesso)
                try? Data("\(Int(massimo)) \(Int(adesso))".utf8).write(to: f, options: .atomic)
                usleep(200_000)
            }
        }
        t.qualityOfService = .userInitiated
        t.start()
    }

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
                chiave.lock(); chiesto = a; chiave.unlock()
                let s = DispatchSemaphore(value: 0)
                DispatchQueue.main.async { s.signal() }
                s.wait()
                let ms = Double(DispatchTime.now().uptimeNanoseconds - a) / 1_000_000
                chiave.lock(); piuFermo = max(piuFermo, ms); chiesto = 0; chiave.unlock()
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
        if Self.lab { _ = URLProtocol.registerClass(FintoPolso.self) }
        Task { @MainActor in if Self.lab { await giroLab() } else if Self.sole.isEmpty { await giro() } else { await unaSola() } }
    }

    /// 31 dic: il laboratorio al polso. Ogni momento dall'alto e dal fondo; i tre ologrammi; poi un lavoro che va avanti da solo a pagina aperta.
    private func giroLab() async {
        scrivi("laboratorio · schermo \(WKInterfaceDevice.current().screenBounds.size) · watchOS \(WKInterfaceDevice.current().systemVersion) · momenti \(FintoPolso.momenti.count)")
        for _ in 0..<100 { if RegiaPolso.condivisa.apri != nil { break }; await dormi(0.1) }
        await dormi(26)                                                    // l'avvio con la voce
        let r = RegiaPolso.condivisa, pagina = RegiaPolso.nome(Reparto.app)
        var storte = 0
        for m in FintoPolso.momenti {
            for (dove, punto) in [("alto", nil), ("fondo", UnitPoint.bottom)] as [(String, UnitPoint?)] {
                Self.ancora = punto
                FintoPolso.metti(m.nome)
                let prima = FintoPolso.chieste()
                _ = Self.fermo()
                r.apri?(.app)
                await dormi(2.8)
                let f = Self.fermo(), davanti = r.davanti ?? "-", lette = FintoPolso.chieste() - prima
                await foto("lab-\(m.nome)-\(dove)")
                r.chiudi?()
                await dormi(0.9)
                let bene: Bool = davanti == pagina && r.davanti == nil && lette > 0
                if !bene { storte += 1 }
                scrivi("\(bene ? "bene " : "ROSSA") \(m.nome) \(dove): davanti \(davanti), letture \(lette), fermo \(f) ms, memoria \(Self.memoria()) MB")
            }
        }
        Self.ancora = nil
        for k in 0..<3 {
            UserDefaults.standard.set(k, forKey: SezioneOlo.app.chiave)
            FintoPolso.metti("correggi")
            r.apri?(.app)
            await dormi(2.8)
            await foto("lab-ologramma-\(k)")
            r.chiudi?()
            await dormi(0.9)
        }
        // a pagina aperta: il lavoro va avanti, la pagina lo legge da sola ogni 4 secondi e, finito, smette
        Self.ancora = .bottom
        FintoPolso.metti("codice")
        r.apri?(.app)
        await dormi(3)
        for n in ["prova", "correggo", "tutte"] {
            FintoPolso.metti(n)
            await dormi(5.4)
            await foto("lab-vivo-\(n)")
        }
        let a = FintoPolso.chieste()
        await dormi(9)
        let b = FintoPolso.chieste() - a
        // con uno di stanotte legge una volta al minuto: in nove secondi al massimo una
        if b > 1 { storte += 1 }
        scrivi("\(b > 1 ? "ROSSA" : "bene ") finito il lavoro: letture in nove secondi \(b)")
        r.chiudi?()
        await dormi(1)
        scrivi("fine · laboratorio, storte \(storte)")
        try? Data("fine".utf8).write(to: cartella.appendingPathComponent("fine.txt"))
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
        await dormi(Self.variante == 12 ? 5.6 : 3.2)
        let f = Self.fermo()
        try? Data("\(f)".utf8).write(to: cartella.appendingPathComponent("fatto.txt"), options: .atomic)
        guard Self.resta else { await dormi(0.3); return }
        Self.racconta()
        while true {
            try? Data("\(r.davanti ?? "-")".utf8).write(to: cartella.appendingPathComponent("davanti.txt"), options: .atomic)
            await dormi(0.25)
        }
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
nonisolated enum ProvaPolso { static let accesa = false, variante = 0, lab = false }
#endif
