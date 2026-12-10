//
//  PDFThumbnail.swift
//  SpeakEasy
//

import PDFKit
import SwiftUI

/// The first page of a PDF, drawn small, with a placeholder while it renders.
struct PDFThumbnail: View {
    let url: URL
    var width: CGFloat = 46

    @State private var image: UIImage?

    private var height: CGFloat { width * 1.3 }

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle().fill(.quaternary)
                Image(systemName: "doc.text")
                    .font(.system(size: width * 0.35))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: width, height: height)
        .clipShape(.rect(cornerRadius: width * 0.12))
        .overlay {
            RoundedRectangle(cornerRadius: width * 0.12).strokeBorder(.separator, lineWidth: 0.5)
        }
        .accessibilityHidden(true)
        .task(id: url) {
            image = await ThumbnailCache.shared.thumbnail(for: url, width: width * 3)
        }
    }
}

/// Renders first-page thumbnails off the main thread and keeps them in memory.
nonisolated final class ThumbnailCache: Sendable {
    static let shared = ThumbnailCache()

    private nonisolated(unsafe) let cache = NSCache<NSString, UIImage>()

    @concurrent
    func thumbnail(for url: URL, width: CGFloat) async -> UIImage? {
        let key = "\(url.path())#\(Int(width))" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let page = PDFDocument(url: url)?.page(at: 0) else { return nil }
        let bounds = page.bounds(for: .cropBox)
        guard bounds.width > 0 else { return nil }
        let size = CGSize(width: width, height: width * bounds.height / bounds.width)
        let image = page.thumbnail(of: size, for: .cropBox)
        cache.setObject(image, forKey: key)
        return image
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}
