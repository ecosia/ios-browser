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
        for variant in [AnswerExperienceVariant.hideBars, .hideBarsWithPagePatch, .hideBarsWithWebHeader] {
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

    func testSwitchingBetweenThePagePatchAndTheWebHeaderNeedsARefresh() {
        XCTAssertTrue(AnswerExperienceVariant.needsPagePatchRefresh(from: .hideBarsWithPagePatch, to: .hideBarsWithWebHeader))
        XCTAssertTrue(AnswerExperienceVariant.needsPagePatchRefresh(from: .hideBars, to: .hideBarsWithWebHeader))
    }

    func testTheWebHeaderVariantTellsAIChatItIsFocused() {
        XCTAssertTrue(AnswerExperienceVariant.hideBarsWithWebHeader.pageScriptSource?.contains("ais-app-focus") == true)
        XCTAssertNil(AnswerExperienceVariant.hideBars.pageScriptSource)
    }

    func testOnlyTheWebHeaderVariantHasAWebHeader() {
        XCTAssertEqual(AnswerExperienceVariant.allCases.filter(\.hasWebHeader), [.hideBarsWithWebHeader])
    }

    func testAIChatOnAWebPreviewIsFocusedChat() {
        let preview = URL(string: "https://core-36104.www.ecosia-dev.xyz/ai-chat")!
        XCTAssertTrue(AnswerExperienceVariant.isFocusedChat(tabURL: preview, webViewURL: preview, variant: .hideBarsWithWebHeader))
    }

    func testOnlyTheWebHeaderVariantLoadsFromTheWebPreview() {
        XCTAssertEqual(AnswerExperienceVariant.hideBarsWithWebHeader.webPreviewRoot?.host, "core-36104.www.ecosia-dev.xyz")
        XCTAssertNil(AnswerExperienceVariant.hideBarsWithPagePatch.webPreviewRoot)
        XCTAssertNil(AnswerExperienceVariant.off.webPreviewRoot)
        XCTAssertTrue(AnswerExperienceVariant.off.webPreviewSearchItems.isEmpty)
    }

    func testTheWebHeaderVariantSearchesOnTheWebPreview() {
        let stored = AnswerExperienceVariant.current
        defer { AnswerExperienceVariant.current = stored }
        AnswerExperienceVariant.current = .hideBarsWithWebHeader

        let url = URL.ecosiaSearchWithQuery("trees")

        XCTAssertEqual(url.host, "core-36104.www.ecosia-dev.xyz")
        XCTAssertTrue(url.absoluteString.contains("feature-ai-chat-available=enabled"))
        XCTAssertTrue(url.absoluteString.contains("feature-cs-3337-aio-ads-impact=control"))
        XCTAssertTrue(url.isEcosiaSearchQuery())
        XCTAssertEqual(url.getEcosiaSearchQuery(), "trees")
    }

    func testOtherPagesOnAWebPreviewAreNotFocusedChat() {
        let preview = URL(string: "https://core-36104.www.ecosia-dev.xyz/search?q=trees")!
        XCTAssertFalse(AnswerExperienceVariant.isFocusedChat(tabURL: preview, webViewURL: preview, variant: .hideBarsWithWebHeader))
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

    // MARK: - Buttons over the page

    private let darkPage = UIColor(white: 0.12, alpha: 1)
    private let darkText = UIColor(white: 0.2, alpha: 1)

    func testContrastOfBlackOnWhiteIsTwentyOneToOne() {
        XCTAssertEqual(FocusedChatChrome.contrastRatio(.black, .white), 21, accuracy: 0.01)
    }

    func testSymbolsAreLightOnADarkPage() {
        let colors = FocusedChatChrome.controlColors(pageColor: darkPage, primary: .white, inverse: darkText)

        XCTAssertEqual(colors.symbol, .white)
        XCTAssertEqual(colors.background, darkText)
    }

    func testSymbolsAreDarkOnALightPageEvenWhenTheAppIsDark() {
        let colors = FocusedChatChrome.controlColors(pageColor: .white, primary: .white, inverse: darkText)

        XCTAssertEqual(colors.symbol, darkText)
        XCTAssertEqual(colors.background, .white)
    }

    func testSymbolsStandOutAtLeastThreeToOneOnEitherPage() {
        for page in [darkPage, UIColor.white] {
            let colors = FocusedChatChrome.controlColors(pageColor: page, primary: darkText, inverse: .white)

            XCTAssertGreaterThanOrEqual(FocusedChatChrome.contrastRatio(colors.symbol, page), 3)
        }
    }

    // MARK: - Search loads

    private var resultsURL: URL {
        URL(string: "/search?q=trees", relativeTo: EcosiaEnvironment.current.urlProvider.root)!.absoluteURL
    }

    func testALoadingResultsPageStaysSeeThrough() {
        XCTAssertTrue(FocusedChatChrome.keepsSearchLoadSeeThrough(url: resultsURL, isLoading: true, variant: .hideBars))
    }

    func testALoadedResultsPageIsOpaqueAgain() {
        XCTAssertFalse(FocusedChatChrome.keepsSearchLoadSeeThrough(url: resultsURL, isLoading: false, variant: .hideBars))
    }

    func testResultsLoadAsTodayWithTheVariantOff() {
        XCTAssertFalse(FocusedChatChrome.keepsSearchLoadSeeThrough(url: resultsURL, isLoading: true, variant: .off))
    }

    func testOtherSitesKeepWebKitsBackground() {
        let url = URL(string: "https://example.com/search?q=trees")!

        XCTAssertFalse(FocusedChatChrome.keepsSearchLoadSeeThrough(url: url, isLoading: true, variant: .hideBars))
    }

    // MARK: - Edge swipe

    func testALongSwipeFromTheEdgeGoesBack() {
        XCTAssertTrue(FocusedChatEdgeSwipe.completesSwipe(distance: 120, velocity: 0))
    }

    func testAShortQuickSwipeFromTheEdgeGoesBack() {
        XCTAssertTrue(FocusedChatEdgeSwipe.completesSwipe(distance: 30, velocity: 600))
    }

    func testAShortSlowSwipeFromTheEdgeStays() {
        XCTAssertFalse(FocusedChatEdgeSwipe.completesSwipe(distance: 30, velocity: 50))
    }

    func testASwipeThatEndsBackAtTheEdgeStays() {
        XCTAssertFalse(FocusedChatEdgeSwipe.completesSwipe(distance: -10, velocity: 600))
    }

    // MARK: - Transition

    func testAPageLoadInTheSameTabIsCarried() {
        XCTAssertTrue(FocusedChatTransition.carries(animated: true,
                                                    isSameTab: true,
                                                    isPageLoading: true))
    }

    func testATabSwitchIsNotCarried() {
        XCTAssertFalse(FocusedChatTransition.carries(animated: true,
                                                     isSameTab: false,
                                                     isPageLoading: true))
    }

    func testAChangeWithoutAPageLoadIsNotCarried() {
        XCTAssertFalse(FocusedChatTransition.carries(animated: true,
                                                     isSameTab: true,
                                                     isPageLoading: false))
    }

    func testAnInstantChangeIsNotCarried() {
        XCTAssertFalse(FocusedChatTransition.carries(animated: false,
                                                     isSameTab: true,
                                                     isPageLoading: true))
    }

    func testTheWayOutWaitsLessThanTheWayIn() {
        XCTAssertLessThan(FocusedChatTransition.maximumHold(for: .leaving),
                          FocusedChatTransition.maximumHold(for: .entering))
    }

    func testTheMotionTakesAtMostAThirdOfASecond() {
        XCTAssertLessThanOrEqual(FocusedChatTransition.UX.duration, 0.3)
    }

    func testOnlyTheWebHeaderVariantChangesTheMotion() {
        XCTAssertEqual(FocusedChatTransition.style(variant: .hideBars, goesHome: false), .sheet)
        XCTAssertEqual(FocusedChatTransition.style(variant: .hideBars, goesHome: true), .sheet)
        XCTAssertEqual(FocusedChatTransition.style(variant: .hideBarsWithWebHeader, goesHome: false), .crossfade)
        XCTAssertEqual(FocusedChatTransition.style(variant: .hideBarsWithWebHeader, goesHome: true), .push)
    }

    func testHomeIsNotHeldLongerThanTheWayOut() {
        XCTAssertLessThanOrEqual(FocusedChatTransition.maximumHold(for: .leaving, style: .push),
                                 FocusedChatTransition.maximumHold(for: .leaving))
    }

    func testACrossfadeIsQuickerThanASlide() {
        XCTAssertLessThan(FocusedChatTransition.duration(for: .crossfade), FocusedChatTransition.duration(for: .sheet))
    }

    // MARK: - Quick action

    private var otherShortcut: UIApplicationShortcutItem {
        UIApplicationShortcutItem(type: ShortcutType.openLastBookmark.type, localizedTitle: "Bookmark")
    }

    func testTheQuickActionComesFirstWhileOffered() {
        let items = AIChatQuickAction.shortcutItems(from: [otherShortcut], isOffered: true)

        XCTAssertEqual(items.map(\.type), [ShortcutType.newAIChat.type, ShortcutType.openLastBookmark.type])
    }

    func testTheQuickActionIsAddedOnlyOnce() {
        let once = AIChatQuickAction.shortcutItems(from: [otherShortcut], isOffered: true)
        let twice = AIChatQuickAction.shortcutItems(from: once, isOffered: true)

        XCTAssertEqual(twice.map(\.type), once.map(\.type))
    }

    func testTheQuickActionGoesWhenNotOffered() {
        let offered = AIChatQuickAction.shortcutItems(from: [otherShortcut], isOffered: true)
        let items = AIChatQuickAction.shortcutItems(from: offered, isOffered: false)

        XCTAssertEqual(items.map(\.type), [ShortcutType.openLastBookmark.type])
    }

    func testTheQuickActionOpensAIChatTaggedWithItsOrigin() {
        let components = URLComponents(url: AIChatQuickAction.url, resolvingAgainstBaseURL: false)
        let origin = components?.queryItems?.first { $0.name == "origin" }?.value

        XCTAssertTrue(AIChatQuickAction.url.isEcosiaAIChat)
        XCTAssertEqual(origin, "quickaction_app")
    }

    // MARK: - Readout

    private func opening(_ duration: TimeInterval, warm: Bool = false) -> FocusedChatReadout.Opening {
        FocusedChatReadout.Opening(duration: duration, wasWarmedUp: warm)
    }

    func testTheReadoutKeepsTheLastFiveOpeningsNewestFirst() {
        var openings: [FocusedChatReadout.Opening] = []
        for duration in [0.1, 0.2, 0.3, 0.4, 0.5, 0.6] {
            openings = FocusedChatReadout.adding(opening(duration), to: openings)
        }

        XCTAssertEqual(openings.map(\.duration), [0.6, 0.5, 0.4, 0.3, 0.2])
    }

    func testTheWebViewShareIsTheVisiblePartOfTheScreenHeight() {
        let screen = CGRect(x: 0, y: 0, width: 400, height: 800)
        let webView = CGRect(x: 0, y: 100, width: 400, height: 800)

        XCTAssertEqual(FocusedChatReadout.webViewShare(webViewFrame: webView, screenBounds: screen), 0.875)
    }

    func testAnOffscreenWebViewHasNoShare() {
        let screen = CGRect(x: 0, y: 0, width: 400, height: 800)
        let webView = CGRect(x: 0, y: 900, width: 400, height: 800)

        XCTAssertEqual(FocusedChatReadout.webViewShare(webViewFrame: webView, screenBounds: screen), 0)
    }

    func testTheReadoutShowsTheShareAndTimesInMillisecondsWithWarmUpsMarked() {
        let text = FocusedChatReadout.text(webViewShare: 0.875, openings: [opening(0.4123, warm: true), opening(0.38)])

        XCTAssertEqual(text, "Web view: 88% of height\nTap to first draw: 412w · 380 ms")
    }

    func testTheReadoutShowsDashesBeforeAnything() {
        let text = FocusedChatReadout.text(webViewShare: nil, openings: [])

        XCTAssertEqual(text, "Web view: – of height\nTap to first draw: –")
    }

    // MARK: - Warm-up

    func testTheWarmUpRunsOnlyWithAVariantAndItsSwitchOn() {
        XCTAssertTrue(FocusedChatWarmUp.isWanted(variant: .hideBars, isSwitchOn: true))
        XCTAssertFalse(FocusedChatWarmUp.isWanted(variant: .hideBars, isSwitchOn: false))
        XCTAssertFalse(FocusedChatWarmUp.isWanted(variant: .off, isSwitchOn: true))
    }

    func testTheWarmUpConnectsToAIChatsOrigin() {
        let origin = FocusedChatWarmUp.origin(of: aiChatURL)

        XCTAssertEqual(origin?.host, aiChatURL.host)
        XCTAssertEqual(origin?.scheme, aiChatURL.scheme)
        XCTAssertEqual(origin?.path, "")
        XCTAssertNil(origin?.query)
    }

    func testTheWarmUpPageOnlyAsksForConnections() throws {
        let origin = try XCTUnwrap(FocusedChatWarmUp.origin(of: aiChatURL))
        let page = FocusedChatWarmUp.page(preconnectingTo: origin)

        XCTAssertEqual(page.components(separatedBy: "rel=\"preconnect\"").count - 1, 2)
        XCTAssertEqual(page.components(separatedBy: "href=").count - 1, 2)
        XCTAssertFalse(page.contains("src="))
        XCTAssertFalse(page.contains("ai-chat"))
    }

    func testAnOpeningSoonAfterAWarmUpCountsAsWarm() {
        XCTAssertTrue(FocusedChatWarmUp.isWarm(startedAt: 100, at: 110))
    }

    func testAnOpeningLongAfterAWarmUpIsCold() {
        XCTAssertFalse(FocusedChatWarmUp.isWarm(startedAt: 100, at: 100 + FocusedChatWarmUp.warmthDuration + 1))
    }

    func testAnOpeningWithoutAWarmUpIsCold() {
        XCTAssertFalse(FocusedChatWarmUp().wasWarm(at: CACurrentMediaTime()))
    }
}
