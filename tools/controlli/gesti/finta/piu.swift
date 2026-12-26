import Foundation
import SwiftUI
import UIKit
import QuartzCore
import Combine
typealias CFTimeInterval = Double
extension Alignment { static var bottomLeading: Alignment { .center }; static var trailing: Alignment { .center }; static var bottomTrailing: Alignment { .center } }
extension UnitPoint { static var top: UnitPoint { .center }; static var bottom: UnitPoint { .center }; static var leading: UnitPoint { .center }; static var trailing: UnitPoint { .center }; init(x: CGFloat, y: CGFloat) { self = .center } }
struct CoordinateSpaceProxy { static var global: CoordinateSpaceProxy { .init() } }
struct GeometryProxy { var size: CGSize; func frame(in: CoordinateSpaceProxy) -> CGRect { .zero } }
struct GeometryReader<C: View>: View { init(@ViewBuilder content: @escaping (GeometryProxy) -> C) {}; var body: some View { EmptyView() } }
struct Spacer: View { init(minLength: CGFloat? = nil) {}; var body: some View { EmptyView() } }
enum Axis { struct Set { static var horizontal: Set { .init() }; static var vertical: Set { .init() } } }
struct ViewThatFits<C: View>: View { init(in: Axis.Set, @ViewBuilder content: () -> C) {}; var body: some View { EmptyView() } }
struct LinearGradient: View { init(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint) {}; init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) {}; var body: some View { EmptyView() } }
struct RadialGradient: View { init(colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {}; var body: some View { EmptyView() } }
struct ForEach<D: RandomAccessCollection, I: Hashable, C: View>: View { init(_ d: D, id: KeyPath<D.Element, I>, @ViewBuilder content: @escaping (D.Element) -> C) {}; var body: some View { EmptyView() } }
struct PlainButtonStyle: ButtonStyle {}
extension ButtonStyle where Self == PlainButtonStyle { static var plain: PlainButtonStyle { .init() } }
protocol InsettableShape: Shape {}
extension Rectangle: InsettableShape {}
extension Color: View { public var body: some View { EmptyView() } }
struct RoundedRectangle: InsettableShape { init(cornerRadius: CGFloat) {}; var body: some View { EmptyView() } }
struct FormaLibera: InsettableShape { func path(in: CGRect) -> Path { Path() }; var body: some View { EmptyView() } }
extension Shape { var body: some View { EmptyView() }; func fill(_ c: Color) -> some View { EmptyView() }; func stroke(_ c: Color, style: StrokeStyle) -> some View { EmptyView() }; func stroke(_ c: Color, lineWidth: CGFloat = 1) -> some View { EmptyView() } }
extension InsettableShape { func strokeBorder(_ c: Color, lineWidth: CGFloat = 1) -> some View { EmptyView() } }
extension Animation { static func timingCurve(_ a: Double, _ b: Double, _ c: Double, _ d: Double, duration: Double) -> Animation { .easeOut(duration: duration) }; static func linear(duration: Double) -> Animation { .easeOut(duration: duration) }; static func spring(response: Double, dampingFraction: Double) -> Animation { .easeOut(duration: response) }; func repeatForever(autoreverses: Bool) -> Animation { self } }
func withAnimation<R>(_ a: Animation?, _ f: () throws -> R) rethrows -> R { try f() }
struct TextTM { static var head: TextTM { .init() } }
extension View {
  func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { EmptyView() }
  func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { EmptyView() }
  func mask<V: View>(_ v: V) -> some View { EmptyView() }
  func clipped() -> some View { EmptyView() }; func fixedSize() -> some View { EmptyView() }; func fixedSize(horizontal: Bool, vertical: Bool) -> some View { EmptyView() }
  func ignoresSafeArea() -> some View { EmptyView() }; func lineLimit(_ n: Int?) -> some View { EmptyView() }; func truncationMode(_ m: TextTM) -> some View { EmptyView() }
  func frame(minWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View { EmptyView() }
  func onChange<V: Equatable>(of: V, initial: Bool = false, _ f: @escaping (V, V) -> Void) -> some View { EmptyView() }
  func onAppear(perform: (() -> Void)? = nil) -> some View { EmptyView() }; func onDisappear(perform: (() -> Void)? = nil) -> some View { EmptyView() }
  func onGeometryChange<T: Equatable>(for: T.Type, of: @escaping (GeometryProxy) -> T, action: @escaping (T) -> Void) -> some View { EmptyView() }
  func scaleEffect(_ s: CGFloat, anchor: UnitPoint = .center) -> some View { EmptyView() }; func zIndex(_ z: Double) -> some View { EmptyView() }
  func shadow(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View { EmptyView() }
  func padding(_ e: Lati, _ v: CGFloat? = nil) -> some View { EmptyView() }; func padding(_ v: CGFloat) -> some View { EmptyView() }
}
struct Lati: OptionSet { let rawValue: Int; static let horizontal = Lati(rawValue: 1), vertical = Lati(rawValue: 2), top = Lati(rawValue: 4) }
@MainActor @propertyWrapper struct StateObject<T: AnyObject> { var wrappedValue: T; init(wrappedValue: @autoclosure @escaping () -> T) { self.wrappedValue = wrappedValue() } }
struct EnvironmentValues { var jarvisCoperto = false }
@MainActor @propertyWrapper struct Environment<T> { var wrappedValue: T { fatalError() }; init(_ k: KeyPath<EnvironmentValues, T>) {} }
enum Fase { case attesa, ascolto, elaboro, parlo }
enum CaloreVetro { static func fondo(_ v: Double) -> Color { .black } }
struct LuceOlografica<Forma: InsettableShape>: View { let forma: Forma; var forza: Double = 1; var conBordo = true; var body: some View { EmptyView() } }
extension LuceOlografica where Forma == Rectangle { init(forza: Double = 1) { self.init(forma: Rectangle(), forza: forza) } }
enum TintaTab { static let chiaro = Color.white; static var vetroPiccola: Double { 0.5 } }
enum Olo { static let azzurro = Color.white }
extension Color { static let ciano = Color.white; static let tenue = Color.white; static let orange = Color.white }
struct GlifoSezione: View { let icona: String; let lato: CGFloat; var body: some View { EmptyView() } }
extension Suoni { static func errore() {}; static func clickDock() {}; static func clickDockSopra() {} }
enum GestoFascia { static func versoUnaTab(da: CGPoint, _ dx: CGFloat, _ dy: CGFloat) -> Bool { false } }
final class Fotogrammi { static let condiviso = Fotogrammi(); func palco(_ m: String?) {} }
@MainActor final class FotoOcchi { static let condivise = FotoOcchi(); var dallaChat: Int? }
@MainActor final class MiniSezioni { static let condivise = MiniSezioni(); var lettura: Int? }
@MainActor final class UIApplication { enum State { case active, inactive, background }; static let shared = UIApplication(); var applicationState = State.active }
extension UIView { func isDescendant(of v: UIView) -> Bool { true } }
extension UIViewController { var view: UIView? { nil } }
extension UITouch { var view: UIView? { nil } }
extension Animation { static func easeIn(duration: Double) -> Animation { .easeOut(duration: duration) } }
extension Rectangle { func inset(by: CGFloat) -> Rectangle { self } }
