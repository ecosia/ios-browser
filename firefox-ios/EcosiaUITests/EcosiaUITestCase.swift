// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest

/// Base class for Ecosia's UI tests: the upgrade test-plan flows (`EcosiaUpgrade/test-plan`) that run in CI.
///
/// Every test launches the app with a cleared profile, as a fresh install would start, and finds elements by
/// accessibility identifier (`AccessibilityIdentifiers`, `EcosiaAccessibilityIdentifiers`) rather than by
/// text, so the German runs don't depend on translations.
@MainActor
class EcosiaUITestCase: XCTestCase {
    let app = XCUIApplication()

    /// Long enough for a cold launch on CI.
    let timeout: TimeInterval = 20

    /// The app's local web server port. Simulators share the Mac's network, so a fixed port clashes with
    /// any other simulator running the app (the server then fails to start and pages load blank).
    let webServerPort = Int.random(in: 20000..<60000)

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        app.terminate()
        try await super.tearDown()
    }

    // MARK: - Launch

    /// Launches the app as a fresh install in `language`. With `showsWelcome` false the welcome screen is
    /// skipped and the app opens on the homepage.
    func launch(language: String = "de", showsWelcome: Bool = false) {
        var arguments = [
            LaunchArguments.Test,
            LaunchArguments.ClearProfile,
            LaunchArguments.SkipWhatsNew,
            LaunchArguments.SkipETPCoverSheet,
            LaunchArguments.SkipDefaultBrowserOnboarding,
            LaunchArguments.SkipTermsOfUse,
            LaunchArguments.SkipContextualHints,
            LaunchArguments.DisableAnimations,
            "\(LaunchArguments.ServerPort)\(webServerPort)",
            "-AppleLanguages", "(\(language))",
            "-AppleLocale", language == "en" ? "en_US" : "\(language)_\(language.uppercased())",
        ]
        if !showsWelcome {
            arguments.append(LaunchArguments.SkipIntro)
        }
        app.launchArguments = arguments
        // The app stops without an Auth0 client id, and CI's xcconfig has none. Like the unit test schemes,
        // pass a placeholder. A real id in the app's Info.plist still wins.
        app.launchEnvironment["AUTH0_CLIENT_ID"] = "test-auth0-client-id"
        app.launch()
        dismissNotificationPermissionAlert()
    }

    /// On a newly installed app, the system asks for notification permission at launch. Waiting for an element
    /// doesn't trigger XCUITest's interruption handler, so the alert would cover the app.
    func dismissNotificationPermissionAlert() {
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if alert.waitForExistence(timeout: 5) {
            alert.buttons.firstMatch.tap()
        }
    }

    // MARK: - Elements

    /// The first element of any type with `identifier`.
    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @discardableResult
    func waitFor(
        _ element: XCUIElement,
        timeout: TimeInterval? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> XCUIElement {
        XCTAssertTrue(
            element.waitForExistence(timeout: timeout ?? self.timeout),
            "\(element) did not appear",
            file: file,
            line: line
        )
        return element
    }

    func waitForAbsence(
        _ element: XCUIElement,
        timeout: TimeInterval? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        XCTAssertEqual(
            XCTWaiter.wait(for: [gone], timeout: timeout ?? self.timeout),
            .completed,
            "\(element) did not go away",
            file: file,
            line: line
        )
    }

    func tap(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        waitFor(element(identifier), file: file, line: line).tap()
    }

    /// Fails with every identifier in `identifiers` that is on screen.
    func assertNone(
        of identifiers: [String],
        on screen: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let present = identifiers.filter { element($0).exists }
        XCTAssertEqual(present, [], "Shown on \(screen)", file: file, line: line)
    }

    /// Fails if any text on screen mentions Firefox.
    func assertNoFirefoxWording(on screen: String, file: StaticString = #filePath, line: UInt = #line) {
        let firefox = NSPredicate(format: "label CONTAINS[c] 'Firefox' OR value CONTAINS[c] 'Firefox'")
        let matches = app.descendants(matching: .any).matching(firefox).allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(matches, [], "Firefox wording on \(screen)", file: file, line: line)
    }

    // MARK: - Navigation

    /// The local web server's copy of `firefox-ios/test-fixtures/<page>`, so pages load without the network.
    func testPageURL(_ page: String) -> String {
        "http://localhost:\(webServerPort)/test-fixture/\(page)"
    }

    /// Types `url` into the homepage's search bar, or the address bar on a page, and submits it.
    func openURL(_ url: String) {
        let searchBar = element(EcosiaAccessibilityIdentifiers.NTP.searchBarTextField)
        let addressBar = searchBar.exists ? searchBar : element(AccessibilityIdentifiers.Browser.AddressToolbar.searchTextField)
        waitFor(addressBar).tap()
        addressBar.typeText(url + "\n")
    }

    func openMainMenu() {
        tap(AccessibilityIdentifiers.Toolbar.settingsMenuButton)
        waitFor(element(AccessibilityIdentifiers.MainMenu.mainMenu))
    }

    /// Closes the main menu: a popover on the homepage, a sheet with a close button on a page.
    func closeMainMenu() {
        let close = element(AccessibilityIdentifiers.MainMenu.HeaderView.closeButton)
        if close.exists {
            close.tap()
        } else {
            element("PopoverDismissRegion").tap()
        }
        waitForAbsence(element(AccessibilityIdentifiers.MainMenu.mainMenu))
    }

    func openSettings() {
        openMainMenu()
        tap(AccessibilityIdentifiers.MainMenu.settings)
        waitFor(app.tables[AccessibilityIdentifiers.Settings.tableViewController])
    }

    func goBack() {
        app.navigationBars.firstMatch.buttons.firstMatch.tap()
    }

    // MARK: - Lists

    /// The rows of `table` from top to bottom, scrolling through all of it. A row is named by its
    /// accessibility identifier, or, for a toggle row without one, by its switch's identifier.
    func rowIdentifiers(in table: XCUIElement) -> [String] {
        var rows: [String] = []
        var previous: [String] = []
        for _ in 0..<30 {
            let visible = visibleRowIdentifiers(in: table)
            if visible == previous { break }
            // Pages overlap: keep what follows the last row already collected.
            if let last = rows.last, let index = visible.lastIndex(of: last) {
                rows += visible[(index + 1)...]
            } else {
                rows += visible
            }
            previous = visible
            table.swipeUp()
        }
        return rows
    }

    private func visibleRowIdentifiers(in table: XCUIElement) -> [String] {
        table.cells.allElementsBoundByIndex
            .filter { $0.isHittable }
            .map { cell in
                if !cell.identifier.isEmpty { return cell.identifier }
                let toggle = cell.switches.firstMatch
                if toggle.exists, !toggle.identifier.isEmpty { return toggle.identifier }
                return "label:\(cell.label)"
            }
    }
}
