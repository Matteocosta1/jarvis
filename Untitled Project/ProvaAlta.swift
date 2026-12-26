#if DEBUG && os(iOS)
import Combine
import Foundation
import SwiftUI
import UIKit

// Banco della tab alta e delle sezioni su iOS 27 (26 dic): vive solo sui rami claude/tocco-alta-*, non va mai nella build.
enum ProvaAlta {
    static let accesa = UserDefaults.standard.bool(forKey: "provaAlta")
    private static let nome = UserDefaults.standard.string(forKey: "altaNome") ?? "x"
    private static let sezioni = UserDefaults.standard.bool(forKey: "altaSezioni")
    private static let cartella = "/tmp/alta"
    private static var corpi = 0
    private static var partita = false
    private static var visteDa: Set<UInt> = []

    /// Quello che scrivono l'app, SwiftUI e il suo grafo va in due file che il Mac può leggere.
    static func prepara() {
        guard accesa else { return }
        try? FileManager.default.createDirectory(atPath: cartella, withIntermediateDirectories: true)
        freopen("\(cartella)/uscita-\(nome).log", "w", stdout)
        freopen("\(cartella)/errori-\(nome).log", "w", stderr)
        setvbuf(stdout, nil, _IOLBF, 0)
        segna("giro \(nome) · iOS \(UIDevice.current.systemVersion)")
    }

    static func segna(_ t: String) {
        guard accesa else { return }
        print(String(format: "ALTA %.3f ", Date().timeIntervalSince1970) + t)
    }
    /// Nel file degli errori, per sapere a che punto era l'app quando SwiftUI si lamenta.
    static func punto(_ t: String) {
        segna("PUNTO " + t)
        fputs("ALTA PUNTO " + t + "\n", stderr)
    }

    static func corpo(_ f: Filo, visti: Int, alto: CGFloat, sezione: Bool, daParte: Bool) {
        guard accesa else { return }
        corpi += 1
    }

    /// Chi legge la finestra di iOS, e se lo fa mentre SwiftUI disegna (una volta sola per ogni punto del codice).
    static func legge() {
        guard accesa, Thread.isMainThread else { return }
        let k = Thread.callStackReturnAddresses.dropFirst(2).prefix(3).reduce(UInt(5381)) { $0 &* 33 &+ $1.uintValue }
        guard visteDa.insert(k).inserted else { return }
        let righe = Thread.callStackSymbols
        let disegna = righe.contains { $0.contains("AttributeGraph") && $0.contains("AG") }
        let nostre = righe.dropFirst(2).filter { $0.contains("Untitled") || $0.contains("arvis") }.prefix(4).map { r -> String in
            guard let i = r.range(of: "0x") else { return r }
            return String(r[i.lowerBound...].split(separator: " ").dropFirst().first ?? "?")
        }
        segna("LEGGE \(disegna ? "DISEGNANDO" : "fuori") " + nostre.joined(separator: " < "))
    }

    private static func foto(_ n: String) {
        guard let w = FasciaAlta.finestra else { return }
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        let i = UIGraphicsImageRenderer(bounds: w.bounds, format: f).image { _ in _ = w.drawHierarchy(in: w.bounds, afterScreenUpdates: false) }
        try? i.jpegData(compressionQuality: 0.5)?.write(to: URL(fileURLWithPath: "\(cartella)/app-\(nome)-\(n).jpg"))
    }

    private static func stato(_ n: Int, _ quando: String) {
        let f = Filo.condiviso
        punto("\(n) \(quando)")
        segna("STATO \(n) \(quando): aperta \(f.aperta) visti \(f.visti.count) sottoIcone \(f.sottoIcone) scheda \(f.rettScheda) tasti \(f.rettTasti) fascia \(f.rettFascia) corpi \(corpi)")
        foto("\(n)")
    }

    static func parti() {
        guard accesa, !partita else { return }
        partita = true
        punto("schermata principale")
        Task { @MainActor in
            func dormi(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
            await dormi(20)
            stato(0, "prima"); await dormi(1)
            Filo.condiviso.mostra("prova-1", titolo: "Prova", riga: "una riga di prova", sezione: "Meteo", suono: false, resta: true)
            await dormi(2.5); stato(1, "mostrata"); await dormi(1)
            Regia.condivisa.vai?(.apri(.meteo))
            await dormi(5); stato(2, "sezione davanti"); await dormi(1)
            Regia.condivisa.vai?(.chiudiTutto)
            await dormi(2.5); stato(3, "sezione chiusa"); await dormi(1)
            Filo.condiviso.rimandaVia()
            await dormi(2); stato(4, "via")
            _ = Filo.condiviso.richiama(muto: true)
            await dormi(2.5); stato(5, "richiamata"); await dormi(1)
            guard sezioni else { segna("fine"); return }
            let giro: [Reparto] = [.briefing, .email, .spesa, .diario, .sonno, .cuore, .vitals, .confidente, .allenatore, .bea, .cucina, .satellite, .foto, .ricordi,
                                   .interprete, .browser, .serata, .messaggi, .telefono, .github, .supabase, .archivio, .costi, .edith, .musica, .app, .obiettivi,
                                   .impostazioni, .sentinella, .giro, .profiler, .scanner, .lidar, .occhi]
            for r in giro {
                punto("SEZIONE \(r.rawValue)")
                Regia.condivisa.vai?(.apri(r))
                await dormi(4)
                foto("sez-\(r.rawValue)")
                Regia.condivisa.vai?(.chiudiTutto)
                await dormi(1.4)
            }
            punto("fine delle sezioni")
            stato(6, "dopo tutte le sezioni"); await dormi(1)
            segna("fine")
        }
    }
}

struct SondaFilo: View {
    var body: some View { EmptyView() }
}
#endif
