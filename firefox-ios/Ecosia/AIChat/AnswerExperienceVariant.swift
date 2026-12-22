// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

/// An approach to showing AI Chat that is being explored and compared, selectable in the debug settings.
/// Prototype only: see `firefox-ios/EcosiaAIChat/explorations/01-hide-bars.md`.
public enum AnswerExperienceVariant: String, CaseIterable {
    /// AI Chat is shown like any other page.
    case off
    /// Focused chat: the browser chrome is hidden while AI Chat is shown.
    case hideBars
    /// Focused chat, plus a page patch that hides AI Chat's own header.
    case hideBarsWithPagePatch
    /// Focused chat, with AI Chat drawing its own floating header (Doris prototype, needs the web branch).
    case hideBarsWithWebHeader

    public static let didChangeNotification = Notification.Name("AnswerExperienceVariantDidChange")
    private static let storageKey = "AnswerExperienceVariant"

    public static var current: AnswerExperienceVariant {
        get {
            UserDefaults.standard.string(forKey: storageKey).flatMap(AnswerExperienceVariant.init(rawValue:)) ?? .off
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: storageKey)
            NotificationCenter.default.post(name: didChangeNotification, object: nil)
        }
    }

    public var title: String {
        switch self {
        case .off: return "Off"
        case .hideBars: return "Hide bars"
        case .hideBarsWithPagePatch: return "Hide bars + page patch"
        case .hideBarsWithWebHeader: return "Hide bars + web header"
        }
    }

    public var hidesBrowserChrome: Bool {
        self != .off
    }

    /// Whether the bottom toolbar stays in focused chat. AI Chat's own floating header then stands in for the
    /// native pill, so the pill isn't shown.
    public var keepsNavigationToolbar: Bool {
        self == .hideBarsWithWebHeader
    }

    /// Whether a script runs in AI Chat pages, which also moves the native pill to the top right.
    public var hasPagePatch: Bool {
        pageScriptSource != nil
    }

    public var pageScriptSource: String? {
        switch self {
        case .off, .hideBars: return nil
        case .hideBarsWithPagePatch: return Self.pagePatchScriptSource
        case .hideBarsWithWebHeader: return Self.webHeaderScriptSource
        }
    }

    /// Where AI Chat and Ecosia searches load from instead of the environment's site: the web prototype needs its
    /// PR preview, and the AI Overview hands over to AI Chat only within one site.
    public var webPreviewRoot: URL? {
        self == .hideBarsWithWebHeader ? URL(string: "https://core-36104.www.ecosia-dev.xyz") : nil
    }

    /// Turns on the AI Overview with its AI Chat follow-up on the preview, which a PR preview doesn't by default:
    /// for every search, and outside the ads test (cs-3337), whose control group gets no overview.
    public var webPreviewSearchItems: [URLQueryItem] {
        guard webPreviewRoot != nil else { return [] }
        return [
            URLQueryItem(name: "feature-aie-ai-overviews", value: "aio_enabled"),
            URLQueryItem(name: "feature-force-ai-overviews", value: "enabled"),
            URLQueryItem(name: "feature-cs-3337-aio-ads-impact", value: "control"),
            URLQueryItem(name: "feature-ai-chat-available", value: "enabled"),
            URLQueryItem(name: "feature-cs-3285-aio-v2-release", value: "enabled"),
            URLQueryItem(name: "feature-cs-aio-january-release", value: "enabled"),
        ]
    }

    /// Whether a tab is shown as focused chat. The web view's URL wins: it already holds a load that hasn't committed.
    public static func isFocusedChat(tabURL: URL?,
                                     webViewURL: URL?,
                                     variant: AnswerExperienceVariant = .current) -> Bool {
        variant.hidesBrowserChrome && (webViewURL ?? tabURL)?.isEcosiaAIChat == true
    }

    /// Whether switching variants changes the page script, so open AI Chat pages need reloading.
    public static func needsPagePatchRefresh(from old: AnswerExperienceVariant,
                                             to new: AnswerExperienceVariant) -> Bool {
        old.pageScriptSource != new.pageScriptSource
    }

    /// The page patch: stands in for removing AI Chat's header in the web product.
    /// Runs at document start in the main frame of every page, and applies only on AI Chat paths,
    /// including path changes made without a page load.
    public static let pagePatchScriptSource = """
    (function () {
      if (window.__ecosiaAnswerExperiencePagePatch) { return; }
      window.__ecosiaAnswerExperiencePagePatch = true;
      // Hide the site header (logo, seed counter, search tabs), and move chat history to the left, next to
      // new chat, so the native close button can sit top-right as in the mockup.
      var css = '[data-test-id="main-header-content"] { display: none !important; }' +
        '.mobile__header { justify-content: flex-start !important; gap: 8px; }' +
        '.mobile__header-end { order: -1; }';
      var style = document.createElement('style');
      style.id = 'ecosia-answer-experience-page-patch';
      style.textContent = css;
      function isAIChat() { return location.pathname.indexOf('/ai-chat') === 0; }
      function update() {
        var root = document.head || document.documentElement;
        if (isAIChat()) {
          if (!style.isConnected && root) { root.appendChild(style); }
        } else if (style.isConnected) {
          style.remove();
        }
      }
      ['pushState', 'replaceState'].forEach(function (name) {
        var original = history[name];
        history[name] = function () {
          var result = original.apply(this, arguments);
          update();
          return result;
        };
      });
      window.addEventListener('popstate', update);
      update();
    })();
    """

    /// Tells AI Chat it is shown as focused chat, so it swaps its site header for floating buttons.
    /// Same timing and path rules as the page patch.
    public static let webHeaderScriptSource = """
    (function () {
      if (window.__ecosiaAnswerExperienceWebHeader) { return; }
      window.__ecosiaAnswerExperienceWebHeader = true;
      function update() {
        var isAIChat = location.pathname.indexOf('/ai-chat') === 0;
        document.documentElement.classList.toggle('ais-app-focus', isAIChat);
      }
      ['pushState', 'replaceState'].forEach(function (name) {
        var original = history[name];
        history[name] = function () {
          var result = original.apply(this, arguments);
          update();
          return result;
        };
      });
      window.addEventListener('popstate', update);
      update();
    })();
    """
}
