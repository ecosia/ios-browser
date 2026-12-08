// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
import Auth0
@testable import Ecosia

// Ecosia: @unchecked Sendable required alongside @MainActor in Swift 6 to allow
// XCTest lifecycle hooks (setUp/tearDown) to pass self across actor boundaries.
@MainActor
final class TokenSpendGuardTests: XCTestCase, @unchecked Sendable {

    private struct OtherError: Error {}

    func testRetriesAfterTransientNetworkErrorAndReturnsResult() async throws {
        var attempts = 0

        let result = try await TokenSpendGuard.run("test", retryDelaysNanoseconds: [0, 0]) {
            attempts += 1
            if attempts == 1 { throw URLError(.networkConnectionLost) }
            return "renewed"
        }

        XCTAssertEqual(result, "renewed")
        XCTAssertEqual(attempts, 2)
    }

    func testStopsRetryingAfterConfiguredAttempts() async {
        var attempts = 0

        do {
            _ = try await TokenSpendGuard.run("test", retryDelaysNanoseconds: [0, 0]) { () async throws -> String in
                attempts += 1
                throw URLError(.timedOut)
            }
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual((error as? URLError)?.code, .timedOut)
        }
        XCTAssertEqual(attempts, 3)
    }

    func testDoesNotRetryNonNetworkErrors() async {
        var attempts = 0

        do {
            _ = try await TokenSpendGuard.run("test", retryDelaysNanoseconds: [0, 0]) { () async throws -> String in
                attempts += 1
                throw OtherError()
            }
            XCTFail("Expected an error")
        } catch {
            XCTAssertTrue(error is OtherError)
        }
        XCTAssertEqual(attempts, 1)
    }

    func testIsTransientNetworkError() {
        XCTAssertTrue(TokenSpendGuard.isTransientNetworkError(URLError(.networkConnectionLost)))
        XCTAssertTrue(TokenSpendGuard.isTransientNetworkError(NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut)))
        XCTAssertFalse(TokenSpendGuard.isTransientNetworkError(URLError(.cancelled)))
        XCTAssertFalse(TokenSpendGuard.isTransientNetworkError(OtherError()))
    }

    func testIsTransientNetworkError_withNetworkErrorWrappedByAuth0() {
        // Same shape as the SDK's `AuthenticationError(cause:)` for a lost response
        let wrapped = AuthenticationError(info: ["code": "a0.sdk.internal_error.plain",
                                                 "description": "Unable to complete the operation.",
                                                 "cause": URLError(.networkConnectionLost)],
                                          statusCode: 0)
        let rejection = AuthenticationError(info: ["error": "invalid_grant"], statusCode: 403)

        XCTAssertTrue(TokenSpendGuard.isTransientNetworkError(wrapped))
        XCTAssertFalse(TokenSpendGuard.isTransientNetworkError(rejection))
    }

    func testRetryDelaysStayWithinRotationOverlapPeriod() {
        let totalSeconds = Double(TokenSpendGuard.retryDelaysNanoseconds.reduce(0, +)) / 1_000_000_000
        XCTAssertLessThan(totalSeconds, 10)
    }
}
