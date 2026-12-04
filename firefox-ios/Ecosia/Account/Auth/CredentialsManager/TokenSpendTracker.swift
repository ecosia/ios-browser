// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Auth0
import Foundation

/// Reports refresh token rejections to Sentry, with what the device did before, to tell apart the causes of
/// refresh token reuse under rotation.
///
/// Each spend is persisted as in flight until it completes. A spend still marked from an earlier launch means the
/// app was killed mid-spend, possibly after Auth0 had already rotated the token, which `TokenSpendGuard` can't
/// prevent. The next rejection reports it.
struct TokenSpendTracker: @unchecked Sendable {

    /// What requested the current spend, e.g. "launch" or "fileUpload401".
    @TaskLocal static var trigger = "other"

    static let shared = TokenSpendTracker()

    struct Spend: Codable, Equatable {
        let id: UUID
        let operation: String
        let trigger: String
        let launchID: UUID
        let startedAt: Date
    }

    private static let currentLaunchID = UUID()
    private static let inFlightKey = "TokenSpendTracker.inFlight"
    private static let interruptedKey = "TokenSpendTracker.interrupted"
    private static let lastSuccessKey = "TokenSpendTracker.lastSuccessAt"

    private let defaults: UserDefaults
    private let launchID: UUID
    private let report: @Sendable (String) -> Void

    init(defaults: UserDefaults = .standard,
         launchID: UUID = currentLaunchID,
         report: @escaping @Sendable (String) -> Void = { EcosiaLogger.auth.sentry($0) }) {
        self.defaults = defaults
        self.launchID = launchID
        self.report = report
    }

    /// Runs a refresh token spend, recording it until it completes.
    func track<T>(_ operation: String,
                  isolation: isolated (any Actor)? = #isolation,
                  _ body: () async throws -> T) async throws -> T {
        let spend = begin(operation)
        do {
            let result = try await body()
            end(spend, error: nil)
            return result
        } catch {
            end(spend, error: error)
            throw error
        }
    }

    func begin(_ operation: String, trigger: String = Self.trigger, now: Date = Date()) -> Spend {
        if let previous = load(Self.inFlightKey), previous.launchID != launchID {
            save(previous, forKey: Self.interruptedKey)
        }
        let spend = Spend(id: UUID(), operation: operation, trigger: trigger, launchID: launchID, startedAt: now)
        save(spend, forKey: Self.inFlightKey)
        return spend
    }

    func end(_ spend: Spend, error: Error?, now: Date = Date()) {
        if load(Self.inFlightKey)?.id == spend.id {
            defaults.removeObject(forKey: Self.inFlightKey)
        }
        guard let error else {
            defaults.set(now, forKey: Self.lastSuccessKey)
            defaults.removeObject(forKey: Self.interruptedKey)
            return
        }
        guard Self.isRefreshTokenRejection(error) else { return }

        let interrupted = load(Self.interruptedKey).map {
            "\($0.operation)(\($0.trigger)) \(Self.ago($0.startedAt, now: now)) ago"
        } ?? "none"
        let lastSuccess = (defaults.object(forKey: Self.lastSuccessKey) as? Date).map { "\(Self.ago($0, now: now)) ago" } ?? "unknown"
        defaults.removeObject(forKey: Self.interruptedKey)
        report("Refresh token rejected op=\(spend.operation) trigger=\(spend.trigger) " +
               "interruptedSpend=\(interrupted) lastSuccessfulSpend=\(lastSuccess)")
    }

    static func isRefreshTokenRejection(_ error: Error) -> Bool {
        let cause = (error as? CredentialsManagerError)?.cause ?? error
        return (cause as? AuthenticationError)?.code == "invalid_grant"
    }

    /// Coarse buckets keep Sentry grouping usable.
    static func ago(_ date: Date, now: Date) -> String {
        let seconds = now.timeIntervalSince(date)
        switch seconds {
        case ..<30: return "<30s"
        case ..<300: return "<5m"
        case ..<3_600: return "<1h"
        case ..<86_400: return "<1d"
        default: return ">=1d"
        }
    }

    private func load(_ key: String) -> Spend? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Spend.self, from: $0) }
    }

    private func save(_ spend: Spend, forKey key: String) {
        if let data = try? JSONEncoder().encode(spend) {
            defaults.set(data, forKey: key)
        }
    }
}
