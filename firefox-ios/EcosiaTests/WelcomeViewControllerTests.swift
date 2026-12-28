// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

@MainActor
final class WelcomeViewControllerTests: XCTestCase {

    private let delegate = MockWelcomeDelegate()

    func testFlagsAlreadyFetched_doesNotWait() async {
        let sut = makeSUT(timeout: 60)

        await sut.waitForFeatureFlags()

        XCTAssertTrue(sut.featureFlagsReady)
    }

    func testFlagsArrive_releasesTheWaitBeforeTheTimeout() async {
        delegate.fetchesFeatureFlagsImmediately = false
        let sut = makeSUT(timeout: 60)
        let released = expectation(description: "released")
        Task {
            await sut.waitForFeatureFlags()
            released.fulfill()
        }
        await Task.yield()
        XCTAssertFalse(sut.featureFlagsReady)

        delegate.featureFlagsFetched?()

        await fulfillment(of: [released], timeout: 1)
    }

    func testFlagsNeverArrive_releasesTheWaitAfterTheTimeout() async {
        delegate.fetchesFeatureFlagsImmediately = false
        let sut = makeSUT(timeout: 0.2)

        await sut.waitForFeatureFlags()

        XCTAssertFalse(sut.featureFlagsReady)
    }

    func testCancelledWait_returnsBeforeTheTimeout() async {
        delegate.fetchesFeatureFlagsImmediately = false
        let sut = makeSUT(timeout: 60)
        let released = expectation(description: "released")
        let task = Task {
            await sut.waitForFeatureFlags()
            released.fulfill()
        }
        await Task.yield()

        task.cancel()

        await fulfillment(of: [released], timeout: 1)
        XCTAssertFalse(sut.featureFlagsReady)
    }

    private func makeSUT(timeout: TimeInterval) -> WelcomeViewController {
        let sut = WelcomeViewController(delegate: delegate, windowUUID: .XCTestDefaultUUID, featureFlagsTimeout: timeout)
        sut.loadViewIfNeeded()
        return sut
    }
}
