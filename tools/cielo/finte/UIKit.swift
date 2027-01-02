@_exported import QuartzCore
extension NSAttributedString.Key { public static let font = NSAttributedString.Key("NSFont") }
extension NSCoder {}
@MainActor open class UIResponder: NSObject { open func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {} }
@MainActor public class UITouch: NSObject { public func location(in v: UIView?) -> CGPoint { .zero } }
@MainActor public class UIEvent: NSObject { public var allTouches: Set<UITouch>? { nil } }
public class UIColor: @unchecked Sendable { public static let clear = UIColor(); public init() {}; public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {}; public var cgColor: CGColor { fatalError() }; public func withAlphaComponent(_ a: CGFloat) -> UIColor { self } }
public class UIFont { public struct Weight: Sendable { public static let bold = Weight(), semibold = Weight() }; public class func monospacedSystemFont(ofSize: CGFloat, weight: Weight) -> UIFont { UIFont() }; public var capHeight: CGFloat { 0 } }
@MainActor public class UITraitCollection { public var displayScale: CGFloat { 3 } }
@MainActor public class UIWindow: UIView {}
@MainActor open class UIView: UIResponder {
    public init(frame: CGRect) { super.init() }
    public required init?(coder: NSCoder) { super.init() }
    open class var layerClass: AnyClass { CALayer.self }
    public var layer: CALayer { CALayer() }
    public var isOpaque = true, backgroundColor: UIColor?, isMultipleTouchEnabled = false, isAccessibilityElement = false, accessibilityIdentifier: String?, isUserInteractionEnabled = true, clipsToBounds = false
    public var bounds = CGRect.zero
    public var window: UIWindow? { nil }
    public var traitCollection: UITraitCollection { UITraitCollection() }
    open func layoutSubviews() {}
    open func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { true }
    open func didMoveToWindow() {}
    open func setNeedsLayout() {}
    public func addGestureRecognizer(_ g: UIGestureRecognizer) {}
}
@MainActor public protocol UIGestureRecognizerDelegate: AnyObject { func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool }
@MainActor open class UIGestureRecognizer: NSObject { public enum State: Int { case possible, began, changed, ended, cancelled, failed }; public init(target: Any?, action: Selector?) { super.init() }; public weak var delegate: (any UIGestureRecognizerDelegate)?; public var state: State { .began }; public var numberOfTouches: Int { 1 }; public var view: UIView? { nil }; public func location(in v: UIView?) -> CGPoint { .zero } }
public struct UIScrollTypeMask: OptionSet { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let continuous = UIScrollTypeMask(rawValue: 2) }
public class UIPanGestureRecognizer: UIGestureRecognizer { public var maximumNumberOfTouches = 1, allowedScrollTypesMask: UIScrollTypeMask = []; public func translation(in v: UIView?) -> CGPoint { .zero } }
public class UITapGestureRecognizer: UIGestureRecognizer {}
public class UIPinchGestureRecognizer: UIGestureRecognizer { public var scale: CGFloat = 1 }
@MainActor public class UIApplication: NSObject { public static let shared = UIApplication(); public enum State: Int { case active, background }; public var applicationState: State { .active }; public var isIdleTimerDisabled = false; public nonisolated static let didEnterBackgroundNotification = Notification.Name("a"), willEnterForegroundNotification = Notification.Name("b") }
@MainActor public enum UIAccessibility { public static var isReduceMotionEnabled: Bool { false } }
extension NotificationCenter { public func addObserver(_ observer: Any, selector aSelector: Selector, name: NSNotification.Name?, object: Any?) {} }
