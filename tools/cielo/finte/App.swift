import SwiftUI
import UIKit
@MainActor enum FasciaAlta { static var finestra: UIWindow? { nil } }
extension Color { static let ciano = Color(red: 0, green: 0, blue: 0), fondo = Color(red: 0, green: 0, blue: 0), tenue = Color(red: 0, green: 0, blue: 0) }
@MainActor struct StileStark: ButtonStyle {}
@MainActor struct StileOlo { let fondoDavanti: Double; static let scelto = StileOlo(fondoDavanti: 0.84) }
enum TintaTab { static let chiaro = Color(red: 0, green: 0, blue: 0) }
@MainActor struct LuceOlografica<Forma: InsettableShape>: View { let forma: Forma; var forza: Double = 1; var conBordo = true; var body: some View { EmptyView() } }
@MainActor struct RigheOcchi: View { let righe: [(chiave: String, testo: String)]; var body: some View { EmptyView() } }
extension View { func areaDito(_ m: CGFloat) -> some View { self }; func areaDito(_ e: EdgeInsets) -> some View { self } }
@MainActor enum Suoni { static func tocco() {}; static func schedaApre() {}; static func schedaPronta(soloSfuma: Bool = false) {}; static func scattoRuota() {}; static func errore() {} }
@MainActor enum Aptica { static func scelta() {} }
@MainActor final class Fotogrammi { static let condiviso = Fotogrammi(); func riga(_ movimento: String, durata: Double, fotogrammi: Int, persi: Int, buco: Double, hz: Int, sezioni: Int = 0) {} }

// le sezioni aperte (il gesto del trackpad sul Mac guarda se ce ne sono altre)
struct Sezione { var nome: String { "" } }
@MainActor final class PilaSezioni { struct Voce { let id = UUID(); let sezione: Sezione }; var voci: [Voce] = []; var davanti: UUID?; var voceDavanti: Voce? { nil }; func vicina(di id: UUID?, passo: Int, salta: Set<UUID> = []) -> UUID? { nil } }
@MainActor final class Regia { static let condivisa = Regia(); weak var pila: PilaSezioni?; static func chiave(_ s: String) -> String { s }; func esegui(_ d: [String: Any]) async -> String { "" } }
@MainActor final class Pagine { static let condivisa = Pagine(); var in3V: Set<UUID> = [] }

enum Fase: String { case attesa, ascolto, elaboro, parlo }
nonisolated final class Volume: @unchecked Sendable { static let voce = Volume(); func leggi() -> (voce: Double, energia: Double) { (voce: 0, energia: 0) } }
nonisolated final class Giri: @unchecked Sendable { static let reattore = Giri(); func avanza(_ o: Double, ora: Date = Date()) -> Double { 0 } }
extension EnvironmentValues { var jarvisCoperto: Bool { false } }
@MainActor struct AnelliHUD: View { let fase: Fase; var body: some View { EmptyView() } }
@MainActor struct Reattore: View { let fase: Fase; var piccolo = false; var body: some View { EmptyView() } }

public final class CFRunLoop {}
public struct CFRunLoopMode { public var rawValue: NSString; public static let commonModes = CFRunLoopMode(rawValue: "c") }
func CFRunLoopGetCurrent() -> CFRunLoop! { nil }
func CFRunLoopPerformBlock(_ rl: CFRunLoop!, _ mode: Any!, _ block: (@Sendable () -> Void)!) {}
func CFRunLoopWakeUp(_ rl: CFRunLoop!) {}
func autoreleasepool<R>(invoking body: () throws -> R) rethrows -> R { try body() }
final class NSMachPort: Port, @unchecked Sendable {}
