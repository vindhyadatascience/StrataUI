@_exported import Foundation

#if (os(macOS) || os(iOS) || os(tvOS) || os(visionOS)) && canImport(WebKit) && canImport(SwiftUI)
@_exported import WebKit
import SwiftUI
import Observation

/// Cross-platform observable page controller matching `TepCore.WebPage` on Apple platforms.
@MainActor
@Observable
public final class TepWebPage {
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

#if os(macOS) && !targetEnvironment(macCatalyst)
/// Native `WKWebView`-backed SwiftUI view on macOS 14+ matching `TepCore.WebView`.
public struct TepWebView: NSViewRepresentable {
    private let url: URL?
    private let html: String?
    private let baseURL: URL?
    private let page: TepWebPage?
    private var javaScriptEnabled: Bool

    public init(url: URL?, javaScriptEnabled: Bool = true) {
        self.url = url
        self.html = nil
        self.baseURL = nil
        self.page = nil
        self.javaScriptEnabled = javaScriptEnabled
    }

    public init(html: String, baseURL: URL? = nil, javaScriptEnabled: Bool = true) {
        self.url = nil
        self.html = html
        self.baseURL = baseURL
        self.page = nil
        self.javaScriptEnabled = javaScriptEnabled
    }

    public init(_ page: TepWebPage) {
        self.url = nil
        self.html = nil
        self.baseURL = nil
        self.page = page
        self.javaScriptEnabled = page.javaScriptEnabled
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }

    public func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = page?.javaScriptEnabled ?? javaScriptEnabled
        return WKWebView(frame: .zero, configuration: config)
    }

    public func updateNSView(_ webView: WKWebView, context: Context) {
        let targetURL = page?.url ?? url
        let targetHTML = page?.html ?? html
        let targetBase = page?.baseURL ?? baseURL
        let gen = page?.navigationGeneration ?? 0
        let signature = "\(gen)|\(targetURL?.absoluteString ?? "")|\(targetHTML ?? "")|\(targetBase?.absoluteString ?? "")"
        guard context.coordinator.lastSignature != signature else { return }
        context.coordinator.lastSignature = signature
        if let targetHTML {
            webView.loadHTMLString(targetHTML, baseURL: targetBase)
        } else if let targetURL {
            webView.load(URLRequest(url: targetURL))
        }
    }

    public final class Coordinator {
        var lastSignature: String = ""
    }
}
#elseif canImport(UIKit)
/// Native `WKWebView`-backed SwiftUI view on iOS/iPadOS/visionOS 17+ matching `TepCore.WebView`.
public struct TepWebView: UIViewRepresentable {
    private let url: URL?
    private let html: String?
    private let baseURL: URL?
    private let page: TepWebPage?
    private var javaScriptEnabled: Bool

    public init(url: URL?, javaScriptEnabled: Bool = true) {
        self.url = url
        self.html = nil
        self.baseURL = nil
        self.page = nil
        self.javaScriptEnabled = javaScriptEnabled
    }

    public init(html: String, baseURL: URL? = nil, javaScriptEnabled: Bool = true) {
        self.url = nil
        self.html = html
        self.baseURL = baseURL
        self.page = nil
        self.javaScriptEnabled = javaScriptEnabled
    }

    public init(_ page: TepWebPage) {
        self.url = nil
        self.html = nil
        self.baseURL = nil
        self.page = page
        self.javaScriptEnabled = page.javaScriptEnabled
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }

    public func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = page?.javaScriptEnabled ?? javaScriptEnabled
        return WKWebView(frame: .zero, configuration: config)
    }

    public func updateUIView(_ webView: WKWebView, context: Context) {
        let targetURL = page?.url ?? url
        let targetHTML = page?.html ?? html
        let targetBase = page?.baseURL ?? baseURL
        let gen = page?.navigationGeneration ?? 0
        let signature = "\(gen)|\(targetURL?.absoluteString ?? "")|\(targetHTML ?? "")|\(targetBase?.absoluteString ?? "")"
        guard context.coordinator.lastSignature != signature else { return }
        context.coordinator.lastSignature = signature
        if let targetHTML {
            webView.loadHTMLString(targetHTML, baseURL: targetBase)
        } else if let targetURL {
            webView.load(URLRequest(url: targetURL))
        }
    }

    public final class Coordinator {
        var lastSignature: String = ""
    }
}
#endif

#else
@_exported import TepCore

public typealias TepWebView = TepCore.WebView
public typealias TepWebPage = TepCore.WebPage

/// Lightweight non-Apple `WKWebViewConfiguration` drop-in compatibility type.
@MainActor
public final class WKWebViewConfiguration {
    public final class WebpagePreferences {
        public var allowsContentJavaScript: Bool = true
        public init() {}
    }

    public var defaultWebpagePreferences = WebpagePreferences()
    public init() {}
}

/// Lightweight non-Apple `WKNavigation` token.
@MainActor
public final class WKNavigation {
    public init() {}
}

/// Lightweight non-Apple `WKWebView` controller facade backed by `TepCore.WebPage`.
@MainActor
public final class WKWebView {
    public let configuration: WKWebViewConfiguration
    public let page: WebPage

    public init(frame: CGRect = .zero, configuration: WKWebViewConfiguration = WKWebViewConfiguration()) {
        _ = frame
        self.configuration = configuration
        self.page = WebPage(javaScriptEnabled: configuration.defaultWebpagePreferences.allowsContentJavaScript)
    }

    public var url: URL? { page.url }
    public var title: String? { page.title }
    public var isLoading: Bool { page.isLoading }

    @discardableResult
    public func load(_ request: URLRequest) -> WKNavigation? {
        page.load(request)
        return WKNavigation()
    }

    @discardableResult
    public func loadHTMLString(_ string: String, baseURL: URL?) -> WKNavigation? {
        page.load(html: string, baseURL: baseURL)
        return WKNavigation()
    }

    @discardableResult
    public func reload() -> WKNavigation? {
        page.reload()
        return WKNavigation()
    }

    public func stopLoading() {
        page.stopLoading()
    }
}
#endif
