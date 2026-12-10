//
//  TextAlignerTests.swift
//  SpeakEasyTests
//

import Foundation
import Testing
@testable import SpeakEasy

struct TextAlignerTests {
    /// Cleans `raw`, finds `sentence` in the cleaned text and returns the raw text it maps back to.
    private func rawText(of sentence: String, in raw: String, cleaner: TextCleaner = TextCleaner()) -> String? {
        let cleaned = cleaner.clean(raw)
        let range = (cleaned as NSString).range(of: sentence)
        guard range.location != NSNotFound,
              let rawRange = TextAligner(cleaned: cleaned, raw: raw).rawRange(for: range) else { return nil }
        return (raw as NSString).substring(with: rawRange)
    }

    @Test func mapsASentenceAcrossWrappedLines() {
        let raw = "First line here.\nThe second sentence\nwraps onto a new line. Last."
        #expect(rawText(of: "The second sentence wraps onto a new line.", in: raw) == "The second sentence\nwraps onto a new line")
    }

    @Test func mapsAcrossAHyphenatedBreak() {
        let raw = "We ran an experi-\nment today. It worked."
        #expect(rawText(of: "We ran an experiment today.", in: raw) == "We ran an experi-\nment today")
    }

    @Test func stepsOverRemovedCitationsAndPageNumbers() {
        let raw = "Intro text.\n12\nPrior work [4, 7] showed this clearly. Next."
        #expect(rawText(of: "Prior work showed this clearly.", in: raw) == "Prior work [4, 7] showed this clearly")
    }

    @Test func handlesUnicodeText() {
        let raw = "Le café était fermé. 🌙 La nuit tombe."
        #expect(rawText(of: "La nuit tombe.", in: raw) == "La nuit tombe")
    }

    @Test func emptyOrOutOfRangeGivesNil() {
        let aligner = TextAligner(cleaned: "abc", raw: "abc")
        #expect(aligner.rawRange(for: NSRange(location: 5, length: 3)) == nil)
        #expect(aligner.rawRange(for: NSRange(location: 0, length: 0)) == nil)
        #expect(TextAligner(cleaned: "", raw: "").rawRange(for: NSRange(location: 0, length: 1)) == nil)
    }
}
