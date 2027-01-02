@_exported import CoreGraphics
public protocol MTLResource: AnyObject {}
public protocol MTLBuffer: MTLResource { func contents() -> UnsafeMutableRawPointer; var length: Int { get } }
public protocol MTLTexture: MTLResource { func getBytes(_ pixelBytes: UnsafeMutableRawPointer, bytesPerRow: Int, from region: MTLRegion, mipmapLevel level: Int); func replace(region: MTLRegion, mipmapLevel level: Int, withBytes pixelBytes: UnsafeRawPointer, bytesPerRow: Int) }
public protocol MTLFunction: AnyObject {}
public protocol MTLLibrary: AnyObject { func makeFunction(name functionName: String) -> (any MTLFunction)? }
public protocol MTLRenderPipelineState: AnyObject {}
public protocol MTLDrawable: AnyObject {}
public class MTLCompileOptions { public init() {} }
public struct MTLResourceOptions: OptionSet { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let storageModeShared = MTLResourceOptions(rawValue: 0) }
public enum MTLPixelFormat: UInt { case invalid, r8Unorm, bgra8Unorm, stencil8 }
public protocol MTLDepthStencilState: AnyObject {}
public enum MTLCompareFunction: UInt { case always, notEqual }
public enum MTLStencilOperation: UInt { case keep, replace }
public class MTLStencilDescriptor { public init() {}; public var stencilCompareFunction = MTLCompareFunction.always, depthStencilPassOperation = MTLStencilOperation.keep }
public class MTLDepthStencilDescriptor { public init() {}; public var frontFaceStencil: MTLStencilDescriptor!, backFaceStencil: MTLStencilDescriptor! }
public enum MTLTextureType: UInt { case type2D, type2DMultisample }
public enum MTLBlendFactor: UInt { case one, oneMinusSourceAlpha, oneMinusDestinationAlpha }
public class MTLRenderPipelineColorAttachmentDescriptor { public var pixelFormat = MTLPixelFormat.r8Unorm, isBlendingEnabled = false, sourceRGBBlendFactor = MTLBlendFactor.one, sourceAlphaBlendFactor = MTLBlendFactor.one, destinationRGBBlendFactor = MTLBlendFactor.one, destinationAlphaBlendFactor = MTLBlendFactor.one }
public class MTLRenderPipelineColorAttachmentDescriptorArray { public subscript(i: Int) -> MTLRenderPipelineColorAttachmentDescriptor! { get { nil } set {} } }
public class MTLRenderPipelineDescriptor { public init() {}; public var rasterSampleCount = 1, stencilAttachmentPixelFormat = MTLPixelFormat.invalid; public var vertexFunction: (any MTLFunction)?, fragmentFunction: (any MTLFunction)?; public var colorAttachments: MTLRenderPipelineColorAttachmentDescriptorArray { fatalError() } }
public struct MTLTextureUsage: OptionSet { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let shaderRead = MTLTextureUsage(rawValue: 1), renderTarget = MTLTextureUsage(rawValue: 4) }
public enum MTLStorageMode: UInt { case shared, `private`, memoryless }
public class MTLTextureDescriptor { public init() {}; public var textureType = MTLTextureType.type2D, sampleCount = 1, pixelFormat = MTLPixelFormat.bgra8Unorm, width = 1, height = 1; public class func texture2DDescriptor(pixelFormat: MTLPixelFormat, width: Int, height: Int, mipmapped: Bool) -> MTLTextureDescriptor { fatalError() }; public var usage: MTLTextureUsage = [], storageMode = MTLStorageMode.shared }
public struct MTLRegion {}
public func MTLRegionMake2D(_ x: Int, _ y: Int, _ w: Int, _ h: Int) -> MTLRegion { MTLRegion() }
public protocol MTLDevice: AnyObject, Sendable {
    var name: String { get }
    func makeCommandQueue() -> (any MTLCommandQueue)?
    func makeLibrary(source: String, options: MTLCompileOptions?) throws -> any MTLLibrary
    func makeLibrary(source: String, options: MTLCompileOptions?) async throws -> any MTLLibrary
    func makeRenderPipelineState(descriptor: MTLRenderPipelineDescriptor) throws -> any MTLRenderPipelineState
    func makeRenderPipelineState(descriptor: MTLRenderPipelineDescriptor) async throws -> any MTLRenderPipelineState
    func makeBuffer(bytes pointer: UnsafeRawPointer, length: Int, options: MTLResourceOptions) -> (any MTLBuffer)?
    func makeBuffer(length: Int, options: MTLResourceOptions) -> (any MTLBuffer)?
    func makeTexture(descriptor: MTLTextureDescriptor) -> (any MTLTexture)?
    func supportsTextureSampleCount(_ n: Int) -> Bool
    func makeDepthStencilState(descriptor: MTLDepthStencilDescriptor) -> (any MTLDepthStencilState)?
}
public func MTLCreateSystemDefaultDevice() -> (any MTLDevice)? { nil }
public protocol MTLCommandQueue: AnyObject, Sendable { func makeCommandBuffer() -> (any MTLCommandBuffer)? }
public enum MTLLoadAction: UInt { case clear }
public enum MTLStoreAction: UInt { case store, dontCare, multisampleResolve }
public class MTLRenderPassStencilAttachmentDescriptor { public var texture: (any MTLTexture)?, loadAction = MTLLoadAction.clear, storeAction = MTLStoreAction.store, clearStencil: UInt32 = 0 }
public struct MTLClearColor { public init(red: Double, green: Double, blue: Double, alpha: Double) {} }
public class MTLRenderPassColorAttachmentDescriptor { public var resolveTexture: (any MTLTexture)?, texture: (any MTLTexture)?, loadAction = MTLLoadAction.clear, storeAction = MTLStoreAction.store, clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0) }
public class MTLRenderPassColorAttachmentDescriptorArray { public subscript(i: Int) -> MTLRenderPassColorAttachmentDescriptor! { get { nil } set {} } }
public class MTLRenderPassDescriptor { public init() {}; public var stencilAttachment: MTLRenderPassStencilAttachmentDescriptor! { get { nil } set {} }; public var colorAttachments: MTLRenderPassColorAttachmentDescriptorArray { fatalError() } }
public enum MTLPrimitiveType: UInt { case triangle, triangleStrip }
public protocol MTLRenderCommandEncoder: AnyObject {
    func setRenderPipelineState(_ s: any MTLRenderPipelineState)
    func setVertexBytes(_ b: UnsafeRawPointer, length: Int, index: Int)
    func setFragmentBytes(_ b: UnsafeRawPointer, length: Int, index: Int)
    func setVertexBuffer(_ b: (any MTLBuffer)?, offset: Int, index: Int)
    func setFragmentBuffer(_ b: (any MTLBuffer)?, offset: Int, index: Int)
    func setFragmentTexture(_ t: (any MTLTexture)?, index: Int)
    func drawPrimitives(type primitiveType: MTLPrimitiveType, vertexStart: Int, vertexCount: Int)
    func drawPrimitives(type primitiveType: MTLPrimitiveType, vertexStart: Int, vertexCount: Int, instanceCount: Int)
    func endEncoding()
    func setDepthStencilState(_ s: (any MTLDepthStencilState)?)
    func setStencilReferenceValue(_ v: UInt32)
}
public protocol MTLCommandBuffer: AnyObject {
    func makeRenderCommandEncoder(descriptor: MTLRenderPassDescriptor) -> (any MTLRenderCommandEncoder)?
    func addCompletedHandler(_ block: @escaping @Sendable (any MTLCommandBuffer) -> Void)
    func present(_ drawable: any MTLDrawable)
    func commit()
    var gpuStartTime: Double { get }
    var gpuEndTime: Double { get }
    func waitUntilCompleted()
    var error: (any Error)? { get }
}
