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

    // MARK: - NTPCustomizationSetting

    @MainActor
    func testNTPCustomizationSetting_eachConfigHasAUniquePrefKeyForSettingsTelemetry() {
        let prefKeys = CustomizableNTPSettingConfig.allCases.map { createSetting(config: $0).prefKey }

        XCTAssertTrue(prefKeys.allSatisfy { $0?.isEmpty == false })
        XCTAssertEqual(Set(prefKeys).count, prefKeys.count)
    }

    @MainActor
    func testNTPCustomizationSetting_togglingTheSwitchSavesTheSettingAndTracksTheChange() {
        let analyticsSpy = AnalyticsSpy()
        Analytics.shared = analyticsSpy
        let originalValue = User.shared.showClimateImpact
        defer {
            User.shared.showClimateImpact = originalValue
            Analytics.shared = Analytics()
        }
        User.shared.showClimateImpact = true
        let setting = createSetting(config: .climateImpact)
        let control = UISwitch()
        control.isOn = false

        setting.switchValueChanged(control)

        XCTAssertFalse(User.shared.showClimateImpact)
        let event = analyticsSpy.trackedEvents
            .compactMap { $0 as? Structured }
            .first { $0.category == Analytics.Category.ntp.rawValue }
        XCTAssertEqual(event?.action, Analytics.Action.NTPCustomization.disable.rawValue)
        XCTAssertEqual(event?.label, Analytics.Label.NTP.impact.rawValue)
    }

    // MARK: - Helper

    @MainActor
    private func createSetting(config: CustomizableNTPSettingConfig) -> NTPCustomizationSetting {
        NTPCustomizationSetting(prefs: MockProfile().prefs, theme: EcosiaLightTheme(), config: config)
    }

    @MainActor
    private func createSubject() -> NTPCustomizationSettingsViewController {
        let subject = NTPCustomizationSettingsViewController(windowUUID: .XCTestDefaultUUID)
        subject.profile = MockProfile()
        return subject
    }
}
