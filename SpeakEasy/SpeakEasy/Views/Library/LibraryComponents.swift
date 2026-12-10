//
//  LibraryComponents.swift
//  SpeakEasy
//

import SwiftUI

/// One document in the library list.
struct DocumentRow: View {
    let document: LibraryDocument
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 14) {
            PDFThumbnail(url: document.fileURL)
            VStack(alignment: .leading, spacing: 4) {
                Text(document.title)
                    .font(.headline)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    if isPlaying {
                        Image(systemName: "waveform")
                            .symbolEffect(.variableColor.iterative, options: .repeating)
                            .foregroundStyle(.tint)
                            .accessibilityLabel("Playing")
                    }
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if document.isInProgress {
                    ProgressView(value: document.progress)
                        .frame(maxWidth: 180)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        var parts = [String(AttributedString(localized: "^[\(document.pageCount) page](inflect: true)").characters)]
        if document.isFinished {
            parts.append(String(localized: "Finished"))
        } else if document.isInProgress {
            parts.append(String(localized: "\(document.progress.formatted(.percent.precision(.fractionLength(0)))) listened"))
        }
        if let host = document.sourceHost {
            parts.append(host)
        }
        return parts.joined(separator: " · ")
    }
}

/// The large "pick up where you left off" card at the top of the library.
struct ContinueCard: View {
    let document: LibraryDocument
    let onListen: () -> Void

    var body: some View {
        Button(action: onListen) {
            HStack(spacing: 16) {
                PDFThumbnail(url: document.fileURL, width: 64)
                VStack(alignment: .leading, spacing: 6) {
                    Text(document.title)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text("Page \(document.lastPageIndex + 1) of \(document.pageCount)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    ProgressView(value: document.progress)
                        .frame(maxWidth: 320)
                }
                Spacer(minLength: 0)
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 44))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.tint)
            }
            .padding(.vertical, 6)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Continue listening to \(document.title)")
        .accessibilityValue("Page \(document.lastPageIndex + 1) of \(document.pageCount)")
        .accessibilityIdentifier("continueCard")
    }
}

/// The bar above the bottom edge while a document is being read and its reader isn't on screen.
struct MiniPlayer: View {
    @Environment(SpeechController.self) private var speech
    let document: LibraryDocument
    let onOpen: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Button(action: onOpen) {
                    HStack(spacing: 12) {
                        PDFThumbnail(url: document.fileURL, width: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(document.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            Text("Page \(speech.pageIndex + 1) of \(speech.pageCount)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open \(document.title)")

                Button { speech.togglePlayPause() } label: {
                    Image(systemName: speech.state == .playing ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(speech.state == .playing ? "Pause" : "Resume")

                Button { speech.stop() } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 36, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop reading")
            }
            ProgressView(value: speech.progress)
                .progressViewStyle(.linear)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .glassPanel(cornerRadius: 24)
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }
}

/// The first-run screen, before any PDF has been added.
struct EmptyLibraryView: View {
    let onImport: () -> Void
    let onLink: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 0)
            Image("LogoEasy")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 280)
                // The logo sits on a dark square; fade its edges into the starfield.
                .mask(RadialGradient(colors: [.black, .black, .clear], center: .center, startRadius: 0, endRadius: 140))
                .accessibilityLabel("Speak Easy")
            Text("Your PDFs, read aloud.")
                .font(.title.weight(.bold))
                .multilineTextAlignment(.center)
            Text("Add a paper, a manual or a book and listen anywhere, even with your screen locked.")
                .font(.body)
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
            Spacer(minLength: 0)
            VStack(spacing: 12) {
                Button(action: onImport) {
                    Label("Choose a PDF", systemImage: "folder")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .prominentGlassButton()
                .accessibilityIdentifier("choosePDF")

                Button(action: onLink) {
                    Label("Download from a Link", systemImage: "link")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .glassButton()
                .accessibilityIdentifier("downloadLink")
            }
            .controlSize(.large)
            .frame(maxWidth: 420)
        }
        .foregroundStyle(.white)
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Image("Backdrop")
                .resizable()
                .scaledToFill()
                .overlay(LinearGradient(
                    colors: [.black.opacity(0.15), .black.opacity(0.55), .black.opacity(0.9)],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .ignoresSafeArea()
                .accessibilityHidden(true)
        }
        .environment(\.colorScheme, .dark)
    }
}
