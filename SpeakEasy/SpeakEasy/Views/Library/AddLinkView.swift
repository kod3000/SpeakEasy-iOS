//
//  AddLinkView.swift
//  SpeakEasy
//

import SwiftData
import SwiftUI

/// Downloads a PDF from a web address into the library.
struct AddLinkView: View {
    var onAdded: (LibraryDocument) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var address = ""
    @State private var download: Task<Void, Never>?
    @State private var error: String?
    @FocusState private var focused: Bool

    private var isDownloading: Bool { download != nil }
    private var canDownload: Bool {
        !isDownloading && !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://example.com/paper.pdf", text: $address)
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .focused($focused)
                        .onSubmit(start)
                        .disabled(isDownloading)
                        .accessibilityIdentifier("linkField")
                    PasteButton(payloadType: String.self) { strings in
                        if let first = strings.first {
                            address = first
                        }
                    }
                    .disabled(isDownloading)
                } footer: {
                    Text("Paste a link to a PDF. Speak Easy keeps a copy on this device, so you can listen offline.")
                }

                if let error {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }

                if isDownloading {
                    Section {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Downloading…")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Download PDF")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        download?.cancel()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Download", action: start)
                        .disabled(!canDownload)
                }
            }
            .interactiveDismissDisabled(isDownloading)
            .onAppear { focused = true }
        }
    }

    private func start() {
        guard canDownload else { return }
        error = nil
        focused = false
        download = Task {
            defer { download = nil }
            do {
                let document = try await Library(context: context).download(address)
                dismiss()
                onAdded(document)
            } catch is CancellationError {
                // The user cancelled.
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
