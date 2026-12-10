//
//  ScreenshotUITests.swift
//  SpeakEasyUITests
//
//  Captures the App Store screenshots. Skipped unless SPEAKEASY_SCREENSHOT_DIR is set
//  (pass TEST_RUNNER_SPEAKEASY_SCREENSHOT_DIR=/path to xcodebuild).
//

import XCTest

@MainActor
final class ScreenshotUITests: XCTestCase {
    private var directory: URL!

    override func setUp() async throws {
        guard let path = ProcessInfo.processInfo.environment["SPEAKEASY_SCREENSHOT_DIR"], !path.isEmpty else {
            throw XCTSkip("Set SPEAKEASY_SCREENSHOT_DIR to capture screenshots.")
        }
        directory = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        continueAfterFailure = false
    }

    func test01Library() {
        let app = launch()
        XCTAssertTrue(app.buttons["continueCard"].waitForExistence(timeout: 5))
        snap(app, "01-library")
    }

    func test02Listening() {
        let app = launch()
        app.buttons["continueCard"].tap()
        XCTAssertTrue(app.buttons["playButton"].waitForExistence(timeout: 5))
        sleep(4)
        snap(app, "02-listening")
    }

    func test03Pages() {
        let app = launch(mode: "page")
        app.buttons["continueCard"].tap()
        XCTAssertTrue(app.buttons["playButton"].waitForExistence(timeout: 5))
        sleep(3)
        snap(app, "03-pages")
    }

    func test04Settings() {
        let app = launch()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        sleep(1)
        snap(app, "04-settings")
    }

    func test05Welcome() {
        let app = XCUIApplication()
        app.launchArguments = ["-emptyLibrary"]
        app.launch()
        XCTAssertTrue(app.buttons["choosePDF"].waitForExistence(timeout: 5))
        snap(app, "05-welcome")
    }

    func test06AddLink() {
        let app = XCUIApplication()
        app.launchArguments = ["-emptyLibrary"]
        app.launch()
        app.buttons["downloadLink"].tap()
        let field = app.textFields["linkField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("arxiv.org/pdf/1706.03762")
        snap(app, "06-add-link")
    }

    private func launch(mode: String = "listen") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-sampleLibrary", "-readerMode", mode]
        app.launch()
        return app
    }

    private func snap(_ app: XCUIApplication, _ name: String) {
        let screenshot = app.screenshot()
        try? screenshot.pngRepresentation.write(to: directory.appending(path: "\(name).png"))
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
