// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import Ecosia

extension WallpaperManifest {
    /// Appends folders dated around `date` that reuse the first image, so QA can check `available` without a CDN change.
    /// Only the `debug_shown_*` folders should appear in the picker.
    func addingDebugAvailabilityFolders(around date: Date, timeZone: TimeZone = .current) -> WallpaperManifest {
        guard let sample = items.images.first else { return self }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let day: (Int) -> WallpaperDay = { offset in
            let shifted = calendar.date(byAdding: .day, value: offset, to: date) ?? date
            return WallpaperDay(shifted, timeZone: timeZone)
        }
        let cases: [(name: String, available: WallpaperAvailability)] = [
            ("debug_shown_today_only", WallpaperAvailability(from: day(0), until: day(0))),
            ("debug_shown_from_yesterday", WallpaperAvailability(from: day(-1))),
            ("debug_shown_until_tomorrow", WallpaperAvailability(until: day(1))),
            ("debug_hidden_ended_yesterday", WallpaperAvailability(until: day(-1))),
            ("debug_hidden_starts_tomorrow", WallpaperAvailability(from: day(1)))
        ]

        let folders = cases.map { name, available in
            // Each copy needs its own ID, which is also its storage folder name.
            let image = WallpaperManifestImage(id: "\(name.replacingOccurrences(of: "_", with: "-"))-\(sample.id)",
                                               title: sample.title,
                                               thumbnail: sample.thumbnail,
                                               phone: sample.phone,
                                               tablet: sample.tablet,
                                               logoTextColor: sample.logoTextColor)
            let folder = WallpaperManifestFolder(id: name, title: name, available: available, items: [.image(image)])
            return WallpaperManifestItem.folder(folder)
        }
        return WallpaperManifest(items: items + folders)
    }
}
