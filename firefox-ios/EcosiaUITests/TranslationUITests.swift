// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest

/// Test-plan flow `ai-features.translate-icon`.
final class TranslationUITests: EcosiaUITestCase {
    private typealias Ids = AccessibilityIdentifiers.Toolbar

    /// The page is the local Japanese fixture, translated into the app's language (German). Downloading the
    /// translation models still needs the network.
    func testTranslateButtonIcon() {
        launch()
        openURL(testPageURL("test-translation.html"))
        waitFor(app.webViews.staticTexts["例示用ドメイン"])

        let translate = waitFor(app.buttons[Ids.translateButton])
        XCTAssertFalse(iconIsMissing(translate), "Translate button has no icon before translating")
        translate.tap()
        selectGermanIfAsked()

        let translated = waitFor(app.buttons[Ids.translateActiveButton], timeout: 120)
        XCTAssertFalse(iconIsMissing(translated), "Translate button has no icon after translating")
        waitForAbsence(app.webViews.staticTexts["例示用ドメイン"])
    }

    /// With more than one preferred language a picker asks which to translate into.
    private func selectGermanIfAsked() {
        let german = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Deutsch'")).firstMatch
        if german.waitForExistence(timeout: 3) {
            german.tap()
        }
    }

    /// A button whose image asset is missing draws nothing: its screenshot is a single color.
    private func iconIsMissing(_ button: XCUIElement) -> Bool {
        guard let image = button.screenshot().image.cgImage,
              let data = image.dataProvider?.data,
              let bytes = CFDataGetBytePtr(data) else { return true }
        let bytesPerPixel = image.bitsPerPixel / 8
        let first = (0..<3).map { bytes[$0] }
        for y in 0..<image.height {
            for x in 0..<image.width {
                let offset = y * image.bytesPerRow + x * bytesPerPixel
                let pixel = (0..<3).map { bytes[offset + $0] }
                let difference = zip(pixel, first).map { abs(Int($0) - Int($1)) }.reduce(0, +)
                if difference > 120 { return false }
            }
        }
        return true
    }
}
