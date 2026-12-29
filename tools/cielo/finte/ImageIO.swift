@_exported import CoreGraphics
public class CGImageDestination {}
public func CGImageDestinationCreateWithURL(_ url: CFURL, _ type: CFString, _ count: Int, _ options: NSDictionary?) -> CGImageDestination? { nil }
public func CGImageDestinationAddImage(_ d: CGImageDestination, _ i: CGImage, _ p: NSDictionary?) {}
public func CGImageDestinationFinalize(_ d: CGImageDestination) -> Bool { false }
