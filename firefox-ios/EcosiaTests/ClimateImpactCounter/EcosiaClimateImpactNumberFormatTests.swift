// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client

/// The climate counters follow the number format of the app's language, never the device region
/// (Confluence "Number and currency formatting", MOB-5312).
/// Expected values are written out by hand from that page: `\u{00A0}` is a no-break space,
/// `\u{202F}` a narrow no-break space.
final class EcosiaClimateImpactNumberFormatTests: XCTestCase {

    private let invested = 106_064_450
    private let trees = 249_631_817

    // MARK: - Money counter

    func testMoneyCounterInEnglish() {
        XCTAssertEqual(ClimateImpactInfo.totalInvested(value: invested).title(appLanguage: "en"), "€106,064,450")
    }

    func testMoneyCounterInGerman() {
        XCTAssertEqual(ClimateImpactInfo.totalInvested(value: invested).title(appLanguage: "de"), "106.064.450\u{00A0}€")
    }

    func testMoneyCounterInFrench() {
        XCTAssertEqual(ClimateImpactInfo.totalInvested(value: invested).title(appLanguage: "fr"),
                       "106\u{202F}064\u{202F}450\u{00A0}€")
    }

    func testMoneyCounterInDutch() {
        XCTAssertEqual(ClimateImpactInfo.totalInvested(value: invested).title(appLanguage: "nl"), "€\u{00A0}106.064.450")
    }

    func testMoneyCounterInSpanish() {
        XCTAssertEqual(ClimateImpactInfo.totalInvested(value: invested).title(appLanguage: "es"), "106.064.450\u{00A0}€")
    }

    func testMoneyCounterInItalian() {
        XCTAssertEqual(ClimateImpactInfo.totalInvested(value: invested).title(appLanguage: "it"), "106.064.450\u{00A0}€")
    }

    // MARK: - Region is ignored

    func testMoneyCounterInEnglishOnAGermanDeviceKeepsTheEnglishFormat() {
        XCTAssertEqual(ClimateImpactInfo.totalInvested(value: invested).title(appLanguage: "en_DE"), "€106,064,450")
    }

    func testMoneyCounterInAustrianGermanUsesTheGermanFormat() {
        XCTAssertEqual(ClimateImpactInfo.totalInvested(value: invested).title(appLanguage: "de-AT"), "106.064.450\u{00A0}€")
    }

    func testMoneyCounterInBelgianDutchUsesTheDutchFormat() {
        XCTAssertEqual(ClimateImpactInfo.totalInvested(value: invested).title(appLanguage: "nl-BE"), "€\u{00A0}106.064.450")
    }

    // MARK: - Tree counter

    func testTreeCounterGroupsLikeTheMoneyCounterWithoutSpaces() {
        let expected: [String: String] = [
            "en": "249,631,817",
            "en_DE": "249,631,817",
            "de": "249.631.817",
            "de-AT": "249.631.817",
            "fr": "249\u{202F}631\u{202F}817",
            "nl": "249.631.817",
            "nl-BE": "249.631.817",
            "es": "249.631.817",
            "it": "249.631.817"
        ]

        for (language, title) in expected {
            XCTAssertEqual(ClimateImpactInfo.totalTrees(value: trees).title(appLanguage: language), title, language)
        }
    }
}
