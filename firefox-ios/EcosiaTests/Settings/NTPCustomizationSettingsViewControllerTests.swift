// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Client
@testable import Ecosia

import Common
import SnowplowTracker
import XCTest

final class NTPCustomizationSettingsViewControllerTests: XCTestCase {

    override func setUp() async throws {
        try await super.setUp()
        await DependencyHelperMock().bootstrapDependencies()
    }

    override func tearDown() async throws {
        DependencyHelperMock().reset()
        try await super.tearDown()
    }

    @MainActor
    func testGenerateSettings_firstSectionIsWallpaperOnly() throws {
        let subject = createSubject()

        let sections = subject.generateSettings()

        let wallpaperSection = try XCTUnwrap(sections.first)
        XCTAssertNil(wallpaperSection.title)
        XCTAssertEqual(wallpaperSection.children.count, 1)
        XCTAssertTrue(wallpaperSection.children.first is WallpaperSetting)
    }

    @MainActor
    func testGenerateSettings_wallpaperSettingReportsTheCustomisationPanel() throws {
        let subject = createSubject()

        let wallpaperSetting = try XCTUnwrap(subject.generateSettings().first?.children.first as? WallpaperSetting)

        XCTAssertEqual(wallpaperSetting.analyticsLabel, .customisationPanel)
    }

    @MainActor
    func testGenerateSettings_showOnHomepageSectionKeepsShortcutsAndClimateImpact() throws {
        let subject = createSubject()

        let sections = subject.generateSettings()

        XCTAssertEqual(sections.count, 2)
        let showOnHomepageSection = sections[1]
        XCTAssertEqual(showOnHomepageSection.title?.string, String.localized(.showOnHomepage))
        XCTAssertEqual(showOnHomepageSection.children.count, 2)
        XCTAssertTrue(showOnHomepageSection.children[0] is HomePageSettingViewController.TopSitesSettings)
        XCTAssertTrue(showOnHomepageSection.children[1] is NTPCustomizationSetting)
    }

    @MainActor
    func testToggleClimateImpact_savesTheSettingAndTracksTheChange() throws {
        let originalValue = User.shared.showClimateImpact
        let analyticsSpy = AnalyticsSpy()
        Analytics.shared = analyticsSpy
        defer {
            User.shared.showClimateImpact = originalValue
            Analytics.shared = Analytics()
        }
        User.shared.showClimateImpact = true
        let setting = try XCTUnwrap(createSubject().generateSettings()[1].children[1] as? NTPCustomizationSetting)
        let switchView = setting.control.switchView

        switchView.isOn = false
        setting.switchValueChanged(switchView)
        XCTAssertFalse(User.shared.showClimateImpact)

        switchView.isOn = true
        setting.switchValueChanged(switchView)
        XCTAssertTrue(User.shared.showClimateImpact)

        let events = analyticsSpy.trackedEvents
            .compactMap { $0 as? Structured }
            .filter { $0.label == Analytics.Label.NTP.impact.rawValue }
        XCTAssertEqual(events.map(\.action), [
            Analytics.Action.NTPCustomization.disable.rawValue,
            Analytics.Action.NTPCustomization.enable.rawValue
        ])
    }

    @MainActor
    func testClosingTheScreen_notifiesTheHomepageToRefresh() {
        let subject = createSubject()
        let settingsDelegate = MockSettingsDelegate()
        subject.settingsDelegate = settingsDelegate
        let homepageNotified = expectation(forNotification: .HomePanelPrefsChanged, object: nil)

        withExtendedLifetime(settingsDelegate) {
            subject.viewWillDisappear(false)
        }

        wait(for: [homepageNotified], timeout: 1)
    }

    // MARK: - Helper

    @MainActor
    private func createSubject() -> NTPCustomizationSettingsViewController {
        let subject = NTPCustomizationSettingsViewController(windowUUID: .XCTestDefaultUUID)
        subject.profile = MockProfile()
        return subject
    }
}
