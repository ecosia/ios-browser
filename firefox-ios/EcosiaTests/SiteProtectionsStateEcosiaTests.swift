// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Client

import Shared
import XCTest

final class SiteProtectionsStateEcosiaTests: XCTestCase {
    func testEcosiaMenuTitle_on_saysProtectionsAreOn() {
        XCTAssertEqual(SiteProtectionsState.on.ecosiaMenuTitle, .MainMenu.SiteProtection.ProtectionsOn)
    }

    func testEcosiaMenuTitle_off_saysProtectionsAreOff() {
        XCTAssertEqual(SiteProtectionsState.off.ecosiaMenuTitle, .MainMenu.SiteProtection.ProtectionsOff)
    }

    func testEcosiaMenuTitle_notSecure_saysConnectionIsNotSecure() {
        XCTAssertEqual(SiteProtectionsState.notSecure.ecosiaMenuTitle, .MainMenu.SiteProtection.ConnectionNotSecure)
    }
}
