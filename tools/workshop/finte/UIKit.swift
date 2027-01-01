@_exported import QuartzCore
extension NSAttributedString.Key { public static let font = NSAttributedString.Key("NSFont") }
extension NSCoder {}
@MainActor open class UIResponder: NSObject { open func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {} }
@MainActor public class UITouch: NSObject { public func location(in v: UIView?) -> CGPoint { .zero }; public var view: UIView? { nil } }
@MainActor public class UIEvent: NSObject { public var allTouches: Set<UITouch>? { nil } }
public class UIColor { public init() {}; public static let clear = UIColor(), systemRed = UIColor(), systemGreen = UIColor(), systemOrange = UIColor(); public func setFill() {} }
public class UIImage: NSObject { public func jpegData(compressionQuality: CGFloat) -> Data? { nil } }
public class UIGraphicsImageRendererFormat { public init() {}; public var scale: CGFloat = 1 }
public class UIGraphicsImageRendererContext { public func fill(_ r: CGRect) {} }
public class UIGraphicsImageRenderer { public init(size: CGSize, format: UIGraphicsImageRendererFormat) {}; public func image(actions: (UIGraphicsImageRendererContext) -> Void) -> UIImage { UIImage() } }
public class UIFont { public struct Weight: Sendable { public static let bold = Weight(), semibold = Weight() }; public class func monospacedSystemFont(ofSize: CGFloat, weight: Weight) -> UIFont { UIFont() }; public var capHeight: CGFloat { 0 } }
@MainActor public class UITraitCollection { public var displayScale: CGFloat { 3 } }
@MainActor public class UIWindowScene: UIResponder {}
@MainActor open class UIViewController: UIResponder { open func convert(_ p: CGPoint, from v: UIView?) -> CGPoint { p };}
@MainActor public class UIWindow: UIView { public struct Level: Sendable { public init(rawValue: Double) {} }; public init(windowScene: UIWindowScene) { super.init(frame: .zero) }; public required init?(coder: NSCoder) { nil }; public var windowScene: UIWindowScene? { nil }; public var windowLevel = Level(rawValue: 0); public var rootViewController: UIViewController? }
@MainActor open class UIView: UIResponder { open func convert(_ p: CGPoint, from v: UIView?) -> CGPoint { p };
    public init(frame: CGRect) { super.init() }
    public required init?(coder: NSCoder) { super.init() }
    open class var layerClass: AnyClass { CALayer.self }
    public var layer: CALayer { CALayer() }
    public var isOpaque = true, backgroundColor: UIColor?, isMultipleTouchEnabled = false, isAccessibilityElement = false, accessibilityIdentifier: String?, isUserInteractionEnabled = true
    public var bounds = CGRect.zero
    public var alpha: CGFloat = 1, isHidden = false
    public var window: UIWindow? { nil }
    public var traitCollection: UITraitCollection { UITraitCollection() }
    open func layoutSubviews() {}
    open func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { true }
    public var superview: UIView? { nil }
    open func didMoveToWindow() {}
    open func setNeedsLayout() {}
    public func addGestureRecognizer(_ g: UIGestureRecognizer) {}
}
@MainActor public protocol UIGestureRecognizerDelegate: AnyObject { func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool }
@MainActor open class UIGestureRecognizer: NSObject { public enum State: Int { case possible, began, changed, ended, cancelled, failed }; public init(target: Any?, action: Selector?) { super.init() }; public weak var delegate: (any UIGestureRecognizerDelegate)?; public var state = State.began; public var numberOfTouches: Int { 1 }; public var view: UIView? { nil }; open func location(in v: UIView?) -> CGPoint { .zero }
    public var isEnabled = true, cancelsTouchesInView = true, delaysTouchesBegan = false, delaysTouchesEnded = true
    open func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {}; open func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {}; open func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {}; open func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {}
    open func reset() {} }
public struct UIScrollTypeMask: OptionSet { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let continuous = UIScrollTypeMask(rawValue: 2) }
open class UIPanGestureRecognizer: UIGestureRecognizer { public var maximumNumberOfTouches = 1, allowedScrollTypesMask: UIScrollTypeMask = []; public func translation(in v: UIView?) -> CGPoint { .zero }; public func velocity(in v: UIView?) -> CGPoint { .zero } }
public class UITapGestureRecognizer: UIGestureRecognizer {}
public class UIPinchGestureRecognizer: UIGestureRecognizer { public var scale: CGFloat = 1 }
@MainActor public class UIApplication: NSObject { public static let shared = UIApplication(); public enum State: Int { case active, background }; public var applicationState: State { .active }; public var isIdleTimerDisabled = false; public nonisolated static let didEnterBackgroundNotification = Notification.Name("a"), willEnterForegroundNotification = Notification.Name("b") }
@MainActor public enum UIAccessibility { public static var isReduceMotionEnabled: Bool { false } }
extension NotificationCenter { public func addObserver(_ observer: Any, selector aSelector: Selector, name: NSNotification.Name?, object: Any?) {} }

extension UIApplication { @discardableResult public func perform(_ s: Selector) -> Unmanaged<AnyObject>? { nil } }
// per le prove del robot (ramo claude/tocco-dopo)
@MainActor public class UIScene: UIResponder {}
extension UIApplication { public var connectedScenes: Set<UIResponder> { [] } }
extension UIWindowScene { public var windows: [UIWindow] { [] } }
extension UIResponder { public var isFirstResponder: Bool { false } }
extension UIView { public var subviews: [UIView] { [] } }
@MainActor public protocol UITextInputTraits: NSObjectProtocol {}
@MainActor public protocol UIKeyInput: UITextInputTraits { func insertText(_ text: String); var hasText: Bool { get } }
extension UIResponder { public static let keyboardDidShowNotification = Notification.Name("a"), keyboardDidChangeFrameNotification = Notification.Name("b"), keyboardDidHideNotification = Notification.Name("c"); public static let keyboardFrameEndUserInfoKey = "k"; @discardableResult public func resignFirstResponder() -> Bool { false } }
extension NSValue { public var cgRectValue: CGRect { .zero } }
extension UIApplication { @discardableResult public func sendAction(_ a: Selector, to: Any?, from: Any?, for e: UIEvent?) -> Bool { false } }
