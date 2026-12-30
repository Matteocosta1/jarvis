@_exported import Metal
public typealias CFTimeInterval = Double
public func CACurrentMediaTime() -> CFTimeInterval { 0 }
open class CALayer { public init() {}; public var isOpaque = false, contentsScale: CGFloat = 1, backgroundColor: CGColor? }
public protocol CAMetalDrawable: MTLDrawable { var texture: any MTLTexture { get } }
open class CAMetalLayer: CALayer { public var device: (any MTLDevice)?, pixelFormat = MTLPixelFormat.bgra8Unorm, framebufferOnly = true, maximumDrawableCount = 3, colorspace: CGColorSpace?, drawableSize = CGSize.zero; public func nextDrawable() -> (any CAMetalDrawable)? { nil } }
public struct CAFrameRateRange { public init(minimum: Float, maximum: Float, preferred: Float? = nil) {} }
public struct Selector { public init(_ s: String) {} }
open class CADisplayLink { public init(target: Any, selector sel: Selector) {}; public var preferredFrameRateRange = CAFrameRateRange(minimum: 1, maximum: 2); public func add(to runloop: RunLoop, forMode mode: RunLoop.Mode) {}; public func invalidate() {}; public var timestamp: CFTimeInterval { 0 }; public var targetTimestamp: CFTimeInterval { 0 } }
