// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

final class AboutHomeHandler: InternalSchemeResponse {
    static let path = "about/home"

    // Return a blank page, the webview delegate will look at the current URL and load the home panel based on that
    func response(forRequest request: URLRequest, useOldErrorPage: Bool = false) -> (URLResponse, Data)? {
        guard let url = request.url else { return nil }
        let response = InternalSchemeHandler.response(forUrl: url)
        // Blank page with a color matching the background of the panels which
        // is displayed for a split-second until the panel shows.
        let html = """
            <!DOCTYPE html>
            <html>
              <body></body>
            </html>
        """
        guard let data = html.data(using: .utf8) else { return nil }
        return (response, data)
    }
}

final class AboutLicenseHandler: InternalSchemeResponse {
    static let path = "about/license"

    func response(forRequest request: URLRequest, useOldErrorPage: Bool = false) -> (URLResponse, Data)? {
        guard let url = request.url else { return nil }
        let response = InternalSchemeHandler.response(forUrl: url)
        /* Ecosia: Style the generated acknowledgements page, which has no viewport or CSS
        guard let path = Bundle.main.path(forResource: "Licenses", ofType: "html"),
              let html = try? String(contentsOfFile: path, encoding: .utf8),
              let data = html.data(using: .utf8)
        else { return nil }
         */
        guard let path = Bundle.main.path(forResource: "Licenses", ofType: "html"),
              let html = try? String(contentsOfFile: path, encoding: .utf8),
              let data = html.replacingOccurrences(of: "</head>", with: "\(Self.ecosiaStyle)</head>").data(using: .utf8)
        else { return nil }

        return (response, data)
    }

    // Ecosia: Readable text on a phone, in the spirit of main's hand-written Licenses page
    private static let ecosiaStyle = """
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
        body { font-family: -apple-system, sans-serif; margin: 16px; overflow-wrap: break-word; }
        h2 { margin: 24px 0 8px; }
        pre { font-size: 12px; white-space: pre-wrap; }
        </style>
        """
}
