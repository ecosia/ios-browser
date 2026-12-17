// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit
import WebKit
import Common
import Shared
import Ecosia

// MARK: - Focused chat (AI Chat answer experience prototype)
//
// While the selected tab shows AI Chat and an answer experience variant is on, the browser chrome (address
// toolbar and navigation toolbar) is hidden. A native close button stands in for the way out, and a strip in the
// page's background colour fills the status bar area. Prototype only:
// see `firefox-ios/EcosiaAIChat/explorations/01-hide-bars.md`.

/// Per-window state of focused chat, kept on the `BrowserViewController`.
@MainActor
final class FocusedChatChrome {
    enum UX {
        static let animationDuration: TimeInterval = 0.25
        static let closeButtonSize: CGFloat = 36
        static let minimumTapSize: CGFloat = 44
        static let closeButtonInset: CGFloat = .ecosia.space._s
        static let closeButtonTopInset: CGFloat = .ecosia.space._1s
        /// Leaves the 44 pt tap areas of neighbouring buttons touching but not overlapping.
        static let controlSpacing: CGFloat = .ecosia.space._1s
        static let pressedFillAlpha: CGFloat = 0.7
    }

    /// Whether the browser chrome is currently hidden for focused chat.
    var isApplied = false
    /// Bar heights from before they were hidden, so they can slide back in from off-screen.
    var addressToolbarHeight: CGFloat = 0
    var navigationToolbarHeight: CGFloat = 0
    let closeButton: FocusedChatControlButton = .build()
    /// Opens a native menu with the way to tabs, a new tab, search and the app menu.
    let moreButton: FocusedChatControlButton = .build()
    var moreButtonAfterCloseConstraint: NSLayoutConstraint?
    var moreButtonBeforeCloseConstraint: NSLayoutConstraint?
    /// Keeps the bars up from the moment search is picked until overlay mode starts.
    var isStartingSearch = false
    /// A back swipe from the screen edge, for when the web view has no page to go back to.
    let edgeSwipe = FocusedChatEdgeSwipe()
    let statusBarStrip: UIView = .build()
    /// Fills the home indicator area below the page, so the web view always ends at the safe area. Without it the
    /// web view grows under the home indicator, and WebKit doesn't always re-apply its bottom inset.
    let homeIndicatorSpacer: UIView = .build()
    var homeIndicatorSpacerHeightConstraint: NSLayoutConstraint?
    var closeButtonLeadingConstraint: NSLayoutConstraint?
    var closeButtonTrailingConstraint: NSLayoutConstraint?
    /// The selected tab's web view, whose URL changes as soon as a load starts, before the tab's URL does.
    weak var observedWebView: WKWebView?
    var urlObservation: NSKeyValueObservation?
    /// The web view focused chat made transparent, with what to restore when it leaves.
    weak var backgroundWebView: WKWebView?
    var backgroundWebViewWasOpaque = true
    var backgroundWebViewColor: UIColor?
    var pageBackgroundObservation: NSKeyValueObservation?
    var pageLoadingObservation: NSKeyValueObservation?
    var variant = AnswerExperienceVariant.current
    /// Lives as long as the window's `BrowserViewController`; its block holds that controller weakly.
    var variantObserver: NSObjectProtocol?

    var controls: [FocusedChatControlButton] { [closeButton, moreButton] }

    /// The colour for the strips: a page that is still loading hasn't reported its own colour yet.
    static func background(pageColor: UIColor?, isPageLoading: Bool, themeColor: UIColor) -> UIColor {
        guard !isPageLoading, let pageColor else { return themeColor }
        return pageColor
    }

    /// The colours for the buttons over the page: the text colour that stands out more against the page fills
    /// the button, and the other one draws its symbol. Each theme pairs a dark text colour with a light one.
    static func controlColors(pageColor: UIColor,
                              primary: UIColor,
                              inverse: UIColor) -> (fill: UIColor, symbol: UIColor) {
        contrastRatio(primary, pageColor) >= contrastRatio(inverse, pageColor)
            ? (primary, inverse)
            : (inverse, primary)
    }

    /// The WCAG contrast ratio, from 1 (none) to 21 (black on white).
    static func contrastRatio(_ first: UIColor, _ second: UIColor) -> CGFloat {
        let lighter = max(first.ecosiaRelativeLuminance, second.ecosiaRelativeLuminance)
        let darker = min(first.ecosiaRelativeLuminance, second.ecosiaRelativeLuminance)
        return (lighter + 0.05) / (darker + 0.05)
    }
}

/// A round button over the page in focused chat. Its tap area is at least 44 pt even though the circle is smaller,
/// and it dims while pressed.
final class FocusedChatControlButton: UIButton {
    var fillColor: UIColor = .clear {
        didSet { updateFill() }
    }

    override var isHighlighted: Bool {
        didSet { updateFill() }
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let dx = min(0, (bounds.width - FocusedChatChrome.UX.minimumTapSize) / 2)
        let dy = min(0, (bounds.height - FocusedChatChrome.UX.minimumTapSize) / 2)
        return bounds.insetBy(dx: dx, dy: dy).contains(point)
    }

    private func updateFill() {
        backgroundColor = isHighlighted
            ? fillColor.withAlphaComponent(FocusedChatChrome.UX.pressedFillAlpha)
            : fillColor
    }
}

/// Recognises a back swipe from the leading screen edge in focused chat. It only begins when `shouldBegin` allows,
/// so WebKit's own back swipe keeps working whenever the web view can go back.
@MainActor
final class FocusedChatEdgeSwipe: NSObject, UIGestureRecognizerDelegate {
    enum UX {
        static let minimumDistance: CGFloat = 80
        static let minimumVelocity: CGFloat = 300
    }

    var shouldBegin: @MainActor () -> Bool = { false }
    var onSwipe: @MainActor () -> Void = {}

    /// Whether a swipe that ended here counts as going back: far enough, or short but quick.
    static func completesSwipe(distance: CGFloat, velocity: CGFloat) -> Bool {
        guard distance > 0 else { return false }
        return distance >= UX.minimumDistance || velocity >= UX.minimumVelocity
    }

    @objc
    func handle(_ gesture: UIScreenEdgePanGestureRecognizer) {
        guard gesture.state == .ended, let view = gesture.view else { return }
        // Distance and velocity point away from the edge the swipe started at
        let direction: CGFloat = gesture.edges == .right ? -1 : 1
        let distance = gesture.translation(in: view).x * direction
        let velocity = gesture.velocity(in: view).x * direction
        if Self.completesSwipe(distance: distance, velocity: velocity) {
            onSwipe()
        }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        shouldBegin()
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }
}

extension Tab {
    /// Whether this tab's page is shown as focused chat under the current answer experience variant.
    var ecosiaIsFocusedChat: Bool {
        AnswerExperienceVariant.isFocusedChat(tabURL: url, webViewURL: webView?.url)
    }
}

extension UserScriptManager {
    /// Adds the answer experience page patch when its variant is on.
    static func ecosiaAddAnswerExperiencePagePatch(to webView: WKWebView?) {
        guard AnswerExperienceVariant.current.hasPagePatch else { return }
        let script = WKUserScript(source: AnswerExperienceVariant.pagePatchScriptSource,
                                  injectionTime: .atDocumentStart,
                                  forMainFrameOnly: true)
        webView?.configuration.userContentController.addUserScript(script)
    }
}

extension BrowserViewController {

    var ecosiaFocusedChat: FocusedChatChrome {
        if let chrome = objc_getAssociatedObject(self, &FocusedChatAssociatedKeys.chrome) as? FocusedChatChrome {
            return chrome
        }
        let chrome = FocusedChatChrome()
        objc_setAssociatedObject(self, &FocusedChatAssociatedKeys.chrome, chrome, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        setUpFocusedChatViews(chrome)
        chrome.variantObserver = NotificationCenter.default.addObserver(
            forName: AnswerExperienceVariant.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleAnswerExperienceVariantChange()
            }
        }
        return chrome
    }

    /// Whether the browser chrome is hidden for focused chat right now.
    var ecosiaIsFocusedChatApplied: Bool {
        (objc_getAssociatedObject(self, &FocusedChatAssociatedKeys.chrome) as? FocusedChatChrome)?.isApplied ?? false
    }

    /// The status bar style over the page-coloured strip, while in focused chat.
    var ecosiaFocusedChatStatusBarStyle: UIStatusBarStyle? {
        guard ecosiaIsFocusedChatApplied,
              let color = ecosiaFocusedChat.statusBarStrip.backgroundColor else { return nil }
        return color.ecosiaIsLight ? .darkContent : .lightContent
    }

    /// Hides or shows the browser chrome to match the selected tab. Called whenever the selected tab's URL
    /// changes or another tab is selected.
    func ecosiaUpdateFocusedChat(animated: Bool = true) {
        let chrome = ecosiaFocusedChat
        observeSelectedWebViewURL(chrome)
        let selectedWebView = tabManager.selectedTab?.webView
        let shouldApply = tabManager.selectedTab?.ecosiaIsFocusedChat == true
            && !addressToolbarContainer.inOverlayMode
            && !chrome.isStartingSearch
        guard shouldApply != chrome.isApplied else {
            if shouldApply { observePageBackground(of: selectedWebView, chrome: chrome) }
            return
        }
        chrome.isApplied = shouldApply

        if shouldApply {
            observePageBackground(of: selectedWebView, chrome: chrome)
            updateFocusedChatControlsPosition(chrome)
        } else {
            stopObservingPageBackground(chrome)
        }
        view.bringSubviewToFront(chrome.statusBarStrip)
        chrome.controls.forEach { view.bringSubviewToFront($0) }
        // Entering is instant so no frame shows the bars on the way in; leaving slides them back as before
        animateFocusedChatChrome(isApplied: shouldApply, animated: animated && !shouldApply, chrome: chrome)
    }

    // MARK: - Close button

    @objc
    func ecosiaDidTapFocusedChatClose() {
        guard ecosiaIsFocusedChatApplied, let tab = tabManager.selectedTab else { return }
        if let webView = tab.webView,
           let item = webView.backForwardList.backList.last(where: { !$0.url.isEcosiaAIChat }) {
            webView.go(to: item)
        } else {
            tab.loadRequest(PrivilegedRequest(url: HomePanelType.topSites.internalUrl) as URLRequest)
        }
        // Both loads change the web view's URL straight away, so the bars come back without waiting for the page
        ecosiaUpdateFocusedChat()
    }

    // MARK: - More menu

    private func makeFocusedChatMenu() -> UIMenu {
        UIMenu(children: [
            UIAction(title: String.TabsTray.TabsSelectorNormalTabsTitle,
                     image: UIImage(named: StandardImageIdentifiers.Large.tab)) { [weak self] _ in
                self?.showTabTray()
            },
            UIAction(title: String.KeyboardShortcuts.NewTab,
                     image: UIImage(named: StandardImageIdentifiers.Large.plus)) { [weak self] _ in
                guard let self else { return }
                let isPrivate = self.tabManager.selectedTab?.isPrivate ?? false
                self.openBlankNewTab(focusLocationField: false, isPrivate: isPrivate)
            },
            UIAction(title: String.localized(.search),
                     image: UIImage(named: StandardImageIdentifiers.Large.search)) { [weak self] _ in
                self?.focusedChatStartSearch()
            },
            UIAction(title: String.LegacyAppMenu.Toolbar.MenuButtonAccessibilityLabel,
                     image: UIImage(named: "elipsis")) { [weak self] _ in
                self?.didTapOnMenu(button: nil)
            },
        ])
    }

    /// Brings the bars back and starts editing the address, as tapping the address bar would. Leaving overlay
    /// mode without loading anything returns to focused chat through `ecosiaUpdateAddressToolbarVisibility`.
    private func focusedChatStartSearch() {
        let chrome = ecosiaFocusedChat
        chrome.isStartingSearch = true
        ecosiaUpdateFocusedChat()
        store.dispatch(ToolbarAction(windowUUID: windowUUID, actionType: ToolbarActionType.didStartEditingUrl))
        // From here overlay mode keeps the bars up; if it didn't start, focused chat comes back
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.ecosiaFocusedChat.isStartingSearch = false
            self.ecosiaUpdateFocusedChat()
        }
    }

    // MARK: - Private

    private var focusedChatNavigationToolbar: UIView? {
        bottomContainer.arrangedSubviews.first { $0 is NavigationToolbarContainer }
    }

    private func setUpFocusedChatViews(_ chrome: FocusedChatChrome) {
        let strip = chrome.statusBarStrip
        strip.alpha = 0
        strip.isUserInteractionEnabled = false
        view.addSubview(strip)

        let spacer = chrome.homeIndicatorSpacer
        spacer.isHidden = true
        spacer.isUserInteractionEnabled = false
        bottomContainer.addArrangedSubview(spacer)
        chrome.homeIndicatorSpacerHeightConstraint = spacer.heightAnchor.constraint(equalToConstant: 0)
        chrome.homeIndicatorSpacerHeightConstraint?.isActive = true

        let symbol = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        let button = chrome.closeButton
        button.setImage(UIImage(systemName: "xmark", withConfiguration: symbol), for: .normal)
        button.accessibilityLabel = String.localized(.closeAIChat)
        button.addTarget(self, action: #selector(ecosiaDidTapFocusedChatClose), for: .touchUpInside)

        let more = chrome.moreButton
        more.setImage(UIImage(systemName: "ellipsis", withConfiguration: symbol), for: .normal)
        more.accessibilityLabel = String.Bookmarks.Menu.MoreOptionsA11yLabel
        more.menu = makeFocusedChatMenu()
        more.showsMenuAsPrimaryAction = true

        let safeArea = view.safeAreaLayoutGuide
        let size = FocusedChatChrome.UX.closeButtonSize
        let topInset = FocusedChatChrome.UX.closeButtonTopInset
        for control in chrome.controls {
            control.layer.cornerRadius = size / 2
            control.layer.shadowColor = UIColor.black.cgColor
            control.layer.shadowOpacity = 0.15
            control.layer.shadowRadius = 6
            control.layer.shadowOffset = CGSize(width: 0, height: 2)
            control.alpha = 0
            control.isHidden = true
            view.addSubview(control)
            NSLayoutConstraint.activate([
                control.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: topInset),
                control.widthAnchor.constraint(equalToConstant: size),
                control.heightAnchor.constraint(equalToConstant: size),
            ])
        }

        chrome.closeButtonLeadingConstraint = button.leadingAnchor.constraint(
            equalTo: safeArea.leadingAnchor, constant: FocusedChatChrome.UX.closeButtonInset)
        chrome.closeButtonTrailingConstraint = button.trailingAnchor.constraint(
            equalTo: safeArea.trailingAnchor, constant: -FocusedChatChrome.UX.closeButtonInset)
        chrome.moreButtonAfterCloseConstraint = more.leadingAnchor.constraint(
            equalTo: button.trailingAnchor, constant: FocusedChatChrome.UX.controlSpacing)
        chrome.moreButtonBeforeCloseConstraint = more.trailingAnchor.constraint(
            equalTo: button.leadingAnchor, constant: -FocusedChatChrome.UX.controlSpacing)
        NSLayoutConstraint.activate([
            strip.topAnchor.constraint(equalTo: view.topAnchor),
            strip.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            strip.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            strip.bottomAnchor.constraint(equalTo: safeArea.topAnchor),
        ])

        setUpFocusedChatEdgeSwipe(chrome)
    }

    private func setUpFocusedChatEdgeSwipe(_ chrome: FocusedChatChrome) {
        let gesture = UIScreenEdgePanGestureRecognizer(target: chrome.edgeSwipe,
                                                       action: #selector(FocusedChatEdgeSwipe.handle(_:)))
        gesture.edges = view.effectiveUserInterfaceLayoutDirection == .rightToLeft ? .right : .left
        gesture.delegate = chrome.edgeSwipe
        chrome.edgeSwipe.shouldBegin = { [weak self] in
            // With a page to go back to, WebKit's own back swipe takes over
            guard let self, self.ecosiaIsFocusedChatApplied else { return false }
            return self.tabManager.selectedTab?.webView?.canGoBack != true
        }
        chrome.edgeSwipe.onSwipe = { [weak self] in
            self?.ecosiaDidTapFocusedChatClose()
        }
        view.addGestureRecognizer(gesture)
    }

    /// Top-left over the web logo while AI Chat's own header (with its menu at the top right) is showing;
    /// top-right, as in the mockup, once the page patch hides that header. The "…" sits on the inner side of the ×,
    /// so neither covers AI Chat's menu.
    private func updateFocusedChatControlsPosition(_ chrome: FocusedChatChrome) {
        let isTrailing = AnswerExperienceVariant.current.hasPagePatch
        let leading = [chrome.closeButtonLeadingConstraint, chrome.moreButtonAfterCloseConstraint]
        let trailing = [chrome.closeButtonTrailingConstraint, chrome.moreButtonBeforeCloseConstraint]
        // Deactivate first, so the buttons are never pinned to both sides at once
        (isTrailing ? leading : trailing).forEach { $0?.isActive = false }
        (isTrailing ? trailing : leading).forEach { $0?.isActive = true }
        updateFocusedChatControlColors(chrome)
    }

    /// Picks the button colours against the page's colour, so they keep 3:1 contrast even when AI Chat and the
    /// app use different themes.
    private func updateFocusedChatControlColors(_ chrome: FocusedChatChrome) {
        let colors = themeManager.getCurrentTheme(for: windowUUID).colors.ecosia
        let controlColors = FocusedChatChrome.controlColors(
            pageColor: chrome.statusBarStrip.backgroundColor ?? colors.backgroundPrimary,
            primary: colors.textPrimary,
            inverse: colors.textInversePrimary
        )
        for control in chrome.controls {
            control.fillColor = controlColors.fill
            control.tintColor = controlColors.symbol
        }
    }

    /// An AI Chat load changes the web view's URL right away, while the tab's URL waits for the page to commit.
    private func observeSelectedWebViewURL(_ chrome: FocusedChatChrome) {
        let webView = AnswerExperienceVariant.current.hidesBrowserChrome ? tabManager.selectedTab?.webView : nil
        guard chrome.observedWebView !== webView || webView == nil else { return }
        chrome.observedWebView = webView
        chrome.urlObservation = webView?.observe(\.url) { [weak self] _, _ in
            ensureMainThread {
                self?.ecosiaUpdateFocusedChat()
            }
        }
    }

    private func observePageBackground(of webView: WKWebView?, chrome: FocusedChatChrome) {
        guard let webView, chrome.backgroundWebView !== webView else { return }
        stopObservingPageBackground(chrome)
        chrome.backgroundWebView = webView
        chrome.backgroundWebViewWasOpaque = webView.isOpaque
        chrome.backgroundWebViewColor = webView.backgroundColor
        // Transparent, so the theme's background shows instead of white until the page draws
        webView.isOpaque = false
        webView.backgroundColor = focusedChatThemeBackground
        updateFocusedChatBackground(of: webView)

        chrome.pageBackgroundObservation = webView.observe(\.underPageBackgroundColor) { [weak self] webView, _ in
            ensureMainThread {
                self?.updateFocusedChatBackground(of: webView)
            }
        }
        chrome.pageLoadingObservation = webView.observe(\.isLoading) { [weak self] webView, _ in
            ensureMainThread {
                self?.updateFocusedChatBackground(of: webView)
            }
        }
    }

    private func stopObservingPageBackground(_ chrome: FocusedChatChrome) {
        chrome.pageBackgroundObservation = nil
        chrome.pageLoadingObservation = nil
        if let webView = chrome.backgroundWebView {
            webView.isOpaque = chrome.backgroundWebViewWasOpaque
            webView.backgroundColor = chrome.backgroundWebViewColor
        }
        chrome.backgroundWebView = nil
    }

    private var focusedChatThemeBackground: UIColor {
        themeManager.getCurrentTheme(for: windowUUID).colors.ecosia.backgroundPrimary
    }

    private func updateFocusedChatBackground(of webView: WKWebView) {
        let chrome = ecosiaFocusedChat
        guard chrome.backgroundWebView === webView else { return }
        let color = FocusedChatChrome.background(pageColor: webView.underPageBackgroundColor,
                                                 isPageLoading: webView.isLoading,
                                                 themeColor: focusedChatThemeBackground)
        chrome.statusBarStrip.backgroundColor = color
        chrome.homeIndicatorSpacer.backgroundColor = color
        updateFocusedChatControlColors(chrome)
        setNeedsStatusBarAppearanceUpdate()
    }

    private func handleAnswerExperienceVariantChange() {
        let chrome = ecosiaFocusedChat
        let previous = chrome.variant
        chrome.variant = AnswerExperienceVariant.current
        if AnswerExperienceVariant.needsPagePatchRefresh(from: previous, to: chrome.variant) {
            refreshAnswerExperiencePagePatch()
        }
        ecosiaUpdateFocusedChat(animated: false)
        if chrome.isApplied {
            updateFocusedChatControlsPosition(chrome)
        }
    }

    /// Re-injects every tab's user scripts, which adds or drops the page patch, and reloads only AI Chat pages.
    private func refreshAnswerExperiencePagePatch() {
        let backgroundAudio = featureFlagsProvider.isEnabled(.backgroundAudio)
            && BackgroundAudioHelper.isEnabled(profile.prefs)
        for tab in tabManager.tabs {
            guard let webView = tab.webView else { continue }
            UserScriptManager.shared.injectUserScriptsIntoWebView(
                webView,
                nightMode: tab.nightMode,
                noImageMode: tab.noImageMode,
                backgroundAudio: backgroundAudio
            )
            if webView.url?.isEcosiaAIChat == true {
                tab.reload()
            }
        }
    }

    /// Slides the bars off (address toolbar towards its edge, navigation toolbar down) and fades them while the
    /// content grows into the freed space, or the reverse.
    private func animateFocusedChatChrome(isApplied: Bool, animated: Bool, chrome: FocusedChatChrome) {
        let addressToolbar = addressToolbarContainer
        let navigationToolbar = focusedChatNavigationToolbar
        let showsNavigationToolbar = toolbarHelper.shouldShowNavigationToolbar(for: traitCollection)

        view.layoutIfNeeded()
        if isApplied {
            chrome.addressToolbarHeight = addressToolbar.frame.height
            chrome.navigationToolbarHeight = navigationToolbar?.frame.height ?? 0
        }
        let addressOffset = isBottomSearchBar ? chrome.addressToolbarHeight : -chrome.addressToolbarHeight
        let navigationOffset = chrome.navigationToolbarHeight

        if !isApplied {
            // Start from off-screen so the bars slide back in.
            addressToolbar.transform = CGAffineTransform(translationX: 0, y: addressOffset)
            addressToolbar.alpha = 0
            navigationToolbar?.transform = CGAffineTransform(translationX: 0, y: navigationOffset)
            navigationToolbar?.alpha = 0
        }
        chrome.controls.forEach { $0.isHidden = false }

        let changes = { [weak self] in
            guard let self else { return }
            self.ecosiaUpdateAddressToolbarVisibility()
            let hideNavigation = isApplied || !showsNavigationToolbar
            if navigationToolbar?.isHidden != hideNavigation {
                navigationToolbar?.isHidden = hideNavigation
            }
            let transform: (CGFloat) -> CGAffineTransform = {
                isApplied ? CGAffineTransform(translationX: 0, y: $0) : .identity
            }
            addressToolbar.transform = transform(addressOffset)
            addressToolbar.alpha = isApplied ? 0 : 1
            navigationToolbar?.transform = transform(navigationOffset)
            navigationToolbar?.alpha = isApplied ? 0 : 1
            chrome.statusBarStrip.alpha = isApplied ? 1 : 0
            chrome.homeIndicatorSpacerHeightConstraint?.constant = self.view.safeAreaInsets.bottom
            if chrome.homeIndicatorSpacer.isHidden == isApplied {
                chrome.homeIndicatorSpacer.isHidden = !isApplied
            }
            chrome.controls.forEach { $0.alpha = isApplied ? 1 : 0 }
            self.view.layoutIfNeeded()
        }

        let completion: (Bool) -> Void = { [weak self] _ in
            guard let self else { return }
            // Hidden bars keep a neutral transform and alpha, ready for whoever shows them next.
            addressToolbar.transform = .identity
            addressToolbar.alpha = 1
            navigationToolbar?.transform = .identity
            navigationToolbar?.alpha = 1
            chrome.controls.forEach { $0.isHidden = !chrome.isApplied }
            self.updateBlurViews()
            self.setNeedsStatusBarAppearanceUpdate()
        }

        if animated {
            UIView.animate(withDuration: FocusedChatChrome.UX.animationDuration,
                           delay: 0,
                           options: [.curveEaseInOut, .beginFromCurrentState],
                           animations: changes,
                           completion: completion)
        } else {
            changes()
            completion(true)
        }
    }
}

private extension UIColor {
    var ecosiaIsLight: Bool {
        var white: CGFloat = 0
        var alpha: CGFloat = 0
        guard getWhite(&white, alpha: &alpha) else { return true }
        return white > 0.5
    }

    /// Relative luminance as WCAG defines it, from 0 (black) to 1 (white).
    var ecosiaRelativeLuminance: CGFloat {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        guard getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return 1 }
        func linear(_ component: CGFloat) -> CGFloat {
            let value = min(max(component, 0), 1)
            return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}

private enum FocusedChatAssociatedKeys {
    /// Used only as opaque key for objc_getAssociatedObject; no shared mutable state.
    nonisolated(unsafe) static var chrome: UInt8 = 0
}
