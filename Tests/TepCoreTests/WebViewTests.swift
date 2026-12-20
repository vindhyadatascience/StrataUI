import Foundation
import Testing
@testable import TepCore
@testable import TepGTK
@testable import TepWinUI
@testable import TepAndroid
import TepWebKit

@Suite("Cross-Platform Native WebView & TepWebKit (strata-y9f)")
struct WebViewTests {

    @Test("WebView mounts URL, HTML, and reactive @Observable WebPage updates cleanly")
    @MainActor
    func webViewStaticAndObservablePage() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        let page = WebPage(url: URL(string: "https://example.com/start")!)
        reconciler.mount(
            VStack {
                WebView(url: URL(string: "https://swift.org")!)
                    .webViewJavaScriptEnabled(false)
                WebView(html: "<h1>Hello TepUI</h1>", baseURL: URL(string: "https://example.com")!)
                WebView(page)
            }
        )

        let webWidgets = backend.widgets.values.filter { $0.descriptor.kind == .webView }
        #expect(webWidgets.count == 3)

        let staticURLWidget = try #require(webWidgets.first { $0.descriptor.properties.urlString == "https://swift.org" })
        #expect(staticURLWidget.descriptor.properties.webJavaScriptEnabled == false)

        let htmlWidget = try #require(webWidgets.first { $0.descriptor.properties.webHTML == "<h1>Hello TepUI</h1>" })
        #expect(htmlWidget.descriptor.properties.webBaseURL == "https://example.com")
        #expect(htmlWidget.descriptor.properties.webJavaScriptEnabled == true)

        let pageWidgetHandle = try #require(webWidgets.first { $0.descriptor.properties.urlString == "https://example.com/start" }?.handle)

        // Mutate @Observable WebPage -> reconciles live descriptor automatically
        page.load(html: "<p>Loaded dynamically</p>", baseURL: URL(string: "https://example.com/app")!)
        reconciler.flushIfNeeded()
        let updated = try #require(backend.widgets[pageWidgetHandle]?.descriptor.properties)
        #expect(updated.urlString == nil)
        #expect(updated.webHTML == "<p>Loaded dynamically</p>")
        #expect(updated.webBaseURL == "https://example.com/app")
    }

    @Test("All three non-Apple backends map .webView natively and serialize HTML/URL wire payloads")
    @MainActor
    func backendWebViewMappingsAndWirePayloads() {
        #expect(GTK4AdwaitaBackend.nativeWidgetName(for: .webView) == "WebKitWebView(WebKitGTK)")
        #expect(WinUI3Backend.nativeControlName(for: .webView) == "Microsoft.UI.Xaml.Controls.WebView2")
        #expect(ComposeBackend.nativeComposableName(for: .webView) == "android.webkit.WebView")

        var props = WidgetProperties()
        props.urlString = "https://example.com/page"
        props.webHTML = "<p>Hi</p>"
        props.webBaseURL = "https://example.com"
        props.webJavaScriptEnabled = false
        let desc = WidgetDescriptor(kind: .webView, properties: props)

        let winPayload = WinUIWidgetPayload(descriptor: desc)
        #expect(winPayload.kind == "webView")
        #expect(winPayload.urlString == "https://example.com/page")
        #expect(winPayload.webHTML == "<p>Hi</p>")
        #expect(winPayload.webBaseURL == "https://example.com")
        #expect(winPayload.webJavaScriptEnabled == false)

        let androidPayload = WireWidgetPayload(descriptor: desc)
        #expect(androidPayload.kind == "webView")
        #expect(androidPayload.urlString == "https://example.com/page")
        #expect(androidPayload.webHTML == "<p>Hi</p>")
        #expect(androidPayload.webBaseURL == "https://example.com")
        #expect(androidPayload.webJavaScriptEnabled == false)
    }

    @Test("TepWebKit exposes cross-platform TepWebPage & TepWebView")
    @MainActor
    func tepWebKitUmbrellaAPI() {
        let page = TepWebPage(url: URL(string: "https://example.org")!)
        #expect(page.url?.absoluteString == "https://example.org")
        page.load(html: "<b>Bold</b>")
        #expect(page.html == "<b>Bold</b>")
        #expect(page.url == nil)
        let _ = TepWebView(page)
    }
}
