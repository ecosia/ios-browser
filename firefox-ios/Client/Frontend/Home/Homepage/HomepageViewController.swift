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
                                    UIPopoverPresentationControllerDelegate,
                                    UIAdaptivePresentationControllerDelegate,
                                    FeatureFlaggable,
                                    ContentContainable,
                                    Screenshotable,
                                    Themeable,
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

    private var currentTheme: Theme {
        themeManager.getCurrentTheme(for: windowUUID)
    }

    private var availableWidth: CGFloat {
        return view.frame.size.width
    }

    // MARK: - Private constants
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
            assertionFailure("AddressBarPanGestureHandler was not deallocated on the main thread. Observer was not removed")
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
        // Ecosia: Focus the omnibox once the NTP is in a window (NTP keyboard up experiment)
        ecosiaViewDidAppear()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopCFRsTimer()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        resetTrackedObjects()
        // Ecosia: Clean up Ecosia resources
        ecosiaViewDidDisappear()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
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
                    showiPadSetup: shouldUseiPadSetup(),
                    windowUUID: windowUUID,
                    actionType: HomepageActionType.initialize
                )
            )
        }

        let numberOfTilesPerRow = numberOfTilesPerRow(for: availableWidth)
        guard homepageState.topSitesState.numberOfTilesPerRow != numberOfTilesPerRow else { return }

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

    // called when the homepage is displayed to make sure it's scrolled to top
    func scrollToTop(animated: Bool = false) {
        collectionView?.setContentOffset(.zero, animated: animated)
        if let collectionView = collectionView {
            handleScroll(collectionView, isUserInteraction: false)
        }
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        handleScroll(scrollView, isUserInteraction: true)
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        lastContentOffsetY = scrollView.contentOffset.y
        handleToolbarStateOnScroll()
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        trackVisibleItemImpressions()
    }

    private func handleScroll(_ scrollView: UIScrollView, isUserInteraction: Bool) {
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
        let action = ToolbarAction(windowUUID: windowUUID, actionType: ToolbarActionType.cancelEditOnHomepage)
        store.dispatch(action)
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
        let action = ScreenAction(
            windowUUID: windowUUID,
            actionType: ScreenActionType.showScreen,
            screen: .homepage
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
            dataSource?.updateSnapshot(
                state: state,
                jumpBackInDisplayConfig: getJumpBackInDisplayConfig()
            )
        }

        // FXIOS-11523 - Trigger impression when user opens homepage view new tab + scroll to top
        if state.shouldTriggerImpression {
            scrollToTop()
            resetTrackedObjects()
            trackVisibleItemImpressions()
        }
        self.homepageState = state
    }

    func unsubscribeFromRedux() {
        let action = ScreenAction(
            windowUUID: windowUUID,
            actionType: ScreenActionType.closeScreen,
            screen: .homepage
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
        // Ecosia: Update theme for Ecosia sections
        updateEcosiaTheme()
        // Ecosia: Bottom gradient fades into the toolbar colour
        wallpaperGradientView.applyTheme(theme: theme)
    }

    // MARK: - Layout

    func configureWallpaperView() {
        view.addSubview(wallpaperView)

        /* Ecosia: Wallpaper as a card that ends cleanly above the URL bar.
        // Constraint so wallpaper appears under the status bar
        let wallpaperTopConstant: CGFloat = UIWindow.keyWindow?.safeAreaInsets.top ?? statusBarFrame?.height ?? 0

        NSLayoutConstraint.activate([
            wallpaperView.topAnchor.constraint(equalTo: view.topAnchor, constant: -wallpaperTopConstant),
            wallpaperView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            wallpaperView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            wallpaperView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        */
        // Ecosia: Full-bleed wallpaper laid out by frame; `extendEcosiaWallpaperToWindow` stretches it to the screen edges.
        // No autoresizing mask, so the frame never feeds back into the size of `view` through Auto Layout.
        wallpaperView.translatesAutoresizingMaskIntoConstraints = true
        wallpaperView.autoresizingMask = []

        view.sendSubviewToBack(wallpaperView)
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
            cellType: LabelButtonHeaderView.self
        )

        // Ecosia: Register supplementary views for Ecosia sections
        collectionView.registerSupplementary(
            of: UICollectionView.elementKindSectionFooter,
            cellType: NTPImpactDividerFooter.self
        )

        collectionView.keyboardDismissMode = .onDrag
        collectionView.addGestureRecognizer(longPressRecognizer)
        collectionView.showsVerticalScrollIndicator = false
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        collectionView.backgroundColor = .clear
        collectionView.accessibilityIdentifier = a11y.collectionView
        collectionView.delegate = self
        /* Ecosia: Collection view sits inside the wallpaper card; inner spacing is owned by
         section layouts rather than a global top content inset.
        // Per design requirement, set spacing on top. We may want to revisit this spacing when implement liquid glass.
        collectionView.contentInset = UIEdgeInsets(
            top: HomepageSectionLayoutProvider.UX.topSpacing,
            left: 0,
            bottom: 0,
            right: 0
        )
        collectionView.scrollIndicatorInsets = collectionView.contentInset
        */
        collectionView.contentInset = .zero
        self.collectionView = collectionView

        /* Ecosia: Parenting is handled by setupLayout, which places the collection view
         inside wallpaperView so it scrolls within the card's clipped, rounded bounds.
        view.addSubview(collectionView)
        */
    }

    private func createLayout() -> UICollectionViewCompositionalLayout {
        let sectionProvider = HomepageSectionLayoutProvider(windowUUID: windowUUID)
        let layout = UICollectionViewCompositionalLayout { [weak self] (sectionIndex, environment)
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
            if case .topSites(_, let numberOfTilesPerRow) = section,
               let numberOfItems = self?.dataSource?.snapshot().numberOfItems(inSection: section) {
                return sectionProvider.createEcosiaTopSitesLayout(
                    for: environment,
                    numberOfTilesPerRow: numberOfTilesPerRow,
                    numberOfItems: numberOfItems
                )
            }

            return sectionProvider.createLayoutSection(
                for: section,
                with: environment
            )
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

    private func configureCell(
        for item: HomepageDiffableDataSource.HomeItem,
        at indexPath: IndexPath
    ) -> UICollectionViewCell {
        switch item {
        case .privacyNotice:
            guard let privacyNoticeCell = collectionView?.dequeueReusableCell(
                cellType: PrivacyNoticeCell.self,
                for: indexPath
            ) else {
                return UICollectionViewCell()
            }

            configurePrivacyNoticeCell(cell: privacyNoticeCell)

            return privacyNoticeCell
        case .messageCard(let config):
            guard let messageCardCell = collectionView?.dequeueReusableCell(
                cellType: HomepageMessageCardCell.self,
                for: indexPath
            ) else {
                return UICollectionViewCell()
            }

            messageCardCell.configure(with: config, windowUUID: windowUUID, theme: currentTheme)
            return messageCardCell
        case .topSite(let site, let textColor):
            let cellType: ReusableCell.Type = TopSiteCell.self

            guard let topSiteCell = collectionView?.dequeueReusableCell(cellType: cellType, for: indexPath) else {
                return UICollectionViewCell()
            }

            if let topSiteCell = topSiteCell as? TopSiteCell {
                // Ecosia: Set the NTP tile style before configure() so adjustBlur runs with it.
                applyEcosiaNTPTileStyle(to: topSiteCell)
                topSiteCell.configure(site, position: indexPath.row, theme: currentTheme, textColor: textColor)
                return topSiteCell
            }

            return UICollectionViewCell()

        case .topSiteEmpty:
            guard let emptyCell = collectionView?.dequeueReusableCell(cellType: EmptyTopSiteCell.self, for: indexPath) else {
                return UICollectionViewCell()
            }

            emptyCell.applyTheme(theme: currentTheme)
            return emptyCell

        case .searchBar:
            guard let searchBar = collectionView?.dequeueReusableCell(
                cellType: SearchBarCell.self,
                for: indexPath
            ) else {
                return UICollectionViewCell()
            }
            searchBar.applyTheme(theme: currentTheme)
            return searchBar

        case .jumpBackIn(let tab):
            let isStoriesRedesignV2Enabled = featureFlags.isFeatureEnabled(.homepageStoriesRedesignV2, checking: .buildOnly)
            let cellType: (UICollectionViewCell & JumpBackInCellProtocol).Type =
                isStoriesRedesignV2Enabled ? JumpBackInCell.self : LegacyJumpBackInCell.self

            guard let cell = collectionView?.dequeueReusableCell(cellType: cellType, for: indexPath) else {
                return UICollectionViewCell()
            }

            cell.configure(config: tab, theme: currentTheme)
            return cell

        case .jumpBackInSyncedTab(let config):
            guard let syncedTabCell = collectionView?.dequeueReusableCell(
                cellType: SyncedTabCell.self,
                for: indexPath
            ) else {
                return UICollectionViewCell()
            }
            syncedTabCell.configure(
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
            prepareSyncedTabContextualHint(onCell: syncedTabCell)
            return syncedTabCell

        case .bookmark(let item):
            let isStoriesRedesignV2Enabled = featureFlags.isFeatureEnabled(.homepageStoriesRedesignV2, checking: .buildOnly)
            let cellType: (UICollectionViewCell & BookmarksCellProtocol).Type =
                isStoriesRedesignV2Enabled ? BookmarksCell.self : LegacyBookmarksCell.self

            guard let cell = collectionView?.dequeueReusableCell(cellType: cellType, for: indexPath) else {
                return UICollectionViewCell()
            }

            cell.configure(config: item, theme: currentTheme)
            return cell

        case .merino(let story):
            let cellType: ReusableCell.Type = isAnyStoriesRedesignEnabled ? StoryCell.self : MerinoStandardCell.self

            guard let storyCell = collectionView?.dequeueReusableCell(cellType: cellType, for: indexPath) else {
                return UICollectionViewCell()
            }

            if let storyCell = storyCell as? StoryCell {
                let position = indexPath.item + 1
                let currentSection = dataSource?.snapshot().sectionIdentifiers[indexPath.section] ?? .pocket(.clear)
                let totalCount = dataSource?.snapshot().numberOfItems(inSection: currentSection)
                storyCell.configure(story: story, theme: currentTheme, position: position, totalCount: totalCount)
                return storyCell
            } else if let legacyPocketCell = storyCell as? MerinoStandardCell {
                legacyPocketCell.configure(story: story, theme: currentTheme)
                return legacyPocketCell
            }

            return UICollectionViewCell()

        case .customizeHomepage:
            guard let customizeHomeCell = collectionView?.dequeueReusableCell(
                cellType: CustomizeHomepageSectionCell.self,
                for: indexPath
            ) else {
                return UICollectionViewCell()
            }

            customizeHomeCell.configure(onTapAction: { [weak self] _ in
                self?.navigateToHomepageSettings()
            }, theme: currentTheme)

            return customizeHomeCell

        case .spacer:
            guard let spacerCell = collectionView?.dequeueReusableCell(
                cellType: HomepageSpacerCell.self,
                for: indexPath
            ) else {
                return UICollectionViewCell()
            }

            return spacerCell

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
            guard let sectionHeaderView = collectionView.dequeueSupplementary(
                of: kind,
                cellType: LabelButtonHeaderView.self,
                for: indexPath)
            else { return UICollectionReusableView() }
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

    private func configureSectionHeader(
        for section: HomepageSection,
        with sectionLabelCell: LabelButtonHeaderView
    ) -> LabelButtonHeaderView? {
        switch section {
        case .topSites(let textColor, _):
            sectionLabelCell.configure(
                state: homepageState.topSitesState.sectionHeaderState,
                moreButtonAction: { [weak self] _ in
                    self?.navigateToShortcutsLibrary()
                },
                textColor: textColor,
                theme: currentTheme
            )
            return sectionLabelCell
        case .jumpBackIn(let textColor, _):
            sectionLabelCell.configure(
                state: homepageState.jumpBackInState.sectionHeaderState,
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
                state: homepageState.bookmarkState.sectionHeaderState,
                moreButtonAction: { [weak self] _ in
                    self?.navigateToBookmarksPanel()
                },
                textColor: textColor,
                theme: currentTheme
            )
            return sectionLabelCell
        case .pocket(let textColor):
            sectionLabelCell.configure(
                state: homepageState.merinoState.sectionHeaderState,
                moreButtonAction: { [weak self] _ in
                    self?.navigateToStoriesFeed()
                },
                textColor: textColor,
                theme: currentTheme
            )
            return sectionLabelCell
        default:
            return nil
        }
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
            // Draw the wallpaper separately, so the potential safe area coordinates is filled with the
            // wallpaper
            /* Ecosia: The wallpaper is now an inset card (child of `view`) rather than a full-bleed
               background, so a single drawHierarchy pass captures both the wallpaper card and the
               collection content in their correct positions. Drawing the wallpaper separately at
               (0,0) full-size caused a mirrored/stretched wallpaper artifact behind the offset content.
            wallpaperView.drawHierarchy(
                in: CGRect(
                    x: 0,
                    y: 0,
                    width: bounds.width,
                    height: bounds.height
                ),
                afterScreenUpdates: false
            )

            view.drawHierarchy(
                in: CGRect(
                    x: bounds.origin.x,
                    y: -bounds.origin.y,
                    width: bounds.width,
                    height: collectionView?.frame.height ?? 0.0
                ),
                afterScreenUpdates: false
            )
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
        store.dispatch(
            HomepageAction(
                showiPadSetup: shouldUseiPadSetup(),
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
        if isShownContent, ToolbarHelper().shouldShowTopTabs(for: traitCollection) {
            frame = CGRect(x: frame.minX, y: view.bounds.minY, width: frame.width, height: frame.maxY - view.bounds.minY)
        }
        if wallpaperView.frame != frame { wallpaperView.frame = frame }
    }

    // MARK: Tap Gesture Recognizer
    private func addTapGestureRecognizerToDismissKeyboard() {
        // We want any interaction with the homepage to dismiss the keyboard, including taps
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
    }

    @objc
    private func dismissKeyboard() {
        let action = ToolbarAction(windowUUID: windowUUID, actionType: ToolbarActionType.cancelEdit)
        store.dispatch(action)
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
        // Ecosia: Top sites use native UIContextMenuConfiguration; PhotonActionSheet is skipped for this section.
        if case .topSites = section { return }

        if section.canHandleLongPress {
            navigateToContextMenu(for: item, sourceView: sourceView)
        }
    }

    /// Ecosia: Internal so Ecosia cell configuration extension can open homepage settings.
    func navigateToHomepageSettings() {
        store.dispatch(
            NavigationBrowserAction(
                navigationDestination: NavigationDestination(.settings(.homePage)),
                windowUUID: self.windowUUID,
                actionType: NavigationBrowserActionType.tapOnCustomizeHomepageButton
            )
        )
    }

    private func navigateToPocketLearnMore() {
        store.dispatch(
            NavigationBrowserAction(
                navigationDestination: NavigationDestination(
                    .link,
                    url: homepageState.merinoState.footerURL,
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

    private func navigateToStoriesFeed() {
        store.dispatch(
            NavigationBrowserAction(
                navigationDestination: NavigationDestination(.storiesFeed),
                windowUUID: windowUUID,
                actionType: NavigationBrowserActionType.tapOnAllStoriesButton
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
        let config = OpenPocketTelemetryConfig(isZeroSearch: homepageState.isZeroSearch, position: index)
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
            isZeroSearch: homepageState.isZeroSearch,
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

    private func dispatchPrivacyNoticeLinkTapped(url: URL) {
        store.dispatch(
            NavigationBrowserAction(
                navigationDestination: NavigationDestination(.privacyNoticeLink(url)),
                windowUUID: windowUUID,
                actionType: NavigationBrowserActionType.tapOnPrivacyNoticeLink
            )
        )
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
        case .merino(let state):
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
        dispatchDidSelectCardItemAction(with: item)
        switch item {
        case .topSite(let config, _):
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
            dispatchNavigationBrowserAction(
                with: NavigationDestination(.homepageZeroSearch),
                actionType: NavigationBrowserActionType.tapOnHomepageSearchBar
            )
        case .jumpBackIn(let config):
            store.dispatch(
                JumpBackInAction(
                    tab: config.tab,
                    windowUUID: self.windowUUID,
                    actionType: JumpBackInActionType.tapOnCell
                )
            )
        case .bookmark(let config):
            let destination = NavigationDestination(
                .link,
                url: URIFixup.getURL(config.site.url),
                isGoogleTopSite: false,
                visitType: .bookmark
            )
            dispatchNavigationBrowserAction(with: destination, actionType: NavigationBrowserActionType.tapOnCell)
        case .merino(let story):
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

    private func prepareJumpBackInContextualHint(onView headerView: LabelButtonHeaderView) {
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
        return presentedViewController == nil && homepageState.isZeroSearch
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
}
