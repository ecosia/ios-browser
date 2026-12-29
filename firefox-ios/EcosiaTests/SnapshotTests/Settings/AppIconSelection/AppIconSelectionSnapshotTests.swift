// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import SnapshotTesting
import SwiftUI
import XCTest
import Common
@testable import Client

/// Snapshots the Ecosia app icons in Settings › App Icon, in light and dark.
/// The simulator has no alternate icon set, so the selection screen shows the default icon as selected.
final class AppIconSelectionSnapshotTests: SnapshotBaseTests {

    private static let EnglishOnly = [Locale(identifier: "en")]

    /// Kept for the test case's lifetime: freeing a hosted list after the helper's window is gone crashes the next test.
    private var hostingControllers: [UIViewController] = []

    override func tearDown() {
        // Release the hosted views and let their last updates run while the theme manager is still registered;
        // the base class resets the container, and a later update would crash resolving it.
        // XCTest calls tearDown on the main thread.
        MainActor.assumeIsolated {
            hostingControllers.removeAll()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        super.tearDown()
    }

    func testAppIconSelectionView() {
        SnapshotTestHelper.assertSnapshot(
            initializingWith: {
                self.makeHostingController(AppIconSelectionView(windowUUID: .snapshotTestDefaultUUID))
            },
            locales: Self.EnglishOnly,
            drawsViewHierarchy: true
        )
    }

    /// One snapshot per icon, so a changed or missing asset shows up under that icon's name.
    func testAppIcon_selected() {
        for appIcon in AppIcon.allCases {
            SnapshotTestHelper.assertSnapshot(
                initializingWith: { self.makeHostingController(self.makeSelectedRow(for: appIcon)) },
                locales: Self.EnglishOnly,
                drawsViewHierarchy: true,
                testName: "testAppIcon_\(appIcon.rawValue)_selected"
            )
        }
    }
}

private extension AppIconSelectionSnapshotTests {

    /// A single selected row, styled like the rows on the selection screen.
    func makeSelectedRow(for appIcon: AppIcon) -> some View {
        let colors = themeManager.getCurrentTheme(for: .snapshotTestDefaultUUID).colors
        let rowBackground = Color(uiColor: colors.layer5)
        let listBackground = Color(uiColor: colors.layer1)
        let row = AppIconView(appIcon: appIcon,
                              isSelected: true,
                              windowUUID: .snapshotTestDefaultUUID,
                              setAppIcon: { _ in })
        return List {
            row.listRowBackground(rowBackground)
        }
        // Qualified, since SwiftUI's `ListStyle` protocol shadows Client's modifier here
        .modifier(Client.ListStyle())
        .background(listBackground)
        .modifier(ScrollContentBackgroundModifier())
    }

    func makeHostingController<Content: View>(_ rootView: Content) -> UIViewController {
        let controller = UIHostingController(rootView: rootView)
        controller.view.bounds = CGRect(origin: .zero, size: DeviceType.iPhone16Pro_Portrait.config.size ?? .zero)
        hostingControllers.append(controller)
        return controller
    }
}
