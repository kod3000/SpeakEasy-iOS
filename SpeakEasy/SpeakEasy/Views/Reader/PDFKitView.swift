//
//  PDFKitView.swift
//  SpeakEasy
//

import PDFKit
import SwiftUI

/// PDFKit's page view, kept in step with a page index in both directions, with the
/// sentence being read highlighted on the page.
struct PDFKitView: UIViewRepresentable {
    /// A sentence being read: its page, that page's cleaned text, and its range in that text.
    struct Spoken: Equatable {
        let pageIndex: Int
        let text: String
        let range: NSRange
    }

    let document: PDFDocument
    @Binding var pageIndex: Int
    var spoken: Spoken?

    func makeUIView(context: Context) -> PagingPDFView {
        let view = PagingPDFView()
        view.document = document
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.pageShadowsEnabled = true
        view.backgroundColor = .secondarySystemBackground
        view.initialPageIndex = pageIndex
        context.coordinator.observe(view)
        return view
    }

    func updateUIView(_ view: PagingPDFView, context: Context) {
        context.coordinator.pageIndex = $pageIndex
        if view.document !== document {
            view.document = document
        }
        guard view.isSettled else {
            view.initialPageIndex = pageIndex
            return
        }
        if let target = document.page(at: pageIndex),
           view.currentPage.map({ document.index(for: $0) }) != pageIndex {
            view.go(to: target)
        }
        context.coordinator.highlight(spoken, in: view)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(pageIndex: $pageIndex)
    }

    final class Coordinator: NSObject {
        var pageIndex: Binding<Int>
        private var observer: (any NSObjectProtocol)?
        private var shown: Spoken?
        private var aligner: (page: Int, text: String, aligner: TextAligner)?

        /// Highlights the sentence on its page and scrolls it into view if that page is the one on screen.
        func highlight(_ spoken: Spoken?, in view: PDFView) {
            guard spoken != shown else { return }
            shown = spoken
            guard let spoken, let document = view.document, let page = document.page(at: spoken.pageIndex) else {
                view.highlightedSelections = nil
                return
            }
            if aligner?.page != spoken.pageIndex || aligner?.text != spoken.text {
                aligner = (spoken.pageIndex, spoken.text, TextAligner(cleaned: spoken.text, raw: page.string ?? ""))
            }
            guard let rawRange = aligner?.aligner.rawRange(for: spoken.range),
                  let selection = page.selection(for: rawRange)
            else {
                view.highlightedSelections = nil
                return
            }
            selection.color = UIColor.tintColor.withAlphaComponent(0.28)
            view.highlightedSelections = [selection]

            guard let current = view.currentPage, document.index(for: current) == spoken.pageIndex else { return }
            let bounds = selection.bounds(for: page)
            let onScreen = view.convert(bounds, from: page)
            let comfortable = view.bounds.inset(by: view.safeAreaInsets).insetBy(dx: 0, dy: 60)
            if !comfortable.contains(onScreen) {
                view.go(to: bounds.insetBy(dx: 0, dy: -120), on: page)
            }
        }

        init(pageIndex: Binding<Int>) {
            self.pageIndex = pageIndex
        }

        func observe(_ view: PagingPDFView) {
            observer = NotificationCenter.default.addObserver(forName: .PDFViewPageChanged, object: view, queue: .main) { [weak self, weak view] _ in
                MainActor.assumeIsolated {
                    // Before its first layout PDFView reports page 0, which is not where the reader is.
                    guard let self, let view, view.isSettled,
                          let page = view.currentPage, let document = view.document else { return }
                    let index = document.index(for: page)
                    if self.pageIndex.wrappedValue != index {
                        self.pageIndex.wrappedValue = index
                    }
                }
            }
        }
    }
}

/// A PDFView that opens at a chosen page once it has a size, and says when it has.
final class PagingPDFView: PDFView {
    var initialPageIndex = 0
    private(set) var isSettled = false

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !isSettled, bounds.width > 0, bounds.height > 0 else { return }
        if let page = document?.page(at: initialPageIndex) {
            go(to: page)
        }
        isSettled = true
    }
}
