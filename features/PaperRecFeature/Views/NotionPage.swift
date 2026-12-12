import AppKit
import WebKit

@MainActor
final class NotionPage: NSObject, WKUIDelegate {
    static let home = URL(string: "https://app.notion.com/")!
    let view: WKWebView

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.applicationNameForUserAgent = "Version/18.0 Safari/605.1.15"
        view = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        view.uiDelegate = self
        view.allowsBackForwardNavigationGestures = true
        view.load(URLRequest(url: Self.home))
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        if let host = url.host(), OnlineSite.sameSite(host, "notion.com") || OnlineSite.sameSite(host, "notion.so") { webView.load(navigationAction.request) }
        else { NSWorkspace.shared.open(url) }
        return nil
    }
}
