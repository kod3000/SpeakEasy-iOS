//
//  PlayerControls.swift
//  SpeakEasy
//

import SwiftUI

/// The player at the bottom of the reader: progress, play and pause, sentence skips, speed and sleep timer.
struct PlayerControls: View {
    let isCurrent: Bool
    let visiblePage: Int
    let pageCount: Int
    /// Saved progress, shown while this document isn't loaded in the player.
    let savedProgress: Double
    let onPlay: () -> Void
    let onChangePage: (Int) -> Void

    @Environment(SpeechController.self) private var speech
    @AppStorage(SpeechSettings.rateKey) private var rate = 1.0
    @State private var scrubPage: Double?

    private var isPlaying: Bool { isCurrent && speech.state == .playing }
    private var shownPage: Int { isCurrent ? speech.pageIndex : visiblePage }
    private var progress: Double { isCurrent ? speech.progress : savedProgress }

    var body: some View {
        VStack(spacing: 14) {
            if let notice {
                Text(notice)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .transition(.opacity)
            }

            if isCurrent, speech.pageIndex != visiblePage {
                Button {
                    onChangePage(visiblePage)
                    if speech.state == .paused { speech.resume() }
                } label: {
                    Label("Read from Page \(visiblePage + 1)", systemImage: "text.line.first.and.arrowtriangle.forward")
                        .font(.subheadline.weight(.semibold))
                }
                .glassButton()
            }

            scrubber

            HStack(spacing: 0) {
                speedMenu
                Spacer(minLength: 8)
                Button { speech.skipSentence(by: -1) } label: {
                    Image(systemName: "backward.fill")
                        .font(.title2)
                        .frame(width: 52, height: 52)
                }
                .disabled(!isCurrent)
                .accessibilityLabel("Previous sentence")
                Spacer(minLength: 8)
                playButton
                Spacer(minLength: 8)
                Button { speech.skipSentence(by: 1) } label: {
                    Image(systemName: "forward.fill")
                        .font(.title2)
                        .frame(width: 52, height: 52)
                }
                .disabled(!isCurrent)
                .accessibilityLabel("Next sentence")
                Spacer(minLength: 8)
                sleepMenu
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 14)
        .frame(maxWidth: 640)
        .glassPanel(cornerRadius: 32)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .animation(.snappy, value: notice)
        .animation(.snappy, value: isCurrent && speech.pageIndex != visiblePage)
    }

    private var notice: String? {
        guard !isCurrent, speech.documentID != nil else { return nil }
        return speech.notice
    }

    private var playButton: some View {
        Button(action: onPlay) {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 30, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 72, height: 72)
                .foregroundStyle(.white)
                .background(.tint, in: .circle)
                .shadow(color: .accentColor.opacity(0.35), radius: 12, y: 4)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: isPlaying)
        .accessibilityLabel(isPlaying ? "Pause" : (isCurrent ? "Resume reading" : "Read aloud"))
        .accessibilityIdentifier("playButton")
    }

    @ViewBuilder
    private var scrubber: some View {
        VStack(spacing: 4) {
            if pageCount > 1 {
                Slider(
                    value: Binding(
                        get: { scrubPage ?? (Double(shownPage) + (isCurrent ? (speech.page?.fraction(at: speech.wordRange?.location ?? 0) ?? 0) : 0)) },
                        set: { scrubPage = $0 }
                    ),
                    in: 0...Double(pageCount - 1) + 0.999,
                    onEditingChanged: { editing in
                        if !editing, let scrubPage {
                            onChangePage(Int(scrubPage.rounded(.down)))
                            self.scrubPage = nil
                        }
                    }
                )
                .accessibilityLabel("Page")
                .accessibilityValue("Page \(shownPage + 1) of \(pageCount)")
            } else {
                ProgressView(value: progress)
            }
            HStack {
                Text("Page \(Int((scrubPage ?? Double(shownPage)).rounded(.down)) + 1) of \(pageCount)")
                Spacer()
                Text(progress.formatted(.percent.precision(.fractionLength(0))))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
        }
    }

    private var speedMenu: some View {
        Menu {
            Picker("Speed", selection: $rate) {
                ForEach(SpeechSettings.rates, id: \.self) { value in
                    Text(SpeechSettings.label(for: value)).tag(value)
                }
            }
        } label: {
            Text(SpeechSettings.label(for: rate))
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .frame(minWidth: 48, minHeight: 44)
        }
        .accessibilityLabel("Speed")
        .accessibilityValue(SpeechSettings.label(for: rate))
    }

    private var sleepMenu: some View {
        Menu {
            Picker("Sleep Timer", selection: Binding(get: { speech.sleepTimer }, set: { speech.setSleepTimer($0) })) {
                Text("Off").tag(SpeechController.SleepTimer.off)
                ForEach([5, 10, 15, 30, 45, 60], id: \.self) { minutes in
                    Text("\(minutes) Minutes").tag(SpeechController.SleepTimer.minutes(minutes))
                }
                Text("End of Page").tag(SpeechController.SleepTimer.endOfPage)
            }
        } label: {
            VStack(spacing: 2) {
                Image(systemName: speech.sleepTimer == .off ? "moon.zzz" : "moon.zzz.fill")
                    .font(.title3)
                if let deadline = speech.sleepDeadline {
                    Text(timerInterval: Date.now...deadline, countsDown: true)
                        .font(.caption2.monospacedDigit())
                        .frame(maxWidth: 48)
                } else if speech.sleepTimer == .endOfPage {
                    Text("Page")
                        .font(.caption2)
                }
            }
            .foregroundStyle(speech.sleepTimer == .off ? AnyShapeStyle(.primary) : AnyShapeStyle(.tint))
            .frame(minWidth: 48, minHeight: 44)
        }
        .disabled(!isCurrent)
        .accessibilityLabel("Sleep timer")
    }
}
