// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Ecosia
import SwiftUI

/// Reads Ecosia's colours; starts on the light theme until `applyTheme` gives it the window's theme.
struct WallpaperPickerTheme: EcosiaThemeable {
    private var colors: EcosiaSemanticColors = EcosiaLightTheme().colors.ecosia

    var background: Color { Color(colors.backgroundPrimary) }
    var tileBackground: Color { Color(colors.backgroundSecondary) }
    var solid: Color { Color(colors.backgroundPrimaryDecorative) }
    var textPrimary: Color { Color(colors.textPrimary) }
    var selection: Color { Color(colors.textPrimary) }
    var selectionContent: Color { Color(colors.backgroundPrimary) }
    var error: Color { Color(colors.stateError) }
    var headerButtonBackground: Color { Color(colors.buttonBackgroundTransparentActive) }
    var headerButtonContent: Color { Color(colors.buttonContentSecondary) }

    mutating func applyTheme(theme: Theme) {
        colors = theme.colors.ecosia
    }
}

/// The wallpaper sheet: collections first, then their folders and photos. Selecting never dismisses it.
struct WallpaperPickerView: View {
    @StateObject private var viewModel: WallpaperPickerViewModel
    private let onClose: () -> Void

    init(viewModel: @autoclosure @escaping () -> WallpaperPickerViewModel, onClose: @escaping () -> Void) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.onClose = onClose
    }

    var body: some View {
        NavigationView {
            WallpaperGridScreen(title: .localized(.wallpaper), folderID: nil, onClose: onClose)
        }
        .navigationViewStyle(.stack)
        .environmentObject(viewModel)
    }
}

struct WallpaperGridScreen: View {
    static let HeaderButtonSize: CGFloat = 44

    let title: String
    /// `nil` for the first screen, which lists the catalog's top level.
    let folderID: String?
    let onClose: () -> Void
    @EnvironmentObject private var viewModel: WallpaperPickerViewModel
    @SwiftUI.Environment(\.dismiss) private var dismiss
    @State private var theme = WallpaperPickerTheme()

    init(title: String, folderID: String?, onClose: @escaping () -> Void) {
        self.title = title
        self.folderID = folderID
        self.onClose = onClose
    }

    private var isRoot: Bool { folderID == nil }

    /// Read on every render, so a newer catalog updates every open screen.
    private var entries: [WallpaperPickerViewModel.Entry] {
        guard let folderID else { return viewModel.rootEntries }
        return viewModel.entries(inFolderWithID: folderID)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            grid
        }
        .background(theme.background.ignoresSafeArea())
        .navigationBarHidden(true)
        .ecosiaThemed(viewModel.windowUUID, $theme)
    }

    private var header: some View {
        ZStack {
            Text(title)
                .font(.ecosia(size: .ecosia.font._1l, weight: .semibold))
                .foregroundColor(theme.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, Self.HeaderButtonSize + .ecosia.space._m)
            HStack {
                headerButton(systemName: "chevron.left", label: .localized(.back)) {
                    // The first screen has nowhere to go back to, so back closes the sheet.
                    if isRoot { onClose() } else { dismiss() }
                }
                Spacer(minLength: 0)
                headerButton(systemName: "checkmark", label: .localized(.done), action: onClose)
            }
        }
        .padding(.horizontal, .ecosia.space._m)
        .padding(.top, .ecosia.space._l)
        .padding(.bottom, .ecosia.space._1s)
    }

    private func headerButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.ecosia(size: .ecosia.font._1l, weight: .medium))
                .foregroundColor(theme.headerButtonContent)
                .frame(width: Self.HeaderButtonSize, height: Self.HeaderButtonSize)
                .background(Circle().fill(theme.headerButtonBackground))
        }
        .accessibilityLabel(label)
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: WallpaperTile.Columns, spacing: .ecosia.space._m) {
                ForEach(entries) { entry in
                    tile(for: entry)
                }
            }
            .buttonStyle(.plain)
            .padding(.ecosia.space._m)
            if viewModel.failedImageID != nil {
                loadError
            }
        }
    }

    private var loadError: some View {
        VStack(alignment: .leading, spacing: .ecosia.space._2s) {
            EcosiaText(.wallpaperLoadErrorTitle)
                .font(.ecosia(size: .ecosia.font._s, weight: .bold))
                .foregroundColor(theme.error)
            EcosiaText(.wallpaperLoadErrorMessage)
                .font(.ecosia(size: .ecosia.font._s))
                .foregroundColor(theme.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, .ecosia.space._m)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func tile(for entry: WallpaperPickerViewModel.Entry) -> some View {
        if case .folder(let folder) = entry.kind {
            NavigationLink {
                WallpaperGridScreen(title: entry.title, folderID: folder.id, onClose: onClose)
            } label: {
                WallpaperTile(entry: entry, theme: theme)
            }
        } else {
            Button {
                viewModel.select(entry)
            } label: {
                WallpaperTile(entry: entry, theme: theme)
            }
        }
    }
}

#Preview {
    WallpaperPickerView(viewModel: WallpaperPickerViewModel(windowUUID: WindowUUID(), analyticsLabel: .settings), onClose: {})
}
