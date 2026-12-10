//
//  TextCleaner.swift
//  SpeakEasy
//

import Foundation

/// Turns the raw text PDFKit extracts from a page into text that reads well aloud:
/// lines rejoined into paragraphs, hyphenated words mended, page numbers and
/// (optionally) citation markers removed.
nonisolated struct TextCleaner: Sendable {
    var removesCitations = true

    func clean(_ raw: String) -> String {
        var text = raw
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{00AD}", with: "") // soft hyphens
            .replacingOccurrences(of: "\u{00A0}", with: " ")
        for (ligature, letters) in Self.ligatures {
            text = text.replacingOccurrences(of: ligature, with: letters)
        }

        // Lines holding only a page number ("12", "- 12 -", "Page 12").
        text = text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { line in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                return trimmed.wholeMatch(of: /(?i)(?:page\s+)?[-–]?\s*\d{1,4}\s*[-–]?/) == nil
            }
            .joined(separator: "\n")

        // Words broken across lines: "experi-\nment" → "experiment".
        text = text.replacing(/(\p{L})-[ \t]*\n[ \t]*(\p{Ll})/) { match in
            "\(match.output.1)\(match.output.2)"
        }

        if removesCitations {
            // Numeric citations: [3], [3, 7], [12–15], [4; 9].
            text = text.replacing(/[ \t]*\[\d{1,3}(?:[ \t]*[,;–-][ \t]*\d{1,3})*\]/, with: "")
        }

        // A blank line separates paragraphs; a single line break only wraps a line.
        let paragraphs = text
            .split(separator: /\n[ \t]*\n\s*/)
            .map { paragraph in
                paragraph
                    .replacing(/\s+/, with: " ")
                    .trimmingCharacters(in: .whitespaces)
            }
            .filter { !$0.isEmpty }
        return paragraphs.joined(separator: "\n\n")
    }

    private static let ligatures: [(String, String)] = [
        ("\u{FB00}", "ff"), ("\u{FB01}", "fi"), ("\u{FB02}", "fl"),
        ("\u{FB03}", "ffi"), ("\u{FB04}", "ffl"), ("\u{FB05}", "st"), ("\u{FB06}", "st"),
    ]
}
