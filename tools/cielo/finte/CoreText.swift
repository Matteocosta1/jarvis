@_exported import CoreGraphics
public typealias CFAttributedString = NSAttributedString
public class CTLine {}
public let kCTForegroundColorAttributeName: CFString = "x" as! CFString
public func CTLineCreateWithAttributedString(_ a: CFAttributedString) -> CTLine { CTLine() }
public func CTLineGetTypographicBounds(_ line: CTLine, _ ascent: UnsafeMutablePointer<CGFloat>?, _ descent: UnsafeMutablePointer<CGFloat>?, _ leading: UnsafeMutablePointer<CGFloat>?) -> Double { 0 }
public func CTLineDraw(_ line: CTLine, _ context: CGContext) {}
