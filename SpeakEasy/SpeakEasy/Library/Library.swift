//
//  Library.swift
//  SpeakEasy
//

import Foundation
import SwiftData

/// Adds and removes documents, keeping the files on disk and the records in step.
struct Library {
    let context: ModelContext
    var storage = DocumentStorage.standard
    var downloader = PDFDownloader()

    /// Copies a PDF the user picked, or one another app sent, into the library.
    func importFile(at url: URL) async throws -> LibraryDocument {
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped { url.stopAccessingSecurityScopedResource() }
        }
        let stored = try await storage.store(url, moving: false)
        return insert(stored, fallbackName: url.lastPathComponent, source: nil)
    }

    /// Downloads a PDF from a link. A link that is already in the library returns the existing document.
    func download(_ input: String) async throws -> LibraryDocument {
        let url = try PDFDownloader.address(from: input)
        let address: String? = url.absoluteString
        let existing = FetchDescriptor<LibraryDocument>(predicate: #Predicate { $0.sourceAddress == address })
        if let match = try? context.fetch(existing).first {
            return match
        }

        let (file, suggestedName) = try await downloader.download(url)
        do {
            let stored = try await storage.store(file, moving: true)
            return insert(stored, fallbackName: suggestedName ?? url.lastPathComponent, source: url.absoluteString)
        } catch {
            try? FileManager.default.removeItem(at: file)
            throw error
        }
    }

    func delete(_ document: LibraryDocument) {
        storage.delete(document.fileName)
        context.delete(document)
        try? context.save()
    }

    func document(withID id: UUID) -> LibraryDocument? {
        var descriptor = FetchDescriptor<LibraryDocument>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    @discardableResult
    func insert(_ stored: StoredPDF, fallbackName: String, source: String?, addedAt: Date = .now) -> LibraryDocument {
        let title = stored.embeddedTitle ?? DocumentStorage.displayName(fromFileName: fallbackName)
        let document = LibraryDocument(
            title: title,
            fileName: stored.fileName,
            pageCount: stored.pageCount,
            sourceAddress: source,
            addedAt: addedAt
        )
        context.insert(document)
        try? context.save()
        return document
    }
}
