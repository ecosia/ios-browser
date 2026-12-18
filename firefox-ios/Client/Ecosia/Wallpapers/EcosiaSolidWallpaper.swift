// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

/// The plain NTP background, stored as a `Wallpaper` with no images so the NTP's own decorative background colour shows.
enum EcosiaSolidWallpaper {
    static let ID = "solid"

    static var wallpaper: Wallpaper {
        Wallpaper(id: ID, textColor: nil, cardColor: nil, logoTextColor: nil)
    }
}
