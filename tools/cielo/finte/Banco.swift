import SwiftUI
import UIKit
import Combine
// quello che le prove del robot (ProveCielo.swift) usano del banco e dell'app, con le stesse firme
@MainActor final class NavigaSezioni { enum Modo { case normale, sfoglio }; enum Chiesta: Equatable { case sfoglio, aggancio, porta(UUID), esci }; var modo = Modo.normale; var chiesta: Chiesta? }
@MainActor final class Jarvis { enum Fase { case attesa, parla }; var fase = Fase.attesa; func interrompi() {}; func comandoScritto(_ t: String) -> Bool { true } }
struct GanciTocco { let naviga: NavigaSezioni; let pila: PilaSezioni; let jarvis: Jarvis; let chiudiSezioni: () -> Void }
enum Reparto { case meteo, occhi }
@MainActor final class RegistaTocco: NSObject {
    static let condiviso = RegistaTocco()
    static let acceso = false
    static let cartella = URL(fileURLWithPath: "/tmp/tocco")
    var ganci: GanciTocco?
    private(set) var robotMuto = false
    typealias Punto = (t: Double, x: Double, y: Double)
    func segna(_ tipo: String, _ testo: String, _ t: Double = CACurrentMediaTime()) {}
    func esito(_ prova: String, _ v: [String: Any]) {}
    @discardableResult func comanda(_ corpo: [String: Any], attesa: Double = 15) async -> Bool { true }
    @discardableResult func dita(_ v: [[Punto]]) async -> Bool { true }
    static func strada(_ a: CGPoint, _ b: CGPoint, durata: Double, da: Double = 0, fermo: (Double, Double) = (0.02, 0.02)) -> [Punto] { [] }
    @discardableResult func tocco(_ p: CGPoint, scivola d: CGPoint = .zero, durata: Double = 0.06) async -> Bool { true }
    func dormi(_ s: Double) async {}
    func pizzico(_ c: CGPoint, da d0: Double, a d1: Double, durata: Double, angolo: Double = 0.7, dopo: Double = 0, scivola: Double = 0) async {}
    func apri(_ r: Reparto, attesa: Double = 1.2) async {}
    func listaIn(_ r: CGRect) -> UIScrollView? { nil }
    static func quadro(_ r: CGRect) -> [Double] { [] }
    static var misureCielo: [(dt: Double, atteso: Double, lavoro: Double, svelto: Bool)] = []
}
@MainActor class UIScrollView: UIView { var isDecelerating: Bool { false }; var isDragging: Bool { false }; var isTracking: Bool { false }; var contentOffset = CGPoint.zero; var contentSize = CGSize.zero; func setContentOffset(_ p: CGPoint, animated: Bool) {} }
extension UIView { func convert(_ p: CGPoint, to v: UIView?) -> CGPoint { p } }
