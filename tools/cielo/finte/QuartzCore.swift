@_exported import Metal
public typealias CFTimeInterval = Double
public func CACurrentMediaTime() -> CFTimeInterval { 0 }
open class CALayer { public init() {}; public var isOpaque = false, contentsScale: CGFloat = 1, backgroundColor: CGColor?, opacity: Float = 1, frame = CGRect.zero, sublayers: [CALayer]?, contents: Any?, allowsEdgeAntialiasing = false, speed: Float = 1, timeOffset: CFTimeInterval = 0, beginTime: CFTimeInterval = 0; public func addSublayer(_ l: CALayer) {}; public func insertSublayer(_ l: CALayer, below b: CALayer?) {}; public func removeFromSuperlayer() {}; public func convertTime(_ t: CFTimeInterval, from l: CALayer?) -> CFTimeInterval { t }; public func add(_ a: CAAnimation, forKey k: String?) {}; public func animation(forKey k: String) -> CAAnimation? { nil } }
public struct CAGradientLayerType: Sendable { public static let radial = CAGradientLayerType() }
open class CAGradientLayer: CALayer { public var type = CAGradientLayerType(), colors: [Any]?, locations: [NSNumber]?, startPoint = CGPoint.zero, endPoint = CGPoint.zero }
public struct CAMediaTimingFunctionName: Sendable { public static let easeInEaseOut = CAMediaTimingFunctionName() }
public class CAMediaTimingFunction { public init(name: CAMediaTimingFunctionName) {} }
open class CAAnimation { public init() {}; public var duration: CFTimeInterval = 0, autoreverses = false, repeatCount: Float = 0, timingFunction: CAMediaTimingFunction?, isRemovedOnCompletion = true, preferredFrameRateRange = CAFrameRateRange(minimum: 1, maximum: 2) }
open class CABasicAnimation: CAAnimation { public init(keyPath: String?) { super.init() }; public var fromValue: Any?, toValue: Any? }
public class CATransaction { public class func begin() {}; public class func commit() {}; public class func setDisableActions(_ f: Bool) {}; public class func setAnimationDuration(_ d: CFTimeInterval) {}; public class func setAnimationTimingFunction(_ f: CAMediaTimingFunction?) {} }
public protocol CAMetalDrawable: MTLDrawable { var texture: any MTLTexture { get } }
open class CAMetalLayer: CALayer { public var device: (any MTLDevice)?, pixelFormat = MTLPixelFormat.bgra8Unorm, framebufferOnly = true, maximumDrawableCount = 3, colorspace: CGColorSpace?, drawableSize = CGSize.zero; public func nextDrawable() -> (any CAMetalDrawable)? { nil } }
public struct CAFrameRateRange { public init(minimum: Float, maximum: Float, preferred: Float? = nil) {} }
public struct Selector { public init(_ s: String) {} }
open class CADisplayLink { public init(target: Any, selector sel: Selector) {}; public var isPaused = false; public var preferredFrameRateRange = CAFrameRateRange(minimum: 1, maximum: 2); public func add(to runloop: RunLoop, forMode mode: RunLoop.Mode) {}; public func invalidate() {}; public var timestamp: CFTimeInterval { 0 }; public var targetTimestamp: CFTimeInterval { 0 } }
