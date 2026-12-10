//
//  ImportTests.swift
//  SpeakEasyTests
//

import Foundation
import SwiftData
import Testing
import UIKit
@testable import SpeakEasy

struct AddressTests {
    @Test func addsHTTPSWhenMissing() throws {
        #expect(try PDFDownloader.address(from: "arxiv.org/pdf/1706.03762").absoluteString == "https://arxiv.org/pdf/1706.03762")
    }

    @Test func trimsWhitespace() throws {
        #expect(try PDFDownloader.address(from: "  https://example.com/a.pdf \n").absoluteString == "https://example.com/a.pdf")
    }

    @Test func acceptsLinksWithoutAPDFExtension() throws {
        #expect(try PDFDownloader.address(from: "https://example.com/download?id=7").host() == "example.com")
    }

    @Test func rejectsPlainHTTP() {
        #expect(throws: ImportError.insecureAddress) { try PDFDownloader.address(from: "http://example.com/a.pdf") }
    }

    @Test(arguments: ["", "   ", "not a link", "ftp://example.com/a.pdf", "https://localhost/a.pdf", "file:///etc/hosts"])
    func rejectsInvalidAddresses(input: String) {
        #expect(throws: ImportError.invalidAddress) { try PDFDownloader.address(from: input) }
    }
}

struct DocumentStorageTests {
    let storage: DocumentStorage
    let scratch: URL

    init() throws {
        scratch = FileManager.default.temporaryDirectory.appending(path: "SpeakEasyTests-\(UUID().uuidString)")
        storage = DocumentStorage(directory: scratch.appending(path: "Library"))
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    @Test func storesAPDFUnderAGeneratedName() throws {
        let source = try makePDF(named: "../../escape.pdf", pages: 3, title: "Orbital Mechanics")
        let stored = try storage.storeNow(source, moving: false)
        #expect(stored.pageCount == 3)
        #expect(stored.embeddedTitle == "Orbital Mechanics")
        #expect(stored.fileName.hasSuffix(".pdf"))
        #expect(!stored.fileName.contains("/"))
        #expect(FileManager.default.fileExists(atPath: storage.fileURL(for: stored.fileName).path()))
        #expect(storage.fileURL(for: stored.fileName).deletingLastPathComponent().standardizedFileURL == storage.directory.standardizedFileURL)
        #expect(FileManager.default.fileExists(atPath: source.path()), "Copying keeps the original")
    }

    @Test func movingRemovesTheTemporaryFile() throws {
        let source = try makePDF(named: "download.pdf", pages: 1, title: nil)
        _ = try storage.storeNow(source, moving: true)
        #expect(!FileManager.default.fileExists(atPath: source.path()))
    }

    @Test func rejectsFilesThatAreNotPDFs() throws {
        let html = scratch.appending(path: "error.pdf")
        try Data("<html><body>Not found</body></html>".utf8).write(to: html)
        #expect(throws: ImportError.notAPDF) { try storage.storeNow(html, moving: false) }
    }

    @Test func deleteRemovesTheFile() throws {
        let stored = try storage.storeNow(try makePDF(named: "a.pdf", pages: 1, title: nil), moving: true)
        storage.delete(stored.fileName)
        #expect(!FileManager.default.fileExists(atPath: storage.fileURL(for: stored.fileName).path()))
    }

    @Test(arguments: [
        ("Orbital Mechanics", "Orbital Mechanics"),
        ("  Spaced  ", "Spaced"),
        ("Microsoft Word - draft.docx", nil),
        ("untitled", nil),
        ("paper.pdf", nil),
        ("ab", nil),
    ] as [(String, String?)])
    func picksUsefulEmbeddedTitles(raw: String, expected: String?) {
        #expect(DocumentStorage.usefulTitle(raw) == expected)
    }

    @Test func makesDisplayNamesFromFileNames() {
        #expect(DocumentStorage.displayName(fromFileName: "deep_learning-notes.pdf") == "deep learning-notes")
        #expect(DocumentStorage.displayName(fromFileName: ".pdf") == "Untitled PDF")
    }

    private func makePDF(named name: String, pages: Int, title: String?) throws -> URL {
        let folder = scratch.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: (name as NSString).lastPathComponent)
        let format = UIGraphicsPDFRendererFormat()
        if let title {
            format.documentInfo = [kCGPDFContextTitle as String: title]
        }
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792), format: format)
        try renderer.writePDF(to: url) { context in
            for page in 1...pages {
                context.beginPage()
                NSString(string: "Page \(page). Some text to read aloud.").draw(at: CGPoint(x: 72, y: 72), withAttributes: nil)
            }
        }
        return url
    }
}

@MainActor
struct LibraryTests {
    @Test func insertUsesTheEmbeddedTitleOrTheFileName() throws {
        let container = try ModelContainer(for: LibraryDocument.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let library = Library(context: container.mainContext)
        let titled = library.insert(StoredPDF(fileName: "a.pdf", pageCount: 2, embeddedTitle: "Real Title"), fallbackName: "x.pdf", source: nil)
        let untitled = library.insert(StoredPDF(fileName: "b.pdf", pageCount: 1, embeddedTitle: nil), fallbackName: "lecture_notes.pdf", source: "https://www.example.org/l.pdf")
        #expect(titled.title == "Real Title")
        #expect(untitled.title == "lecture notes")
        #expect(untitled.sourceHost == "example.org")
        #expect(library.document(withID: titled.id)?.fileName == "a.pdf")
    }

    @Test func progressFlags() {
        let document = LibraryDocument(title: "T", fileName: "t.pdf", pageCount: 4)
        #expect(!document.isInProgress && !document.isFinished)
        document.progress = 0.5
        #expect(document.isInProgress)
        document.progress = 1
        #expect(document.isFinished && !document.isInProgress)
    }
}

struct SpeechSettingsTests {
    @Test func normalSpeedIsTheSystemDefault() {
        #expect(SpeechSettings.utteranceRate(for: 1) == 0.5)
    }

    @Test func ratesRiseWithSpeedAndStayInRange() {
        let values = SpeechSettings.rates.map(SpeechSettings.utteranceRate(for:))
        #expect(values == values.sorted())
        #expect(Set(values).count == values.count)
        #expect(values.allSatisfy { (0...1).contains($0) })
    }

    @Test func loadsDefaultsWhenNothingIsSaved() throws {
        let defaults = try #require(UserDefaults(suiteName: "SpeechSettingsTests-\(UUID().uuidString)"))
        #expect(SpeechSettings.load(from: defaults) == SpeechSettings())
        defaults.set(1.5, forKey: SpeechSettings.rateKey)
        defaults.set("", forKey: SpeechSettings.voiceKey)
        defaults.set(false, forKey: SpeechSettings.citationsKey)
        #expect(SpeechSettings.load(from: defaults) == SpeechSettings(rate: 1.5, voiceIdentifier: nil, skipsCitations: false))
    }

    @Test func labels() {
        #expect(SpeechSettings.label(for: 1) == "1×")
        #expect(SpeechSettings.label(for: 1.25) == "1.25×")
    }
}
