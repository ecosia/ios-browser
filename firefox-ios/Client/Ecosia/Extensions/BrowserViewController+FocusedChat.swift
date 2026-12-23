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
        /// Each button in the pill is a full 44 pt tap target, the pill as tall.
        static let controlSize: CGFloat = 44
        static let controlsInset: CGFloat = .ecosia.space._m
        static let controlsTopInset: CGFloat = .ecosia.space._1s
        static let symbolPointSize: CGFloat = 17
        static let readoutSpacing: CGFloat = .ecosia.space._1s
        static let readoutFillAlpha: CGFloat = 0.85
    }

    /// Whether the browser chrome is currently hidden for focused chat.
    var isApplied = false
    /// Bar heights from before they were hidden, so they can slide back in from off-screen.
    var addressToolbarHeight: CGFloat = 0
    var navigationToolbarHeight: CGFloat = 0
    /// The glass pill holding the × and the "…", as in the design mockup. Its effect is off while hidden, so the
    /// glass can appear and disappear with focused chat.
    let controlsGroup: UIVisualEffectView = .build()
    let closeButton: UIButton = .build()
    /// Opens a native menu with the way to tabs, a new tab and the app menu.
    let moreButton: UIButton = .build()
    /// A back swipe from the screen edge, for when the web view has no page to go back to.
    let edgeSwipe = FocusedChatEdgeSwipe()
    let statusBarStrip: UIView = .build()
    /// Fills the home indicator area below the page, so the web view always ends at the safe area. Without it the
    /// web view grows under the home indicator, and WebKit doesn't always re-apply its bottom inset.
    let homeIndicatorSpacer: UIView = .build()
    var homeIndicatorSpacerHeightConstraint: NSLayoutConstraint?
    var controlsLeadingConstraint: NSLayoutConstraint?
    var controlsTrailingConstraint: NSLayoutConstraint?
    /// The selected tab's web view, whose URL changes as soon as a load starts, before the tab's URL does.
    weak var observedWebView: WKWebView?
    var urlObservation: NSKeyValueObservation?
    /// The web view focused chat made transparent, with what to restore when it leaves.
    weak var backgroundWebView: WKWebView?
    var backgroundWebViewWasOpaque = true
    var backgroundWebViewColor: UIColor?
    var pageBackgroundObservation: NSKeyValueObservation?
    var pageLoadingObservation: NSKeyValueObservation?
    /// An Ecosia results page loading outside focused chat, kept see-through until it has loaded, with what to
    /// restore then; see `keepsSearchLoadSeeThrough`.
    weak var searchLoadWebView: WKWebView?
    var searchLoadWebViewWasOpaque = true
    var searchLoadWebViewColor: UIColor?
    var searchLoadObservation: NSKeyValueObservation?
    var variant = AnswerExperienceVariant.current
    /// Lives as long as the window's `BrowserViewController`; its block holds that controller weakly.
    var variantObserver: NSObjectProtocol?
    /// The tab focused chat last looked at, to tell a page change from a tab switch.
    weak var lastSelectedTab: Tab?
    /// The still picture carrying focused chat in or out, while one is up.
    var transition: FocusedChatTransition?
    /// Set right before a load of the native home page, which the next transition then carries.
    var isGoingHome = false
    /// The debug readout; see `FocusedChatReadout`.
    let readoutView: UIView = .build()
    let readoutLabel: UILabel = .build()
    var readoutTimer: Timer?
    var readoutObserver: NSObjectProtocol?
    /// Newest first.
    var openings: [FocusedChatReadout.Opening] = []
    var openingStartedAt: CFTimeInterval?
    var openingWasWarmedUp = false
    weak var openingWebView: WKWebView?
    /// Opens a connection to AI Chat's host while someone types in the NTP omnibox.
    let warmUp = FocusedChatWarmUp()

    var controls: [UIButton] { [closeButton, moreButton] }

    /// The colour for the strips: a page that is still loading hasn't reported its own colour yet.
    static func background(pageColor: UIColor?, isPageLoading: Bool, themeColor: UIColor) -> UIColor {
        guard !isPageLoading, let pageColor else { return themeColor }
        return pageColor
    }

    /// Whether a page loading in the selected tab stays see-through over the theme's background until it has loaded,
    /// as AI Chat does in focused chat, so a dark theme never flashes white before the page draws. Only Ecosia's
    /// results pages, which follow the app's theme: other sites would swap a white flash for a dark one.
    static func keepsSearchLoadSeeThrough(url: URL?, isLoading: Bool, variant: AnswerExperienceVariant) -> Bool {
        guard variant.hidesBrowserChrome, isLoading, let url else { return false }
        return url.isEcosiaSearchQuery() || url.isEcosiaSearchVertical()
    }

    /// The colours for the controls over the page: the text colour that stands out more against the page draws
    /// the symbols, and the other one, close to the page, is left for backgrounds. Each theme pairs a dark text
    /// colour with a light one.
    static func controlColors(pageColor: UIColor,
                              primary: UIColor,
                              inverse: UIColor) -> (symbol: UIColor, background: UIColor) {
        contrastRatio(primary, pageColor) >= contrastRatio(inverse, pageColor)
            ? (primary, inverse)
            : (inverse, primary)
    }

    /// Shows or hides the pill's glass. It appears and disappears through its effect, since fading an effect view
    /// breaks how it draws. Glass ignores the layer's corner radius and loses any other shape once a press or the
    /// menu reshapes it, so the capsule is its corner configuration, set with the effect.
    func showControlsGlass(_ isShown: Bool) {
        controlsGroup.effect = isShown ? Self.controlsEffect : nil
        if #available(iOS 26.0, *) {
            controlsGroup.cornerConfiguration = .capsule()
        }
    }

    /// The glass of the pill, or a blur before iOS 26.
    static var controlsEffect: UIVisualEffect {
        if #available(iOS 26.0, *) {
            let glass = UIGlassEffect()
            glass.isInteractive = true
            return glass
        }
        return UIBlurEffect(style: .systemThinMaterial)
    }

    /// The WCAG contrast ratio, from 1 (none) to 21 (black on white).
    static func contrastRatio(_ first: UIColor, _ second: UIColor) -> CGFloat {
        let lighter = max(first.ecosiaRelativeLuminance, second.ecosiaRelativeLuminance)
        let darker = min(first.ecosiaRelativeLuminance, second.ecosiaRelativeLuminance)
        return (lighter + 0.05) / (darker + 0.05)
    }
}

/// Carries focused chat in or out. A still picture of the screen being left covers the window while the change
/// happens underneath; once the next page has drawn, the chat slides up over the picture, or slides down off it.
@MainActor
final class FocusedChatTransition {
    enum Direction {
        case entering
        case leaving
    }

    /// How the two screens trade places.
    enum Style {
        /// The chat rises over the old screen, or slides down off the new one.
        case sheet
        /// The old screen fades into the new one.
        case crossfade
        /// The new screen comes in from the right as the old one leaves to the left.
        case push
    }

    enum UX {
        static let duration: TimeInterval = 0.3
        static let crossfadeDuration: TimeInterval = 0.2
        /// How long the picture may wait for the native home page to show before the push starts anyway.
        static let maximumHoldBeforePush: TimeInterval = 0.6
        /// How long the picture may wait for AI Chat to draw before the chat comes in anyway.
        static let maximumHoldWhenEntering: TimeInterval = 2
        /// Shorter, since the way out follows a tap on the ×.
        static let maximumHoldWhenLeaving: TimeInterval = 0.6
        /// Lets a frame WebKit has just drawn reach the screen before it's pictured.
        static let drawSettleDelay: TimeInterval = 0.05
    }

    let direction: Direction
    let style: Style
    let container: UIView
    let still: UIView
    weak var webView: WKWebView?
    var loadingObservation: NSKeyValueObservation?
    var isRunning = false

    init(direction: Direction, style: Style, container: UIView, still: UIView, webView: WKWebView?) {
        self.direction = direction
        self.style = style
        self.container = container
        self.still = still
        self.webView = webView
    }

    static func maximumHold(for direction: Direction, style: Style = .sheet) -> TimeInterval {
        if style == .push { return UX.maximumHoldBeforePush }
        return direction == .entering ? UX.maximumHoldWhenEntering : UX.maximumHoldWhenLeaving
    }

    /// With AI Chat's own header the screens fade into each other and home comes in from the side.
    static func style(variant: AnswerExperienceVariant, goesHome: Bool) -> Style {
        guard variant.hasWebHeader else { return .sheet }
        return goesHome ? .push : .crossfade
    }

    static func duration(for style: Style) -> TimeInterval {
        style == .crossfade ? UX.crossfadeDuration : UX.duration
    }

    /// Only a page load in the same tab is carried; a tab switch or a variant change starts at once.
    static func carries(animated: Bool, isSameTab: Bool, isPageLoading: Bool) -> Bool {
        animated && isSameTab && isPageLoading
    }
}

/// WebKit's private rendering milestones, which tell when a page first shows something. A prototype shortcut:
/// private API, so this never goes into an App Store build. Without it, page loads ending and time caps take over.
enum FocusedChatFirstDraw {
    /// `_WKRenderingProgressEventFirstVisuallyNonEmptyLayout`
    static let firstVisuallyNonEmptyLayout: UInt = 1 << 1

    /// Asks WebKit to report the first visually non-empty layout to the navigation delegate,
    /// `BrowserViewController.ecosiaWebView(_:renderingProgressDidChange:)`.
    @MainActor
    static func observe(_ webView: WKWebView?) {
        guard let webView, webView.responds(to: NSSelectorFromString("_setObservedRenderingProgressEvents:")) else {
            return
        }
        // Key-value coding finds the `_setObservedRenderingProgressEvents:` setter
        webView.setValue(firstVisuallyNonEmptyLayout, forKey: "observedRenderingProgressEvents")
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

/// The focused chat debug readout (prototype): the web view's share of the screen's height, and how long the last
/// openings took from the AI Chat load starting, which is the tap, to WebKit's first draw. Off by default; debug text
/// isn't localized.
enum FocusedChatReadout {
    static let didChangeNotification = Notification.Name("FocusedChatReadoutDidChange")
    static let openingsShown = 5
    static let refreshInterval: TimeInterval = 0.5
    private static let storageKey = "FocusedChatReadout"

    static var isOn: Bool {
        get { UserDefaults.standard.bool(forKey: storageKey) }
        set {
            UserDefaults.standard.set(newValue, forKey: storageKey)
            NotificationCenter.default.post(name: didChangeNotification, object: nil)
        }
    }

    /// The share of the screen's height the web view covers, from 0 to 1.
    static func webViewShare(webViewFrame: CGRect, screenBounds: CGRect) -> CGFloat {
        guard screenBounds.height > 0 else { return 0 }
        let visible = webViewFrame.intersection(screenBounds)
        return visible.isNull ? 0 : visible.height / screenBounds.height
    }

    struct Opening: Equatable {
        let duration: TimeInterval
        /// Whether a warm-up ran shortly before; shown with a "w".
        let wasWarmedUp: Bool
    }

    /// Newest first, keeping only the last few.
    static func adding(_ opening: Opening, to openings: [Opening]) -> [Opening] {
        Array(([opening] + openings).prefix(openingsShown))
    }

    static func text(webViewShare: CGFloat?, openings: [Opening]) -> String {
        let share = webViewShare.map { "\(Int(($0 * 100).rounded()))%" } ?? "–"
        let times = openings.isEmpty
            ? "–"
            : openings.map { "\(Int(($0.duration * 1000).rounded()))\($0.wasWarmedUp ? "w" : "")" }
                .joined(separator: " · ") + " ms"
        return "Web view: \(share) of height\nTap to first draw: \(times)"
    }
}

/// Opens a connection to AI Chat's host while someone types in the NTP omnibox, so a chat opened next starts sooner.
/// Nothing loads from AI Chat or anywhere else: the one web view, never on screen and never a tab, so never in
/// history, holds a local page whose only content is a preconnect hint. It shares the tab's website data store, so
/// the tab reuses the connection, and it's released as soon as typing ends.
@MainActor
final class FocusedChatWarmUp {
    /// How long after a warm-up started an opening still counts as warmed up in the readout.
    static let warmthDuration: TimeInterval = 60
    nonisolated private static let storageKey = "FocusedChatWarmUp"

    /// The debug switch, on unless turned off to time openings without a warm-up.
    nonisolated static var isOn: Bool {
        get { UserDefaults.standard.object(forKey: storageKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }

    private(set) var webView: WKWebView?
    private(set) var startedAt: CFTimeInterval?

    static func isWanted(variant: AnswerExperienceVariant, isSwitchOn: Bool) -> Bool {
        variant.hidesBrowserChrome && isSwitchOn
    }

    /// The scheme, host and port of a URL: what a connection is opened to.
    static func origin(of url: URL) -> URL? {
        var components = URLComponents()
        components.scheme = url.scheme
        components.host = url.host
        components.port = url.port
        return components.url
    }

    /// A page that asks only for connections to the origin: one for the page itself and one for its fetches.
    static func page(preconnectingTo origin: URL) -> String {
        let href = origin.absoluteString
        return "<!DOCTYPE html><html><head>"
            + "<link rel=\"preconnect\" href=\"\(href)\">"
            + "<link rel=\"preconnect\" href=\"\(href)\" crossorigin>"
            + "</head></html>"
    }

    func wasWarm(at time: CFTimeInterval) -> Bool {
        Self.isWarm(startedAt: startedAt, at: time)
    }

    static func isWarm(startedAt: CFTimeInterval?, at time: CFTimeInterval) -> Bool {
        guard let startedAt else { return false }
        return time - startedAt <= warmthDuration
    }

    func start(dataStore: WKWebsiteDataStore, origin: URL) {
        guard webView == nil else { return }
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = dataStore
        let webView = WKWebView(frame: .zero, configuration: configuration)
        // The base URL makes the page first-party to the origin without requesting anything from it
        webView.loadHTMLString(Self.page(preconnectingTo: origin), baseURL: origin)
        self.webView = webView
        startedAt = CACurrentMediaTime()
    }

    func stop() {
        webView?.stopLoading()
        webView = nil
    }
}

/// The "New AI chat" home screen quick action, offered while an answer experience variant is on. It opens AI Chat in
/// a new tab, which shows as focused chat.
enum AIChatQuickAction {
    static var url: URL {
        EcosiaEnvironment.current.urlProvider.aiChat(origin: .quickAction)
    }

    /// A shortcut can outlive the variant that offered it; then it opens nothing, as with the variant off.
    static var route: Route? {
        guard AnswerExperienceVariant.current.hidesBrowserChrome else { return nil }
        return .search(url: url, isPrivate: false)
    }

    /// The app's quick actions with "New AI chat" first among the dynamic ones, so it follows New Tab and New
    /// Private Tab, or without it.
    @MainActor
    static func shortcutItems(from items: [UIApplicationShortcutItem], isOffered: Bool) -> [UIApplicationShortcutItem] {
        var items = items.filter { $0.type != ShortcutType.newAIChat.type }
        guard isOffered else { return items }
        let item = UIApplicationShortcutItem(
            type: ShortcutType.newAIChat.type,
            localizedTitle: String.localized(.newAIChat),
            localizedSubtitle: nil,
            icon: UIApplicationShortcutIcon(templateImageName: StandardImageIdentifiers.Large.sparkle),
            userInfo: nil
        )
        items.insert(item, at: 0)
        return items
    }

    /// Adds or removes the quick action to match the variant, touching nothing when it already matches.
    @MainActor
    static func update() {
        let application = UIApplication.shared
        let current = application.shortcutItems ?? []
        let updated = shortcutItems(from: current, isOffered: AnswerExperienceVariant.current.hidesBrowserChrome)
        guard updated.map(\.type) != current.map(\.type) else { return }
        application.shortcutItems = updated
    }
}

extension Tab {
    /// Whether this tab's page is shown as focused chat under the current answer experience variant.
    var ecosiaIsFocusedChat: Bool {
        AnswerExperienceVariant.isFocusedChat(tabURL: url, webViewURL: webView?.url)
    }
}

/// Lets AI Chat's own header leave the chat, since the web can't reach the native home page or the tab's history:
/// its × acts like the native close button, and its new chat ("home") goes to the home page.
final class FocusedChatBackHandler: NSObject, WKScriptMessageHandler {
    static let name = "ecosiaFocusedChatBack"

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame else { return }
        var responder: UIResponder? = message.webView
        while let current = responder {
            if let browser = current as? BrowserViewController {
                if message.body as? String == "home" {
                    browser.ecosiaLeaveFocusedChatToHome()
                } else {
                    browser.ecosiaDidTapFocusedChatClose()
                }
                return
            }
            responder = current.next
        }
    }
}

extension UserScriptManager {
    /// Adds the answer experience page patch when its variant is on.
    static func ecosiaAddAnswerExperiencePagePatch(to webView: WKWebView?) {
        // Scripts are injected again on changes, and adding a handler twice under one name crashes
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: FocusedChatBackHandler.name)
        if AnswerExperienceVariant.current.hasWebHeader {
            webView?.configuration.userContentController.add(FocusedChatBackHandler(), name: FocusedChatBackHandler.name)
        }
        guard let source = AnswerExperienceVariant.current.pageScriptSource else { return }
        let script = WKUserScript(source: source,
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
        chrome.readoutObserver = NotificationCenter.default.addObserver(
            forName: FocusedChatReadout.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.updateFocusedChatReadout(self.ecosiaFocusedChat)
            }
        }
        AIChatQuickAction.update()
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
        // Setting up focused chat adds views, so it must never be what loads this controller's view
        guard isViewLoaded else { return }
        let chrome = ecosiaFocusedChat
        observeSelectedWebViewURL(chrome)
        let selectedTab = tabManager.selectedTab
        let isSameTab = chrome.lastSelectedTab === selectedTab
        chrome.lastSelectedTab = selectedTab
        let selectedWebView = selectedTab?.webView
        // Decided last, once focused chat has taken or released the web view
        defer { updateSearchLoadBackground(of: selectedWebView, chrome: chrome) }
        let shouldApply = selectedTab?.ecosiaIsFocusedChat == true
            && !addressToolbarContainer.inOverlayMode
        guard shouldApply != chrome.isApplied else {
            if shouldApply { observePageBackground(of: selectedWebView, chrome: chrome) }
            return
        }
        let goesHome = chrome.isGoingHome && !shouldApply
        chrome.isGoingHome = false
        let style = FocusedChatTransition.style(variant: chrome.variant, goesHome: goesHome)
        // The native home page is no page load, so it's carried without one
        let isCarried = FocusedChatTransition.carries(animated: animated,
                                                      isSameTab: isSameTab,
                                                      isPageLoading: goesHome || selectedWebView?.isLoading == true)
            && beginFocusedChatTransition(shouldApply ? .entering : .leaving, style: style, chrome: chrome)
        if !isCarried {
            // Whatever was carrying focused chat no longer matches the screen
            finishFocusedChatTransition(chrome.transition, chrome: chrome)
        }
        chrome.isApplied = shouldApply
        if shouldApply, selectedWebView?.isLoading == true {
            startFocusedChatOpening(of: selectedWebView, chrome: chrome)
        }
        if shouldApply {
            // Typing is over once a chat opens
            chrome.warmUp.stop()
        }

        if shouldApply {
            observePageBackground(of: selectedWebView, chrome: chrome)
            updateFocusedChatControlsPosition(chrome)
        } else {
            stopObservingPageBackground(chrome)
        }
        view.bringSubviewToFront(chrome.statusBarStrip)
        view.bringSubviewToFront(chrome.controlsGroup)
        updateFocusedChatReadout(chrome)
        // Entering is instant so no frame shows the bars on the way in; leaving slides them back as before, unless
        // a still picture covers the change
        animateFocusedChatChrome(isApplied: shouldApply, animated: animated && !shouldApply && !isCarried, chrome: chrome)
    }

    /// WebKit's private navigation delegate callback for rendering milestones; see `FocusedChatFirstDraw`.
    @objc(_webView:renderingProgressDidChange:)
    func ecosiaWebView(_ webView: WKWebView, renderingProgressDidChange progressEvents: UInt) {
        guard progressEvents & FocusedChatFirstDraw.firstVisuallyNonEmptyLayout != 0 else { return }
        finishFocusedChatOpening(of: webView)
        focusedChatPageDidDraw(webView)
    }

    // MARK: - Warm-up

    /// Starts the warm-up when typing starts in the NTP omnibox with a variant on; see `FocusedChatWarmUp`.
    func ecosiaStartFocusedChatWarmUp() {
        guard FocusedChatWarmUp.isWanted(variant: .current, isSwitchOn: FocusedChatWarmUp.isOn),
              let origin = FocusedChatWarmUp.origin(of: EcosiaEnvironment.current.urlProvider.root) else { return }
        let tab = tabManager.selectedTab
        // The tab's own data store, so the tab reuses the connection; a private tab without a web view gets none
        let dataStore = tab?.webView?.configuration.websiteDataStore
            ?? (tab?.isPrivate == false ? WKWebsiteDataStore.default() : nil)
        guard let dataStore else { return }
        ecosiaFocusedChat.warmUp.start(dataStore: dataStore, origin: origin)
    }

    /// Releases the warm-up's web view once typing ends. Sets nothing up when there's no warm-up, as with the
    /// variant off.
    func ecosiaStopFocusedChatWarmUp() {
        (objc_getAssociatedObject(self, &FocusedChatAssociatedKeys.chrome) as? FocusedChatChrome)?.warmUp.stop()
    }

    // MARK: - Readout

    /// Times an AI Chat load from its start, which follows the tap at once, to WebKit's first draw.
    private func startFocusedChatOpening(of webView: WKWebView?, chrome: FocusedChatChrome) {
        let now = CACurrentMediaTime()
        chrome.openingStartedAt = now
        chrome.openingWasWarmedUp = chrome.warmUp.wasWarm(at: now)
        chrome.openingWebView = webView
        FocusedChatFirstDraw.observe(webView)
    }

    /// Only WebKit's first draw ends a timing, so the readout never shows a page load's end as a draw.
    private func finishFocusedChatOpening(of webView: WKWebView) {
        let chrome = ecosiaFocusedChat
        guard chrome.openingWebView === webView, let start = chrome.openingStartedAt else { return }
        chrome.openingStartedAt = nil
        chrome.openingWebView = nil
        let opening = FocusedChatReadout.Opening(duration: CACurrentMediaTime() - start,
                                                 wasWarmedUp: chrome.openingWasWarmedUp)
        chrome.openings = FocusedChatReadout.adding(opening, to: chrome.openings)
        updateFocusedChatReadout(chrome)
    }

    private func setUpFocusedChatReadout(_ chrome: FocusedChatChrome) {
        let readout = chrome.readoutView
        readout.isHidden = true
        // Never takes a tap from the page or the buttons
        readout.isUserInteractionEnabled = false
        readout.layer.cornerRadius = .ecosia.borderRadius._m
        let label = chrome.readoutLabel
        label.numberOfLines = 0
        label.textAlignment = .center
        let size = UIFont.preferredFont(forTextStyle: .caption2).pointSize
        label.font = .monospacedDigitSystemFont(ofSize: size, weight: .medium)
        readout.addSubview(label)
        view.addSubview(readout)

        // Centred in the pill's row, with room for the pill on either side
        let safeArea = view.safeAreaLayoutGuide
        let layout = FocusedChatChrome.UX.self
        let buttonsWidth = layout.controlsInset + 2 * layout.controlSize + layout.readoutSpacing
        NSLayoutConstraint.activate([
            readout.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: layout.controlsTopInset),
            readout.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),
            readout.widthAnchor.constraint(lessThanOrEqualTo: safeArea.widthAnchor, constant: -2 * buttonsWidth),
            label.topAnchor.constraint(equalTo: readout.topAnchor, constant: .ecosia.space._2s),
            label.bottomAnchor.constraint(equalTo: readout.bottomAnchor, constant: -.ecosia.space._2s),
            label.leadingAnchor.constraint(equalTo: readout.leadingAnchor, constant: .ecosia.space._1s),
            label.trailingAnchor.constraint(equalTo: readout.trailingAnchor, constant: -.ecosia.space._1s),
        ])
    }

    /// Shows the readout while focused chat is on and the debug switch is too, refreshing it every half second.
    private func updateFocusedChatReadout(_ chrome: FocusedChatChrome) {
        let isShown = FocusedChatReadout.isOn && chrome.isApplied
        chrome.readoutView.isHidden = !isShown
        guard isShown else {
            chrome.readoutTimer?.invalidate()
            chrome.readoutTimer = nil
            return
        }
        refreshFocusedChatReadout(chrome)
        view.bringSubviewToFront(chrome.readoutView)
        guard chrome.readoutTimer == nil else { return }
        chrome.readoutTimer = Timer.scheduledTimer(withTimeInterval: FocusedChatReadout.refreshInterval,
                                                   repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            MainActor.assumeIsolated {
                self.refreshFocusedChatReadout(self.ecosiaFocusedChat)
            }
        }
    }

    private func refreshFocusedChatReadout(_ chrome: FocusedChatChrome) {
        let share = tabManager.selectedTab?.webView.map {
            FocusedChatReadout.webViewShare(webViewFrame: $0.convert($0.bounds, to: view), screenBounds: view.bounds)
        }
        chrome.readoutLabel.text = FocusedChatReadout.text(webViewShare: share, openings: chrome.openings)
        let colors = focusedChatControlColors(chrome)
        chrome.readoutView.backgroundColor = colors.background.withAlphaComponent(FocusedChatChrome.UX.readoutFillAlpha)
        chrome.readoutLabel.textColor = colors.symbol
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

    /// New chat in AI Chat's own header: the next chat starts from the native home page.
    func ecosiaLeaveFocusedChatToHome() {
        guard ecosiaIsFocusedChatApplied, let tab = tabManager.selectedTab else { return }
        ecosiaFocusedChat.isGoingHome = true
        tab.loadRequest(PrivilegedRequest(url: HomePanelType.topSites.internalUrl) as URLRequest)
        ecosiaUpdateFocusedChat()
    }

    /// Home comes in from the side from an Ecosia results page too, as it does from AI Chat. Call before the load.
    func ecosiaCarryHomeFromSearch() {
        let chrome = ecosiaFocusedChat
        guard isViewLoaded,
              chrome.variant.hasWebHeader,
              !chrome.isApplied,
              tabManager.selectedTab?.url?.isEcosiaSearchVertical() == true else { return }
        _ = beginFocusedChatTransition(.leaving, style: .push, chrome: chrome)
    }

    // MARK: - More menu

    /// Template images, so every icon takes the menu's text colour in light and dark mode alike.
    private func makeFocusedChatMenu() -> UIMenu {
        UIMenu(children: [
            UIAction(title: String.TabsTray.TabsSelectorNormalTabsTitle,
                     image: UIImage.templateImageNamed(StandardImageIdentifiers.Large.tab)) { [weak self] _ in
                self?.showTabTray()
            },
            UIAction(title: String.KeyboardShortcuts.NewTab,
                     image: UIImage.templateImageNamed(StandardImageIdentifiers.Large.plus)) { [weak self] _ in
                guard let self else { return }
                let isPrivate = self.tabManager.selectedTab?.isPrivate ?? false
                self.openBlankNewTab(focusLocationField: false, isPrivate: isPrivate)
            },
            UIAction(title: String.LegacyAppMenu.Toolbar.MenuButtonAccessibilityLabel,
                     image: UIImage.templateImageNamed("elipsis")) { [weak self] _ in
                self?.didTapOnMenu(button: nil)
            },
        ])
    }

    // MARK: - Transition

    /// Puts a still picture of the current screen over the window, so the change to or from focused chat happens
    /// out of sight. Returns false when there's nothing to picture.
    private func beginFocusedChatTransition(_ direction: FocusedChatTransition.Direction,
                                            style: FocusedChatTransition.Style,
                                            chrome: FocusedChatChrome) -> Bool {
        finishFocusedChatTransition(chrome.transition, chrome: chrome)
        guard let window = view.window, let still = view.snapshotView(afterScreenUpdates: false) else { return false }
        let container = UIView(frame: view.convert(view.bounds, to: window))
        container.clipsToBounds = true
        still.frame = container.bounds
        container.addSubview(still)
        window.addSubview(container)

        let webView = tabManager.selectedTab?.webView
        let transition = FocusedChatTransition(direction: direction,
                                               style: style,
                                               container: container,
                                               still: still,
                                               webView: webView)
        chrome.transition = transition
        FocusedChatFirstDraw.observe(webView)
        // A push waits for the home page instead, which is no page load; see `ecosiaHomeDidShow`
        if style != .push {
            // Without WebKit's first draw, the end of the load lets the chat move
            transition.loadingObservation = webView?.observe(\.isLoading, options: [.new]) { [weak self] webView, change in
                guard change.newValue == false else { return }
                ensureMainThread {
                    self?.focusedChatPageDidDraw(webView)
                }
            }
        }
        let hold = FocusedChatTransition.maximumHold(for: direction, style: style)
        DispatchQueue.main.asyncAfter(deadline: .now() + hold) { [weak self, weak transition] in
            guard let self, let transition else { return }
            self.runFocusedChatTransition(transition)
        }
        return true
    }

    /// The native home page is up under the picture, so a push waiting for it can start.
    func ecosiaHomeDidShow() {
        guard isViewLoaded,
              let transition = ecosiaFocusedChat.transition,
              transition.style == .push,
              !transition.isRunning else { return }
        let delay = FocusedChatTransition.UX.drawSettleDelay
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self, weak transition] in
            guard let self, let transition else { return }
            self.runFocusedChatTransition(transition)
        }
    }

    /// The page under the picture has drawn, so the chat can move.
    private func focusedChatPageDidDraw(_ webView: WKWebView) {
        guard let transition = ecosiaFocusedChat.transition,
              transition.webView === webView,
              transition.style != .push,
              !transition.isRunning else { return }
        let delay = FocusedChatTransition.UX.drawSettleDelay
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self, weak transition] in
            guard let self, let transition else { return }
            self.runFocusedChatTransition(transition)
        }
    }

    /// One continuous motion, in the transition's style. With Reduce Motion it's always a crossfade.
    private func runFocusedChatTransition(_ transition: FocusedChatTransition) {
        let chrome = ecosiaFocusedChat
        guard chrome.transition === transition, !transition.isRunning else { return }
        transition.isRunning = true
        transition.loadingObservation = nil

        let container = transition.container
        let still = transition.still
        let isEntering = transition.direction == .entering
        let style: FocusedChatTransition.Style = UIAccessibility.isReduceMotionEnabled ? .crossfade : transition.style
        let changes: () -> Void
        switch style {
        case .crossfade:
            // The new screen is already drawn under the picture
            changes = { still.alpha = 0 }
        case .sheet where !isEntering:
            changes = { still.transform = CGAffineTransform(translationX: 0, y: container.bounds.height) }
        case .sheet, .push:
            // The window's picture doesn't include the container, which sits on the window, not on this view
            let pushes = style == .push
            // The home page has only just been put on screen, so it's drawn before it's pictured
            guard let next = view.snapshotView(afterScreenUpdates: pushes) else {
                finishFocusedChatTransition(transition, chrome: chrome)
                return
            }
            let width = container.bounds.width
            next.frame = container.bounds
            container.addSubview(next)
            next.transform = pushes
                ? CGAffineTransform(translationX: width, y: 0)
                : CGAffineTransform(translationX: 0, y: container.bounds.height)
            changes = {
                next.transform = .identity
                if pushes { still.transform = CGAffineTransform(translationX: -width, y: 0) }
            }
        }
        let completion: (Bool) -> Void = { [weak self] _ in
            self?.finishFocusedChatTransition(transition, chrome: chrome)
        }
        UIView.animate(withDuration: FocusedChatTransition.duration(for: style),
                       delay: 0,
                       options: [.curveEaseInOut],
                       animations: changes,
                       completion: completion)
    }

    private func finishFocusedChatTransition(_ transition: FocusedChatTransition?, chrome: FocusedChatChrome) {
        guard let transition else { return }
        transition.loadingObservation = nil
        transition.container.removeFromSuperview()
        if chrome.transition === transition {
            chrome.transition = nil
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

        let symbol = UIImage.SymbolConfiguration(pointSize: FocusedChatChrome.UX.symbolPointSize, weight: .medium)
        let button = chrome.closeButton
        button.setImage(UIImage(systemName: "xmark", withConfiguration: symbol), for: .normal)
        button.accessibilityLabel = String.localized(.closeAIChat)
        button.addTarget(self, action: #selector(ecosiaDidTapFocusedChatClose), for: .touchUpInside)

        let more = chrome.moreButton
        more.setImage(UIImage(systemName: "ellipsis", withConfiguration: symbol), for: .normal)
        more.accessibilityLabel = String.Bookmarks.Menu.MoreOptionsA11yLabel
        more.menu = makeFocusedChatMenu()
        more.showsMenuAsPrimaryAction = true

        // One pill, × first and "…" second in reading order, as in the mockup
        let safeArea = view.safeAreaLayoutGuide
        let size = FocusedChatChrome.UX.controlSize
        let group = chrome.controlsGroup
        if #unavailable(iOS 26.0) {
            // A blur only takes the rounded corners when clipped; glass gets its shape with its effect
            group.layer.cornerRadius = size / 2
            group.layer.cornerCurve = .continuous
            group.clipsToBounds = true
        }
        group.isHidden = true
        view.addSubview(group)
        let row = UIStackView(arrangedSubviews: chrome.controls)
        row.translatesAutoresizingMaskIntoConstraints = false
        row.axis = .horizontal
        group.contentView.addSubview(row)
        NSLayoutConstraint.activate([
            group.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: FocusedChatChrome.UX.controlsTopInset),
            row.topAnchor.constraint(equalTo: group.contentView.topAnchor),
            row.bottomAnchor.constraint(equalTo: group.contentView.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: group.contentView.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: group.contentView.trailingAnchor),
        ])
        for control in chrome.controls {
            control.alpha = 0
            NSLayoutConstraint.activate([
                control.widthAnchor.constraint(equalToConstant: size),
                control.heightAnchor.constraint(equalToConstant: size),
            ])
        }

        chrome.controlsLeadingConstraint = group.leadingAnchor.constraint(
            equalTo: safeArea.leadingAnchor, constant: FocusedChatChrome.UX.controlsInset)
        chrome.controlsTrailingConstraint = group.trailingAnchor.constraint(
            equalTo: safeArea.trailingAnchor, constant: -FocusedChatChrome.UX.controlsInset)
        NSLayoutConstraint.activate([
            strip.topAnchor.constraint(equalTo: view.topAnchor),
            strip.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            strip.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            strip.bottomAnchor.constraint(equalTo: safeArea.topAnchor),
        ])

        setUpFocusedChatEdgeSwipe(chrome)
        setUpFocusedChatReadout(chrome)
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

    /// The pill sits top-left over the web logo while AI Chat's own header (with its menu at the top right) is
    /// showing; top-right, as in the mockup, once the page patch hides that header.
    private func updateFocusedChatControlsPosition(_ chrome: FocusedChatChrome) {
        let isTrailing = AnswerExperienceVariant.current.hasPagePatch
        // Deactivate first, so the pill is never pinned to both sides at once
        (isTrailing ? chrome.controlsLeadingConstraint : chrome.controlsTrailingConstraint)?.isActive = false
        (isTrailing ? chrome.controlsTrailingConstraint : chrome.controlsLeadingConstraint)?.isActive = true
        updateFocusedChatControlColors(chrome)
    }

    /// Matches the pill to the page rather than the app, so it keeps 3:1 contrast even when AI Chat and the app use
    /// different themes: light glass with dark symbols on a light page, dark glass with light symbols on a dark one.
    private func updateFocusedChatControlColors(_ chrome: FocusedChatChrome) {
        let colors = focusedChatControlColors(chrome)
        chrome.controls.forEach { $0.tintColor = colors.symbol }
        chrome.controlsGroup.overrideUserInterfaceStyle = focusedChatPageColor(chrome).ecosiaIsLight ? .light : .dark
    }

    private func focusedChatControlColors(_ chrome: FocusedChatChrome) -> (symbol: UIColor, background: UIColor) {
        let colors = themeManager.getCurrentTheme(for: windowUUID).colors.ecosia
        return FocusedChatChrome.controlColors(pageColor: focusedChatPageColor(chrome),
                                               primary: colors.textPrimary,
                                               inverse: colors.textInversePrimary)
    }

    /// The page's colour, as the status bar strip shows it.
    private func focusedChatPageColor(_ chrome: FocusedChatChrome) -> UIColor {
        chrome.statusBarStrip.backgroundColor
            ?? themeManager.getCurrentTheme(for: windowUUID).colors.ecosia.backgroundPrimary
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
        if chrome.searchLoadWebView === webView {
            // Restore Firefox's values first, so focused chat saves those rather than the search load's
            endSearchLoadBackground(chrome)
        }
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

    // MARK: - Search loads

    /// Story 2's fix for search: while an Ecosia results page loads in the selected tab, its web view is see-through
    /// over the theme's background, and opaque again once the page has loaded.
    private func updateSearchLoadBackground(of webView: WKWebView?, chrome: FocusedChatChrome) {
        guard let webView,
              chrome.searchLoadWebView == nil,
              // Focused chat already keeps its web view see-through
              chrome.backgroundWebView !== webView,
              FocusedChatChrome.keepsSearchLoadSeeThrough(url: webView.url,
                                                          isLoading: webView.isLoading,
                                                          variant: .current) else { return }
        chrome.searchLoadWebView = webView
        chrome.searchLoadWebViewWasOpaque = webView.isOpaque
        chrome.searchLoadWebViewColor = webView.backgroundColor
        webView.isOpaque = false
        webView.backgroundColor = focusedChatThemeBackground
        chrome.searchLoadObservation = webView.observe(\.isLoading, options: [.new]) { [weak self] _, change in
            guard change.newValue == false else { return }
            ensureMainThread {
                guard let self else { return }
                self.endSearchLoadBackground(self.ecosiaFocusedChat)
            }
        }
    }

    /// Puts back the opacity and colour Firefox gave the web view.
    private func endSearchLoadBackground(_ chrome: FocusedChatChrome) {
        chrome.searchLoadObservation = nil
        if let webView = chrome.searchLoadWebView {
            webView.isOpaque = chrome.searchLoadWebViewWasOpaque
            webView.backgroundColor = chrome.searchLoadWebViewColor
        }
        chrome.searchLoadWebView = nil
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
        AIChatQuickAction.update()
        if AnswerExperienceVariant.needsPagePatchRefresh(from: previous, to: chrome.variant) {
            refreshAnswerExperiencePagePatch()
        }
        ecosiaUpdateFocusedChat(animated: false)
        if chrome.isApplied {
            updateFocusedChatControlsPosition(chrome)
            if previous.hasWebHeader != chrome.variant.hasWebHeader {
                animateFocusedChatChrome(isApplied: true, animated: false, chrome: chrome)
            }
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
        let hasWebHeader = AnswerExperienceVariant.current.hasWebHeader
        let hideNavigation = isApplied || !showsNavigationToolbar
        let showsControls = isApplied && !hasWebHeader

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
        chrome.controlsGroup.isHidden = hasWebHeader

        let changes = { [weak self] in
            guard let self else { return }
            self.ecosiaUpdateAddressToolbarVisibility()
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
            chrome.showControlsGlass(showsControls)
            chrome.controls.forEach { $0.alpha = showsControls ? 1 : 0 }
            self.view.layoutIfNeeded()
        }

        let completion: (Bool) -> Void = { [weak self] _ in
            guard let self else { return }
            // Hidden bars keep a neutral transform and alpha, ready for whoever shows them next.
            addressToolbar.transform = .identity
            addressToolbar.alpha = 1
            navigationToolbar?.transform = .identity
            navigationToolbar?.alpha = 1
            chrome.controlsGroup.isHidden = !chrome.isApplied || AnswerExperienceVariant.current.hasWebHeader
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
