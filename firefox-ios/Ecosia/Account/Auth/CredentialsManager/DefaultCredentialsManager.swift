// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Auth0

// Ecosia: @unchecked Sendable because Auth0.CredentialsManager is not Sendable but
// DefaultCredentialsManager is used as a value type and only accessed from the @MainActor.
struct DefaultCredentialsManager: CredentialsManagerProtocol, @unchecked Sendable {

    private let credentialManager: CredentialsManager

    init(auth0SettingsProvider: Auth0SettingsProviderProtocol = DefaultAuth0SettingsProvider()) {
        self.credentialManager = CredentialsManager(authentication: Auth0.authentication(clientId: auth0SettingsProvider.id,
                                                                                         domain: auth0SettingsProvider.domain))
    }

    func store(credentials: Auth0.Credentials) -> Bool {
        credentialManager.store(credentials: credentials)
    }

    func credentials() async throws -> Auth0.Credentials {
        // Credentials valid for another minute come from the keychain without spending the refresh token.
        // The margin ensures they can't expire before `credentials()` reads them and renews unguarded.
        guard !credentialManager.hasValid(minTTL: 60) else {
            return try await credentialManager.credentials()
        }
        return try await TokenSpendTracker.shared.track("credentials") {
            try await TokenSpendGuard.run("credentials") {
                try await credentialManager.credentials()
            }
        }
    }

    func clear() -> Bool {
        credentialManager.clear()
    }

    func canRenew() -> Bool {
        credentialManager.canRenew()
    }

    func renew() async throws -> Auth0.Credentials {
        try await TokenSpendTracker.shared.track("renew") {
            try await TokenSpendGuard.run("renew") {
                try await credentialManager.renew()
            }
        }
    }

    func ssoCredentials() async throws -> SSOCredentials {
        try await TokenSpendTracker.shared.track("ssoCredentials") {
            try await TokenSpendGuard.run("ssoCredentials") {
                try await credentialManager.ssoCredentials()
            }
        }
    }
}
