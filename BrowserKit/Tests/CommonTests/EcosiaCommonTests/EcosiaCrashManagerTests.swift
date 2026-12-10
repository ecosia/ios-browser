// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Common

// DSN precedence and environment tag, see BrowserKitInformation.dsn/environmentName.
final class EcosiaCrashManagerTests: XCTestCase {
    private var sentryWrapper: MockSentryWrapper!

    override func setUp() {
        super.setUp()
        sentryWrapper = MockSentryWrapper()
        sentryWrapper.dsn = "https://wrapper@o0.ingest.sentry.io/1"
    }

    override func tearDown() {
        super.tearDown()
        sentryWrapper = nil
        setupAppInformation(buildChannel: .other)
    }

    func testSetup_appInfoDSNSet_prefersAppInfoDSNOverSentryWrapperDSN() {
        setupAppInformation(buildChannel: .other, dsn: "https://appinfo@o0.ingest.sentry.io/2")
        let subject = createSubject()
        subject.setup(sendCrashReports: true)

        XCTAssertEqual(sentryWrapper.savedOptions?.dsn, "https://appinfo@o0.ingest.sentry.io/2")
    }

    func testSetup_appInfoDSNNil_fallsBackToSentryWrapperDSN() {
        let subject = createSubject()
        subject.setup(sendCrashReports: true)

        XCTAssertEqual(sentryWrapper.savedOptions?.dsn, "https://wrapper@o0.ingest.sentry.io/1")
    }

    func testSetup_environmentNameSet_usesEnvironmentNameAsEnvironmentTag() {
        setupAppInformation(buildChannel: .other, environmentName: "staging")
        let subject = createSubject()
        subject.setup(sendCrashReports: true)

        XCTAssertEqual(sentryWrapper.savedOptions?.environment, "staging")
    }

    // MARK: - Helpers

    private func createSubject() -> DefaultCrashManager {
        return DefaultCrashManager(sentryWrapper: sentryWrapper,
                                   isSimulator: false,
                                   skipReleaseNameCheck: true)
    }

    private func setupAppInformation(buildChannel: AppBuildChannel,
                                     environmentName: String? = nil,
                                     dsn: String? = nil) {
        BrowserKitInformation.shared.configure(buildChannel: buildChannel,
                                               nightlyAppVersion: "",
                                               sharedContainerIdentifier: "",
                                               environmentName: environmentName,
                                               dsn: dsn)
    }
}
