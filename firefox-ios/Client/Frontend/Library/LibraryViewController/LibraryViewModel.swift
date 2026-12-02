// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Ecosia
import Foundation

@MainActor
class LibraryViewModel {
    let profile: Profile
    let panelDescriptors: [LibraryPanelDescriptor]
    var selectedPanel: LibraryPanelType?

    var segmentedControlItems: [UIImage] {
        /* Ecosia: Use Ecosia bookmarksEmpty and history assets instead of Firefox bookmarkTrayFill and history
        [UIImage(named: StandardImageIdentifiers.Large.bookmarkTrayFill) ?? UIImage(),
         UIImage(named: StandardImageIdentifiers.Large.history) ?? UIImage(),
        */
        [UIImage(named: "bookmarksEmpty") ?? UIImage(),
         UIImage.ecosia(named: "history")?.withRenderingMode(.alwaysTemplate) ?? UIImage(),
         UIImage(named: StandardImageIdentifiers.Large.download) ?? UIImage(),
         UIImage(named: StandardImageIdentifiers.Large.readingList) ?? UIImage()]
    }

    init(withProfile profile: Profile) {
        self.profile = profile
        self.panelDescriptors = LibraryPanelHelper(profile: profile).enabledPanels
    }
}
