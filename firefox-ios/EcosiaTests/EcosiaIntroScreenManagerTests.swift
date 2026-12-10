// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Shared
import XCTest
@testable import Client
@testable import Ecosia
// swiftlint:disable implicitly_unwrapped_optional

// The `User.shared.firstTime` half of `IntroScreenManager.shouldShowIntroScreen`
final class EcosiaIntroScreenManagerTests: XCTestCase {
    var prefs: MockProfilePrefs!

    override func setUp() async throws {
        try await super.setUp()
        prefs = MockProfilePrefs()
        let mockProfile = makeProfile()
        await DependencyHelperMock().bootstrapDependencies(injectedProfile: mockProfile)
    }

    override func tearDown() async throws {
        DependencyHelperMock().reset()
        prefs = nil
        // Restore the factory default so this class does not leak state into other tests.
        User.shared.firstTime = true
        try await super.tearDown()
    }

    func testUpgradeFromMain_doesNotShowIntroScreen() {
        // Given: user upgrading from main — IntroSeen was never written on main, but
        // handleFirstTimeUserActions() set firstTime=false on first browser load.
        User.shared.firstTime = false
        let subject = IntroScreenManager(prefs: prefs)
        XCTAssertFalse(
            subject.shouldShowIntroScreen,
            "Welcome screen must not re-appear for users upgrading from main."
        )
    }

    func testIntroSeenWithFirstTimeFalse_doesNotShowIntroScreen() {
        // Given: fully onboarded develop user
        User.shared.firstTime = false
        prefs.setInt(1, forKey: PrefsKeys.IntroSeen)
        let subject = IntroScreenManager(prefs: prefs)
        XCTAssertFalse(subject.shouldShowIntroScreen)
    }
}
// swiftlint:enable implicitly_unwrapped_optional
