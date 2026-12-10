//
//  VoiceCatalog.swift
//  SpeakEasy
//

import AVFoundation
import Foundation

/// Finds the installed voices worth offering, and the best one for a language.
nonisolated enum VoiceCatalog {
    struct Group: Identifiable {
        let id: String
        let name: String
        let voices: [AVSpeechSynthesisVoice]
    }

    /// Installed voices, leaving out novelty voices, grouped by language with the user's own language first.
    static func groups(locale: Locale = .current) -> [Group] {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter(isOffered)
        let byLanguage = Dictionary(grouping: voices, by: \.language)
        let preferred = AVSpeechSynthesisVoice.currentLanguageCode()
        let preferredBase = preferred.split(separator: "-").first.map(String.init) ?? preferred

        return byLanguage
            .map { code, voices in
                Group(
                    id: code,
                    name: locale.localizedString(forIdentifier: code) ?? code,
                    voices: voices.sorted(by: isBetter)
                )
            }
            .sorted { lhs, rhs in
                let lhsRank = rank(lhs.id, preferred: preferred, base: preferredBase)
                let rhsRank = rank(rhs.id, preferred: preferred, base: preferredBase)
                return lhsRank != rhsRank ? lhsRank < rhsRank : lhs.name < rhs.name
            }
    }

    /// The best installed voice for a language code such as "en" or "fr", preferring the user's own region.
    static func bestVoice(forLanguage language: String) -> AVSpeechSynthesisVoice? {
        let current = AVSpeechSynthesisVoice.currentLanguageCode()
        let candidates = AVSpeechSynthesisVoice.speechVoices()
            .filter(isOffered)
            .filter { $0.language == language || $0.language.hasPrefix(language + "-") }
        if current.hasPrefix(language), let regional = candidates.filter({ $0.language == current }).sorted(by: isBetter).first {
            return regional
        }
        return candidates.sorted(by: isBetter).first
    }

    static func qualityLabel(_ voice: AVSpeechSynthesisVoice) -> String? {
        switch voice.quality {
        case .premium: String(localized: "Premium")
        case .enhanced: String(localized: "Enhanced")
        default: nil
        }
    }

    private static func isOffered(_ voice: AVSpeechSynthesisVoice) -> Bool {
        !voice.voiceTraits.contains(.isNoveltyVoice) && !voice.voiceTraits.contains(.isPersonalVoice)
    }

    private static func isBetter(_ lhs: AVSpeechSynthesisVoice, _ rhs: AVSpeechSynthesisVoice) -> Bool {
        lhs.quality.rawValue != rhs.quality.rawValue ? lhs.quality.rawValue > rhs.quality.rawValue : lhs.name < rhs.name
    }

    private static func rank(_ code: String, preferred: String, base: String) -> Int {
        if code == preferred { return 0 }
        if code.hasPrefix(base) { return 1 }
        return 2
    }
}
