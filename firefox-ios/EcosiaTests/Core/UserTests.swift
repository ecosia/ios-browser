// swiftlint:disable force_try
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Ecosia
import XCTest

final class UserTests: XCTestCase, @unchecked Sendable {
    override func setUp() {
        try? FileManager.default.removeItem(at: FileManager.user)
        // User.shared is process-global; other suites (e.g. NewsTests) leave state on it.
        User.shared = User()
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: FileManager.user)
    }

    func testFirstTime() {
        let expect = expectation(description: "")
        XCTAssertTrue(User.shared.firstTime)
        let analyticsId = User.shared.analyticsId
        User.shared.firstTime = false
        User.queue.async {
            let user = User()
            XCTAssertEqual(analyticsId, user.analyticsId)
            XCTAssertFalse(user.firstTime)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testResetToFreshInstall() {
        let analyticsId = User.shared.analyticsId
        User.shared.firstTime = false
        User.shared.searchCount = 5

        User.resetToFreshInstall()

        XCTAssertTrue(User.shared.firstTime)
        XCTAssertEqual(User.shared.searchCount, 0)
        XCTAssertNotEqual(User.shared.analyticsId, analyticsId)
        User.queue.sync {
            XCTAssertTrue(User().firstTime, "The old user was written back")
        }
    }

    func testInstall() {
        let date = Date()
        try? FileManager.default.removeItem(at: FileManager.user)
        XCTAssertGreaterThanOrEqual(Int(User().install.timeIntervalSince1970), Int(date.timeIntervalSince1970))
    }

    func testInstallSavesAfterFirst() {
        let expect = expectation(description: "")
        let user = User()
        User.queue.async {
            XCTAssertEqual(Int(user.install.timeIntervalSince1970), Int(User().install.timeIntervalSince1970))
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testNotSavingOnLoad() {
        nonisolated(unsafe) var seeded = User.shared
        seeded.firstTime = false
        User.queue.sync {
            try? JSONEncoder().encode(seeded).write(to: FileManager.user, options: .atomic)
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: FileManager.user.path))

        User.queue.sync {
            let loaded = User()
            XCTAssertFalse(loaded.firstTime)
            try? FileManager.default.removeItem(at: FileManager.user)
        }
        User.queue.sync {}
        XCTAssertFalse(FileManager.default.fileExists(atPath: FileManager.user.path))
    }

    func testAnalyticsId() {
        let expect = expectation(description: "")
        let id = UUID()
        XCTAssertNotEqual(id, User.shared.analyticsId)
        User.shared.analyticsId = id
        User.queue.async {
            let user = User()
            XCTAssertEqual(id, user.analyticsId)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    // `User.shared` saves only when the value actually changes, and `setUp` removes the
    // stored file. Since `User.shared` is process-global, an earlier test may already hold
    // the target value, so each of these seeds a contrasting one first to force the write.

    func testTreeCount() {
        let expect = expectation(description: "")
        User.shared.searchCount = 0
        User.shared.searchCount = 123
        User.queue.async {
            let user = User()
            XCTAssertEqual(123, user.searchCount)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testAdultFilter() {
        let expect = expectation(description: "")
        User.shared.adultFilter = .moderate
        User.shared.adultFilter = .off
        User.queue.async {
            let user = User()
            XCTAssertEqual(.off, user.adultFilter)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testMarketCode() {
        let expect = expectation(description: "")
        User.shared.marketCode = .en_ww
        User.shared.marketCode = .ar_sa
        User.queue.async {
            let user = User()
            XCTAssertEqual(.ar_sa, user.marketCode)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testAutoComplete() {
        let expect = expectation(description: "")
        User.shared.autoComplete = true
        User.shared.autoComplete = false
        User.queue.async {
            let user = User()
            XCTAssertFalse(user.autoComplete)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testState() {
        let expect = expectation(description: "")
        User.shared.state["lorem"] = "hello"
        User.queue.async {
            let user = User()
            XCTAssertEqual("hello", user.state["lorem"])
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testId() {
        let expect = expectation(description: "")
        User.shared.id = "hello world"
        User.queue.async {
            let user = User()
            XCTAssertEqual("hello world", user.id)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testSendAnonymousUsageData() {
        let expect = expectation(description: "")
        User.shared.sendAnonymousUsageData = false
        User.queue.async {
            let user = User()
            XCTAssertEqual(false, user.sendAnonymousUsageData)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testSendAnonymousUsageDataDefaultsToTrue() {
        let user = User()
        XCTAssertEqual(true, user.sendAnonymousUsageData)
    }

    func testMigrated() {
        let expect = expectation(description: "")
        XCTAssert(User.shared.migrated == false)
        User.shared.migrated = true
        User.queue.async {
            let user = User()
            XCTAssertEqual(true, user.migrated)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testNews() {
        let expect = expectation(description: "")
        XCTAssertEqual(.distantPast, User.shared.news)
        User.shared.news = Date()
        User.queue.async {
            let user = User()
            XCTAssertNotNil(user.news)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testShowTopSites() {
        let expect = expectation(description: "")
        XCTAssertEqual(true, User.shared.showTopSites)
        User.shared.showTopSites = false
        User.queue.async {
            let user = User()
            XCTAssertEqual(false, user.showTopSites)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testTopSitesRows() {
        let expect = expectation(description: "")
        XCTAssertEqual(4, User.shared.topSitesRows)
        User.shared.topSitesRows = 2
        User.queue.async {
            let user = User()
            XCTAssertEqual(2, user.topSitesRows)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testShowClimateImpact() {
        let expect = expectation(description: "")
        XCTAssertEqual(true, User.shared.showClimateImpact)
        User.shared.showClimateImpact = false
        User.queue.async {
            let user = User()
            XCTAssertEqual(false, user.showClimateImpact)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testShowEcosiaNews() {
        let expect = expectation(description: "")
        XCTAssertEqual(true, User.shared.showEcosiaNews)
        User.shared.showEcosiaNews = false
        User.queue.async {
            let user = User()
            XCTAssertEqual(false, user.showEcosiaNews)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testWhatsNewItemsVersions() {
        let expect = expectation(description: "")
        XCTAssertTrue(User.shared.whatsNewItemsVersionsShown.isEmpty)
        User.shared.whatsNewItemsVersionsShown.formUnion(["test", "test1", "test"])
        User.queue.async {
            let user = User()
            XCTAssertEqual(user.whatsNewItemsVersionsShown, ["test", "test1"])
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }

    func testDecodingStoredUserWithLegacyReferralsKeepsOtherFields() throws {
        let analyticsId = UUID()
        let stored = """
        {
            "analyticsId": "\(analyticsId.uuidString)",
            "firstTime": false,
            "treeCount": 42,
            "referrals": {"code": "ABC123", "claims": 3, "isClaimed": true, "pendingClaim": "XYZ"},
            "state": {"referralSpotlight": "true"}
        }
        """

        let user = try JSONDecoder().decode(User.self, from: Data(stored.utf8))

        XCTAssertEqual(user.analyticsId, analyticsId)
        XCTAssertFalse(user.firstTime)
        XCTAssertEqual(user.searchCount, 42)
    }

    func testShowsInactiveTabsTooltip() {
        let expect = expectation(description: "")
        XCTAssertTrue(User.shared.showsInactiveTabsTooltip)

        User.queue.async {
            let user = User()
            XCTAssertTrue(user.showsInactiveTabsTooltip)

            User.shared.hideInactiveTabsTooltip()
            User.queue.async {
                let user = User()
                XCTAssertFalse(user.showsInactiveTabsTooltip)
                expect.fulfill()
            }
        }
        waitForExpectations(timeout: 1)
    }

    func testShowsBookmarksImportExportTooltip() {
        let expect = expectation(description: "")
        User.shared.state = [:]

        XCTAssertTrue(User.shared.showsBookmarksImportExportTooltip)

        User.queue.async {
            let user = User()
            XCTAssertTrue(user.showsBookmarksImportExportTooltip)

            User.shared.hideBookmarksImportExportTooltip()
            User.queue.async {
                let user = User()
                XCTAssertFalse(user.showsBookmarksImportExportTooltip)
                expect.fulfill()
            }
        }
        waitForExpectations(timeout: 1)
    }

    func testCookieCounterConsent() {
        let expect = expectation(description: "")
        User.queue.async {
            let user = User()
            XCTAssertNil(user.cookieConsentValue)
            User.shared.cookieConsentValue = "eamp"
            User.queue.async {
                let user = User()
                XCTAssertEqual("eamp", user.cookieConsentValue)
                expect.fulfill()
            }
        }
        waitForExpectations(timeout: 1)
    }

    func testSearchSettingChangeNotifiaction() {
        drainPendingSearchSettingsPosts()

        let notified = expectation(forNotification: .searchSettingsChanged, object: nil, notificationCenter: .default)
        notified.expectedFulfillmentCount = 4

        // Pick values that always differ from the current state so each assignment
        // posts a notification even when earlier tests in this suite mutated `User.shared`.
        let baseline = User.shared
        User.shared.aiOverviews = !baseline.aiOverviews
        User.shared.marketCode = baseline.marketCode == .en_ww ? .ar_sa : .en_ww
        User.shared.autoComplete = !baseline.autoComplete
        User.shared.adultFilter = baseline.adultFilter == .off ? .moderate : .off

        wait(for: [notified], timeout: 3)
    }

    func testSearchSettingChangeNotificationForAIFreeSearching() {
        drainPendingSearchSettingsPosts()

        var count = 0
        let observer = NotificationCenter.default.addObserver(
            forName: .searchSettingsChanged,
            object: nil,
            queue: .main
        ) { _ in
            count += 1
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        User.shared.aiFreeSearching = User.shared.aiFreeSearching == true ? false : true

        let deadline = Date().addingTimeInterval(3)
        while count < 1 && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        // At least one rather than exactly one: posts carry no sender, so a stray post queued by
        // another test's async `User.shared` mutation can arrive in the same run-loop pass
        XCTAssertGreaterThanOrEqual(count, 1, "Expected searchSettingsChanged when toggling aiFreeSearching")
    }

    /// `User.shared` posts `searchSettingsChanged` via `DispatchQueue.main.async`, so mutations
    /// from earlier, unrelated test classes can still have a post queued on the main queue by the
    /// time this test starts - spin until a full quiet window passes with no further post, rather
    /// than a fixed duration, so this holds regardless of how many are queued or how slow the
    /// environment is (a fixed short spin was observed to still flake in CI under load).
    private func drainPendingSearchSettingsPosts() {
        var lastPostAt = Date()
        let observer = NotificationCenter.default.addObserver(
            forName: .searchSettingsChanged,
            object: nil,
            queue: .main
        ) { _ in
            lastPostAt = Date()
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        let quietWindow: TimeInterval = 0.2
        let overallDeadline = Date().addingTimeInterval(5)
        while Date().timeIntervalSince(lastPostAt) < quietWindow && Date() < overallDeadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
    }

    func testSelectedProviderNormalizesStoredIdentifier() {
        let previous = User.shared.selectedSearchEngineID
        defer { User.shared.selectedSearchEngineID = previous }

        User.shared.selectedSearchEngineID = "duckduckgo"
        XCTAssertEqual(User.shared.selectedProvider, .duckduckgo)
        XCTAssertFalse(User.shared.isEcosiaSearchProvider)

        // An identifier an older build could have persisted, for example a provider we
        // never offered or one since removed. Must not be a name in the catalog.
        User.shared.selectedSearchEngineID = "yahoo"
        XCTAssertEqual(User.shared.selectedProvider, .ecosia)
        XCTAssertTrue(User.shared.isEcosiaSearchProvider,
                      "A provider we no longer offer must be treated as Ecosia, so the market "
                      + "and safe-search cookies are still written")
    }

    func testAnalyticsUserState() {
        let expect = expectation(description: "")
        User.shared.analyticsUserState = User.AnalyticsStateContext()
        User.queue.async {
            let user = User()
            XCTAssertEqual(User.PushNotificationState.notDetermined, user.analyticsUserState.pushNotificationState)
            expect.fulfill()
        }
        waitForExpectations(timeout: 1)
    }
}
// swiftlint:enable force_try
