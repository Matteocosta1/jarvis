import Foundation
typealias CFTimeInterval = Double
nonisolated(unsafe) var OROLOGIO: Double = 1000
func CACurrentMediaTime() -> Double { OROLOGIO }
struct CAFrameRateRange { init(minimum: Float, maximum: Float, preferred: Float?) {} }
@MainActor protocol Battibile: AnyObject { func batte(_ s: String, _ l: CADisplayLink) }
@MainActor final class CADisplayLink {
  static var vivi: [CADisplayLink] = []
  let chi: AnyObject, sel: String; var targetTimestamp: Double = 0, timestamp: Double = 0
  var preferredFrameRateRange = CAFrameRateRange(minimum: 0, maximum: 0, preferred: 0)
  init(target: AnyObject, selector: String) { chi = target; sel = selector }
  func add(to: RunLoop, forMode: RunLoop.Mode) { CADisplayLink.vivi.append(self) }
  func invalidate() { CADisplayLink.vivi.removeAll { $0 === self } }
}
protocol ObservableObject: AnyObject {}
@propertyWrapper struct Published<T> { var wrappedValue: T; init(wrappedValue: T) { self.wrappedValue = wrappedValue } }
func CGColorSpaceCreateDeviceRGB() -> Int { 0 }
enum CGImageAlphaInfo: UInt32 { case premultipliedLast, premultipliedFirst }
struct CGBitmapInfo { let rawValue: UInt32; static let byteOrder32Little = CGBitmapInfo(rawValue: 8192) }
extension CGImage { var colorSpace: Int? { nil } }
enum CGInterpolationQuality { case high }
class CGContext { init?(data: UnsafeMutableRawPointer?, width: Int, height: Int, bitsPerComponent: Int, bytesPerRow: Int, space: Int, bitmapInfo: UInt32) {}; var interpolationQuality = CGInterpolationQuality.high; func draw(_ c: CGImage, in: CGRect) {}; func makeImage() -> CGImage? { nil } }
struct UIColor { static let clear = UIColor() }
@MainActor class UIView { var bounds = CGRect(x: 0, y: 0, width: 393, height: 852); var superview: UIView?; func convert(_ p: CGPoint, from: UIView?) -> CGPoint { CGPoint(x: p.x - origine.x, y: p.y - origine.y) }
  var origine = CGPoint.zero, isMultipleTouchEnabled = true, isAccessibilityElement = false, backgroundColor: UIColor?; init() {}; init(frame: CGRect) {}; required init?(coder: NSCoder) {}     // 2 gen 2027: una vista vera che riceve il dito (il rullo)
  func addGestureRecognizer(_ g: UIGestureRecognizer) { g.view = self }; func point(inside p: CGPoint, with event: UIEvent?) -> Bool { bounds.contains(p) }
  func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {}; func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {}; func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {}; func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {} }
struct ContestoVista {}
@MainActor protocol UIViewRepresentable { associatedtype Vista; typealias Context = ContestoVista; func makeUIView(context: Context) -> Vista; func updateUIView(_ v: Vista, context: Context) }
@MainActor class UIScrollView: UIView { var contentSize = CGSize.zero }
struct ContestoGesto { struct Convertitore { var localLocation = CGPoint.zero }; var converter = Convertitore() }
@MainActor protocol UIGestureRecognizerRepresentable { associatedtype Tipo; typealias Context = ContestoGesto; func makeUIGestureRecognizer(context: Context) -> Tipo }
protocol Gesture {}                                                            // 1 gen: `TrascinaDiLato` li aggancia, qui basta che si legga
extension View { func gesture<R: UIGestureRecognizerRepresentable>(_ r: R) -> some View { EmptyView() }; func simultaneousGesture<G: Gesture>(_ g: G) -> some View { EmptyView() } }
@MainActor class UIViewController { var presentedViewController: UIViewController? }
@MainActor final class UIWindow: UIView { var rootViewController: UIViewController? = UIViewController(); var gesti: [UIGestureRecognizer] = []
  override func addGestureRecognizer(_ g: UIGestureRecognizer) { g.view = self; gesti.append(g) } }
@MainActor final class UITouch { var p: CGPoint; var view: UIView?; init(_ p: CGPoint) { self.p = p }; func location(in v: UIView?) -> CGPoint { v?.convert(p, from: nil) ?? p }; var timestamp: Double { OROLOGIO } }
extension UITouch: @preconcurrency Hashable { static func == (a: UITouch, b: UITouch) -> Bool { a === b }; func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) } }
class UIEvent {}
@MainActor protocol UIGestureRecognizerDelegate: AnyObject {
  func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive tocco: UITouch) -> Bool
  func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool }
extension UIGestureRecognizerDelegate { func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive tocco: UITouch) -> Bool { true }; func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { true } }
@MainActor class UIGestureRecognizer { enum State { case possible, began, changed, ended, cancelled, failed }
  let bersaglio: AnyObject?, azione: String
  init(target: AnyObject?, action: String?) { bersaglio = target; azione = action ?? "" }
  var isEnabled = true, cancelsTouchesInView = true, delaysTouchesBegan = false, delaysTouchesEnded = true; weak var delegate: UIGestureRecognizerDelegate?; var view: UIView?
  var state = State.possible; var allowedTouchTypes: [NSNumber] = []
  var tocchi: [UITouch] = []; var numberOfTouches: Int { tocchi.count }
  var fine = CGPoint.zero                                                                       // l'ultimo punto, dopo che il dito si è alzato
  func location(in: UIView?) -> CGPoint { tocchi.isEmpty ? fine : CGPoint(x: tocchi.map(\.p.x).reduce(0, +) / CGFloat(tocchi.count), y: tocchi.map(\.p.y).reduce(0, +) / CGFloat(tocchi.count)) }
  func location(ofTouch i: Int, in: UIView?) -> CGPoint { tocchi[i].p }
  func touchesBegan(_ t: Set<UITouch>, with e: UIEvent) {}; func touchesMoved(_ t: Set<UITouch>, with e: UIEvent) {}; func touchesEnded(_ t: Set<UITouch>, with e: UIEvent) {}; func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent) {}; func reset() {}
  func manda() {} }
struct UIScrollTypeMask { static let continuous = UIScrollTypeMask() }
class UIHoverGestureRecognizer: UIGestureRecognizer {}; class UITapGestureRecognizer: UIGestureRecognizer {}; class UILongPressGestureRecognizer: UIGestureRecognizer {}
@MainActor class UIPanGestureRecognizer: UIGestureRecognizer { var maximumNumberOfTouches = 99, minimumNumberOfTouches = 1; var allowedScrollTypesMask = UIScrollTypeMask(); var da = CGPoint.zero, tr = CGPoint.zero, vel = CGPoint.zero
  func translation(in: UIView?) -> CGPoint { tr }; func velocity(in: UIView?) -> CGPoint { vel }
  override func manda() { (bersaglio as? GestoFascia)?.scorre(self); (bersaglio as? GestoLatiSezioni)?.scorre(self) } }
@MainActor class UIPinchGestureRecognizer: UIGestureRecognizer { var scale: CGFloat = 1; var d0: CGFloat = 0
  override func manda() { if let p = bersaglio as? PizzicoAlta { p.segue(self) } } }
@MainActor class UIImpactFeedbackGenerator { enum Style { case soft, rigid, light, medium }; init(style: Style) {}; func impactOccurred(intensity: CGFloat = 1) {}; func prepare() {} }
extension CGPoint { static func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) } }
