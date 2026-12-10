import NoteCraftKit
import UIKit
import WebKit

/// Forwards messages from the preview page without the page holding on to the controller.
final class PreviewMessageProxy: NSObject, WKScriptMessageHandler {
    weak var controller: MarkdownPreviewViewController?

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated {
            controller?.handleMessage(message.body)
        }
    }
}

/// Shows a Markdown document as rendered page; links to the web open in the browser.
final class MarkdownPreviewViewController: UIViewController, WKNavigationDelegate {
    private let messageProxy = PreviewMessageProxy()
    private(set) var webView: WKWebView!
    private(set) var renderedHTML = ""
    var openURL: (URL) -> Void = { UIApplication.shared.open($0) }

    override func loadView() {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(messageProxy, name: MarkdownPage.messageHandlerName)
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = self
        webView.isOpaque = false
        webView.accessibilityLabel = L10n.Editor.preview
        messageProxy.controller = self
        self.webView = webView
        view = webView
    }

    /// Renders `text` with the colors of `theme`; images from the internet load only when the settings allow it.
    func display(text: String, theme: Theme, codeFontName: String, loadsExternalImages: Bool) {
        loadViewIfNeeded()
        let renderer = MarkdownRenderer(loadsExternalImages: loadsExternalImages, allowsTaskToggling: false, localImageSource: { _ in "" })
        let body = renderer.render(text).html
        let styleSheet = MarkdownStyleSheet(theme: theme, printTheme: .paper, codeFontName: codeFontName.isEmpty ? nil : codeFontName)
        let html = MarkdownPage.previewHTML(body: body, css: styleSheet.css, nonce: UUID().uuidString, allowsExternalImages: loadsExternalImages)
        webView.backgroundColor = theme.background.uiColor
        webView.scrollView.backgroundColor = theme.background.uiColor
        renderedHTML = html
        webView.loadHTMLString(html, baseURL: nil)
    }

    /// Opens web and mail links of the page outside the app; other messages of the page are ignored.
    func handleMessage(_ body: Any) {
        guard let message = body as? [String: Any], message["type"] as? String == "link",
              let address = message["href"] as? String, let url = Self.externalURL(for: address) else { return }
        openURL(url)
    }

    /// The address for links that open outside the app: web and mail links, or `www.` addresses.
    static func externalURL(for address: String) -> URL? {
        if let url = URL(string: address), let scheme = url.scheme?.lowercased(), ["http", "https", "mailto"].contains(scheme) {
            return url
        }
        if address.lowercased().hasPrefix("www.") {
            return URL(string: "https://" + address)
        }
        return nil
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        navigationAction.navigationType == .other ? .allow : .cancel
    }
}
