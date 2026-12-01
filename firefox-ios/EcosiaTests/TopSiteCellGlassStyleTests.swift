// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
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

        let tintView = try XCTUnwrap(cell.viewWithTag(TopSiteCell.UX.ecosiaGlassTintTag))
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

        let tintView = try XCTUnwrap(cell.viewWithTag(TopSiteCell.UX.ecosiaGlassTintTag))
        let container = try XCTUnwrap(tintView.superview)
        let blurIndex = try XCTUnwrap(container.subviews.firstIndex { $0 is UIVisualEffectView })
        let tintIndex = try XCTUnwrap(container.subviews.firstIndex(of: tintView))
        let faviconIndex = try XCTUnwrap(container.subviews.firstIndex { $0 is FaviconImageView })
        XCTAssertLessThan(blurIndex, tintIndex)
        XCTAssertLessThan(tintIndex, faviconIndex)
    }

    private func makeTopSite() -> TopSiteConfiguration {
        TopSiteConfiguration(site: Site.createBasicSite(url: "https://www.ecosia.org", title: "Ecosia"))
    }
}
