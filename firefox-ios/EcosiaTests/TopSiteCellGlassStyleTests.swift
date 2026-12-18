// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Ecosia
import SiteImageView
import Storage
import UIKit
import XCTest
@testable import Client

@MainActor
final class TopSiteCellGlassStyleTests: XCTestCase {

    // A zero-sized cell skips the blur view, the same as with Reduce Transparency enabled.
    func testGlassTint_withoutBlurView_staysBelowFavicon() throws {
        let cell = TopSiteCell(frame: .zero)
        cell.ecosiaGlassStyleEnabled = true

        cell.configure(makeTopSite(), position: 0, theme: LightTheme(), textColor: nil)

        let tintView = try XCTUnwrap(cell.viewWithTag(TopSiteCell.EcosiaUX.glassTintTag))
        let container = try XCTUnwrap(tintView.superview)
        XCTAssertFalse(container.subviews.contains { $0 is UIVisualEffectView })
        let tintIndex = try XCTUnwrap(container.subviews.firstIndex(of: tintView))
        let faviconIndex = try XCTUnwrap(container.subviews.firstIndex { $0 is FaviconImageView })
        XCTAssertLessThan(tintIndex, faviconIndex)
    }

    func testGlassTint_withBlurView_staysBetweenBlurAndFavicon() throws {
        try XCTSkipIf(UIAccessibility.isReduceTransparencyEnabled, "Needs the blur view")
        let cell = TopSiteCell(frame: CGRect(x: 0, y: 0, width: 80, height: 100))
        cell.ecosiaGlassStyleEnabled = true
        cell.configure(makeTopSite(), position: 0, theme: LightTheme(), textColor: nil)

        cell.layoutIfNeeded()

        let tintView = try XCTUnwrap(cell.viewWithTag(TopSiteCell.EcosiaUX.glassTintTag))
        let container = try XCTUnwrap(tintView.superview)
        let blurIndex = try XCTUnwrap(container.subviews.firstIndex { $0 is UIVisualEffectView })
        let tintIndex = try XCTUnwrap(container.subviews.firstIndex(of: tintView))
        let faviconIndex = try XCTUnwrap(container.subviews.firstIndex { $0 is FaviconImageView })
        XCTAssertLessThan(blurIndex, tintIndex)
        XCTAssertLessThan(tintIndex, faviconIndex)
    }

    // MARK: - Solid background

    func testSolidTile_lightTheme_isElevatedWithoutGlass() throws {
        let cell = makeCell(appearance: .themed, theme: LightTheme())

        try assertSolidTile(in: cell, theme: LightTheme())
    }

    func testSolidTile_darkTheme_isElevatedWithoutGlass() throws {
        let cell = makeCell(appearance: .themed, theme: DarkTheme())

        try assertSolidTile(in: cell, theme: DarkTheme())
    }

    func testGlassToSolid_removesBlurTintAndBorder() throws {
        let cell = makeCell(appearance: .wallpaper, theme: LightTheme())

        cell.ecosiaGlassAppearance = .themed
        cell.configure(makeTopSite(), position: 0, theme: LightTheme(), textColor: nil)
        cell.layoutIfNeeded()

        try assertSolidTile(in: cell, theme: LightTheme())
    }

    // MARK: - Tablet layout

    @available(iOS 17.0, *)
    func testTabletGlass_showsPlateBehindSmallerFavicon() throws {
        let cell = makeGlassCell(horizontalSizeClass: .regular)

        let plateView = try XCTUnwrap(cell.viewWithTag(TopSiteCell.EcosiaUX.tabletPlateTag))
        let container = try XCTUnwrap(plateView.superview)
        let favicon = try XCTUnwrap(container.subviews.first { $0 is FaviconImageView })

        let plateSize = TopSiteCell.EcosiaUX.tabletPlateSize
        let plateOrigin = (TopSiteCell.UX.imageBackgroundSize.width - plateSize) / 2
        XCTAssertEqual(plateView.frame, CGRect(x: plateOrigin, y: plateOrigin, width: plateSize, height: plateSize))
        XCTAssertEqual(favicon.frame.size, CGSize(width: TopSiteCell.EcosiaUX.tabletIconSize,
                                                  height: TopSiteCell.EcosiaUX.tabletIconSize))
        XCTAssertEqual(favicon.layer.cornerRadius, TopSiteCell.EcosiaUX.tabletIconCornerRadius)
        let plateIndex = try XCTUnwrap(container.subviews.firstIndex(of: plateView))
        let faviconIndex = try XCTUnwrap(container.subviews.firstIndex(of: favicon))
        XCTAssertLessThan(plateIndex, faviconIndex)
    }

    @available(iOS 17.0, *)
    func testCompactGlass_hasNoPlate() {
        let cell = makeGlassCell(horizontalSizeClass: .compact)

        XCTAssertNil(cell.viewWithTag(TopSiteCell.EcosiaUX.tabletPlateTag))
        XCTAssertEqual(faviconSize(in: cell), phoneFaviconSize)
    }

    @available(iOS 17.0, *)
    func testGlass_regularToCompact_removesPlateAndRestoresPhoneInset() {
        let cell = makeGlassCell(horizontalSizeClass: .regular)

        changeHorizontalSizeClass(of: cell, to: .compact)

        XCTAssertNil(cell.viewWithTag(TopSiteCell.EcosiaUX.tabletPlateTag))
        XCTAssertEqual(faviconSize(in: cell), phoneFaviconSize)
    }

    @available(iOS 17.0, *)
    func testGlass_compactToRegular_addsSinglePlateAndTabletInset() {
        let cell = makeGlassCell(horizontalSizeClass: .compact)

        changeHorizontalSizeClass(of: cell, to: .regular)
        // A second round trip must not stack plates
        changeHorizontalSizeClass(of: cell, to: .compact)
        changeHorizontalSizeClass(of: cell, to: .regular)

        let plates = cell.contentView.allSubviews.filter { $0.tag == TopSiteCell.EcosiaUX.tabletPlateTag }
        XCTAssertEqual(plates.count, 1)
        XCTAssertEqual(faviconSize(in: cell), CGSize(width: TopSiteCell.EcosiaUX.tabletIconSize,
                                                     height: TopSiteCell.EcosiaUX.tabletIconSize))
    }

    // MARK: - Helpers

    private func makeCell(appearance: NTPGlassAppearance, theme: Theme) -> TopSiteCell {
        let cell = TopSiteCell(frame: CGRect(origin: .zero, size: TopSiteCell.UX.imageBackgroundSize))
        cell.ecosiaGlassStyleEnabled = true
        cell.ecosiaGlassAppearance = appearance
        cell.configure(makeTopSite(), position: 0, theme: theme, textColor: nil)
        cell.layoutIfNeeded()
        return cell
    }

    private func assertSolidTile(
        in cell: TopSiteCell,
        theme: Theme,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let favicon = try XCTUnwrap(cell.contentView.allSubviews.first { $0 is FaviconImageView }, file: file, line: line)
        let tile = try XCTUnwrap(favicon.superview, file: file, line: line)
        XCTAssertFalse(tile.subviews.contains { $0 is UIVisualEffectView }, file: file, line: line)
        XCTAssertNil(cell.viewWithTag(TopSiteCell.EcosiaUX.glassTintTag), file: file, line: line)
        XCTAssertEqual(tile.layer.borderWidth, 0, file: file, line: line)
        XCTAssertEqual(tile.backgroundColor, theme.colors.ecosia.backgroundElevation1, file: file, line: line)
    }

    private var phoneFaviconSize: CGSize {
        let side = TopSiteCell.UX.imageBackgroundSize.width - 2 * TopSiteCell.EcosiaUX.glassIconInset
        return CGSize(width: side, height: side)
    }

    /// Glass cell with iPad idiom traits, so the tablet branch is reachable on the iPhone simulators CI uses
    @available(iOS 17.0, *)
    private func makeGlassCell(horizontalSizeClass: UIUserInterfaceSizeClass) -> TopSiteCell {
        // Glass tiles are label-less and pinned to the cell edges, so the cell is sized like the tile on the NTP
        let cell = TopSiteCell(frame: CGRect(origin: .zero, size: TopSiteCell.UX.imageBackgroundSize))
        cell.traitOverrides.userInterfaceIdiom = .pad
        cell.traitOverrides.horizontalSizeClass = horizontalSizeClass
        cell.updateTraitsIfNeeded()
        cell.ecosiaGlassStyleEnabled = true
        cell.configure(makeTopSite(), position: 0, theme: LightTheme(), textColor: nil)
        cell.layoutIfNeeded()
        return cell
    }

    @available(iOS 17.0, *)
    private func changeHorizontalSizeClass(of cell: TopSiteCell, to sizeClass: UIUserInterfaceSizeClass) {
        cell.traitOverrides.horizontalSizeClass = sizeClass
        cell.updateTraitsIfNeeded()
        cell.layoutIfNeeded()
    }

    private func faviconSize(in cell: TopSiteCell) -> CGSize? {
        cell.contentView.allSubviews.first { $0 is FaviconImageView }?.frame.size
    }

    private func makeTopSite() -> TopSiteConfiguration {
        TopSiteConfiguration(site: Site.createBasicSite(url: "https://www.ecosia.org", title: "Ecosia"))
    }
}

private extension UIView {
    var allSubviews: [UIView] {
        subviews + subviews.flatMap(\.allSubviews)
    }
}
