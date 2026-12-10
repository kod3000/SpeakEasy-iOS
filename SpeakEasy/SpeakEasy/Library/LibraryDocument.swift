//
//  LibraryDocument.swift
//  SpeakEasy
//

import Foundation
import SwiftData

/// A PDF in the user's library. The file itself lives in `DocumentStorage`; only its
/// name is stored here, so the record survives app updates that move the app's container.
@Model
final class LibraryDocument {
    @Attribute(.unique) var id: UUID
    var title: String
    /// File name inside `DocumentStorage` (a UUID, never a name taken from the source).
    var fileName: String
    /// The web address the PDF was downloaded from, if any.
    var sourceAddress: String?
    var addedAt: Date
    var lastOpenedAt: Date?
    var pageCount: Int
    /// Where listening stopped: a page index and a character offset in that page's cleaned text.
    var lastPageIndex: Int
    var lastOffset: Int
    /// How far through the document listening has got, from 0 to 1.
    var progress: Double

    init(title: String, fileName: String, pageCount: Int, sourceAddress: String? = nil, addedAt: Date = .now) {
        self.id = UUID()
        self.title = title
        self.fileName = fileName
        self.sourceAddress = sourceAddress
        self.addedAt = addedAt
        self.pageCount = pageCount
        self.lastPageIndex = 0
        self.lastOffset = 0
        self.progress = 0
    }

    var fileURL: URL { DocumentStorage.standard.fileURL(for: fileName) }

    /// The most recent of when it was opened or added, for sorting.
    var recency: Date { max(lastOpenedAt ?? addedAt, addedAt) }

    var isFinished: Bool { progress >= 0.999 }
    var isInProgress: Bool { progress > 0.001 && !isFinished }

    /// The host name a downloaded document came from, such as "arxiv.org".
    var sourceHost: String? {
        guard let sourceAddress, let host = URL(string: sourceAddress)?.host() else { return nil }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
