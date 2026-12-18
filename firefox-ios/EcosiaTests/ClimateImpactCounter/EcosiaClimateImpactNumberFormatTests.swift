// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client

final class EcosiaClimateImpactNumberFormatTests: XCTestCase {

    private let invested = 106_064_450
    private let trees = 249_631_817
    private let noBreakSpace = "\u{00A0}"
    private let narrowNoBreakSpace = "\u{202F}"

    // MARK: - Money counter

    func testMoneyCounterInEnglish() {
        // Given
        let counter = ClimateImpactInfo.totalInvested(value: invested)

        // When
        let title = counter.title(numberFormat: .ecosiaNumberFormat(appLanguage: "en"))

        // Then
        XCTAssertEqual(title, "€106,064,450")
    }

    func testMoneyCounterInGerman() {
        // Given
        let counter = ClimateImpactInfo.totalInvested(value: invested)

        // When
        let title = counter.title(numberFormat: .ecosiaNumberFormat(appLanguage: "de"))

        // Then
        XCTAssertEqual(title, "106.064.450\(noBreakSpace)€")
    }

    func testMoneyCounterInFrench() {
        // Given
        let counter = ClimateImpactInfo.totalInvested(value: invested)

        // When
        let title = counter.title(numberFormat: .ecosiaNumberFormat(appLanguage: "fr"))

        // Then
        XCTAssertEqual(title, "106\(narrowNoBreakSpace)064\(narrowNoBreakSpace)450\(noBreakSpace)€")
    }

    func testMoneyCounterInDutch() {
        // Given
        let counter = ClimateImpactInfo.totalInvested(value: invested)

        // When
        let title = counter.title(numberFormat: .ecosiaNumberFormat(appLanguage: "nl"))

        // Then
        XCTAssertEqual(title, "€\(noBreakSpace)106.064.450")
    }

    func testMoneyCounterInSpanish() {
        // Given
        let counter = ClimateImpactInfo.totalInvested(value: invested)

        // When
        let title = counter.title(numberFormat: .ecosiaNumberFormat(appLanguage: "es"))

        // Then
        XCTAssertEqual(title, "106.064.450\(noBreakSpace)€")
    }

    func testMoneyCounterInItalian() {
        // Given
        let counter = ClimateImpactInfo.totalInvested(value: invested)

        // When
        let title = counter.title(numberFormat: .ecosiaNumberFormat(appLanguage: "it"))

        // Then
        XCTAssertEqual(title, "106.064.450\(noBreakSpace)€")
    }

    // MARK: - Region is ignored

    func testMoneyCounterInEnglishOnAGermanDeviceKeepsTheEnglishFormat() {
        // Given
        let counter = ClimateImpactInfo.totalInvested(value: invested)

        // When
        let title = counter.title(numberFormat: .ecosiaNumberFormat(appLanguage: "en_DE"))

        // Then
        XCTAssertEqual(title, "€106,064,450")
    }

    func testMoneyCounterInAustrianGermanUsesTheGermanFormat() {
        // Given
        let counter = ClimateImpactInfo.totalInvested(value: invested)

        // When
        let title = counter.title(numberFormat: .ecosiaNumberFormat(appLanguage: "de-AT"))

        // Then
        XCTAssertEqual(title, "106.064.450\(noBreakSpace)€")
    }

    func testMoneyCounterInBelgianDutchUsesTheDutchFormat() {
        // Given
        let counter = ClimateImpactInfo.totalInvested(value: invested)

        // When
        let title = counter.title(numberFormat: .ecosiaNumberFormat(appLanguage: "nl-BE"))

        // Then
        XCTAssertEqual(title, "€\(noBreakSpace)106.064.450")
    }

    // MARK: - Tree counter

    func testTreeCounterGroupsLikeTheMoneyCounterWithNoSpaceAroundTheNumber() {
        // Given
        let counter = ClimateImpactInfo.totalTrees(value: trees)
        let expected: [String: String] = [
            "en": "249,631,817",
            "en_DE": "249,631,817",
            "de": "249.631.817",
            "de-AT": "249.631.817",
            "fr": "249\(narrowNoBreakSpace)631\(narrowNoBreakSpace)817",
            "nl": "249.631.817",
            "nl-BE": "249.631.817",
            "es": "249.631.817",
            "it": "249.631.817"
        ]

        for (language, expectedTitle) in expected {
            // When
            let title = counter.title(numberFormat: .ecosiaNumberFormat(appLanguage: language))

            // Then
            XCTAssertEqual(title, expectedTitle, language)
        }
    }

    // MARK: - VoiceOver label

    func testVoiceOverLabelSpellsOutTheCounterInTheAppLanguage() {
        // Given
        let counter = ClimateImpactInfo.totalTrees(value: 7)

        // When
        let label = counter.accessibilityLabel(numberFormat: .ecosiaNumberFormat(appLanguage: "de"))

        // Then
        XCTAssertTrue(label.hasPrefix("sieben "), label)
    }

    @MainActor
    func testVoiceOverLabelFollowsTheCounterWhenItsValueArrives() {
        // Given: the row starts at zero until the counter loads
        let row = NTPImpactRowView(info: .totalTrees(value: 0))

        // When
        row.info = .totalTrees(value: trees)

        // Then
        let element = accessibilityElement(in: row, identifier: ClimateImpactInfo.totalTrees(value: trees).accessibilityIdentifier)
        XCTAssertEqual(element?.accessibilityLabel, ClimateImpactInfo.totalTrees(value: trees).accessibilityLabel())
    }

    @MainActor
    private func accessibilityElement(in view: UIView, identifier: String?) -> UIView? {
        if view.isAccessibilityElement, view.accessibilityIdentifier == identifier { return view }
        return view.subviews.lazy.compactMap { self.accessibilityElement(in: $0, identifier: identifier) }.first
    }
}
