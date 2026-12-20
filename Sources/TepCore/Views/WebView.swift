import Foundation
import Observation

// Cross-platform native WebView & WebPage API backed by:
// - Apple: WKWebView (via TepWebKit / WebKit)
// - Windows: Microsoft.UI.Xaml.Controls.WebView2
// - Android: android.webkit.WebView (via Compose AndroidView)
// - Linux: WebKitGTK (libwebkitgtk-6.0 loaded dynamically via dlopen, with graceful fallback)

/// Observable navigation and content controller for `WebView`.
@MainActor
@Observable
public final class WebPage {
    public var url: URL?
    public var html: String?
    public var baseURL: URL?
    public var title: String
    public var isLoading: Bool
    public var javaScriptEnabled: Bool
    public private(set) var navigationGeneration: Int = 0

    public init(
        url: URL? = nil,
        html: String? = nil,
        baseURL: URL? = nil,
        javaScriptEnabled: Bool = true
    ) {
        self.url = url
        self.html = html
        self.baseURL = baseURL
        self.title = url?.host ?? ""
        self.isLoading = false
        self.javaScriptEnabled = javaScriptEnabled
    }

    public func load(_ url: URL) {
        self.html = nil
        self.baseURL = nil
        self.url = url
        self.title = url.host ?? url.absoluteString
        self.navigationGeneration += 1
    }

    public func load(_ request: URLRequest) {
        if let requestURL = request.url {
            load(requestURL)
        }
    }

    public func load(html: String, baseURL: URL? = nil) {
        self.url = nil
        self.html = html
        self.baseURL = baseURL
        self.navigationGeneration += 1
    }

    public func reload() {
        self.navigationGeneration += 1
    }

    public func stopLoading() {
        self.isLoading = false
    }
}

/// Cross-platform native web browser view (`WKWebView` / `WebView2` / `android.webkit.WebView` / `WebKitGTK`).
public struct WebView: View {
    private let staticURL: URL?
    private let staticHTML: String?
    private let staticBaseURL: URL?
    private let page: WebPage?
    private var javaScriptEnabledOverride: Bool?

    nonisolated public init(url: URL?) {
        self.staticURL = url
        self.staticHTML = nil
        self.staticBaseURL = nil
        self.page = nil
        self.javaScriptEnabledOverride = nil
    }

    nonisolated public init(html: String, baseURL: URL? = nil) {
        self.staticURL = nil
        self.staticHTML = html
        self.staticBaseURL = baseURL
        self.page = nil
        self.javaScriptEnabledOverride = nil
    }

    @MainActor
    public init(_ page: WebPage) {
        self.staticURL = nil
        self.staticHTML = nil
        self.staticBaseURL = nil
        self.page = page
        self.javaScriptEnabledOverride = nil
    }

    nonisolated public func webViewJavaScriptEnabled(_ enabled: Bool) -> WebView {
        var copy = self
        copy.javaScriptEnabledOverride = enabled
        return copy
    }

    public var body: some View {
        let resolvedURL: String?
        let resolvedHTML: String?
        let resolvedBase: String?
        let resolvedTitle: String?
        let resolvedJS: Bool
        if let page {
            // Read tracked @Observable properties inside `body` so WebPage mutations auto-reconcile.
            _ = page.navigationGeneration
            resolvedURL = page.url?.absoluteString
            resolvedHTML = page.html
            resolvedBase = page.baseURL?.absoluteString
            resolvedTitle = page.title.isEmpty ? nil : page.title
            resolvedJS = javaScriptEnabledOverride ?? page.javaScriptEnabled
        } else {
            resolvedURL = staticURL?.absoluteString
            resolvedHTML = staticHTML
            resolvedBase = staticBaseURL?.absoluteString
            resolvedTitle = staticURL?.host
            resolvedJS = javaScriptEnabledOverride ?? true
        }
        return _WebViewLeaf(
            urlString: resolvedURL,
            html: resolvedHTML,
            baseURL: resolvedBase,
            title: resolvedTitle,
            javaScriptEnabled: resolvedJS
        )
    }
}

private struct _WebViewLeaf: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let urlString: String?
    let html: String?
    let baseURL: String?
    let title: String?
    let javaScriptEnabled: Bool

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.urlString = urlString
        props.webHTML = html
        props.webBaseURL = baseURL
        props.title = title
        props.webJavaScriptEnabled = javaScriptEnabled
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .webView, properties: props)
        )
    }
}
