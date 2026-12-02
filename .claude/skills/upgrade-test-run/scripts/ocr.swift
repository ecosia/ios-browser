// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

// Prints the text Vision finds in a screenshot, one line per text block, top to bottom:
//   <center x> TAB <center y> TAB <width> TAB <height> TAB <text>
// in device points (the image is scaled to <points width>), so a line's center is a tap target.
//
// Usage: ocr <png> <points width> [languages, default de-DE,en-US]
// Built and cached by screen.sh; don't call it directly.
import AppKit
import Foundation
import Vision

let args = CommandLine.arguments
guard args.count >= 3, let pointsWidth = Double(args[2]),
      let image = NSImage(contentsOfFile: args[1]),
      let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    FileHandle.standardError.write("usage: ocr <png> <points width> [languages]\n".data(using: .utf8)!)
    exit(64)
}
let languages = args.count > 3 ? args[3].split(separator: ",").map(String.init) : ["de-DE", "en-US"]
let scale = pointsWidth / Double(cgImage.width)
let width = Double(cgImage.width) * scale
let height = Double(cgImage.height) * scale

let request = VNRecognizeTextRequest()
request.recognitionLevel = .accurate
request.recognitionLanguages = languages
request.usesLanguageCorrection = false

do {
    try VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
} catch {
    FileHandle.standardError.write("ocr failed: \(error)\n".data(using: .utf8)!)
    exit(2)
}

struct Block { let x, y, w, h: Double; let text: String }
let blocks: [Block] = (request.results ?? []).compactMap { observation in
    guard let text = observation.topCandidates(1).first?.string else { return nil }
    let box = observation.boundingBox  // normalized, origin bottom-left
    return Block(
        x: box.midX * width,
        y: (1 - box.midY) * height,
        w: box.width * width,
        h: box.height * height,
        text: text
    )
}
for b in blocks.sorted(by: { abs($0.y - $1.y) > 6 ? $0.y < $1.y : $0.x < $1.x }) {
    print(String(format: "%.0f\t%.0f\t%.0f\t%.0f\t", b.x, b.y, b.w, b.h) + b.text)
}
