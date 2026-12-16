// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Shared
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

extension Wallpaper {
    /// Stored image name for this device's portrait image, e.g. `kenya_iPhone_portrait`.
    var portraitID: String {
        fileName(for: UIDeviceDetails.userInterfaceIdiom == .pad ? .iPadPortrait : .iPhonePortrait)
    }

    /// Stored image name for this device's landscape image, e.g. `kenya_iPad_landscape`.
    var landscapeID: String {
        fileName(for: UIDeviceDetails.userInterfaceIdiom == .pad ? .iPadLandscape : .iPhoneLandscape)
    }

    /// This device's portrait image. Firefox 162 replaced `portrait` with one property per device.
    var portrait: UIImage? {
        image(for: UIDeviceDetails.userInterfaceIdiom == .pad ? .iPadPortrait : .iPhonePortrait)
    }

    /// This device's landscape image. Firefox 162 replaced `landscape` with one property per device.
    var landscape: UIImage? {
        image(for: UIDeviceDetails.userInterfaceIdiom == .pad ? .iPadLandscape : .iPhoneLandscape)
    }
}
