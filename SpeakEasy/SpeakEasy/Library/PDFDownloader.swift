//
//  PDFDownloader.swift
//  SpeakEasy
//

import Foundation

/// Downloads PDFs from the web into temporary files.
nonisolated struct PDFDownloader: Sendable {
    static let maximumBytes = 300 * 1_024 * 1_024

    var session: URLSession = .shared

    /// Turns what the user typed or pasted into a secure web address.
    /// "arxiv.org/pdf/1706.03762" becomes "https://arxiv.org/pdf/1706.03762".
    static func address(from input: String) throws -> URL {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(where: \.isWhitespace) else { throw ImportError.invalidAddress }
        if !text.contains("://") {
            text = "https://" + text
        }
        guard let components = URLComponents(string: text),
              let scheme = components.scheme?.lowercased(),
              let host = components.host, host.contains("."),
              let url = components.url
        else {
            throw ImportError.invalidAddress
        }
        if scheme == "http" { throw ImportError.insecureAddress }
        guard scheme == "https" else { throw ImportError.invalidAddress }
        return url
    }

    /// Downloads `url` to a temporary file that the caller then owns.
    @concurrent
    func download(_ url: URL) async throws -> (file: URL, suggestedName: String?) {
        let temporary: URL
        let response: URLResponse
        do {
            (temporary, response) = try await session.download(from: url)
        } catch let error as URLError {
            switch error.code {
            case .cancelled: throw CancellationError()
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed: throw ImportError.offline
            default: throw ImportError.network(error.localizedDescription)
            }
        }

        let manager = FileManager.default
        let file = manager.temporaryDirectory.appending(path: UUID().uuidString + ".pdf")
        try manager.moveItem(at: temporary, to: file)

        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            try? manager.removeItem(at: file)
            throw ImportError.server(status: http.statusCode)
        }
        let size = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        if size > Self.maximumBytes {
            try? manager.removeItem(at: file)
            throw ImportError.tooLarge
        }
        return (file, response.suggestedFilename)
    }
}
