// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit

extension Wallpaper {
    /// The bundled `ntpBackground` photo, under its manifest ID so the picker shows it as selected.
    static var ecosiaForest: Wallpaper {
        Wallpaper(
            id: "forest",
            textColor: ecosiaDefault.textColor,
            cardColor: ecosiaDefault.cardColor,
            logoTextColor: ecosiaDefault.logoTextColor,
            bundledAssetName: "ntpBackground"
        )
    }

    /// Wallpapers shown from the app bundle instead of being downloaded, and offered in the picker when there's no manifest.
    static var ecosiaBundledWallpapers: [Wallpaper] {
        [ecosiaForest]
    }

    static func ecosiaBundled(withID id: String) -> Wallpaper? {
        ecosiaBundledWallpapers.first { $0.id == id }
    }

    /// Forest until the default project photo is bundled.
    static var ecosiaNewUserDefault: Wallpaper { ecosiaForest }

    /// Saved on upgrade with no wallpaper; the NTP has shown the Forest photo until now.
    static var ecosiaExistingUserDefault: Wallpaper { ecosiaForest }
}
