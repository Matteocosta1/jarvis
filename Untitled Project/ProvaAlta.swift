#if DEBUG && os(iOS)
import Combine
import Foundation
import SwiftUI
import UIKit

// Banco della tab alta (26 dic): vive solo sui rami claude/tocco-alta-*, non va mai nella build.
enum ProvaAlta {
    static let accesa = UserDefaults.standard.bool(forKey: "provaAlta")
    /// 9: la tab com’è nella build. 0: la copia di prova intera. 1…: la copia senza un pezzo.
    static let variante = UserDefaults.standard.integer(forKey: "altaSenza")
    static func senza(_ n: Int) -> Bool { variante == n }
    private static let cartella = "/tmp/alta"
    private static var corpi = 0
    private static var annunci = 0
    private static var schermate = 0
    private static var ascolta: AnyCancellable?
    private static var partita = false

    /// Quello che scrivono l'app, SwiftUI e il suo grafo va in due file che il Mac può leggere.
    static func prepara() {
        guard accesa else { return }
        try? FileManager.default.createDirectory(atPath: cartella, withIntermediateDirectories: true)
        freopen("\(cartella)/uscita-\(variante).log", "w", stdout)
        freopen("\(cartella)/errori-\(variante).log", "w", stderr)
        setvbuf(stdout, nil, _IOLBF, 0)
        segna("variante \(variante) · iOS \(UIDevice.current.systemVersion)")
    }

    static func segna(_ t: String) {
        guard accesa else { return }
        print(String(format: "ALTA %.3f ", Date().timeIntervalSince1970) + t)
    }

    static func corpo(_ f: Filo, visti: Int, alto: CGFloat, sezione: Bool, daParte: Bool) {
        guard accesa else { return }
        corpi += 1
        segna("corpo \(corpi): visti \(visti) vuota \(f.vuota) alto \(alto) sezione \(sezione) daParte \(daParte) stesso \(f === Filo.condiviso)")
    }

    static func schermata(_ sezione: Bool) {
        guard accesa else { return }
        schermate += 1
        if schermate <= 40 || schermate % 50 == 0 { segna("schermata \(schermate) sezione \(sezione)") }
    }

    static func foto(_ nome: String) {
        guard let w = FasciaAlta.finestra else { return }
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        let i = UIGraphicsImageRenderer(bounds: w.bounds, format: f).image { _ in _ = w.drawHierarchy(in: w.bounds, afterScreenUpdates: false) }
        try? i.jpegData(compressionQuality: 0.6)?.write(to: URL(fileURLWithPath: "\(cartella)/app\(variante)-\(nome).jpg"))
    }

    static func stato(_ n: Int, _ quando: String) {
        let f = Filo.condiviso
        segna("STATO \(n) \(quando): aperta \(f.aperta) fuoco \(f.fuoco) visti \(f.visti.count) vuota \(f.vuota) daParte \(f.daParte) sottoIcone \(f.sottoIcone) scheda \(f.rettScheda) tasti \(f.rettTasti) fascia \(f.rettFascia) sezione \(Regia.condivisa.pila?.davanti != nil) corpi \(corpi) annunci \(annunci) schermate \(schermate)")
        foto("\(n)")
    }

    static func parti() {
        guard accesa, !partita else { return }
        partita = true
        segna("parte")
        ascolta = Filo.condiviso.objectWillChange.sink { _ in annunci += 1 }
        Task { @MainActor in
            func dormi(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
            await dormi(20)
            stato(0, "prima"); await dormi(1.5)
            Filo.condiviso.mostra("prova-1", titolo: "Prova", riga: "una riga di prova", sezione: "Meteo", suono: false, resta: true)
            await dormi(3); stato(1, "mostrata"); await dormi(1.5)
            Filo.condiviso.objectWillChange.send()
            await dormi(1.5); stato(2, "dopo un annuncio a mano"); await dormi(1)
            Regia.condivisa.vai?(.apri(.meteo))
            await dormi(5); stato(3, "sezione davanti"); await dormi(2)
            Regia.condivisa.vai?(.chiudiTutto)
            await dormi(3); stato(4, "sezione chiusa"); await dormi(1.5)
            Filo.condiviso.rimandaVia()
            await dormi(2); stato(5, "via"); await dormi(1)
            _ = Filo.condiviso.richiama(muto: true)
            await dormi(3); stato(6, "richiamata"); await dormi(2)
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

/// I pezzi della copia di prova, ognuno si può togliere da solo.
struct PezzoLettore: ViewModifier {
    func body(content: Content) -> some View {
        if ProvaAlta.senza(1) { content } else { content.overlay { LettorePosta() } }
    }
}
struct PezzoVisore: ViewModifier {
    let visore: Binding<VisoreFilo?>
    func body(content: Content) -> some View {
        if ProvaAlta.senza(2) {
            content
        } else {
            content.fullScreenCover(item: visore) { v in
                VistaImmagini(immagini: v.lista.map(\.immagine), iniziale: v.da)
            }
        }
    }
}
struct PezzoSicura: ViewModifier {
    func body(content: Content) -> some View {
        if ProvaAlta.senza(4) { content } else { content.ignoresSafeArea() }
    }
}
struct PezzoAnima: ViewModifier {
    let daParte: Bool, vuoti: Bool, vuota: Bool
    func body(content: Content) -> some View {
        if ProvaAlta.senza(6) {
            content
        } else {
            content
                .animation(.easeOut(duration: 0.2), value: daParte)
                .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.3), value: vuoti)
                .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.3), value: vuota)
        }
    }
}
#endif
