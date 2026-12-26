#if DEBUG && os(iOS)
import Combine
import Foundation
import SwiftUI
import UIKit

// Banco della tab alta (26 dic): vive solo sui rami claude/tocco-alta-*, non va mai nella build.
enum ProvaAlta {
    static let accesa = UserDefaults.standard.bool(forKey: "provaAlta")
    private static var corpi = 0
    private static var annunci = 0
    private static var ascolta: AnyCancellable?
    private static var partita = false

    static func segna(_ t: String) {
        guard accesa else { return }
        print(String(format: "ALTA %.3f ", Date().timeIntervalSince1970) + t)
        fflush(stdout)
    }

    static func corpo(_ f: Filo, visti: Int, alto: CGFloat, sezione: Bool, daParte: Bool) {
        guard accesa else { return }
        corpi += 1
        segna("corpo \(corpi): visti \(visti) vuota \(f.vuota) alto \(alto) sezione \(sezione) daParte \(daParte) stesso \(f === Filo.condiviso)")
    }

    static func stato(_ quando: String) {
        let f = Filo.condiviso
        segna("STATO \(quando): aperta \(f.aperta) fuoco \(f.fuoco) visti \(f.visti.count) vuota \(f.vuota) daParte \(f.daParte) sottoIcone \(f.sottoIcone) scheda \(f.rettScheda) tasti \(f.rettTasti) fascia \(f.rettFascia) corpi \(corpi) annunci \(annunci)")
    }

    static func parti() {
        guard accesa, !partita else { return }
        partita = true
        segna("parte")
        ascolta = Filo.condiviso.objectWillChange.sink { _ in annunci += 1 }
        Task { @MainActor in
            func dormi(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
            await dormi(16)
            stato("prima")
            Filo.condiviso.mostra("prova-1", titolo: "Prova", riga: "una riga di prova", sezione: "Meteo", suono: false, resta: true)
            await dormi(4); stato("mostrata")
            Filo.condiviso.objectWillChange.send()
            await dormi(2); stato("dopo un annuncio a mano")
            Filo.condiviso.riduci()
            await dormi(2); stato("ridotta")
            Filo.condiviso.apri()
            await dormi(2); stato("riaperta")
            Regia.condivisa.vai?(.apri(.meteo))
            await dormi(5); stato("sezione davanti")
            Regia.condivisa.vai?(.chiudiTutto)
            await dormi(3); stato("sezione chiusa")
            Filo.condiviso.rimandaVia()
            await dormi(2); stato("via")
            _ = Filo.condiviso.richiama(muto: true)
            await dormi(3); stato("richiamata")
            segna("fine")
        }
    }
}

/// Una sonda: la stessa osservazione della tab alta, in un altro punto della schermata.
struct SondaFilo: View {
    @ObservedObject private var filo = Filo.condiviso
    var body: some View {
        let _ = ProvaAlta.segna("sonda: visti \(filo.visti.count) sottoIcone \(filo.sottoIcone)")
        Color.clear.frame(width: 1, height: 1).allowsHitTesting(false)
    }
}
#endif
