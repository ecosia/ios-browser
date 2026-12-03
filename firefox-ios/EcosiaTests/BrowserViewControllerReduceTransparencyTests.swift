// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

@testable import Client

import Common
import XCTest

@MainActor
final class BrowserViewControllerReduceTransparencyTests: XCTestCase {
    // swiftlint:disable implicitly_unwrapped_optional
    private var profile: MockProfile!
    private var tabManager: MockTabManager!
    private var toolbarHelper: MockToolbarHelper!
    // swiftlint:enable implicitly_unwrapped_optional

    override func setUp() {
        super.setUp()
        DependencyHelperMock().bootstrapDependencies()
        profile = makeProfile()
        tabManager = MockTabManager()
        toolbarHelper = MockToolbarHelper()
    }

    override func tearDown() {
        StoreTestUtilityHelper.resetStore()
        profile.shutdown()
        profile = nil
        tabManager = nil
        toolbarHelper = nil
        DependencyHelperMock().reset()
        super.tearDown()
    }

    // MARK: - NTP glass

    func testUpdateBlurViews_onHomepage_hidesGlassOverWallpaper() {
        let subject = createSubject()
        subject.contentContainer.add(content: ContentStub(contentType: .homepage))

        subject.updateBlurViews()

        XCTAssertEqual(subject.topBlurView.alpha, 0)
        XCTAssertTrue(subject.bottomBlurView.isHidden)
    }

    func testUpdateBlurViews_onWebpage_keepsGlassBehindStatusBar() {
        let subject = createSubject()
        subject.contentContainer.add(content: ContentStub(contentType: .webview))

        subject.updateBlurViews()

        XCTAssertEqual(subject.topBlurView.alpha, 1)
    }

    func testUpdateBlurViews_leavingHomepageForWebpage_restoresGlass() {
        let subject = createSubject()
        subject.contentContainer.add(content: ContentStub(contentType: .homepage))
        subject.updateBlurViews()

        subject.contentContainer.add(content: ContentStub(contentType: .webview))
        subject.updateBlurViews()

        XCTAssertEqual(subject.topBlurView.alpha, 1)
        XCTAssertFalse(subject.bottomBlurView.isHidden)
    }

    func testUpdateBlurViews_onHomepageWithReduceTransparency_hidesGlassOverWallpaper() {
        toolbarHelper.reduceTransparencyEnabled = true
        let subject = createSubject()
        subject.contentContainer.add(content: ContentStub(contentType: .homepage))

        subject.updateBlurViews()

        XCTAssertEqual(subject.topBlurView.alpha, 0)
        XCTAssertTrue(subject.bottomBlurView.isHidden)
    }

    // MARK: - App activation

    func testAppDidBecomeActive_afterMissedSettingChange_dispatchesCurrentTranslucency() {
        let mockStore = setUpStore(isTranslucent: true)
        let subject = createSubject()
        toolbarHelper.reduceTransparencyEnabled = true

        subject.appDidBecomeActiveNotification()

        XCTAssertEqual(translucencyChanges(in: mockStore), [false])
    }

    func testAppDidBecomeActive_withToolbarMatchingSetting_dispatchesNoTranslucencyChange() {
        let mockStore = setUpStore(isTranslucent: true)
        let subject = createSubject()

        subject.appDidBecomeActiveNotification()

        XCTAssertEqual(translucencyChanges(in: mockStore), [])
    }

    // MARK: - Reduce Transparency sync

    func testIsReduceTransparencyOutOfSync_whenToolbarMatchesSetting_isFalse() {
        setUpStore(isTranslucent: true)
        let subject = createSubject()

        XCTAssertFalse(subject.isReduceTransparencyOutOfSync)
    }

    func testIsReduceTransparencyOutOfSync_afterSettingChanged_isTrue() {
        setUpStore(isTranslucent: true)
        let subject = createSubject()

        toolbarHelper.reduceTransparencyEnabled = true

        XCTAssertTrue(subject.isReduceTransparencyOutOfSync)
    }

    func testIsReduceTransparencyOutOfSync_beforeToolbarsLoad_isFalse() {
        setUpStore(isTranslucent: nil)
        let subject = createSubject()

        toolbarHelper.reduceTransparencyEnabled = true

        XCTAssertFalse(subject.isReduceTransparencyOutOfSync)
    }

    // MARK: - Helpers

    private func createSubject() -> BrowserViewController {
        let subject = BrowserViewController(profile: profile, tabManager: tabManager)
        subject.toolbarHelper = toolbarHelper
        return subject
    }

    private func translucencyChanges(in mockStore: MockStoreForMiddleware<AppState>) -> [Bool] {
        mockStore.dispatchedModernActions.compactMap { action in
            guard let action = action as? ToolbarModernAction,
                  case let .translucencyDidChange(isTranslucent) = action else { return nil }
            return isTranslucent
        }
    }

    /// Pass nil to leave the toolbar state out, as before the toolbars load.
    @discardableResult
    private func setUpStore(isTranslucent: Bool?) -> MockStoreForMiddleware<AppState> {
        let windowUUID = tabManager.windowUUID
        var components: [ComponentState] = [
            .browserViewController(BrowserViewControllerState(windowUUID: windowUUID))
        ]
        if let isTranslucent {
            var toolbarState = ToolbarState(windowUUID: windowUUID)
            toolbarState.isTranslucent = isTranslucent
            components.append(.toolbar(toolbarState))
        }
        let mockStore = MockStoreForMiddleware(state: AppState(
            presentedComponents: PresentedComponentsState(components: components)
        ))
        StoreTestUtilityHelper.setupStore(with: mockStore)
        return mockStore
    }
}

private final class ContentStub: UIViewController, ContentContainable {
    let contentType: ContentType

    init(contentType: ContentType) {
        self.contentType = contentType
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
