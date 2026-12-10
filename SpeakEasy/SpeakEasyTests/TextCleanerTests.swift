//
//  TextCleanerTests.swift
//  SpeakEasyTests
//

import Testing
@testable import SpeakEasy

struct TextCleanerTests {
    let cleaner = TextCleaner()

    @Test func joinsWrappedLinesIntoOneParagraph() {
        let raw = "The quick brown fox\njumps over the\nlazy dog."
        #expect(cleaner.clean(raw) == "The quick brown fox jumps over the lazy dog.")
    }

    @Test func keepsParagraphBreaks() {
        let raw = "First paragraph\nends here.\n\nSecond one\nstarts here."
        #expect(cleaner.clean(raw) == "First paragraph ends here.\n\nSecond one starts here.")
    }

    @Test func mendsWordsHyphenatedAcrossLines() {
        #expect(cleaner.clean("an experi-\nment worked") == "an experiment worked")
        #expect(cleaner.clean("an experi- \n  ment worked") == "an experiment worked")
    }

    @Test func keepsRealHyphensAndCapitalisedContinuations() {
        #expect(cleaner.clean("a well-known result") == "a well-known result")
        #expect(cleaner.clean("Smith-\nJones") == "Smith- Jones")
    }

    @Test func removesNumericCitations() {
        let raw = "as shown before [3], and later [4, 7] and [12–15] or [2; 9]."
        #expect(cleaner.clean(raw) == "as shown before, and later and or.")
    }

    @Test func keepsCitationsWhenAsked() {
        let keeping = TextCleaner(removesCitations: false)
        #expect(keeping.clean("as shown [3].") == "as shown [3].")
    }

    @Test func leavesNonNumericBracketsAlone() {
        #expect(cleaner.clean("the value [x] and [see above]") == "the value [x] and [see above]")
    }

    @Test(arguments: ["12", "  7  ", "- 4 -", "Page 9", "page 120"])
    func dropsPageNumberLines(line: String) {
        #expect(cleaner.clean("Text before.\n\(line)\nText after.") == "Text before. Text after.")
    }

    @Test func keepsNumbersInsideSentences() {
        #expect(cleaner.clean("In 1969 we landed.\n42 people watched.") == "In 1969 we landed. 42 people watched.")
    }

    @Test func expandsLigaturesAndSoftHyphens() {
        #expect(cleaner.clean("ﬁrst ﬂoor, eﬃcient, co\u{00AD}operate") == "first floor, efficient, cooperate")
    }

    @Test func normalisesLineEndingsAndSpaces() {
        #expect(cleaner.clean("one\r\ntwo\rthree\u{00A0}four   five\t six") == "one two three four five six")
    }

    @Test func emptyAndBlankPagesBecomeEmpty() {
        #expect(cleaner.clean("") == "")
        #expect(cleaner.clean(" \n\n \t\n") == "")
        #expect(cleaner.clean("3\n") == "")
    }
}
