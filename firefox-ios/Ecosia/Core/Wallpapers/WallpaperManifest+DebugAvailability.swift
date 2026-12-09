// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

extension WallpaperManifest {
    /// Appends folders dated around `date` that reuse the first image, so QA can check `available` without a CDN change.
    public func addingDebugAvailabilityFolders(around date: Date, timeZone: TimeZone = .current) -> WallpaperManifest {
        guard let sample = items.images.first else { return self }

        let day: (Int) -> WallpaperDay = { offset in
            let shifted = Calendar(identifier: .gregorian).date(byAdding: .day, value: offset, to: date) ?? date
            return WallpaperDay(shifted, timeZone: timeZone)
        }
        // Only the `debug_shown_*` folders should appear.
        let cases: [(name: String, available: WallpaperAvailability)] = [
            ("debug_shown_today_only", WallpaperAvailability(from: day(0), until: day(0))),
            ("debug_shown_from_yesterday", WallpaperAvailability(from: day(-1))),
            ("debug_shown_until_tomorrow", WallpaperAvailability(until: day(1))),
            ("debug_hidden_ended_yesterday", WallpaperAvailability(until: day(-1))),
            ("debug_hidden_starts_tomorrow", WallpaperAvailability(from: day(1)))
        ]

        let folders = cases.map { name, available in
            let image = sample.replacingID("\(name.replacingOccurrences(of: "_", with: "-"))-\(sample.id)")
            return WallpaperManifestItem.folder(WallpaperManifestFolder(id: name, title: name, available: available, items: [.image(image)]))
        }
        return WallpaperManifest(items: items + folders)
    }
}
