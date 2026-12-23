// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit

/// Queries Apple's default-browser API on a sparse schedule, since iOS only answers a few times a year.
@MainActor
public final class DefaultBrowserStatusChecker {
    static let nextCheckDateKey = "ecosiaDefaultBrowserStatusNextCheckDateKey"
    static let checkAfterPromptKey = "ecosiaDefaultBrowserStatusCheckAfterPromptKey"
    static let retryAvailabilityDateKey = "UIApplicationCategoryDefaultRetryAvailabilityDateErrorKey"
    static let checkInterval = DateComponents(month: 6)
    static let checkAfterPromptSkipWindow = DateComponents(day: 7)
    /// iOS 18.2 betas on which Firefox skips the API too (see `DefaultBrowserUtility.isRunningOnBlockListBetaOS`).
    static let blockedBetaBuilds = ["22C5109p", "22C5125e", "22C5131e", "22C5142a"]

    /// Mutable so tests can swap in a checker that never touches the system API or standard defaults.
    public static var shared = DefaultBrowserStatusChecker()

    private let defaults: UserDefaults
    private let calendar: Calendar
    private let now: () -> Date
    private let isFreshInstall: () -> Bool
    private let queryIsDefault: @MainActor () throws -> Bool?

    init(defaults: UserDefaults = .standard,
         calendar: Calendar = .current,
         now: @escaping () -> Date = Date.init,
         isFreshInstall: @escaping () -> Bool = { EcosiaInstallType.get() == .fresh },
         queryIsDefault: @escaping @MainActor () throws -> Bool? = DefaultBrowserStatusChecker.querySystem) {
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
        self.isFreshInstall = isFreshInstall
        self.queryIsDefault = queryIsDefault
    }

    /// Returns whether Ecosia is the default browser when a check is due and the system answers, `nil` otherwise.
    public func checkIfDue() -> Bool? {
        let currentDate = now()
        let isScheduledCheckDue = currentDate >= nextCheckDate(relativeTo: currentDate)
        let isCheckAfterPromptDue = defaults.bool(forKey: Self.checkAfterPromptKey)
        guard isScheduledCheckDue || isCheckAfterPromptDue else { return nil }

        do {
            guard let isDefault = try queryIsDefault() else { return nil }
            defaults.removeObject(forKey: Self.checkAfterPromptKey)
            if isScheduledCheckDue {
                schedule(calendar.date(byAdding: Self.checkInterval, to: currentDate))
            }
            return isDefault
        } catch {
            defaults.removeObject(forKey: Self.checkAfterPromptKey)
            // The extra check is a one-off; only the regular schedule waits for Apple's retry date.
            guard isScheduledCheckDue else { return nil }
            let retryDate = (error as NSError).userInfo[Self.retryAvailabilityDateKey] as? Date
            schedule(retryDate ?? calendar.date(byAdding: .day, value: 1, to: currentDate))
            return nil
        }
    }

    /// Adds one check at the next launch or resume, so a default set from the prompt is seen before the next
    /// regular check; the regular schedule is unchanged.
    public func requestCheckAfterPrompt() {
        let currentDate = now()
        // A regular check coming up soon already measures after the prompt, and two close queries risk a refusal.
        guard let soon = calendar.date(byAdding: Self.checkAfterPromptSkipWindow, to: currentDate),
              nextCheckDate(relativeTo: currentDate) > soon else { return }
        defaults.set(true, forKey: Self.checkAfterPromptKey)
    }

    private func nextCheckDate(relativeTo currentDate: Date) -> Date {
        if let stored = defaults.object(forKey: Self.nextCheckDateKey) as? Date {
            return stored
        }
        // New users are checked the day after their first launch; existing users right after updating.
        let firstCheck = isFreshInstall()
            ? calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: currentDate)) ?? currentDate
            : currentDate
        schedule(firstCheck)
        return firstCheck
    }

    private func schedule(_ date: Date?) {
        guard let date else { return }
        defaults.set(date, forKey: Self.nextCheckDateKey)
    }

    private static func querySystem() throws -> Bool? {
        guard #available(iOS 18.2, *) else { return nil }
        let systemVersion = ProcessInfo.processInfo.operatingSystemVersionString
        guard !blockedBetaBuilds.contains(where: systemVersion.contains) else { return nil }
        return try UIApplication.shared.isDefault(.webBrowser)
    }
}
