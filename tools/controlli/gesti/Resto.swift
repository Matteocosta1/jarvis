import Foundation
@MainActor var DIARIO: [String] = []
@MainActor enum Suoni { static func clickDock() { DIARIO.append("click") }; static func clickDockSopra() {}; static func scattoRuota() { DIARIO.append("scatto") }; static func tocco() { DIARIO.append("tocco") }; static func tonoOlo() { DIARIO.append("olo") }; static func icone(fuori: Bool) { DIARIO.append(fuori ? "fuori" : "dentro") }; static func cerchio(aperto: Bool) { DIARIO.append(aperto ? "apre" : "chiude") } }
enum Aptica {
    enum Peso { case light, medium, heavy, soft, rigid }
    static func permettiColMicrofono() {}
    static func tocca(_ p: Peso = .light, _ f: Double = 1) {}
    static func scelta() {}
}
@MainActor enum FasciaAlta { static var finestra: UIWindow? }
extension ProcessInfo { var isiOSAppOnMac: Bool { false } }
struct IconaProfiler: View { var body: some View { EmptyView() } }
struct IconaSatellite: View { let lato: Double; var body: some View { EmptyView() } }
struct StileStark: ButtonStyle {}
@MainActor final class Filo { static let condiviso = Filo(); var daParte = false; var aperta = false; var visti: [Int] = []; var vuota = false; var rettScheda = CGRect.zero; func richiama() -> Bool { DIARIO.append("TAB ALTA"); return true }; var ripartiti = 0; func programmaNascondi() { ripartiti += 1 } }
@MainActor final class Pagine { static let condivisa = Pagine(); var su = false; var avvio: Int?; var chiusura: Int?; var rett = CGRect.zero; var anello: (rett: CGRect, raggio: CGFloat, lato: CGFloat)?; var ripartiti = 0; func programmaNascondi() { ripartiti += 1 } }
enum TempiTab { static let nascita = 0.2 }
final class Voce {}; final class Pila { var davanti: Int? }
@MainActor final class Regia { static let condivisa = Regia(); var pila: Pila? = Pila() }
@MainActor final class Fotogrammi { static let condiviso = Fotogrammi(); func palco(_ m: String?) { DIARIO.append("[\(m ?? "-")]") } }
extension PalcoIcone: Battibile { func batte(_ s: String, _ l: CADisplayLink) { scandisci(l) } }
extension RuotaCorona: Battibile { func batte(_ s: String, _ l: CADisplayLink) { passo(l) } }
enum RulloNomi { static let nomi: [String] = [] }
struct LettereRullo { static func prepara(_ n: [String]) {} }
extension Suoni { }

final class SuoniTab { nonisolated(unsafe) static let condivisi = SuoniTab(); func colPermesso(_ f: () -> Void) { f() } }
