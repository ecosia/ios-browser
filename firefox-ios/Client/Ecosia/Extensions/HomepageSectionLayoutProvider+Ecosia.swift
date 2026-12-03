// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import UIKit
import Common

extension HomepageSectionLayoutProvider {

    /// Creates layout for Ecosia-specific sections
    func createEcosiaLayoutSection(
        for section: HomepageSection,
        with environment: NSCollectionLayoutEnvironment
    ) -> NSCollectionLayoutSection? {
        let traitCollection = environment.traitCollection

        switch section {
        case .ecosiaHeader:
            return createEcosiaHeaderLayout(for: traitCollection)
        case .ecosiaLibrary:
            return createEcosiaLibraryLayout(for: traitCollection)
        case .ecosiaImpact:
            return createEcosiaImpactLayout(for: environment)
        case .ecosiaNTPCustomization:
            return createEcosiaNTPCustomizationLayout(for: traitCollection)
        case .topSites(_, let numberOfTilesPerRow):
            return createEcosiaTopSitesLayout(for: environment, numberOfTilesPerRow: numberOfTilesPerRow)
        default:
            return nil
        }
    }

    // MARK: - Individual Section Layouts

    private func createEcosiaHeaderLayout(for traitCollection: UITraitCollection) -> NSCollectionLayoutSection {
        // Dimensions from NTPHeaderViewModel
        let itemSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1),
            heightDimension: .estimated(64)
        )
        let item = NSCollectionLayoutItem(layoutSize: itemSize)
        let groupSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1),
            heightDimension: .estimated(64)
        )
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitem: item, count: 1)
        let section = NSCollectionLayoutSection(group: group)
        // NTPHeaderView owns all internal padding via SwiftUI modifiers; no additional insets needed here.
        section.contentInsets = .zero
        return section
    }

    private func createEcosiaLibraryLayout(for traitCollection: UITraitCollection) -> NSCollectionLayoutSection {
        let itemSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1.0),
            heightDimension: .fractionalHeight(1.0)
        )
        let item = NSCollectionLayoutItem(layoutSize: itemSize)
        let groupSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1.0),
            heightDimension: .estimated(100.0)
        )
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitem: item, count: 1)
        let section = NSCollectionLayoutSection(group: group)
        let insets = getEcosiaSectionInsets(traitCollection, topSpacing: 0, bottomSpacing: 8)
        section.contentInsets = insets
        return section
    }

    private func createEcosiaImpactLayout(for environment: NSCollectionLayoutEnvironment) -> NSCollectionLayoutSection {
        let traitCollection = environment.traitCollection

        /* Size the impact section to fill the remaining card height so TopSites is
           always pinned at the bottom. Subtract the fixed-height surrounding sections:
             • ecosiaHeader:  estimated 64 pt (matches createEcosiaHeaderLayout)
             • topSites row: fixed tile height + section top/bottom insets
           Also subtract the embedded NTP omnibox footprint (min height +
           a single `_1l` cushion above) so the TopSites grid clears the
           omnibox on every form factor instead of being covered by it. The
           cushion below the pill is supplied by its own bottom constraint,
           so we only reserve space for the pill itself plus a single gap
           above it — this gives the impact cell more room than reserving
           cushions on both sides.
         */
        let isTablet = Self.ecosiaIsTabletLayout(traitCollection)
        let topSitesSectionHeight = Self.ecosiaTopSitesSectionHeight(for: traitCollection)
        // The header is 72pt (16pt padding around a 40pt button); iPhone keeps its earlier 64pt estimate
        let headerSectionHeight: CGFloat = isTablet ? Self.ecosiaTabletHeaderHeight : 64
        /* On tablet the omnibox rests a fixed distance above the screen's bottom edge, which is also the
           collection view's bottom, and the top sites row's bottom inset is the gap above it. */
        let omniboxFootprint: CGFloat = isTablet
            ? NTPSearchBarView.minHeight + HomepageViewController.ntpTabletOmniboxBottomInset
            : NTPSearchBarView.minHeight + .ecosia.space._1l
        let fillHeight = environment.container.contentSize.height
            - headerSectionHeight
            - topSitesSectionHeight
            - omniboxFootprint
        // Fall back to content-size estimate so the cell is never shorter than its content.
        let impactHeight = max(304, fillHeight)

        // Ecosia: Use `.estimated` instead of `.absolute` so the cell can
        // self-size up to its intrinsic content height when the calculated
        // `fillHeight` is briefly wrong (e.g. during a SERP→NTP back
        // transition while the URL bar is still in the layout chain).
        // Without this the cell renders at the stale absolute size and the
        // impact rows look vertically compressed; with `.estimated`
        // autolayout takes over and the cell stays at the content's
        // intrinsic height regardless of the section's pre-computed value.
        let itemSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1),
            heightDimension: .estimated(impactHeight)
        )
        let item = NSCollectionLayoutItem(layoutSize: itemSize)
        let group = NSCollectionLayoutGroup.horizontal(
            layoutSize: itemSize,
            subitem: item,
            count: 1
        )
        let section = NSCollectionLayoutSection(group: group)
        /* Apply insets only on iPad (regular size class) to constrain the card to a readable width.
           On iPhone landscape the tiles go side-by-side and become too narrow if we apply
           window.bounds.width/4, so we skip the insets there and let the cell fill the width.
         */
        let insets = traitCollection.horizontalSizeClass == .regular
            ? getEcosiaSectionInsets(traitCollection, topSpacing: 0, bottomSpacing: 0)
            : NSDirectionalEdgeInsets.zero
        section.contentInsets = insets
        return section
    }

    private func createEcosiaNTPCustomizationLayout(for traitCollection: UITraitCollection) -> NSCollectionLayoutSection {
        let itemSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1),
            heightDimension: .estimated(NTPCustomizationCell.UX.buttonHeight)
        )
        let item = NSCollectionLayoutItem(layoutSize: itemSize)
        let groupSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1),
            heightDimension: .estimated(NTPCustomizationCell.UX.buttonHeight)
        )
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitem: item, count: 1)
        let section = NSCollectionLayoutSection(group: group)
        let insets = getEcosiaSectionInsets(traitCollection, topSpacing: 0, bottomSpacing: 32)
        section.contentInsets = insets
        return section
    }

    /// Shortcuts (top sites) layout — a single, horizontally centered row of fixed-size, label-less tiles.
    /// On iPhone the gap is chosen so a full row lines up with the omnibox edges; on wide iPad,
    /// where the omnibox is much wider, the gap is fixed instead.
    func createEcosiaTopSitesLayout(
        for environment: NSCollectionLayoutEnvironment,
        numberOfTilesPerRow: Int,
        numberOfItems: Int? = nil
    ) -> NSCollectionLayoutSection {
        let tileSize = TopSiteCell.UX.imageBackgroundSize
        let traitCollection = environment.traitCollection
        let containerWidth = environment.container.contentSize.width
        let tilesPerRow = max(1, numberOfTilesPerRow)
        let tilesInRow = max(1, min(numberOfItems ?? tilesPerRow, tilesPerRow))

        let isWideIPad = traitCollection.userInterfaceIdiom == .pad && traitCollection.horizontalSizeClass == .regular
        let spacing: CGFloat
        if isWideIPad {
            spacing = Self.ecosiaTopSitesWideSpacing
        } else if tilesPerRow > 1 {
            let omniboxInset = HomepageViewController.ntpSearchBarHorizontalInset(for: traitCollection)
            let omniboxWidth = containerWidth - 2 * omniboxInset
            spacing = max(0, (omniboxWidth - CGFloat(tilesPerRow) * tileSize.width) / CGFloat(tilesPerRow - 1))
        } else {
            spacing = 0
        }

        let rowWidth = CGFloat(tilesInRow) * tileSize.width + CGFloat(tilesInRow - 1) * spacing
        let edgeInset = max(0, (containerWidth - rowWidth) / 2)

        let item = NSCollectionLayoutItem(layoutSize: NSCollectionLayoutSize(
            widthDimension: .absolute(tileSize.width),
            heightDimension: .absolute(tileSize.height)
        ))
        let group = NSCollectionLayoutGroup.horizontal(
            layoutSize: NSCollectionLayoutSize(
                widthDimension: .absolute(rowWidth),
                heightDimension: .absolute(tileSize.height)
            ),
            subitems: Array(repeating: item, count: tilesInRow)
        )
        group.interItemSpacing = .fixed(spacing)
        let section = NSCollectionLayoutSection(group: group)
        /* TopSites row uses 16 pt (EcosiaSpacing._m) top so the row sits
           noticeably below the impact tiles above it, and 24 pt bottom
           (EcosiaSpacing._1l) so the gap to the omnibox stays balanced.
         */
        section.contentInsets = NSDirectionalEdgeInsets(
            top: Self.ecosiaTopSitesTopInset(for: traitCollection),
            leading: edgeInset,
            bottom: Self.ecosiaTopSitesBottomInset(for: traitCollection),
            trailing: edgeInset
        )
        // The omnibox is inset from the view edges, not the safe area
        section.contentInsetsReference = .none
        return section
    }

    /// The top sites row with its insets. The NTP wallpaper gradient starts at its top (MOB-5310).
    static var ecosiaTopSitesSectionHeight: CGFloat {
        TopSiteCell.UX.imageBackgroundSize.height + ecosiaTopSitesTopInset + ecosiaTopSitesBottomInset
    }

    static func ecosiaTopSitesSectionHeight(for traitCollection: UITraitCollection) -> CGFloat {
        TopSiteCell.UX.imageBackgroundSize.height
            + ecosiaTopSitesTopInset(for: traitCollection)
            + ecosiaTopSitesBottomInset(for: traitCollection)
    }

    static let ecosiaTopSitesTopInset: CGFloat = .ecosia.space._m
    private static let ecosiaTopSitesBottomInset: CGFloat = .ecosia.space._1l

    /// Tablet design: 8pt above the row, and a 20pt gap between the row and the omnibox.
    static func ecosiaTopSitesTopInset(for traitCollection: UITraitCollection) -> CGFloat {
        ecosiaIsTabletLayout(traitCollection) ? .ecosia.space._1s : ecosiaTopSitesTopInset
    }

    private static func ecosiaTopSitesBottomInset(for traitCollection: UITraitCollection) -> CGFloat {
        ecosiaIsTabletLayout(traitCollection) ? .ecosia.space._l : ecosiaTopSitesBottomInset
    }

    /// Regular-width iPad, which follows the tablet NTP design.
    static func ecosiaIsTabletLayout(_ traitCollection: UITraitCollection) -> Bool {
        traitCollection.userInterfaceIdiom == .pad && traitCollection.horizontalSizeClass == .regular
    }

    private static let ecosiaTabletHeaderHeight: CGFloat = 72
    /// Fixed gap between tiles on wide iPad, where aligning with the omnibox would spread them too far apart
    private static let ecosiaTopSitesWideSpacing: CGFloat = .ecosia.space._m

    // MARK: - Helper Methods

    private func getEcosiaSectionInsets(
        _ traitCollection: UITraitCollection,
        topSpacing: CGFloat = 0,
        bottomSpacing: CGFloat = 32
    ) -> NSDirectionalEdgeInsets {
        let minimumInsets: CGFloat = 16

        guard let window = UIApplication.shared.windows.first(where: { $0.isKeyWindow }) else {
            return NSDirectionalEdgeInsets(
                top: topSpacing,
                leading: minimumInsets,
                bottom: bottomSpacing,
                trailing: minimumInsets
            )
        }

        var horizontal: CGFloat = traitCollection.horizontalSizeClass == .regular ? 100 : 0
        let safeAreaInsets = window.safeAreaInsets.left
        horizontal += minimumInsets + safeAreaInsets

        let orientation: UIInterfaceOrientation = window.windowScene?.interfaceOrientation ?? .portrait

        /* Center layout in iPhone landscape or regular size class.
           Cap content width at 420pt so iPad landscape tiles don't stretch too far.
         */
        if traitCollection.horizontalSizeClass == .regular ||
           (orientation.isLandscape && traitCollection.userInterfaceIdiom == .phone) {
            let maxContentWidth: CGFloat = 420
            horizontal = max(window.bounds.width / 4, (window.bounds.width - maxContentWidth) / 2)
        }

        return NSDirectionalEdgeInsets(
            top: topSpacing,
            leading: horizontal,
            bottom: bottomSpacing,
            trailing: horizontal
        )
    }
}
