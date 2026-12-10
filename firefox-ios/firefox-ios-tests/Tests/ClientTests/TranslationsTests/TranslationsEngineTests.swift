// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
import WebKit
// Ecosia: MockLogger for the engine page reload tests
import TestKit
@testable import Client

@MainActor
final class TranslationsEngineTests: XCTestCase {
    func test_bridgeTo_reusesBridgeForSameWebView() {
        let subject = createSubject()
        let pageWebView = WKWebView()

        let firstBridge = subject.bridge(to: pageWebView)
        let secondBridge = subject.bridge(to: pageWebView)

        XCTAssertTrue(
          firstBridge === secondBridge,
          "Expected bridge(to:) to reuse the same bridge instance for the same webview."
        )
    }

    func test_bridgeTo_createsDifferentBridgesForDifferentWebViews() {
        let subject = createSubject()
        let firstWebView = WKWebView()
        let secondWebView = WKWebView()

        let firstBridge = subject.bridge(to: firstWebView)
        let secondBridge = subject.bridge(to: secondWebView)

        XCTAssertFalse(
            firstBridge === secondBridge,
            "Expected bridge(to:) to create different bridge instances for different webviews."
        )
    }

    // Ecosia: The engine page is loaded again when its web content process ends, since
    // WebKit only reloads it once visible and on a device it is never in a window.
    func test_webContentProcessDidTerminate_reloadsEntrypoint() async {
        let schemeHandler = MockSchemeHandler()
        let logger = MockLogger()
        let subject = TranslationsEngine(schemeHandler: schemeHandler, logger: logger)
        await waitForEntrypointLoads(1, in: schemeHandler)

        subject.webViewWebContentProcessDidTerminate(WKWebView())
        await waitForEntrypointLoads(2, in: schemeHandler)

        XCTAssertEqual(entrypointLoads(in: schemeHandler), 2)
        XCTAssertEqual(logger.savedLevel, .warning)
        XCTAssertEqual(logger.savedCategory, .translations)
    }

    // Ecosia: A page that translates again after another page created its bridge gets its own
    // bridge back, and the bridge registers its message handlers again.
    func test_bridgeTo_reusedBridgeRegistersHandlersAgainAfterAnotherWebViewBridged() {
        let subject = createSubject()
        let firstController = SpyScriptHandlerUserContentController()
        let firstWebView = makeWebView(userContentController: firstController)
        let secondWebView = WKWebView()

        let firstBridge = subject.bridge(to: firstWebView)
        _ = subject.bridge(to: secondWebView)
        let firstBridgeAgain = subject.bridge(to: firstWebView)

        XCTAssertTrue(firstBridge === firstBridgeAgain)
        XCTAssertEqual(firstController.addedHandlers.count, 2)
        XCTAssertTrue(firstController.addedHandlers.allSatisfy { $0 === firstBridge })
    }

    // Ecosia: Reusing the bridge of the page that translated last registers its handlers again too.
    func test_bridgeTo_reusedBridgeRegistersHandlersAgainForSameWebView() {
        let subject = createSubject()
        let controller = SpyScriptHandlerUserContentController()
        let webView = makeWebView(userContentController: controller)

        _ = subject.bridge(to: webView)
        _ = subject.bridge(to: webView)

        XCTAssertEqual(controller.addedHandlers.count, 2)
    }

    // Ecosia: The engine web view joins the translating page's window, so WebKit keeps its process
    // running; out of a window iOS suspends it and translations time out after the app was in the background.
    func test_bridgeTo_attachesEngineWebViewToPageWindow() {
        let subject = createSubject()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let pageWebView = WKWebView()
        window.addSubview(pageWebView)

        _ = subject.bridge(to: pageWebView)

        XCTAssertEqual(engineWebViews(in: window).count, 1)
        XCTAssertTrue(engineWebViews(in: window).allSatisfy { $0.isHidden })
    }

    // Ecosia: The engine follows the page that translates into its window, e.g. another iPad window.
    func test_bridgeTo_movesEngineWebViewToWindowOfPageThatTranslates() {
        let subject = createSubject()
        let firstWindow = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let secondWindow = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let firstPageWebView = WKWebView()
        let secondPageWebView = WKWebView()
        firstWindow.addSubview(firstPageWebView)
        secondWindow.addSubview(secondPageWebView)

        _ = subject.bridge(to: firstPageWebView)
        _ = subject.bridge(to: secondPageWebView)

        XCTAssertEqual(engineWebViews(in: firstWindow).count, 0)
        XCTAssertEqual(engineWebViews(in: secondWindow).count, 1)
    }

    private func createSubject() -> TranslationsEngine {
        return TranslationsEngine(schemeHandler: MockSchemeHandler())
    }

    // Ecosia: Helpers for the engine page reload, handler registration and window tests
    private func engineWebViews(in window: UIWindow) -> [WKWebView] {
        return window.subviews.compactMap { $0 as? WKWebView }.filter { $0.navigationDelegate is TranslationsEngine }
    }

    private func makeWebView(userContentController: WKUserContentController) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = userContentController
        return WKWebView(frame: .zero, configuration: configuration)
    }

    private func entrypointLoads(in schemeHandler: MockSchemeHandler) -> Int {
        return schemeHandler.startedURLs.filter { $0.lastPathComponent == "TranslationsEngine.html" }.count
    }

    private func waitForEntrypointLoads(_ count: Int, in schemeHandler: MockSchemeHandler) async {
        for _ in 0..<100 where entrypointLoads(in: schemeHandler) < count {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
    }
}

// Ecosia: Records the script message handlers a bridge adds to a page web view
private final class SpyScriptHandlerUserContentController: WKUserContentController {
    var addedHandlers: [WKScriptMessageHandler] = []

    override func add(_ scriptMessageHandler: WKScriptMessageHandler, contentWorld world: WKContentWorld, name: String) {
        addedHandlers.append(scriptMessageHandler)
        super.add(scriptMessageHandler, contentWorld: world, name: name)
    }
}
