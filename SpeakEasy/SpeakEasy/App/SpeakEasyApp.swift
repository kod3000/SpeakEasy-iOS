//
//  SpeakEasyApp.swift
//  SpeakEasy
//
//  Created by Nestor Rivera (aka dany) on 3/19/24.
//

import OSLog
import SwiftData
import SwiftUI

@main
struct SpeakEasyApp: App {
    @State private var speech = SpeechController()
    private let container: ModelContainer

    init() {
        container = Self.makeContainer()
        #if DEBUG
        if LaunchOptions.sampleLibrary {
            SampleLibrary.populate(container.mainContext)
        }
        if let mode = LaunchOptions.readerMode {
            UserDefaults.standard.set(mode, forKey: "reader.mode")
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            LibraryView()
                .environment(speech)
        }
        .modelContainer(container)
    }

    private static func makeContainer() -> ModelContainer {
        let inMemory = LaunchOptions.sampleLibrary || LaunchOptions.emptyLibrary
        do {
            return try ModelContainer(
                for: LibraryDocument.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory)
            )
        } catch {
            // Never crash on launch: fall back to a library that lasts for this session.
            Logger(subsystem: "systems.kod.speakeasy", category: "storage")
                .fault("Could not open the library store: \(error.localizedDescription)")
            do {
                return try ModelContainer(for: LibraryDocument.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            } catch {
                fatalError("Could not create an in-memory library: \(error)")
            }
        }
    }
}

/// Launch arguments used by UI tests and screenshots.
enum LaunchOptions {
    static var sampleLibrary: Bool { ProcessInfo.processInfo.arguments.contains("-sampleLibrary") }
    static var emptyLibrary: Bool { ProcessInfo.processInfo.arguments.contains("-emptyLibrary") }

    /// "-readerMode page" or "-readerMode listen": the reader's starting mode.
    static var readerMode: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-readerMode"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }
}
