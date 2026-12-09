// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit

/// The plain NTP background in the theme's decorative background colour, stored as a `Wallpaper` with no images.
enum EcosiaSolidWallpaper {
    static let ID = "solid"

    static var wallpaper: Wallpaper {
        Wallpaper(id: ID, textColor: nil, cardColor: nil, logoTextColor: nil)
    }

    /// Follows the window's interface style, which the theme manager sets from the app theme.
    static var image: UIImage {
        let asset = UIImageAsset()
        asset.register(pixel(EcosiaLightTheme().colors.ecosia.backgroundPrimaryDecorative), with: UITraitCollection(userInterfaceStyle: .light))
        asset.register(pixel(EcosiaDarkTheme().colors.ecosia.backgroundPrimaryDecorative), with: UITraitCollection(userInterfaceStyle: .dark))
        return asset.image(with: .current)
    }

    private static func pixel(_ color: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        }
    }
}
