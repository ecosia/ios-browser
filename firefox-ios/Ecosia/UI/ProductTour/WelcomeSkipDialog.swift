// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import SwiftUI

/// Asks people who tap "Maybe later" to confirm skipping sign-in.
struct WelcomeSkipDialog: View {
    private struct UX {
        static let cornerRadius: CGFloat = 24
        static let padding: CGFloat = 24
        static let horizontalMargin: CGFloat = 28
        static let maxWidth: CGFloat = 400
        static let titleFontSize: CGFloat = 22
        static let messageFontSize: CGFloat = 15
        static let titleBottomSpacing: CGFloat = 12
        static let messageBottomSpacing: CGFloat = 24
        static let buttonSpacing: CGFloat = 8
        static let buttonHeight: CGFloat = 48
        static let messageOpacity: Double = 0.85
        static let scrimOpacity: Double = 0.5
    }

    let theme: WelcomeViewTheme
    let onSignIn: () -> Void
    let onContinue: () -> Void

    @AccessibilityFocusState private var isTitleFocused: Bool

    var body: some View {
        ZStack {
            // Only the two choices close the dialog.
            Color.black.opacity(UX.scrimOpacity)
                .ignoresSafeArea()
                .accessibilityHidden(true)

            card
        }
        .onAppear {
            isTitleFocused = true
        }
    }

    private var card: some View {
        VStack(spacing: 0) {
            Text(verbatim: .localized(.welcomeSkipDialogTitle))
                .font(.system(size: UX.titleFontSize, weight: .bold))
                .foregroundColor(theme.contentTextColor)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
                .padding(.bottom, UX.titleBottomSpacing)

            Text(verbatim: .localized(.welcomeSkipDialogMessage))
                .font(.system(size: UX.messageFontSize))
                .foregroundColor(theme.contentTextColor.opacity(UX.messageOpacity))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, UX.messageBottomSpacing)

            buttons
        }
        .padding(UX.padding)
        .background(
            ZStack {
                Color.clear.background(.ultraThinMaterial)
                theme.glass.tint
            }
            .environment(\.colorScheme, .dark)
        )
        .clipShape(RoundedRectangle(cornerRadius: UX.cornerRadius))
        .frame(maxWidth: UX.maxWidth)
        .padding(.horizontal, UX.horizontalMargin)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var buttons: some View {
        VStack(spacing: UX.buttonSpacing) {
            Button(action: onSignIn) {
                Text(verbatim: .localized(.signIn))
                    .font(.body.weight(.medium))
                    .foregroundColor(theme.buttonTextColor)
                    .frame(maxWidth: .infinity)
                    .frame(height: UX.buttonHeight)
                    .background(theme.buttonBackgroundColor)
                    .clipShape(Capsule())
            }

            Button(action: onContinue) {
                Text(verbatim: .localized(.continueWithoutAccount))
                    .font(.body.weight(.medium))
                    .foregroundColor(theme.contentTextColor)
                    .frame(maxWidth: .infinity)
                    .frame(height: UX.buttonHeight)
            }
        }
    }
}
