// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
import Common
import Shared
@testable import Client

@MainActor
final class EcosiaContentBlockerTests: XCTestCase {
    private var featureFlags: MockNimbusFeatureFlags!
    private var originalFetcher: AdBlockerListFetcherProtocol!

    override func setUp() async throws {
        try await super.setUp()
        featureFlags = MockNimbusFeatureFlags()
        // The ad blocker is off in these tests
        featureFlags.enabledFlags = []
        DependencyHelperMock().bootstrapDependencies(injectedFeatureFlagProvider: featureFlags)
        originalFetcher = ContentBlocker.shared.adBlockerListFetcher
    }

    override func tearDown() async throws {
        UserDefaults.standard.removeObject(forKey: ASAdBlockerListFetcher.adBlockerRecordID)
        ContentBlocker.shared.adBlockerListFetcher = originalFetcher
        DependencyHelperMock().reset()
        featureFlags = nil
        originalFetcher = nil
        try await super.tearDown()
    }

    // With the ad blocker off, nothing is downloaded from Mozilla or compiled.
    func testReloadAdBlockerList_whenAdBlockerFlagOff_doesNotFetchList() async {
        let mock = MockAdBlockerListFetcher(jsonToReturn: Self.validRuleJSON)
        ContentBlocker.shared.adBlockerListFetcher = mock

        await ContentBlocker.shared.reloadAdBlockerList()

        XCTAssertEqual(mock.fetchCallCount, 0)
        XCTAssertNil(UserDefaults.standard.string(forKey: ASAdBlockerListFetcher.adBlockerRecordID))
    }

    // Clearing the safelist (Clear Private Data) must not download the list either.
    func testClearSafelist_whenAdBlockerFlagOff_doesNotFetchList() async {
        let mock = MockAdBlockerListFetcher(jsonToReturn: Self.validRuleJSON)
        ContentBlocker.shared.adBlockerListFetcher = mock

        let clearExpectation = XCTestExpectation(description: "clearSafelist completed")
        ContentBlocker.shared.clearSafelist { clearExpectation.fulfill() }
        await fulfillment(of: [clearExpectation], timeout: 5)

        XCTAssertEqual(mock.fetchCallCount, 0)
    }

    private static let validRuleJSON = """
    [{"trigger":{"url-filter":".*ads.*"},"action":{"type":"block"}}]
    """
}
