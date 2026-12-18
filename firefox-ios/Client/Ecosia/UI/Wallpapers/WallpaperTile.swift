// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Ecosia
import SwiftUI

struct WallpaperTile: View {
    static let Columns = Array(repeating: GridItem(.flexible(), spacing: .ecosia.space._m), count: 2)
    static let AspectRatio: CGFloat = 3 / 2
    static let SelectionBorderWidth: CGFloat = 2

    let entry: WallpaperPickerViewModel.Entry
    let theme: WallpaperPickerTheme
    @EnvironmentObject private var viewModel: WallpaperPickerViewModel

    var body: some View {
        VStack(spacing: .ecosia.space._1s) {
            theme.tileBackground
                .aspectRatio(Self.AspectRatio, contentMode: .fit)
                .overlay { thumbnail }
                .clipShape(tileShape)
                .overlay { selectionBorder }
                .overlay { centerIndicator }
                .overlay(alignment: .topTrailing) { photoCount }
            Text(entry.title)
                .font(.ecosia(size: .ecosia.font._s))
                .foregroundColor(theme.textPrimary)
                .lineLimit(1)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(viewModel.isSelected(entry) ? .isSelected : [])
    }

    private var tileShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: .ecosia.borderRadius._l)
    }

    @ViewBuilder
    private var thumbnail: some View {
        switch entry.thumbnail {
        case .bundled(let assetName):
            if let image = UIImage.ecosia(named: assetName) {
                Image(uiImage: image).resizable().scaledToFill().accessibilityHidden(true)
            } else {
                theme.tileBackground
            }
        case .downloaded(let thumbnail):
            DownloadedThumbnail(thumbnail: thumbnail, placeholder: theme.tileBackground)
        case .solid:
            theme.solid
        }
    }

    @ViewBuilder
    private var selectionBorder: some View {
        if viewModel.isSelected(entry) {
            tileShape.strokeBorder(theme.selection, lineWidth: Self.SelectionBorderWidth)
        }
    }

    @ViewBuilder
    private var centerIndicator: some View {
        if case .image(let image) = entry.kind, viewModel.downloadingImageID == image.id {
            SwiftUI.ProgressView()
                .tint(theme.textPrimary)
                .padding(.ecosia.space._1s)
                .background(Circle().fill(theme.background))
        } else if viewModel.isSelected(entry) {
            Image(systemName: "checkmark.circle.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(theme.selectionContent, theme.selection)
                .font(.ecosia(size: .ecosia.font._2l))
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var photoCount: some View {
        if let count = entry.photoCount {
            Text("\(count)")
                .font(.ecosia(size: .ecosia.font._s, weight: .bold))
                .foregroundColor(theme.textPrimary)
                .padding(.horizontal, .ecosia.space._1s)
                .padding(.vertical, .ecosia.space._2s)
                .background(Capsule().fill(theme.background))
                .padding(.ecosia.space._1s)
        }
    }
}

/// Shows the placeholder until the thumbnail is read from the device, or downloaded when it's missing.
private struct DownloadedThumbnail: View {
    let thumbnail: WallpaperThumbnail?
    let placeholder: Color
    @EnvironmentObject private var viewModel: WallpaperPickerViewModel
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill().accessibilityHidden(true)
            } else {
                placeholder
            }
        }
        // Runs again whenever the tile reappears, so a failed download is retried.
        .task(id: thumbnail) {
            guard let thumbnail else { return }
            image = await viewModel.thumbnailImage(thumbnail)
        }
    }
}

#Preview {
    let theme = WallpaperPickerTheme()
    let forest = WallpaperPickerViewModel.Entry(
        id: "image-forest",
        kind: .image(WallpaperPickerViewModel.OfflineImage),
        title: "Forest",
        thumbnail: .bundled(assetName: Wallpaper.ecosiaForest.bundledAssetName ?? ""),
        photoCount: nil
    )
    let folder = WallpaperPickerViewModel.Entry(
        id: "folder-africa",
        kind: .folder(WallpaperManifestFolder(id: "africa", title: "africa", items: [])),
        title: "Africa",
        thumbnail: .downloaded(nil),
        photoCount: 6
    )
    let solid = WallpaperPickerViewModel.Entry(id: "solid", kind: .solid, title: "Solid", thumbnail: .solid, photoCount: nil)
    LazyVGrid(columns: WallpaperTile.Columns, spacing: .ecosia.space._m) {
        ForEach([forest, folder, solid]) { WallpaperTile(entry: $0, theme: theme) }
    }
    .padding(.ecosia.space._m)
    .environmentObject(WallpaperPickerViewModel(windowUUID: WindowUUID(), analyticsLabel: .settings))
}
