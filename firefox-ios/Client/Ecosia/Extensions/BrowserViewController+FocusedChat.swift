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
        static let closeButtonInset: CGFloat = 12
        static let closeButtonTopInset: CGFloat = 8
    }

    /// Whether the browser chrome is currently hidden for focused chat.
    var isApplied = false
    /// Bar heights from before they were hidden, so they can slide back in from off-screen.
    var addressToolbarHeight: CGFloat = 0
    var navigationToolbarHeight: CGFloat = 0
    let closeButton: UIButton = .build()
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
    var pageBackgroundObservation: NSKeyValueObservation?
    /// Lives as long as the window's `BrowserViewController`; its block holds that controller weakly.
    var variantObserver: NSObjectProtocol?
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
                self?.ecosiaUpdateFocusedChat(animated: false)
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
        let shouldApply = tabManager.selectedTab?.ecosiaIsFocusedChat == true
            && !addressToolbarContainer.inOverlayMode
        guard shouldApply != chrome.isApplied else { return }
        chrome.isApplied = shouldApply

        if shouldApply {
            observePageBackground(of: tabManager.selectedTab?.webView, chrome: chrome)
            updateCloseButtonPosition(chrome)
        } else {
            chrome.pageBackgroundObservation = nil
        }
        view.bringSubviewToFront(chrome.statusBarStrip)
        view.bringSubviewToFront(chrome.closeButton)
        // Entering is instant so no frame shows the bars on the way in; leaving slides them back as before
        animateFocusedChatChrome(isApplied: shouldApply, animated: animated && !shouldApply, chrome: chrome)
    }

    // MARK: - Close button

    @objc
    func ecosiaDidTapFocusedChatClose() {
        guard let tab = tabManager.selectedTab else { return }
        if let webView = tab.webView,
           let item = webView.backForwardList.backList.last(where: { !$0.url.isEcosiaAIChat }) {
            webView.go(to: item)
        } else {
            tab.loadRequest(PrivilegedRequest(url: HomePanelType.topSites.internalUrl) as URLRequest)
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

        let button = chrome.closeButton
        let symbol = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        button.setImage(UIImage(systemName: "xmark", withConfiguration: symbol), for: .normal)
        button.layer.cornerRadius = FocusedChatChrome.UX.closeButtonSize / 2
        button.layer.shadowColor = UIColor.black.cgColor
        button.layer.shadowOpacity = 0.15
        button.layer.shadowRadius = 6
        button.layer.shadowOffset = CGSize(width: 0, height: 2)
        button.accessibilityLabel = "Close AI Chat"
        button.alpha = 0
        button.isHidden = true
        button.addTarget(self, action: #selector(ecosiaDidTapFocusedChatClose), for: .touchUpInside)
        view.addSubview(button)

        let safeArea = view.safeAreaLayoutGuide
        chrome.closeButtonLeadingConstraint = button.leadingAnchor.constraint(
            equalTo: safeArea.leadingAnchor, constant: FocusedChatChrome.UX.closeButtonInset)
        chrome.closeButtonTrailingConstraint = button.trailingAnchor.constraint(
            equalTo: safeArea.trailingAnchor, constant: -FocusedChatChrome.UX.closeButtonInset)
        NSLayoutConstraint.activate([
            strip.topAnchor.constraint(equalTo: view.topAnchor),
            strip.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            strip.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            strip.bottomAnchor.constraint(equalTo: safeArea.topAnchor),

            button.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: FocusedChatChrome.UX.closeButtonTopInset),
            button.widthAnchor.constraint(equalToConstant: FocusedChatChrome.UX.closeButtonSize),
            button.heightAnchor.constraint(equalToConstant: FocusedChatChrome.UX.closeButtonSize),
        ])
    }

    /// Top-left over the web logo while AI Chat's own header (with its menu at the top right) is showing;
    /// top-right, as in the mockup, once the page patch hides that header.
    private func updateCloseButtonPosition(_ chrome: FocusedChatChrome) {
        let isTrailing = AnswerExperienceVariant.current.hasPagePatch
        chrome.closeButtonLeadingConstraint?.isActive = !isTrailing
        chrome.closeButtonTrailingConstraint?.isActive = isTrailing

        let theme = themeManager.getCurrentTheme(for: windowUUID)
        chrome.closeButton.backgroundColor = theme.colors.layerSurfaceLow
        chrome.closeButton.tintColor = theme.colors.iconPrimary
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
        chrome.statusBarStrip.backgroundColor = webView?.underPageBackgroundColor
        chrome.homeIndicatorSpacer.backgroundColor = webView?.underPageBackgroundColor
        chrome.pageBackgroundObservation = webView?.observe(\.underPageBackgroundColor) { [weak self] webView, _ in
            ensureMainThread {
                guard let self else { return }
                let chrome = self.ecosiaFocusedChat
                chrome.statusBarStrip.backgroundColor = webView.underPageBackgroundColor
                chrome.homeIndicatorSpacer.backgroundColor = webView.underPageBackgroundColor
                self.setNeedsStatusBarAppearanceUpdate()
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
        chrome.closeButton.isHidden = false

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
            chrome.closeButton.alpha = isApplied ? 1 : 0
            self.view.layoutIfNeeded()
        }

        let completion: (Bool) -> Void = { [weak self] _ in
            guard let self else { return }
            // Hidden bars keep a neutral transform and alpha, ready for whoever shows them next.
            addressToolbar.transform = .identity
            addressToolbar.alpha = 1
            navigationToolbar?.transform = .identity
            navigationToolbar?.alpha = 1
            chrome.closeButton.isHidden = !chrome.isApplied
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
}

private enum FocusedChatAssociatedKeys {
    /// Used only as opaque key for objc_getAssociatedObject; no shared mutable state.
    nonisolated(unsafe) static var chrome: UInt8 = 0
}
