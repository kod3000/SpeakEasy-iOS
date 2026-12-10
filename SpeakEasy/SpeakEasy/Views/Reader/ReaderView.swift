//
//  ReaderView.swift
//  SpeakEasy
//

import PDFKit
import SwiftUI

/// One document: its text as sentences (Listen) or its pages (Page), with the player below.
struct ReaderView: View {
    enum Mode: String {
        case listen, page
    }

    @Bindable var document: LibraryDocument

    @Environment(SpeechController.self) private var speech
    @AppStorage("reader.mode") private var mode: Mode = .listen
    @AppStorage(SpeechSettings.citationsKey) private var skipsCitations = true

    @State private var pdf: PDFDocument?
    @State private var failed = false
    @State private var visiblePage = 0
    @State private var browsedContent: PageContent?
    @State private var showingSettings = false
    @State private var showingGoTo = false
    @State private var goToText = ""
    @State private var renameText = ""
    @State private var showingRename = false

    private var isCurrent: Bool { speech.isReading(document.id) }
    private var pageCount: Int { pdf?.pageCount ?? document.pageCount }

    /// The text for the page on screen: the live page while reading it, otherwise the browsed page.
    private var content: PageContent? {
        if isCurrent, speech.pageIndex == visiblePage { return speech.page }
        return browsedContent
    }

    private var highlight: ListenView.Highlight? {
        if isCurrent, speech.pageIndex == visiblePage, let index = speech.sentenceIndex {
            return .init(sentence: index, word: speech.wordRange, isLive: true)
        }
        if !isCurrent, document.isInProgress, visiblePage == document.lastPageIndex,
           let index = browsedContent?.sentenceIndex(containing: document.lastOffset) {
            return .init(sentence: index, word: nil, isLive: false)
        }
        return nil
    }

    /// The sentence being read, for highlighting in Page mode.
    private var spokenOnPage: PDFKitView.Spoken? {
        guard isCurrent, let page = speech.page, let index = speech.sentenceIndex,
              page.sentences.indices.contains(index) else { return nil }
        return .init(pageIndex: speech.pageIndex, text: page.text, range: page.sentences[index].range)
    }

    var body: some View {
        Group {
            if let pdf {
                switch mode {
                case .listen:
                    ListenView(
                        content: content,
                        pageIndex: visiblePage,
                        pageCount: pageCount,
                        highlight: highlight,
                        onSelect: read(from:),
                        onChangePage: changePage
                    )
                case .page:
                    PDFKitView(document: pdf, pageIndex: $visiblePage, spoken: spokenOnPage)
                        .ignoresSafeArea(edges: .bottom)
                }
            } else if failed {
                ContentUnavailableView {
                    Label("Can't Open This PDF", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("The file is missing or damaged. Delete it from your library and add it again.")
                }
            } else {
                ProgressView()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if pdf != nil {
                PlayerControls(
                    isCurrent: isCurrent,
                    visiblePage: visiblePage,
                    pageCount: pageCount,
                    savedProgress: document.progress,
                    onPlay: play,
                    onChangePage: changePage
                )
            }
        }
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .sheet(isPresented: $showingSettings) { SettingsView() }
        .alert("Go to Page", isPresented: $showingGoTo) {
            TextField("Page number", text: $goToText)
                .keyboardType(.numberPad)
            Button("Go") {
                if let number = Int(goToText), (1...pageCount).contains(number) {
                    changePage(number - 1)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Enter a page from 1 to \(pageCount).")
        }
        .alert("Rename", isPresented: $showingRename) {
            TextField("Title", text: $renameText)
            Button("Save") {
                let title = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !title.isEmpty { document.title = title }
            }
            Button("Cancel", role: .cancel) {}
        }
        .task { load() }
        .task(id: BrowseKey(page: visiblePage, skipsCitations: skipsCitations, loaded: pdf != nil)) {
            loadBrowsedContent()
        }
        .onChange(of: speech.pageIndex) { _, page in
            if isCurrent { visiblePage = page }
        }
        .onChange(of: isCurrent) { _, current in
            if current { visiblePage = speech.pageIndex }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                withAnimation(.snappy) { mode = mode == .listen ? .page : .listen }
            } label: {
                Label(
                    mode == .listen ? "Show Pages" : "Show Text",
                    systemImage: mode == .listen ? "doc.richtext" : "text.alignleft"
                )
            }
            .accessibilityIdentifier("modeToggle")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button { showingSettings = true } label: {
                    Label("Voice & Speed", systemImage: "person.wave.2")
                }
                Button {
                    goToText = ""
                    showingGoTo = true
                } label: {
                    Label("Go to Page…", systemImage: "arrow.right.doc.on.clipboard")
                }
                Button {
                    renameText = document.title
                    showingRename = true
                } label: {
                    Label("Rename…", systemImage: "pencil")
                }
                ShareLink(item: document.fileURL, preview: SharePreview(document.title)) {
                    Label("Share PDF", systemImage: "square.and.arrow.up")
                }
            } label: {
                Label("More", systemImage: "ellipsis")
            }
        }
    }

    // MARK: - Actions

    private func load() {
        guard pdf == nil else { return }
        let loaded: PDFDocument
        if speech.documentID == document.id, let shared = speech.pdf {
            loaded = shared
        } else if let opened = PDFDocument(url: document.fileURL) {
            if opened.isLocked { opened.unlock(withPassword: "") }
            loaded = opened
        } else {
            failed = true
            return
        }
        visiblePage = isCurrent ? speech.pageIndex : min(document.lastPageIndex, max(loaded.pageCount - 1, 0))
        document.lastOpenedAt = .now
        if document.pageCount != loaded.pageCount {
            document.pageCount = loaded.pageCount
        }
        pdf = loaded
    }

    private func loadBrowsedContent() {
        guard let pdf, !(isCurrent && speech.pageIndex == visiblePage && speech.page != nil) || browsedContent == nil else { return }
        browsedContent = PageContent(pdf: pdf, pageIndex: visiblePage, cleaner: TextCleaner(removesCitations: skipsCitations))
    }

    /// The play button: resumes this document if it is loaded, otherwise starts from the page on screen.
    private func play() {
        guard let pdf else { return }
        if isCurrent {
            if speech.pageIndex != visiblePage {
                speech.goToPage(visiblePage)
                if speech.state == .paused { speech.resume() }
            } else {
                speech.togglePlayPause()
            }
            return
        }
        let resumesSavedPlace = visiblePage == document.lastPageIndex && !document.isFinished
        speech.start(document, pdf: pdf, page: resumesSavedPlace ? nil : visiblePage)
    }

    private func read(from sentence: PageContent.Sentence) {
        guard let pdf else { return }
        if isCurrent, speech.pageIndex == visiblePage {
            speech.jump(toOffset: sentence.range.location)
        } else {
            document.lastOpenedAt = .now
            speech.start(pdf, id: document.id, title: document.title, page: visiblePage, offset: sentence.range.location)
        }
    }

    private func changePage(_ index: Int) {
        guard (0..<pageCount).contains(index) else { return }
        if isCurrent {
            speech.goToPage(index)
        }
        visiblePage = index
    }

    private struct BrowseKey: Equatable {
        let page: Int
        let skipsCitations: Bool
        let loaded: Bool
    }
}
