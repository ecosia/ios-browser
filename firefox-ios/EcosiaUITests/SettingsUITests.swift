// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest

/// Test-plan flows `settings.structure` and `settings.homepage-entry-points`.
final class SettingsUITests: EcosiaUITestCase {
    private typealias Ids = AccessibilityIdentifiers.Settings
    private typealias EcosiaIds = EcosiaAccessibilityIdentifiers.Settings

    /// Settings rows on an iPhone after a fresh install, top to bottom. Rows that depend on the device
    /// or on a remote flag are in `optionalRows`: they may be missing, but if shown they're in this order.
    private let expectedRows = [
        // Search
        EcosiaIds.defaultBrowser,
        Ids.Search.title,
        EcosiaIds.searchRegion,
        EcosiaIds.safeSearch,
        EcosiaIds.autoComplete,
        EcosiaIds.aiFreeSearchingSwitch,
        EcosiaIds.aiOverviewsSwitch,
        // Customization
        EcosiaIds.homepage,
        EcosiaIds.wallpaper,
        Ids.SearchBar.searchBarSetting,
        // General
        Ids.OpenWithMail.title,
        Ids.Theme.title,
        Ids.Siri.title,
        Ids.AppIconSelection.settingsRowTitle,
        Ids.BlockPopUp.title,
        Ids.NoImageMode.title,
        "showClipboardBar",
        "showLinkPreviews", // PrefsKeys.ContextMenuShowLinkPreviews
        Ids.Summarize.title,
        Ids.Translation.title,
        // Privacy
        Ids.Logins.title,
        Ids.ClearData.title,
        EcosiaIds.sendAnonymousUsageData,
        "ClosePrivateTabs", // PrefsKeys.Settings.closePrivateTabs
        Ids.ContentBlocker.title,
        EcosiaIds.privacyPolicy,
        EcosiaIds.terms,
        // Support
        EcosiaIds.helpCenter,
        EcosiaIds.sendFeedback,
        "settings.sendCrashReports", // AppConstants.prefSendCrashReports
        // About
        Ids.RateOnAppStore.title,
        Ids.Version.title,
        Ids.Licenses.title,
    ]

    private let optionalRows: Set<String> = [
        // Custom search providers, an Unleash flag
        Ids.Search.title,
        // AI-free searching, an Unleash flag
        EcosiaIds.aiFreeSearchingSwitch,
        // Only on devices that can summarize pages
        Ids.Summarize.title,
        // The Sentry rollout, an Unleash flag
        "settings.sendCrashReports",
    ]

    /// Rows that open a screen of their own in the Search and Customization sections.
    private let screenRows = [
        EcosiaIds.searchRegion,
        EcosiaIds.safeSearch,
        EcosiaIds.homepage,
        Ids.SearchBar.searchBarSetting,
    ]

    func testStructure() {
        launch()
        openSettings()
        let table = app.tables[Ids.tableViewController]

        let rows = rowIdentifiers(in: table)

        let expected = expectedRows.filter { !optionalRows.contains($0) || rows.contains($0) }
        XCTAssertEqual(rows, expected)
        assertNoFirefoxWording(on: "settings")

        table.swipeDown(velocity: .fast)
        table.swipeDown(velocity: .fast)
        for row in screenRows {
            let cell = table.cells[row]
            waitFor(cell)
            if !cell.isHittable { table.swipeUp() }
            cell.tap()
            waitForAbsence(table.cells[row], timeout: 5)
            goBack()
            waitFor(table.cells[row])
        }
    }

    func testHomepageEntryPoints() {
        launch()

        openSettings()
        let settings = app.tables[Ids.tableViewController]
        let homepageRow = settings.cells[EcosiaIds.homepage]
        while !homepageRow.isHittable { settings.swipeUp() }
        homepageRow.tap()
        let fromSettings = homepageSettingsRows()
        XCTAssertFalse(fromSettings.isEmpty)
        closeSettings()

        tap(EcosiaAccessibilityIdentifiers.NTP.customizeButton)
        XCTAssertEqual(homepageSettingsRows(), fromSettings, "Customise button")
    }

    /// The rows of the homepage settings screen, once it is shown.
    private func homepageSettingsRows() -> [String] {
        let firstRow = AccessibilityIdentifiers.Settings.Homepage.StartAtHome.always
        let table = app.tables.containing(.cell, identifier: firstRow).firstMatch
        waitFor(table.cells[firstRow])
        return rowIdentifiers(in: table)
    }

    private func closeSettings() {
        let done = app.navigationBars.buttons[Ids.navigationBarItem]
        if done.exists {
            done.tap()
        } else {
            goBack()
            tap(Ids.navigationBarItem)
        }
        waitFor(element(AccessibilityIdentifiers.Toolbar.settingsMenuButton))
    }
}
