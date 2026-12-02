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
    @MainActor
    var isReduceTransparencyEnabled: Bool { !isBlurring }

    @MainActor
    var glassEffectAlpha: CGFloat { isBlurring ? 0 : 1 }

    @MainActor
    var novaToolbarGlassEffectAlpha: CGFloat { glassEffectAlpha }

    func shouldShowNavigationToolbar(for traitCollection: UITraitCollection) -> Bool { true }
    func shouldShowTabStrip(for traitCollection: UITraitCollection) -> Bool { false }

    @MainActor
    func shouldBlur() -> Bool { isBlurring }

    func backgroundAlpha() -> CGFloat { isBlurring ? 0.85 : 1 }
}
