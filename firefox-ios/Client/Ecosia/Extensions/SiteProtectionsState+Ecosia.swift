// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Shared

extension SiteProtectionsState {
    var ecosiaMenuTitle: String {
        switch self {
        case .on:
            return .MainMenu.SiteProtection.ProtectionsOn
        case .off:
            return .MainMenu.SiteProtection.ProtectionsOff
        case .notSecure:
            return .MainMenu.SiteProtection.ConnectionNotSecure
        }
    }
}
