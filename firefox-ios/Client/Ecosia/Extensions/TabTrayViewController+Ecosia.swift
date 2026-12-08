// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import UIKit

/// The tab tray's own backgrounds (its view and the panel container).
///
/// On iOS 26 the bottom scroll-edge effect behind the toolbar buttons replays these backgrounds, not the panel
/// on screen. The empty private panel is Ecosia's dark incognito surface, so the tray behind it has to be the
/// same colour or the bottom of the screen fades to light grey in light mode.
struct EcosiaTabTrayBackground: Equatable {
    let view: UIColor
    let panelContainer: UIColor

    init(view: UIColor, panelContainer: UIColor) {
        self.view = view
        self.panelContainer = panelContainer
    }

    init(theme: Theme, isEmptyPrivatePanel: Bool) {
        if isEmptyPrivatePanel {
            let incognito = theme.colors.ecosia.backgroundNeutralTertiary
            self.init(view: incognito, panelContainer: incognito)
        } else {
            self.init(view: theme.colors.layer1,
                      panelContainer: theme.isNova ? theme.colors.layer1 : theme.colors.layer3)
        }
    }

    /// Blends two backgrounds while the panels switch.
    static func mixed(from: Self, to: Self, progress: CGFloat) -> Self {
        return Self(view: mix(from.view, to.view, progress: progress),
                    panelContainer: mix(from.panelContainer, to.panelContainer, progress: progress))
    }

    private static func mix(_ from: UIColor, _ to: UIColor, progress: CGFloat) -> UIColor {
        let clamped = max(0, min(1, progress))
        guard clamped > 0 else { return from }
        guard clamped < 1 else { return to }
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        from.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        to.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r1 + (r2 - r1) * clamped,
                       green: g1 + (g2 - g1) * clamped,
                       blue: b1 + (b2 - b1) * clamped,
                       alpha: a1 + (a2 - a1) * clamped)
    }
}

extension TabTrayViewController {
    /// Whether the panel at `index` is the private panel showing its empty state.
    func ecosiaIsEmptyPrivatePanel(at index: Int) -> Bool {
        guard let panel = childPanelControllers[safe: index]?.topViewController as? TabDisplayPanelViewController,
              panel.panelType == .privateTabs else { return false }
        return Int(tabTrayState.privateTabsCount) == 0
    }

    /// The tray backgrounds for the panel that's selected.
    func ecosiaTrayBackground(theme: Theme) -> EcosiaTabTrayBackground {
        let isEmptyPrivatePanel = tabTrayState.isPrivateMode && Int(tabTrayState.privateTabsCount) == 0
        return EcosiaTabTrayBackground(theme: theme, isEmptyPrivatePanel: isEmptyPrivatePanel)
    }

    /// The tray backgrounds part way through switching from one panel to another.
    func ecosiaTrayBackground(fromIndex: Int, toIndex: Int, progress: CGFloat) -> EcosiaTabTrayBackground? {
        guard let fromTheme = childPanelThemes?[safe: fromIndex],
              let toTheme = childPanelThemes?[safe: toIndex] else { return nil }
        let from = EcosiaTabTrayBackground(theme: fromTheme,
                                           isEmptyPrivatePanel: ecosiaIsEmptyPrivatePanel(at: fromIndex))
        let to = EcosiaTabTrayBackground(theme: toTheme,
                                         isEmptyPrivatePanel: ecosiaIsEmptyPrivatePanel(at: toIndex))
        return .mixed(from: from, to: to, progress: progress)
    }
}
