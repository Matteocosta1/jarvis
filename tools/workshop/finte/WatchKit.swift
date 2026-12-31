@_exported import SwiftUI
@MainActor public class WKInterfaceDevice { public class func current() -> WKInterfaceDevice { WKInterfaceDevice() }; public func play(_ h: WKHapticType) {}; public var screenBounds: CGRect { .zero }; public var isBatteryMonitoringEnabled = false; public var batteryLevel: Float { 1 } }
public enum WKHapticType: Int, Sendable { case notification, directionUp, directionDown, success, failure, retry, start, stop, click }
@MainActor public class WKApplication { public class func shared() -> WKApplication { WKApplication() } }
@MainActor public class WKExtension { public class func shared() -> WKExtension { WKExtension() } }
public struct TextFieldLink<L: View>: View { nonisolated public init(prompt: Text? = nil, @ViewBuilder label: () -> L, onSubmit: @escaping (String) -> Void) {}; public var body: Never { fatalError() } }
