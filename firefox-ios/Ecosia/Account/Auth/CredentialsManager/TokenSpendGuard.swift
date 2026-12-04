// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Auth0
import Foundation
import UIKit

/// Protects operations that spend the refresh token.
///
/// With refresh token rotation, Auth0 replaces the refresh token as soon as it handles the request. If the
/// response is lost on the way back, the keychain keeps the spent token and the next spend is rejected as reuse.
/// Retrying promptly reuses the old token within Auth0's rotation overlap period and gets a valid new one, and
/// the background task keeps iOS from suspending the app while a request is in flight.
///
/// Auth0.swift 2.17 `maxRetries` only covers renewals, not `ssoCredentials`, so retries live here instead.
enum TokenSpendGuard {

    /// Waits before each retry. Their sum must stay well below the Auth0 rotation overlap period (30s).
    static let retryDelaysNanoseconds: [UInt64] = [500_000_000, 2_000_000_000]

    static func run<T>(_ operation: String,
                       retryDelaysNanoseconds: [UInt64] = retryDelaysNanoseconds,
                       isolation: isolated (any Actor)? = #isolation,
                       _ body: () async throws -> T) async throws -> T {
        let backgroundTask = await BackgroundTask(name: "auth.\(operation)")
        defer { Task { await backgroundTask.end() } }

        var attempt = 0
        while true {
            do {
                return try await body()
            } catch let error where isTransientNetworkError(error) && attempt < retryDelaysNanoseconds.count {
                EcosiaLogger.auth.notice("Retrying \(operation) after network error: \(error)")
                try await Task.sleep(nanoseconds: retryDelaysNanoseconds[attempt])
                attempt += 1
            }
        }
    }

    /// Whether the error is a connectivity failure, possibly after Auth0 already handled the request.
    static func isTransientNetworkError(_ error: Error) -> Bool {
        var current: Error? = error
        while let error = current {
            if let urlError = error as? URLError {
                return transientCodes.contains(urlError.code)
            }
            if let credentialsError = error as? CredentialsManagerError {
                current = credentialsError.cause
            } else if let authenticationError = error as? AuthenticationError {
                current = authenticationError.cause
            } else {
                return false
            }
        }
        return false
    }

    private static let transientCodes: Set<URLError.Code> = [
        .networkConnectionLost,
        .timedOut,
        .notConnectedToInternet,
        .cannotConnectToHost,
        .cannotFindHost,
        .dnsLookupFailed,
        .dataNotAllowed,
        .internationalRoamingOff,
        .callIsActive
    ]
}

@MainActor
private final class BackgroundTask {
    private var identifier: UIBackgroundTaskIdentifier = .invalid

    init(name: String) {
        identifier = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            MainActor.assumeIsolated { self?.end() }
        }
    }

    func end() {
        guard identifier != .invalid else { return }
        UIApplication.shared.endBackgroundTask(identifier)
        identifier = .invalid
    }
}
