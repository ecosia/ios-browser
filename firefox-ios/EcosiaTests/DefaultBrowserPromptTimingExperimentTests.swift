// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

final class DefaultBrowserPromptTimingExperimentTests: XCTestCase {

    private var previousUnleashModel = Unleash.Model()

    override func setUp() {
        super.setUp()
        previousUnleashModel = Unleash.model
        DefaultBrowserPromptTimingExperiment.debugVariantOverride = nil
    }

    override func tearDown() {
        Unleash.model = previousUnleashModel
        DefaultBrowserPromptTimingExperiment.debugVariantOverride = nil
        super.tearDown()
    }

    func testNotEnrolled_keepsTheOriginal50SearchThreshold() {
        Unleash.model = Unleash.Model()

        XCTAssertEqual(DefaultBrowserPromptTimingExperiment.requiredSearchCount, 51)
    }

    func testControl_keepsTheOriginal50SearchThreshold() {
        setFlag(variant: "control")

        XCTAssertEqual(DefaultBrowserPromptTimingExperiment.requiredSearchCount, 51)
    }

    func testVariantA_needsNoSearch() {
        setFlag(variant: "variant_a")

        XCTAssertEqual(DefaultBrowserPromptTimingExperiment.requiredSearchCount, 0)
    }

    func testVariantB_needsThreeSearches() {
        setFlag(variant: "variant_b")

        XCTAssertEqual(DefaultBrowserPromptTimingExperiment.requiredSearchCount, 3)
    }

    private func setFlag(variant: String) {
        var model = Unleash.Model()
        model.toggles.insert(
            Unleash.Toggle(name: DefaultBrowserPromptTimingExperiment.toggle.rawValue,
                           enabled: true,
                           variant: .init(name: variant, enabled: true, payload: nil))
        )
        Unleash.model = model
    }
}
