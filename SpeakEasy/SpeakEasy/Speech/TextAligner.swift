//
//  TextAligner.swift
//  SpeakEasy
//

import Foundation

/// Lines cleaned text up with the raw page text PDFKit extracted, so a sentence in the
/// Listen view can be highlighted on the PDF page itself.
///
/// Cleaning only removes or reflows characters (line breaks, hyphens, page numbers,
/// citations), so the letters and digits of the cleaned text appear in the same order
/// in the raw text. The aligner walks both strings matching those characters.
nonisolated struct TextAligner: Sendable {
    /// For each UTF-16 offset in the cleaned text, the matching offset in the raw text.
    private let map: [Int?]

    init(cleaned: String, raw: String) {
        let clean = Array(cleaned.utf16)
        let source = Array(raw.utf16)
        var map = [Int?](repeating: nil, count: clean.count)
        var cursor = 0
        for index in clean.indices where Self.isWordCharacter(clean[index]) {
            let target = Self.folded(clean[index])
            var probe = cursor
            let limit = min(source.count, cursor + Self.lookahead)
            while probe < limit, !(Self.isWordCharacter(source[probe]) && Self.folded(source[probe]) == target) {
                probe += 1
            }
            if probe < limit {
                map[index] = probe
                cursor = probe + 1
            }
        }
        self.map = map
    }

    /// The raw-text range covering `range` of the cleaned text, from its first to its last matched character.
    func rawRange(for range: NSRange) -> NSRange? {
        let lower = max(range.location, 0)
        let upper = min(NSMaxRange(range), map.count)
        guard lower < upper else { return nil }
        guard let first = map[lower..<upper].lazy.compactMap({ $0 }).first,
              let last = map[lower..<upper].reversed().lazy.compactMap({ $0 }).first,
              last >= first
        else { return nil }
        return NSRange(location: first, length: last - first + 1)
    }

    /// How far ahead to look for a character before giving up on it. Long enough to step
    /// over a removed citation or page number, short enough not to jump to another sentence.
    private static let lookahead = 80

    private static func isWordCharacter(_ unit: UTF16.CodeUnit) -> Bool {
        guard let scalar = Unicode.Scalar(unit) else { return false }
        return scalar.properties.isAlphabetic || scalar.properties.numericType != nil
    }

    private static func folded(_ unit: UTF16.CodeUnit) -> UTF16.CodeUnit {
        (65...90).contains(unit) ? unit + 32 : unit
    }
}
