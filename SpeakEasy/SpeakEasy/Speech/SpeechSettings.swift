//
//  SpeechSettings.swift
//  SpeakEasy
//

import AVFoundation
import Foundation

/// The listening preferences, stored in UserDefaults so views can bind to them with `@AppStorage`.
nonisolated struct SpeechSettings: Sendable, Equatable {
    static let rateKey = "speech.rate"
    static let voiceKey = "speech.voice"
    static let citationsKey = "speech.skipCitations"

    static let rates: [Double] = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2, 2.5, 3]

    /// Speed as a multiple of the normal speaking rate.
    var rate: Double = 1
    /// A voice identifier, or nil to pick a voice that matches each document's language.
    var voiceIdentifier: String?
    var skipsCitations = true

    static func load(from defaults: UserDefaults = .standard) -> SpeechSettings {
        SpeechSettings(
            rate: defaults.object(forKey: rateKey) as? Double ?? 1,
            voiceIdentifier: (defaults.string(forKey: voiceKey)).flatMap { $0.isEmpty ? nil : $0 },
            skipsCitations: defaults.object(forKey: citationsKey) as? Bool ?? true
        )
    }

    /// Maps a speed multiple onto AVSpeechUtterance's rate scale, where 0.5 is normal
    /// speech and 1.0 is the fastest the synthesizer goes.
    static func utteranceRate(for multiple: Double) -> Float {
        let normal = Double(AVSpeechUtteranceDefaultSpeechRate)
        let fastest = Double(AVSpeechUtteranceMaximumSpeechRate)
        let slowest = Double(AVSpeechUtteranceMinimumSpeechRate)
        let value: Double
        if multiple <= 1 {
            value = normal * max(multiple, 0.25)
        } else {
            // The scale is far from linear above normal: 3× lands at about 0.9.
            value = normal + (fastest - normal) * min((multiple - 1) / 2.25, 1)
        }
        return Float(min(max(value, slowest), fastest))
    }

    static func label(for multiple: Double) -> String {
        multiple.formatted(.number.precision(.fractionLength(0...2))) + "×"
    }
}
