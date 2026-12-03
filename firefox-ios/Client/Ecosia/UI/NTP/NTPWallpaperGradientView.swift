// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit
import Common

/// Fades the bottom of the NTP wallpaper into the toolbar colour behind the top sites and the omnibox.
///
/// As in Figma (MOB-5310): the fade runs from the top of the top sites row to the omnibox's bottom edge,
/// stays clear down to 31% and reaches the toolbar colour at 100%. Below the omnibox it is solid, so
/// the toolbar area matches the toolbar and the fade never reaches past the omnibox.
final class NTPWallpaperGradientView: UIView, ThemeApplicable {

    struct UX {
        /// Figma's first stop: fully clear down to here.
        static let clearLocation: NSNumber = 0.31
        static let opaqueLocation: NSNumber = 1
    }

    private let fadeView = FadeView()
    private let solidView = UIView()
    private var fadeHeightConstraint: NSLayoutConstraint?
    private var fadeEndConstraint: NSLayoutConstraint?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        fadeView.gradientLayer?.locations = [UX.clearLocation, UX.opaqueLocation]
        fadeView.gradientLayer?.startPoint = CGPoint(x: 0.5, y: 0)
        fadeView.gradientLayer?.endPoint = CGPoint(x: 0.5, y: 1)
        addSubview(fadeView)
        addSubview(solidView)
    }

    required init?(coder: NSCoder) { nil }

    /// Fills `container` from `fadeHeight` above `fadeEnd` down to the container's bottom.
    /// - Parameters:
    ///   - fadeEnd: where the fade reaches the toolbar colour, the omnibox's resting bottom edge.
    ///   - fadeEndOffset: added to `fadeEnd` (negative moves it up).
    ///   - fadeHeight: the top sites row and the omnibox, from the row's top to the omnibox's bottom.
    ///     Updated with `setFadeHeight(_:)` once the row's actual position is known.
    func pin(to container: UIView, fadeEnd: NSLayoutYAxisAnchor, fadeEndOffset: CGFloat, fadeHeight: CGFloat) {
        [self, fadeView, solidView].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        let fadeHeightConstraint = fadeView.heightAnchor.constraint(equalToConstant: fadeHeight)
        self.fadeHeightConstraint = fadeHeightConstraint
        let fadeEndConstraint = fadeView.bottomAnchor.constraint(equalTo: fadeEnd, constant: fadeEndOffset)
        self.fadeEndConstraint = fadeEndConstraint
        NSLayoutConstraint.activate([
            leadingAnchor.constraint(equalTo: container.leadingAnchor),
            trailingAnchor.constraint(equalTo: container.trailingAnchor),
            bottomAnchor.constraint(equalTo: container.bottomAnchor),

            fadeView.topAnchor.constraint(equalTo: topAnchor),
            fadeView.leadingAnchor.constraint(equalTo: leadingAnchor),
            fadeView.trailingAnchor.constraint(equalTo: trailingAnchor),
            fadeEndConstraint,
            fadeHeightConstraint,

            solidView.topAnchor.constraint(equalTo: fadeView.bottomAnchor),
            solidView.leadingAnchor.constraint(equalTo: leadingAnchor),
            solidView.trailingAnchor.constraint(equalTo: trailingAnchor),
            solidView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    /// Moves the fade's top while its end stays at the omnibox's resting bottom edge.
    func setFadeHeight(_ fadeHeight: CGFloat) {
        guard let fadeHeightConstraint, fadeHeightConstraint.constant != fadeHeight else { return }
        fadeHeightConstraint.constant = fadeHeight
    }

    /// Moves the fade's end along with the omnibox's resting bottom edge (it differs on tablet).
    func setFadeEndOffset(_ fadeEndOffset: CGFloat) {
        guard let fadeEndConstraint, fadeEndConstraint.constant != fadeEndOffset else { return }
        fadeEndConstraint.constant = fadeEndOffset
    }

    func applyTheme(theme: Theme) {
        // Same colour as the NTP's bottom toolbar so the wallpaper blends into it.
        let color = theme.colors.ntpToolbarBackground
        fadeView.gradientLayer?.colors = [color.withAlphaComponent(0).cgColor, color.cgColor]
        solidView.backgroundColor = color
    }
}

private final class FadeView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }

    var gradientLayer: CAGradientLayer? { layer as? CAGradientLayer }
}
