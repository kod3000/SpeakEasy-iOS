//
//  SettingsView.swift
//  SpeakEasy
//

import AVFoundation
import SwiftUI

/// Voice, speed and reading options, plus support links.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SpeechController.self) private var speech
    @AppStorage(SpeechSettings.rateKey) private var rate = 1.0
    @AppStorage(SpeechSettings.voiceKey) private var voice = ""
    @AppStorage(SpeechSettings.citationsKey) private var skipsCitations = true

    @State private var groups: [VoiceCatalog.Group] = []
    @State private var sampler = AVSpeechSynthesizer()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        LabeledContent("Speed", value: SpeechSettings.label(for: rate))
                        Slider(value: $rate, in: 0.5...3, step: 0.25) {
                            Text("Speed")
                        } minimumValueLabel: {
                            Image(systemName: "tortoise.fill").foregroundStyle(.secondary)
                        } maximumValueLabel: {
                            Image(systemName: "hare.fill").foregroundStyle(.secondary)
                        }
                        .accessibilityValue(SpeechSettings.label(for: rate))
                    }

                    Picker("Voice", selection: $voice) {
                        Text("Automatic").tag("")
                        ForEach(groups) { group in
                            Section(group.name) {
                                ForEach(group.voices, id: \.identifier) { option in
                                    VoiceLabel(voice: option).tag(option.identifier)
                                }
                            }
                        }
                    }
                    .pickerStyle(.navigationLink)

                    Button {
                        playSample()
                    } label: {
                        Label("Play a Sample", systemImage: "speaker.wave.2")
                    }
                    .disabled(speech.state == .playing)
                } header: {
                    Text("Voice & Speed")
                } footer: {
                    Text("Automatic picks a voice that matches each document's language. For more natural voices, download Enhanced or Premium voices in Settings › Accessibility › Read & Speak › Voices.")
                }

                Section {
                    Toggle("Skip Citation Numbers", isOn: $skipsCitations)
                } header: {
                    Text("Reading")
                } footer: {
                    Text("Leaves out references such as [4] or [7–9], so papers read smoothly. Page numbers are always skipped.")
                }

                Section("About") {
                    LabeledContent("Version", value: Self.version)
                    Link(destination: URL(string: "https://apps.kod.systems/app/speakeasy/support")!) {
                        Label("Help & Support", systemImage: "questionmark.circle")
                    }
                    Link(destination: URL(string: "https://apps.kod.systems/app/speakeasy/privacy")!) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { groups = VoiceCatalog.groups() }
            .onDisappear { sampler.stopSpeaking(at: .immediate) }
        }
    }

    private func playSample() {
        sampler.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: String(localized: "This is how your documents will sound in Speak Easy."))
        utterance.rate = SpeechSettings.utteranceRate(for: rate)
        if !voice.isEmpty {
            utterance.voice = AVSpeechSynthesisVoice(identifier: voice)
        } else {
            utterance.voice = VoiceCatalog.bestVoice(forLanguage: Locale.current.language.languageCode?.identifier ?? "en")
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        sampler.speak(utterance)
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}

private struct VoiceLabel: View {
    let voice: AVSpeechSynthesisVoice

    var body: some View {
        HStack {
            Text(voice.name)
            if let quality = VoiceCatalog.qualityLabel(voice) {
                Text(quality)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}
