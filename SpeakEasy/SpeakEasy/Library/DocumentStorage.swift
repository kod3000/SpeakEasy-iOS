//
//  DocumentStorage.swift
//  SpeakEasy
//

import Foundation
import PDFKit

/// What `DocumentStorage` learned about a PDF while adding it.
nonisolated struct StoredPDF: Sendable, Equatable {
    let fileName: String
    let pageCount: Int
    let embeddedTitle: String?
}

/// Keeps the library's PDF files in one folder, each under a generated name.
nonisolated struct DocumentStorage: Sendable {
    let directory: URL

    static let standard = DocumentStorage(
        directory: URL.applicationSupportDirectory.appending(path: "Library", directoryHint: .isDirectory)
    )

    func fileURL(for fileName: String) -> URL {
        directory.appending(path: fileName, directoryHint: .notDirectory)
    }

    /// Checks that `source` is a PDF Speak Easy can read, then copies or moves it into the library.
    @concurrent
    func store(_ source: URL, moving: Bool) async throws -> StoredPDF {
        try storeNow(source, moving: moving)
    }

    /// The synchronous form of `store`, for callers already off the main thread.
    func storeNow(_ source: URL, moving: Bool) throws -> StoredPDF {
        guard Self.hasPDFHeader(at: source), let pdf = PDFDocument(url: source) else {
            throw ImportError.notAPDF
        }
        if pdf.isLocked, !pdf.unlock(withPassword: "") {
            throw ImportError.passwordProtected
        }
        guard pdf.pageCount > 0 else { throw ImportError.empty }

        let title = Self.usefulTitle(pdf.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String)
        let pageCount = pdf.pageCount

        let manager = FileManager.default
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileName = UUID().uuidString + ".pdf"
        let destination = fileURL(for: fileName)
        if moving {
            try manager.moveItem(at: source, to: destination)
        } else {
            try manager.copyItem(at: source, to: destination)
        }
        return StoredPDF(fileName: fileName, pageCount: pageCount, embeddedTitle: title)
    }

    func delete(_ fileName: String) {
        try? FileManager.default.removeItem(at: fileURL(for: fileName))
    }

    /// True when the file starts like a PDF. Checked before PDFKit parses anything.
    static func hasPDFHeader(at url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        guard let head = try? handle.read(upToCount: 1024) else { return false }
        return head.range(of: Data("%PDF-".utf8)) != nil
    }

    /// The title stored inside a PDF, unless it is empty or a leftover such as "Microsoft Word - draft.docx".
    static func usefulTitle(_ raw: String?) -> String? {
        guard let title = raw?.trimmingCharacters(in: .whitespacesAndNewlines), title.count >= 3 else { return nil }
        let lower = title.lowercased()
        let junkPrefixes = ["untitled", "microsoft word", "microsoft powerpoint", "slide 1"]
        let junkSuffixes = [".pdf", ".doc", ".docx", ".ppt", ".pptx", ".tex", ".dvi", ".indd"]
        if junkPrefixes.contains(where: lower.hasPrefix) || junkSuffixes.contains(where: lower.hasSuffix) {
            return nil
        }
        return title
    }

    /// A readable name made from a file name: "deep_learning-notes.pdf" becomes "deep learning-notes".
    static func displayName(fromFileName name: String) -> String {
        var base = name
        if base.lowercased().hasSuffix(".pdf") {
            base = String(base.dropLast(4))
        }
        base = base
            .replacingOccurrences(of: "_", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return base.isEmpty ? String(localized: "Untitled PDF") : base
    }
}
