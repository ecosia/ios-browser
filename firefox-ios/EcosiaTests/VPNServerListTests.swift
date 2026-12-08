// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import VPNKit
import XCTest
@testable import Client

/// Firefox 162.0's `VPNManager` made a `vpn-serverlist` Remote Settings client at launch, so every
/// sync downloaded Mozilla's VPN server list although Ecosia's VPN is off (MOB-5372).
@available(iOS 17.0, *)
final class VPNServerListTests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        await MainActor.run { DependencyHelperMock().bootstrapDependencies() }
    }

    override func tearDown() async throws {
        DependencyHelperMock().reset()
        try await super.tearDown()
    }

    @MainActor
    func testAppVPNManagerMakesNoServerListClientAtLaunch() {
        var serverManagersMade = 0

        let manager = VPNManager.ecosiaManager(
            profile: MockProfile.unmanaged(),
            windowManager: MockWindowManager(wrappedManager: WindowManagerImplementation()),
            makeServerManager: {
                serverManagersMade += 1
                return StubVPNServerManager()
            }
        )

        XCTAssertFalse(manager.isRunning)
        XCTAssertEqual(serverManagersMade, 0)
    }

    func testServerManagerIsMadeOnFirstUseOnly() async {
        var serverManagersMade = 0
        let subject = LazyVPNServerManager {
            serverManagersMade += 1
            return StubVPNServerManager()
        }
        XCTAssertEqual(serverManagersMade, 0)

        _ = await subject.listCountries()
        _ = await subject.selectServer(countryCode: nil, environment: .prod)

        XCTAssertEqual(serverManagersMade, 1)
    }
}

private final class StubVPNServerManager: VPNServerManaging {
    func selectServer(countryCode: String?, environment: VPNEnvironment) async -> VPNServerSelection? { nil }
    func listCountries() async -> [VPNServerManager.Country] { [] }
}
