import SwiftUI
import UIKit
import Combine
// quello che Occhi.swift usa del resto dell'app, con le stesse firme
struct AVCaptureSession {}
enum AVMediaType { case video }
enum AVCaptureDevice { enum Position { case front, back }; static func requestAccess(for: AVMediaType) async -> Bool { true } }
final class UIImage { init?(data: Data) {} }
extension UIImpactFeedbackGenerator { }
@MainActor final class UIImpactFeedbackGenerator { enum FeedbackStyle { case light, medium, heavy, soft, rigid } }
extension Aptica { static func tocca(_ s: UIImpactFeedbackGenerator.FeedbackStyle, _ f: CGFloat? = nil) {} }
extension Suoni { static func aperturaCamera() {}; static func pronto() {}; static func riuscito() {} }
nonisolated final class MotoreOcchi: @unchecked Sendable {
    let sessione = AVCaptureSession(); var fotogramma: (@Sendable (Int, _ frontale: Bool, _ fuoco: Double) -> Void)?
    func zoomDisponibile() -> (preselezioni: [CGFloat], massimo: CGFloat) { ([1], 1) }
    func campoVisivo() -> Double? { nil }
    func zoom(_ m: CGFloat, animato: Bool) {}
    func avvia(posizione: AVCaptureDevice.Position = .back, pronto: @escaping @Sendable (Bool) -> Void) {}
    func ferma() {}; func fermaPoi(_ f: @escaping @Sendable () -> Void) {}
    func scatta(veloce: Bool, _ f: @escaping @Sendable (Data?) -> Void) {}
    func filma(_ u: URL, massimo: Double, torcia: Bool = false, partito: @escaping @Sendable (Bool) -> Void, finito: @escaping @Sendable (URL?) -> Void) {}
    func fermaFilm() {}; func impostaFlash(_ b: Bool) {}; func torcia(_ b: Bool) {}
}
@MainActor struct AnteprimaOcchi: View { let sessione: AVCaptureSession; var body: some View { EmptyView() } }
@MainActor struct MirinoHUD: View { let agganciato: Bool; let scattando: Bool; var tinta: Color = .ciano; var body: some View { EmptyView() } }
@MainActor struct AnelloOcchi: View { let icona: String; let tinta: Color; var body: some View { EmptyView() } }
struct Trovato { enum Tipo { case persona, cosa }; var nome: String, tipo: Tipo, box: CGRect }
nonisolated final class Visore: @unchecked Sendable { func ritaglio(_ b: CGRect, lato: Int) -> Data? { nil }; func analizza(_ p: Int, frontale: Bool, fuoco: Double) {}; func imposta(attivo: Bool, olo: Bool, bersaglio: Int?) {} }
@MainActor final class StatoOcchi: ObservableObject { var olo = false, eti = false, schermo = CGSize.zero, conti: [(chiave: String, testo: String)] = []; let visore = Visore(); var obiettivo: Trovato?; func tocco(_ p: CGPoint) {}; func spento() {}; func aggiorna() {}; func aggancia() {}; func blocca() {}; func titolo(_ o: Trovato) -> String? { nil } }
@MainActor final class GuidaCondivisa: ObservableObject { static let condivisa = GuidaCondivisa(); var stato: Int? }
@MainActor struct RiconoscimentoHUD: View { @ObservedObject var stato: StatoOcchi; let manuale: Bool; let riservati: [CGRect]; let guida: Int?; var body: some View { EmptyView() } }
enum FaseCielo: Equatable { case spento, cerca, agganciato }
@MainActor final class CieloOcchi: ObservableObject { var acceso = false, foglio: String?, fase = FaseCielo.spento; func righe() -> [(chiave: String, testo: String)] { [] }; func accendi(schermo: CGSize, campo: Double) async -> Bool { true }; func altro(schermo: CGSize, campo: Double) async -> Bool { true }; func spegni() {}; func breve() -> String { "" }; func risposta(_ p: String) -> String { "" } }
@MainActor struct VistaCieloOcchi: View { @ObservedObject var cielo: CieloOcchi; let campo: () -> Double; let apriFoglio: () -> Void; var body: some View { EmptyView() } }
@MainActor struct FoglioVoloOcchi: View { @ObservedObject var cielo: CieloOcchi; let chiesto: String; let chiudi: () -> Void; var body: some View { EmptyView() } }
enum CervelloOcchi { enum Esito { case trovato(String, [Int]), persona, errore }; static func cerca(nome: String, cosa: String, immagine: Data?) async -> Esito { .errore } }
@MainActor struct FoglioWebOcchi: View { let nome: String; let cosa: String; let esito: CervelloOcchi.Esito?; var apri: (URL) -> Void = { _ in }; var manda: ((String) -> Void)? = nil; let chiudi: () -> Void; var body: some View { EmptyView() } }
nonisolated enum ModoRaggiX: String { case selfie, corpo }
@MainActor final class DatiPannelloRaggiX: ObservableObject { var aperto = false }
@MainActor final class StatoRaggiX: ObservableObject { var modo = ModoRaggiX.corpo, righe: [(chiave: String, testo: String)] = [], guasto = false; let pannello = DatiPannelloRaggiX(); func mostra(_ r: [(chiave: String, testo: String)]) {} }
@MainActor enum SupportoRaggiX { static var selfie = false, corpo = false, almenoUno = false }
@MainActor struct VistaRaggiX: View { let stato: StatoRaggiX; let modo: ModoRaggiX; let dati: DatiPannelloRaggiX; let cima: CGFloat; let fondo: CGFloat; var body: some View { EmptyView() } }
@MainActor struct PannelloRaggiX: View { @ObservedObject var stato: StatoRaggiX; @ObservedObject var dati: DatiPannelloRaggiX; let cambiaModo: (ModoRaggiX) -> Void; var body: some View { EmptyView() } }
@MainActor struct MiniaturaFoto: View { let apri: () -> Void; var body: some View { EmptyView() } }
@MainActor struct FlussoFoto: View { let conCamera: Bool; let inizio: Int?; let chiudi: () -> Void; var body: some View { EmptyView() } }
@MainActor final class FotoOcchi { static let condivise = FotoOcchi(); var inAttesa: [Int] = [] }
struct PaginaWeb: Identifiable { let url: URL; var id: String { "" } }
@MainActor struct BrowserInterno: View { let url: URL; var body: some View { EmptyView() } }
struct AperturaPagina { init(sezione: String, foto: UIImage? = nil, nomeFoto: String? = nil, didascalia: String? = nil, video: URL? = nil, secondiVideo: Int? = nil) {} }
@MainActor enum PaginaMarkX { static func apri(_ a: AperturaPagina) {} }
enum VideoSocial { static func comprimi(_ u: URL) async throws -> URL { u }; static func copertina(_ u: URL) async -> UIImage? { nil } }
@MainActor final class MiniSezioni { static let condivise = MiniSezioni(); var dallaTabAlta: Set<String> = []; static var chiedi: ((String) -> Void)?; static func tornaNellaTab(_ s: String) {}; struct Tasto: Equatable { let id: String, testo: String, frasi: [String] }; struct Dati: Equatable { let grande: String, piccole: [String], tasti: [Tasto] } }
enum Apertura { static let caricamento = 0.9 }
enum TestiCaricamento { static func di(_ s: String) -> String { s } }
@MainActor struct TestoCodice: View { let testo: String; var body: some View { EmptyView() } }
@MainActor struct TondoX: View { let tinta: Color; var body: some View { EmptyView() } }
@MainActor struct TastoOcchiStudio: View { var acceso = false; var stretto = false; let azione: () -> Void; var body: some View { EmptyView() } }
enum ComandoVocale { enum AzioneScheda { case occhiGiro, occhiGira, occhiZoomAvanti, occhiZoomIndietro, occhiZoomNormale, occhiVideo, occhiStop, occhiFlashSi, occhiFlashNo, occhiVideoFlash, altro } }
extension View {
    func schedaTab(_ s: String, _ d: MiniSezioni.Dati, tocco: @escaping (String) async -> String?) -> some View { self }
    func pausaDietro(ferma: @escaping () -> Void, riprendi: @escaping () -> Void) -> some View { self }
}
