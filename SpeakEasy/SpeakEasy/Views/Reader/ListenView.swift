//
//  ListenView.swift
//  SpeakEasy
//

import SwiftUI

/// The page's text as a column of sentences. The sentence being read is bright, with its
/// spoken word in the accent colour, and the view follows it down the page.
struct ListenView: View {
    struct Highlight: Equatable {
        let sentence: Int
        /// The spoken word, as a range in the page text.
        let word: NSRange?
        /// False for a saved place that isn't being read right now.
        let isLive: Bool
    }

    let content: PageContent?
    let pageIndex: Int
    let pageCount: Int
    let highlight: Highlight?
    let onSelect: (PageContent.Sentence) -> Void
    let onChangePage: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    pageHeader
                        .id("top")
                        .padding(.bottom, 12)

                    if let content {
                        if content.isEmpty {
                            ContentUnavailableView {
                                Label("No Text on This Page", systemImage: "text.page.slash")
                            } description: {
                                Text("This page is a picture of text, so there's nothing to read aloud. Reading skips pages like this.")
                            }
                            .padding(.top, 40)
                        } else {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(content.sentences) { sentence in
                                    SentenceView(
                                        sentence: sentence,
                                        emphasis: emphasis(for: sentence),
                                        word: highlight?.sentence == sentence.id ? highlight?.word : nil
                                    )
                                    .padding(.top, sentence.startsParagraph && sentence.id > 0 ? 26 : 10)
                                    .id(sentence.id)
                                    .onTapGesture { onSelect(sentence) }
                                    .accessibilityAddTraits(.isButton)
                                    .accessibilityHint("Reads aloud from this sentence")
                                }
                            }
                            nextPageButton
                        }
                    } else {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.top, 60)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 32)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.immediately)
            .onChange(of: highlight?.sentence) { _, sentence in
                guard let sentence, highlight?.isLive == true else { return }
                scroll(proxy, to: sentence)
            }
            .onChange(of: pageIndex) {
                proxy.scrollTo("top", anchor: .top)
            }
            .onAppear {
                if let sentence = highlight?.sentence {
                    proxy.scrollTo(sentence, anchor: UnitPoint(x: 0.5, y: 0.3))
                }
            }
        }
    }

    private var pageHeader: some View {
        HStack {
            Button { onChangePage(pageIndex - 1) } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 44, height: 44)
            }
            .disabled(pageIndex == 0)
            .accessibilityLabel("Previous page")

            Spacer()
            Text("Page \(pageIndex + 1) of \(pageCount)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(pageIndex)))
            Spacer()

            Button { onChangePage(pageIndex + 1) } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 44, height: 44)
            }
            .disabled(pageIndex >= pageCount - 1)
            .accessibilityLabel("Next page")
        }
        .font(.body.weight(.semibold))
    }

    @ViewBuilder
    private var nextPageButton: some View {
        if pageIndex < pageCount - 1 {
            Button { onChangePage(pageIndex + 1) } label: {
                Label("Page \(pageIndex + 2)", systemImage: "arrow.down")
                    .font(.subheadline.weight(.semibold))
            }
            .glassButton()
            .frame(maxWidth: .infinity)
            .padding(.top, 36)
        }
    }

    private func emphasis(for sentence: PageContent.Sentence) -> SentenceView.Emphasis {
        guard let highlight else { return .plain }
        if sentence.id == highlight.sentence {
            return highlight.isLive ? .current : .bookmark
        }
        return highlight.isLive && sentence.id < highlight.sentence ? .spoken : .plain
    }

    private func scroll(_ proxy: ScrollViewProxy, to sentence: Int) {
        if reduceMotion {
            proxy.scrollTo(sentence, anchor: UnitPoint(x: 0.5, y: 0.3))
        } else {
            withAnimation(.smooth(duration: 0.5)) {
                proxy.scrollTo(sentence, anchor: UnitPoint(x: 0.5, y: 0.3))
            }
        }
    }
}

/// One sentence in the Listen view.
struct SentenceView: View {
    enum Emphasis: Equatable {
        /// Being read now.
        case current
        /// Where listening stopped last time.
        case bookmark
        /// Already read on this page.
        case spoken
        case plain
    }

    let sentence: PageContent.Sentence
    let emphasis: Emphasis
    let word: NSRange?

    @ScaledMetric(relativeTo: .title3) private var barWidth: CGFloat = 3

    var body: some View {
        Text(attributed)
            // One weight for every state, so a sentence never re-flows as reading moves on.
            .font(.title3.weight(.semibold))
            .lineSpacing(4)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 14)
            .overlay(alignment: .leading) {
                if emphasis == .current || emphasis == .bookmark {
                    Capsule()
                        .fill(.tint.opacity(emphasis == .current ? 1 : 0.5))
                        .frame(width: barWidth)
                        .transition(.opacity)
                }
            }
            .contentShape(.rect)
            .animation(.easeOut(duration: 0.2), value: emphasis)
    }

    private var foreground: AnyShapeStyle {
        switch emphasis {
        case .current, .bookmark: AnyShapeStyle(.primary)
        case .spoken: AnyShapeStyle(.tertiary)
        case .plain: AnyShapeStyle(.secondary)
        }
    }

    private var attributed: AttributedString {
        var text = AttributedString(sentence.text)
        guard emphasis == .current, let word else { return text }
        let local = NSRange(location: word.location - sentence.range.location, length: word.length)
        guard local.location >= 0,
              let stringRange = Range(local, in: sentence.text),
              let range = Range(stringRange, in: text)
        else { return text }
        text[range].foregroundColor = .accentColor
        return text
    }
}
