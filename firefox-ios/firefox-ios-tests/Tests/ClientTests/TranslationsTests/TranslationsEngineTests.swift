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

    // Ecosia: A page that translates again after another page created its bridge still gets its own bridge.
    func test_bridgeTo_reusesBridgeAfterAnotherWebViewBridged() {
        let subject = createSubject()
        let firstWebView = WKWebView()
        let secondWebView = WKWebView()

        let firstBridge = subject.bridge(to: firstWebView)
        _ = subject.bridge(to: secondWebView)
        let firstBridgeAgain = subject.bridge(to: firstWebView)

        XCTAssertTrue(firstBridge === firstBridgeAgain)
    }

    private func createSubject() -> TranslationsEngine {
        return TranslationsEngine(schemeHandler: MockSchemeHandler())
    }

    // Ecosia: Helpers for the engine page reload test
    private func entrypointLoads(in schemeHandler: MockSchemeHandler) -> Int {
        return schemeHandler.startedURLs.filter { $0.lastPathComponent == "TranslationsEngine.html" }.count
    }

    private func waitForEntrypointLoads(_ count: Int, in schemeHandler: MockSchemeHandler) async {
        for _ in 0..<100 where entrypointLoads(in: schemeHandler) < count {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
    }
}
