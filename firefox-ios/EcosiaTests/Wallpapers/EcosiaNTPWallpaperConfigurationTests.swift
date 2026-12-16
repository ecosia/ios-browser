// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client

@MainActor
final class EcosiaNTPWallpaperConfigurationTests: XCTestCase {

    private let kenya = Wallpaper(id: "kenya", textColor: nil, cardColor: nil, logoTextColor: nil)
    private let portrait = UIImage()
    private let landscape = UIImage()

    func test_solid_hasNoImageSoTheNTPBackgroundColourShows() {
        let configuration = EcosiaHomepageAdapter.configuration(for: EcosiaSolidWallpaper.wallpaper,
                                                                isTablet: false,
                                                                storedImage: { _ in UIImage() })

        XCTAssertEqual(configuration.id, EcosiaSolidWallpaper.ID)
        XCTAssertNil(configuration.portraitImage)
        XCTAssertNil(configuration.landscapeImage)
        XCTAssertFalse(configuration.hasImage)
    }

    func test_downloadedWallpaperWithMissingImages_fallsBackToForest() {
        let configuration = EcosiaHomepageAdapter.configuration(for: kenya, isTablet: false, storedImage: { _ in nil })

        XCTAssertEqual(configuration.id, Wallpaper.ecosiaForest.id)
        XCTAssertNotNil(configuration.portraitImage)
        XCTAssertTrue(configuration.hasImage)
    }

    func test_bundledWallpaper_loadsItsImageFromTheEcosiaBundle() {
        let configuration = EcosiaHomepageAdapter.configuration(for: .ecosiaForest, isTablet: false, storedImage: { _ in nil })

        XCTAssertEqual(configuration.id, Wallpaper.ecosiaForest.id)
        XCTAssertNotNil(configuration.portraitImage)
        XCTAssertTrue(configuration.hasImage)
    }

    func test_storedEcosiaDefault_showsForestUnderForestsID() {
        let configuration = EcosiaHomepageAdapter.configuration(for: .ecosiaDefault, isTablet: false, storedImage: { _ in nil })

        XCTAssertEqual(configuration.id, Wallpaper.ecosiaForest.id)
        XCTAssertNotNil(configuration.portraitImage)
        XCTAssertTrue(configuration.hasImage)
    }

    func test_phone_showsThePortraitImageInLandscape() {
        let configuration = EcosiaHomepageAdapter.configuration(for: kenya, isTablet: false, storedImage: storedImage)

        XCTAssertIdentical(configuration.portraitImage, portrait)
        XCTAssertIdentical(configuration.landscapeImage, portrait)
    }

    func test_tablet_showsItsLandscapeImageInLandscape() {
        let configuration = EcosiaHomepageAdapter.configuration(for: kenya, isTablet: true, storedImage: storedImage)

        XCTAssertIdentical(configuration.portraitImage, portrait)
        XCTAssertIdentical(configuration.landscapeImage, landscape)
    }

    func test_tablet_withoutALandscapeImageShowsThePortraitImageInLandscape() {
        let configuration = EcosiaHomepageAdapter.configuration(for: kenya,
                                                                isTablet: true,
                                                                storedImage: { $0 == kenya.portraitID ? portrait : nil })

        XCTAssertIdentical(configuration.portraitImage, portrait)
        XCTAssertIdentical(configuration.landscapeImage, portrait)
    }

    private func storedImage(named name: String) -> UIImage? {
        switch name {
        case kenya.portraitID: return portrait
        case kenya.landscapeID: return landscape
        default: return nil
        }
    }
}
