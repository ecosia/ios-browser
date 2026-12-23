// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Ecosia
import Foundation
import Shared

/// Variant B of the NTP keyboard up experiment: after time away the app opens on an NTP,
/// and the tab the user left stays open.
@MainActor
struct NTPReturnAfterTimeAwayHandler {
    static let timeAway: TimeInterval = 4 * 60 * 60
    static let lastActiveTimestampKey = "LastActiveTimestamp"

    var isEnabled: () -> Bool = { NTPKeyboardUpExperiment.returnsToNTPAfterTimeAway }
    var tabManager: (WindowUUID) -> TabManager = { (AppContainer.shared.resolve() as WindowManager).tabManager(for: $0) }
    var prefs: () -> Prefs = { (AppContainer.shared.resolve() as Profile).prefs }
    var userDefaults: UserDefaults = .standard
    var trackReturn: () -> Void = { Analytics.shared.ntpReturnedAfterTimeAway() }
    var whenTabsRestored: (WindowUUID, @escaping @MainActor () -> Void) -> Void = { windowUUID, action in
        AppEventQueue.wait(for: .tabRestoration(windowUUID)) { ensureMainThread { action() } }
    }

    /// - Returns: `true` when it selected an NTP tab right away.
    func returnToNTPIfNeeded(windowUUID: WindowUUID, now: Date) -> Bool {
        guard isEnabled(),
              let lastActive = userDefaults.object(forKey: Self.lastActiveTimestampKey) as? Date,
              now.timeIntervalSince(lastActive) >= Self.timeAway
        else { return false }

        let tabManager = tabManager(windowUUID)
        guard tabManager.tabRestoreHasFinished else {
            // On a cold launch the app becomes active before the open tabs are back.
            whenTabsRestored(windowUUID) { _ = selectNTPIfAllowed(in: tabManager) }
            return false
        }
        return selectNTPIfAllowed(in: tabManager)
    }

    private func selectNTPIfAllowed(in tabManager: TabManager) -> Bool {
        let startAtHome = StartAtHomeHelper(prefs: prefs(), isRestoringTabs: !tabManager.tabRestoreHasFinished)
        guard !startAtHome.shouldSkipStartHome,
              tabManager.selectedTab?.isPrivate != true
        else { return false }

        tabManager.selectTab(tabManager.normalTabs.last(where: \.isFxHomeTab) ?? addNTPTab(to: tabManager))
        trackReturn()
        return true
    }

    private func addNTPTab(to tabManager: TabManager) -> Tab {
        let tab = tabManager.addTab(nil, afterTab: nil, zombie: false, isPrivate: false)
        guard let homeURL = URL(string: "internal://local/about/home") else { return tab }
        tab.loadRequest(PrivilegedRequest(url: homeURL) as URLRequest)
        tab.url = homeURL
        return tab
    }
}
