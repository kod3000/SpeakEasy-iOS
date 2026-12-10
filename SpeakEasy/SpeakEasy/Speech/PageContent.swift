//
//  PageContent.swift
//  SpeakEasy
//

import Foundation
import NaturalLanguage
import PDFKit

/// The readable text of one page, split into sentences.
nonisolated struct PageContent: Sendable, Equatable {
    struct Sentence: Sendable, Equatable, Identifiable {
        let id: Int
        /// The sentence's range in `PageContent.text` (UTF-16, as `NSString` counts).
        let range: NSRange
        let text: String
        let startsParagraph: Bool
    }

    let text: String
    let sentences: [Sentence]

    var isEmpty: Bool { sentences.isEmpty }
    var length: Int { (text as NSString).length }

    init(text: String) {
        self.text = text
        let ns = text as NSString
        var result: [Sentence] = []
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let raw = String(text[range])
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return true }
            let tokenRange = NSRange(range, in: text)
            let leading = raw.prefix(while: \.isWhitespace).utf16.count
            let location = tokenRange.location + leading
            let previousEnd = result.last.map { NSMaxRange($0.range) } ?? 0
            let gap = ns.substring(with: NSRange(location: previousEnd, length: location - previousEnd))
            result.append(Sentence(
                id: result.count,
                range: NSRange(location: location, length: trimmed.utf16.count),
                text: trimmed,
                startsParagraph: result.isEmpty || gap.contains("\n")
            ))
            return true
        }
        sentences = result
    }

    /// Reads and cleans one page of `pdf`.
    init(pdf: PDFDocument, pageIndex: Int, cleaner: TextCleaner) {
        self.init(text: cleaner.clean(pdf.page(at: pageIndex)?.string ?? ""))
    }

    /// The sentence that holds the character at `location`, or the one just before it.
    func sentenceIndex(containing location: Int) -> Int? {
        guard !sentences.isEmpty else { return nil }
        var low = 0
        var high = sentences.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if sentences[middle].range.location <= location {
                low = middle
            } else {
                high = middle - 1
            }
        }
        return low
    }

    /// How far through the page `offset` is, from 0 to 1.
    func fraction(at offset: Int) -> Double {
        guard length > 0 else { return 0 }
        return min(max(Double(offset) / Double(length), 0), 1)
    }
}
