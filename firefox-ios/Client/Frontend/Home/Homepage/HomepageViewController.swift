// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import Common
import Ecosia
import Redux
import Shared
import Storage

final class HomepageViewController: UIViewController,
                                    UICollectionViewDelegate,
                                    UIGestureRecognizerDelegate,
                                    UIPopoverPresentationControllerDelegate,
                                    UIAdaptivePresentationControllerDelegate,
                                    ContentContainable,
                                    Screenshotable,
                                    Themeable,
                                    FeatureFlaggable,
                                    StoreSubscriber {
    // MARK: - Typealiases
    typealias SubscriberStateType = HomepageState

    // MARK: - ContentContainable variables
    var contentType: ContentType = .homepage

    // MARK: - Themeable variables
    var themeManager: ThemeManager
    var themeListenerCancellable: Any?
    var notificationCenter: NotificationProtocol

    let windowUUID: WindowUUID
    var currentWindowUUID: UUID? { return windowUUID }
    weak var termsOfUseDelegate: TermsOfUseDelegate?

    // MARK: - Layout variables
    var statusBarFrame: CGRect? {
        guard let keyWindow = UIWindow.keyWindow else { return nil }

        return keyWindow.windowScene?.statusBarManager?.statusBarFrame
    }

    weak var statusBarScrollDelegate: StatusBarScrollDelegate?

    // MARK: - Private variables
    private typealias a11y = AccessibilityIdentifiers.FirefoxHomepage
    private var collectionView: UICollectionView?
    /// Ecosia: Exposed so Ecosia cell configuration extensions (different file) can dequeue cells.
    var homepageCollectionView: UICollectionView? { collectionView }
    // Ecosia: Exposed for HomepageViewController+EcosiaContextMenu to anchor the share sheet.
    var ecosiaToastContainer: UIView { toastContainer }
    // Ecosia: Exposed for HomepageViewController+EcosiaContextMenu to log warnings.
    var ecosiaLogger: Logger { logger }
    /* Ecosia: Update dataSource access to use Ecosia's
    private var dataSource: HomepageDiffableDataSource?
     */
    var dataSource: HomepageDiffableDataSource?
    var homepageDataSourceType: HomepageDiffableDataSource.Type = HomepageDiffableDataSource.self
    /// Ecosia: When set, these cell types are registered instead of the default (Firefox) set.
    var homepageCellTypesToRegister: [ReusableCell.Type]?
    /// Ecosia: Called after the data source is created so customizations (e.g. Ecosia adapter) can be applied.
    var onDataSourceConfigured: ((HomepageDiffableDataSource) -> Void)?
    private lazy var sectionProvider = HomepageSectionLayoutProvider(windowUUID: windowUUID)
    // Tracks which tab the shared homepage instance is currently representing.
    private var activeTabUUID: TabUUID?

    private lazy var wallpaperView: WallpaperBackgroundView = .build { _ in }
    // Ecosia: Bottom gradient between the wallpaper image and the NTP content
    private let wallpaperGradientView = NTPWallpaperGradientView()

    private let jumpBackInContextualHintViewController: ContextualHintViewController
    private let syncTabContextualHintViewController: ContextualHintViewController
    /* Ecosia: Update accessor
    private var homepageState: HomepageState
    */
    var homepageState: HomepageState
    private var lastContentOffsetY: CGFloat = 0
    private var didFinishFirstLayout = false
    private var wallpaperTopConstraint: NSLayoutConstraint?
    private var wallpaperHeightConstraint: NSLayoutConstraint?
    private lazy var embeddedAddressBarView: EmbeddedAddressBarView = .build { view in
        view.isHidden = true
        view.isUserInteractionEnabled = false
        view.layer.zPosition = 1
        view.accessibilityIdentifier = a11y.EmbeddedAddressBar.view
    }
    private var embeddedAddressBarViewTopCellConstraint: NSLayoutConstraint?
    private var collectionViewTopContentInset: CGFloat = 0

    private var currentHomepageTabState: HomepageTabState {
        guard let activeTabUUID else { return HomepageTabState() }
        return homepageTabStateStore.state(for: activeTabUUID)
    }

    private var currentTheme: Theme {
        themeManager.getCurrentTheme(for: windowUUID)
    }

    private var availableWidth: CGFloat {
        return view.frame.size.width
    }

    private lazy var nativeMenuHelper = HomeNativeMenuHelper(windowUUID: windowUUID, toastContainer: toastContainer)

    // MARK: - Private constants
    private let profile: Profile
    private let tabManager: TabManager
    private let homepageTabStateStore: HomepageTabStateStoring
    private let overlayManager: OverlayModeManager
    private let logger: Logger
    private let toastContainer: UIView

    // Telemetry related
    private var alreadyTrackedSections = Set<HomepageSection>()
    private var alreadyTrackedTopSites = Set<HomepageItem>()
    private let trackingImpressionsThrottler: MainThreadThrottlerProtocol

    // MARK: - Initializers
    init(windowUUID: WindowUUID,
         profile: Profile = AppContainer.shared.resolve(),
         themeManager: ThemeManager = AppContainer.shared.resolve(),
         tabManager: TabManager,
         homepageTabStateStore: HomepageTabStateStoring = HomepageTabStateStore(),
         overlayManager: OverlayModeManager,
         statusBarScrollDelegate: StatusBarScrollDelegate? = nil,
         toastContainer: UIView,
         notificationCenter: NotificationProtocol = NotificationCenter.default,
         logger: Logger = DefaultLogger.shared,
         throttler: MainThreadThrottlerProtocol = MainThreadThrottler(seconds: 0.5)
    ) {
        self.windowUUID = windowUUID
        self.themeManager = themeManager
        self.notificationCenter = notificationCenter
        self.profile = profile
        self.tabManager = tabManager
        self.homepageTabStateStore = homepageTabStateStore
        self.overlayManager = overlayManager
        self.statusBarScrollDelegate = statusBarScrollDelegate
        self.toastContainer = toastContainer
        self.logger = logger
        self.trackingImpressionsThrottler = throttler

        // FXIOS-11490: This should be refactored when we refactor CFR to adhere to Redux
        let jumpBackInContextualViewProvider = ContextualHintViewProvider(
            forHintType: .jumpBackIn,
            with: profile
        )
        self.jumpBackInContextualHintViewController = ContextualHintViewController(
            with: jumpBackInContextualViewProvider,
            windowUUID: windowUUID
        )

        let syncTabContextualViewProvider = ContextualHintViewProvider(
            forHintType: .jumpBackInSyncedTab,
            with: profile
        )
        self.syncTabContextualHintViewController = ContextualHintViewController(
            with: syncTabContextualViewProvider,
            windowUUID: windowUUID
        )

        homepageState = HomepageState(windowUUID: windowUUID)
        super.init(nibName: nil, bundle: nil)

        subscribeToRedux()
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        // TODO: FXIOS-13097 This is a work around until we can leverage isolated deinits
        guard Thread.isMainThread else {
            assertionFailure("TabSwipeGestureHandler was not deallocated on the main thread. Observer was not removed")
            return
        }

        MainActor.assumeIsolated {
            unsubscribeFromRedux()
        }
    }

    func stopCFRsTimer() {
        jumpBackInContextualHintViewController.stopTimer()
        syncTabContextualHintViewController.stopTimer()
    }

    // MARK: - View lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        configureWallpaperView()
        configureCollectionView()
        setupLayout()
        configureDataSource()

        listenForThemeChanges(withNotificationCenter: notificationCenter)
        applyTheme()

        addTapGestureRecognizerToDismissKeyboard()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        activeTabUUID = tabManager.selectedTab?.tabUUID
        refreshHomepageDataSourceSnapshot { [weak self] in
            self?.updateNewsHeaderPickerState()
        }

        /// Used as a trigger for showing a microsurvey based on viewing the homepage
        Experiments.events.recordEvent(BehavioralTargetingEvent.homepageViewed)
        store.dispatch(
            HomepageAction(
                windowUUID: windowUUID,
                actionType: HomepageActionType.viewWillAppear
            )
        )
        termsOfUseDelegate?.showTermsOfUse(context: .homepageOpened)
        // Ecosia: Trigger Ecosia data loading
        ecosiaViewWillAppear()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        store.dispatch(
            HomepageAction(
                windowUUID: windowUUID,
                actionType: HomepageActionType.viewDidAppear
            )
        )
        trackVisibleItemImpressions()
        // Ecosia: Recompute section sizes now that the container has settled.
        // On back-navigation from the SERP the URL bar is still in the layout
        // chain during `viewWillAppear`, so the impact section's fill-height
        // is computed against a smaller container and the rows render
        // squeezed. Invalidating here, after the URL bar has been removed
        // and the bounds are final, lets the impact card stretch to its full
        // size and pushes TopSites back to its proper position.
        homepageCollectionView?.collectionViewLayout.invalidateLayout()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)

        store.dispatch(
            HomepageAction(
                windowUUID: windowUUID,
                actionType: HomepageActionType.viewWillDisappear
            )
        )
        stopCFRsTimer()
        saveVerticalScrollOffset()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        resetTrackedObjects()
        // Ecosia: Clean up Ecosia resources
        ecosiaViewDidDisappear()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateWallpaperConstraints(availableWallpaperHeight: homepageState.wallpaperState.availableWallpaperHeight)
        // Ecosia: Extend the wallpaper behind the status bar and the bottom toolbar.
        extendEcosiaWallpaperToWindow()
        // Ecosia: Keep the last NTP cells (shortcut tiles, etc.) visible above the
        // floating omnibox pill instead of letting them sit behind it.
        updateNTPCollectionViewBottomInsetForOmnibox()
        // Ecosia: The resting omnibox position depends on the size class and the safe area; the fade ends with it
        updateNTPSearchBarRestingPosition()
        wallpaperGradientView.setFadeEndOffset(-ntpSearchBarRestingBottomOffset())
        // Ecosia: The fade depends on the size class, which can change with multitasking
        updateEcosiaWallpaperGradientVisibility()

        /// FXIOS-13970: Legacy homepage layout was appearing blank on iOS 15. The root cause was from applying the diffable
        /// data source snapshot before the view had finished it's first layout pass, causing the snapshot to be ignored.
        /// This issue seems to be resolved by the SDK on later iOS versions
        if !didFinishFirstLayout {
            didFinishFirstLayout = true
            store.dispatch(
                HomepageAction(
                    numberOfTopSitesPerRow: numberOfTilesPerRow(for: availableWidth),
                    windowUUID: windowUUID,
                    actionType: HomepageActionType.initialize
                )
            )
        }

        let numberOfTilesPerRow = numberOfTilesPerRow(for: availableWidth)
        guard homepageState.topSitesState.numberOfTilesPerRow != numberOfTilesPerRow else {
            return
        }

        store.dispatch(
            HomepageAction(
                numberOfTopSitesPerRow: numberOfTilesPerRow,
                windowUUID: windowUUID,
                actionType: HomepageActionType.viewDidLayoutSubviews
            )
        )
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        wallpaperView.updateImageForOrientationChange()
        store.dispatch(
            HomepageAction(
                numberOfTopSitesPerRow: numberOfTilesPerRow(for: size.width),
                windowUUID: windowUUID,
                actionType: HomepageActionType.viewWillTransition
            )
        )
        // Ecosia: Re-evaluate scrollability on rotation — iPhone landscape needs scrolling.
        updateEcosiaScrollability(for: size)
    }

    // Called when the homepage is displayed to make sure it's vertical scroll position is persisted.
    // If no scroll position exists for tab, scroll the homepage to the top
    func restoreVerticalScrollOffset(force: Bool = true) {
        let selectedTabUUID = tabManager.selectedTab?.tabUUID
        guard force || activeTabUUID != selectedTabUUID else { return }

        activeTabUUID = selectedTabUUID
        guard let activeTabUUID,
              let homepageScrollOffset = homepageTabStateStore.state(for: activeTabUUID).scrollOffsetY
        else {
            scrollToTop()
            return
        }
        collectionView?.contentOffset.y = homepageScrollOffset
        updateNewsTransitionHeaderProgress()
    }

    func scrollToTop(animated: Bool = false) {
        if let collectionView = collectionView {
            collectionView.setContentOffset(CGPoint(x: 0, y: -collectionView.adjustedContentInset.top), animated: animated)
            handleScroll(collectionView, isUserInteraction: false)
        }
    }

    func stopScrollingAndSaveVerticalScrollOffset() {
        guard let collectionView else { return }
        collectionView.setContentOffset(collectionView.contentOffset, animated: false)
        saveVerticalScrollOffset()
    }

    func updateTopContentInset(_ topInset: CGFloat) {
        // Pinned header mode lets BVC represent its status bar overlay as homepage content inset.
        // When disabled, use the legacy zero-inset layout so collection view offsets are not adjusted.
        let shouldPinNewsHeader = featureFlagsProvider.isEnabled(.homepagePinnedHeader)
                                  && featureFlagsProvider.isEnabled(.homepageStoryCategories)
        let effectiveTopInset = shouldPinNewsHeader ? topInset : 0
        guard collectionViewTopContentInset != effectiveTopInset else { return }
        let previousAdjustedTopInset = collectionView?.adjustedContentInset.top ?? collectionViewTopContentInset
        let wasScrolledToTop = collectionView.map { $0.contentOffset.y <= 0 } ?? true
        collectionViewTopContentInset = effectiveTopInset
        updateCollectionViewContentInset()

        guard let collectionView else { return }

        if wasScrolledToTop {
            // Top of scrollable content is always -topInset, e.g. a 54pt top inset means y = -54.
            collectionView.contentOffset.y = -collectionView.adjustedContentInset.top
        } else {
            // Preserve the visible content when BVC chrome changes the collection view's top inset.
            // Example: offset 120 + inset 0 shows normalized y = 120. If inset becomes 54,
            // move offset to 66 so 66 + 54 still shows normalized y = 120.
            let adjustedTopInsetDelta = collectionView.adjustedContentInset.top - previousAdjustedTopInset
            collectionView.contentOffset.y -= adjustedTopInsetDelta
        }
        handleScroll(collectionView, isUserInteraction: false)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        handleScroll(scrollView, isUserInteraction: true)
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        lastContentOffsetY = scrollView.contentOffset.y
        handleToolbarStateOnScroll()
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        snapNewsTransitionHeaderIfNeeded()
        saveVerticalScrollOffset()
        trackVisibleItemImpressions()
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate {
            snapNewsTransitionHeaderIfNeeded()
            saveVerticalScrollOffset()
        }
        trackVisibleItemImpressions()
    }

    private func saveVerticalScrollOffset() {
        guard let activeTabUUID else { return }
        homepageTabStateStore.updateState(for: activeTabUUID) { state in
            state.scrollOffsetY = collectionView?.contentOffset.y
        }
    }

    private func handleScroll(_ scrollView: UIScrollView, isUserInteraction: Bool) {
        updateNewsTransitionHeaderProgress()

        // We only handle status bar overlay alpha if there's a wallpaper applied on the homepage
        if homepageState.wallpaperState.wallpaperConfiguration.hasImage {
            let theme = themeManager.getCurrentTheme(for: windowUUID)
            statusBarScrollDelegate?.scrollViewDidScroll(
                scrollView,
                statusBarFrame: statusBarFrame,
                theme: theme
            )
        }

        // We only want to proceed if content exceeds the frame (aka scrollable),
        // otherwise we will spamming the redux action (GeneralBrowserMiddlewareAction) below
        guard scrollView.contentSize.height > scrollView.frame.height else { return }

        // this action controls the address toolbar's border position, and to prevent spamming redux with actions for every
        // change in content offset, we keep track of lastContentOffsetY to know if the border needs to be updated
        // The logic detects whether there is a transition across the top of the view
        // where scrollView.contentOffset.y is zero.
        if (lastContentOffsetY > 0 && scrollView.contentOffset.y <= 0) ||
            (lastContentOffsetY <= 0 && scrollView.contentOffset.y > 0) {
            lastContentOffsetY = scrollView.contentOffset.y
            store.dispatch(
                GeneralBrowserMiddlewareAction(
                    scrollOffset: scrollView.contentOffset,
                    windowUUID: windowUUID,
                    actionType: GeneralBrowserMiddlewareActionType.websiteDidScroll))
        }
    }

    private func handleToolbarStateOnScroll() {
        // When the user scrolls the homepage (not overlaid on a webpage when searching) we cancel edit mode
        store.dispatch(ToolbarModernAction.cancelEdit(url: nil), forWindowUUID: windowUUID)
    }

    /// Calculates the number of tiles that can fit in a single row based on the available width.
    /// Used for top sites section layout and data filtering.
    /// Must be calculated on main thread only due to use of traitCollection.
    ///
    /// - Parameter availableWidth: The total width available for displaying the tiles, determined by the view's size.
    /// - Returns: The number of tiles that can fit in a single row within the available width.
    private func numberOfTilesPerRow(for availableWidth: CGFloat) -> Int {
        let tiles = HomepageDimensionCalculator.numberOfTopSitesPerRow(
            availableWidth: availableWidth,
            leadingInset: HomepageSectionLayoutProvider.UX.leadingInset(
                traitCollection: traitCollection
            )
        )
        return tiles
    }

    /* Ecosia: Update accessor
    private func getJumpBackInDisplayConfig() -> JumpBackInSectionLayoutConfiguration {
     */
    func getJumpBackInDisplayConfig() -> JumpBackInSectionLayoutConfiguration {
        return HomepageDimensionCalculator.retrieveJumpBackInDisplayInfo(
            traitCollection: traitCollection
        )
    }

    // MARK: - Redux
    func subscribeToRedux() {
        let action = ComponentAction(
            windowUUID: windowUUID,
            actionType: ComponentActionType.addComponent,
            component: .homepage
        )
        store.dispatch(action)

        let uuid = windowUUID
        store.subscribe(self, transform: {
            return $0.select({ appState in
                return HomepageState(
                    appState: appState,
                    uuid: uuid
                )
            })
        })
    }

    func newState(state: HomepageState) {
        /* Ecosia: Use Ecosia NTP background instead of Firefox wallpaper
        wallpaperView.wallpaperState = state.wallpaperState
        */
        if let ecosiaWallpaperState = getEcosiaNTPWallpaperState() {
            wallpaperView.wallpaperState = ecosiaWallpaperState
        } else {
            wallpaperView.wallpaperState = state.wallpaperState
        }
        // Ecosia: Only darken an actual wallpaper image, and never on tablet (no fade in the design)
        updateEcosiaWallpaperGradientVisibility()

        // TODO: - FXIOS-13346 / FXIOS-13343 - fix collection view being reloaded all the time also when data don't change
        // this is a quick workaround to avoid blocking the main thread by calling apply snapshot many times.
        if homepageState != state {
            let animatingDifferences = state.wallpaperState.availableContentHeight
                                        == homepageState.wallpaperState.availableContentHeight
            self.homepageState = state

            embeddedAddressBarView.isHidden = !state.searchBarState.isShowingCenterSearchBar

            refreshHomepageDataSourceSnapshot(
                animatingDifferences: animatingDifferences
            ) { [weak self] in
                self?.collectionView?.layoutIfNeeded()
                self?.updateNewsTransitionHeaderProgress()
            }
            updateWallpaperConstraints(availableWallpaperHeight: state.wallpaperState.availableWallpaperHeight)
        }

        // FXIOS-11523 - Trigger impression when user opens homepage view new tab + scroll to top
        if state.telemetryState.shouldTriggerImpression {
            resetTrackedObjects()
            trackVisibleItemImpressions()
        }
    }

    func unsubscribeFromRedux() {
        let action = ComponentAction(
            windowUUID: windowUUID,
            actionType: ComponentActionType.removeComponent,
            component: .homepage
        )
        store.dispatch(action)
    }

    // MARK: - Theming
    func applyTheme() {
        let theme = themeManager.getCurrentTheme(for: windowUUID)
        /* Ecosia: Update background
        view.backgroundColor = theme.colors.layer1
        */
        view.backgroundColor = theme.colors.ecosia.backgroundPrimaryDecorative
        embeddedAddressBarView.applyTheme(theme: theme)
        // Ecosia: Update theme for Ecosia sections
        updateEcosiaTheme()
        // Ecosia: Bottom gradient fades into the toolbar colour
        wallpaperGradientView.applyTheme(theme: theme)
    }

    // MARK: - Layout

    private func configureWallpaperView() {
        view.addSubview(wallpaperView)

        /* Ecosia: Wallpaper as a card that ends cleanly above the URL bar.
        let heightConstraint = wallpaperView.heightAnchor.constraint(
            equalToConstant: homepageState.wallpaperState.availableWallpaperHeight
        )
        let topConstraint = wallpaperView.topAnchor.constraint(equalTo: view.topAnchor)

        wallpaperTopConstraint = topConstraint
        wallpaperHeightConstraint = heightConstraint

        NSLayoutConstraint.activate([
            topConstraint,
            wallpaperView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            wallpaperView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            heightConstraint
        ])
        */
        // Ecosia: Full-bleed wallpaper laid out by frame; `extendEcosiaWallpaperToWindow` stretches it to the screen edges.
        // No autoresizing mask, so the frame never feeds back into the size of `view` through Auto Layout.
        wallpaperView.translatesAutoresizingMaskIntoConstraints = true
        wallpaperView.autoresizingMask = []

        view.sendSubviewToBack(wallpaperView)
    }

    private func updateWallpaperConstraints(availableWallpaperHeight: CGFloat) {
        guard let window = view.window else {
            wallpaperHeightConstraint?.constant = availableWallpaperHeight
            wallpaperTopConstraint?.constant = 0
            return
        }

        // Shift up by the homepage view's window offset so wallpaper stays anchored to window top.
        let viewTopOffset = view.convert(CGPoint.zero, to: window).y
        // Height is authoritative from state and already includes the window-relative content offset.
        wallpaperHeightConstraint?.constant = availableWallpaperHeight
        wallpaperTopConstraint?.constant = -viewTopOffset
    }

    private func setupLayout() {
        guard let collectionView else {
            logger.log(
                "Homepage collectionview should not have been nil, something went wrong",
                level: .fatal,
                category: .homepage
            )
            return
        }

        /* Ecosia: Collection view is a child of the wallpaper card so content scrolls within
         the card's clipped, rounded bounds. wallpaperView is already pinned to the safe area
         at the bottom, so no separate safeAreaLayoutGuide constraint is needed here.
        view.addSubview(collectionView)

        // Ecosia MOB-4170: Use safeAreaLayoutGuide for bottom to respect any additional safe area insets
        // set by parent (BrowserViewController) when there's overlaying UI like bottom toolbar
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])
        */
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        wallpaperView.addSubview(collectionView)
        wallpaperView.insertSubview(wallpaperGradientView, belowSubview: collectionView)
        // Ecosia: Align the wallpaper gradient with the resting omnibox and top-sites layout.
        wallpaperGradientView.pin(to: wallpaperView,
                                  fadeEnd: view.safeAreaLayoutGuide.bottomAnchor,
                                  fadeEndOffset: Self.ntpGradientFadeEndOffset,
                                  fadeHeight: ntpGradientFallbackFadeHeight)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        view.addSubview(embeddedAddressBarView)

        NSLayoutConstraint.activate(
            [
                embeddedAddressBarView.leadingAnchor.constraint(
                    equalTo: view.leadingAnchor,
                    constant: HomepageSectionLayoutProvider.UX.standardInset
                ),
                view.trailingAnchor.constraint(
                    equalTo: embeddedAddressBarView.trailingAnchor,
                    constant: HomepageSectionLayoutProvider.UX.standardInset
                ),
                embeddedAddressBarView.topAnchor.constraint(
                    greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor
                )
            ]
        )
    }

    private func constrainEmbeddedAddressBar(toSearchBarCell cell: SearchBarCell) {
        guard embeddedAddressBarView.superview != nil else { return }
        embeddedAddressBarViewTopCellConstraint?.isActive = false

        let constraint = embeddedAddressBarView.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        constraint.priority = UILayoutPriority(999)
        embeddedAddressBarViewTopCellConstraint = constraint
        constraint.isActive = true
    }

    // Ecosia: Shows the bottom wallpaper fade only where the design has it
    private func updateEcosiaWallpaperGradientVisibility() {
        let hasImage = wallpaperView.wallpaperState?.wallpaperConfiguration.hasImage ?? false
        let isHidden = !ntpShowsWallpaperGradient(hasImage: hasImage)
        guard wallpaperGradientView.isHidden != isHidden else { return }
        wallpaperGradientView.isHidden = isHidden
    }

    private func configureCollectionView() {
        /* Ecosia: Re-lay out all sections on size changes so TopSites stay in place (see NTPCollectionView)
        let collectionView = UICollectionView(frame: view.bounds, collectionViewLayout: createLayout())
        */
        let collectionView = NTPCollectionView(frame: view.bounds, collectionViewLayout: createLayout())
        // Ecosia: Start the wallpaper gradient at the top sites row's actual position (MOB-5310)
        collectionView.onLayout = { [weak self] in
            guard let self else { return }
            wallpaperGradientView.setFadeHeight(ntpGradientFadeHeight())
        }

        HomepageItem.cellTypes.forEach {
            collectionView.register($0, forCellWithReuseIdentifier: $0.cellIdentifier)
        }
        registerEcosiaCells(on: collectionView)

        collectionView.registerSupplementary(
            of: UICollectionView.elementKindSectionHeader,
            cellType: LabelButtonHeaderCell.self
        )
        collectionView.registerSupplementary(
            of: UICollectionView.elementKindSectionHeader,
            cellType: NewsTransitionHeaderCell.self
        )

        // Ecosia: Register supplementary views for Ecosia sections
        collectionView.registerSupplementary(
            of: UICollectionView.elementKindSectionFooter,
            cellType: NTPImpactDividerFooter.self
        )

        collectionView.keyboardDismissMode = .onDrag
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.addGestureRecognizer(longPressRecognizer)
        collectionView.showsVerticalScrollIndicator = false
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        collectionView.backgroundColor = .clear
        collectionView.accessibilityIdentifier = a11y.collectionView
        collectionView.delegate = self
        self.collectionView = collectionView
        updateCollectionViewContentInset()

        /* Ecosia: Parenting is handled by setupLayout, which places the collection view
         inside wallpaperView so it scrolls within the card's clipped, rounded bounds.
        view.addSubview(collectionView)
        */
    }

    private func updateCollectionViewContentInset() {
        guard let collectionView else { return }

        /* Ecosia: Collection view sits inside the wallpaper card; inner spacing is owned by
         section layouts rather than a global top content inset.
        // Per design requirement, set spacing on top. We may want to revisit this spacing when implement liquid glass.
        collectionView.contentInset = UIEdgeInsets(
            top: collectionViewTopContentInset,
            left: 0,
            bottom: 0,
            right: 0
        )
        collectionView.scrollIndicatorInsets = collectionView.contentInset
        */
        collectionView.contentInset = .zero
    }

    private func createLayout() -> UICollectionViewCompositionalLayout {
        let layout = UICollectionViewCompositionalLayout { [weak self, sectionProvider] (sectionIndex, environment)
            -> NSCollectionLayoutSection? in
            guard let section = self?.dataSource?.snapshot().sectionIdentifiers[safe: sectionIndex] else {
                self?.logger.log(
                    "Section should not have been nil, something went wrong",
                    level: .fatal,
                    category: .homepage,
                    extra: ["Section Index": "\(sectionIndex)"]
                )

                /// FXIOS-10131: Copied over from legacy homepage in that we want to create an empty layout
                /// to avoid an app crash.
                /// However, if we see this path getting hit, then something is wrong and
                /// we should investigate the underlying issues. We should always be able to fetch the section.
                return sectionProvider.makeEmptyLayoutSection()
            }

            // Ecosia: Top sites are centered based on the actual number of tiles
            if case .topSites(_, let numberOfTilesPerRow, _) = section,
               let numberOfItems = self?.dataSource?.snapshot().numberOfItems(inSection: section) {
                return sectionProvider.createEcosiaTopSitesLayout(
                    for: environment,
                    numberOfTilesPerRow: numberOfTilesPerRow,
                    numberOfItems: numberOfItems
                )
            }

            let layoutSection = sectionProvider.createLayoutSection(
                for: section,
                with: environment
            )
            return layoutSection
        }
        return layout
    }

    private func configureDataSource() {
        guard let collectionView else {
            logger.log(
                "Homepage collectionview should not have been nil, something went wrong",
                level: .fatal,
                category: .homepage
            )
            return
        }

        dataSource = HomepageDiffableDataSource(
            collectionView: collectionView
        ) { [weak self] (collectionView, indexPath, item) -> UICollectionViewCell? in
            return self?.configureCell(for: item, at: indexPath)
        }

        dataSource?.supplementaryViewProvider = { [weak self] (collectionView, kind, indexPath) in
            return self?.configureSupplementaryCell(with: collectionView, for: kind, at: indexPath)
        }

        // Ecosia: Allow Ecosia to attach adapter to data source after creation
        if let dataSource {
            onDataSourceConfigured?(dataSource)
            // Ecosia: Apply initial snapshot; newState may have run before viewDidLoad when dataSource was nil
            dataSource.updateSnapshot(
                state: homepageState,
                jumpBackInDisplayConfig: getJumpBackInDisplayConfig()
            )
        }
    }

    private func configureCell(
        for item: HomepageDiffableDataSource.HomeItem,
        at indexPath: IndexPath
    ) -> UICollectionViewCell {
        switch item {
        case .header(let state, let logoTextColor, let showiPadSetup):
            return configuredCell(cellType: HomepageHeaderCell.self, at: indexPath) { cell in
                cell.configure(
                    headerState: state,
                    showiPadSetup: showiPadSetup,
                    logoTextColor: logoTextColor,
                    tipPresenter: self
                )
                cell.applyTheme(theme: currentTheme)
            }
        case .privacyNotice:
            if featureFlagsProvider.isEnabled(.touNotificationRedesign) {
                return configuredCell(cellType: PrivacyNoticeCell.self, at: indexPath) { cell in
                    configurePrivacyNoticeCell(cell: cell)
                }
            } else {
                return configuredCell(cellType: LegacyPrivacyNoticeCell.self, at: indexPath) { cell in
                    configureLegacyPrivacyNoticeCell(cell: cell)
                }
            }
        case .notificationCard:
            return configuredCell(cellType: NotificationCardCell.self, at: indexPath) { cell in
                configureNotificationCardCell(cell: cell)
            }
        case .messageCard(let config):
            return configuredCell(cellType: HomepageMessageCardCell.self, at: indexPath) { cell in
                cell.configure(with: config, windowUUID: windowUUID, theme: currentTheme)
            }
        case .topSite(let site, let textColor):
            return configuredCell(cellType: TopSiteCell.self, at: indexPath) { cell in
                // Ecosia: Enable glass style before configure() so adjustBlur runs with the flag set.
                cell.ecosiaGlassStyleEnabled = true
                cell.configure(site, position: indexPath.row, theme: currentTheme, textColor: textColor)
            }
        case .addShortcutTile(let textColor):
            return configuredCell(cellType: TopSiteCell.self, at: indexPath) { cell in
                // Ecosia: Same glass treatment as the surrounding shortcut tiles.
                cell.ecosiaGlassStyleEnabled = true
                cell.configureAddShortcutTile(theme: currentTheme, textColor: textColor)
            }
        case .topSiteEmpty:
            return configuredCell(cellType: EmptyTopSiteCell.self, at: indexPath) { cell in
                cell.applyTheme(theme: currentTheme)
            }
        case .searchBar:
            return configuredCell(cellType: SearchBarCell.self, at: indexPath) { cell in
                cell.applyTheme(theme: currentTheme)
                constrainEmbeddedAddressBar(toSearchBarCell: cell)
            }
        case .jumpBackIn(let tab):
            return configuredCell(cellType: JumpBackInCell.self, at: indexPath) { cell in
                cell.configure(config: tab, theme: currentTheme)
            }
        case .jumpBackInSyncedTab(let config):
            return configureSyncedTabCell(config, item: item, at: indexPath)
        case .trackerBlockerModule(let count):
            return configuredCell(
                cellType: TrackerBlockerModuleCell.self,
                at: indexPath
            ) { cell in
                cell.configure(
                    count: count,
                    theme: currentTheme,
                    onTap: { [weak self] in
                        self?.navigateToTrackerBlocker()
                    }
                )
            }
        case .bookmark(let item):
            return configuredCell(cellType: BookmarksCell.self, at: indexPath) { cell in
                cell.configure(config: item, theme: currentTheme)
            }
        case .merino(let story, _):
            return configureMerinoCell(story, at: indexPath)
        case .spacer:
            return configuredCell(cellType: HomepageSpacerCell.self, at: indexPath) { _ in }

        // Ecosia: Custom cell configuration
        case .ecosiaHeader:
            return configureEcosiaHeaderCell(at: indexPath)
        case .ecosiaLibrary:
            return configureEcosiaLibraryCell(at: indexPath)
        case .ecosiaImpact(let sectionIndex, let showRows):
            return configureEcosiaImpactCell(at: indexPath, sectionIndex: sectionIndex, showRows: showRows)
        case .ecosiaNTPCustomization:
            return configureEcosiaNTPCustomizationCell(at: indexPath)
        }
    }

    private func configuredCell<T: UICollectionViewCell & ReusableCell>(
        cellType: T.Type,
        at indexPath: IndexPath,
        configure: (T) -> Void
    ) -> UICollectionViewCell {
        guard let cell = collectionView?.dequeueReusableCell(cellType: cellType, for: indexPath) else {
            return UICollectionViewCell()
        }
        configure(cell)
        return cell
    }

    private func configurePrivacyNoticeCell(cell: PrivacyNoticeCell) {
        cell.configure(theme: currentTheme,
                       closeButtonAction: { [weak self] in
                           self?.dispatchPrivacyNoticeCloseButtonTapped()
                       },
                       linkAction: { [weak self] url in
                           self?.dispatchPrivacyNoticeLinkTapped(url: url)
                       }
        )
    }

    private func configureLegacyPrivacyNoticeCell(cell: LegacyPrivacyNoticeCell) {
        cell.configure(theme: currentTheme,
                       closeButtonAction: { [weak self] in
                           self?.dispatchPrivacyNoticeCloseButtonTapped()
                       },
                       linkAction: { [weak self] url in
                           self?.dispatchPrivacyNoticeLinkTapped(url: url)
                       }
        )
    }

    private func configureNotificationCardCell(cell: NotificationCardCell) {
        cell.configure(windowUUID: windowUUID,
                       themeManager: themeManager,
                       enableButtonAction: { [weak self] in
                           self?.dispatchNotificationCardEnableButtonTapped()
                       },
                       closeButtonAction: { [weak self] in
                           self?.dispatchNotificationCardCloseButtonTapped()
                       })
    }

    private func configureSyncedTabCell(
        _ config: JumpBackInSyncedTabConfiguration,
        item: HomepageItem,
        at indexPath: IndexPath
    ) -> UICollectionViewCell {
        return configuredCell(cellType: SyncedTabCell.self, at: indexPath) { cell in
            cell.configure(
                configuration: config,
                theme: currentTheme,
                onTapShowAllAction: { [weak self] in
                    self?.navigateToTabTray(with: .syncedTabs)
                },
                onOpenSyncedTabAction: { [weak self] url in
                    guard let self else { return }
                    self.navigateToNewTab(with: url)
                    self.sendItemActionWithTelemetryExtras(item: item, actionType: .didSelectItem)
                }
            )
            prepareSyncedTabContextualHint(onCell: cell)
        }
    }

    private func configureMerinoCell(
        _ story: MerinoStoryConfiguration,
        at indexPath: IndexPath
    ) -> UICollectionViewCell {
        let position = indexPath.item + 1
        let currentSection = dataSource?.snapshot().sectionIdentifiers[indexPath.section] ?? .pocket(.clear)
        let totalCount = dataSource?.snapshot().numberOfItems(inSection: currentSection)

        return configuredCell(cellType: StoryCell.self, at: indexPath) { cell in
            cell.configure(story: story, theme: currentTheme, position: position, totalCount: totalCount)
        }
    }

    private func configureSupplementaryCell(
        with collectionView: UICollectionView,
        for kind: String,
        at indexPath: IndexPath
    ) -> UICollectionReusableView? {
        guard let section = dataSource?.sectionIdentifier(for: indexPath.section) else {
            self.logger.log(
                "Section should not have been nil, something went wrong",
                level: .fatal,
                category: .homepage
            )
            return UICollectionReusableView()
        }

        switch kind {
        case UICollectionView.elementKindSectionHeader:
            if case .pocket = section,
               SectionHeaderConfiguration.merino.style == .newsAffordance {
                guard let newsTransitionHeaderCell = collectionView.dequeueSupplementary(
                    of: kind,
                    cellType: NewsTransitionHeaderCell.self,
                    for: indexPath
                ) else {
                    return UICollectionReusableView()
                }
                return configureNewsTransitionHeader(
                    with: collectionView,
                    at: indexPath,
                    with: newsTransitionHeaderCell
                )
            }

            guard let sectionHeaderView = collectionView.dequeueSupplementary(
                of: kind,
                cellType: LabelButtonHeaderCell.self,
                for: indexPath
            ) else {
                return UICollectionReusableView()
            }

            return self.configureSectionHeader(for: section, with: sectionHeaderView)
        case UICollectionView.elementKindSectionFooter:
            // Ecosia: Handle footer for impact section
            if case .ecosiaImpact = section {
                guard let footerView = collectionView.dequeueSupplementary(
                    of: kind,
                    cellType: NTPImpactDividerFooter.self,
                    for: indexPath)
                else { return UICollectionReusableView() }
                footerView.applyTheme(theme: currentTheme)
                return footerView
            }
            return nil
        default:
            return nil
        }
    }

    private func configureNewsTransitionHeader(
        with collectionView: UICollectionView,
        at indexPath: IndexPath,
        with newsTransitionHeaderCell: NewsTransitionHeaderCell
    ) -> NewsTransitionHeaderCell {
        let transitionEnabled = isNewsTransitionEnabled()
        newsTransitionHeaderCell.configure(
            sectionHeaderConfiguration: SectionHeaderConfiguration.merino,
            textColor: homepageState.wallpaperState.wallpaperConfiguration.textColor,
            theme: currentTheme,
            transitionEnabled: transitionEnabled,
            categories: homepageState.merinoState.availableCategories,
            selectedNewsfeedCategoryID: currentHomepageTabState.selectedNewsfeedCategoryID,
            newsfeedCategoryPickerOffsetX: currentHomepageTabState.newsfeedCategoryPickerOffsetX,
            onCategoryPickerScroll: { [weak self] offsetX in
                self?.updateNewsfeedCategoryPickerOffsetX(offsetX)
            },
            onNewsAffordanceTap: { [weak self] in
                self?.scrollNewsfeedToTop(onlyIfScrolledPastHeader: false, animated: true)
            },
            onSelection: { [weak self] selectedNewsfeedCategoryID in
                self?.updatedSelectedNewsfeedCategory(selectedNewsfeedCategoryID: selectedNewsfeedCategoryID)
            }
        )
        newsTransitionHeaderCell.setTransitionProgress(newsTransitionProgress())
        return newsTransitionHeaderCell
    }

    private func configureSectionHeader(
        for section: HomepageSection,
        with sectionLabelCell: LabelButtonHeaderCell
    ) -> LabelButtonHeaderCell? {
        switch section {
        case .topSites(let textColor, _, _):
            sectionLabelCell.configure(
                sectionHeaderConfiguration: SectionHeaderConfiguration.topSites,
                moreButtonAction: { [weak self] _ in
                    self?.navigateToShortcutsLibrary()
                },
                textColor: textColor,
                theme: currentTheme
            )
            return sectionLabelCell
        case .jumpBackIn(let textColor, _):
            sectionLabelCell.configure(
                sectionHeaderConfiguration: SectionHeaderConfiguration.jumpBackIn,
                moreButtonAction: { [weak self] _ in
                    self?.navigateToTabTray(with: .tabs)
                },
                textColor: textColor,
                theme: currentTheme
            )
            prepareJumpBackInContextualHint(onView: sectionLabelCell)
            return sectionLabelCell
        case .bookmarks(let textColor):
            sectionLabelCell.configure(
                sectionHeaderConfiguration: SectionHeaderConfiguration.bookmarks,
                moreButtonAction: { [weak self] _ in
                    self?.navigateToBookmarksPanel()
                },
                textColor: textColor,
                theme: currentTheme
            )
            return sectionLabelCell
        case .pocket(let textColor):
            sectionLabelCell.configure(
                sectionHeaderConfiguration: SectionHeaderConfiguration.merino,
                textColor: textColor,
                theme: currentTheme
            )
            return sectionLabelCell
        default:
            return nil
        }
    }

    /// Updates the `NewsTransitionHeaderCell`s transition progress
    private func updateNewsTransitionHeaderProgress() {
        // We only want the stories header to transition if there is enough empty space on the homepage,
        // which is denoted by the existence of the spacer
        let transitionEnabled = isNewsTransitionEnabled()
        let transitionProgress = newsTransitionProgress()

        guard let headerView = getNewsTransitionHeader()  else { return }
        headerView.setTransitionEnabled(transitionEnabled)
        headerView.setTransitionProgress(transitionProgress)
        headerView.setEmbeddedAddressBarOffset(embeddedAddressBarOverlap(with: headerView))
    }

    private func embeddedAddressBarOverlap(with headerView: UIView) -> CGFloat {
        guard homepageState.searchBarState.isShowingCenterSearchBar,
              embeddedAddressBarView.superview != nil
        else { return 0 }

        let barBottom = embeddedAddressBarView.convert(embeddedAddressBarView.bounds, to: view).maxY
        let headerTop = headerView.convert(headerView.bounds, to: view).minY
        return min(max(barBottom - headerTop, 0), embeddedAddressBarView.bounds.height)
    }

    /// Returns whether there is enough room at the bottom of the unscrolled homepage for the header to transition.
    /// This is determined by the existence of the spacer with a meaningful height
    private func isNewsTransitionEnabled() -> Bool {
        guard SectionHeaderConfiguration.merino.style == .newsAffordance,
              let collectionView,
              let spacerSectionIndex = dataSource?.snapshot().sectionIdentifiers.firstIndex(where: {
                  if case .spacer = $0 {
                      return true
                  }
                  return false
              }),
              let spacerAttributes = collectionView.layoutAttributesForItem(at: IndexPath(item: 0,
                                                                                          section: spacerSectionIndex))
        else {
            return true
        }

        return spacerAttributes.size.height > 0.1
    }

    /// Converts the homepage's vertical scroll offset into normalized transition progress for the
    /// stories header crossfade, clamping the result to the 0...1 range over the fixed transition distance.
    private func newsTransitionProgress() -> CGFloat {
        guard let collectionView else { return 0 }

        let normalizedOffset = collectionView.contentOffset.y + collectionView.adjustedContentInset.top
        let progress = normalizedOffset / NewsTransitionHeaderCell.UX.transitionDistance
        return min(max(progress, 0), 1)
    }

    /// Snaps the news transition header to either the start or end of the transition when scrolling stops mid-transition.
    private func snapNewsTransitionHeaderIfNeeded() {
        guard isNewsTransitionEnabled(), let collectionView else { return }

        let normalizedOffset = collectionView.contentOffset.y + collectionView.adjustedContentInset.top
        guard let targetNormalizedOffset = NewsTransitionHeaderCell.UX.snappedTransitionOffset(for: normalizedOffset)
        else { return }

        let targetOffset = CGPoint(x: collectionView.contentOffset.x,
                                   y: targetNormalizedOffset - collectionView.adjustedContentInset.top)
        collectionView.setContentOffset(targetOffset, animated: true)
        updateNewsTransitionHeaderProgress()
    }

    // MARK: - Screenshotable

    func screenshot(bounds: CGRect) -> UIImage? {
        let renderer = UIGraphicsImageRenderer(size: bounds.size)

        return renderer.image { context in
            /* Ecosia: Update bakcground
            themeManager.getCurrentTheme(for: windowUUID).colors.layer1.setFill()
             */
            themeManager.getCurrentTheme(for: windowUUID).colors.ecosia.backgroundPrimaryDecorative.setFill()
            context.fill(CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height))
            /* Ecosia: The wallpaper is now an inset card (child of `view`) rather than a full-bleed
               background, so a single drawHierarchy pass captures both the wallpaper card and the
               collection content in their correct positions. Drawing the wallpaper separately (which
               upstream extends below its frame to fill the space under the homepage) would not match
               the card's frame and corner mask.
            let viewOrigin = CGPoint(x: bounds.origin.x, y: -bounds.origin.y)
            let wallpaperFrame = wallpaperView.frame.offsetBy(dx: viewOrigin.x, dy: viewOrigin.y)
            // Draw the wallpaper separately with the same geometry as on screen, so it matches the live homepage
            // during tab transitions. The image keeps going below its frame to fill the space under the homepage.
            wallpaperView.drawWallpaper(
                aspectFilling: wallpaperFrame,
                clippedTo: CGRect(
                    x: wallpaperFrame.minX,
                    y: wallpaperFrame.minY,
                    width: wallpaperFrame.width,
                    height: max(wallpaperFrame.height, bounds.height - wallpaperFrame.minY)
                )
            )

            // Skip the wallpaper view so it isn't drawn a second time with different geometry
            for subview in view.subviews where subview !== wallpaperView && !subview.isHidden && subview.alpha > 0 {
                subview.drawHierarchy(
                    in: subview.frame.offsetBy(dx: viewOrigin.x, dy: viewOrigin.y),
                    afterScreenUpdates: false
                )
            }
            */
            view.drawHierarchy(
                in: CGRect(
                    x: bounds.origin.x,
                    y: -bounds.origin.y,
                    width: view.bounds.width,
                    height: view.bounds.height
                ),
                afterScreenUpdates: false
            )
        }
    }

    func screenshot(quality: CGFloat) -> UIImage? {
        return screenshot(bounds: view.bounds)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)

        if traitCollection.preferredContentSizeCategory != previousTraitCollection?.preferredContentSizeCategory {
            // Wait for a layout pass so the header has its correct height before determining
            // whether the transition should be enabled.
            DispatchQueue.main.async { [weak self] in
                self?.updateNewsTransitionHeaderProgress()
            }
        }

        store.dispatch(
            HomepageAction(
                windowUUID: windowUUID,
                actionType: HomepageActionType.traitCollectionDidChange
            )
        )
        // Ecosia: Re-tune the omnibox horizontal inset when size class changes
        // (iPad rotation, split-screen resize) so the iPad-only 80pt padding
        // correctly collapses back when the surface becomes compact-width.
        updateNTPSearchBarHorizontalInset()
        // Ecosia: No focus scrim on tablet, so re-check it when the size class changes while the omnibox is focused
        updateNTPSearchBarBackdropVisibility()
    }

    // Ecosia: The content container sits between the status bar and the bottom toolbar, so size the wallpaper
    // to the window. Set by frame in the same layout pass: constraints to the window are dropped while a page
    // is shown and came back a frame late on return, making the NTP jump.
    // Only while the NTP is the shown content: with tab swiping it stays in the hierarchy under the webview,
    // and the overflow would shine through the translucent status bar area until the page has rendered.
    private func extendEcosiaWallpaperToWindow() {
        guard let window = view.window else { return }
        let isShownContent = (view.superview as? ContentContainer)?.contentController === self
        var frame = isShownContent ? view.convert(window.bounds, from: window) : view.bounds
        // With top tabs (iPad) the tab strip and address bar sit on a solid background, so the wallpaper starts below them
        if isShownContent, ToolbarHelper().shouldShowTabStrip(for: traitCollection) {
            frame = CGRect(x: frame.minX, y: view.bounds.minY, width: frame.width, height: frame.maxY - view.bounds.minY)
        }
        if wallpaperView.frame != frame { wallpaperView.frame = frame }
    }

    // MARK: Tap Gesture Recognizer
    private func addTapGestureRecognizerToDismissKeyboard() {
        // We want any interaction with the homepage to dismiss the keyboard, including taps
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        view.addGestureRecognizer(tap)
    }

    @objc
    func dismissKeyboard() {
        // Leaving overlay mode also removes the homepage when it is shown over a website
        guard overlayManager.inOverlayMode else { return }

        overlayManager.cancelEditing(shouldCancelLoading: false)
    }

    // MARK: Long Press (Photon Action Sheet)
    private lazy var longPressRecognizer: UILongPressGestureRecognizer = {
        return UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress))
    }()

    @objc
    private func handleLongPress(_ longPressGestureRecognizer: UILongPressGestureRecognizer) {
        guard longPressGestureRecognizer.state == .began else { return }
        let point = longPressGestureRecognizer.location(in: collectionView)
        guard let indexPath = collectionView?.indexPathForItem(at: point),
              let item = dataSource?.itemIdentifier(for: indexPath),
              let section = dataSource?.sectionIdentifier(for: indexPath.section),
              let sourceView = collectionView?.cellForItem(at: indexPath)
        else {
            self.logger.log(
                "Context menu handling skipped: No valid indexPath, item, section or sourceView found at \(point)",
                level: .debug,
                category: .homepage
            )
            return
        }

        // Skip top sites since it uses native UIMenu
        if case .topSites = section {
            return
        }
        if section.canHandleLongPress && item.canHandleLongPress {
            navigateToContextMenu(for: item, sourceView: sourceView)
        }
    }

    /// Ecosia: Internal so the Ecosia NTP customization cell can open homepage settings.
    /// Upstream removed this along with its `customizeHomepage` item, and deleted
    /// `NavigationBrowserActionType.tapOnCustomizeHomepageButton` with it; `tapOnSettingsSection`
    /// is its successor for `.settings(_)` destinations.
    func navigateToHomepageSettings() {
        store.dispatch(
            NavigationBrowserAction(
                navigationDestination: NavigationDestination(.settings(.homePage)),
                windowUUID: self.windowUUID,
                actionType: NavigationBrowserActionType.tapOnSettingsSection
            )
        )
    }

    private func navigateToPocketLearnMore() {
        store.dispatch(
            NavigationBrowserAction(
                navigationDestination: NavigationDestination(
                    .link,
                    url: MerinoState.Constants.footerURL,
                    visitType: .link
                ),
                windowUUID: self.windowUUID,
                actionType: NavigationBrowserActionType.tapOnLink
            )
        )
    }

    private func navigateToContextMenu(for item: HomepageItem, sourceView: UIView? = nil) {
        let configuration = ContextMenuConfiguration(
            site: getSiteForContextMenu(for: item),
            menuType: MenuType(homepageItem: item),
            sourceView: sourceView,
            toastContainer: toastContainer
        )
        store.dispatch(
            NavigationBrowserAction(
                navigationDestination: NavigationDestination(.contextMenu, contextMenuConfiguration: configuration),
                windowUUID: windowUUID,
                actionType: NavigationBrowserActionType.longPressOnCell
            )
        )
    }

    private func navigateToTabTray(with type: TabTrayPanelType) {
        dispatchNavigationBrowserAction(
            with: NavigationDestination(.tabTray(type)),
            actionType: NavigationBrowserActionType.tapOnJumpBackInShowAllButton
        )
    }

    private func navigateToNewTab(with url: URL) {
        let destination = NavigationDestination(
            .newTab,
            url: url,
            isPrivate: false,
            selectNewTab: true
        )
        self.dispatchNavigationBrowserAction(with: destination, actionType: NavigationBrowserActionType.tapOnCell)
    }

    private func navigateToTrackerBlocker() {
        guard featureFlagsProvider.isEnabled(.privacyDashboard) else { return }
        dispatchNavigationBrowserAction(
            with: NavigationDestination(.trackerBlockerSheet),
            actionType: NavigationBrowserActionType.tapOnCell
        )
    }

    private func navigateToBookmarksPanel() {
        store.dispatch(
            NavigationBrowserAction(
                navigationDestination: NavigationDestination(.bookmarksPanel),
                windowUUID: windowUUID,
                actionType: NavigationBrowserActionType.tapOnBookmarksShowMoreButton
            )
        )
    }

    private func navigateToShortcutsLibrary() {
        store.dispatch(
            NavigationBrowserAction(
                navigationDestination: NavigationDestination(.shortcutsLibrary),
                windowUUID: windowUUID,
                actionType: NavigationBrowserActionType.tapOnShortcutsShowAllButton
            )
        )
    }

    private func dispatchNavigationBrowserAction(with destination: NavigationDestination, actionType: ActionType) {
        store.dispatch(
            NavigationBrowserAction(
                navigationDestination: destination,
                windowUUID: self.windowUUID,
                actionType: actionType
            )
        )
    }

    private func dispatchOpenPocketAction(at index: Int, actionType: ActionType) {
        let config = OpenPocketTelemetryConfig(isZeroSearch: homepageState.telemetryState.isZeroSearch, position: index)
        store.dispatch(
            MerinoAction(
                telemetryConfig: config,
                windowUUID: self.windowUUID,
                actionType: actionType
            )
        )
    }

    private func dispatchTopSitesAction(at index: Int, config: TopSiteConfiguration, actionType: ActionType) {
        let config = TopSitesTelemetryConfig(
            isZeroSearch: homepageState.telemetryState.isZeroSearch,
            position: index,
            topSiteConfiguration: config
        )
        store.dispatch(
            TopSitesAction(
                telemetryConfig: config,
                windowUUID: self.windowUUID,
                actionType: actionType
            )
        )
    }

    private func dispatchPrivacyNoticeCloseButtonTapped() {
        store.dispatch(
            HomepageAction(
                windowUUID: self.windowUUID,
                actionType: HomepageActionType.privacyNoticeCloseButtonTapped
            )
        )
    }

    private func dispatchNotificationCardEnableButtonTapped() {
        store.dispatch(
            HomepageAction(
                windowUUID: self.windowUUID,
                actionType: HomepageActionType.notificationCardEnableButtonTapped
            )
        )
    }

    private func dispatchNotificationCardCloseButtonTapped() {
        store.dispatch(
            HomepageAction(
                windowUUID: self.windowUUID,
                actionType: HomepageActionType.notificationCardCloseButtonTapped
            )
        )
    }

    private func dispatchPrivacyNoticeLinkTapped(url: URL) {
        store.dispatch(
            NavigationBrowserAction(
                navigationDestination: NavigationDestination(.privacyNoticeLink(url)),
                windowUUID: windowUUID,
                actionType: NavigationBrowserActionType.tapOnPrivacyNoticeLink
            )
        )
    }

    private func updatedSelectedNewsfeedCategory(selectedNewsfeedCategoryID: String?) {
        guard let activeTabUUID else { return }

        // If the user switches categories while scrolled through the newsfeed, jump back to the
        // offset where the pinned news header sits at the top before replacing the story items.
        scrollNewsfeedToTop()

        homepageTabStateStore.updateState(for: activeTabUUID) { state in
            state.selectedNewsfeedCategoryID = selectedNewsfeedCategoryID
        }
        refreshHomepageDataSourceSnapshot()
    }

    private func updateNewsfeedCategoryPickerOffsetX(_ newsfeedCategoryPickerOffsetX: CGFloat) {
        guard let activeTabUUID else { return }
        homepageTabStateStore.updateState(for: activeTabUUID) { state in
            state.newsfeedCategoryPickerOffsetX = newsfeedCategoryPickerOffsetX
        }
    }

    private func refreshHomepageDataSourceSnapshot(animatingDifferences: Bool = true,
                                                   completion: (() -> Void)? = nil) {
        dataSource?.updateSnapshot(
            state: homepageState,
            selectedNewsfeedCategoryID: currentHomepageTabState.selectedNewsfeedCategoryID,
            jumpBackInDisplayConfig: getJumpBackInDisplayConfig(),
            showiPadSetup: shouldUseiPadSetup(),
            animatingDifferences: animatingDifferences
        ) {
            completion?()
        }
    }

    /// Applies the active `HomepageTabState`'s relevant properties to the category picker without rebuilding the section.
    /// This keeps the category picker selection and horizontal offset in sync across tab switches
    private func updateNewsHeaderPickerState() {
        guard let headerView = getNewsTransitionHeader() else { return }
        headerView.updatePickerState(
            selectedNewsfeedCategoryID: currentHomepageTabState.selectedNewsfeedCategoryID,
            newsfeedCategoryPickerOffsetX: currentHomepageTabState.newsfeedCategoryPickerOffsetX
        )
    }

    private func scrollNewsfeedToTop(onlyIfScrolledPastHeader: Bool = true, animated: Bool = false) {
        guard let activeTabUUID,
              let collectionView,
              let targetOffsetY = newsfeedHeaderPinnedOffsetY()
        else { return }

        guard !onlyIfScrolledPastHeader || collectionView.contentOffset.y > targetOffsetY else { return }

        let targetOffset = CGPoint(x: collectionView.contentOffset.x, y: targetOffsetY)
        collectionView.setContentOffset(targetOffset, animated: animated)
        homepageTabStateStore.updateState(for: activeTabUUID) { state in
            state.scrollOffsetY = targetOffsetY
        }
    }

    private func newsfeedHeaderPinnedOffsetY() -> CGFloat? {
        guard let collectionView,
              let pocketSectionIndex = dataSource?.snapshot().sectionIdentifiers.firstIndex(where: {
                  if case .pocket = $0 { return true }
                  return false
              })
        else {
            return nil
        }

        let headerIndexPath = IndexPath(item: 0, section: pocketSectionIndex)
        let firstStoryIndexPath = IndexPath(item: 0, section: pocketSectionIndex)
        guard let firstStoryAttributes = collectionView.layoutAttributesForItem(at: firstStoryIndexPath),
              let headerAttributes = collectionView.collectionViewLayout.layoutAttributesForSupplementaryView(
                  ofKind: UICollectionView.elementKindSectionHeader,
                  at: headerIndexPath
              )
        else {
            return nil
        }

        // The pinned position is the header's natural minY adjusted for the collection view's top inset.
        // Derive it from the first story cell so the calculation stays aligned with compositional layout spacing.
        let naturalHeaderMinY = firstStoryAttributes.frame.minY
            - HomepageSectionLayoutProvider.UX.headerSectionSpacing
            - headerAttributes.frame.height
        return naturalHeaderMinY - collectionView.adjustedContentInset.top
    }

    private func getNewsTransitionHeader() -> NewsTransitionHeaderCell? {
        guard let collectionView,
              let pocketSectionIndex = dataSource?.snapshot().sectionIdentifiers.firstIndex(where: {
                  if case .pocket = $0 { return true }
                  return false
              })
        else {
            return nil
        }

        return collectionView.supplementaryView(
            forElementKind: UICollectionView.elementKindSectionHeader,
            at: IndexPath(item: 0, section: pocketSectionIndex)
        ) as? NewsTransitionHeaderCell
    }

    // Ecosia: Internal so HomepageViewController+EcosiaContextMenu can resolve the site for context menu items.
    func getSiteForContextMenu(for item: HomepageItem) -> Site? {
        switch item {
        case .topSite(let state, _):
            return state.site
        case .jumpBackIn(let config):
            return Site.createBasicSite(url: config.siteURL, title: config.titleText)
        case .jumpBackInSyncedTab(let config):
            return Site.createBasicSite(url: config.url.absoluteString, title: config.titleText)
        case .bookmark(let state):
            return Site.createBasicSite(url: state.site.url, title: state.site.title)
        case .merino(let state, _):
            return Site.createBasicSite(url: state.url?.absoluteString ?? "", title: state.title)
        default:
            return nil
        }
    }

    // MARK: - UICollectionViewDelegate
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        // Ecosia: Don't keep the pressed state on the tapped cell once it navigates away
        collectionView.deselectItem(at: indexPath, animated: false)
        guard let item = dataSource?.itemIdentifier(for: indexPath) else {
            self.logger.log(
                "Item selected at \(indexPath) but does not navigate anywhere",
                level: .debug,
                category: .homepage
            )
            return
        }
        switch item {
        case .addShortcutTile:
            presentAddShortcutAlert()
        case .topSite(let config, _):
            dispatchDidSelectCardItemAction(with: item)
            let destination = NavigationDestination(
                .link,
                url: config.site.url.asURL,
                isGoogleTopSite: config.isGoogleURL,
                visitType: .link
            )
            dispatchNavigationBrowserAction(with: destination, actionType: NavigationBrowserActionType.tapOnCell)
            dispatchTopSitesAction(
                at: indexPath.item,
                config: config,
                actionType: TopSitesActionType.tapOnHomepageTopSitesCell
            )
        case .searchBar:
            dispatchDidSelectCardItemAction(with: item)
            dispatchNavigationBrowserAction(
                with: NavigationDestination(.homepageZeroSearch),
                actionType: NavigationBrowserActionType.tapOnHomepageSearchBar
            )
        case .jumpBackIn(let config):
            guard let tab = tabManager.getTabForUUID(uuid: config.tabUUID) else {
                logger.log(
                    "Jump Back In tab \(config.tabUUID) selected but no longer exists",
                    level: .warning,
                    category: .homepage
                )
                return
            }
            dispatchDidSelectCardItemAction(with: item)
            store.dispatch(
                JumpBackInAction(
                    tab: tab,
                    windowUUID: self.windowUUID,
                    actionType: JumpBackInActionType.tapOnCell
                )
            )
        case .bookmark(let config):
            dispatchDidSelectCardItemAction(with: item)
            let destination = NavigationDestination(
                .link,
                url: URIFixup.getURL(config.site.url),
                isGoogleTopSite: false,
                visitType: .bookmark
            )
            dispatchNavigationBrowserAction(with: destination, actionType: NavigationBrowserActionType.tapOnCell)
        case .merino(let story, _):
            dispatchDidSelectCardItemAction(with: item)
            let destination = NavigationDestination(
                .link,
                url: story.url,
                visitType: .link
            )
            dispatchNavigationBrowserAction(with: destination, actionType: NavigationBrowserActionType.tapOnCell)
            dispatchOpenPocketAction(at: indexPath.item, actionType: MerinoActionType.tapOnHomepageMerinoCell)
        default:
            return
        }
    }

    /* Ecosia: Top sites keep Ecosia's native menu (HomepageViewController+EcosiaContextMenu), which
       declares these delegate methods. Upstream's FXIOS-16804 menu would redeclare them.
    func collectionView(
        _ collectionView: UICollectionView,
        previewForHighlightingContextMenuWithConfiguration configuration: UIContextMenuConfiguration
    ) -> UITargetedPreview? {
        guard let indexPath = configuration.identifier as? IndexPath else { return nil }
        return targetedPreview(for: indexPath)
    }

    func collectionView(
        _ collectionView: UICollectionView,
        previewForDismissingContextMenuWithConfiguration configuration: UIContextMenuConfiguration
    ) -> UITargetedPreview? {
        guard let indexPath = configuration.identifier as? IndexPath else { return nil }
        return targetedPreview(for: indexPath)
    }

    private func targetedPreview(for indexPath: IndexPath) -> UITargetedPreview? {
        guard let topSiteCell = collectionView?.cellForItem(at: indexPath) as? TopSiteCell else {
            return nil
        }

        let view = topSiteCell.rootContainer
        let parameters = UIPreviewParameters()
        parameters.visiblePath = topSiteCell.contextMenuPreviewPath
        return UITargetedPreview(view: view, parameters: parameters)
    }

    func collectionView(_ collectionView: UICollectionView,
                        contextMenuConfigurationForItemAt indexPath: IndexPath,
                        point: CGPoint) -> UIContextMenuConfiguration? {
        guard let dataSource,
              let section = dataSource.sectionIdentifier(for: indexPath.section),
              section.canHandleLongPress,
              let item = dataSource.itemIdentifier(for: indexPath),
              item.canHandleLongPress,
              let menu = nativeMenuHelper.menu(for: item, sourceView: collectionView.cellForItem(at: indexPath))
        else { return nil }

        return UIContextMenuConfiguration(identifier: indexPath as NSCopying, previewProvider: nil) { _ in menu }
    }
     */

    private func presentAddShortcutAlert() {
        let alert = UIAlertController.addShortcutAlert { [weak self] url in
            self?.addPinnedShortcut(url: url)
        }
        present(alert, animated: true)
    }

    private func addPinnedShortcut(url: URL) {
        let site = Site.createBasicSite(
            url: url.absoluteString,
            title: url.shortDisplayString.capitalized
        )
        profile.pinnedSites.addPinnedTopSite(site)
        store.dispatch(
            TopSitesAction(
                shortcutPinnedSource: .homescreenButton,
                windowUUID: windowUUID,
                actionType: TopSitesActionType.shortcutPinned
            )
        )
    }

    /// Sends telemetry data associated with tapping on a card item. The jump back in synced card item
    /// is handled differently due to how tapping is handled for the cell. See `onOpenSyncedTabAction` in this file.
    private func dispatchDidSelectCardItemAction(with item: HomepageItem) {
        if case .jumpBackInSyncedTab = item { return }
        sendItemActionWithTelemetryExtras(item: item, actionType: .didSelectItem)
    }

    /// Sends generic telemetry extras to middleware, sends additional extras `topSitesTelemetryConfig` for sponsored sites
    private func sendItemActionWithTelemetryExtras(
        item: HomepageItem,
        actionType: HomepageActionType,
        topSitesTelemetryConfig: TopSitesTelemetryConfig? = nil
    ) {
        let telemetryExtras = HomepageTelemetryExtras(
            itemType: item.telemetryItemType,
            topSitesTelemetryConfig: topSitesTelemetryConfig
        )
        store.dispatch(
            HomepageAction(
                telemetryExtras: telemetryExtras,
                windowUUID: windowUUID,
                actionType: actionType
            )
        )
    }

    /// Used to track impressions. If the user has already seen the item on the homepage, we only record the impression once.
    /// We want to track at initial seen as well as when users scrolls.
    /// A throttle is added in order to capture what the users has seen. When we scroll to top programmatically,
    /// the impressions were being tracked, but to match user's perspective, we add a throttle to delay.
    /// Time complexity: O(n) due to iterating visible items.
    private func trackVisibleItemImpressions() {
        trackingImpressionsThrottler.throttle { [self] in
            ensureMainThread {
                guard let collectionView = self.collectionView else {
                    self.logger.log(
                        "Homepage collectionview should not have been nil, unable to track impression",
                        level: .warning,
                        category: .homepage
                    )
                    return
                }
                for indexPath in collectionView.indexPathsForVisibleItems {
                    guard let section = self.dataSource?.sectionIdentifier(for: indexPath.section),
                          let item = self.dataSource?.itemIdentifier(for: indexPath) else { continue }
                    self.handleTrackingImpressions(for: section, with: item, at: indexPath.item)
                }
            }
        }
    }

    /// We want to capture generic section impressions,
    /// but we also need to handle capturing individual sponsored tiles impressions
    private func handleTrackingImpressions(for section: HomepageSection, with item: HomepageItem, at index: Int) {
        handleTrackingTopSitesImpression(for: item, at: index)
        handleTrackingSectionImpression(for: section, with: item)
    }

    private func handleTrackingTopSitesImpression(for item: HomepageItem, at index: Int) {
        guard !alreadyTrackedTopSites.contains(item) else { return }
        alreadyTrackedTopSites.insert(item)
        guard case .topSite(let config, _) = item else { return }
        dispatchTopSitesAction(at: index, config: config, actionType: TopSitesActionType.topSitesSeen)
    }

    private func handleTrackingSectionImpression(for section: HomepageSection, with item: HomepageItem) {
        guard !alreadyTrackedSections.contains(section) else { return }
        alreadyTrackedSections.insert(section)
        sendItemActionWithTelemetryExtras(item: item, actionType: HomepageActionType.sectionSeen)
    }

    private func resetTrackedObjects() {
        alreadyTrackedSections.removeAll()
        alreadyTrackedTopSites.removeAll()
    }

    // MARK: - UIPopoverPresentationControllerDelegate - Context Hints (CFR)
    func popoverPresentationController(
        _ popoverPresentationController: UIPopoverPresentationController,
        willRepositionPopoverTo rect: UnsafeMutablePointer<CGRect>,
        in view: AutoreleasingUnsafeMutablePointer<UIView>
    ) {
        // Do not dismiss if the popover is a CFR when device is rotated
        guard !jumpBackInContextualHintViewController.isPresenting &&
                !syncTabContextualHintViewController.isPresenting else { return }
        popoverPresentationController.presentedViewController.dismiss(animated: false, completion: nil)
    }

    func presentationControllerShouldDismiss(_ presentationController: UIPresentationController) -> Bool {
        return true
    }

    private func prepareJumpBackInContextualHint(onView headerView: LabelButtonHeaderCell) {
        guard jumpBackInContextualHintViewController.shouldPresentHint(),
              dataSource?.snapshot().sectionIdentifiers.contains(.messageCard) == nil
        else { return }

        jumpBackInContextualHintViewController.configure(
            anchor: headerView.titleLabel,
            withArrowDirection: .down,
            andDelegate: self,
            presentedUsing: { [weak self] in
                guard let self else { return }
                self.presentContextualHint(with: self.jumpBackInContextualHintViewController)
            },
            overlayState: overlayManager)
    }

    private func prepareSyncedTabContextualHint(onCell cell: SyncedTabCell) {
        guard syncTabContextualHintViewController.shouldPresentHint() else {
            syncTabContextualHintViewController.unconfigure()
            return
        }

        syncTabContextualHintViewController.configure(
            anchor: cell.getContextualHintAnchor(),
            withArrowDirection: .down,
            andDelegate: self,
            presentedUsing: { [weak self] in
                guard let self else { return }
                self.presentContextualHint(with: self.syncTabContextualHintViewController)
            },
            overlayState: overlayManager)
    }

    private var canContextHintBePresented: Bool {
        return presentedViewController == nil && homepageState.telemetryState.isZeroSearch
    }

    @objc
    private func presentContextualHint(with contextualHintViewController: ContextualHintViewController) {
        guard canContextHintBePresented else { return }
        contextualHintViewController.isPresenting = true
        present(contextualHintViewController, animated: true, completion: nil)
        UIAccessibility.post(notification: .layoutChanged, argument: contextualHintViewController)
    }

    // MARK: UIAdaptivePresentationControllerDelegate
    /// Prevents popovers from becoming modals on iPhone
    func adaptivePresentationStyle(
        for controller: UIPresentationController,
        traitCollection: UITraitCollection
    ) -> UIModalPresentationStyle {
        .none
    }

    // MARK: - UIGestureRecognizerDelegate

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        // Ecosia: Tap-outside must not steal touches from the suggestions overlay — scrolling the
        // list was dismissing the overlay and leaving a stale omnibox. This was a separate
        // `UIGestureRecognizerDelegate` conformance in HomepageViewController+EcosiaSetup until
        // 155.1 added its own; the two are merged here because `collectionView` is private to this
        // file. See `isTouchOnOmniboxSessionChrome` in that extension.
        guard !isTouchOnOmniboxSessionChrome(touch) else { return false }

        /* Ecosia: Ecosia's homepage is cells edge to edge, so skipping cells meant no tap closed the keyboard
        guard gestureRecognizer.view === view,
              let collectionView else {
            return true
        }

        let location = touch.location(in: collectionView)
        return collectionView.indexPathForItem(at: location) == nil
         */
        return true
    }
}

/// Uses the window's horizontal safe area insets so the layout doesn't change while the homepage is
/// translated horizontally (FXIOS-17138).
private final class HomepageCollectionView: UICollectionView {
    override var safeAreaInsets: UIEdgeInsets {
        var insets = super.safeAreaInsets
        guard let window else { return insets }
        insets.left = window.safeAreaInsets.left
        insets.right = window.safeAreaInsets.right
        return insets
    }
}
