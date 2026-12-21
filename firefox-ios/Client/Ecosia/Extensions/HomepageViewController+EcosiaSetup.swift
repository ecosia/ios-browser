// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit
import SwiftUI
import Common
import Shared
import Ecosia
import Redux

extension HomepageViewController: @MainActor HomepageDataModelDelegate {

    func reloadView() {
        refreshEcosiaSnapshot()
    }

    /// Registers all Ecosia cell types on the collection view. Call from configureCollectionView so Ecosia cells (e.g. NTPHeader) are always available regardless of setup order.
    func registerEcosiaCells(on collectionView: UICollectionView) {
        var types: [ReusableCell.Type] = [
            NTPHeader.self,
            NTPLibraryCell.self,
            TopSiteCell.self,
            EmptyTopSiteCell.self,
            NTPImpactCell.self,
            NTPCustomizationCell.self
        ]

        types.forEach {
            collectionView.register($0, forCellWithReuseIdentifier: $0.cellIdentifier)
        }
    }

    // Ecosia: Embeds the AI-ready Omnibox pinned to the bottom of the NTP view.
    // Replaces the standard URL bar while the homepage is visible. Submission and
    // suggestions are wired through the browser's existing navigation pipeline.
    func setupNTPSearchBar(delegate: NTPSearchBarDelegate) {
        let theme = themeManager.getCurrentTheme(for: windowUUID)

        // Active-state scrim sits behind the pill. Added before the pill so
        // the pill naturally renders on top of it. Hidden by default — appears
        // only on focus.
        let backdrop = NTPSearchBarBackdropView()
        backdrop.translatesAutoresizingMaskIntoConstraints = false
        backdrop.applyTheme(theme: theme)
        view.addSubview(backdrop)

        let searchBar = NTPSearchBarView()
        searchBar.delegate = delegate
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(searchBar)

        NSLayoutConstraint.activate([
            backdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            // Anchor the scrim tightly to the pill: 12pt above so the fade
            // region sits just above the omnibox, and 40pt below so the
            // tail extends ~20pt past the keyboard's top edge (the pill
            // itself sits `focusedBottomOffset` = 12pt above the keyboard,
            // so `pill.bottom + 40 ≈ keyboard.top + 28`). That extra strip
            // is occluded by the keyboard window proper, but the rounded
            // corner area of the keyboard (transparent outside the corner
            // radius on iPhone 13+) reveals the backdrop behind it — without
            // this extra reach the corners read as a bare wallpaper notch
            // next to the keyboard.
            backdrop.bottomAnchor.constraint(equalTo: searchBar.bottomAnchor, constant: 40),
            backdrop.topAnchor.constraint(equalTo: searchBar.topAnchor, constant: -12)
        ])
        setNTPSearchBarBackdrop(backdrop)

        let bottomConstraint = searchBar.bottomAnchor.constraint(
            equalTo: view.safeAreaLayoutGuide.bottomAnchor,
            constant: -ntpSearchBarRestingBottomOffset()
        )
        let horizontalInset = Self.ntpSearchBarHorizontalInset(for: traitCollection)
        let leadingConstraint = searchBar.leadingAnchor.constraint(
            equalTo: view.leadingAnchor,
            constant: horizontalInset
        )
        let trailingConstraint = searchBar.trailingAnchor.constraint(
            equalTo: view.trailingAnchor,
            constant: -horizontalInset
        )
        // The pill self-sizes between min and max to accommodate multi-line
        // input — content inside drives the actual height.
        let minHeightConstraint = searchBar.heightAnchor.constraint(
            greaterThanOrEqualToConstant: NTPSearchBarView.minHeight
        )
        let maxHeightConstraint = searchBar.heightAnchor.constraint(
            lessThanOrEqualToConstant: NTPSearchBarView.maxHeight
        )
        NSLayoutConstraint.activate([
            leadingConstraint,
            trailingConstraint,
            bottomConstraint,
            minHeightConstraint,
            maxHeightConstraint
        ])

        searchBar.applyTheme(theme: theme)
        setNTPSearchBar(searchBar)
        setNTPSearchBarBottomConstraint(bottomConstraint)
        setNTPSearchBarLeadingConstraint(leadingConstraint)
        setNTPSearchBarTrailingConstraint(trailingConstraint)

        // Swipe-down on the NTP content drags the keyboard with it — when the
        // keyboard fully dismisses, the omnibox loses focus naturally.
        homepageCollectionView?.keyboardDismissMode = .interactive

        searchBar.onContentChange = { [weak self] _ in
            self?.ntpSearchBar?.delegate?.ntpSearchBarNeedsSuggestionsLayoutUpdate()
        }
        searchBar.onFocusChange = { [weak self] focused in
            self?.updateNTPSearchBarBackdropVisibility(focused: focused, animated: true)
            self?.updateNTPSearchBarHorizontalInset(focused: focused, animated: true)
        }

        installOmniboxTapOutsideDismiss()

        KeyboardHelper.defaultHelper.addDelegate(self)
    }

    private func installOmniboxTapOutsideDismiss() {
        let recognizer = UITapGestureRecognizer(target: self,
                                                action: #selector(handleTapOutsideOmnibox(_:)))
        recognizer.cancelsTouchesInView = false
        recognizer.delegate = self
        view.addGestureRecognizer(recognizer)
    }

    @objc private func handleTapOutsideOmnibox(_ gesture: UITapGestureRecognizer) {
        guard let bar = ntpSearchBar else { return }
        let location = gesture.location(in: view)
        guard !bar.frame.contains(location) else { return }
        if bar.isFirstResponder {
            _ = bar.resignFirstResponder()
        }
        // Always request the explicit overlay dismiss — `didCancel` no
        // longer hides the overlay (so keyboard drag-dismiss leaves the
        // list visible), and after a drag-dismiss the bar isn't first
        // responder so `resignFirstResponder` above is a no-op.
        bar.delegate?.ntpSearchBarRequestsOverlayDismiss()
    }

    /// Sets up the Ecosia homepage adapter and integrates it with the view controller
    func setupEcosiaAdapter(
        profile: Profile,
        tabManager: TabManager,
        auth: EcosiaAuth,
        browserViewController: BrowserViewController
    ) {
        let adapter = EcosiaHomepageAdapter(
            profile: profile,
            windowUUID: windowUUID,
            tabManager: tabManager,
            theme: themeManager.getCurrentTheme(for: windowUUID),
            auth: auth
        )

        // Set delegates
        adapter.updateDelegates(
            header: browserViewController,
            library: browserViewController,
            impact: browserViewController,
            customization: browserViewController
        )

        // Store adapter
        setEcosiaAdapter(adapter)

        installOmniboxSheetPresenterIfNeeded()

        // Ecosia: Add the embedded NTP search bar (Approach 1 spike)
        setupNTPSearchBar(delegate: browserViewController)

        // Register Ecosia cell types.
        var ecosiaCellTypes: [ReusableCell.Type] = [
            NTPHeader.self,
            NTPLibraryCell.self,
            TopSiteCell.self,
            EmptyTopSiteCell.self,
            NTPImpactCell.self,
            NTPCustomizationCell.self
        ]
        homepageCellTypesToRegister = ecosiaCellTypes
        onDataSourceConfigured = { [weak self] dataSource in
            dataSource.ecosiaAdapter = self?.ecosiaAdapter
        }
        dataSource?.ecosiaAdapter = adapter

        // Ecosia: Refresh the NTP snapshot when homepage prefs change (e.g. Climate
        // Impact toggle) so the *current* NTP reflects the change immediately — not
        // only new tabs whose viewWillAppear fires fresh.
        notificationCenter.addObserver(
            self,
            selector: #selector(homePanelPrefsDidChange),
            name: .HomePanelPrefsChanged,
            object: nil
        )
        notificationCenter.addObserver(
            self,
            selector: #selector(updateNTPUploadButtonVisibility),
            name: .SearchSettingsDidUpdateDefaultSearchEngine,
            object: nil
        )
        // Settings is a form sheet on iPhone, so the NTP stays in the hierarchy
        // and `viewWillAppear` does not run on dismiss. Refresh the + button
        // when search settings change (AI-free searching).
        notificationCenter.addObserver(
            self,
            selector: #selector(updateNTPUploadButtonVisibility),
            name: .searchSettingsChanged,
            object: nil
        )
        notificationCenter.addObserver(
            self,
            selector: #selector(handleChatThreadsOptOutDidChange),
            name: .EcosiaChatThreadsOptOutDidChange,
            object: nil
        )
    }

    @objc private func updateNTPUploadButtonVisibility() {
        ntpSearchBar?.updateUploadButtonVisibility()
    }

    @objc private func handleChatThreadsOptOutDidChange() {
        syncOmniboxChatThreadsOptOutFromAuth()
    }

    /// Re-reads chat-threads opt-out from Auth0 and updates the NTP control and drawer state.
    func syncOmniboxChatThreadsOptOutFromAuth() {
        ntpSearchBar?.refreshUploadControl()
        ecosiaAdapter?.omniboxSheetState.hasOptedOutOfChatThreads =
            EcosiaAuthenticationService.shared.hasOptedOutOfChatThreads
    }

    @objc private func homePanelPrefsDidChange(_ notification: Notification) {
        refreshEcosiaSnapshot(animated: true)
    }

    /// Called when view will appear to refresh Ecosia data
    func ecosiaViewWillAppear() {
        // Remove Firefox's default 24pt top content inset — the safe area already
        // positions the content correctly, and NTPHeaderView owns its own vertical padding.
        homepageCollectionView?.contentInset.top = 0
        homepageCollectionView?.scrollIndicatorInsets.top = 0
        updateEcosiaScrollability(for: view.bounds.size)
        // Ecosia: Force 1 row of shortcuts regardless of user preference — NTP shows
        // exactly 1 row × 4 tiles per the design spec.
        store.dispatch(TopSitesAction(
            numberOfRows: 1,
            windowUUID: windowUUID,
            actionType: TopSitesActionType.updatedNumberOfRows
        ))
        // Ecosia: Remove the navigation toolbar separator on NTP — the wallpaper itself
        // acts as a visual separator; the border is only needed on SERP.
        store.dispatch(ToolbarAction(
            displayNavBorder: false,
            windowUUID: windowUUID,
            actionType: ToolbarActionType.borderPositionChanged
        ))

        ntpSearchBar?.refreshUploadControl()

        ecosiaAdapter?.viewWillAppear()
        // Full-screen upload pickers (camera / Files) temporarily hide the NTP
        // without leaving it. `ecosiaViewDidDisappear` preserves the draft across
        // that modal; if text or attachments are still present here, keep them
        // (photos use a sheet and never hit the disappear path).
        if ntpSearchBar?.isFirstResponder == false, !ntpSearchBarHasPreservedDraft {
            resetNTPOmniboxSession()
        }
        ecosiaAdapter?.refreshData(
            for: traitCollection,
            size: view.bounds.size
        )

        // Ecosia: Force a layout invalidation so the impact section's
        // fill-height (computed from `environment.container.contentSize`)
        // is recomputed against the current container — without this, a
        // back-navigation from the SERP can leave the impact card sized
        // for the previous layout (URL bar still in the chain), making it
        // shrink and pulling TopSites up. Invalidating here, before the
        // snapshot updates, lets the recomputed sizes apply on the same
        // pass that data changes do. A second invalidation on the next
        // runloop catches the case where the URL bar is still animating
        // out at this point: the container is the wrong size during this
        // call, but correct by the time the next loop tick fires.
        homepageCollectionView?.collectionViewLayout.invalidateLayout()
        DispatchQueue.main.async { [weak self] in
            self?.homepageCollectionView?.collectionViewLayout.invalidateLayout()
        }

        // Ecosia: Force snapshot rebuild so changes to User-backed flags
        // (e.g. showClimateImpact, showTopSites) that live outside Redux
        // are picked up when returning from the settings screen.
        dataSource?.updateSnapshot(
            state: homepageState,
            jumpBackInDisplayConfig: getJumpBackInDisplayConfig()
        )

        focusNTPSearchIfNeeded()
    }

    /// The NTP isn't always in a window yet in `viewWillAppear`, e.g. when it's embedded for a new tab.
    func ecosiaViewDidAppear() {
        focusNTPSearchIfNeeded()
    }

    /// Enables scrolling in iPhone landscape (compact vertical size class) where the NTP
    /// content is taller than the available height; disables it otherwise so the card
    /// appears static in portrait and on iPad.
    func updateEcosiaScrollability(for size: CGSize) {
        let isPhoneLandscape = size.width > size.height && traitCollection.userInterfaceIdiom == .phone
        homepageCollectionView?.isScrollEnabled = isPhoneLandscape
    }

    /// Re-applies the omnibox horizontal inset after a focus change, rotation or
    /// size-class change (e.g. iPad split-screen resize).
    func updateNTPSearchBarHorizontalInset(focused: Bool? = nil, animated: Bool = false) {
        let focused = focused ?? ntpSearchBar?.isFirstResponder ?? false
        let inset = Self.ntpSearchBarHorizontalInset(for: traitCollection, focused: focused)
        guard ntpSearchBarLeadingConstraint?.constant != inset else { return }
        ntpSearchBarLeadingConstraint?.constant = inset
        ntpSearchBarTrailingConstraint?.constant = -inset
        guard animated else { return }
        // Matches the backdrop fade in `NTPSearchBarBackdropView.setVisible`.
        UIView.animate(withDuration: 0.2, delay: 0, options: [.curveEaseInOut]) {
            self.view.layoutIfNeeded()
        }
    }

    /// Shows the scrim behind the focused omnibox. The tablet design has none, so it stays hidden there.
    func updateNTPSearchBarBackdropVisibility(focused: Bool? = nil, animated: Bool = false) {
        let focused = focused ?? ntpSearchBar?.isFirstResponder ?? false
        let visible = focused && !HomepageSectionLayoutProvider.ecosiaIsTabletLayout(traitCollection)
        ntpSearchBarBackdrop?.setVisible(visible, animated: animated)
    }

    /// 80pt (`_7l`) of breathing room on iPad regular-width surfaces, matching the
    /// tablet NTP design; everything else (iPhone, iPad narrow split-screen) uses
    /// 16pt at rest and 12pt while focused.
    static func ntpSearchBarHorizontalInset(for traitCollection: UITraitCollection, focused: Bool = false) -> CGFloat {
        let isWideIPad = traitCollection.userInterfaceIdiom == .pad
            && traitCollection.horizontalSizeClass == .regular
        if isWideIPad { return .ecosia.space._7l }
        return focused ? .ecosia.space._s : .ecosia.space._m
    }

    /// Called from `viewDidLayoutSubviews`. The omnibox cushion is now baked
    /// into the impact section's fill height (see `createEcosiaImpactLayout`),
    /// so no contentInset tuning is required — clear any inset left over
    /// from previous frames so it doesn't compound with the layout.
    func updateNTPCollectionViewBottomInsetForOmnibox() {
        guard let collectionView = homepageCollectionView else { return }
        if collectionView.contentInset.bottom != 0 {
            collectionView.contentInset.bottom = 0
            collectionView.verticalScrollIndicatorInsets.bottom = 0
        }
    }

    /// Clears omnibox text and tears down suggestion chrome. The pill is shared
    /// across tabs — a query belongs on the SERP, not the next NTP. With
    /// swiping-tabs the homepage can stay in the hierarchy under a webview
    /// without `viewDidDisappear`, so this must run on leave and on re-show.
    /// `requestsOverlayDismiss` is intentional here (leaving the NTP); keyboard
    /// drag-dismiss on the list must not route through this path.
    func resetNTPOmniboxSession() {
        guard let bar = ntpSearchBar else { return }
        bar.text = ""
        if bar.isFirstResponder {
            _ = bar.resignFirstResponder()
        } else {
            bar.delegate?.ntpSearchBarDidCancel()
        }
        bar.delegate?.ntpSearchBarRequestsOverlayDismiss()
    }

    /// Called when view did disappear to clean up Ecosia resources
    func ecosiaViewDidDisappear() {
        // Camera / Files pickers are full-screen modals presented from BVC.
        // They trigger homepage `viewDidDisappear` without the user leaving the
        // NTP — keep the omnibox draft so typed text survives the round-trip
        // (PHPicker sheets typically skip this path entirely).
        if !isCoveredByPresentedModal {
            resetNTPOmniboxSession()
        }
        ecosiaAdapter?.viewDidDisappear()
    }

    /// True when an ancestor VC is currently presenting a modal over the NTP
    /// (e.g. `UIImagePickerController` / `UIDocumentPickerViewController`).
    private var isCoveredByPresentedModal: Bool {
        var controller: UIViewController? = self
        while let current = controller {
            if current.presentedViewController != nil {
                return true
            }
            controller = current.parent
        }
        return false
    }

    /// Draft left intact because a full-screen picker covered the NTP mid-edit.
    private var ntpSearchBarHasPreservedDraft: Bool {
        guard let bar = ntpSearchBar else { return false }
        return !bar.text.isEmpty || bar.hasAttachments
    }

    /// Updates theme for Ecosia sections
    func updateEcosiaTheme() {
        let theme = themeManager.getCurrentTheme(for: windowUUID)
        ecosiaAdapter?.updateTheme(theme)
        ntpSearchBar?.applyTheme(theme: theme)
        ntpSearchBarBackdrop?.applyTheme(theme: theme)
        reconfigureEcosiaNTPItems()
    }

    /// Refreshes the Ecosia snapshot so the UI updates
    func refreshEcosiaSnapshot(animated: Bool = false) {
        guard let dataSource else { return }
        dataSource.updateSnapshot(
            state: homepageState,
            jumpBackInDisplayConfig: getJumpBackInDisplayConfig(),
            animated: animated
        )
        homepageCollectionView?.collectionViewLayout.invalidateLayout()
    }

    /// Returns wallpaper state with Ecosia NTP background
    func getEcosiaNTPWallpaperState() -> WallpaperState? {
        guard let adapter = ecosiaAdapter else {
            return nil
        }
        let wallpaperConfig = adapter.getNTPBackgroundConfiguration()
        // The header glass depends on whether a wallpaper is behind it.
        let previousAppearance = adapter.headerViewModel?.glassAppearance
        adapter.headerViewModel?.updateGlassAppearance(hasWallpaper: wallpaperConfig.hasImage)
        if adapter.headerViewModel?.glassAppearance != previousAppearance {
            // The browser's status bar style follows the header glass.
            parent?.setNeedsStatusBarAppearanceUpdate()
            reconfigureEcosiaNTPItems()
        }
        let state = WallpaperState(windowUUID: windowUUID, wallpaperConfiguration: wallpaperConfig)
        return state
    }

    /// The glass appearance for the NTP sections, matching the header's.
    var ecosiaNTPGlassAppearance: NTPGlassAppearance {
        ecosiaAdapter?.headerViewModel?.glassAppearance ?? .wallpaper
    }

    func applyEcosiaNTPTileStyle(to topSiteCell: TopSiteCell) {
        topSiteCell.ecosiaGlassStyleEnabled = true
        topSiteCell.ecosiaGlassAppearance = ecosiaNTPGlassAppearance
    }

    /// The impact and top sites tiles take their glass appearance and theme when configured, so a change to either has to reconfigure them.
    private func reconfigureEcosiaNTPItems() {
        guard let dataSource else { return }
        var snapshot = dataSource.snapshot()
        snapshot.reconfigureItems(snapshot.itemIdentifiers)
        dataSource.apply(snapshot, animatingDifferences: false)
    }
}

// MARK: - UIGestureRecognizerDelegate
// Ecosia: Tap-outside must not steal touches from the suggestions overlay —
// scrolling the list was dismissing the overlay and leaving a stale omnibox.
extension HomepageViewController: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        !isTouchOnOmniboxSessionChrome(touch)
    }

    private func isTouchOnOmniboxSessionChrome(_ touch: UITouch) -> Bool {
        var responder: UIResponder? = touch.view
        while let current = responder {
            if current === ntpSearchBar || current === ntpSearchBarBackdrop {
                return true
            }
            if current is SearchViewController { return true }
            if current === self { break }
            responder = current.next
        }
        return false
    }
}

// MARK: - KeyboardHelperDelegate
// Ecosia: Keeps the omnibox glued just above the keyboard while editing.
extension HomepageViewController: KeyboardHelperDelegate {
    private static let restingBottomOffset: CGFloat = .ecosia.space._m
    /// Tablet design: the omnibox rests 48pt above the screen's bottom edge, whatever the home indicator takes.
    static let ntpTabletOmniboxBottomInset: CGFloat = .ecosia.space._4l

    /// The bottom fade only darkens an actual wallpaper image, and the tablet design has none.
    func ntpShowsWallpaperGradient(hasImage: Bool) -> Bool {
        hasImage && !HomepageSectionLayoutProvider.ecosiaIsTabletLayout(traitCollection)
    }

    /// How far the resting omnibox's bottom edge sits above the safe area.
    func ntpSearchBarRestingBottomOffset() -> CGFloat {
        guard HomepageSectionLayoutProvider.ecosiaIsTabletLayout(traitCollection) else { return Self.restingBottomOffset }
        return max(0, Self.ntpTabletOmniboxBottomInset - view.safeAreaInsets.bottom)
    }

    /// Called from `viewDidLayoutSubviews`: re-applies the resting omnibox position, which depends on the size class
    /// and the safe area (on iPhone it's always the 16pt it was created with, so this changes nothing there). Leaves
    /// the omnibox alone while it's being edited, as it may be docked above the keyboard (or just above the
    /// shortcut bar with a hardware keyboard).
    func updateNTPSearchBarRestingPosition() {
        let restingOffset = ntpSearchBarRestingBottomOffset()
        guard let bottomConstraint = ntpSearchBarBottomConstraint,
              ntpSearchBar?.isFirstResponder != true,
              bottomConstraint.constant != -restingOffset else { return }
        bottomConstraint.constant = -restingOffset
    }

    /// The NTP wallpaper gradient (MOB-5310) ends at the omnibox's resting bottom edge, measured from the
    /// safe area's bottom, and starts at the top of the top sites row above it. The row's bottom inset is
    /// the gap to the omnibox, so the two heights add up. Used until the row has been laid out, see
    /// `ntpGradientFadeHeight()`.
    static var ntpGradientFadeEndOffset: CGFloat { -restingBottomOffset }
    var ntpGradientFallbackFadeHeight: CGFloat {
        HomepageSectionLayoutProvider.ecosiaTopSitesSectionHeight(for: traitCollection) + NTPSearchBarView.minHeight
    }

    /// The fade's height from the top sites row's laid out top to the omnibox's resting bottom edge.
    /// The row's position depends on self-sized cells above it (header, impact) and on scrolling, so
    /// it's measured rather than derived from constants. Falls back to `ntpGradientFallbackFadeHeight`
    /// when there's no top sites row.
    func ntpGradientFadeHeight() -> CGFloat {
        guard let collectionView = homepageCollectionView,
              let sections = dataSource?.snapshot().sectionIdentifiers,
              let sectionIndex = sections.firstIndex(where: {
                  if case .topSites = $0 { return true }
                  return false
              }),
              collectionView.numberOfSections > sectionIndex,
              collectionView.numberOfItems(inSection: sectionIndex) > 0,
              let firstTile = collectionView.layoutAttributesForItem(at: IndexPath(item: 0, section: sectionIndex))
        else { return ntpGradientFallbackFadeHeight }

        let rowTop = firstTile.frame.minY - HomepageSectionLayoutProvider.ecosiaTopSitesTopInset(for: traitCollection)
        let rowTopInView = collectionView.convert(CGPoint(x: 0, y: rowTop), to: view).y
        let fadeEnd = view.safeAreaLayoutGuide.layoutFrame.maxY - ntpSearchBarRestingBottomOffset()
        let fadeHeight = fadeEnd - rowTopInView
        return fadeHeight > 0 ? fadeHeight : ntpGradientFallbackFadeHeight
    }
    private static let focusedBottomOffset: CGFloat = .ecosia.space._s

    public func keyboardHelper(
        _ keyboardHelper: KeyboardHelper,
        keyboardWillShowWithState state: KeyboardState
    ) {
        let keyboardHeight = state.intersectionHeightForView(view)
        guard keyboardHeight > 0, let bottomConstraint = ntpSearchBarBottomConstraint else { return }
        let safeAreaBottom = view.safeAreaInsets.bottom
        bottomConstraint.constant = -(keyboardHeight - safeAreaBottom + Self.focusedBottomOffset)
        UIView.animate(
            withDuration: state.animationDuration,
            delay: 0,
            options: UIView.AnimationOptions(rawValue: UInt(state.animationCurve.rawValue << 16))
        ) {
            self.view.layoutIfNeeded()
            self.ntpSearchBar?.delegate?.ntpSearchBarNeedsSuggestionsLayoutUpdate()
        }
    }

    public func keyboardHelper(
        _ keyboardHelper: KeyboardHelper,
        keyboardWillHideWithState state: KeyboardState
    ) {
        guard let bottomConstraint = ntpSearchBarBottomConstraint else { return }
        bottomConstraint.constant = -ntpSearchBarRestingBottomOffset()
        UIView.animate(
            withDuration: state.animationDuration,
            delay: 0,
            options: UIView.AnimationOptions(rawValue: UInt(state.animationCurve.rawValue << 16))
        ) {
            self.view.layoutIfNeeded()
            self.ntpSearchBar?.delegate?.ntpSearchBarNeedsSuggestionsLayoutUpdate()
        }
    }
}

// MARK: - Omnibox sheets

extension HomepageViewController {
    func installOmniboxSheetPresenterIfNeeded() {
        guard #available(iOS 16.0, *) else { return }
        guard omniboxSheetHostingController == nil,
              let adapter = ecosiaAdapter else { return }

        let presenter = NTPOmniboxSheetPresenter(
            sheetState: adapter.omniboxSheetState,
            windowUUID: windowUUID
        )
        let hosting = UIHostingController(rootView: presenter)
        hosting.view.backgroundColor = .clear
        hosting.view.isUserInteractionEnabled = false

        addChild(hosting)
        view.addSubview(hosting.view)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hosting.view.topAnchor.constraint(equalTo: view.topAnchor),
            hosting.view.leadingAnchor.constraint(equalTo: view.leadingAnchor)
        ])
        hosting.didMove(toParent: self)
        setOmniboxSheetHostingController(hosting)
    }

    func presentOmniboxUploadSheetIfNeeded() {
        installOmniboxSheetPresenterIfNeeded()
    }
}
