// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
import Auth0
@testable import Ecosia
// swiftlint:disable implicitly_unwrapped_optional

final class TokenSpendTrackerTests: XCTestCase {

    private final class Reports: @unchecked Sendable {
        var messages: [String] = []
    }

    private let suiteName = "TokenSpendTrackerTests"
    private var defaults: UserDefaults!
    private var reports: Reports!
    private let rejection = AuthenticationError(
        info: ["error": "invalid_grant", "error_description": "Unknown or invalid refresh token."],
        statusCode: 403
    )

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        reports = Reports()
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        reports = nil
        super.tearDown()
    }

    private func makeTracker(launchID: UUID = UUID()) -> TokenSpendTracker {
        let reports = reports!
        return TokenSpendTracker(defaults: defaults, launchID: launchID) { reports.messages.append($0) }
    }

    func testRejection_withoutInterruptedSpend_reportsOperationAndTrigger() {
        let tracker = makeTracker()
        let start = Date()

        tracker.end(tracker.begin("renew", trigger: "launch", now: start), error: nil, now: start)
        let spend = tracker.begin("renew", trigger: "fileUpload401", now: start.addingTimeInterval(7_200))
        tracker.end(spend, error: rejection, now: start.addingTimeInterval(7_200))

        XCTAssertEqual(reports.messages, [
            "Refresh token rejected op=renew trigger=fileUpload401 interruptedSpend=none lastSuccessfulSpend=<1d ago"
        ])
    }

    func testRejection_afterSpendInterruptedInEarlierLaunch_reportsIt() {
        let start = Date()
        _ = makeTracker().begin("ssoCredentials", trigger: "login-transfer", now: start)

        let relaunched = makeTracker()
        let spend = relaunched.begin("credentials", trigger: "launch", now: start.addingTimeInterval(120))
        relaunched.end(spend, error: rejection, now: start.addingTimeInterval(120))

        XCTAssertEqual(reports.messages, [
            "Refresh token rejected op=credentials trigger=launch " +
            "interruptedSpend=ssoCredentials(login-transfer) <5m ago lastSuccessfulSpend=unknown"
        ])
    }

    func testSuccess_afterInterruptedSpend_clearsIt() {
        _ = makeTracker().begin("renew", trigger: "debug")

        let relaunched = makeTracker()
        relaunched.end(relaunched.begin("renew"), error: nil)
        relaunched.end(relaunched.begin("renew"), error: rejection)

        XCTAssertEqual(reports.messages.count, 1)
        XCTAssertTrue(reports.messages[0].contains("interruptedSpend=none"))
    }

    func testSpendInFlightInSameLaunch_isNotReportedAsInterrupted() {
        let tracker = makeTracker()
        _ = tracker.begin("renew")

        tracker.end(tracker.begin("ssoCredentials"), error: rejection)

        XCTAssertTrue(reports.messages[0].contains("interruptedSpend=none"))
    }

    func testNonRejectionErrors_areNotReported() {
        let tracker = makeTracker()

        tracker.end(tracker.begin("renew"), error: URLError(.notConnectedToInternet))
        tracker.end(tracker.begin("renew"), error: CredentialsManagerError.noCredentials)

        XCTAssertTrue(reports.messages.isEmpty)
    }

    func testTrack_usesTaskLocalTrigger() async {
        let tracker = makeTracker()
        let rejection = rejection

        await TokenSpendTracker.$trigger.withValue("accountsVisit401") {
            _ = try? await tracker.track("renew") { () async throws -> Int in throw rejection }
        }

        XCTAssertTrue(reports.messages[0].contains("op=renew trigger=accountsVisit401"))
    }
}
