// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest

/// Test-plan flow `menu.page-options`.
final class MainMenuUITests: EcosiaUITestCase {
    private typealias Ids = AccessibilityIdentifiers.MainMenu

    /// Page actions: shown on a website, never on the homepage.
    private let pageActions = [
        Ids.bookmarkPage,
        Ids.findInPage,
        Ids.desktopSite,
        Ids.zoom,
        Ids.readerView,
        Ids.nightMode,
        Ids.addToShortcuts,
        Ids.saveAsPDF,
        Ids.print,
        Ids.share,
    ]

    /// Firefox entries Ecosia doesn't offer.
    private let firefoxOnly = [
        Ids.signIn,
        Ids.reportBrokenSite,
        Ids.whatsNew,
        Ids.getHelp,
    ]

    func testPageOptions() {
        launch()
        openMainMenu()
        assertNone(of: pageActions, on: "the homepage menu")
        closeMainMenu()

        openURL(testPageURL("test-user-agent.html"))
        waitFor(app.webViews.staticTexts["MOBILE_UA"])
        openMainMenu()
        expandMainMenu()

        for action in pageActions {
            XCTAssertTrue(element(action).exists, "\(action) missing from the page menu")
        }
        assertNone(of: firefoxOnly, on: "the page menu")
        assertNoFirefoxWording(on: "the page menu")
        assertEveryRowHasAnIcon()

        // Request desktop site
        tap(Ids.desktopSite)
        waitFor(app.webViews.staticTexts["DESKTOP_UA"])

        // Add bookmark: the row turns into "edit bookmark"
        openMainMenu()
        let addBookmarkLabel = element(Ids.bookmarkPage).label
        tap(Ids.bookmarkPage)
        waitForAbsence(element(Ids.mainMenu))
        openMainMenu()
        XCTAssertNotEqual(element(Ids.bookmarkPage).label, addBookmarkLabel, "The page wasn't bookmarked")

        // Find in page: the system's find navigator (iOS 16+); its identifiers are UIKit's.
        tap(Ids.findInPage)
        let searchField = waitFor(app.searchFields["find.searchField"])
        searchField.typeText("UA")
        let matches = waitFor(app.staticTexts["find.resultLabel"])
        XCTAssertTrue(matches.label.hasPrefix("1 "), "Find in page found \(matches.label)")
    }

    private func expandMainMenu() {
        let more = element(Ids.moreLess)
        if more.exists, !element(Ids.saveAsPDF).exists {
            more.tap()
            waitFor(element(Ids.saveAsPDF))
        }
    }

    /// Every menu row shows an icon, or the value of a setting such as "Aus". XCUITest names an image after
    /// its asset, so a row whose asset is missing has an image without an identifier (MOB-5309).
    private func assertEveryRowHasAnIcon(file: StaticString = #filePath, line: UInt = #line) {
        let menu = element(Ids.mainMenu)
        var checked = Set<String>()
        for _ in 0..<4 {
            let rows = menu.cells.allElementsBoundByIndex.filter { $0.isHittable && !checked.contains($0.identifier) }
            if rows.isEmpty { break }
            for row in rows {
                checked.insert(row.identifier)
                let hasIcon = row.images.matching(NSPredicate(format: "identifier != ''")).firstMatch.exists
                let hasValue = row.staticTexts.count > 1
                XCTAssertTrue(hasIcon || hasValue, "\(row.identifier) (\(row.label)) has no icon", file: file, line: line)
            }
            menu.swipeUp()
        }
        XCTAssertGreaterThan(checked.count, pageActions.count, file: file, line: line)
    }
}
