// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest

/// Test-plan flow `removed-features.no-entry-points`: Firefox features Ecosia turns off have no entry point.
final class RemovedFeaturesUITests: EcosiaUITestCase {
    private typealias Ids = AccessibilityIdentifiers

    /// Entry points of Google Lens, Quick Answers, VPN, the ad blocker and the wallpaper engagement sheet.
    private let entryPoints = [
        Ids.Browser.AddressToolbar.googleLensButton,
        Ids.FirefoxHomepage.OtherButtons.quickAnswersButton,
        Ids.Settings.QuickAnswers.title,
        Ids.Settings.VPN.title,
        Ids.Settings.Browsing.adBlockerTitle,
        Ids.WallpaperEngagementSheet.closeButton,
        Ids.WallpaperEngagementSheet.ctaButton,
    ]

    /// Names of the features, in case an entry point has no identifier.
    private let names = NSPredicate(
        format: "label CONTAINS[c] 'Lens' OR label CONTAINS[c] 'VPN' OR label CONTAINS[c] 'Quick Answers'"
    )

    func testNoEntryPoints() {
        launch(language: "en")

        waitFor(element(EcosiaAccessibilityIdentifiers.NTP.customizeButton))
        assertNoEntryPoints(on: "the homepage")

        let searchBar = element(EcosiaAccessibilityIdentifiers.NTP.searchBarTextField)
        searchBar.tap()
        waitFor(app.keyboards.firstMatch)
        assertNoEntryPoints(on: "the focused search bar")
        searchBar.typeText(testPageURL("test-example.html") + "\n")
        waitFor(element(Ids.Browser.AddressToolbar.searchTextField))
        waitFor(app.webViews.firstMatch.staticTexts.firstMatch)
        assertNoEntryPoints(on: "a page")
        element(Ids.Browser.AddressToolbar.searchTextField).tap()
        waitFor(app.keyboards.firstMatch)
        assertNoEntryPoints(on: "the focused address bar")
        element(Ids.Browser.UrlBar.cancelButton).tap()

        openMainMenu()
        let more = element(Ids.MainMenu.moreLess)
        if more.exists { more.tap() }
        assertNoEntryPoints(on: "the page menu")
        tap(Ids.MainMenu.settings)
        let settings = waitFor(app.tables[Ids.Settings.tableViewController])
        let rows = rowIdentifiers(in: settings)
        XCTAssertEqual(rows.filter(entryPoints.contains), [], "Shown in settings")
        assertNoEntryPoints(on: "settings")
        tap(Ids.Settings.navigationBarItem)

        // The wallpaper engagement sheet would show on the homepage after a few new tabs.
        for _ in 0..<5 {
            openNewTab()
            assertNoEntryPoints(on: "a new tab")
        }
    }

    private func openNewTab() {
        tap(Ids.Toolbar.tabsButton)
        tap(Ids.TabTray.newTabButton)
        waitFor(element(EcosiaAccessibilityIdentifiers.NTP.customizeButton))
    }

    private func assertNoEntryPoints(on screen: String, file: StaticString = #filePath, line: UInt = #line) {
        assertNone(of: entryPoints, on: screen, file: file, line: line)
        let named = app.descendants(matching: .any).matching(names).allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(named, [], "Shown on \(screen)", file: file, line: line)
    }
}
