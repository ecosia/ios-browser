// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit
import Ecosia

extension HomepageViewController {

    /// Opens the NTP ready to type for users in the NTP keyboard up experiment.
    /// Safe to call repeatedly: it does nothing once the omnibox is focused.
    func focusNTPSearchIfNeeded() {
        guard NTPKeyboardUpExperiment.focusesSearchOnNTP,
              view.window != nil,
              let searchBar = ntpSearchBar,
              !searchBar.isFirstResponder,
              ecosiaAdapter?.isSelectedTabNormalHomepage == true,
              !isCoveredByPresentedScreen
        else { return }
        // The default browser prompt goes first; closing it calls this again.
        guard !BrowserViewController.isEcosiaDefaultBrowserPromoDue else {
            (parent as? BrowserViewController)?.ecosiaPresentDefaultBrowserPromoIfOnNTP()
            return
        }
        _ = searchBar.becomeFirstResponder()
    }

    /// Checks the NTP and its ancestors. A screen being dismissed doesn't count, so the first NTP gets the keyboard
    /// as the welcome screen goes away.
    private var isCoveredByPresentedScreen: Bool {
        var controller: UIViewController? = self
        while let current = controller {
            if let presented = current.presentedViewController, !presented.isBeingDismissed {
                return true
            }
            controller = current.parent
        }
        return false
    }
}
