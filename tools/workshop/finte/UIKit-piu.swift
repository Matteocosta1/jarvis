// quello di UIKit che serve al Workshop
@MainActor public class UIScrollView: UIView {
    public enum ContentInsetAdjustmentBehavior: Int, Sendable { case automatic, never, always }
    public var contentInsetAdjustmentBehavior: ContentInsetAdjustmentBehavior = .automatic
    public var contentSize: CGSize = .zero
    public var bounces = true, isScrollEnabled = true, showsHorizontalScrollIndicator = true, showsVerticalScrollIndicator = true
    public var keyboardDismissMode: KeyboardDismissMode = .none
    public enum KeyboardDismissMode: Int, Sendable { case none, onDrag, interactive }
}
public struct UIBackgroundTaskIdentifier: Hashable, Sendable { public static let invalid = UIBackgroundTaskIdentifier() }
extension UIApplication {
    public nonisolated static let willTerminateNotification = Notification.Name("willTerminate")
    public var backgroundTimeRemaining: TimeInterval { 0 }
    @discardableResult public func beginBackgroundTask(withName: String? = nil, expirationHandler: (@MainActor @Sendable () -> Void)? = nil) -> UIBackgroundTaskIdentifier { UIBackgroundTaskIdentifier() }
    public func endBackgroundTask(_ i: UIBackgroundTaskIdentifier) {}
    public func open(_ u: URL, options: [String: Any] = [:], completionHandler: (@MainActor @Sendable (Bool) -> Void)? = nil) {}
    @discardableResult public func open(_ u: URL, options: [String: Any] = [:]) async -> Bool { true }
}
extension UIColor { public convenience init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { self.init() }; public static let black = UIColor(), white = UIColor() }
@MainActor public class UIPasteboard { public static let general = UIPasteboard(); public var string: String? }
