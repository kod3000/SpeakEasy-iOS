//
//  LibraryView.swift
//  SpeakEasy
//

import PDFKit
import SwiftData
import SwiftUI

/// The home screen: every PDF the user has added, with the one in progress first.
struct LibraryView: View {
    @Environment(\.modelContext) private var context
    @Environment(SpeechController.self) private var speech
    @Query(sort: \LibraryDocument.addedAt, order: .reverse) private var documents: [LibraryDocument]

    @AppStorage(SpeechSettings.rateKey) private var rate = 1.0
    @AppStorage(SpeechSettings.voiceKey) private var voice = ""
    @AppStorage(SpeechSettings.citationsKey) private var skipsCitations = true

    @State private var path: [LibraryDocument] = []
    @State private var search = ""
    @State private var showingImporter = false
    @State private var showingLinkSheet = false
    @State private var showingSettings = false
    @State private var renaming: LibraryDocument?
    @State private var renameText = ""
    @State private var errorMessage: String?
    @State private var importsRunning = 0

    private var sorted: [LibraryDocument] {
        documents.sorted { $0.recency > $1.recency }
    }

    private var filtered: [LibraryDocument] {
        search.isEmpty ? sorted : sorted.filter { $0.title.localizedStandardContains(search) }
    }

    /// The document to offer at the top, when nothing is playing.
    private var continueDocument: LibraryDocument? {
        guard search.isEmpty, !speech.isActive else { return nil }
        return sorted.first(where: \.isInProgress)
    }

    private var playingDocument: LibraryDocument? {
        guard speech.isActive, let id = speech.documentID else { return nil }
        return documents.first { $0.id == id }
    }

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationTitle(documents.isEmpty ? "" : String(localized: "Library"))
                .toolbar { toolbar }
                .toolbarColorScheme(documents.isEmpty ? .dark : nil, for: .navigationBar)
                .navigationDestination(for: LibraryDocument.self) { document in
                    ReaderView(document: document)
                }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let playingDocument, path.last?.id != playingDocument.id {
                MiniPlayer(document: playingDocument) { open(playingDocument) }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: speech.isActive)
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                Task { await importFiles(urls) }
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
        .sheet(isPresented: $showingLinkSheet) {
            AddLinkView { document in open(document) }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
        .alert("Rename", isPresented: isRenaming) {
            TextField("Title", text: $renameText)
            Button("Save") { saveRename() }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
        .alert("Couldn't Add PDF", isPresented: hasError, presenting: errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
        .overlay {
            if importsRunning > 0 {
                ProgressView("Adding PDF…")
                    .padding(24)
                    .glassPanel(cornerRadius: 20)
            }
        }
        .onOpenURL { url in
            Task { await importFiles([url]) }
        }
        .task { connectProgress() }
        .onChange(of: rate) { speech.settingsChanged() }
        .onChange(of: voice) { speech.settingsChanged() }
        .onChange(of: skipsCitations) { speech.settingsChanged() }
    }

    @ViewBuilder
    private var content: some View {
        if documents.isEmpty {
            EmptyLibraryView(
                onImport: { showingImporter = true },
                onLink: { showingLinkSheet = true }
            )
        } else {
            List {
                if let document = continueDocument {
                    Section("Continue Listening") {
                        ContinueCard(document: document) { listen(to: document) }
                    }
                }
                Section {
                    ForEach(filtered) { document in
                        NavigationLink(value: document) {
                            DocumentRow(
                                document: document,
                                isPlaying: speech.isReading(document.id) && speech.state == .playing
                            )
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { delete(document) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            Button { startRename(document) } label: {
                                Label("Rename", systemImage: "pencil")
                            }
                            .tint(.indigo)
                        }
                        .contextMenu { menu(for: document) }
                    }
                } header: {
                    if continueDocument != nil {
                        Text("All Documents")
                    }
                }
            }
            .searchable(text: $search, prompt: "Search your library")
            .overlay {
                if filtered.isEmpty, !search.isEmpty {
                    ContentUnavailableView.search(text: search)
                }
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { showingSettings = true } label: {
                Label("Settings", systemImage: "gearshape")
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button { showingImporter = true } label: {
                    Label("Choose from Files", systemImage: "folder")
                }
                Button { showingLinkSheet = true } label: {
                    Label("Download from a Link", systemImage: "link")
                }
            } label: {
                Label("Add PDF", systemImage: "plus")
            }
            .accessibilityIdentifier("addMenu")
        }
    }

    @ViewBuilder
    private func menu(for document: LibraryDocument) -> some View {
        Button { listen(to: document) } label: {
            Label(document.isInProgress ? "Continue Listening" : "Listen", systemImage: "play")
        }
        Button { startRename(document) } label: {
            Label("Rename", systemImage: "pencil")
        }
        ShareLink(item: document.fileURL, preview: SharePreview(document.title)) {
            Label("Share PDF", systemImage: "square.and.arrow.up")
        }
        Divider()
        Button(role: .destructive) { delete(document) } label: {
            Label("Delete", systemImage: "trash")
        }
    }

    // MARK: - Actions

    private func open(_ document: LibraryDocument) {
        path = [document]
    }

    private func listen(to document: LibraryDocument) {
        guard let pdf = PDFDocument(url: document.fileURL) else {
            errorMessage = String(localized: "“\(document.title)” can't be opened. The file may be missing or damaged.")
            return
        }
        speech.start(document, pdf: pdf)
        open(document)
    }

    private func delete(_ document: LibraryDocument) {
        if speech.documentID == document.id {
            speech.stop()
        }
        path.removeAll { $0.id == document.id }
        Library(context: context).delete(document)
    }

    private func startRename(_ document: LibraryDocument) {
        renameText = document.title
        renaming = document
    }

    private func saveRename() {
        let title = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        if let renaming, !title.isEmpty {
            renaming.title = title
        }
        renaming = nil
    }

    private func importFiles(_ urls: [URL]) async {
        importsRunning += 1
        defer { importsRunning -= 1 }
        var added: [LibraryDocument] = []
        var failures: [String] = []
        let library = Library(context: context)
        for url in urls {
            do {
                added.append(try await library.importFile(at: url))
            } catch {
                failures.append(urls.count > 1 ? "\(url.lastPathComponent): \(error.localizedDescription)" : error.localizedDescription)
            }
            // Files other apps send arrive in Documents/Inbox; the library keeps its own copy.
            if url.path().contains("/Documents/Inbox/") {
                try? FileManager.default.removeItem(at: url)
            }
        }
        if !failures.isEmpty {
            errorMessage = failures.joined(separator: "\n")
        }
        if added.count == 1, let document = added.first {
            open(document)
        }
    }

    /// Saves the reading position as the speech moves on, wherever the user is in the app.
    private func connectProgress() {
        speech.onProgress = { [context] id, page, offset, progress in
            guard let document = Library(context: context).document(withID: id) else { return }
            document.lastPageIndex = page
            document.lastOffset = offset
            document.progress = progress
        }
    }

    private var isRenaming: Binding<Bool> {
        Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })
    }

    private var hasError: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }
}

extension SpeechController {
    /// Starts reading a library document where the user left off, or from `page` when given.
    func start(_ document: LibraryDocument, pdf: PDFDocument, page: Int? = nil) {
        document.lastOpenedAt = .now
        let resumePage = document.isFinished ? 0 : document.lastPageIndex
        let startPage = page ?? resumePage
        let offset = startPage == resumePage && !document.isFinished ? document.lastOffset : 0
        start(pdf, id: document.id, title: document.title, page: min(startPage, max(pdf.pageCount - 1, 0)), offset: offset)
    }
}
