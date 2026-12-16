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

    /// A wallpaper shown from the app bundle instead of being downloaded.
    static func ecosiaBundled(withID id: String) -> Wallpaper? {
        id == ecosiaForest.id ? ecosiaForest : nil
    }
}
