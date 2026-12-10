//
//  ImportError.swift
//  SpeakEasy
//

import Foundation

/// Why a PDF could not be added to the library, worded for the user.
nonisolated enum ImportError: LocalizedError, Equatable, Sendable {
    case invalidAddress
    case insecureAddress
    case server(status: Int)
    case notAPDF
    case passwordProtected
    case empty
    case tooLarge
    case offline
    case network(String)

    var errorDescription: String? {
        switch self {
        case .invalidAddress:
            String(localized: "That doesn't look like a web address. Check the link and try again.")
        case .insecureAddress:
            String(localized: "Only secure links that start with https:// can be downloaded.")
        case .server(let status):
            String(localized: "The website returned an error (\(status)). The link may have moved or expired.")
        case .notAPDF:
            String(localized: "That file isn't a PDF.")
        case .passwordProtected:
            String(localized: "This PDF is password protected, so Speak Easy can't read it.")
        case .empty:
            String(localized: "This PDF has no pages.")
        case .tooLarge:
            String(localized: "This PDF is larger than 300 MB, which is too big to add.")
        case .offline:
            String(localized: "You're offline. Connect to the internet and try again.")
        case .network(let message):
            message
        }
    }
}
