// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Client

import Common
import MenuKit
import XCTest

@MainActor
final class MainMenuViewControllerEcosiaTests: XCTestCase {
    // swiftlint:disable:next implicitly_unwrapped_optional
    private var profile: MockProfile!

    override func setUp() {
        super.setUp()
        DependencyHelperMock().bootstrapDependencies()
        profile = makeProfile()
    }

    override func tearDown() {
        profile.shutdown()
        profile = nil
        DependencyHelperMock().reset()
        super.tearDown()
    }

    func testHomepageMenu_whenNotDefaultBrowser_hidesFirefoxDefaultBrowserBanner() {
        let subject = MainMenuViewController(windowUUID: .XCTestDefaultUUID, profile: profile)
        subject.loadViewIfNeeded()

        subject.reloadTableView(with: [MenuSection(isHomepage: true, options: [])])

        XCTAssertFalse(subject.view.containsSubview(ofType: HeaderBanner.self))
    }
}

private extension UIView {
    func containsSubview<T: UIView>(ofType type: T.Type) -> Bool {
        subviews.contains { $0 is T || $0.containsSubview(ofType: type) }
    }
}
