# Swift Code Standards

## UI Architecture

- Build new UI in SwiftUI with MVVM. Use UIKit only where SwiftUI falls short.
- View models are `ObservableObject`s with `@Published` state. Use `@StateObject` for a view model the view owns and `@ObservedObject` for one passed in.
- Add a SwiftUI preview for each new view.

## Theming

Views get colours through the `EcosiaThemeable` protocol (`firefox-ios/Ecosia/UI/ThemeableSwiftUIView.swift`). The `.ecosiaThemed(windowUUID, $theme)` modifier applies the theme on appear and on `ThemeDidChange`.

```swift
struct MyComponentTheme: EcosiaThemeable {
    var backgroundColor = Color.white
    var textColor = Color.black

    mutating func applyTheme(theme: Theme) {
        backgroundColor = Color(theme.colors.ecosia.backgroundPrimary)
        textColor = Color(theme.colors.ecosia.textPrimary)
    }
}

struct MyComponent: View {
    private let windowUUID: WindowUUID  // Required for per-window themes
    @State private var theme = MyComponentTheme()

    var body: some View {
        Text("Hello")
            .foregroundColor(theme.textColor)
            .background(theme.backgroundColor)
            .ecosiaThemed(windowUUID, $theme)
    }
}
```

Use semantic tokens (`theme.colors.ecosia.*`) in views. `EcosiaColor` holds raw palette values and is only referenced from theme implementations.

## Design System Tokens

Never use raw `CGFloat` literals for spacing, corner radius or type size. The tokens live in `firefox-ios/Ecosia/UI/DesignSystem/`:

| Token | Type |
|---|---|
| Spacing | `EcosiaSpacing` |
| Corner radius | `EcosiaBorders` |
| Typography | `EcosiaTypography` |

```swift
Text("Hello")
    .padding(EcosiaSpacing()._m)          // 16 pt
    .cornerRadius(EcosiaBorders()._l)     // 10 pt
```

## Layout

- Support iPhone portrait and landscape, iPad full screen, Split View and Stage Manager. Prefer stacks, `ViewThatFits` and the `Layout` protocol over fixed sizes; use `GeometryReader` only when you need the container size.
- Respect safe areas and keep focused fields and primary actions visible above the keyboard.
- Support Dark Mode, Dynamic Type, VoiceOver and Reduce Motion.

## Naming

Follow the Swift API Design Guidelines: `lowerCamelCase` for properties (including new `static let` constants), functions and cases; `UpperCamelCase` for types. Existing public names such as the `EcosiaColor` palette (`EcosiaColor.Gray10`) stay as they are. Booleans read as assertions (`isLoading`, `hasContent`, `shouldShow`).

## Logging and Errors

- Log with `EcosiaLogger` (`.debug`, `.info`, `.warning`, `.error`). Use `.error` for error conditions.
- Never log personal or sensitive user data.
- Show users a friendly message for network failures, and fall back gracefully when a non-critical call fails.

## Analytics

- Instrument at the UI or view model layer only.
- Use `Analytics.shared` and follow the event patterns in `firefox-ios/Ecosia/Analytics/Analytics.Values.swift`.
- Track user actions, not internal system events. Changes must not alter existing events for new or upgrading users.
