// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Client
@testable import Ecosia

final class WallpaperManifestDebugAvailabilityTests: XCTestCase {

    private let utc = TimeZone(identifier: "UTC")!

    func test_debugAvailabilityFolders_showOnlyTheFoldersAvailableToday() throws {
        let date = WallpaperFixtures.date("2026-12-08", timeZone: utc)
        let manifest = try WallpaperFixtures.mockManifest.addingDebugAvailabilityFolders(around: date, timeZone: utc)

        let debugFolderIDs = WallpaperCatalog(manifest: manifest, date: date, timeZone: utc).items
            .map(\.id)
            .filter { $0.hasPrefix("debug_") }

        XCTAssertEqual(debugFolderIDs, ["debug_shown_today_only", "debug_shown_from_yesterday", "debug_shown_until_tomorrow"])
    }

    func test_debugAvailabilityFolders_countDaysInTheGivenTimeZone() throws {
        // Berlin's clocks go forward that night, so that day is 23 hours long there; adding 24 hours would skip a day.
        let berlin = try XCTUnwrap(TimeZone(identifier: "Europe/Berlin"))
        let date = WallpaperFixtures.date("2027-03-27", at: "23:30", timeZone: berlin)
        let manifest = try WallpaperFixtures.mockManifest.addingDebugAvailabilityFolders(around: date, timeZone: berlin)

        let untilTomorrow = manifest.items.first { $0.id == "debug_shown_until_tomorrow" }?.available?.until

        XCTAssertEqual(untilTomorrow, WallpaperDay(WallpaperFixtures.date("2027-03-28", timeZone: berlin), timeZone: berlin))
    }

    func test_debugAvailabilityFolders_reuseTheFirstImageUnderUniqueIDs() throws {
        let manifest = try WallpaperFixtures.mockManifest.addingDebugAvailabilityFolders(around: WallpaperFixtures.date(), timeZone: utc)
        let debugImages = manifest.items.filter { $0.id.hasPrefix("debug_") }.flatMap(\.images)

        XCTAssertEqual(Set(debugImages.map(\.id)).count, 5)
        XCTAssertTrue(debugImages.allSatisfy { $0.thumbnail == "ecosia-projects/africa/kenya/mobile/kenya_thumbnail.v1.webp" })
        XCTAssertTrue(debugImages.allSatisfy { $0.logoTextColor == 0xE8F5E9 })
    }
}
