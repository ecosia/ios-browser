// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
@testable import Ecosia

final class EcosiaWallpaperManifestTests: XCTestCase {

    private var manifest = WallpaperManifest(items: [])

    override func setUpWithError() throws {
        try super.setUpWithError()
        manifest = try WallpaperFixtures.mockManifest
    }

    override func tearDown() {
        manifest = WallpaperManifest(items: [])
        super.tearDown()
    }

    private func item(_ path: String...) -> WallpaperManifestItem? {
        item(at: path)
    }

    private func image(_ path: String...) -> WallpaperManifestImage? {
        guard case .image(let image) = item(at: path) else { return nil }
        return image
    }

    private func item(at path: [String]) -> WallpaperManifestItem? {
        var items = manifest.items
        var found: WallpaperManifestItem?
        for id in path {
            guard let next = items.first(where: { $0.id == id }) else { return nil }
            found = next
            items = next.children
        }
        return found
    }

    func test_decode_keepsTopLevelOrderAndMixedDepths() {
        XCTAssertEqual(manifest.items.map(\.id), [
            "ecosia-projects", "abstract-nature", "winter-2026", "spring-2027", "summer-2026",
            "empty", "all-skipped", "top-level-image"
        ])
        guard case .image = item("top-level-image") else { return XCTFail("Expected a top-level image") }
    }

    func test_decode_readsAllImageFields() {
        let kenya = image("ecosia-projects", "africa", "kenya")

        XCTAssertEqual(kenya?.title, "kenya")
        XCTAssertEqual(kenya?.thumbnail, "ecosia-projects/africa/kenya/mobile/kenya_thumbnail.v1.webp")
        XCTAssertEqual(kenya?.phone.portrait, "ecosia-projects/africa/kenya/mobile/kenya_phone_portrait.v2.webp")
        XCTAssertEqual(kenya?.tablet.portrait, "ecosia-projects/africa/kenya/mobile/kenya_tablet_portrait.v1.webp")
        XCTAssertEqual(kenya?.tablet.landscape, "ecosia-projects/africa/kenya/mobile/kenya_tablet_landscape.v1.webp")
    }

    func test_decode_skipsUnknownTypesAndImagesWithoutThumbnailOrPhonePortrait() {
        guard case .folder(let africa) = item("ecosia-projects", "africa") else { return XCTFail("Expected Africa") }

        XCTAssertEqual(africa.items.map(\.id), ["kenya", "ethiopia"])
    }

    func test_decode_skipsNonObjectItemsWithoutFailingTheManifest() {
        XCTAssertNotNil(item("top-level-image"))
    }

    func test_decode_skipsItemsWithoutAnIDOrTitle() throws {
        let image = #""thumbnail": "t.webp", "phone": {"portrait": "p.webp"}"#
        let child = #"{"type": "image", "id": "inside", "title": "inside", "# + image + "}"
        let json = """
        {"items": [
          {"type": "image", "title": "no_id", \(image)},
          {"type": "image", "id": "no-title", \(image)},
          {"type": "image", "id": 7, "title": "numeric_id", \(image)},
          {"type": "folder", "title": "no_id", "items": [\(child)]},
          {"type": "folder", "id": "no-title", "items": [\(child)]},
          {"type": "image", "id": "kept", "title": "kept", \(image)}
        ]}
        """

        let manifest = try JSONDecoder().decode(WallpaperManifest.self, from: Data(json.utf8))

        XCTAssertEqual(manifest.items.map(\.id), ["kept"])
    }

    func test_decode_skipsImagesWhoseIDContainsASlash() throws {
        let ids = try decodedImageIDs(["kenya", "../kenya", "kenya/..", "a/b", "/"])

        XCTAssertEqual(ids, ["kenya"])
    }

    func test_decode_skipsImagesWhoseIDIsNotAFolderName() throws {
        let ids = try decodedImageIDs(["kenya", ".", "..", ""])

        XCTAssertEqual(ids, ["kenya"])
    }

    func test_decode_skipsImagesWhoseIDIsAFirefoxWallpaperFolderOrID() throws {
        let ids = try decodedImageIDs(["kenya", "thumbnails", "metadata", "fxDefault", "ecosia-default"])

        XCTAssertEqual(ids, ["kenya"])
    }

    func test_decode_keepsImagesWhoseIDOnlyResemblesAReservedOne() throws {
        let resembling = ["thumbnail", "my-thumbnails", "metadata-2", "fxdefault", "ecosia-default-2", "...", ".hidden", "Ken_ya 2"]

        let ids = try decodedImageIDs(resembling)

        XCTAssertEqual(ids, resembling)
    }

    func test_decode_skipsImagesWhoseIDContainsAPartFirefoxRemovesFromFolderNames() throws {
        let ids = try decodedImageIDs(["kenya", ".._portrait", "kenya_portrait", "kenya_landscape", "_iPad", "kenya_iPhone_portrait"])

        XCTAssertEqual(ids, ["kenya"])
    }

    func test_decode_keepsImagesWhoseIDOnlyResemblesAPartFirefoxRemoves() throws {
        let resembling = ["portrait", "kenya-portrait", "kenya_Portrait", "kenya_ipad", "kenya_thumbnail"]

        let ids = try decodedImageIDs(resembling)

        XCTAssertEqual(ids, resembling)
    }

    func test_decode_skipsImagesWithAnUnusableIDInsideFolders() throws {
        let images = ["kenya", "thumbnails", "../kenya"].map(imageJSON(id:)).joined(separator: ",")
        let json = #"{"items": [{"type": "folder", "id": "africa", "title": "t", "items": ["# + images + "]}]}"

        let manifest = try JSONDecoder().decode(WallpaperManifest.self, from: Data(json.utf8))

        XCTAssertEqual(manifest.items.images.map(\.id), ["kenya"])
    }

    func test_decode_keepsFoldersWhateverTheirID() throws {
        let json = #"{"items": [{"type": "folder", "id": "../africa_portrait", "title": "t", "items": ["# + imageJSON(id: "kenya") + "]}]}"

        let manifest = try JSONDecoder().decode(WallpaperManifest.self, from: Data(json.utf8))

        XCTAssertEqual(manifest.items.images.map(\.id), ["kenya"])
    }

    func test_decode_readsTheLogoTextColor() {
        XCTAssertEqual(image("ecosia-projects", "africa", "kenya")?.logoTextColor, 0xE8F5E9)
    }

    func test_decode_invalidLogoTextColorIsIgnoredAndTheImageStillShows() {
        let ethiopia = image("ecosia-projects", "africa", "ethiopia")

        XCTAssertNotNil(ethiopia)
        XCTAssertNil(ethiopia?.logoTextColor)
    }

    func test_decode_logoTextColorAcceptsOnlyHashAndSixHexDigits() throws {
        XCTAssertEqual(try logoTextColor("\"#e8f5e9\""), 0xE8F5E9)
        XCTAssertEqual(try logoTextColor("\"#000000\""), 0x000000)
        XCTAssertEqual(try logoTextColor("\"#FFFFFF\""), 0xFFFFFF)
        XCTAssertNil(try logoTextColor("\"E8F5E9\""))
        XCTAssertNil(try logoTextColor("\"#FFF\""))
        XCTAssertNil(try logoTextColor("\"#E8F5E9FF\""))
        XCTAssertNil(try logoTextColor("\"#-12345\""))
        XCTAssertNil(try logoTextColor("\"#+12345\""))
        XCTAssertNil(try logoTextColor("\"#GGGGGG\""))
        XCTAssertNil(try logoTextColor("\"#ＡＢＣ１２３\""))
        XCTAssertNil(try logoTextColor("\"0xE8F5E9\""))
        XCTAssertNil(try logoTextColor("\" #E8F5E9\""))
        XCTAssertNil(try logoTextColor("\"\""))
        XCTAssertNil(try logoTextColor("15267305"))
        XCTAssertNil(try logoTextColor("null"))
    }

    func test_decode_missingLogoTextColorIsNil() throws {
        XCTAssertNil(try decodeImage(#""phone": {"portrait": "p.webp"}"#)?.logoTextColor)
    }

    func test_decode_ignoresThePhoneLandscapeImage() {
        let kenya = image("ecosia-projects", "africa", "kenya")

        XCTAssertNil(kenya?.phone.landscape)
    }

    func test_decode_tabletFallsBackToPhone() {
        let ethiopia = image("ecosia-projects", "africa", "ethiopia")

        XCTAssertEqual(ethiopia?.tablet, WallpaperImageFiles(portrait: "ecosia-projects/africa/ethiopia/mobile/ethiopia_phone_portrait.v1.webp"))
    }

    func test_decode_tabletWithoutLandscapeHasNoLandscapeImage() {
        let spain = image("ecosia-projects", "europe", "spain")

        XCTAssertEqual(spain?.tablet, WallpaperImageFiles(portrait: "ecosia-projects/europe/spain/mobile/spain_tablet_portrait.v1.webp"))
    }

    func test_decode_tabletWithOnlyLandscapeKeepsItAndUsesThePhonePortrait() throws {
        let image = try decodeImage(#""phone": {"portrait": "p.webp"}, "tablet": {"landscape": "tl.webp"}"#)

        XCTAssertEqual(image?.tablet, WallpaperImageFiles(portrait: "p.webp", landscape: "tl.webp"))
    }

    func test_decode_readsAvailabilityOnFoldersAndImages() {
        let day = WallpaperFixtures.day

        XCTAssertEqual(item("winter-2026")?.available, WallpaperAvailability(from: day("2026-12-01"), until: day("2027-02-28")))
        XCTAssertEqual(item("spring-2027")?.available, WallpaperAvailability(from: day("2027-03-01")))
        XCTAssertEqual(item("summer-2026")?.available, WallpaperAvailability(until: day("2026-08-31")))
        XCTAssertEqual(image("abstract-nature", "first-snow")?.available, WallpaperAvailability(from: day("2026-12-01"), until: day("2026-12-31")))
        XCTAssertNil(item("abstract-nature")?.available)
    }

    func test_decode_skipsItemsWithMalformedAvailability() {
        XCTAssertNil(item("malformed-date"))
        XCTAssertNil(item("malformed-available"))
    }

    func test_decode_nullAvailabilitySkipsTheItem() throws {
        XCTAssertNil(try decodeImage(#""available": null, "phone": {"portrait": "p.webp"}"#))
    }

    func test_decode_skipsItemsWithAnInvertedAvailability() throws {
        let inverted = #""available": {"from": "2026-12-31", "until": "2026-12-01"}"#
        let json = #"{"items": ["#
            + #"{"type": "image", "id": "image", "title": "image", "thumbnail": "t.webp", "phone": {"portrait": "p.webp"}, "# + inverted + "},"
            + #"{"type": "folder", "id": "folder", "title": "folder", "# + inverted + #", "items": []},"#
            + #"{"type": "image", "id": "kept", "title": "kept", "thumbnail": "t.webp", "phone": {"portrait": "p.webp"}}"#
            + "]}"

        let manifest = try JSONDecoder().decode(WallpaperManifest.self, from: Data(json.utf8))

        XCTAssertEqual(manifest.items.map(\.id), ["kept"])
    }

    func test_decode_emptyAvailabilityOrUnknownKeysHaveNoLimit() throws {
        let empty = try decodeImage(#""available": {}, "phone": {"portrait": "p.webp"}"#)
        let unknownKeys = try decodeImage(#""available": {"starts": "2099-01-01"}, "phone": {"portrait": "p.webp"}"#)

        XCTAssertEqual(empty?.available, WallpaperAvailability())
        XCTAssertEqual(unknownKeys?.available, WallpaperAvailability())
    }

    func test_decode_emptyItemsIsAValidManifest() throws {
        let manifest = try JSONDecoder().decode(WallpaperManifest.self, from: Data(#"{"items": []}"#.utf8))

        XCTAssertTrue(manifest.items.isEmpty)
    }

    func test_decode_missingItemsFails() {
        XCTAssertThrowsError(try JSONDecoder().decode(WallpaperManifest.self, from: Data("{}".utf8)))
    }

    func test_filesForDevice_picksPhoneOrTablet() {
        let kenya = image("ecosia-projects", "africa", "kenya")

        XCTAssertEqual(kenya?.files(for: .phone), kenya?.phone)
        XCTAssertEqual(kenya?.files(for: .tablet), kenya?.tablet)
    }

    func test_decode_liveManifestShape() throws {
        let json = """
        {"items": [{"type": "folder", "id": "abstract-nature", "title": "abstract_nature", "items": [
          {"type": "image", "id": "wood", "title": "wood", "logoTextColor": "#000000",
           "thumbnail": "abstract-nature/wood/mobile/wood_thumbnail.v1.webp",
           "phone": {"portrait": "p.webp", "landscape": "l.webp"},
           "tablet": {"portrait": "tp.webp", "landscape": "tl.webp"}}]}]}
        """

        let manifest = try JSONDecoder().decode(WallpaperManifest.self, from: Data(json.utf8))

        XCTAssertEqual(manifest.items.first?.images.first?.tablet, WallpaperImageFiles(portrait: "tp.webp", landscape: "tl.webp"))
        XCTAssertEqual(manifest.items.first?.images.first?.logoTextColor, 0x000000)
    }

    /// The logo text colour of an image whose `logoTextColor` is the given JSON value; the image itself must decode.
    private func logoTextColor(_ jsonValue: String) throws -> Int? {
        let image = try decodeImage(#""logoTextColor": "# + jsonValue + #", "phone": {"portrait": "p.webp"}"#)
        return try XCTUnwrap(image).logoTextColor
    }
}

/// Decodes one top-level image with the given extra JSON fields, or `nil` if the manifest skips it.
private func decodeImage(_ fields: String) throws -> WallpaperManifestImage? {
    let json = #"{"items": [{"type": "image", "id": "kenya", "title": "kenya", "thumbnail": "t.webp", "# + fields + "}]}"
    return try JSONDecoder().decode(WallpaperManifest.self, from: Data(json.utf8)).items.images.first
}

/// Decodes top-level images with the given IDs and returns the IDs the manifest kept.
private func decodedImageIDs(_ ids: [String]) throws -> [String] {
    let json = #"{"items": ["# + ids.map(imageJSON(id:)).joined(separator: ",") + "]}"
    return try JSONDecoder().decode(WallpaperManifest.self, from: Data(json.utf8)).items.map(\.id)
}

private func imageJSON(id: String) -> String {
    #"{"type": "image", "id": "\#(id)", "title": "t", "thumbnail": "t.webp", "phone": {"portrait": "p.webp"}}"#
}

private extension WallpaperManifestItem {
    var children: [WallpaperManifestItem] {
        guard case .folder(let folder) = self else { return [] }
        return folder.items
    }
}
