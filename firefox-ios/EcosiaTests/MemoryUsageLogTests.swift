// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import WebKit
import XCTest
@testable import Client
@testable import Ecosia

@MainActor
final class MemoryUsageLogTests: XCTestCase {

    override func setUp() async throws {
        try await super.setUp()
        DependencyHelperMock().bootstrapDependencies()
    }

    override func tearDown() async throws {
        DependencyHelperMock().reset()
        try await super.tearDown()
    }

    func testLogCountsTabsAndLiveWebViews() throws {
        // Given three tabs, one of them with a web view
        let profile = MockProfile()
        let tabManager = MockTabManager()
        tabManager.tabs = (0..<3).map { _ in Tab(profile: profile, windowUUID: .XCTestDefaultUUID) }
        tabManager.tabs[0].createWebview(configuration: WKWebViewConfiguration())
        let appDelegate = AppDelegate()
        appDelegate.windowManager = WindowManagerImplementation()
        appDelegate.windowManager.newBrowserWindowConfigured(AppWindowInfo(tabManager: tabManager), uuid: .XCTestDefaultUUID)
        let logger = MockLogger()

        // When
        appDelegate.ecosiaLogMemoryUsage(logger: logger)

        // Then
        let message = try XCTUnwrap(logger.savedMessage)
        XCTAssertTrue(message.hasSuffix("tabs 3, web views 1"), message)
        XCTAssertNotNil(message.range(of: #"app [1-9]\d* MB"#, options: .regularExpression), message)
    }

    func testFootprintFollowsAllocatedMemory() throws {
        // Given
        let size = 100 * 1_048_576
        let before = try XCTUnwrap(AppMemory.footprintInBytes)

        // When
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 16_384)
        defer { buffer.deallocate() }
        for offset in stride(from: 0, to: size, by: 4_096) {
            buffer.storeBytes(of: UInt8.random(in: 1...255), toByteOffset: offset, as: UInt8.self)
        }
        let after = try XCTUnwrap(AppMemory.footprintInBytes)

        // Then
        XCTAssertGreaterThan(Int(after) - Int(before), size * 8 / 10)
    }
}
