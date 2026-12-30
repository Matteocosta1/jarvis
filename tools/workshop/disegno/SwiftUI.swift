// SwiftUI in piccolo, che DISEGNA davvero (in SVG): solo GraphicsContext, Path, Color e le scritte, per vedere su Linux gli ologrammi
// veri dell'app. Le firme sono quelle di Apple.
@_exported import Foundation
@_exported import FoundationNetworking

public struct Color: Equatable, Hashable, Sendable {
    public var r, g, b, a: Double
    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) { r = red; g = green; b = blue; a = opacity }
    public init(white: Double, opacity: Double = 1) { r = white; g = white; b = white; a = opacity }
    public static let white = Color(white: 1), black = Color(white: 0), clear = Color(white: 0, opacity: 0)
    public func opacity(_ o: Double) -> Color { Color(red: r, green: g, blue: b, opacity: a * o) }
    var css: String { String(format: "rgba(%d,%d,%d,%.4f)", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()), a) }
}
public struct Gradient: Sendable { public struct Stop: Sendable { public var color: Color, location: CGFloat; public init(color: Color, location: CGFloat) { self.color = color; self.location = location } }
    var s: [Stop]; public init(colors: [Color]) { s = colors.enumerated().map { Stop(color: $0.element, location: colors.count < 2 ? 0 : CGFloat($0.offset) / CGFloat(colors.count - 1)) } }; public init(stops: [Stop]) { s = stops } }
public struct UnitPoint: Hashable, Sendable { public var x: CGFloat, y: CGFloat; public init(x: CGFloat, y: CGFloat) { self.x = x; self.y = y }
    public static let topLeading = UnitPoint(x: 0, y: 0), top = UnitPoint(x: 0.5, y: 0), topTrailing = UnitPoint(x: 1, y: 0), leading = UnitPoint(x: 0, y: 0.5), center = UnitPoint(x: 0.5, y: 0.5), trailing = UnitPoint(x: 1, y: 0.5), bottomLeading = UnitPoint(x: 0, y: 1), bottom = UnitPoint(x: 0.5, y: 1), bottomTrailing = UnitPoint(x: 1, y: 1) }
public struct Angle: Sendable { public var radians: Double; public static func radians(_ r: Double) -> Angle { Angle(radians: r) }; public static func degrees(_ d: Double) -> Angle { Angle(radians: d * .pi / 180) }; public static let zero = Angle(radians: 0) }
public struct HorizontalAlignment: Equatable, Sendable { let k: Int; public static let leading = HorizontalAlignment(k: 0), center = HorizontalAlignment(k: 1), trailing = HorizontalAlignment(k: 2) }
public struct FillStyle: Sendable { var eo: Bool; public init(eoFill: Bool = false, antialiased: Bool = true) { eo = eoFill } }
public enum CGLineCap: String, Sendable { case butt, round, square }
public enum CGLineJoin: String, Sendable { case miter, round, bevel }
public struct StrokeStyle: Sendable { public var lineWidth: CGFloat, lineCap: CGLineCap, lineJoin: CGLineJoin, dash: [CGFloat], dashPhase: CGFloat
    public init(lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, miterLimit: CGFloat = 10, dash: [CGFloat] = [], dashPhase: CGFloat = 0) { self.lineWidth = lineWidth; self.lineCap = lineCap; self.lineJoin = lineJoin; self.dash = dash; self.dashPhase = dashPhase } }
public enum RoundedCornerStyle: Sendable { case circular, continuous }

public struct Path: Equatable, Sendable {
    var d = ""; var pieno = false; var ultimo = CGPoint.zero
    static func n(_ v: CGFloat) -> String { let x = Double(v); return x.isFinite ? String(format: "%.2f", x) : { Path.guasti += 1; return "0" }() }
    nonisolated(unsafe) public static var guasti = 0                     // numeri non validi arrivati al disegno
    public init() {}
    public init(_ r: CGRect) { addRect(r) }
    public init(ellipseIn r: CGRect) { addEllipse(in: r) }
    public init(roundedRect r: CGRect, cornerRadius k: CGFloat, style: RoundedCornerStyle = .continuous) { addRoundedRect(in: r, cornerSize: CGSize(width: k, height: k)) }
    public var isEmpty: Bool { d.isEmpty }
    public mutating func move(to p: CGPoint) { d += "M\(Path.n(p.x)) \(Path.n(p.y))"; ultimo = p }
    public mutating func addLine(to p: CGPoint) { d += "L\(Path.n(p.x)) \(Path.n(p.y))"; ultimo = p }
    public mutating func closeSubpath() { d += "Z" }
    public mutating func addCurve(to p: CGPoint, control1 a: CGPoint, control2 b: CGPoint) { d += "C\(Path.n(a.x)) \(Path.n(a.y)) \(Path.n(b.x)) \(Path.n(b.y)) \(Path.n(p.x)) \(Path.n(p.y))"; ultimo = p }
    public mutating func addQuadCurve(to p: CGPoint, control a: CGPoint) { d += "Q\(Path.n(a.x)) \(Path.n(a.y)) \(Path.n(p.x)) \(Path.n(p.y))"; ultimo = p }
    public mutating func addRect(_ r: CGRect) { d += "M\(Path.n(r.minX)) \(Path.n(r.minY))h\(Path.n(r.width))v\(Path.n(r.height))h\(Path.n(-r.width))Z" }
    public mutating func addEllipse(in r: CGRect) { let a = Path.n(r.width / 2), b = Path.n(r.height / 2); d += "M\(Path.n(r.minX)) \(Path.n(r.midY))A\(a) \(b) 0 1 1 \(Path.n(r.maxX)) \(Path.n(r.midY))A\(a) \(b) 0 1 1 \(Path.n(r.minX)) \(Path.n(r.midY))Z" }
    public mutating func addRoundedRect(in r: CGRect, cornerSize s: CGSize, style: RoundedCornerStyle = .continuous) { let k = min(s.width, r.width / 2, r.height / 2), q = Path.n(k)
        d += "M\(Path.n(r.minX + k)) \(Path.n(r.minY))H\(Path.n(r.maxX - k))A\(q) \(q) 0 0 1 \(Path.n(r.maxX)) \(Path.n(r.minY + k))V\(Path.n(r.maxY - k))A\(q) \(q) 0 0 1 \(Path.n(r.maxX - k)) \(Path.n(r.maxY))H\(Path.n(r.minX + k))A\(q) \(q) 0 0 1 \(Path.n(r.minX)) \(Path.n(r.maxY - k))V\(Path.n(r.minY + k))A\(q) \(q) 0 0 1 \(Path.n(r.minX + k)) \(Path.n(r.minY))Z" }
    /// `clockwise` di SwiftUI è al contrario dello schermo: falso = in senso orario sullo schermo
    public mutating func addArc(center c: CGPoint, radius r: CGFloat, startAngle a: Angle, endAngle b: Angle, clockwise: Bool) {
        let passi = 40; var fine = b.radians; if !clockwise { while fine < a.radians { fine += 2 * .pi } } else { while fine > a.radians { fine -= 2 * .pi } }
        for i in 0...passi { let t = a.radians + (fine - a.radians) * Double(i) / Double(passi), p = CGPoint(x: c.x + r * cos(t), y: c.y + r * sin(t)); if i == 0 && d.isEmpty { move(to: p) } else { addLine(to: p) } } }
    public mutating func addPath(_ p: Path) { d += p.d }
    public mutating func addLines(_ l: [CGPoint]) { for (i, p) in l.enumerated() { if i == 0 { move(to: p) } else { addLine(to: p) } } }
}
public struct Font: Sendable { public struct Weight: Hashable, Sendable { let v: Int; public static let regular = Weight(v: 400), medium = Weight(v: 500), semibold = Weight(v: 600), bold = Weight(v: 700), heavy = Weight(v: 800), light = Weight(v: 300) }
    public enum Design: Sendable { case `default`, monospaced, rounded, serif }
    var corpo: CGFloat = 12, peso = Weight.regular, mono = false
    public static func system(size: CGFloat, weight: Weight? = nil, design: Design? = nil) -> Font { Font(corpo: size, peso: weight ?? .regular, mono: design == .monospaced) } }
public struct Text { var s: String, f = Font(), c = Color.white, tr: CGFloat = 0; public init(_ s: String) { self.s = s }; public init(verbatim s: String) { self.s = s }
    public func font(_ f: Font?) -> Text { var t = self; if let f { t.f = f }; return t }; public func foregroundStyle(_ c: Color) -> Text { var t = self; t.c = c; return t }; public func tracking(_ k: CGFloat) -> Text { var t = self; t.tr = k; return t }
    var largo: CGFloat { CGFloat(s.count) * (f.corpo * (f.mono ? 0.6 : 0.52) + tr) } }

public final class Foglio { public var svg = "", defs = "", n = 0; public init() {} }
public struct GraphicsContext {
    public enum BlendMode: Sendable { case normal, plusLighter, screen, destinationOut }
    public enum Shading { case color(Color), linearGradient(Gradient, startPoint: CGPoint, endPoint: CGPoint), radialGradient(Gradient, center: CGPoint, startRadius: CGFloat, endRadius: CGFloat) }
    public struct Filter: Sendable { public static func blur(radius: CGFloat) -> Filter { Filter() }; public static func shadow(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> Filter { Filter() } }
    public struct ResolvedText { let t: Text; public func measure(in s: CGSize) -> CGSize { CGSize(width: t.largo, height: t.f.corpo * 1.2) } }
    public struct ResolvedImage { public let size = CGSize.zero }
    let foglio: Foglio; public var opacity = 1.0, blendMode = BlendMode.normal; var tr = "", ritaglio = ""
    public init(_ f: Foglio) { foglio = f }
    private var stile: String { (blendMode == .plusLighter ? "mix-blend-mode:plus-lighter;" : blendMode == .screen ? "mix-blend-mode:screen;" : "") + (opacity < 1 ? "opacity:\(opacity);" : "") }
    private func colore(_ s: Shading) -> String {
        switch s {
        case .color(let c): return c.css
        case .linearGradient(let g, let a, let b): foglio.n += 1; foglio.defs += "<linearGradient id=\"g\(foglio.n)\" gradientUnits=\"userSpaceOnUse\" x1=\"\(Path.n(a.x))\" y1=\"\(Path.n(a.y))\" x2=\"\(Path.n(b.x))\" y2=\"\(Path.n(b.y))\">\(g.s.map { "<stop offset=\"\(Path.n($0.location))\" stop-color=\"\($0.color.css)\"/>" }.joined())</linearGradient>"; return "url(#g\(foglio.n))"
        case .radialGradient(let g, let c, _, let r): foglio.n += 1; foglio.defs += "<radialGradient id=\"g\(foglio.n)\" gradientUnits=\"userSpaceOnUse\" cx=\"\(Path.n(c.x))\" cy=\"\(Path.n(c.y))\" r=\"\(Path.n(r))\">\(g.s.map { "<stop offset=\"\(Path.n($0.location))\" stop-color=\"\($0.color.css)\"/>" }.joined())</radialGradient>"; return "url(#g\(foglio.n))"
        }
    }
    private func metti(_ t: String) { foglio.svg += "<g style=\"\(stile)\"\(tr.isEmpty ? "" : " transform=\"\(tr)\"")\(ritaglio)>\(t)</g>\n" }
    public func fill(_ p: Path, with s: Shading, style: FillStyle = FillStyle()) { guard !p.isEmpty else { return }; metti("<path d=\"\(p.d)\" fill=\"\(colore(s))\"\(style.eo ? " fill-rule=\"evenodd\"" : "")/>") }
    public func stroke(_ p: Path, with s: Shading, lineWidth: CGFloat = 1) { stroke(p, with: s, style: StrokeStyle(lineWidth: lineWidth)) }
    public func stroke(_ p: Path, with s: Shading, style z: StrokeStyle) { guard !p.isEmpty else { return }
        metti("<path d=\"\(p.d)\" fill=\"none\" stroke=\"\(colore(s))\" stroke-width=\"\(Path.n(z.lineWidth))\" stroke-linecap=\"\(z.lineCap.rawValue)\" stroke-linejoin=\"\(z.lineJoin.rawValue)\"\(z.dash.isEmpty ? "" : " stroke-dasharray=\"\(z.dash.map { Path.n($0) }.joined(separator: " "))\"")/>") }
    public func draw(_ t: Text, at p: CGPoint, anchor a: UnitPoint = .center) { let x = p.x - (a.x - 0.5) * 0, y = p.y + t.f.corpo * (0.36 - (a.y - 0.5) * 1.2), k = a.x < 0.25 ? "start" : a.x > 0.75 ? "end" : "middle"
        let s = t.s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        metti("<text x=\"\(Path.n(x))\" y=\"\(Path.n(y))\" font-size=\"\(Path.n(t.f.corpo))\" font-weight=\"\(t.f.peso.v)\" font-family=\"\(t.f.mono ? "DejaVu Sans Mono, monospace" : "DejaVu Sans, sans-serif")\" fill=\"\(t.c.css)\" text-anchor=\"\(k)\" textLength=\"\(Path.n(t.largo))\" lengthAdjust=\"spacingAndGlyphs\">\(s)</text>") }
    public func draw(_ t: ResolvedText, at p: CGPoint, anchor a: UnitPoint = .center) { draw(t.t, at: p, anchor: a) }
    public func resolve(_ t: Text) -> ResolvedText { ResolvedText(t: t) }
    public mutating func translateBy(x: CGFloat, y: CGFloat) { tr += "translate(\(x),\(y))" }
    public mutating func scaleBy(x: CGFloat, y: CGFloat) { tr += "scale(\(x),\(y))" }
    public mutating func rotate(by a: Angle) { tr += "rotate(\(a.radians * 180 / .pi))" }
    public mutating func addFilter(_ f: Filter) {}
    public mutating func clip(to p: Path, style: FillStyle = FillStyle()) { foglio.n += 1; foglio.defs += "<clipPath id=\"c\(foglio.n)\"><path d=\"\(p.d)\"/></clipPath>"; ritaglio = " clip-path=\"url(#c\(foglio.n))\"" }
    public func drawLayer(content: (inout GraphicsContext) throws -> Void) rethrows { var g = self; try content(&g) }
}
