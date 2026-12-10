//
//  PageContentTests.swift
//  SpeakEasyTests
//

import Foundation
import Testing
@testable import SpeakEasy

struct PageContentTests {
    @Test func splitsSentencesWithRangesIntoTheText() {
        let content = PageContent(text: "Dr. Smith arrived. He sat down! Was it late?")
        #expect(content.sentences.map(\.text) == ["Dr. Smith arrived.", "He sat down!", "Was it late?"])
        let ns = content.text as NSString
        for sentence in content.sentences {
            #expect(ns.substring(with: sentence.range) == sentence.text)
        }
    }

    @Test func marksParagraphStarts() {
        let content = PageContent(text: "One. Two.\n\nThree.")
        #expect(content.sentences.map(\.startsParagraph) == [true, false, true])
    }

    @Test func findsTheSentenceForAnOffset() {
        let content = PageContent(text: "Alpha beta. Gamma delta. Epsilon.")
        #expect(content.sentenceIndex(containing: 0) == 0)
        #expect(content.sentenceIndex(containing: 5) == 0)
        #expect(content.sentenceIndex(containing: 12) == 1)
        #expect(content.sentenceIndex(containing: 11) == 0)
        #expect(content.sentenceIndex(containing: 999) == 2)
    }

    @Test func rangesCountUTF16LikeTheSynthesizer() {
        let content = PageContent(text: "Café au lait. 🌙 Night falls.")
        let ns = content.text as NSString
        #expect(content.sentences.count == 2)
        #expect(ns.substring(with: content.sentences[1].range) == "🌙 Night falls.")
    }

    @Test func emptyTextHasNoSentences() {
        let content = PageContent(text: "")
        #expect(content.isEmpty)
        #expect(content.sentenceIndex(containing: 0) == nil)
        #expect(content.fraction(at: 10) == 0)
    }

    @Test func fractionIsClamped() {
        let content = PageContent(text: "0123456789")
        #expect(content.fraction(at: 5) == 0.5)
        #expect(content.fraction(at: -3) == 0)
        #expect(content.fraction(at: 50) == 1)
    }
}
