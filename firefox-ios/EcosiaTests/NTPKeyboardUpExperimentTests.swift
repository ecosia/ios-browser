// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

final class NTPKeyboardUpExperimentTests: XCTestCase {

    private var previousUnleashModel = Unleash.Model()

    override func setUp() {
        super.setUp()
        previousUnleashModel = Unleash.model
        NTPKeyboardUpExperiment.debugVariantOverride = nil
    }

    override func tearDown() {
        Unleash.model = previousUnleashModel
        NTPKeyboardUpExperiment.debugVariantOverride = nil
        super.tearDown()
    }

    func testControl_keepsTodaysBehaviour() {
        setFlag(variant: "control")

        XCTAssertEqual(NTPKeyboardUpExperiment.variant, .control)
        XCTAssertFalse(NTPKeyboardUpExperiment.focusesSearchOnNTP)
        XCTAssertFalse(NTPKeyboardUpExperiment.returnsToNTPAfterTimeAway)
    }

    func testVariantA_focusesSearchOnly() {
        setFlag(variant: "variant_a")

        XCTAssertEqual(NTPKeyboardUpExperiment.variant, .variantA)
        XCTAssertTrue(NTPKeyboardUpExperiment.focusesSearchOnNTP)
        XCTAssertFalse(NTPKeyboardUpExperiment.returnsToNTPAfterTimeAway)
    }

    func testVariantB_focusesSearchAndReturnsToNTP() {
        setFlag(variant: "variant_b")

        XCTAssertEqual(NTPKeyboardUpExperiment.variant, .variantB)
        XCTAssertTrue(NTPKeyboardUpExperiment.focusesSearchOnNTP)
        XCTAssertTrue(NTPKeyboardUpExperiment.returnsToNTPAfterTimeAway)
    }

    func testUnknownVariant_isNotEnrolled() {
        setFlag(variant: "unknown")

        XCTAssertNil(NTPKeyboardUpExperiment.variant)
        XCTAssertFalse(NTPKeyboardUpExperiment.focusesSearchOnNTP)
    }

    func testDisabledToggle_isNotEnrolled() {
        setFlag(enabled: false, variant: "variant_b")

        XCTAssertNil(NTPKeyboardUpExperiment.variant)
        XCTAssertFalse(NTPKeyboardUpExperiment.focusesSearchOnNTP)
        XCTAssertFalse(NTPKeyboardUpExperiment.returnsToNTPAfterTimeAway)
    }

    func testMissingToggle_isNotEnrolled() {
        Unleash.model = Unleash.Model()

        XCTAssertNil(NTPKeyboardUpExperiment.variant)
    }

    func testDebugOverride_winsOverUnleashAssignment() {
        setFlag(variant: "control")
        NTPKeyboardUpExperiment.debugVariantOverride = .variantB

        XCTAssertEqual(NTPKeyboardUpExperiment.variant, .variantB)
        XCTAssertTrue(NTPKeyboardUpExperiment.returnsToNTPAfterTimeAway)
    }

    private func setFlag(enabled: Bool = true, variant: String) {
        var model = Unleash.Model()
        model.toggles.insert(
            Unleash.Toggle(name: Unleash.Toggle.Name.ntpKeyboardUp.rawValue,
                           enabled: enabled,
                           variant: .init(name: variant, enabled: true, payload: nil))
        )
        Unleash.model = model
    }
}
