// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Redux
import XCTest
import Common
import ToolbarKit
@testable import Client

@MainActor
final class EcosiaAddressToolbarContainerLensTests: XCTestCase {
    private let windowUUID: WindowUUID = .XCTestDefaultUUID
    private let url = URL(string: "https://example.com")

    override func setUp() async throws {
        try await super.setUp()
        DependencyHelperMock().bootstrapDependencies(injectedTabManager: MockTabManager())
    }

    override func tearDown() async throws {
        DependencyHelperMock().reset()
        try await super.tearDown()
    }

    // No navigation toolbar border on the NTP, where the wallpaper separates it (MOB-5372)
    func testInit_topPosition_onHomepage_hidesNavBorder() {
        let homepage = createSubject(url: nil)
        let webPage = createSubject(url: url)

        XCTAssertFalse(homepage.displayNavBorder)
        XCTAssertTrue(webPage.displayNavBorder)
    }

    // MARK: - Helpers

    private func createSubject(url: URL?) -> AddressToolbarContainerLens {
        let addressToolbar = AddressBarState(windowUUID: windowUUID).copy(url: url)
        let toolbarState = ToolbarState(windowUUID: windowUUID)
            .copy(toolbarPosition: .top)
            .copy(addressToolbar: addressToolbar)
        let appState = AppState(presentedComponents: PresentedComponentsState(components: [
            .toolbar(toolbarState),
            .browserViewController(BrowserViewControllerState(windowUUID: windowUUID))
        ]))
        return AddressToolbarContainerLens(appState: appState, uuid: windowUUID)
    }
}
