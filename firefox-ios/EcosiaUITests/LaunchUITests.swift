// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest

/// Test-plan flow `launch.welcome`.
final class LaunchUITests: EcosiaUITestCase {
    private typealias Welcome = EcosiaAccessibilityIdentifiers.Welcome

    func testWelcome() {
        launch(showsWelcome: true)

        waitFor(element(EcosiaAccessibilityIdentifiers.bannerLogo))
        waitFor(element(Welcome.title))
        waitFor(element(Welcome.signInButton))
        assertNoFirefoxWording(on: "the welcome screen")
        tap(Welcome.maybeLaterButton)

        // The homepage, with its search bar at the bottom
        let customize = waitFor(element(EcosiaAccessibilityIdentifiers.NTP.customizeButton))
        let searchBar = waitFor(element(EcosiaAccessibilityIdentifiers.NTP.searchBarTextField))
        XCTAssertGreaterThan(searchBar.frame.midY, app.frame.midY, "Search bar is not at the bottom")
        XCTAssertTrue(customize.isHittable, "Something covers the homepage")
        XCTAssertFalse(element(Welcome.maybeLaterButton).exists)
    }

    /// Once dismissed, the welcome screen doesn't come back.
    func testWelcomeShowsOnce() {
        launch(showsWelcome: true)
        tap(Welcome.maybeLaterButton)
        waitFor(element(EcosiaAccessibilityIdentifiers.NTP.customizeButton))

        app.terminate()
        app.launchArguments.removeAll { $0 == LaunchArguments.ClearProfile }
        app.launch()

        waitFor(element(EcosiaAccessibilityIdentifiers.NTP.customizeButton))
        XCTAssertFalse(element(Welcome.maybeLaterButton).exists)
    }
}
