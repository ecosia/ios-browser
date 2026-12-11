// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
import WebKit
@testable import Client

@MainActor
final class EcosiaBridgeTests: XCTestCase {
    // A reused bridge takes both message handlers back
    func test_registerScriptHandlers_registersBothPortsAgain() {
        let portA = FakeEndpoint(name: "a")
        let portB = FakeEndpoint(name: "b")
        let bridge = Bridge(portA: portA, portB: portB)

        bridge.registerScriptHandlers()

        XCTAssertEqual(portA.registerCount, 2)
        XCTAssertEqual(portB.registerCount, 2)
    }
}
