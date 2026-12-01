// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import UIKit

public enum ToolbarButtonGesture: Sendable {
    case tap
    case longPress
}

class ToolbarButton: UIButton,
                     ThemeApplicable,
                     UIGestureRecognizerDelegate,
                     Notifiable {
    private struct UX {
        static let verticalInset: CGFloat = 10
        static let horizontalInset: CGFloat = 10
        static let horizontalTextInset: CGFloat = 5
        static let badgeIconSize = CGSize(width: 20, height: 20)
        static let defaultMinimumPressDuration: TimeInterval = 0.5
        static let minimumPressDurationWithLargeContentViewer: TimeInterval = 1.5
        // Ecosia: Diameter of the circle drawn behind the icon
        static let circleBackgroundSize: CGFloat = 36
    }

    private var foregroundColorNormal: UIColor = .clear
    private var foregroundColorHighlighted: UIColor = .clear
    private var foregroundColorDisabled: UIColor = .clear
    private var foregroundTitleColorNormal: UIColor = .clear
    private var foregroundTitleColorHighlighted: UIColor = .clear
    private var backgroundColorNormal: UIColor = .clear

    private var badgeImageView: UIImageView?
    private var maskImageView: UIImageView?
    // Ecosia: Circle drawn behind the icon when the element asks for one
    private var circleBackgroundView: UIView?

    private var longPressRecognizer: UILongPressGestureRecognizer?
    private var onLongPress: ((UIButton) -> Void)?
    private var notificationCenter: NotificationProtocol?
    private var largeContentViewerInteraction: UILargeContentViewerInteraction?

    private var isTextButton = false
    private var hasCustomColor = false
    private var hasHighlightedColor = true
    // Used to determine whether we want to generate a new image
    // based on change in icon name
    private var lastIconName: String?
    // Cache the current element to avoid unnecessary reconfiguration.
    private var currentElement: ToolbarElement?

    override init(frame: CGRect) {
        super.init(frame: frame)

        configuration = UIButton.Configuration.plain()
        configuration?.contentInsets = NSDirectionalEdgeInsets(top: UX.verticalInset,
                                                               leading: UX.horizontalInset,
                                                               bottom: UX.verticalInset,
                                                               trailing: UX.horizontalInset)
        titleLabel?.adjustsFontForContentSizeCategory = true
    }

    open func configure(
        element: ToolbarElement,
        notificationCenter: NotificationProtocol = NotificationCenter.default) {
        guard var config = configuration else { return }

        // Skip reconfiguration if the element hasn't changed.
        if let currentElement, currentElement == element { return }
        currentElement = element

        removeLongPressGestureRecognizer()
        configureLongPressGestureRecognizerIfNeeded(for: element, notificationCenter: notificationCenter)
        configureCustomA11yActionIfNeeded(for: element)
        isSelected = element.isSelected
        isTextButton = element.title != nil
        hasCustomColor = element.hasCustomColor
        hasHighlightedColor = element.hasHighlightedColor
        // Ecosia: Circle behind the icon
        configureCircleBackground(isVisible: element.hasCircleBackground)

        self.notificationCenter = notificationCenter

        // TODO: FXIOS-13949 - To investigate if there's a better way to show loading spinner
        if let isLoading = element.loadingConfig?.isLoading, isLoading {
            makeLoadingButton()
            loadingA11yLabel = element.loadingConfig?.a11yLabel
        } else {
            hideLoadingIcon()
        }
        let image = imageConfiguredForRTL(for: element)
        let action = UIAction(title: element.title ?? element.a11yLabel,
                              image: image,
                              handler: { [weak self] _ in
            guard let self else { return }
            element.onSelected?(self)
            UIAccessibility.post(notification: .announcement, argument: element.a11yLabel)
        })

        config.image = image
        config.title = element.title
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = FXFontStyles.Regular.callout.scaledFont()
            return outgoing
        }

        if config.title != nil {
            config.contentInsets = NSDirectionalEdgeInsets(top: UX.verticalInset,
                                                           leading: UX.horizontalTextInset,
                                                           bottom: UX.verticalInset,
                                                           trailing: UX.horizontalTextInset)
        }

        isEnabled = element.isEnabled
        isAccessibilityElement = true
        accessibilityIdentifier = element.a11yId
        accessibilityLabel = element.a11yLabel
        accessibilityHint = element.a11yHint

        // Remove all existing actions for .touchUpInside before adding the new one
        // This ensures that we do not accumulate multiple actions for the same event,
        // which can cause the action to be called multiple times when the button is tapped.
        // By removing all existing actions first, we guarantee that only the new action
        // will be associated with the .touchUpInside event.
        removeTarget(nil, action: nil, for: .touchUpInside)
        addAction(action, for: .touchUpInside)

        showsLargeContentViewer = true
        largeContentTitle = element.a11yLabel
        largeContentImage = image

        configuration = config
        if let badgeName = element.badgeImageName {
            /* Ecosia: Forward badge customisation parameters (bundle, size, offsets) to support
               the Ecosia incognito icon loaded from the Ecosia asset catalog.
            addBadgeIcon(imageName: badgeName)
             */
            addBadgeIcon(imageName: badgeName, bundle: element.badgeBundle, size: element.badgeSize, xOffset: element.badgeXOffset, yOffset: element.badgeYOffset)
            if let maskImageName = element.maskImageName {
                addMaskIcon(maskImageName: maskImageName)
            }
        } else {
            // Remove badge & mask icons
            imageView?.subviews.forEach { view in
                guard view is UIImageView else { return }
                view.removeFromSuperview()
            }
        }
        layoutIfNeeded()
    }

    public required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override public func updateConfiguration() {
        guard var updatedConfiguration = configuration else { return }

        switch state {
        case .highlighted:
            updatedConfiguration.baseForegroundColor = isTextButton ?
                                                        foregroundTitleColorHighlighted :
                                                        foregroundColorHighlighted
        case .disabled:
            updatedConfiguration.baseForegroundColor = foregroundColorDisabled
        default:
            let iconButtonColor = isSelected ? foregroundColorHighlighted : foregroundColorNormal
            let textButtonColor = isSelected ? foregroundTitleColorHighlighted : foregroundTitleColorNormal
            updatedConfiguration.baseForegroundColor = isTextButton ? textButtonColor : iconButtonColor
        }

        updatedConfiguration.background.backgroundColor = backgroundColorNormal
        configuration = updatedConfiguration
    }

    /* Ecosia: Extended to accept bundle, size, and offset parameters for Ecosia badge customisation.
    private func addBadgeIcon(imageName: String) {
     */
    private func addBadgeIcon(imageName: String, bundle: Bundle? = nil, size: CGSize? = nil, xOffset: CGFloat? = nil, yOffset: CGFloat? = nil) {
        /* Ecosia: Apply template rendering for bundle-loaded badges so they inherit
           the button's foreground tint color in applyTheme.
        badgeImageView = UIImageView(image: UIImage(named: imageName))
         */
        var image = bundle != nil
            ? UIImage(named: imageName, in: bundle, compatibleWith: nil)
            : UIImage(named: imageName)
        if bundle != nil {
            image = image?.withRenderingMode(.alwaysTemplate)
        }
        badgeImageView = UIImageView(image: image)
        guard let badgeImageView, configuration?.image != nil else { return }
        badgeImageView.translatesAutoresizingMaskIntoConstraints = false

        imageView?.addSubview(badgeImageView)
        /* Ecosia: Forward size and offset parameters for Ecosia incognito badge positioning.
        applyBadgeConstraints(to: badgeImageView)
         */
        applyBadgeConstraints(to: badgeImageView, size: size, xOffset: xOffset, yOffset: yOffset)
    }

    private func addMaskIcon(maskImageName: String) {
        maskImageView = UIImageView(image: UIImage(named: maskImageName))
        guard let maskImageView, let badgeImageView else { return }
        maskImageView.translatesAutoresizingMaskIntoConstraints = false

        maskImageView.addSubview(badgeImageView)
        imageView?.addSubview(maskImageView)
        applyBadgeConstraints(to: maskImageView)
    }

    /* Ecosia: Extended to accept size and position overrides for the Ecosia incognito badge.
    private func applyBadgeConstraints(to imageView: UIImageView) {
     */
    private func applyBadgeConstraints(to imageView: UIImageView, size: CGSize? = nil, xOffset: CGFloat? = nil, yOffset: CGFloat? = nil) {
        let resolvedSize = size ?? UX.badgeIconSize
        NSLayoutConstraint.activate([
            /* Ecosia: Use resolvedSize so per-badge size overrides are respected; falls back to UX.badgeIconSize.
            imageView.widthAnchor.constraint(equalToConstant: UX.badgeIconSize.width),
            imageView.heightAnchor.constraint(equalToConstant: UX.badgeIconSize.height),
             */
            imageView.widthAnchor.constraint(equalToConstant: resolvedSize.width),
            imageView.heightAnchor.constraint(equalToConstant: resolvedSize.height),
            /* Ecosia: Apply xOffset/yOffset so the incognito badge can be nudged without changing
               the default badge position for all other badges.
            imageView.leadingAnchor.constraint(equalTo: centerXAnchor),
            imageView.bottomAnchor.constraint(equalTo: centerYAnchor)
             */
            imageView.leadingAnchor.constraint(equalTo: centerXAnchor, constant: xOffset ?? 0),
            imageView.bottomAnchor.constraint(equalTo: centerYAnchor, constant: yOffset ?? 0)
        ])
    }

    private func configureLongPressGestureRecognizerIfNeeded(for element: ToolbarElement,
                                                             notificationCenter: NotificationProtocol) {
        guard element.onLongPress != nil else { return }
        onLongPress = element.onLongPress
        let longPressRecognizer = UILongPressGestureRecognizer(
            target: self,
            action: #selector(handleLongPress)
        )
        longPressRecognizer.delegate = self
        addGestureRecognizer(longPressRecognizer)
        self.longPressRecognizer = longPressRecognizer
        setMinimumPressDuration()

        let largeContentViewerInteraction = UILargeContentViewerInteraction()
        self.largeContentViewerInteraction = largeContentViewerInteraction
        addInteraction(largeContentViewerInteraction)

        startObservingNotifications(
            withNotificationCenter: notificationCenter,
            forObserver: self,
            observing: [UILargeContentViewerInteraction.enabledStatusDidChangeNotification]
        )
    }

    private func configureCustomA11yActionIfNeeded(for element: ToolbarElement) {
        guard let a11yCustomActionName = element.a11yCustomActionName,
              let a11yCustomAction = element.a11yCustomAction else { return }
        let a11yAction = UIAccessibilityCustomAction(name: a11yCustomActionName) { _ in
            a11yCustomAction()
            return true
        }
        accessibilityCustomActions = [a11yAction]
    }

    private func imageConfiguredForRTL(for element: ToolbarElement) -> UIImage? {
        // Avoid creating a new image if existing image exists and the icon name is the same
        if element.iconName == lastIconName, let existingImage = configuration?.image {
            return existingImage
        }

        guard let iconName = element.iconName, let baseImage = UIImage(named: iconName) else {
            return nil
        }
        let image = element.templateModeForImage
            ? baseImage.withRenderingMode(.alwaysTemplate)
            : baseImage

        lastIconName = element.iconName

        return element.isFlippedForRTL ? image.imageFlippedForRightToLeftLayoutDirection() : image
    }

    // Ecosia: Coloured in applyTheme, which the toolbar calls after every configure
    private func configureCircleBackground(isVisible: Bool) {
        guard isVisible else {
            circleBackgroundView?.removeFromSuperview()
            circleBackgroundView = nil
            return
        }
        guard circleBackgroundView == nil else { return }

        let circleView: UIView = .build { view in
            view.isUserInteractionEnabled = false
            view.layer.cornerRadius = UX.circleBackgroundSize / 2
        }
        insertSubview(circleView, at: 0)
        NSLayoutConstraint.activate([
            circleView.centerXAnchor.constraint(equalTo: centerXAnchor),
            circleView.centerYAnchor.constraint(equalTo: centerYAnchor),
            circleView.widthAnchor.constraint(equalToConstant: UX.circleBackgroundSize),
            circleView.heightAnchor.constraint(equalToConstant: UX.circleBackgroundSize)
        ])
        circleBackgroundView = circleView
    }

    // MARK: - Loading Icon for Translation Button
    // TODO: FXIOS-13949 - To investigate if there's a better way to show loading spinner
    private var spinner: UIActivityIndicatorView?
    private var loadingA11yLabel: String?

    private func makeLoadingButton(style: UIActivityIndicatorView.Style = .medium) {
        if spinner == nil {
            let loadingView = UIActivityIndicatorView(style: style)
            loadingView.translatesAutoresizingMaskIntoConstraints = false
            addSubview(loadingView)
            NSLayoutConstraint.activate([
                loadingView.centerXAnchor.constraint(equalTo: centerXAnchor),
                loadingView.centerYAnchor.constraint(equalTo: centerYAnchor)
            ])
            spinner = loadingView
        }
        spinner?.startAnimating()
    }

    private func hideLoadingIcon() {
        if let loadingA11yLabel, spinner != nil && UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .announcement, argument: loadingA11yLabel)
        }
        spinner?.stopAnimating()
        spinner?.removeFromSuperview()
        spinner = nil
    }

    private func removeLongPressGestureRecognizer() {
        guard let recognizer = longPressRecognizer, let interaction = largeContentViewerInteraction else { return }
        removeGestureRecognizer(recognizer)
        longPressRecognizer = nil

        removeInteraction(interaction)
        largeContentViewerInteraction = nil
    }

    private func setMinimumPressDuration() {
        // The default long press duration is 0.5. Here we extend it if
        // UILargeContentViewInteraction is enabled to allow the large content
        // viewer time to display the content
        var minimumPressDuration: TimeInterval = UX.defaultMinimumPressDuration
        if UILargeContentViewerInteraction.isEnabled {
            minimumPressDuration = UX.minimumPressDurationWithLargeContentViewer
        }
        longPressRecognizer?.minimumPressDuration = minimumPressDuration
    }

    // MARK: - Selectors
    @objc
    private func handleLongPress(_ gestureRecognizer: UILongPressGestureRecognizer) {
        if gestureRecognizer.state == .began {
            let generator = UIImpactFeedbackGenerator(style: .heavy)
            generator.impactOccurred()

            // Cancel showing the large content viewer
            largeContentViewerInteraction?.gestureRecognizerForExclusionRelationship.state = .cancelled

            onLongPress?(self)
        }
    }

    // MARK: Notifiable
    func handleNotifications(_ notification: Notification) {
        guard notification.name == UILargeContentViewerInteraction.enabledStatusDidChangeNotification else { return }

        ensureMainThread {
            self.setMinimumPressDuration()
        }
    }

    // MARK: - ThemeApplicable
    public func applyTheme(theme: Theme) {
        let colors = theme.colors
        foregroundColorNormal = hasCustomColor ? colors.iconSecondary : colors.iconPrimary
        foregroundColorHighlighted = hasHighlightedColor ? colors.actionPrimary : foregroundColorNormal
        foregroundColorDisabled = colors.iconDisabled
        backgroundColorNormal = .clear

        foregroundTitleColorNormal = colors.textAccent
        foregroundTitleColorHighlighted = colors.actionPrimaryHover

        badgeImageView?.layer.borderColor = colors.layer1.cgColor
        badgeImageView?.backgroundColor = maskImageView == nil ? colors.layer1 : .clear
        /* Ecosia: Use the button's foreground tint for no-mask badges (e.g. incognito icon)
           so it matches the back/forward arrow color instead of being invisible.
        badgeImageView?.tintColor = maskImageView == nil ? .clear : colors.actionInformation
         */
        badgeImageView?.tintColor = maskImageView == nil ? foregroundColorNormal : colors.actionInformation
        maskImageView?.tintColor = colors.layer1
        // Ecosia: Circle behind the icon
        circleBackgroundView?.backgroundColor = colors.ecosia.backgroundSecondary
        setNeedsUpdateConfiguration()
    }

    // MARK: - UIGestureRecognizerDelegate
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            let recognizerRelationship = largeContentViewerInteraction?.gestureRecognizerForExclusionRelationship
            return gestureRecognizer == longPressRecognizer && otherGestureRecognizer == recognizerRelationship
    }
}
