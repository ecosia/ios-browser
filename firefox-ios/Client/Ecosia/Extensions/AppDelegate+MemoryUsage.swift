// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Ecosia

extension AppDelegate {

    /// The numbers are in the message because Sentry breadcrumbs drop the log's extra fields.
    func ecosiaLogMemoryUsage(logger: Logger = DefaultLogger.shared) {
        let tabs = windowManager.allWindowTabManagers().flatMap(\.tabs)
        let liveWebViews = tabs.filter { $0.webView != nil }.count
        let used = AppMemory.footprintInBytes.map { "\($0 / 1_048_576)" } ?? "?"
        let available = AppMemory.availableInBytes / 1_048_576
        logger.log("Memory usage: app \(used) MB, available \(available) MB, tabs \(tabs.count), web views \(liveWebViews)",
                   level: .info,
                   category: .lifecycle)
    }
}
