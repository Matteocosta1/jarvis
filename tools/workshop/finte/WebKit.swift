@_exported import UIKit
@MainActor public class WKNavigation: NSObject {}
@MainActor public class WKNavigationAction: NSObject { public var request: URLRequest { fatalError() }; public var navigationType: WKNavigationType { .other }; public var targetFrame: WKFrameInfo? { nil } }
@MainActor public class WKFrameInfo: NSObject { public var isMainFrame: Bool { true } }
public enum WKNavigationType: Int, Sendable { case linkActivated, formSubmitted, backForward, reload, formResubmitted, other = -1 }
public enum WKNavigationActionPolicy: Int, Sendable { case cancel, allow, download }
@MainActor public class WKScriptMessage: NSObject { public weak var webView: WKWebView?; public var body: Any { "" }; public var name: String { "" } }
@MainActor public protocol WKScriptMessageHandler: NSObjectProtocol { func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) }
@MainActor public protocol WKNavigationDelegate: NSObjectProtocol {}
public enum WKUserScriptInjectionTime: Int, Sendable { case atDocumentStart, atDocumentEnd }
@MainActor public class WKUserScript: NSObject { public init(source: String, injectionTime: WKUserScriptInjectionTime, forMainFrameOnly: Bool) {} }
@MainActor public class WKUserContentController: NSObject { public func add(_ h: any WKScriptMessageHandler, name: String) {}; public func removeScriptMessageHandler(forName: String) {}; public func addUserScript(_ s: WKUserScript) {}; public func removeAllUserScripts() {}; public func removeAllScriptMessageHandlers() {} }
@MainActor public class WKPreferences: NSObject { public var javaScriptCanOpenWindowsAutomatically = false }
@MainActor public class WKWebsiteDataStore: NSObject { public class func nonPersistent() -> WKWebsiteDataStore { WKWebsiteDataStore() }; public class func `default`() -> WKWebsiteDataStore { WKWebsiteDataStore() } }
@MainActor public class WKWebViewConfiguration: NSObject { public override init() {}; public var userContentController = WKUserContentController(); public var preferences = WKPreferences(); public var allowsInlineMediaPlayback = false; public var websiteDataStore = WKWebsiteDataStore() }
@MainActor public class WKWebView: UIView {
    public init(frame: CGRect, configuration: WKWebViewConfiguration) { super.init(frame: frame) }
    public required init?(coder: NSCoder) { nil }
    public weak var navigationDelegate: (any WKNavigationDelegate)?
    public var scrollView: UIScrollView { UIScrollView(frame: .zero) }
    public var configuration: WKWebViewConfiguration { WKWebViewConfiguration() }
    public var url: URL? { nil }
    public var isInspectable = false
    @discardableResult public func loadHTMLString(_ s: String, baseURL: URL?) -> WKNavigation? { nil }
    @discardableResult public func load(_ r: URLRequest) -> WKNavigation? { nil }
    public func evaluateJavaScript(_ s: String, completionHandler: (@MainActor @Sendable (Any?, (any Error)?) -> Void)? = nil) {}
    public func stopLoading() {}
}
