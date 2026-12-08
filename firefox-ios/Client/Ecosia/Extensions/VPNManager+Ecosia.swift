// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Foundation
import VPNKit

@available(iOS 17.0, *)
extension VPNManager {
    /// The VPN manager the app registers. Firefox 162.0 creates `VPNManager` at launch, and its
    /// `VPNServerManager` makes a Remote Settings client for `vpn-serverlist`. That registers the
    /// collection, so every Remote Settings sync downloads Mozilla's VPN server list, although
    /// Ecosia's VPN is off (MOB-5372). The server manager is made on first use instead, which
    /// only happens when someone uses the VPN.
    static func ecosiaManager(
        profile: Profile,
        windowManager: WindowManager,
        makeServerManager: (() -> VPNServerManaging)? = nil
    ) -> VPNManager {
        let makeServerManager = makeServerManager ?? {
            VPNServerManager(
                client: profile.remoteSettingsService.makeClient(collectionName: VPNServerManager.collectionName)
            )
        }
        return VPNManager(
            profile: profile,
            windowManager: windowManager,
            serverManager: LazyVPNServerManager(makeServerManager: makeServerManager)
        )
    }
}

/// Makes the real server manager on the first call, and reuses it after that.
final class LazyVPNServerManager: VPNServerManaging, @unchecked Sendable {
    private let makeServerManager: () -> VPNServerManaging
    private let lock = NSLock()
    private var serverManager: VPNServerManaging?

    init(makeServerManager: @escaping () -> VPNServerManaging) {
        self.makeServerManager = makeServerManager
    }

    func selectServer(countryCode: String?, environment: VPNEnvironment) async -> VPNServerSelection? {
        await resolvedServerManager().selectServer(countryCode: countryCode, environment: environment)
    }

    func listCountries() async -> [VPNServerManager.Country] {
        await resolvedServerManager().listCountries()
    }

    private func resolvedServerManager() -> VPNServerManaging {
        lock.lock()
        defer { lock.unlock() }
        if let serverManager { return serverManager }
        let created = makeServerManager()
        serverManager = created
        return created
    }
}
