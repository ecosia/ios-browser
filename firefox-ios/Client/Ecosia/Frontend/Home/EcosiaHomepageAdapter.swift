// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Foundation
import Shared
import Ecosia

/// Adapter that bridges Firefox's new homepage architecture with Ecosia's custom NTP sections.
/// This minimizes changes to Firefox code by encapsulating all Ecosia-specific logic.
@MainActor
final class EcosiaHomepageAdapter {

    // MARK: - Properties

    private let profile: Profile
    private let windowUUID: WindowUUID
    private let tabManager: TabManager
    private var theme: Theme
    private let auth: EcosiaAuth

    // View Models for Ecosia sections
    private(set) var headerViewModel: NTPHeaderViewModel?
    private(set) var libraryViewModel: NTPLibraryCellViewModel?
    private(set) var impactViewModel: NTPImpactCellViewModel?
    private(set) var customizationViewModel: NTPCustomizationCellViewModel?
    let omniboxSheetState = NTPOmniboxSheetState()

    // Delegates
    weak var headerDelegate: NTPHeaderDelegate?
    weak var libraryDelegate: NTPLibraryDelegate?
    weak var impactDelegate: NTPImpactCellDelegate?
    weak var customizationDelegate: NTPCustomizationCellDelegate?

    // MARK: - Initialization

    init(profile: Profile,
         windowUUID: WindowUUID,
         tabManager: TabManager,
         theme: Theme,
         auth: EcosiaAuth) {
        self.profile = profile
        self.windowUUID = windowUUID
        self.tabManager = tabManager
        self.theme = theme
        self.auth = auth

        setupViewModels()
    }

    private func setupViewModels() {
        // Header
        headerViewModel = NTPHeaderViewModel(
            profile: profile,
            theme: theme,
            windowUUID: windowUUID,
            auth: auth,
            delegate: headerDelegate
        )

        // Library shortcuts
        libraryViewModel = NTPLibraryCellViewModel(
            delegate: libraryDelegate,
            theme: theme
        )

        // Climate impact
        impactViewModel = NTPImpactCellViewModel(theme: theme)
        impactViewModel?.delegate = impactDelegate

        // Customization
        customizationViewModel = NTPCustomizationCellViewModel(
            delegate: customizationDelegate,
            theme: theme
        )
    }

    // MARK: - Public Methods

    func updateTheme(_ theme: Theme) {
        self.theme = theme
        headerViewModel?.theme = theme
        libraryViewModel?.theme = theme
        impactViewModel?.theme = theme
        customizationViewModel?.theme = theme
    }

    func updateDelegates(
        header: NTPHeaderDelegate?,
        library: NTPLibraryDelegate?,
        impact: NTPImpactCellDelegate?,
        customization: NTPCustomizationCellDelegate?
    ) {
        self.headerDelegate = header
        self.libraryDelegate = library
        self.impactDelegate = impact
        self.customizationDelegate = customization

        headerViewModel?.delegate = header
        libraryViewModel?.delegate = library
        impactViewModel?.delegate = impact
        customizationViewModel?.delegate = customization
    }

    /// Returns the ordered list of Ecosia sections that should be displayed.
    /// Section order matches the Figma design: header → [library] → impact → [topSites inserted by snapshot] → news
    func getEcosiaSections() -> [HomepageSection] {
        var sections: [HomepageSection] = []

        if shouldShowHeader() {
            sections.append(.ecosiaHeader)
        }

        // Library shortcuts (Bookmarks, History, Reading List, Downloads) — hidden for now

        // Climate impact section (always present for the rotating title;
        // individual impact rows are hidden via NTPImpactCell when the toggle is off).
        sections.append(.ecosiaImpact)

        // Top sites are inserted by HomepageDiffableDataSource after topSitesInsertionAnchor

        // Customization button removed — pencil icon in header handles this

        return sections
    }

    /// The section after which top sites should be inserted.
    /// The impact section is always present (rotating title), so top sites follow it.
    var topSitesInsertionAnchor: HomepageSection {
        return .ecosiaImpact
    }

    /// Returns the items for a given Ecosia section
    func getItems(for section: HomepageSection) -> [HomepageItem] {
        switch section {
        case .ecosiaHeader:
            return [.ecosiaHeader]
        case .ecosiaLibrary:
            return [.ecosiaLibrary]
        case .ecosiaImpact:
            guard impactViewModel != nil else { return [] }
            return [.ecosiaImpact(sectionIndex: 0, showRows: User.shared.showClimateImpact)]
        case .ecosiaNTPCustomization:
            return [.ecosiaNTPCustomization]
        default:
            return []
        }
    }

    // MARK: - Section Visibility

    private func shouldShowHeader() -> Bool {
        return true
    }

    // MARK: - Lifecycle

    func viewWillAppear() {
        impactViewModel?.start()
    }

    func viewDidDisappear() {
        impactViewModel?.stop()
    }

    func refreshData(for traitCollection: UITraitCollection, size: CGSize) {
    }

    // MARK: - Ecosia: NTP Background

    /// Provides the wallpaper configuration for the NTP background
    func getNTPBackgroundConfiguration() -> WallpaperConfiguration {
        if let debugConfiguration = DebugWallpaperRotation.currentConfiguration() {
            return debugConfiguration
        }

        return Self.storedConfiguration(isTablet: UIDevice.current.userInterfaceIdiom == .pad)
    }

    /// Nonisolated so the impact tiles can read the stored images off the main thread.
    nonisolated static func storedConfiguration(isTablet: Bool) -> WallpaperConfiguration {
        let storageUtility = WallpaperStorageUtility()
        return configuration(for: WallpaperManager().currentWallpaper,
                             isTablet: isTablet,
                             storedImage: { try? storageUtility.fetchImageNamed($0) })
    }

    nonisolated static func configuration(for wallpaper: Wallpaper,
                                          isTablet: Bool,
                                          storedImage: (String) -> UIImage?) -> WallpaperConfiguration {
        if wallpaper.id == EcosiaSolidWallpaper.ID {
            return solidConfiguration
        }
        // Bundled wallpapers are found by manifest ID, so a stored Firefox `ecosia-default` shows as Forest under Forest's ID.
        if let bundled = Wallpaper.ecosiaBundled(withID: wallpaper.id) {
            return configuration(forBundled: bundled)
        }
        // Forest shows while downloaded images are missing, until the wallpaper manager downloads them again.
        guard let portraitImage = storedImage(wallpaper.portraitID) else {
            return configuration(forBundled: .ecosiaForest)
        }
        // Phones never use a landscape image; tablets fall back to portrait when the wallpaper has none.
        let landscapeImage = isTablet ? (storedImage(wallpaper.landscapeID) ?? portraitImage) : portraitImage
        return WallpaperConfiguration(
            id: wallpaper.id,
            landscapeImage: landscapeImage,
            portraitImage: portraitImage,
            textColor: wallpaper.textColor,
            cardColor: wallpaper.cardColor,
            logoTextColor: wallpaper.logoTextColor,
            hasImage: true
        )
    }

    /// Solid has no image, so the NTP shows its decorative background colour with the plain-background header and no fade.
    nonisolated static var solidConfiguration: WallpaperConfiguration {
        WallpaperConfiguration(id: EcosiaSolidWallpaper.ID, hasImage: false)
    }

    /// A wallpaper without a bundled image, or whose image fails to load, shows the plain background.
    nonisolated static func configuration(forBundled wallpaper: Wallpaper) -> WallpaperConfiguration {
        guard let assetName = wallpaper.bundledAssetName,
              let image = UIImage.ecosia(named: assetName) else {
            return WallpaperConfiguration(hasImage: false)
        }
        return WallpaperConfiguration(
            id: wallpaper.id,
            landscapeImage: image,
            portraitImage: image,
            textColor: wallpaper.textColor,
            cardColor: wallpaper.cardColor,
            logoTextColor: wallpaper.logoTextColor,
            hasImage: true
        )
    }
}

extension WallpaperConfiguration {
    /// Ecosia's backgrounds have one portrait and one landscape image, used on iPhone and iPad alike.
    init(id: String?,
         landscapeImage: UIImage?,
         portraitImage: UIImage?,
         textColor: UIColor?,
         cardColor: UIColor?,
         logoTextColor: UIColor?,
         hasImage: Bool) {
        self.init(id: id,
                  iPhonePortraitImage: portraitImage,
                  iPhoneLandscapeImage: landscapeImage,
                  iPadPortraitImage: portraitImage,
                  iPadLandscapeImage: landscapeImage,
                  textColor: textColor,
                  cardColor: cardColor,
                  logoTextColor: logoTextColor,
                  hasImage: hasImage)
    }

    /// The portrait image, which Ecosia sets for iPhone and iPad alike.
    var portraitImage: UIImage? { iPhonePortraitImage }

    /// The landscape image, which Ecosia sets for iPhone and iPad alike.
    var landscapeImage: UIImage? { iPhoneLandscapeImage }
}
