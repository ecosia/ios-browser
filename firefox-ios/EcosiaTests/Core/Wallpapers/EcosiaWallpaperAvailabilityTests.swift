// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

final class EcosiaWallpaperAvailabilityTests: XCTestCase {

    private let utc = TimeZone(identifier: "UTC")!
    /// UTC+14, the first zone to reach a new day.
    private let kiritimati = TimeZone(identifier: "Pacific/Kiritimati")!
    /// UTC-11, one of the last zones to reach a new day.
    private let pagoPago = TimeZone(identifier: "Pacific/Pago_Pago")!
    private let deviceTimeZone = NSTimeZone.default

    override func setUp() {
        super.setUp()
    }

    override func tearDown() {
        NSTimeZone.default = deviceTimeZone
        super.tearDown()
    }

    private func includes(_ availability: WallpaperAvailability, on day: String) -> Bool {
        availability.includes(WallpaperFixtures.date(day, timeZone: utc), timeZone: utc)
    }

    func test_fromAndUntil_areInclusive() {
        let availability = WallpaperAvailability(from: day("2026-12-01"), until: day("2026-12-31"))

        XCTAssertFalse(includes(availability, on: "2026-11-30"))
        XCTAssertTrue(includes(availability, on: "2026-12-01"))
        XCTAssertTrue(includes(availability, on: "2026-12-31"))
        XCTAssertFalse(includes(availability, on: "2027-01-01"))
    }

    func test_missingSide_hasNoLimit() {
        XCTAssertTrue(includes(WallpaperAvailability(from: day("2026-12-01")), on: "2099-01-01"))
        XCTAssertTrue(includes(WallpaperAvailability(until: day("2026-12-31")), on: "1999-01-01"))
        XCTAssertTrue(includes(WallpaperAvailability(), on: "2026-12-08"))
    }

    func test_fromAfterUntil_neverIncludesADay() {
        let availability = WallpaperAvailability(from: day("2026-12-31"), until: day("2026-12-01"))

        XCTAssertFalse(includes(availability, on: "2026-12-01"))
        XCTAssertFalse(includes(availability, on: "2026-12-15"))
        XCTAssertFalse(includes(availability, on: "2026-12-31"))
    }

    func test_usesTheDevicesLocalDate() {
        let tokyo = TimeZone(identifier: "Asia/Tokyo")!
        let availability = WallpaperAvailability(from: day("2026-12-09"))
        // 20:00 UTC on 8 December is already 9 December in Tokyo.
        let lateUTC = WallpaperFixtures.date("2026-12-08", timeZone: utc).addingTimeInterval(8 * 60 * 60)

        XCTAssertFalse(availability.includes(lateUTC, timeZone: utc))
        XCTAssertTrue(availability.includes(lateUTC, timeZone: tokyo))
    }

    func test_decode_failsOnAMalformedDate() {
        let json = Data(#"{"from": "01/12/2026"}"#.utf8)

        XCTAssertThrowsError(try JSONDecoder().decode(WallpaperAvailability.self, from: json))
    }

    func test_decode_failsWhenFromIsAfterUntil() {
        let json = Data(#"{"from": "2026-12-02", "until": "2026-12-01"}"#.utf8)

        XCTAssertThrowsError(try JSONDecoder().decode(WallpaperAvailability.self, from: json))
    }

    func test_decode_acceptsASingleDayRange() throws {
        let json = Data(#"{"from": "2026-12-08", "until": "2026-12-08"}"#.utf8)

        let availability = try JSONDecoder().decode(WallpaperAvailability.self, from: json)

        XCTAssertEqual(availability, WallpaperAvailability(from: day("2026-12-08"), until: day("2026-12-08")))
    }

    func test_includes_dayStartsAndEndsAtLocalMidnightInEveryTimeZone() {
        let availability = WallpaperAvailability(from: day("2026-12-08"), until: day("2026-12-08"))

        for timeZone in [utc, kiritimati, pagoPago] {
            func includes(_ day: String, at time: String) -> Bool {
                availability.includes(WallpaperFixtures.date(day, at: time, timeZone: timeZone), timeZone: timeZone)
            }
            XCTAssertFalse(includes("2026-12-07", at: "23:59"), timeZone.identifier)
            XCTAssertTrue(includes("2026-12-08", at: "00:00"), timeZone.identifier)
            XCTAssertTrue(includes("2026-12-08", at: "23:59"), timeZone.identifier)
            XCTAssertFalse(includes("2026-12-09", at: "00:00"), timeZone.identifier)
        }
    }

    func test_includes_sameInstantIsADifferentDayAcrossTimeZones() {
        let availability = WallpaperAvailability(from: day("2026-12-08"), until: day("2026-12-08"))
        // 10:30 UTC on 8 December is 00:30 on 9 December at UTC+14 and 23:30 on 7 December at UTC-11.
        let instant = WallpaperFixtures.date("2026-12-08", at: "10:30", timeZone: utc)

        XCTAssertTrue(availability.includes(instant, timeZone: utc))
        XCTAssertFalse(availability.includes(instant, timeZone: kiritimati))
        XCTAssertFalse(availability.includes(instant, timeZone: pagoPago))
    }

    func test_includes_daylightSavingDayIsOneDay() {
        let berlin = TimeZone(identifier: "Europe/Berlin")!
        // Clocks go forward at 02:00 on 28 March 2027, so the day is 23 hours long.
        let availability = WallpaperAvailability(from: day("2027-03-28"), until: day("2027-03-28"))

        XCTAssertTrue(availability.includes(WallpaperFixtures.date("2027-03-28", at: "00:00", timeZone: berlin), timeZone: berlin))
        XCTAssertTrue(availability.includes(WallpaperFixtures.date("2027-03-28", at: "23:59", timeZone: berlin), timeZone: berlin))
        XCTAssertFalse(availability.includes(WallpaperFixtures.date("2027-03-29", at: "00:00", timeZone: berlin), timeZone: berlin))
    }

    func test_day_parsesTheSameDayWhateverTheDeviceTimeZone() {
        for timeZone in [utc, kiritimati, pagoPago] {
            NSTimeZone.default = timeZone

            let parsed = day("2026-12-08")

            XCTAssertEqual([parsed.year, parsed.month, parsed.day], [2026, 12, 8], timeZone.identifier)
        }
    }

    func test_day_ofADateIsTheCalendarDayInTheGivenTimeZone() {
        // 23:30 UTC on 31 December is already New Year's Day at UTC+14, and still 31 December at UTC-11.
        let instant = WallpaperFixtures.date("2026-12-31", at: "23:30", timeZone: utc)

        XCTAssertEqual(WallpaperDay(instant, timeZone: utc), day("2026-12-31"))
        XCTAssertEqual(WallpaperDay(instant, timeZone: kiritimati), day("2027-01-01"))
        XCTAssertEqual(WallpaperDay(instant, timeZone: pagoPago), day("2026-12-31"))
    }

    func test_day_readsYearMonthAndDay() {
        let parsed = day("2028-02-29")

        XCTAssertEqual(parsed.year, 2028)
        XCTAssertEqual(parsed.month, 2)
        XCTAssertEqual(parsed.day, 29)
    }

    func test_day_parsesOnlyRealISOCalendarDates() {
        XCTAssertEqual(WallpaperDay("2026-12-08"), WallpaperDay(WallpaperFixtures.date("2026-12-08", timeZone: utc), timeZone: utc))
        XCTAssertNotNil(WallpaperDay("2028-02-29"))
        XCTAssertNotNil(WallpaperDay("2026-01-01"))
        XCTAssertNotNil(WallpaperDay("2026-12-31"))
        XCTAssertNil(WallpaperDay("2026-02-29"))
        XCTAssertNil(WallpaperDay("2026-02-30"))
        XCTAssertNil(WallpaperDay("2026-04-31"))
        XCTAssertNil(WallpaperDay("2026-13-01"))
        XCTAssertNil(WallpaperDay("2026-00-10"))
        XCTAssertNil(WallpaperDay("2026-12-00"))
        XCTAssertNil(WallpaperDay("2026-12-32"))
        XCTAssertNil(WallpaperDay("2026-12-8"))
        XCTAssertNil(WallpaperDay("26-12-08"))
        XCTAssertNil(WallpaperDay("01/12/2026"))
        XCTAssertNil(WallpaperDay("2026/12/08"))
        XCTAssertNil(WallpaperDay("2026-12-08T00:00:00Z"))
        XCTAssertNil(WallpaperDay(" 2026-12-08"))
        XCTAssertNil(WallpaperDay("2026-12-08 "))
        XCTAssertNil(WallpaperDay(""))
    }

    func test_day_ordersByYearThenMonthThenDay() {
        XCTAssertLessThan(day("2026-12-31"), day("2027-01-01"))
        XCTAssertLessThan(day("2026-09-30"), day("2026-10-01"))
        XCTAssertLessThan(day("2026-01-31"), day("2026-02-01"))
        XCTAssertLessThan(day("2026-02-09"), day("2026-02-10"))
        XCTAssertEqual(day("2026-12-08"), day("2026-12-08"))
        XCTAssertFalse(day("2026-12-08") < day("2026-12-08"))
    }

    private func day(_ string: String) -> WallpaperDay {
        WallpaperFixtures.day(string)
    }
}
