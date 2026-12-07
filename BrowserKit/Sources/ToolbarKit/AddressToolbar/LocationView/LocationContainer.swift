// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit
import Common

final class LocationContainer: UIView, ThemeApplicable {
    private enum UX {
        static let shadowRadius: CGFloat = 14
        static let shadowOpacity: Float = 1
        static let shadowOffset = CGSize(width: 0, height: 2)
        // Ecosia: Border when editing (legacy URLBarView overlay border)
        static let borderWidthEditing: CGFloat = 2
    }

    // Ecosia: cached so the border can be refreshed when only the minimized
    // state changes (e.g. address bar shrinking into its compact pill).
    private var isEditing = false
    private var isAddressBarMinimized = false
    private var borderTheme: Theme?

    // Ecosia: Liquid Glass background (iOS 26+), used for the iPad address bar as in the tablet designs
    private var glassView: UIVisualEffectView?
    private var usesGlassBackground = false

    init() {
        super.init(frame: .zero)
        setupShadow()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
        // Ecosia: Keep the glass shape in step with the container's corner radius
        glassView?.layer.cornerRadius = layer.cornerRadius
    }

    // Ecosia: Shows the Liquid Glass background in place of the solid fill and shadow.
    // The caller clears `backgroundColor` while it's on.
    func setUsesGlassBackground(_ usesGlass: Bool) {
        guard #available(iOS 26.0, *) else { return }
        guard usesGlass != usesGlassBackground else { return }
        usesGlassBackground = usesGlass

        if usesGlass {
            let glassView = self.glassView ?? makeGlassView()
            self.glassView = glassView
            glassView.effect = UIGlassEffect()
            glassView.isHidden = false
        } else if let glassView {
            // Setting the effect straight to nil doesn't remove the glass on iOS 26.0, see LocationView
            glassView.effect = UIBlurEffect()
            glassView.effect = nil
            glassView.isHidden = true
        }
        updateShadowOpacityBasedOn(isAddressBarMinimized: isAddressBarMinimized)
    }

    @available(iOS 26.0, *)
    private func makeGlassView() -> UIVisualEffectView {
        let glassView = UIVisualEffectView()
        glassView.translatesAutoresizingMaskIntoConstraints = false
        glassView.isUserInteractionEnabled = false
        glassView.clipsToBounds = true
        glassView.layer.cornerRadius = layer.cornerRadius
        insertSubview(glassView, at: 0)
        NSLayoutConstraint.activate([
            glassView.topAnchor.constraint(equalTo: topAnchor),
            glassView.leadingAnchor.constraint(equalTo: leadingAnchor),
            glassView.trailingAnchor.constraint(equalTo: trailingAnchor),
            glassView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        return glassView
    }

    private func setupShadow() {
        layer.shadowRadius = UX.shadowRadius
        layer.shadowOffset = UX.shadowOffset
        layer.shadowOpacity = UX.shadowOpacity
        layer.masksToBounds = false
    }

    func updateShadowOpacityBasedOn(isAddressBarMinimized: Bool) {
        self.isAddressBarMinimized = isAddressBarMinimized
        /* Ecosia: The glass draws its own edge, so it has no drop shadow
        let targetOpacity = isAddressBarMinimized ? 0 : UX.shadowOpacity
         */
        let targetOpacity = (isAddressBarMinimized || usesGlassBackground) ? 0 : UX.shadowOpacity
        if layer.shadowOpacity != targetOpacity {
            layer.shadowOpacity = targetOpacity
        }
        // Ecosia: re-evaluate the editing border too. While shrinking into
        // the compact pill the toolbar's editing state can still be true,
        // but the border should disappear alongside the shadow so the pill
        // doesn't carry a leftover outline.
        refreshEditingBorder()
    }

    // Ecosia: Update border based on editing state (legacy URLBarView overlay border styling)
    func updateBorder(isEditing: Bool, theme: Theme) {
        self.isEditing = isEditing
        self.borderTheme = theme
        refreshEditingBorder()
    }

    private func refreshEditingBorder() {
        let shouldShowBorder = isEditing && !isAddressBarMinimized
        if shouldShowBorder, let theme = borderTheme {
            layer.borderWidth = UX.borderWidthEditing
            layer.borderColor = theme.colors.ecosia.buttonBackgroundPrimary.cgColor
        } else {
            layer.borderWidth = 0
            layer.borderColor = nil
        }
    }

    // MARK: - ThemeApplicable
    func applyTheme(theme: Theme) {
        layer.shadowColor = theme.colors.shadowStrong.cgColor
    }
}
