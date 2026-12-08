// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit

extension TopSiteCell {
    /// Layout constants for the NTP glass shortcut tile, kept apart from Firefox's `UX`.
    enum EcosiaUX {
        /// Favicon inside the label-less NTP shortcut tile
        static let glassIconSize: CGFloat = 36
        static let glassIconInset: CGFloat = (UX.imageBackgroundSize.width - glassIconSize) / 2
        static let glassIconCornerRadius: CGFloat = 8
        /// Pin offset from the tile's top-left, clear of the rounded corner
        static let glassPinInset: CGFloat = 5
        /// Identifies the dark-tint overlay added by the glass style
        static let glassTintTag: Int = 9953

        /// Tablet design: a 24pt favicon on a 32pt white plate inside the glass tile
        static let tabletIconSize: CGFloat = 24
        static let tabletIconInset: CGFloat = (UX.imageBackgroundSize.width - tabletIconSize) / 2
        static let tabletIconCornerRadius: CGFloat = 6
        static let tabletPlateSize: CGFloat = 32
        static let tabletPlateCornerRadius: CGFloat = 8
        static let tabletPlateTag: Int = 9954
    }
}
