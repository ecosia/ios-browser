// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Client

import Common
import Shared
import XCTest

@MainActor
final class NTPReturnAfterTimeAwayHandlerTests: XCTestCase {
    // swiftlint:disable implicitly_unwrapped_optional
    private var tabManager: MockTabManager!
    private var profile: MockProfile!
    private var userDefaults: UserDefaults!
    // swiftlint:enable implicitly_unwrapped_optional
    private var trackedReturns = 0
    private let suiteName = "NTPReturnAfterTimeAwayHandlerTests"
    private let now = Date(timeIntervalSince1970: 1_000_000_000)

    override func setUp() async throws {
        try await super.setUp()
        DependencyHelperMock().bootstrapDependencies()
        profile = MockProfile()
        tabManager = MockTabManager()
        tabManager.tabRestoreHasFinished = true
        trackedReturns = 0
        userDefaults = UserDefaults(suiteName: suiteName)
        userDefaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() async throws {
        userDefaults.removePersistentDomain(forName: suiteName)
        tabManager = nil
        profile = nil
        DependencyHelperMock().reset()
        try await super.tearDown()
    }

    func test_afterFourHours_selectsExistingNTPTab_andKeepsTheLeftTab() {
        let leftTab = givenSelectedTab(isHomePage: false)
        let ntpTab = MockTab(profile: profile, windowUUID: .XCTestDefaultUUID, isHomePage: true)
        tabManager.normalTabs = [ntpTab, leftTab]
        setLastActive(hoursAgo: 4)

        XCTAssertTrue(makeSubject().returnToNTPIfNeeded(windowUUID: .XCTestDefaultUUID, now: now))
        XCTAssertTrue(tabManager.lastSelectedTabs.last === ntpTab)
        XCTAssertTrue(tabManager.normalTabs.contains { $0 === leftTab })
        XCTAssertEqual(trackedReturns, 1)
    }

    func test_afterFourHours_withoutNTPTab_selectsANewNTPTab() {
        let leftTab = givenSelectedTab(isHomePage: false)
        tabManager.normalTabs = [leftTab]
        setLastActive(hoursAgo: 5)

        XCTAssertTrue(makeSubject().returnToNTPIfNeeded(windowUUID: .XCTestDefaultUUID, now: now))
        let selected = tabManager.lastSelectedTabs.last
        XCTAssertFalse(selected === leftTab)
        XCTAssertEqual(selected?.url?.absoluteString, "internal://local/about/home")
        XCTAssertEqual(selected?.isPrivate, false)
    }

    func test_underFourHours_keepsThePageTheUserLeft() {
        givenSelectedTab(isHomePage: false)
        setLastActive(hoursAgo: 3.9)

        XCTAssertFalse(makeSubject().returnToNTPIfNeeded(windowUUID: .XCTestDefaultUUID, now: now))
        XCTAssertTrue(tabManager.lastSelectedTabs.isEmpty)
        XCTAssertEqual(trackedReturns, 0)
    }

    func test_notInVariantB_doesNothing() {
        givenSelectedTab(isHomePage: false)
        setLastActive(hoursAgo: 10)

        XCTAssertFalse(makeSubject(isEnabled: false).returnToNTPIfNeeded(windowUUID: .XCTestDefaultUUID, now: now))
        XCTAssertTrue(tabManager.lastSelectedTabs.isEmpty)
        XCTAssertEqual(trackedReturns, 0)
    }

    func test_withoutLastActiveTimestamp_doesNothing() {
        givenSelectedTab(isHomePage: false)

        XCTAssertFalse(makeSubject().returnToNTPIfNeeded(windowUUID: .XCTestDefaultUUID, now: now))
    }

    func test_whilePrivateTabSelected_doesNothing() {
        let privateTab = MockTab(profile: profile, isPrivate: true, windowUUID: .XCTestDefaultUUID)
        tabManager.selectedTab = privateTab
        setLastActive(hoursAgo: 10)

        XCTAssertFalse(makeSubject().returnToNTPIfNeeded(windowUUID: .XCTestDefaultUUID, now: now))
        XCTAssertTrue(tabManager.lastSelectedTabs.isEmpty)
    }

    func test_whileTabsAreRestoring_selectsTheNTPOnceTheyAreBack() {
        tabManager.tabRestoreHasFinished = false
        setLastActive(hoursAgo: 10)
        var subject = makeSubject()
        var afterRestore: (@MainActor () -> Void)?
        subject.whenTabsRestored = { _, action in afterRestore = action }

        XCTAssertFalse(subject.returnToNTPIfNeeded(windowUUID: .XCTestDefaultUUID, now: now))
        XCTAssertTrue(tabManager.lastSelectedTabs.isEmpty)
        XCTAssertEqual(trackedReturns, 0)

        tabManager.normalTabs = [givenSelectedTab(isHomePage: false)]
        tabManager.tabRestoreHasFinished = true
        afterRestore?()

        XCTAssertEqual(tabManager.lastSelectedTabs.last?.url?.absoluteString, "internal://local/about/home")
        XCTAssertEqual(trackedReturns, 1)
    }

    func test_whileTabsAreRestoring_andOpenedFromAnotherApp_keepsTheLink() {
        tabManager.tabRestoreHasFinished = false
        setLastActive(hoursAgo: 10)
        var subject = makeSubject()
        var afterRestore: (@MainActor () -> Void)?
        subject.whenTabsRestored = { _, action in afterRestore = action }
        var appSession: AppSessionProvider = AppContainer.shared.resolve()
        appSession.launchSessionProvider.openedFromExternalSource = true
        defer { appSession.launchSessionProvider.openedFromExternalSource = false }

        _ = subject.returnToNTPIfNeeded(windowUUID: .XCTestDefaultUUID, now: now)
        givenSelectedTab(isHomePage: false)
        tabManager.tabRestoreHasFinished = true
        afterRestore?()

        XCTAssertTrue(tabManager.lastSelectedTabs.isEmpty)
        XCTAssertEqual(trackedReturns, 0)
    }

    func test_whenOpenedFromAnotherApp_doesNothing() {
        givenSelectedTab(isHomePage: false)
        setLastActive(hoursAgo: 10)
        var appSession: AppSessionProvider = AppContainer.shared.resolve()
        appSession.launchSessionProvider.openedFromExternalSource = true
        defer { appSession.launchSessionProvider.openedFromExternalSource = false }

        XCTAssertFalse(makeSubject().returnToNTPIfNeeded(windowUUID: .XCTestDefaultUUID, now: now))
    }

    // MARK: - Helpers

    private func makeSubject(isEnabled: Bool = true) -> NTPReturnAfterTimeAwayHandler {
        var subject = NTPReturnAfterTimeAwayHandler()
        subject.isEnabled = { isEnabled }
        subject.tabManager = { [tabManager] _ in tabManager! }
        subject.prefs = { [profile] in profile!.prefs }
        subject.userDefaults = userDefaults
        subject.trackReturn = { [weak self] in self?.trackedReturns += 1 }
        return subject
    }

    @discardableResult
    private func givenSelectedTab(isHomePage: Bool) -> Tab {
        let tab = MockTab(profile: profile, windowUUID: .XCTestDefaultUUID, isHomePage: isHomePage)
        tabManager.selectedTab = tab
        return tab
    }

    private func setLastActive(hoursAgo: Double) {
        userDefaults.set(now.addingTimeInterval(-hoursAgo * 3600), forKey: NTPReturnAfterTimeAwayHandler.lastActiveTimestampKey)
    }
}
