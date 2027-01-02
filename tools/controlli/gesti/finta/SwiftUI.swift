// SwiftUI FINTA che REGISTRA: ogni tratto diventa JSON, e un lettore (canvas del browser) lo ridisegna. Serve a vedere il codice vero.
@_exported import Foundation
func n(_ v: Double) -> String { v.isFinite ? String(format: "%.4f", v) : "0" }
public struct Angle: Equatable, Sendable { public var radians: Double; public static func radians(_ r: Double) -> Angle { Angle(radians: r) }; public static func degrees(_ r: Double) -> Angle { Angle(radians: r * .pi / 180) }; public static let zero = Angle(radians: 0) }
public struct Color: Hashable, Sendable { public enum RGBColorSpace: Sendable { case sRGB, sRGBLinear, displayP3 }; var r = 0.0, g = 0.0, b = 0.0, a = 1.0
  public init(red: Double, green: Double, blue: Double) { r = red; g = green; b = blue }; public init(_ s: RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1) { r = red; g = green; b = blue; a = opacity }
  public func opacity(_ o: Double) -> Color { var c = self; c.a *= o; return c }; public static let black = Color(red: 0, green: 0, blue: 0), white = Color(red: 1, green: 1, blue: 1), clear = Color(.sRGB, red: 1, green: 1, blue: 1, opacity: 0)
  var js: String { "\"rgba(\(Int((max(0,min(1,r))*255).rounded())),\(Int((max(0,min(1,g))*255).rounded())),\(Int((max(0,min(1,b))*255).rounded())),\(n(max(0,min(1,a)))))\"" } }
public struct Gradient: Sendable { public struct Stop: Sendable { public var color: Color; public var location: CGFloat; public init(color: Color, location: CGFloat) { self.color = color; self.location = location } }; var s: [Stop]; public init(stops: [Stop]) { s = stops }; public init(colors: [Color]) { s = colors.enumerated().map { Stop(color: $1, location: Double($0) / Double(max(1, colors.count - 1))) } }
  var js: String { "[" + s.map { "[\(n(max(0,min(1,$0.location)))),\($0.color.js)]" }.joined(separator: ",") + "]" } }
public enum CGLineCap: String, Sendable { case butt, round, square }
public enum CGLineJoin: String, Sendable { case miter, round, bevel }
public struct StrokeStyle: Sendable { var w: CGFloat, c: CGLineCap, j: CGLineJoin; var d: [CGFloat], fase: CGFloat; public var lineWidth: CGFloat { get { w } set { w = newValue } }; public init(lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, miterLimit: CGFloat = 10, dash: [CGFloat] = [], dashPhase: CGFloat = 0) { w = lineWidth; c = lineCap; j = lineJoin; d = dash; fase = dashPhase } }
public struct FillStyle: Sendable { var eo: Bool; public init(eoFill: Bool = false, antialiased: Bool = true) { eo = eoFill } }
public struct Path: Equatable, Sendable { var v: [String] = []; public var isEmpty: Bool { v.isEmpty }; public init() {}
  public init(_ r: CGRect) { addRect(r) }; public init(ellipseIn r: CGRect) { addEllipse(in: r) }; public init(roundedRect r: CGRect, cornerRadius q: CGFloat) { v.append("[\"Q\",\(n(r.minX)),\(n(r.minY)),\(n(r.width)),\(n(r.height)),\(n(q))]") }
  public mutating func move(to p: CGPoint) { v.append("[\"M\",\(n(p.x)),\(n(p.y))]") }; public mutating func addLine(to p: CGPoint) { v.append("[\"L\",\(n(p.x)),\(n(p.y))]") }
  public mutating func addCurve(to p: CGPoint, control1 a: CGPoint, control2 b: CGPoint) { v.append("[\"C\",\(n(a.x)),\(n(a.y)),\(n(b.x)),\(n(b.y)),\(n(p.x)),\(n(p.y))]") }; public mutating func addQuadCurve(to p: CGPoint, control a: CGPoint) { v.append("[\"U\",\(n(a.x)),\(n(a.y)),\(n(p.x)),\(n(p.y))]") }
  public mutating func closeSubpath() { v.append("[\"Z\"]") }; public mutating func addRect(_ r: CGRect) { v.append("[\"R\",\(n(r.minX)),\(n(r.minY)),\(n(r.width)),\(n(r.height))]") }; public mutating func addEllipse(in r: CGRect) { v.append("[\"E\",\(n(r.midX)),\(n(r.midY)),\(n(r.width/2)),\(n(r.height/2))]") }
  public mutating func addArc(center c: CGPoint, radius: CGFloat, startAngle a: Angle, endAngle b: Angle, clockwise: Bool) { v.append("[\"A\",\(n(c.x)),\(n(c.y)),\(n(radius)),\(n(a.radians)),\(n(b.radians)),\(clockwise)]") }; public mutating func addPath(_ p: Path) { v += p.v }; public mutating func addLines(_ l: [CGPoint]) { for (i, p) in l.enumerated() { if i == 0 { move(to: p) } else { addLine(to: p) } } }
  var js: String { "[" + v.joined(separator: ",") + "]" } }
public struct Font: Hashable, Sendable { public enum Weight: Int, Sendable { case light = 300, regular = 400, medium = 500, semibold = 600, bold = 700, heavy = 800 }; public enum Design: Sendable { case monospaced, `default` }; var s: CGFloat = 12, w = 400; public static func system(size: CGFloat, weight: Weight? = nil, design: Design? = nil) -> Font { Font(s: size, w: weight?.rawValue ?? 400) } }
public struct Text: Sendable, View { public var body: Never { return fatalError() } ; var t: String, f = Font(), k: CGFloat = 0, c = Color.white; public init<S: StringProtocol>(_ s: S) { t = String(s) }; public func font(_ q: Font?) -> Text { var s = self; if let q { s.f = q }; return s }; public func tracking(_ q: CGFloat) -> Text { var s = self; s.k = q; return s }; public func foregroundStyle(_ q: Color) -> Text { var s = self; s.c = q; return s }
  var js: String { let t2 = t.replacingOccurrences(of: "\"", with: "'"); return "\"\(t2)\",\(n(f.s)),\(f.w),\(n(k)),\(c.js)" } }
public final class CGImage: @unchecked Sendable { let ops: [String]; let w: CGFloat, h: CGFloat; public var width: Int { Int(w) }; public var height: Int { Int(h) }; public func cropping(to r: CGRect) -> CGImage? { self }; public init(_ w: CGFloat, _ h: CGFloat, _ d: (GraphicsContext) -> Void) { let r = Registro(); d(GraphicsContext(r)); ops = r.v; self.w = w; self.h = h } }
public struct Image: Sendable, View { public var body: Never { return fatalError() } ; public init(systemName: String) { i = CGImage(1,1){_ in} }; let i: CGImage; public init(decorative: CGImage, scale: CGFloat) { i = decorative } }
public struct UnitPoint: Sendable { public static let center = UnitPoint() }
public final class Registro { public var v: [String] = []; public init() {}; public var js: String { "[" + v.joined(separator: ",\n") + "]" } }
public struct GraphicsContext { let reg: Registro; public init(_ r: Registro) { reg = r }
  public struct BlendMode: Sendable { let n: String; public static let normal = BlendMode(n: "source-over"), destinationOut = BlendMode(n: "destination-out"), destinationOver = BlendMode(n: "destination-over"), sourceAtop = BlendMode(n: "source-atop"), destinationIn = BlendMode(n: "destination-in"), plusLighter = BlendMode(n: "lighter") }
  public struct GradientOptions: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue } }
  public struct Shading: Sendable { var js: String; public static func color(_ c: Color) -> Shading { Shading(js: c.js) }
    public static func linearGradient(_ g: Gradient, startPoint a: CGPoint, endPoint b: CGPoint, options: GradientOptions = []) -> Shading { Shading(js: "{\"l\":[\(n(a.x)),\(n(a.y)),\(n(b.x)),\(n(b.y))],\"s\":\(g.js)}") }
    public static func radialGradient(_ g: Gradient, center c: CGPoint, startRadius a: CGFloat, endRadius b: CGFloat, options: GradientOptions = []) -> Shading { Shading(js: "{\"r\":[\(n(c.x)),\(n(c.y)),\(n(a)),\(n(b))],\"s\":\(g.js)}") }
    public static func conicGradient(_ g: Gradient, center c: CGPoint, angle: Angle = Angle.zero, options: GradientOptions = []) -> Shading { Shading(js: "{\"c\":[\(n(angle.radians)),\(n(c.x)),\(n(c.y))],\"s\":\(g.js)}") } }
  public struct Filter: Sendable { var js: String; public static func shadow(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0, blendMode: BlendMode = .normal, options: ShadowOptions = ShadowOptions()) -> Filter { Filter(js: "[\(color.js),\(n(radius))]") } }
  public struct ShadowOptions: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue } }
  public struct FilterOptions: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue } }
  public struct ClipOptions: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue } }
  public struct ResolvedText { let t: Text; public var shading = Shading(js: ""); public func measure(in: CGSize) -> CGSize { CGSize(width: CGFloat(t.t.count) * (t.f.s * 0.6 + t.k), height: t.f.s * 1.2) } }
  public struct ResolvedImage { let i: CGImage; public var size: CGSize { CGSize(width: i.w, height: i.h) }; public var shading: Shading? }
  public var opacity: Double = 1; public var blendMode: BlendMode = .normal; var m = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0); var ombre: [String] = [], tagli: [String] = []
  var mj: String { "[\(n(m.0)),\(n(m.1)),\(n(m.2)),\(n(m.3)),\(n(m.4)),\(n(m.5))]" }
  var stato: String { "\"m\":\(mj),\"o\":\(n(max(0,min(1,opacity)))),\"b\":\"\(blendMode.n)\",\"w\":[\(ombre.joined(separator: ","))],\"t\":[\(tagli.joined(separator: ","))]" }
  public mutating func translateBy(x: CGFloat, y: CGFloat) { m.4 += m.0 * x + m.2 * y; m.5 += m.1 * x + m.3 * y }
  public mutating func scaleBy(x: CGFloat, y: CGFloat) { m.0 *= x; m.1 *= x; m.2 *= y; m.3 *= y }
  public mutating func rotate(by a: Angle) { let c = cos(a.radians), s = sin(a.radians); m = (m.0 * c + m.2 * s, m.1 * c + m.3 * s, m.2 * c - m.0 * s, m.3 * c - m.1 * s, m.4, m.5) }
  public mutating func clip(to p: Path, style: FillStyle = FillStyle(), options: ClipOptions = ClipOptions()) { tagli.append("{\"p\":\(p.js),\"e\":\(style.eo),\"m\":\(mj)}") }
  public mutating func addFilter(_ f: Filter, options: FilterOptions = FilterOptions()) { ombre.append(f.js) }
  public func fill(_ p: Path, with s: Shading, style: FillStyle = FillStyle()) { reg.v.append("{\"k\":\"f\",\(stato),\"p\":\(p.js),\"s\":\(s.js),\"e\":\(style.eo)}") }
  public func stroke(_ p: Path, with s: Shading, style: StrokeStyle) { reg.v.append("{\"k\":\"s\",\(stato),\"p\":\(p.js),\"s\":\(s.js),\"lw\":\(n(style.w)),\"lc\":\"\(style.c.rawValue)\",\"lj\":\"\(style.j.rawValue)\",\"da\":[\(style.d.map { n($0) }.joined(separator: ","))],\"df\":\(n(style.fase.truncatingRemainder(dividingBy: max(0.001, style.d.reduce(0, +)))))}") }
  public func stroke(_ p: Path, with s: Shading, lineWidth: CGFloat = 1) { stroke(p, with: s, style: StrokeStyle(lineWidth: lineWidth)) }
  public func drawLayer(content: (inout GraphicsContext) throws -> Void) rethrows { let r = Registro(); var g = GraphicsContext(r); g.m = m; try content(&g); reg.v.append("{\"k\":\"y\",\(stato),\"v\":\(r.js)}") }
  public func resolve(_ t: Text) -> ResolvedText { ResolvedText(t: t) }; public func resolve(_ i: Image) -> ResolvedImage { ResolvedImage(i: i.i) }
  public func draw(_ t: Text, at p: CGPoint, anchor: UnitPoint = .center) { reg.v.append("{\"k\":\"x\",\(stato),\"x\":\(n(p.x)),\"y\":\(n(p.y)),\"q\":[\(t.js)]}") }
  public func draw(_ t: ResolvedText, at p: CGPoint, anchor: UnitPoint = .center) { draw(t.t, at: p) }
  public func draw(_ i: ResolvedImage, in r: CGRect, style: FillStyle = FillStyle()) { reg.v.append("{\"k\":\"i\",\(stato),\"r\":[\(n(r.minX)),\(n(r.minY)),\(n(r.width)),\(n(r.height))],\"d\":[\(n(i.i.w)),\(n(i.i.h))],\"v\":[\(i.i.ops.joined(separator: ","))]}") }
  public func draw(_ i: Image, in r: CGRect, style: FillStyle = FillStyle()) { draw(resolve(i), in: r) } }

@MainActor @preconcurrency public protocol View { associatedtype Body: View; @ViewBuilder var body: Body { get } }
extension Never: View { public var body: Never { return fatalError() } }

@resultBuilder public struct ViewBuilder { public static func buildBlock() -> EmptyView { EmptyView() }; public static func buildExpression<V: View>(_ v: V) -> V { v }; public static func buildBlock<each V: View>(_ v: repeat each V) -> TupleView<(repeat each V)> { TupleView() }; public static func buildEither<A: View, B: View>(first: A) -> Cond<A, B> { Cond() }; public static func buildEither<A: View, B: View>(second: B) -> Cond<A, B> { Cond() }; public static func buildIf<V: View>(_ v: V?) -> V? { v } }
extension Optional: View where Wrapped: View { public typealias Body = Never; public var body: Never { return fatalError() } }
public struct TupleView<T>: View { public var body: Never { return fatalError() } ;  }
public struct Cond<A: View, B: View>: View { public var body: Never { return fatalError() } ;  }
public struct EmptyView: View { public var body: Never { return fatalError() } ; public init() {};  }
public struct M<V>: View { public var body: Never { return fatalError() } ;  }
public struct Group<C: View>: View { public var body: Never { return fatalError() } ; public init(@ViewBuilder content: () -> C) {};  }
public struct ZStack<C: View>: View { public var body: Never { return fatalError() } ; public init(alignment: Alignment = .center, @ViewBuilder content: () -> C) {};  }
public struct VStack<C: View>: View { public var body: Never { return fatalError() } ; public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {};  }
public struct HStack<C: View>: View { public var body: Never { return fatalError() } ; public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {};  }
public struct Alignment: Sendable { public static let center = Alignment(), top = Alignment(), leading = Alignment(), topLeading = Alignment(), topTrailing = Alignment(), bottom = Alignment() }
public struct HorizontalAlignment: Sendable { public static let center = HorizontalAlignment(), leading = HorizontalAlignment(), trailing = HorizontalAlignment() }
public struct VerticalAlignment: Sendable { public static let center = VerticalAlignment(), top = VerticalAlignment(), bottom = VerticalAlignment() }
public struct Canvas: View { public var body: Never { return fatalError() } ; public init(rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) {};  }
public struct Button<L: View>: View { public var body: Never { return fatalError() } ; public init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> L) {};  }
public protocol ButtonStyle {}
public protocol Shape: View {}
public struct Circle: Shape { public init() {}
 public var body: Never { return fatalError() } }
public struct Rectangle: Shape { public init() {}
 public var body: Never { return fatalError() } }
public struct Animation: Sendable { public static func easeInOut(duration: Double) -> Animation { Animation() }; public static func easeOut(duration: Double) -> Animation { Animation() } }
public struct SymbolRenderingMode: Sendable { public static let monochrome = SymbolRenderingMode() }
@MainActor public final class ImageRenderer<C: View> { public init(content: C) {}; public var scale: CGFloat = 1; public var cgImage: CGImage? { nil } }
@MainActor @preconcurrency public protocol ViewModifier { associatedtype Body: View; typealias Content = M<Self>; @ViewBuilder func body(content: Content) -> Body }
public extension View {
  func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View { M<Self>() }
  func opacity(_ o: Double) -> some View { M<Self>() }; func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View { M<Self>() }; func position(x: CGFloat = 0, y: CGFloat = 0) -> some View { M<Self>() }
  func allowsHitTesting(_ b: Bool) -> some View { M<Self>() }; func accessibilityHidden(_ b: Bool) -> some View { M<Self>() }; func accessibilityLabel<S: StringProtocol>(_ s: S) -> some View { M<Self>() }
  func buttonStyle<S: ButtonStyle>(_ s: S) -> some View { M<Self>() }; func animation<V: Equatable>(_ a: Animation?, value: V) -> some View { M<Self>() }; func contentShape<S: Shape>(_ s: S) -> some View { M<Self>() }
  func font(_ f: Font?) -> some View { M<Self>() }; func symbolRenderingMode(_ m: SymbolRenderingMode?) -> some View { M<Self>() }; func foregroundStyle(_ c: Color) -> some View { M<Self>() }; func modifier<X: ViewModifier>(_ m: X) -> some View { M<Self>() }
}
@MainActor @propertyWrapper public struct ObservedObject<T: AnyObject> { public var wrappedValue: T; public init(wrappedValue: T) { self.wrappedValue = wrappedValue } }
@MainActor @propertyWrapper public struct State<T> { public var wrappedValue: T { get { fatalError() } nonmutating set {} }; public init(wrappedValue: T) {} }
