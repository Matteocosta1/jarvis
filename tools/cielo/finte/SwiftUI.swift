@_exported import UIKit
@_exported import Combine
@MainActor @preconcurrency public protocol View { associatedtype Body: View; @ViewBuilder @MainActor @preconcurrency var body: Self.Body { get } }
extension Never: View { public var body: Never { fatalError() } }
public struct Vuota: View { public init() {}; public var body: Never { fatalError() } }
public struct EmptyView: View { public init() {}; public var body: Never { fatalError() } }
public struct TupleView<T>: View { public var value: T; public init(_ v: T) { value = v }; public var body: Never { fatalError() } }
public struct Forse<A: View, B: View>: View { public var body: Never { fatalError() } }
extension Optional: View where Wrapped: View { public var body: Never { fatalError() } }
@resultBuilder public struct ViewBuilder {
    public static func buildExpression<C: View>(_ c: C) -> C { c }
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<C: View>(_ c: C) -> C { c }
    public static func buildBlock<each C: View>(_ c: repeat each C) -> TupleView<(repeat each C)> { TupleView((repeat each c)) }
    public static func buildIf<C: View>(_ c: C?) -> C? { c }
    public static func buildEither<A: View, B: View>(first: A) -> Forse<A, B> { Forse() }
    public static func buildEither<A: View, B: View>(second: B) -> Forse<A, B> { Forse() }
}
public protocol ShapeStyle: Sendable {}
public struct Color: ShapeStyle, View, Hashable { public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {}; public static let white = Color(red: 1, green: 1, blue: 1), black = Color(red: 1, green: 1, blue: 1), clear = Color(red: 1, green: 1, blue: 1); public func opacity(_ o: Double) -> Color { self }; public var body: Never { fatalError() } }
extension ShapeStyle where Self == Color { public static var white: Color { .init(red: 1, green: 1, blue: 1) }; public static var clear: Color { .init(red: 1, green: 1, blue: 1) } }
public struct UnitPoint: Hashable, Sendable { public init(x: CGFloat, y: CGFloat) {}; public static let top = UnitPoint(x: 0, y: 0), center = UnitPoint(x: 0, y: 0), leading = UnitPoint(x: 0, y: 0), trailing = UnitPoint(x: 0, y: 0) }
public struct RadialGradient: ShapeStyle, View { public init(colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {}; public var body: Never { fatalError() } }
public struct Font: Sendable { public struct Weight: Sendable { public static let bold = Weight(), semibold = Weight(), medium = Weight(), heavy = Weight(), regular = Weight() }; public enum Design: Sendable { case `default`, monospaced }; public static func system(size: CGFloat, weight: Weight? = nil, design: Design? = nil) -> Font { Font() } }
public struct Text: View { public init<S: StringProtocol>(_ s: S) {}; public func font(_ f: Font?) -> Text { self }; public func tracking(_ t: CGFloat) -> Text { self }; public func foregroundStyle<S: ShapeStyle>(_ s: S) -> Text { self }; public var body: Never { fatalError() } }
public struct Path: Sendable { public init() {}; public init(ellipseIn: CGRect) {}; public mutating func move(to: CGPoint) {}; public mutating func addLine(to: CGPoint) {}; public mutating func closeSubpath() {}; public var isEmpty: Bool { true } }
public struct StrokeStyle: Sendable { public init(lineWidth: CGFloat = 1, lineCap: Cap = .butt, lineJoin: Join = .miter, miterLimit: CGFloat = 10, dash: [CGFloat] = [], dashPhase: CGFloat = 0) {}; public enum Cap: Sendable { case butt, round }; public enum Join: Sendable { case miter, round } }
public protocol Shape: Sendable, View { nonisolated func path(in rect: CGRect) -> Path }
extension Shape { public var body: Vuota { Vuota() } 
    public func fill<S: ShapeStyle>(_ s: S) -> some View { Vuota() }
    public func stroke<S: ShapeStyle>(_ s: S, lineWidth: CGFloat = 1) -> some View { Vuota() }
    public func stroke<S: ShapeStyle>(_ s: S, style: StrokeStyle) -> some View { Vuota() } }
public protocol InsettableShape: Shape {}
extension InsettableShape { public func strokeBorder<S: ShapeStyle>(_ s: S, lineWidth: CGFloat = 1) -> some View { Vuota() } }
public struct Rectangle: InsettableShape { public init() {}; public func path(in r: CGRect) -> Path { Path() } }
public struct Circle: InsettableShape { public init() {}; public func path(in r: CGRect) -> Path { Path() } }
public struct Capsule: InsettableShape { public init() {}; public func path(in r: CGRect) -> Path { Path() } }
public struct RoundedRectangle: InsettableShape { public init(cornerRadius: CGFloat) {}; public func path(in r: CGRect) -> Path { Path() } }
public struct HorizontalAlignment: Sendable { public static let leading = HorizontalAlignment(), center = HorizontalAlignment(), trailing = HorizontalAlignment() }
public struct VerticalAlignment: Sendable { public static let top = VerticalAlignment(), center = VerticalAlignment(), bottom = VerticalAlignment(), firstTextBaseline = VerticalAlignment() }
public struct Alignment: Sendable { public static let topLeading = Alignment(), topTrailing = Alignment(), leading = Alignment(), center = Alignment() }
public struct VStack<C: View>: View { public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct HStack<C: View>: View { public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct ZStack<C: View>: View { public init(alignment: Alignment = .center, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct Group<C: View>: View { public init(@ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct Spacer: View { public init(minLength: CGFloat? = nil) {}; public var body: Never { fatalError() } }
public struct Button<L: View>: View { public init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> L) {}; public var body: Never { fatalError() } }
public struct ForEach<D: RandomAccessCollection, ID: Hashable, C: View>: View { public init(_ d: D, id: KeyPath<D.Element, ID>, @ViewBuilder content: @escaping (D.Element) -> C) {}; public var body: Never { fatalError() } }
extension ForEach where D.Element: Identifiable, ID == D.Element.ID { public init(_ d: D, @ViewBuilder content: @escaping (D.Element) -> C) {} }
public struct Axis { public struct Set: OptionSet, Sendable { public let rawValue: Int8; public init(rawValue: Int8) { self.rawValue = rawValue }; public static let vertical = Set(rawValue: 1), horizontal = Set(rawValue: 2) } }
public struct ViewThatFits<C: View>: View { public init(in axes: Axis.Set = [.vertical, .horizontal], @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct ScrollViewProxy { public func scrollTo<ID: Hashable>(_ id: ID, anchor: UnitPoint? = nil) {} }
public struct ScrollViewReader<C: View>: View { public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> C) {}; public var body: Never { fatalError() } }
public struct ScrollView<C: View>: View { public init(_ axes: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct GridItem: Sendable { public enum Size: Sendable { case fixed(CGFloat), flexible(minimum: CGFloat = 10, maximum: CGFloat = .infinity) }; public init(_ size: Size = .flexible(), spacing: CGFloat? = nil, alignment: Alignment? = nil) {} }
public struct LazyVGrid<C: View>: View { public init(columns: [GridItem], alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct GraphicsContext { public struct Shading { public static func color(_ c: Color) -> Shading { Shading() } }; public func stroke(_ p: Path, with: Shading, lineWidth: CGFloat = 1) {}; public func stroke(_ p: Path, with: Shading, style: StrokeStyle) {}; public func fill(_ p: Path, with: Shading) {}; public func draw(_ t: Text, at: CGPoint, anchor: UnitPoint = .center) {} }
public struct Canvas: View { public init(opaque: Bool = false, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) {}; public var body: Never { fatalError() } }
public struct Animation: Sendable, Equatable { public func delay(_ d: TimeInterval) -> Animation { self }; public static func easeOut(duration: TimeInterval) -> Animation { Animation() } }
@MainActor public func withAnimation<R>(_ a: Animation? = nil, _ body: () throws -> R) rethrows -> R { try body() }
public struct AnyTransition { public static let opacity = AnyTransition(); public static func offset(x: CGFloat = 0, y: CGFloat = 0) -> AnyTransition { AnyTransition() }; public func combined(with: AnyTransition) -> AnyTransition { self } }
public struct EdgeInsets: Sendable { public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) {} }
public struct Edge { public struct Set: OptionSet, Sendable { public let rawValue: Int8; public init(rawValue: Int8) { self.rawValue = rawValue }; public static let top = Set(rawValue: 1), leading = Set(rawValue: 2), bottom = Set(rawValue: 4), trailing = Set(rawValue: 8), horizontal = Set(rawValue: 10), vertical = Set(rawValue: 5), all = Set(rawValue: 15) } }
public struct ViewDimensions { public subscript(g: VerticalAlignment) -> CGFloat { 0 } }
public protocol ButtonStyle {}
public struct AccessibilityTraits: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let isSelected = AccessibilityTraits(rawValue: 1), isButton = AccessibilityTraits(rawValue: 2) }
public struct AccessibilityChildBehavior { public static let ignore = AccessibilityChildBehavior(), combine = AccessibilityChildBehavior(), contain = AccessibilityChildBehavior() }
extension View {
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View { self }
    public func ignoresSafeArea() -> some View { self }
    public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View { self }
    public func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View { self }
    public func background<V: View>(_ v: V, alignment: Alignment = .center) -> some View { self }
    public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { self }
    public func overlay<V: View>(_ v: V, alignment: Alignment = .center) -> some View { self }
    public func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { self }
    public func padding(_ e: Edge.Set = .all, _ l: CGFloat? = nil) -> some View { self }
    public func padding(_ e: EdgeInsets) -> some View { self }
    public func foregroundStyle<S: ShapeStyle>(_ s: S) -> some View { self }
    public func lineLimit(_ n: Int?) -> some View { self }
    public func minimumScaleFactor(_ f: CGFloat) -> some View { self }
    public func font(_ f: Font?) -> some View { self }
    public func tracking(_ f: CGFloat) -> some View { self }
    public func lineSpacing(_ f: CGFloat) -> some View { self }
    public func contentShape<S: Shape>(_ s: S) -> some View { self }
    public func buttonStyle<S: ButtonStyle>(_ s: S) -> some View { self }
    public func opacity(_ o: Double) -> some View { self }
    public func scaleEffect(_ s: CGFloat) -> some View { self }
    public func animation<V: Equatable>(_ a: Animation?, value: V) -> some View { self }
    public func allowsHitTesting(_ b: Bool) -> some View { self }
    public func accessibilityHidden(_ b: Bool) -> some View { self }
    public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View { self }
    public func accessibilityLabel<S: StringProtocol>(_ s: S) -> some View { self }
    public func accessibilityHint<S: StringProtocol>(_ s: S) -> some View { self }
    public func accessibilityAddTraits(_ t: AccessibilityTraits) -> some View { self }
    public func shadow(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View { self }
    public func transition(_ t: AnyTransition) -> some View { self }
    public func alignmentGuide(_ g: VerticalAlignment, computeValue: @escaping (ViewDimensions) -> CGFloat) -> some View { self }
    public func onTapGesture(count: Int = 1, perform: @escaping () -> Void) -> some View { self }
    public func id<ID: Hashable>(_ id: ID) -> some View { self }
    public func onAppear(perform: (() -> Void)? = nil) -> some View { self }
    public func onChange<V: Equatable>(of v: V, initial: Bool = false, _ a: @escaping (V, V) -> Void) -> some View { self }
    public func fixedSize(horizontal: Bool, vertical: Bool) -> some View { self }
    public func fixedSize() -> some View { self }
    public func clipped() -> some View { self }
}
public struct ProposedViewSize: Sendable { public var width: CGFloat?, height: CGFloat?; public init(width: CGFloat?, height: CGFloat?) { self.width = width; self.height = height }; public static let unspecified = ProposedViewSize(width: nil, height: nil) }
public struct LayoutSubview { public func sizeThatFits(_ p: ProposedViewSize) -> CGSize { .zero }; public func place(at: CGPoint, anchor: UnitPoint = .top, proposal: ProposedViewSize) {} }
public struct LayoutSubviews: RandomAccessCollection { public var startIndex: Int { 0 }; public var endIndex: Int { 0 }; public subscript(i: Int) -> LayoutSubview { LayoutSubview() } }
public protocol Layout: Sendable { associatedtype Cache = Void; typealias Subviews = LayoutSubviews; nonisolated func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize; nonisolated func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) }
extension Layout { @MainActor public func callAsFunction<V: View>(@ViewBuilder _ content: () -> V) -> some View { Vuota() } }
@propertyWrapper @MainActor public struct ObservedObject<O: ObservableObject> { public init(wrappedValue: O) { self.wrappedValue = wrappedValue }; public var wrappedValue: O }
@MainActor @preconcurrency public protocol UIViewRepresentable: View where Body == Never { associatedtype UIViewType: UIView; associatedtype Coordinator = Void; typealias Context = UIViewRepresentableContext<Self>; func makeUIView(context: Context) -> UIViewType; func updateUIView(_ v: UIViewType, context: Context); static func dismantleUIView(_ v: UIViewType, coordinator: Coordinator) }
extension UIViewRepresentable { public var body: Never { fatalError() }; public static func dismantleUIView(_ v: UIViewType, coordinator: Coordinator) {} }
public struct UIViewRepresentableContext<R: UIViewRepresentable> {}
// ── per gli Occhi
@propertyWrapper @MainActor public struct State<V> { public init(wrappedValue: V) {}; public init(initialValue: V) {}; public var wrappedValue: V { get { fatalError() } nonmutating set {} }; public var projectedValue: Binding<V> { fatalError() } }
extension State where V: ExpressibleByNilLiteral { public init() {} }
@propertyWrapper @dynamicMemberLookup public struct Binding<V> { public init() {}; public var wrappedValue: V { get { fatalError() } nonmutating set {} }; public var projectedValue: Binding<V> { self }; public subscript<S>(dynamicMember k: WritableKeyPath<V, S>) -> Binding<S> { fatalError() } }
@propertyWrapper @MainActor public struct StateObject<O: ObservableObject> { public init(wrappedValue: @autoclosure @escaping () -> O) {}; public var wrappedValue: O { fatalError() } }
@propertyWrapper public struct GestureState<V> { public init(wrappedValue: V) {}; public var wrappedValue: V { fatalError() }; public var projectedValue: GestureState<V> { self } }
@propertyWrapper public struct AppStorage<V> { public init(wrappedValue: V, _ k: String) {}; public var wrappedValue: V { get { fatalError() } nonmutating set {} } }
@propertyWrapper public struct Environment<V> { public init(_ k: KeyPath<EnvironmentValues, V>) {}; public var wrappedValue: V { fatalError() } }
public struct EnvironmentValues { public var sezioneDietro: Bool { false } }
extension Color { public static let red = Color(red: 1, green: 0, blue: 0), orange = Color(red: 1, green: 0, blue: 0) }
extension ShapeStyle where Self == Color { public static var red: Color { .init(red: 1, green: 1, blue: 1) }; public static var black: Color { .init(red: 1, green: 1, blue: 1) } }
extension UnitPoint { public static let bottom = UnitPoint(x: 0, y: 0) }
extension Alignment { public static let top = Alignment(), bottom = Alignment(), trailing = Alignment(), bottomTrailing = Alignment() }
public struct Image: View { public init(systemName: String) {}; public var body: Never { fatalError() } }
extension Shape { public func trim(from: CGFloat = 0, to: CGFloat = 1) -> some Shape { self }; public func fill(style: FillStyle = FillStyle()) -> some View { Vuota() }; public func stroke(style: StrokeStyle) -> some View { Vuota() } }
public struct FillStyle: Sendable { public init(eoFill: Bool = false) {} }
extension Path: Shape { public func path(in r: CGRect) -> Path { self }; public mutating func addCurve(to: CGPoint, control1: CGPoint, control2: CGPoint) {}; public mutating func addQuadCurve(to: CGPoint, control: CGPoint) {}; public mutating func addEllipse(in: CGRect) {}; public mutating func addLines(_ l: [CGPoint]) {}; public mutating func addPath(_ p: Path) {}; public func strokedPath(_ s: StrokeStyle) -> Path { self }; public func union(_ o: Path, eoFill: Bool = false) -> Path { self }; public func applying(_ t: CGAffineTransform) -> Path { self } }
public struct CGAffineTransform: Sendable { public init(scaleX: CGFloat, y: CGFloat) {} }
public struct Angle: Sendable { public static func degrees(_ d: Double) -> Angle { Angle() }; public static func radians(_ d: Double) -> Angle { Angle() } }
public protocol TimelineSchedule {}
public struct PeriodicTimelineSchedule: TimelineSchedule {}
extension TimelineSchedule where Self == PeriodicTimelineSchedule { public static func periodic(from: Date, by: TimeInterval) -> PeriodicTimelineSchedule { PeriodicTimelineSchedule() } }
public struct TimelineViewDefaultContext { public var date: Date { Date() } }
public struct TimelineView<S: TimelineSchedule, C: View>: View { public init(_ s: S, @ViewBuilder content: @escaping (TimelineViewDefaultContext) -> C) {}; public var body: Never { fatalError() } }
@MainActor @preconcurrency public protocol Gesture<Value> { associatedtype Value }
public struct Transaction {}
public struct MagnifyGesture: Gesture { public struct Value: Equatable, Sendable { public var magnification: CGFloat { 1 } }; public init() {} }
public struct DragGesture: Gesture { public struct Value: Equatable, Sendable { public var location: CGPoint { .zero } }; public init(minimumDistance: CGFloat = 10) {} }
extension Gesture { public func onChanged(_ a: @escaping (Value) -> Void) -> Gestito<Value> { Gestito() }; public func onEnded(_ a: @escaping (Value) -> Void) -> Gestito<Value> { Gestito() }; public func updating<S>(_ s: GestureState<S>, body: @escaping (Value, inout S, inout Transaction) -> Void) -> Gestito<Value> { Gestito() } }
public struct Gestito<Value>: Gesture {}
public protocol CoordinateSpaceProtocol {}
public struct GlobalCoordinateSpace: CoordinateSpaceProtocol {}
extension CoordinateSpaceProtocol where Self == GlobalCoordinateSpace { public static var global: GlobalCoordinateSpace { GlobalCoordinateSpace() } }
public struct GeometryProxy: Sendable { public var size: CGSize { .zero }; public func frame(in c: some CoordinateSpaceProtocol) -> CGRect { .zero } }
public struct ContentTransition: Sendable { public static let opacity = ContentTransition(), identity = ContentTransition(); public static func numericText(countsDown: Bool = false) -> ContentTransition { ContentTransition() } }
extension Animation { public static func spring(duration: TimeInterval = 0.5, bounce: Double = 0) -> Animation { Animation() }; public static func linear(duration: TimeInterval) -> Animation { Animation() }; public static func easeIn(duration: TimeInterval) -> Animation { Animation() } }
@MainActor public func withAnimation<R>(_ a: Animation? = nil, _ body: () throws -> R, completion: @escaping () -> Void) rethrows -> R { try body() }
extension AnyTransition { public static func move(edge: Edge.Lato) -> AnyTransition { AnyTransition() }; public static func scale(scale: CGFloat) -> AnyTransition { AnyTransition() } }
extension Edge { public enum Lato { case top, bottom, leading, trailing } }
extension View {
    public func gesture<G: Gesture>(_ g: G) -> some View { self }
    public func onTapGesture(count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol, perform: @escaping (CGPoint) -> Void) -> some View { self }
    public func onGeometryChange<T: Equatable & Sendable>(for: T.Type, of t: @escaping @Sendable (GeometryProxy) -> T, action: @escaping (T) -> Void) -> some View { self }
    public func clipShape<S: Shape>(_ s: S) -> some View { self }
    public func monospacedDigit() -> some View { self }
    public func contentTransition(_ c: ContentTransition) -> some View { self }
    public func hidden() -> some View { self }
    public func disabled(_ b: Bool) -> some View { self }
    public func rotationEffect(_ a: Angle) -> some View { self }
    public func statusBarHidden(_ b: Bool = true) -> some View { self }
    public func zIndex(_ d: Double) -> some View { self }
    public func sheet<I: Identifiable, C: View>(item: Binding<I?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (I) -> C) -> some View { self }
    public func task(priority: TaskPriority = .userInitiated, _ a: @escaping @Sendable @MainActor () async -> Void) -> some View { self }
    public func task<T: Equatable>(id: T, priority: TaskPriority = .userInitiated, _ a: @escaping @Sendable @MainActor () async -> Void) -> some View { self }
    public func onChange<V: Equatable>(of v: V, initial: Bool = false, _ a: @escaping () -> Void) -> some View { self }
    public func onDisappear(perform: (() -> Void)? = nil) -> some View { self }
    public func accessibilityAction(_ a: @escaping () -> Void) -> some View { self }
    public func compositingGroup() -> some View { self }
}
extension AnyTransition { public static let identity = AnyTransition(); public func animation(_ a: Animation?) -> AnyTransition { self }; public static func asymmetric(insertion: AnyTransition, removal: AnyTransition) -> AnyTransition { insertion } }
