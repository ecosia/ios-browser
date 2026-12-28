// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

final class WelcomeSignInSkipExperimentTests: XCTestCase {

    private var previousUnleashModel = Unleash.Model()

    override func setUp() {
        super.setUp()
        previousUnleashModel = Unleash.model
        WelcomeSignInSkipExperiment.debugVariantOverride = nil
    }

    override func tearDown() {
        Unleash.model = previousUnleashModel
        WelcomeSignInSkipExperiment.debugVariantOverride = nil
        super.tearDown()
    }

    func testNotEnrolled_keepsMaybeLater() {
        Unleash.model = Unleash.Model()

        XCTAssertEqual(WelcomeSignInSkipExperiment.skipStyle, .maybeLater)
    }

    func testDisabledToggle_keepsMaybeLater() {
        setFlag(enabled: false, variant: "variant_a")

        XCTAssertEqual(WelcomeSignInSkipExperiment.skipStyle, .maybeLater)
    }

    func testControl_keepsMaybeLater() {
        setFlag(variant: "control")

        XCTAssertEqual(WelcomeSignInSkipExperiment.skipStyle, .maybeLater)
    }

    func testVariantA_showsACloseButton() {
        setFlag(variant: "variant_a")

        XCTAssertEqual(WelcomeSignInSkipExperiment.skipStyle, .closeButton)
    }

    func testVariantB_confirmsMaybeLater() {
        setFlag(variant: "variant_b")

        XCTAssertEqual(WelcomeSignInSkipExperiment.skipStyle, .maybeLaterWithConfirmation)
    }

    private func setFlag(enabled: Bool = true, variant: String) {
        var model = Unleash.Model()
        model.toggles.insert(
            Unleash.Toggle(name: Unleash.Toggle.Name.welcomeSignInSkip.rawValue,
                           enabled: enabled,
                           variant: .init(name: variant, enabled: true, payload: nil))
        )
        Unleash.model = model
    }
}
