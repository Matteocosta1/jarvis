@_exported import Foundation
public class CGColor { public init(gray: CGFloat, alpha: CGFloat) {} }
public class CGColorSpace { public init?(name: CFString) {}; public static let sRGB: CFString = "sRGB" as! CFString }
public typealias CFString = NSString
public func CGColorSpaceCreateDeviceRGB() -> CGColorSpace { fatalError() }
public enum CGBlendMode: Int32 { case normal, destinationOut }
public func CGColorSpaceCreateDeviceGray() -> CGColorSpace { fatalError() }
public enum CGImageAlphaInfo: UInt32 { case none = 0, premultipliedLast, premultipliedFirst }
public class CGContext {
    public init?(data: UnsafeMutableRawPointer?, width: Int, height: Int, bitsPerComponent: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: UInt32) {}
    public func setFillColor(gray: CGFloat, alpha: CGFloat) {}
    public func fill(_ r: CGRect) {}
    public func scaleBy(x: CGFloat, y: CGFloat) {}
    public func setBlendMode(_ m: CGBlendMode) {}
    public func setFillColor(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {}
    public func makeImage() -> CGImage? { nil }
    public var textPosition: CGPoint { get { .zero } set {} }
    public var data: UnsafeMutableRawPointer? { nil }
}

public typealias CFData = NSData
public typealias CFURL = NSURL
public class CGDataProvider { public init?(data: CFData) {} }
public struct CGBitmapInfo: OptionSet { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue }; public static let byteOrder32Little = CGBitmapInfo(rawValue: 2 << 12) }
public enum CGColorRenderingIntent: UInt32 { case defaultIntent }
public class CGImage { public init?(width: Int, height: Int, bitsPerComponent: Int, bitsPerPixel: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: CGBitmapInfo, provider: CGDataProvider, decode: UnsafePointer<CGFloat>?, shouldInterpolate: Bool, intent: CGColorRenderingIntent) {} }
