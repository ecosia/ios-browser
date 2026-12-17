// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Ecosia
import XCTest
@testable import Client

@MainActor
final class EcosiaFocusedChatTests: XCTestCase {

    private var aiChatURL: URL { EcosiaEnvironment.current.urlProvider.aiChat(origin: .omnibox) }
    private var homeURL: URL { URL(string: "internal://local/about/home")! }

    private var searchURL: URL {
        var components = URLComponents(url: aiChatURL, resolvingAgainstBaseURL: false)!
        components.path = "/search"
        components.query = "q=trees"
        return components.url!
    }

    // MARK: - Focused chat

    func testAIChatIsFocusedChatWhenAVariantHidesTheBars() {
        for variant in [AnswerExperienceVariant.hideBars, .hideBarsWithPagePatch] {
            XCTAssertTrue(
                AnswerExperienceVariant.isFocusedChat(tabURL: aiChatURL, webViewURL: aiChatURL, variant: variant),
                "\(variant)"
            )
        }
    }

    func testAIChatIsNotFocusedChatWithTheVariantOff() {
        XCTAssertFalse(AnswerExperienceVariant.isFocusedChat(tabURL: aiChatURL, webViewURL: aiChatURL, variant: .off))
    }

    func testAnAIChatLoadIsFocusedChatBeforeThePageCommits() {
        XCTAssertTrue(AnswerExperienceVariant.isFocusedChat(tabURL: homeURL, webViewURL: aiChatURL, variant: .hideBars))
    }

    func testLeavingAIChatEndsFocusedChatBeforeTheNextPageCommits() {
        XCTAssertFalse(AnswerExperienceVariant.isFocusedChat(tabURL: aiChatURL, webViewURL: homeURL, variant: .hideBars))
    }

    func testAnAIChatTabWhoseWebViewHasNoURLYetIsFocusedChat() {
        XCTAssertTrue(AnswerExperienceVariant.isFocusedChat(tabURL: aiChatURL, webViewURL: nil, variant: .hideBars))
    }

    func testOtherEcosiaPagesAreNotFocusedChat() {
        XCTAssertFalse(
            AnswerExperienceVariant.isFocusedChat(tabURL: searchURL, webViewURL: searchURL, variant: .hideBarsWithPagePatch)
        )
    }

    // MARK: - Page patch

    func testSwitchingThePagePatchOnOrOffNeedsARefresh() {
        XCTAssertTrue(AnswerExperienceVariant.needsPagePatchRefresh(from: .hideBars, to: .hideBarsWithPagePatch))
        XCTAssertTrue(AnswerExperienceVariant.needsPagePatchRefresh(from: .hideBarsWithPagePatch, to: .off))
        XCTAssertTrue(AnswerExperienceVariant.needsPagePatchRefresh(from: .off, to: .hideBarsWithPagePatch))
    }

    func testSwitchingWithoutThePagePatchNeedsNoRefresh() {
        XCTAssertFalse(AnswerExperienceVariant.needsPagePatchRefresh(from: .off, to: .hideBars))
        XCTAssertFalse(AnswerExperienceVariant.needsPagePatchRefresh(from: .hideBars, to: .off))
        XCTAssertFalse(
            AnswerExperienceVariant.needsPagePatchRefresh(from: .hideBarsWithPagePatch, to: .hideBarsWithPagePatch)
        )
    }

    // MARK: - Strip colour

    func testStripsKeepTheThemeColourWhileThePageLoads() {
        let color = FocusedChatChrome.background(pageColor: .white, isPageLoading: true, themeColor: .black)

        XCTAssertEqual(color, .black)
    }

    func testStripsTakeThePageColourOnceThePageHasLoaded() {
        let color = FocusedChatChrome.background(pageColor: .white, isPageLoading: false, themeColor: .black)

        XCTAssertEqual(color, .white)
    }

    func testStripsKeepTheThemeColourWhenThePageReportsNone() {
        let color = FocusedChatChrome.background(pageColor: nil, isPageLoading: false, themeColor: .black)

        XCTAssertEqual(color, .black)
    }
}
