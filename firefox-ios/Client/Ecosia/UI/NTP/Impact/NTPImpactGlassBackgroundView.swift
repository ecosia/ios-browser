// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import CoreImage
import UIKit

// MARK: - NTPGlassUX

/// Layout constants for the Ecosia NTP "Glass Static" visual style.
///
/// Colours live in `EcosiaSemanticColors` (`buttonBgGlassStatic`, `borderGlassStatic`) so they are
/// centrally governed. Only the blur radius is kept here as a layout constant.
enum NTPGlassUX {
    static let blurRadius: CGFloat = 24
}

// MARK: - UIImage + Gaussian Blur

extension UIImage {
    /// Returns a copy blurred with `CIGaussianBlur` at the given radius.
    nonisolated func gaussianBlurred(radius: CGFloat) -> UIImage? {
        guard let ciImage = CIImage(image: self) else { return nil }
        guard let filter = CIFilter(name: "CIGaussianBlur") else { return nil }
        filter.setValue(ciImage, forKey: kCIInputImageKey)
        filter.setValue(radius, forKey: kCIInputRadiusKey)
        guard let output = filter.outputImage else { return nil }
        // Crop back to original extent to remove blurred-edge artefacts
        let cropped = output.cropped(to: ciImage.extent)
        let context = CIContext(options: [.useSoftwareRenderer: false])
        guard let cgImage = context.createCGImage(cropped, from: cropped.extent) else { return nil }
        return UIImage(cgImage: cgImage, scale: scale, orientation: imageOrientation)
    }
}

// MARK: - NTPImpactGlassBackgroundView

/// Provides the glassmorphism blur effect for NTP impact tiles sitting over the wallpaper.
/// Uses a Core Image Gaussian blur cached per wallpaper image; the blurred image is offset
/// so the visible slice aligns with the wallpaper pixels directly behind each tile.
/// A KVO observer on the parent scroll view keeps the alignment current while scrolling.
@MainActor
final class NTPImpactGlassBackgroundView: UIView {

    // MARK: - Blur Constants

    static let blurRadius: CGFloat = NTPGlassUX.blurRadius

    // MARK: - Cache (shared; one blurred image per wallpaper)

    // Weak keys so the cache self-cleans when the original wallpaper image is released.
    private static let blurCache = NSMapTable<UIImage, UIImage>.weakToStrongObjects()

    // MARK: - Notifications

    var notificationCenter: NotificationProtocol = NotificationCenter.default

    // MARK: - Subviews

    // Ecosia: Always use the dark variant so the glass reads against the NTP wallpaper in both light and dark mode.
    private let liveBlurView: UIVisualEffectView = {
        UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    }()

    private let backgroundImageView: UIImageView = {
        let iv = UIImageView()
        iv.contentMode = .scaleAspectFill
        return iv
    }()

    private let tintView: UIView = {
        let v = UIView()
        return v
    }()

    // MARK: - State

    private var scrollViewObservation: NSKeyValueObservation?
    private weak var cachedWallpaperView: WallpaperBackgroundView?
    /// Identifies the latest `loadCurrentWallpaper` call, so an older call that finishes later does not overwrite its result.
    private var latestLoadID = UUID()
    /// The window size the blurred image was loaded for, so only a window change can trigger an iPad reload.
    private var loadedWindowSize: CGSize?
    /// The orientation the blurred image was picked for, so a resize that keeps it doesn't reload.
    private var loadedIsLandscape: Bool?

    // MARK: - Public API

    /// Tuning offset applied on top of the computed image alignment.
    /// Positive values shift the blur down; negative values shift it up.
    var wallpaperYAdjustment: CGFloat = 0

    // MARK: - Init

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        clipsToBounds = true
        addSubview(liveBlurView)
        addSubview(backgroundImageView)
        addSubview(tintView)
        startObservingNotifications(
            withNotificationCenter: notificationCenter,
            forObserver: self,
            observing: [.WallpaperDidChange, WallpaperRotation.didRotate]
        )
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        liveBlurView.frame = bounds
        tintView.frame = bounds
        reloadIfOrientationChanged()
        syncImageToWallpaperCoordinates()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        scrollViewObservation = nil
        cachedWallpaperView = nil
        guard window != nil else { return }
        syncImageToWallpaperCoordinates()
        observeParentScrollView()
    }
    // MARK: - ThemeApplicable

    private var currentTheme: Theme?

    func applyTheme(theme: Theme) {
        currentTheme = theme
        guard let ecosia = (theme.colors as? EcosiaThemeColourPalette)?.ecosia else { return }
        tintView.backgroundColor = ecosia.buttonBgGlassStatic
    }

    // Ecosia: Mirror the pressed state of NTPGlassButtonStyle — tint steps from
    // buttonBgGlassStatic (32 %) at rest to buttonBgGlassStaticActive (64 %) when highlighted.
    func setHighlighted(_ highlighted: Bool) {
        guard let ecosia = (currentTheme?.colors as? EcosiaThemeColourPalette)?.ecosia else { return }
        tintView.backgroundColor = highlighted ? ecosia.buttonBgGlassStaticActive : ecosia.buttonBgGlassStatic
    }

    // MARK: - Public API

    /// Blurs the image the NTP shows behind the tiles at 24 px (cached) and updates the view.
    /// Safe to call every time `applyTheme` runs.
    func loadCurrentWallpaper() {
        let debugConfiguration = DebugWallpaperRotation.currentConfiguration()
        let isTablet = UIDevice.current.userInterfaceIdiom == .pad
        // Matches `WallpaperBackgroundView`, which picks the image by device orientation.
        let isLandscape = UIDevice.current.orientation.isLandscape
        let radius = Self.blurRadius
        let loadID = UUID()
        latestLoadID = loadID
        loadedWindowSize = window?.bounds.size
        loadedIsLandscape = isLandscape

        // Detached so reading the stored image and blurring it stay off the main thread.
        Task.detached(priority: .userInitiated) { [weak self] in
            let configuration = debugConfiguration ?? EcosiaHomepageAdapter.storedConfiguration(isTablet: isTablet)
            let source = isLandscape ? configuration.landscapeImage : configuration.portraitImage
            guard let source else {
                await MainActor.run { [weak self] in self?.clearBlurredImage(loadID: loadID) }
                return
            }

            if let cached = await MainActor.run(body: { Self.blurCache.object(forKey: source) }) {
                await MainActor.run { [weak self] in self?.apply(blurredImage: cached, loadID: loadID) }
                return
            }

            let blurred = source.gaussianBlurred(radius: radius)
            await MainActor.run { [weak self] in
                // Without a blur, clear the image rather than keep the previous wallpaper's.
                guard let blurred else {
                    self?.clearBlurredImage(loadID: loadID)
                    return
                }
                Self.blurCache.setObject(blurred, forKey: source)
                self?.apply(blurredImage: blurred, loadID: loadID)
            }
        }
    }

    // MARK: - Private

    private func apply(blurredImage: UIImage, loadID: UUID) {
        // A newer load has started; its result wins.
        guard loadID == latestLoadID else { return }
        backgroundImageView.image = blurredImage
        syncImageToWallpaperCoordinates()
    }

    /// The NTP swaps its iPad image between portrait and landscape when the iPad rotates,
    /// so the tiles reload theirs too. Phones always show the portrait image, so they skip this.
    private func reloadIfOrientationChanged() {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return }
        guard let windowSize = window?.bounds.size else { return }
        // No size recorded yet, because any load so far ran before the view had a window and used the current orientation.
        guard let previousWindowSize = loadedWindowSize else {
            loadedWindowSize = windowSize
            return
        }
        // Other layout passes leave the window as it was; the NTP only re-picks its image when the window changes.
        guard windowSize != previousWindowSize else { return }
        loadedWindowSize = windowSize
        // A Split View or Stage Manager resize keeps the orientation, and with it the image.
        guard UIDevice.current.orientation.isLandscape != loadedIsLandscape else { return }
        loadCurrentWallpaper()
    }

    /// Without a wallpaper image, only the live blur and tint show.
    private func clearBlurredImage(loadID: UUID) {
        // A newer load has started; its result wins.
        guard loadID == latestLoadID else { return }
        backgroundImageView.image = nil
    }

    /// Shifts the inner image so the visible portion aligns with the wallpaper behind the row.
    /// Coordinates are expressed relative to `WallpaperBackgroundView`, whose origin and size
    /// the blurred image matches exactly.
    private func syncImageToWallpaperCoordinates() {
        guard backgroundImageView.image != nil else { return }

        if cachedWallpaperView == nil {
            cachedWallpaperView = findWallpaperView()
        }

        if let wallpaperView = cachedWallpaperView {
            // Express this view's origin in the wallpaper's coordinate space
            let origin = convert(CGPoint.zero, to: wallpaperView)
            backgroundImageView.frame = CGRect(
                origin: CGPoint(x: -origin.x, y: -origin.y + wallpaperYAdjustment),
                size: wallpaperView.bounds.size
            )
            return
        }

        // Fallback: window coordinates (used when wallpaper view is not yet in the hierarchy)
        guard let window else { return }
        let origin = convert(CGPoint.zero, to: window)
        backgroundImageView.frame.size = UIScreen.main.bounds.size
        backgroundImageView.frame.origin = CGPoint(x: -origin.x, y: -origin.y + wallpaperYAdjustment)
    }

    private func findWallpaperView() -> WallpaperBackgroundView? {
        var root: UIView = self
        while let parent = root.superview { root = parent }
        return findDescendant(ofType: WallpaperBackgroundView.self, in: root)
    }

    private func findDescendant<T: UIView>(ofType type: T.Type, in view: UIView) -> T? {
        if let match = view as? T { return match }
        for subview in view.subviews {
            if let found = findDescendant(ofType: type, in: subview) { return found }
        }
        return nil
    }

    /// Adds a KVO observer on the nearest parent scroll view so the offset stays current
    /// while the NTP collection view is being scrolled.
    private func observeParentScrollView() {
        var candidate: UIView? = superview
        while let view = candidate {
            if let scrollView = view as? UIScrollView {
                scrollViewObservation = scrollView.observe(
                    \.contentOffset,
                    options: .new
                ) { [weak self] _, _ in
                    Task { @MainActor [weak self] in self?.syncImageToWallpaperCoordinates() }
                }
                return
            }
            candidate = view.superview
        }
    }
}

// MARK: - Notifiable

extension NTPImpactGlassBackgroundView: Notifiable {
    nonisolated func handleNotifications(_ notification: Notification) {
        switch notification.name {
        case .WallpaperDidChange:
            Task { @MainActor [weak self] in
                Self.blurCache.removeAllObjects()
                self?.cachedWallpaperView = nil
                self?.loadCurrentWallpaper()
            }
        case WallpaperRotation.didRotate:
            // The rotation shows a different image. The cache is kept: it is keyed by image instance,
            // so it only matches the bundled and debug images, which keep the same instance.
            Task { @MainActor [weak self] in
                self?.loadCurrentWallpaper()
            }
        default:
            break
        }
    }
}
