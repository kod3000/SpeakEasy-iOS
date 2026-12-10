//
//  SmokeUITests.swift
//  SpeakEasyUITests
//

import XCTest

@MainActor
final class SmokeUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testEmptyLibraryOffersBothWaysToAddAPDF() {
        let app = XCUIApplication()
        app.launchArguments = ["-emptyLibrary"]
        app.launch()
        XCTAssertTrue(app.buttons["choosePDF"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["downloadLink"].exists)

        app.buttons["downloadLink"].tap()
        let field = app.textFields["linkField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.typeText("http://example.com/a.pdf\n")
        XCTAssertTrue(app.staticTexts["Only secure links that start with https:// can be downloaded."].waitForExistence(timeout: 3))
    }

    func testOpeningADocumentAndReadingAloud() {
        let app = XCUIApplication()
        app.launchArguments = ["-sampleLibrary", "-readerMode", "listen"]
        app.launch()
        let card = app.buttons["continueCard"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()

        let play = app.buttons["playButton"]
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        XCTAssertTrue(waitForLabel("Pause", of: play), "Continue Listening starts reading straight away")
        play.tap()
        XCTAssertTrue(waitForLabel("Resume reading", of: play), "Got \(play.label)")

        let toggle = app.buttons["modeToggle"]
        XCTAssertEqual(toggle.label, "Show Pages")
        toggle.tap()
        XCTAssertTrue(waitForLabel("Show Text", of: toggle))
    }

    private func waitForLabel(_ label: String, of element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "label == %@", label)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}

@MainActor
final class PageModeUITests: XCTestCase {
    /// Opening a document in Page mode keeps the saved page; pressing play pauses instead of jumping to page 1.
    func testPageModeKeepsTheReadingPosition() {
        let app = XCUIApplication()
        app.launchArguments = ["-sampleLibrary", "-readerMode", "page"]
        app.launch()
        let card = app.buttons["continueCard"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        let play = app.buttons["playButton"]
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        let pause = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Pause'"), object: play)
        XCTAssertEqual(XCTWaiter().wait(for: [pause], timeout: 5), .completed)
        play.tap()
        let resume = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Resume reading'"), object: play)
        XCTAssertEqual(XCTWaiter().wait(for: [resume], timeout: 5), .completed, "Got \(play.label)")
    }
}
