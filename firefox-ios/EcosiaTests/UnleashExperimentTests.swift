// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

final class UnleashExperimentTests: XCTestCase {

    private typealias Experiment = DefaultBrowserPromptTimingExperiment
    private var previousUnleashModel = Unleash.Model()

    override func setUp() {
        super.setUp()
        previousUnleashModel = Unleash.model
        clearOverrides()
    }

    override func tearDown() {
        Unleash.model = previousUnleashModel
        clearOverrides()
        super.tearDown()
    }

    func testEnrolledVariants_areReadFromUnleash() {
        for variant in Experiment.Variant.allCases {
            setFlag(variant: variant.rawValue)

            XCTAssertEqual(Experiment.variant, variant)
        }
    }

    func testUnknownVariant_isNotEnrolled() {
        setFlag(variant: "unknown")

        XCTAssertNil(Experiment.variant)
    }

    func testDisabledToggle_isNotEnrolled() {
        setFlag(enabled: false, variant: "variant_a")

        XCTAssertNil(Experiment.variant)
    }

    func testMissingToggle_isNotEnrolled() {
        Unleash.model = Unleash.Model()

        XCTAssertNil(Experiment.variant)
    }

    func testDebugOverride_winsOverUnleashAssignment() {
        setFlag(variant: "control")
        Experiment.debugVariantOverride = .variantA

        XCTAssertEqual(Experiment.variant, .variantA)
    }

    func testDebugOverride_onlyAppliesToItsOwnExperiment() {
        Unleash.model = Unleash.Model()
        Experiment.debugVariantOverride = .variantA

        XCTAssertNil(NTPKeyboardUpExperiment.variant)
    }

    private func clearOverrides() {
        Experiment.debugVariantOverride = nil
        NTPKeyboardUpExperiment.debugVariantOverride = nil
    }

    private func setFlag(enabled: Bool = true, variant: String) {
        var model = Unleash.Model()
        model.toggles.insert(
            Unleash.Toggle(name: Experiment.toggle.rawValue,
                           enabled: enabled,
                           variant: .init(name: variant, enabled: true, payload: nil))
        )
        Unleash.model = model
    }
}
