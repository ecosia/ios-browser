// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import WebKit
// Ecosia: Logs when the engine page has to be reloaded
import Common

@MainActor
/* Ecosia: The engine is its web view's navigation delegate, to reload its page after a crash
final class TranslationsEngine {
*/
final class TranslationsEngine: NSObject, WKNavigationDelegate {
    /// A single WKWebView managed by the engine.
    private let webView: WKWebView
    // Ecosia: Logs when the engine page has to be reloaded
    private let logger: Logger
    /// Keep bridges alive as long as their webviews exist.
    private let bridges = NSMapTable<WKWebView, Bridge>(
        keyOptions: [.weakMemory],
        valueOptions: [.strongMemory]
    )

    /// Handler names and JS receive function used by the endpoints.
    /// These are used in `TranslationsEntrypoint.js` and `TranslationsEngine.js`
    /// These will be called from JS to deliver messages.
    /// e.g., `window.webkit.messageHandlers.left.postMessage(...)`
    private enum BridgeConfig {
        static let pageHandlerName   = "left"
        static let engineHandlerName = "right"
        static let receiveFunction   = "window.receive"
    }

    /* Ecosia: Takes a logger for the engine page reloads
    init(schemeHandler: WKURLSchemeHandler = TranslationsSchemeHandler()) {
    */
    init(schemeHandler: WKURLSchemeHandler = TranslationsSchemeHandler(),
         logger: Logger = DefaultLogger.shared) {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(
            schemeHandler,
            forURLScheme: TranslationsSchemeHandler.scheme
        )

        self.webView = WKWebView(frame: .zero, configuration: config)
        // Ecosia: The engine is its web view's navigation delegate, to reload its page after a crash
        self.logger = logger
        super.init()
        self.webView.navigationDelegate = self
        self.webView.isHidden = true

        #if targetEnvironment(simulator)
        /// Allow Safari Web Inspector only when running in simulator.
        /// Requires to toggle `show features for web developers` in
        /// Safari > Settings > Advanced menu.
        if #available(iOS 16.4, *) {
            self.webView.isInspectable = true
        }
        /// NOTE:  The webview needs to be in the view tree to show up in the safari inspector.
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.addSubview(self.webView)
        }
        #endif

        loadEntrypointHTML()
    }

    /// Creates or reuses a bridge between the engine's webview and a page webview.
    func bridge(to pageWebView: WKWebView) -> Bridge {
        // Ecosia: Keeps the engine running while this page translates
        attachToWindow(of: pageWebView)
        if let existing = bridges.object(forKey: pageWebView) {
            // Ecosia: The engine has one message handler for every page, held by the page's
            // bridge that was created last. Take it back, or the engine answers that page and
            // this translation times out (translate in a tab, then another, then the first again).
            existing.registerScriptHandlers()
            return existing
        }

        let pageEndpoint = WebViewBridgeEndpoint(
            webView: pageWebView,
            handlerName: BridgeConfig.pageHandlerName,
            contentWorld: .defaultClient,
            receiveFunction: BridgeConfig.receiveFunction
        )

        let engineEndpoint = WebViewBridgeEndpoint(
            webView: self.webView,
            handlerName: BridgeConfig.engineHandlerName,
            contentWorld: .page,
            receiveFunction: BridgeConfig.receiveFunction
        )

        let bridge = Bridge(portA: pageEndpoint, portB: engineEndpoint)
        bridges.setObject(bridge, forKey: pageWebView)
        return bridge
    }

    /// Load the initial entrypoint for the engine.
    /// NOTE: This is loaded via the custom scheme defined in `TranslationsSchemeHandler` to avoid
    /// any security errors or CORS errors when loading other assets or workers.
    private func loadEntrypointHTML() {
        let appURL = URL(string: "translations://app/TranslationsEngine.html")!
        webView.load(URLRequest(url: appURL))
    }

    // Ecosia: WebKit keeps a web view's process running only while the view is in a window and
    // the app is in the foreground. Out of a window, iOS suspends the engine's process seconds
    // after each message, and translations started after the app was in the background never
    // finished. Keep the hidden engine in the translating page's window, as upstream only does
    // on the simulator (where suspending a process fails, so the bug doesn't show there).
    private func attachToWindow(of pageWebView: WKWebView) {
        guard let window = pageWebView.window, webView.window !== window else { return }
        window.addSubview(webView)
    }

    // Ecosia: iOS ends the engine's web content process, often while the app is in the
    // background. WebKit reloads a crashed page only once it is visible, and on a device the
    // engine web view is in no window until a page translates, so later translations could time
    // out until the app was restarted. Reload the engine page ourselves.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        logger.log(
            "Translations engine web content process ended; reloading the engine page",
            level: .warning,
            category: .translations
        )
        loadEntrypointHTML()
    }
}
