// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Client

import UIKit

/// Toolbar helper whose blur can be switched mid-test, standing in for toggling Reduce Transparency.
final class MockToolbarHelper: ToolbarHelperInterface {
    var isBlurring: Bool

    init(isBlurring: Bool) {
        self.isBlurring = isBlurring
    }

    var isToolbarRefactorEnabled: Bool { true }
    var isToolbarTranslucencyEnabled: Bool { true }
    var isToolbarTranslucencyRefactorEnabled: Bool { true }
    var isSwipingTabsEnabled: Bool { false }
    var userInterfaceIdiom: UIUserInterfaceIdiom { .phone }
    var isReduceTransparencyEnabled: Bool { !isBlurring }
    var glassEffectAlpha: CGFloat { isBlurring ? 0 : 1 }

    func shouldShowNavigationToolbar(for traitCollection: UITraitCollection) -> Bool { true }
    func shouldShowTopTabs(for traitCollection: UITraitCollection) -> Bool { false }
    func shouldBlur() -> Bool { isBlurring }
    func backgroundAlpha() -> CGFloat { isBlurring ? 0.85 : 1 }
}
