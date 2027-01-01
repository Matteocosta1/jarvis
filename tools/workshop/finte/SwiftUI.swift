// Finta di SwiftUI: solo le firme (come nell'interfaccia di Apple), per controllare i tipi su Linux. Non disegna niente.
@_exported import UIKit
@_exported import Combine

@MainActor @preconcurrency public protocol View { associatedtype Body: View; @ViewBuilder @MainActor @preconcurrency var body: Self.Body { get } }
extension Never: View { public var body: Never { fatalError() } }
public struct Vuota: View { nonisolated public init() {}; public var body: Never { fatalError() } }
public struct EmptyView: View { nonisolated public init() {}; public var body: Never { fatalError() } }
public struct AnyView: View { nonisolated public init<V: View>(_ v: V) {}; public var body: Never { fatalError() } }
public struct TupleView<T>: View { public var value: T; nonisolated public init(_ v: T) { value = v }; public var body: Never { fatalError() } }
public struct Forse<A: View, B: View>: View { nonisolated init() {}; public var body: Never { fatalError() } }
extension Optional: View where Wrapped: View { public var body: Never { fatalError() } }
@resultBuilder public struct ViewBuilder {
    public static func buildExpression<C: View>(_ c: C) -> C { c }
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<C: View>(_ c: C) -> C { c }
    public static func buildBlock<each C: View>(_ c: repeat each C) -> TupleView<(repeat each C)> { TupleView((repeat each c)) }
    public static func buildIf<C: View>(_ c: C?) -> C? { c }
    public static func buildEither<A: View, B: View>(first: A) -> Forse<A, B> { Forse() }
    public static func buildEither<A: View, B: View>(second: B) -> Forse<A, B> { Forse() }
    public static func buildLimitedAvailability<C: View>(_ c: C) -> AnyView { AnyView(c) }
}
@MainActor @preconcurrency public protocol ViewModifier { associatedtype Body: View; typealias Content = _ViewModifier_Content<Self>; @ViewBuilder @MainActor @preconcurrency func body(content: Content) -> Body }
public struct _ViewModifier_Content<M: ViewModifier>: View { public var body: Never { fatalError() } }

// colori e stili
public protocol ShapeStyle: Sendable {}
public struct Color: ShapeStyle, View, Hashable, Sendable {
    public enum RGBColorSpace: Sendable { case sRGB, sRGBLinear, displayP3 }
    nonisolated public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {}
    nonisolated public init(_ s: RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1) {}
    nonisolated public init(_ s: RGBColorSpace = .sRGB, white: Double, opacity: Double = 1) {}
    nonisolated public init(uiColor: UIColor) {}
    nonisolated public init(hue: Double, saturation: Double, brightness: Double, opacity: Double = 1) {}
    nonisolated public static let white = Color(white: 1), black = Color(white: 0), clear = Color(white: 0), red = Color(white: 0), orange = Color(white: 0), yellow = Color(white: 0), green = Color(white: 0), blue = Color(white: 0), gray = Color(white: 0), secondary = Color(white: 0), primary = Color(white: 0), pink = Color(white: 0), cyan = Color(white: 0), mint = Color(white: 0)
    nonisolated public func opacity(_ o: Double) -> Color { self }
    public var body: Never { fatalError() }
}
extension ShapeStyle where Self == Color {
    public static var white: Color { Color(white: 1) }; public static var black: Color { Color(white: 0) }; public static var clear: Color { Color(white: 0) }; public static var red: Color { Color(white: 0) }
    public static var orange: Color { Color(white: 0) }; public static var yellow: Color { Color(white: 0) }; public static var green: Color { Color(white: 0) }; public static var blue: Color { Color(white: 0) }; public static var gray: Color { Color(white: 0) }; public static var cyan: Color { Color(white: 0) }
}
public struct HierarchicalShapeStyle: ShapeStyle {}
extension ShapeStyle where Self == HierarchicalShapeStyle { public static var primary: HierarchicalShapeStyle { .init() }; public static var secondary: HierarchicalShapeStyle { .init() }; public static var tertiary: HierarchicalShapeStyle { .init() } }
public struct ForegroundStyle: ShapeStyle { public init() {} }
extension ShapeStyle where Self == ForegroundStyle { public static var foreground: ForegroundStyle { .init() } }
public struct Material: ShapeStyle { public static let ultraThinMaterial = Material(), thinMaterial = Material(), regularMaterial = Material() }
extension ShapeStyle where Self == Material { public static var ultraThinMaterial: Material { .init() } }
public struct AnyShapeStyle: ShapeStyle { public init<S: ShapeStyle>(_ s: S) {} }
public struct UnitPoint: Hashable, Sendable { public var x: CGFloat, y: CGFloat; public init(x: CGFloat, y: CGFloat) { self.x = x; self.y = y }; public init() { x = 0; y = 0 }
    public static let zero = UnitPoint(), top = UnitPoint(), center = UnitPoint(), leading = UnitPoint(), trailing = UnitPoint(), bottom = UnitPoint(), topLeading = UnitPoint(), topTrailing = UnitPoint(), bottomLeading = UnitPoint(), bottomTrailing = UnitPoint() }
public struct Gradient: Equatable, Sendable { public struct Stop: Equatable, Sendable { public var color: Color, location: CGFloat; public init(color: Color, location: CGFloat) { self.color = color; self.location = location } }; public init(colors: [Color]) {}; public init(stops: [Stop]) {} }
public struct LinearGradient: ShapeStyle, View { nonisolated public init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) {}; nonisolated public init(gradient: Gradient, startPoint: UnitPoint, endPoint: UnitPoint) {}; nonisolated public init(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint) {}; public var body: Never { fatalError() } }
public struct RadialGradient: ShapeStyle, View { nonisolated public init(colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {}; nonisolated public init(gradient: Gradient, center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {}; public var body: Never { fatalError() } }
public struct AngularGradient: ShapeStyle, View { nonisolated public init(colors: [Color], center: UnitPoint, startAngle: Angle, endAngle: Angle) {}; nonisolated public init(gradient: Gradient, center: UnitPoint, startAngle: Angle = .zero, endAngle: Angle = .zero) {}; public var body: Never { fatalError() } }

// testo
public struct Font: Hashable, Sendable {
    public struct Weight: Hashable, Sendable { public static let ultraLight = Weight(), thin = Weight(), light = Weight(), bold = Weight(), semibold = Weight(), medium = Weight(), heavy = Weight(), regular = Weight(), black = Weight() }
    public enum Design: Hashable, Sendable { case `default`, monospaced, rounded, serif }
    public static func system(size: CGFloat, weight: Weight? = nil, design: Design? = nil) -> Font { Font() }
    public static func custom(_ n: String, size: CGFloat) -> Font { Font() }
    public static func custom(_ n: String, fixedSize: CGFloat) -> Font { Font() }
    public static let footnote = Font(), caption = Font(), caption2 = Font(), body = Font(), headline = Font(), title = Font(), title2 = Font(), title3 = Font()
    public func weight(_ w: Weight) -> Font { self }; public func monospacedDigit() -> Font { self }; public func bold() -> Font { self }; public func italic() -> Font { self }
}
public struct Text: View, Equatable, Sendable {
    public enum TruncationMode: Sendable { case head, tail, middle }
    public enum Case: Sendable { case uppercase, lowercase }
    public struct DateStyle: Sendable { public static let time = DateStyle(), timer = DateStyle(), relative = DateStyle() }
    @_disfavoredOverload nonisolated public init<S: StringProtocol>(_ s: S) {}
    nonisolated public init(_ s: String) {}
    nonisolated public init(verbatim: String) {}
    nonisolated public init(_ a: AttributedString) {}
    nonisolated public init(_ i: Image) {}
    nonisolated public init(_ d: Date, style: DateStyle) {}
    nonisolated public init(timerInterval: ClosedRange<Date>, pauseTime: Date? = nil, countsDown: Bool = true, showsHours: Bool = true) {}
    nonisolated public func font(_ f: Font?) -> Text { self }; nonisolated public func tracking(_ t: CGFloat) -> Text { self }; nonisolated public func kerning(_ t: CGFloat) -> Text { self }; nonisolated public func foregroundStyle<S: ShapeStyle>(_ s: S) -> Text { self }
    nonisolated public func fontWeight(_ w: Font.Weight?) -> Text { self }; nonisolated public func bold() -> Text { self }; nonisolated public func italic() -> Text { self }; nonisolated public func monospacedDigit() -> Text { self }; nonisolated public func baselineOffset(_ b: CGFloat) -> Text { self }; nonisolated public func strikethrough(_ b: Bool = true, color: Color? = nil) -> Text { self }; nonisolated public func underline(_ b: Bool = true, color: Color? = nil) -> Text { self }
    nonisolated public static func + (a: Text, b: Text) -> Text { a }
    public var body: Never { fatalError() }
}
public enum TextAlignment: Sendable { case leading, center, trailing }
public struct Image: View, Equatable, Sendable { nonisolated public init(systemName: String) {}; nonisolated public init(_ n: String) {}; nonisolated public init(uiImage: UIImage) {}; nonisolated public init(decorative: CGImage, scale: CGFloat) {}
    nonisolated public func resizable() -> Image { self }; public enum Interpolation: Sendable { case none, low, medium, high }; nonisolated public func interpolation(_ i: Interpolation) -> Image { self }; public enum TemplateRenderingMode: Sendable { case template, original }; nonisolated public func renderingMode(_ m: TemplateRenderingMode?) -> Image { self }; public enum Scale: Sendable { case small, medium, large }; public var body: Never { fatalError() } }
public struct Label<T: View, I: View>: View { public init(@ViewBuilder title: () -> T, @ViewBuilder icon: () -> I) {}; public var body: Never { fatalError() } }
extension Label where T == Text, I == Image { public init<S: StringProtocol>(_ s: S, systemImage: String) { self.init(title: { Text("") }, icon: { Image("") }) } }

// forme
public struct FillStyle: Equatable, Sendable { public init(eoFill: Bool = false, antialiased: Bool = true) {} }
public struct StrokeStyle: Equatable, Sendable { public init(lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, miterLimit: CGFloat = 10, dash: [CGFloat] = [], dashPhase: CGFloat = 0) {} }
public enum CGLineCap: Int32, Sendable { case butt, round, square }
public enum CGLineJoin: Int32, Sendable { case miter, round, bevel }
public struct CGAffineTransform: Sendable { public init(scaleX: CGFloat, y: CGFloat) {}; public init(translationX: CGFloat, y: CGFloat) {}; public init(rotationAngle: CGFloat) {}; public func translatedBy(x: CGFloat, y: CGFloat) -> CGAffineTransform { self }; public func scaledBy(x: CGFloat, y: CGFloat) -> CGAffineTransform { self }; public func rotated(by: CGFloat) -> CGAffineTransform { self }; public static let identity = CGAffineTransform(scaleX: 1, y: 1) }
public enum RoundedCornerStyle: Sendable { case circular, continuous }
public struct Path: Shape, Equatable, Sendable {
    nonisolated public init() {}; nonisolated public init(ellipseIn: CGRect) {}; nonisolated public init(_ r: CGRect) {}; nonisolated public init(roundedRect: CGRect, cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {}; nonisolated public init(_ f: (inout Path) -> Void) {}
    nonisolated public func path(in r: CGRect) -> Path { self }
    nonisolated public mutating func move(to: CGPoint) {}; nonisolated public mutating func addLine(to: CGPoint) {}; nonisolated public mutating func closeSubpath() {}; nonisolated public var isEmpty: Bool { true }; nonisolated public var boundingRect: CGRect { .zero }
    nonisolated public mutating func addCurve(to: CGPoint, control1: CGPoint, control2: CGPoint) {}; nonisolated public mutating func addQuadCurve(to: CGPoint, control: CGPoint) {}; nonisolated public mutating func addEllipse(in: CGRect, transform: CGAffineTransform = .identity) {}; nonisolated public mutating func addLines(_ l: [CGPoint]) {}
    nonisolated public mutating func addPath(_ p: Path, transform: CGAffineTransform = .identity) {}; nonisolated public mutating func addRect(_ r: CGRect, transform: CGAffineTransform = .identity) {}; nonisolated public mutating func addRoundedRect(in: CGRect, cornerSize: CGSize, style: RoundedCornerStyle = .continuous, transform: CGAffineTransform = .identity) {}
    nonisolated public mutating func addArc(center: CGPoint, radius: CGFloat, startAngle: Angle, endAngle: Angle, clockwise: Bool, transform: CGAffineTransform = .identity) {}
    nonisolated public func strokedPath(_ s: StrokeStyle) -> Path { self }; nonisolated public func applying(_ t: CGAffineTransform) -> Path { self }; nonisolated public func trimmedPath(from: CGFloat, to: CGFloat) -> Path { self }; nonisolated public func contains(_ p: CGPoint, eoFill: Bool = false) -> Bool { true }; nonisolated public func offsetBy(dx: CGFloat, dy: CGFloat) -> Path { self }; nonisolated public func union(_ o: Path, eoFill: Bool = false) -> Path { self }
}
public protocol Shape: Sendable, Animatable, View { nonisolated func path(in rect: CGRect) -> Path }
public protocol Animatable { associatedtype AnimatableData = EmptyAnimatableData; var animatableData: AnimatableData { get set } }
public struct EmptyAnimatableData: Sendable { public init() {} }
extension Animatable where AnimatableData == EmptyAnimatableData { public var animatableData: EmptyAnimatableData { get { .init() } set {} } }
extension Shape { public var body: Vuota { Vuota() }
    nonisolated public func fill<S: ShapeStyle>(_ s: S, style: FillStyle = FillStyle()) -> some View { Vuota() }
    nonisolated public func fill(style: FillStyle = FillStyle()) -> some View { Vuota() }
    nonisolated public func stroke<S: ShapeStyle>(_ s: S, lineWidth: CGFloat = 1) -> some View { Vuota() }
    nonisolated public func stroke<S: ShapeStyle>(_ s: S, style: StrokeStyle) -> some View { Vuota() }
    nonisolated public func stroke(lineWidth: CGFloat = 1) -> some Shape { self }
    nonisolated public func stroke(style: StrokeStyle) -> some Shape { self }
    nonisolated public func trim(from: CGFloat = 0, to: CGFloat = 1) -> some Shape { self }
    nonisolated public func rotation(_ a: Angle, anchor: UnitPoint = .center) -> some Shape { self }
}
public protocol InsettableShape: Shape { associatedtype InsetShape: InsettableShape; nonisolated func inset(by a: CGFloat) -> InsetShape }
extension InsettableShape { nonisolated public func strokeBorder<S: ShapeStyle>(_ s: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> some View { Vuota() }; nonisolated public func strokeBorder<S: ShapeStyle>(_ s: S, style: StrokeStyle, antialiased: Bool = true) -> some View { Vuota() } }
public struct Rectangle: InsettableShape { nonisolated public init() {}; nonisolated public func path(in r: CGRect) -> Path { Path() }; nonisolated public func inset(by a: CGFloat) -> Rectangle { self } }
public struct Circle: InsettableShape { nonisolated public init() {}; nonisolated public func path(in r: CGRect) -> Path { Path() }; nonisolated public func inset(by a: CGFloat) -> Circle { self } }
public struct Ellipse: InsettableShape { nonisolated public init() {}; nonisolated public func path(in r: CGRect) -> Path { Path() }; nonisolated public func inset(by a: CGFloat) -> Ellipse { self } }
public struct Capsule: InsettableShape { nonisolated public init(style: RoundedCornerStyle = .continuous) {}; nonisolated public func path(in r: CGRect) -> Path { Path() }; nonisolated public func inset(by a: CGFloat) -> Capsule { self } }
public struct RoundedRectangle: InsettableShape { nonisolated public init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {}; nonisolated public func path(in r: CGRect) -> Path { Path() }; nonisolated public func inset(by a: CGFloat) -> RoundedRectangle { self } }
public struct UnevenRoundedRectangle: InsettableShape { nonisolated public init(topLeadingRadius: CGFloat = 0, bottomLeadingRadius: CGFloat = 0, bottomTrailingRadius: CGFloat = 0, topTrailingRadius: CGFloat = 0, style: RoundedCornerStyle = .continuous) {}; nonisolated public func path(in r: CGRect) -> Path { Path() }; nonisolated public func inset(by a: CGFloat) -> UnevenRoundedRectangle { self } }
extension Shape where Self == Capsule { public static var capsule: Capsule { Capsule() } }
extension Shape where Self == Circle { public static var circle: Circle { Circle() } }
extension Shape where Self == Rectangle { public static var rect: Rectangle { Rectangle() } }

// disposizione
public struct HorizontalAlignment: Equatable, Sendable { public static let leading = HorizontalAlignment(), center = HorizontalAlignment(), trailing = HorizontalAlignment() }
public struct VerticalAlignment: Equatable, Sendable { public static let top = VerticalAlignment(), center = VerticalAlignment(), bottom = VerticalAlignment(), firstTextBaseline = VerticalAlignment(), lastTextBaseline = VerticalAlignment() }
public struct Alignment: Equatable, Sendable { public init(horizontal: HorizontalAlignment, vertical: VerticalAlignment) {}; init() {}; public static let topLeading = Alignment(), topTrailing = Alignment(), leading = Alignment(), center = Alignment(), top = Alignment(), bottom = Alignment(), trailing = Alignment(), bottomTrailing = Alignment(), bottomLeading = Alignment() }
public struct VStack<C: View>: View { nonisolated public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct HStack<C: View>: View { nonisolated public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct ZStack<C: View>: View { nonisolated public init(alignment: Alignment = .center, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct LazyVStack<C: View>: View { nonisolated public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct LazyHStack<C: View>: View { nonisolated public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct Group<C: View>: View { nonisolated public init(@ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct Spacer: View { nonisolated public init(minLength: CGFloat? = nil) {}; public var body: Never { fatalError() } }
public struct Divider: View { nonisolated public init() {}; public var body: Never { fatalError() } }
public struct ForEach<D: RandomAccessCollection, ID: Hashable, C: View>: View { nonisolated public init(_ d: D, id: KeyPath<D.Element, ID>, @ViewBuilder content: @escaping (D.Element) -> C) {}; public var body: Never { fatalError() } }
extension ForEach where D.Element: Identifiable, ID == D.Element.ID { nonisolated public init(_ d: D, @ViewBuilder content: @escaping (D.Element) -> C) {} }
extension ForEach where D == Range<Int>, ID == Int { nonisolated public init(_ d: Range<Int>, @ViewBuilder content: @escaping (Int) -> C) {} }
public enum Axis: Int8, Sendable { case horizontal, vertical; public struct Set: OptionSet, Sendable { public let rawValue: Int8; public init(rawValue: Int8) { self.rawValue = rawValue }; public static let vertical = Set(rawValue: 1), horizontal = Set(rawValue: 2) } }
public struct ViewThatFits<C: View>: View { nonisolated public init(in axes: Axis.Set = [.vertical, .horizontal], @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct ScrollViewProxy { public func scrollTo<ID: Hashable>(_ id: ID, anchor: UnitPoint? = nil) {} }
public struct ScrollViewReader<C: View>: View { nonisolated public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> C) {}; public var body: Never { fatalError() } }
public struct ScrollView<C: View>: View { nonisolated public init(_ axes: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct ScrollBounceBehavior: Sendable { public static let automatic = ScrollBounceBehavior(), always = ScrollBounceBehavior(), basedOnSize = ScrollBounceBehavior() }
public struct GridItem: Sendable { public enum Size: Sendable { case fixed(CGFloat), flexible(minimum: CGFloat = 10, maximum: CGFloat = .infinity), adaptive(minimum: CGFloat, maximum: CGFloat = .infinity) }; public init(_ size: Size = .flexible(), spacing: CGFloat? = nil, alignment: Alignment? = nil) {} }
public struct LazyVGrid<C: View>: View { nonisolated public init(columns: [GridItem], alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct EdgeInsets: Equatable, Sendable { public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) {}; public var top: CGFloat = 0, bottom: CGFloat = 0, leading: CGFloat = 0, trailing: CGFloat = 0 }
public enum Edge: Int8, Sendable { case top, leading, bottom, trailing; public struct Set: OptionSet, Sendable { public let rawValue: Int8; public init(rawValue: Int8) { self.rawValue = rawValue }; public static let top = Set(rawValue: 1), leading = Set(rawValue: 2), bottom = Set(rawValue: 4), trailing = Set(rawValue: 8), horizontal = Set(rawValue: 10), vertical = Set(rawValue: 5), all = Set(rawValue: 15) } }
public struct ViewDimensions { public var width: CGFloat { 0 }; public var height: CGFloat { 0 }; public subscript(g: VerticalAlignment) -> CGFloat { 0 }; public subscript(g: HorizontalAlignment) -> CGFloat { 0 } }
public struct ProposedViewSize: Equatable, Sendable { public var width: CGFloat?, height: CGFloat?; public init(width: CGFloat?, height: CGFloat?) { self.width = width; self.height = height }; public init(_ s: CGSize) { width = s.width; height = s.height }; public static let unspecified = ProposedViewSize(width: nil, height: nil), zero = ProposedViewSize(width: 0, height: 0), infinity = ProposedViewSize(width: .infinity, height: .infinity); public func replacingUnspecifiedDimensions(by: CGSize = CGSize(width: 10, height: 10)) -> CGSize { by } }
public struct LayoutSubview { public func sizeThatFits(_ p: ProposedViewSize) -> CGSize { .zero }; public func place(at: CGPoint, anchor: UnitPoint = .topLeading, proposal: ProposedViewSize) {}; public func dimensions(in p: ProposedViewSize) -> ViewDimensions { ViewDimensions() } }
public struct LayoutSubviews: RandomAccessCollection { public var startIndex: Int { 0 }; public var endIndex: Int { 0 }; public subscript(i: Int) -> LayoutSubview { LayoutSubview() } }
public protocol Layout: Sendable, Animatable { associatedtype Cache = Void; typealias Subviews = LayoutSubviews; func makeCache(subviews: Subviews) -> Cache; func updateCache(_ c: inout Cache, subviews: Subviews); func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize; func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) }
extension Layout where Cache == Void { public func makeCache(subviews: Subviews) {} }
extension Layout { public func updateCache(_ c: inout Cache, subviews: Subviews) {}; @MainActor public func callAsFunction<V: View>(@ViewBuilder _ content: () -> V) -> some View { Vuota() } }
public struct GeometryProxy: Sendable { public var size: CGSize { .zero }; public var safeAreaInsets: EdgeInsets { EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0) }; public func frame(in c: some CoordinateSpaceProtocol) -> CGRect { .zero } }
public struct GeometryReader<C: View>: View { nonisolated public init(@ViewBuilder content: @escaping (GeometryProxy) -> C) {}; public var body: Never { fatalError() } }
public protocol CoordinateSpaceProtocol {}
public struct GlobalCoordinateSpace: CoordinateSpaceProtocol {}
public struct LocalCoordinateSpace: CoordinateSpaceProtocol {}
public struct NamedCoordinateSpace: CoordinateSpaceProtocol, Equatable {}
extension CoordinateSpaceProtocol where Self == GlobalCoordinateSpace { public static var global: GlobalCoordinateSpace { .init() } }
extension CoordinateSpaceProtocol where Self == LocalCoordinateSpace { public static var local: LocalCoordinateSpace { .init() } }
extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace { public static func named(_ n: some Hashable) -> NamedCoordinateSpace { .init() } }

// comandi
public struct ButtonRole: Equatable, Sendable { public static let destructive = ButtonRole(), cancel = ButtonRole() }
public struct Button<L: View>: View { nonisolated public init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> L) {}; nonisolated public init(role: ButtonRole?, action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> L) {}; public var body: Never { fatalError() } }
extension Button where L == Text { nonisolated public init<S: StringProtocol>(_ t: S, action: @escaping @MainActor () -> Void) { self.init(action: action, label: { Text("") }) }; nonisolated public init<S: StringProtocol>(_ t: S, role: ButtonRole?, action: @escaping @MainActor () -> Void) { self.init(action: action, label: { Text("") }) } }
public struct Link<L: View>: View { public init(destination: URL, @ViewBuilder label: () -> L) {}; public var body: Never { fatalError() } }
public struct Toggle<L: View>: View { public init(isOn: Binding<Bool>, @ViewBuilder label: () -> L) {}; public var body: Never { fatalError() } }
public struct TextField<L: View>: View { public var body: Never { fatalError() } }
extension TextField where L == Text { nonisolated public init<S: StringProtocol>(_ t: S, text: Binding<String>, axis: Axis) {}; nonisolated public init<S: StringProtocol>(_ t: S, text: Binding<String>) {}; nonisolated public init(_ t: String, text: Binding<String>, prompt: Text?, axis: Axis = .horizontal) {} }
public struct SecureField<L: View>: View { public var body: Never { fatalError() } }
@MainActor public protocol TextFieldStyle {}
public struct PlainTextFieldStyle: TextFieldStyle { nonisolated public init() {} }
extension TextFieldStyle where Self == PlainTextFieldStyle { nonisolated public static var plain: PlainTextFieldStyle { .init() } }
@MainActor @preconcurrency public protocol ButtonStyle { associatedtype Body: View; typealias Configuration = ButtonStyleConfiguration; @ViewBuilder func makeBody(configuration: Configuration) -> Body }
public struct ButtonStyleConfiguration { public struct Label: View { public var body: Never { fatalError() } }; public var label: Label { Label() }; public var isPressed: Bool { false }; public var role: ButtonRole? { nil } }
@MainActor public protocol PrimitiveButtonStyle {}
public struct PlainButtonStyle: PrimitiveButtonStyle { nonisolated public init() {} }
extension PrimitiveButtonStyle where Self == PlainButtonStyle { nonisolated public static var plain: PlainButtonStyle { .init() } }
public struct SubmitLabel: Sendable { public static let done = SubmitLabel(), send = SubmitLabel(), go = SubmitLabel(), search = SubmitLabel(), `return` = SubmitLabel(), next = SubmitLabel() }
public struct SubmitTriggers: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let text = SubmitTriggers(rawValue: 1) }
public struct TextInputAutocapitalization: Sendable { public static var never: TextInputAutocapitalization { .init() }; public static var sentences: TextInputAutocapitalization { .init() }; public static var words: TextInputAutocapitalization { .init() } }
public protocol TextSelectability { static var allowsSelection: Bool { get } }
public struct EnabledTextSelectability: TextSelectability { public static let allowsSelection = true }
extension TextSelectability where Self == EnabledTextSelectability { public static var enabled: EnabledTextSelectability { .init() } }
public struct ProgressView<L: View, V: View>: View { public var body: Never { fatalError() } }
extension ProgressView where L == EmptyView, V == EmptyView { public init() {} }

// disegno
public struct GraphicsContext {
    public struct Shading: Sendable { public static func color(_ c: Color) -> Shading { Shading() }; public static func linearGradient(_ g: Gradient, startPoint: CGPoint, endPoint: CGPoint, options: GradientOptions = GradientOptions()) -> Shading { Shading() }; public static func radialGradient(_ g: Gradient, center: CGPoint, startRadius: CGFloat, endRadius: CGFloat, options: GradientOptions = GradientOptions()) -> Shading { Shading() }; public static func conicGradient(_ g: Gradient, center: CGPoint, angle: Angle = Angle(), options: GradientOptions = GradientOptions()) -> Shading { Shading() }; public static func style<S: ShapeStyle>(_ s: S) -> Shading { Shading() }; public static var foreground: Shading { Shading() } }
    public struct GradientOptions: OptionSet, Sendable { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue } }
    public struct BlendMode: Equatable, Sendable { public static let normal = BlendMode(), plusLighter = BlendMode(), screen = BlendMode(), destinationOut = BlendMode() }
    public struct Filter: Sendable { public static func blur(radius: CGFloat) -> Filter { Filter() }; public static func shadow(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> Filter { Filter() } }
    public struct ResolvedText { public func measure(in s: CGSize) -> CGSize { .zero } }
    public struct ResolvedImage { public let size = CGSize.zero }
    public struct ClipOptions: OptionSet, Sendable { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue }; public static let inverse = ClipOptions(rawValue: 1) }
    public var opacity: Double = 1; public var blendMode = BlendMode.normal; public var environment: EnvironmentValues { EnvironmentValues() }
    public func stroke(_ p: Path, with: Shading, lineWidth: CGFloat = 1) {}; public func stroke(_ p: Path, with: Shading, style: StrokeStyle) {}; public func fill(_ p: Path, with: Shading, style: FillStyle = FillStyle()) {}
    public func draw(_ t: Text, at: CGPoint, anchor: UnitPoint = .center) {}; public func draw(_ t: ResolvedText, at: CGPoint, anchor: UnitPoint = .center) {}; public func draw(_ t: Image, in: CGRect, style: FillStyle = FillStyle()) {}; public func draw(_ t: ResolvedImage, in: CGRect, style: FillStyle = FillStyle()) {}
    public func resolve(_ t: Text) -> ResolvedText { ResolvedText() }; public func resolve(_ t: Image) -> ResolvedImage { ResolvedImage() }
    public mutating func translateBy(x: CGFloat, y: CGFloat) {}; public mutating func scaleBy(x: CGFloat, y: CGFloat) {}; public mutating func rotate(by: Angle) {}; public mutating func concatenate(_ m: CGAffineTransform) {}; public mutating func addFilter(_ f: Filter) {}; public mutating func clip(to: Path, style: FillStyle = FillStyle(), options: ClipOptions = ClipOptions()) {}
    public func drawLayer(content: (inout GraphicsContext) throws -> Void) rethrows {}
}
public struct Canvas: View { nonisolated public init<S: View>(opaque: Bool = false, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void, @ViewBuilder symbols: () -> S) {}; nonisolated public init(opaque: Bool = false, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) {}; public var body: Never { fatalError() } }
public struct Angle: Equatable, Sendable { public var radians: Double = 0, degrees: Double = 0; public init() {}; public init(degrees: Double) {}; public init(radians: Double) {}; public static func degrees(_ d: Double) -> Angle { Angle() }; public static func radians(_ d: Double) -> Angle { Angle() }; public static let zero = Angle() }
public protocol TimelineSchedule {}
public struct PeriodicTimelineSchedule: TimelineSchedule, Sendable {}
public struct AnimationTimelineSchedule: TimelineSchedule, Sendable {}
extension TimelineSchedule where Self == PeriodicTimelineSchedule { public static func periodic(from: Date, by: TimeInterval) -> PeriodicTimelineSchedule { .init() } }
extension TimelineSchedule where Self == AnimationTimelineSchedule { public static var animation: AnimationTimelineSchedule { .init() }; public static func animation(minimumInterval: Double? = nil, paused: Bool = false) -> AnimationTimelineSchedule { .init() } }
public struct TimelineViewDefaultContext { public var date: Date { Date() } }
public struct TimelineView<S: TimelineSchedule, C: View>: View { nonisolated public init(_ s: S, @ViewBuilder content: @escaping (TimelineViewDefaultContext) -> C) {}; public var body: Never { fatalError() } }

// animazioni
public struct Animation: Equatable, Sendable {
    public func delay(_ d: TimeInterval) -> Animation { self }; public func speed(_ d: Double) -> Animation { self }; public func repeatForever(autoreverses: Bool = true) -> Animation { self }; public func repeatCount(_ n: Int, autoreverses: Bool = true) -> Animation { self }
    public static func easeOut(duration: TimeInterval) -> Animation { Animation() }; public static func easeIn(duration: TimeInterval) -> Animation { Animation() }; public static func easeInOut(duration: TimeInterval) -> Animation { Animation() }; public static func linear(duration: TimeInterval) -> Animation { Animation() }
    public static var easeOut: Animation { Animation() }; public static var easeInOut: Animation { Animation() }; public static var `default`: Animation { Animation() }; public static var linear: Animation { Animation() }
    public static func timingCurve(_ a: Double, _ b: Double, _ c: Double, _ d: Double, duration: TimeInterval = 0.35) -> Animation { Animation() }
    public static func spring(duration: TimeInterval = 0.5, bounce: Double = 0, blendDuration: Double = 0) -> Animation { Animation() }; public static func spring(response: Double = 0.5, dampingFraction: Double = 0.825, blendDuration: TimeInterval = 0) -> Animation { Animation() }; public static func interactiveSpring(response: Double = 0.15, dampingFraction: Double = 0.86, blendDuration: TimeInterval = 0.25) -> Animation { Animation() }
    public static func snappy(duration: TimeInterval = 0.5, extraBounce: Double = 0) -> Animation { Animation() }; public static func smooth(duration: TimeInterval = 0.5, extraBounce: Double = 0) -> Animation { Animation() }
}
public struct AnimationCompletionCriteria: Sendable { public static let logicallyComplete = AnimationCompletionCriteria(), removed = AnimationCompletionCriteria() }
@discardableResult public func withAnimation<R>(_ a: Animation? = .default, _ body: () throws -> R) rethrows -> R { try body() }
@discardableResult public func withAnimation<R>(_ a: Animation? = .default, completionCriteria: AnimationCompletionCriteria = .logicallyComplete, _ body: () throws -> R, completion: @escaping () -> Void) rethrows -> R { try body() }
@discardableResult public func withTransaction<R>(_ t: Transaction, _ body: () throws -> R) rethrows -> R { try body() }
public struct Transaction { public var animation: Animation?; public var disablesAnimations = false; public init() {}; public init(animation: Animation?) {} }
public struct AnyTransition { public static let opacity = AnyTransition(), identity = AnyTransition(), slide = AnyTransition(), scale = AnyTransition(); public static func offset(x: CGFloat = 0, y: CGFloat = 0) -> AnyTransition { .identity }; public static func move(edge: Edge) -> AnyTransition { .identity }; public static func scale(scale: CGFloat, anchor: UnitPoint = .center) -> AnyTransition { .identity }; public static func asymmetric(insertion: AnyTransition, removal: AnyTransition) -> AnyTransition { insertion }
    public static func modifier<E: ViewModifier>(active: E, identity: E) -> AnyTransition { .slide }
    public func combined(with: AnyTransition) -> AnyTransition { self }; public func animation(_ a: Animation?) -> AnyTransition { self } }
public struct ContentTransition: Equatable, Sendable { public static let opacity = ContentTransition(), identity = ContentTransition(), interpolate = ContentTransition(); public static func numericText(countsDown: Bool = false) -> ContentTransition { .init() }; public static func numericText(value: Double) -> ContentTransition { .init() } }

// stato
@propertyWrapper public struct State<V> { nonisolated public init(wrappedValue: V) {}; nonisolated public init(initialValue: V) {}; public var wrappedValue: V { get { fatalError() } nonmutating set {} }; public var projectedValue: Binding<V> { fatalError() } }
extension State: Sendable where V: Sendable {}
extension State where V: ExpressibleByNilLiteral { nonisolated public init() {} }
@propertyWrapper @dynamicMemberLookup public struct Binding<V> { public init(get: @escaping () -> V, set: @escaping (V) -> Void) {}; public var wrappedValue: V { get { fatalError() } nonmutating set {} }; public var projectedValue: Binding<V> { self }; public subscript<S>(dynamicMember k: WritableKeyPath<V, S>) -> Binding<S> { fatalError() }; public static func constant(_ v: V) -> Binding<V> { fatalError() }; public func animation(_ a: Animation? = .default) -> Binding<V> { self } }
@propertyWrapper @MainActor @preconcurrency public struct StateObject<O: ObservableObject> { nonisolated public init(wrappedValue: @autoclosure @escaping () -> O) {}; public var wrappedValue: O { fatalError() }; public var projectedValue: ObservedObject<O>.Wrapper { fatalError() } }
@propertyWrapper @MainActor @preconcurrency public struct ObservedObject<O: ObservableObject> { @dynamicMemberLookup @MainActor public struct Wrapper { public subscript<S>(dynamicMember k: ReferenceWritableKeyPath<O, S>) -> Binding<S> { fatalError() } }; nonisolated public init(wrappedValue: O) { self.wrappedValue = wrappedValue }; nonisolated public init(initialValue: O) { wrappedValue = initialValue }; public var wrappedValue: O; public var projectedValue: Wrapper { fatalError() } }
@propertyWrapper @MainActor @preconcurrency public struct EnvironmentObject<O: ObservableObject> { nonisolated public init() {}; public var wrappedValue: O { fatalError() } }
@propertyWrapper public struct GestureState<V> { public init(wrappedValue: V) {}; public init(initialValue: V) {}; public init(wrappedValue: V, resetTransaction: Transaction) {}; public init(wrappedValue: V, reset: @escaping (V, inout Transaction) -> Void) {}; public var wrappedValue: V { fatalError() }; public var projectedValue: GestureState<V> { self } }
@propertyWrapper public struct AppStorage<V> { public init(wrappedValue: V, _ k: String, store: UserDefaults? = nil) {}; public var wrappedValue: V { get { fatalError() } nonmutating set {} }; public var projectedValue: Binding<V> { fatalError() } }
@propertyWrapper public struct FocusState<V: Hashable> { init(_ v: Void) {}; @propertyWrapper public struct Binding { init(_ v: Void) {}; public var wrappedValue: V { get { fatalError() } nonmutating set {} }; public var projectedValue: Binding { self } }; public var wrappedValue: V { get { fatalError() } nonmutating set {} }; public var projectedValue: FocusState<V>.Binding { fatalError() } }
extension FocusState where V == Bool { public init() { self.init(()) } }
extension FocusState where V: ExpressibleByNilLiteral { public init() { self.init(()) } }
@propertyWrapper public struct Environment<V> { public init(_ k: KeyPath<EnvironmentValues, V>) {}; public var wrappedValue: V { fatalError() } }
public protocol EnvironmentKey { associatedtype Value; static var defaultValue: Value { get } }
public enum ScenePhase: Comparable, Sendable { case background, inactive, active }
public struct OpenURLAction { @MainActor public func callAsFunction(_ u: URL) {}; @MainActor public func callAsFunction(_ u: URL, completion: @escaping (Bool) -> Void) {} }
public struct DismissAction { @MainActor public func callAsFunction() {} }
public struct EnvironmentValues { public init() {}; public subscript<K: EnvironmentKey>(k: K.Type) -> K.Value { get { K.defaultValue } set {} }; public var accessibilityReduceMotion: Bool { false }; public var scenePhase: ScenePhase { get { .active } set {} }; public var openURL: OpenURLAction { get { OpenURLAction() } set {} }; public var dismiss: DismissAction { DismissAction() }; public var displayScale: CGFloat { get { 3 } set {} }; public var isEnabled: Bool { get { true } set {} }; public var isLuminanceReduced: Bool { get { false } set {} } }
public protocol PreferenceKey { associatedtype Value; static var defaultValue: Value { get }; static func reduce(value: inout Value, nextValue: () -> Value) }

// gesti
@MainActor @preconcurrency public protocol Gesture<Value> { associatedtype Value }
public struct MagnifyGesture: Gesture { public struct Value: Equatable, Sendable { public var magnification: CGFloat { 1 } }; nonisolated public init(minimumScaleDelta: CGFloat = 0.01) {} }
public struct DragGesture: Gesture { public struct Value: Equatable, Sendable { public var time: Date { Date() }; public var location: CGPoint { .zero }; public var startLocation: CGPoint { .zero }; public var translation: CGSize { .zero }; public var velocity: CGSize { .zero }; public var predictedEndTranslation: CGSize { .zero }; public var predictedEndLocation: CGPoint { .zero } }; nonisolated public init(minimumDistance: CGFloat = 10, coordinateSpace: some CoordinateSpaceProtocol = .local) {} }
public struct TapGesture: Gesture { public typealias Value = Void; nonisolated public init(count: Int = 1) {} }
public struct SpatialTapGesture: Gesture { public struct Value: Equatable, Sendable { public var location: CGPoint { .zero } }; nonisolated public init(count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol = .local) {} }
public struct LongPressGesture: Gesture { public typealias Value = Bool; nonisolated public init(minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10) {} }
extension Gesture { nonisolated public func onChanged(_ a: @escaping (Value) -> Void) -> Gestito<Value> { Gestito() }; nonisolated public func onEnded(_ a: @escaping (Value) -> Void) -> Gestito<Value> { Gestito() }; nonisolated public func updating<S>(_ s: GestureState<S>, body: @escaping (Value, inout S, inout Transaction) -> Void) -> Gestito<Value> { Gestito() }; nonisolated public func simultaneously<G: Gesture>(with g: G) -> Gestito<Value> { Gestito() }; nonisolated public func exclusively<G: Gesture>(before g: G) -> Gestito<Value> { Gestito() } }
public struct Gestito<Value>: Gesture { nonisolated init() {} }
public struct GestureMask: OptionSet, Sendable { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue }; public static let none = GestureMask([]), gesture = GestureMask(rawValue: 1), subviews = GestureMask(rawValue: 2), all = GestureMask(rawValue: 3) }

// accessibilità
public struct AccessibilityTraits: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let isSelected = AccessibilityTraits(rawValue: 1), isButton = AccessibilityTraits(rawValue: 2), isHeader = AccessibilityTraits(rawValue: 4), updatesFrequently = AccessibilityTraits(rawValue: 8), isModal = AccessibilityTraits(rawValue: 16), isToggle = AccessibilityTraits(rawValue: 32) }
public struct AccessibilityChildBehavior: Sendable { public static let ignore = AccessibilityChildBehavior(), combine = AccessibilityChildBehavior(), contain = AccessibilityChildBehavior() }

@available(iOS 18.0, *) @MainActor @preconcurrency public protocol UIGestureRecognizerRepresentable { associatedtype UIGestureRecognizerType: UIGestureRecognizer; associatedtype Coordinator = Void; typealias Context = UIGestureRecognizerRepresentableContext<Self>; func makeUIGestureRecognizer(context: Context) -> UIGestureRecognizerType; func updateUIGestureRecognizer(_ g: UIGestureRecognizerType, context: Context); func handleUIGestureRecognizerAction(_ g: UIGestureRecognizerType, context: Context) }
@available(iOS 18.0, *) extension UIGestureRecognizerRepresentable { public func updateUIGestureRecognizer(_ g: UIGestureRecognizerType, context: Context) {}; public func handleUIGestureRecognizerAction(_ g: UIGestureRecognizerType, context: Context) {} }
@available(iOS 18.0, *) @MainActor public struct UIGestureRecognizerRepresentableContext<R: UIGestureRecognizerRepresentable> { public let coordinator: R.Coordinator; public var converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter { UIGestureRecognizerRepresentableCoordinateSpaceConverter() } }
@available(iOS 18.0, *) @MainActor public struct UIGestureRecognizerRepresentableCoordinateSpaceConverter { public var localLocation: CGPoint { .zero }; public var localTranslation: CGPoint? { nil }; public var localVelocity: CGPoint? { nil } }
@available(iOS 18.0, *) extension View { nonisolated public func gesture<R: UIGestureRecognizerRepresentable>(_ g: R) -> some View { self } }
@MainActor @preconcurrency public protocol UIViewRepresentable: View where Body == Never { associatedtype UIViewType: UIView; associatedtype Coordinator = Void; typealias Context = UIViewRepresentableContext<Self>; func makeUIView(context: Context) -> UIViewType; func updateUIView(_ v: UIViewType, context: Context); static func dismantleUIView(_ v: UIViewType, coordinator: Coordinator); func makeCoordinator() -> Coordinator }
extension UIViewRepresentable { public var body: Never { fatalError() }; public static func dismantleUIView(_ v: UIViewType, coordinator: Coordinator) {} }
extension UIViewRepresentable where Coordinator == Void { public func makeCoordinator() {} }
@MainActor public struct UIViewRepresentableContext<R: UIViewRepresentable> { public let coordinator: R.Coordinator; public var transaction: Transaction { Transaction() }; public var environment: EnvironmentValues { EnvironmentValues() } }
@MainActor public class UIHostingController<C: View>: UIViewController { public init(rootView: C) { super.init() }; public required init?(coder: NSCoder) { nil } }
public enum Visibility: Hashable, Sendable { case automatic, visible, hidden }
public enum BlendMode: Sendable { case normal, plusLighter, screen, overlay, destinationOut }
public enum ColorScheme: Sendable { case light, dark }
public enum ContentMode: Hashable, Sendable { case fit, fill }
public struct SafeAreaRegions: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let container = SafeAreaRegions(rawValue: 1), keyboard = SafeAreaRegions(rawValue: 2), all = SafeAreaRegions(rawValue: 3) }
public struct ScrollDismissesKeyboardMode: Sendable { public static var immediately: ScrollDismissesKeyboardMode { .init() }; public static var interactively: ScrollDismissesKeyboardMode { .init() }; public static var never: ScrollDismissesKeyboardMode { .init() } }
public struct PresentationDetent: Hashable, Sendable { public static let medium = PresentationDetent(), large = PresentationDetent(); public static func height(_ h: CGFloat) -> PresentationDetent { .init() }; public static func fraction(_ h: CGFloat) -> PresentationDetent { .init() } }

extension View {
    nonisolated public func modifier<M: ViewModifier>(_ m: M) -> some View { self }
    nonisolated public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View { self }
    nonisolated public func offset(_ s: CGSize) -> some View { self }
    nonisolated public func position(x: CGFloat = 0, y: CGFloat = 0) -> some View { self }
    nonisolated public func position(_ p: CGPoint) -> some View { self }
    nonisolated public func ignoresSafeArea(_ r: SafeAreaRegions = .all, edges: Edge.Set = .all) -> some View { self }
    nonisolated public func safeAreaInset<V: View>(edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> V) -> some View { self }
    nonisolated public func safeAreaPadding(_ e: Edge.Set = .all, _ l: CGFloat? = nil) -> some View { self }
    nonisolated public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View { self }
    nonisolated public func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View { self }
    nonisolated public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { self }
    nonisolated public func background<S: ShapeStyle>(_ s: S, ignoresSafeAreaEdges: Edge.Set = .all) -> some View { self }
    nonisolated public func background<S: ShapeStyle, T: Shape>(_ s: S, in t: T, fillStyle: FillStyle = FillStyle()) -> some View { self }
    @_disfavoredOverload nonisolated public func background<V: View>(_ v: V, alignment: Alignment = .center) -> some View { self }
    nonisolated public func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { self }
    @_disfavoredOverload nonisolated public func overlay<V: View>(_ v: V, alignment: Alignment = .center) -> some View { self }
    nonisolated public func overlay<S: ShapeStyle>(_ s: S, ignoresSafeAreaEdges: Edge.Set = .all) -> some View { self }
    nonisolated public func padding(_ e: EdgeInsets) -> some View { self }
    nonisolated public func padding(_ e: Edge.Set = .all, _ l: CGFloat? = nil) -> some View { self }
    nonisolated public func padding(_ l: CGFloat) -> some View { self }
    nonisolated public func foregroundStyle<S: ShapeStyle>(_ s: S) -> some View { self }
    nonisolated public func foregroundColor(_ c: Color?) -> some View { self }
    nonisolated public func tint(_ c: Color?) -> some View { self }
    nonisolated public func tint<S: ShapeStyle>(_ s: S?) -> some View { self }
    nonisolated public func lineLimit(_ n: Int?) -> some View { self }
    nonisolated public func lineLimit(_ n: ClosedRange<Int>) -> some View { self }
    nonisolated public func lineLimit(_ n: PartialRangeFrom<Int>) -> some View { self }
    nonisolated public func truncationMode(_ m: Text.TruncationMode) -> some View { self }
    nonisolated public func minimumScaleFactor(_ f: CGFloat) -> some View { self }
    nonisolated public func multilineTextAlignment(_ a: TextAlignment) -> some View { self }
    nonisolated public func textCase(_ c: Text.Case?) -> some View { self }
    nonisolated public func font(_ f: Font?) -> some View { self }
    nonisolated public func fontWeight(_ w: Font.Weight?) -> some View { self }
    nonisolated public func tracking(_ f: CGFloat) -> some View { self }
    nonisolated public func kerning(_ f: CGFloat) -> some View { self }
    nonisolated public func lineSpacing(_ f: CGFloat) -> some View { self }
    nonisolated public func contentShape<S: Shape>(_ s: S, eoFill: Bool = false) -> some View { self }
    nonisolated public func buttonStyle<S: ButtonStyle>(_ s: S) -> some View { self }
    nonisolated public func buttonStyle<S: PrimitiveButtonStyle>(_ s: S) -> some View { self }
    nonisolated public func textFieldStyle<S: TextFieldStyle>(_ s: S) -> some View { self }
    nonisolated public func opacity(_ o: Double) -> some View { self }
    nonisolated public func scaleEffect(_ s: CGFloat, anchor: UnitPoint = .center) -> some View { self }
    nonisolated public func scaleEffect(x: CGFloat = 1, y: CGFloat = 1, anchor: UnitPoint = .center) -> some View { self }
    nonisolated public func rotationEffect(_ a: Angle, anchor: UnitPoint = .center) -> some View { self }
    nonisolated public func rotation3DEffect(_ a: Angle, axis: (x: CGFloat, y: CGFloat, z: CGFloat), anchor: UnitPoint = .center, anchorZ: CGFloat = 0, perspective: CGFloat = 1) -> some View { self }
    nonisolated public func blur(radius: CGFloat, opaque: Bool = false) -> some View { self }
    nonisolated public func blendMode(_ b: BlendMode) -> some View { self }
    nonisolated public func brightness(_ b: Double) -> some View { self }
    nonisolated public func animation<V: Equatable>(_ a: Animation?, value: V) -> some View { self }
    nonisolated public func transaction(_ t: @escaping (inout Transaction) -> Void) -> some View { self }
    nonisolated public func transaction<V: Equatable>(value: V, _ t: @escaping (inout Transaction) -> Void) -> some View { self }
    nonisolated public func allowsHitTesting(_ b: Bool) -> some View { self }
    nonisolated public func accessibilityHidden(_ b: Bool) -> some View { self }
    nonisolated public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View { self }
    nonisolated public func accessibilityLabel<S: StringProtocol>(_ s: S) -> some View { self }
    nonisolated public func accessibilityLabel(_ s: Text) -> some View { self }
    nonisolated public func accessibilityValue<S: StringProtocol>(_ s: S) -> some View { self }
    nonisolated public func accessibilityHint<S: StringProtocol>(_ s: S) -> some View { self }
    nonisolated public func accessibilityIdentifier(_ s: String) -> some View { self }
    nonisolated public func accessibilityAddTraits(_ t: AccessibilityTraits) -> some View { self }
    nonisolated public func accessibilityAction(_ a: @escaping () -> Void) -> some View { self }
    nonisolated public func accessibilityAction(named: Text, _ a: @escaping () -> Void) -> some View { self }
    nonisolated public func accessibilityAction<S: StringProtocol>(named: S, _ a: @escaping () -> Void) -> some View { self }
    nonisolated public func shadow(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View { self }
    public func transition(_ t: AnyTransition) -> some View { self }
    nonisolated public func alignmentGuide(_ g: VerticalAlignment, computeValue: @escaping (ViewDimensions) -> CGFloat) -> some View { self }
    nonisolated public func alignmentGuide(_ g: HorizontalAlignment, computeValue: @escaping (ViewDimensions) -> CGFloat) -> some View { self }
    nonisolated public func onTapGesture(count: Int = 1, perform: @escaping () -> Void) -> some View { self }
    nonisolated public func onTapGesture(count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol = .local, perform: @escaping (CGPoint) -> Void) -> some View { self }
    nonisolated public func onLongPressGesture(minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10, perform: @escaping () -> Void, onPressingChanged: ((Bool) -> Void)? = nil) -> some View { self }
    nonisolated public func gesture<G: Gesture>(_ g: G, including: GestureMask = .all) -> some View { self }
    nonisolated public func gesture<G: Gesture>(_ g: G, isEnabled: Bool) -> some View { self }
    nonisolated public func simultaneousGesture<G: Gesture>(_ g: G, including: GestureMask = .all) -> some View { self }
    nonisolated public func highPriorityGesture<G: Gesture>(_ g: G, including: GestureMask = .all) -> some View { self }
    nonisolated public func id<ID: Hashable>(_ id: ID) -> some View { self }
    nonisolated public func tag<ID: Hashable>(_ id: ID) -> some View { self }
    nonisolated public func onAppear(perform: (() -> Void)? = nil) -> some View { self }
    nonisolated public func onDisappear(perform: (() -> Void)? = nil) -> some View { self }
    nonisolated public func onChange<V: Equatable>(of v: V, initial: Bool = false, _ a: @escaping (V, V) -> Void) -> some View { self }
    nonisolated public func onChange<V: Equatable>(of v: V, initial: Bool = false, _ a: @escaping () -> Void) -> some View { self }
    nonisolated public func onReceive<P: Publisher>(_ p: P, perform: @escaping (P.Output) -> Void) -> some View where P.Failure == Never { self }
    nonisolated public func onSubmit(of: SubmitTriggers = .text, _ a: @escaping () -> Void) -> some View { self }
    nonisolated public func onOpenURL(perform: @escaping (URL) -> Void) -> some View { self }
    nonisolated public func submitLabel(_ l: SubmitLabel) -> some View { self }
    nonisolated public func autocorrectionDisabled(_ b: Bool = true) -> some View { self }
    nonisolated public func textInputAutocapitalization(_ t: TextInputAutocapitalization?) -> some View { self }
    nonisolated public func scrollContentBackground(_ v: Visibility) -> some View { self }
    nonisolated public func scrollIndicators(_ v: Visibility, axes: Axis.Set = [.vertical, .horizontal]) -> some View { self }
    nonisolated public func scrollBounceBehavior(_ b: ScrollBounceBehavior, axes: Axis.Set = [.vertical]) -> some View { self }
    nonisolated public func scrollDisabled(_ b: Bool) -> some View { self }
    nonisolated public func scrollDismissesKeyboard(_ m: ScrollDismissesKeyboardMode) -> some View { self }
    nonisolated public func scrollClipDisabled(_ b: Bool = true) -> some View { self }
    nonisolated public func textSelection<S: TextSelectability>(_ s: S) -> some View { self }
    nonisolated public func focused(_ b: FocusState<Bool>.Binding) -> some View { self }
    nonisolated public func focused<V: Hashable>(_ b: FocusState<V>.Binding, equals: V) -> some View { self }
    nonisolated public func fixedSize(horizontal: Bool, vertical: Bool) -> some View { self }
    nonisolated public func fixedSize() -> some View { self }
    nonisolated public func layoutPriority(_ d: Double) -> some View { self }
    nonisolated public func clipped(antialiased: Bool = false) -> some View { self }
    nonisolated public func clipShape<S: Shape>(_ s: S, style: FillStyle = FillStyle()) -> some View { self }
    nonisolated public func mask<V: View>(alignment: Alignment = .center, @ViewBuilder _ m: () -> V) -> some View { self }
    nonisolated public func aspectRatio(_ r: CGFloat? = nil, contentMode: ContentMode) -> some View { self }
    nonisolated public func scaledToFit() -> some View { self }
    nonisolated public func scaledToFill() -> some View { self }
    nonisolated public func monospacedDigit() -> some View { self }
    nonisolated public func contentTransition(_ c: ContentTransition) -> some View { self }
    nonisolated public func hidden() -> some View { self }
    nonisolated public func disabled(_ b: Bool) -> some View { self }
    nonisolated public func statusBarHidden(_ b: Bool = true) -> some View { self }
    nonisolated public func zIndex(_ d: Double) -> some View { self }
    nonisolated public func compositingGroup() -> some View { self }
    nonisolated public func drawingGroup(opaque: Bool = false) -> some View { self }
    nonisolated public func geometryGroup() -> some View { self }
    nonisolated public func colorScheme(_ c: ColorScheme) -> some View { self }
    nonisolated public func preferredColorScheme(_ c: ColorScheme?) -> some View { self }
    nonisolated public func labelsHidden() -> some View { self }
    nonisolated public func coordinateSpace(_ n: NamedCoordinateSpace) -> some View { self }
    nonisolated public func environment<V>(_ k: WritableKeyPath<EnvironmentValues, V>, _ v: V) -> some View { self }
    nonisolated public func environmentObject<O: ObservableObject>(_ o: O) -> some View { self }
    nonisolated public func preference<K: PreferenceKey>(key: K.Type, value: K.Value) -> some View { self }
    nonisolated public func onPreferenceChange<K: PreferenceKey>(_ k: K.Type, perform: @escaping (K.Value) -> Void) -> some View where K.Value: Equatable { self }
    nonisolated public func onGeometryChange<T: Equatable & Sendable>(for: T.Type, of t: @escaping @Sendable (GeometryProxy) -> T, action: @escaping (T) -> Void) -> some View { self }
    nonisolated public func onGeometryChange<T: Equatable & Sendable>(for: T.Type, of t: @escaping @Sendable (GeometryProxy) -> T, action: @escaping (T, T) -> Void) -> some View { self }
    nonisolated public func sheet<I: Identifiable, C: View>(item: Binding<I?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (I) -> C) -> some View { self }
    nonisolated public func sheet<C: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> C) -> some View { self }
    nonisolated public func fullScreenCover<I: Identifiable, C: View>(item: Binding<I?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (I) -> C) -> some View { self }
    nonisolated public func fullScreenCover<C: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> C) -> some View { self }
    nonisolated public func presentationDetents(_ d: Set<PresentationDetent>) -> some View { self }
    nonisolated public func interactiveDismissDisabled(_ b: Bool = true) -> some View { self }
    nonisolated public func task(priority: TaskPriority = .userInitiated, @_inheritActorContext _ a: sending @escaping @isolated(any) () async -> Void) -> some View { self }
    nonisolated public func task<T: Equatable>(id: T, priority: TaskPriority = .userInitiated, @_inheritActorContext _ a: sending @escaping @isolated(any) () async -> Void) -> some View { self }
}
public enum VerticalEdge: Int8, Sendable { case top, bottom }
