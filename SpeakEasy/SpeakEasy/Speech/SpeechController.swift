//
//  SpeechController.swift
//  SpeakEasy
//

import AVFoundation
import MediaPlayer
import NaturalLanguage
import Observation
import OSLog
import PDFKit
import UIKit

/// Reads a PDF aloud, page after page, and keeps everything around it in step: the
/// word being spoken, the audio session, the lock screen controls and the sleep timer.
@Observable
final class SpeechController: NSObject {
    enum State: Equatable, Sendable {
        case idle, playing, paused
    }

    enum SleepTimer: Hashable, Sendable {
        case off
        case minutes(Int)
        case endOfPage
    }

    private(set) var state: State = .idle {
        didSet {
            if state != oldValue { log.debug("state \(String(describing: oldValue)) → \(String(describing: self.state)), page \(self.pageIndex)") }
        }
    }
    private(set) var documentID: UUID?
    private(set) var title = ""
    private(set) var pageIndex = 0
    private(set) var pageCount = 0
    private(set) var page: PageContent?
    /// The word being spoken, as a range in `page.text`.
    private(set) var wordRange: NSRange?
    /// The sentence being spoken, or the one reading will resume from.
    private(set) var sentenceIndex: Int?
    /// A short message when reading stops by itself, such as at the end of the document.
    private(set) var notice: String?
    private(set) var sleepTimer: SleepTimer = .off
    private(set) var sleepDeadline: Date?

    /// The document being read. Shared with the reader so both use one copy.
    @ObservationIgnored private(set) var pdf: PDFDocument?

    /// Called as reading moves on, with the document, page index and character offset, so progress can be saved.
    @ObservationIgnored var onProgress: ((UUID, Int, Int, Double) -> Void)?

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private var utterance: AVSpeechUtterance?
    @ObservationIgnored private var utteranceOffset = 0
    /// Where to start when resuming after the position changed while paused.
    @ObservationIgnored private var pendingOffset: Int?
    @ObservationIgnored private var language: String?
    @ObservationIgnored private var resumeAfterInterruption = false
    @ObservationIgnored private var audioSessionActive = false
    @ObservationIgnored private var sleepTask: Task<Void, Never>?
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let artwork = SpeechController.makeArtwork()
    private let log = Logger(subsystem: "systems.kod.speakeasy", category: "speech")

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        super.init()
        synthesizer.delegate = self
        observeAudioSession()
        configureRemoteCommands()
    }

    // MARK: - State for views

    var isActive: Bool { state != .idle }

    func isReading(_ id: UUID) -> Bool { documentID == id && state != .idle }

    /// How far through the whole document reading has got, from 0 to 1.
    var progress: Double {
        guard pageCount > 0 else { return 0 }
        let within = page?.fraction(at: currentOffset) ?? 0
        return min((Double(pageIndex) + within) / Double(pageCount), 1)
    }

    private var currentOffset: Int {
        if let wordRange { return wordRange.location }
        if let pendingOffset { return pendingOffset }
        if let sentenceIndex, let page, page.sentences.indices.contains(sentenceIndex) {
            return page.sentences[sentenceIndex].range.location
        }
        return utteranceOffset
    }

    // MARK: - Commands

    /// Starts reading `pdf` at a page and character offset. Starting another document stops the current one.
    func start(_ pdf: PDFDocument, id: UUID, title: String, page: Int, offset: Int = 0) {
        if documentID != id {
            // Keep the audio session: this document starts speaking straight away.
            stop(releasingAudio: false)
            self.pdf = pdf
            documentID = id
            pageCount = pdf.pageCount
            language = nil
        }
        self.title = title
        notice = nil
        guard loadPage(page, direction: 1) else {
            finishDocument(hadText: hasAnyText(from: page))
            return
        }
        speak(from: pageIndex == page ? offset : 0)
    }

    func pause() {
        guard state == .playing else { return }
        synthesizer.pauseSpeaking(at: .word)
        state = .paused
        reportProgress()
        updateNowPlaying()
    }

    func resume() {
        guard state == .paused else { return }
        if pendingOffset == nil, synthesizer.isPaused {
            activateAudioSession()
            if synthesizer.continueSpeaking() {
                state = .playing
                updateNowPlaying()
                return
            }
        }
        speak(from: pendingOffset ?? sentenceStart())
    }

    func togglePlayPause() {
        state == .playing ? pause() : resume()
    }

    /// Stops reading. The document stays loaded so its notice and position can still be shown.
    func stop() {
        stop(releasingAudio: true)
    }

    private func stop(releasingAudio: Bool) {
        guard documentID != nil else { return }
        if state != .idle { reportProgress() }
        silence()
        state = .idle
        wordRange = nil
        pendingOffset = nil
        resumeAfterInterruption = false
        setSleepTimer(.off)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        if releasingAudio {
            releaseAudioSession()
        }
    }

    /// Moves by whole sentences, crossing into the next or previous page when needed.
    func skipSentence(by delta: Int) {
        guard state != .idle, let page, let current = sentenceIndex ?? page.sentenceIndex(containing: currentOffset) else { return }
        var target = current + delta
        // Going back from partway through a sentence restarts it, as a music player restarts a song.
        if delta < 0, let wordRange, wordRange.location > page.sentences[current].range.location + 12 {
            target = current
        }
        if target < 0 {
            guard pageIndex > 0, loadPage(pageIndex - 1, direction: -1), let previous = self.page else { return }
            move(to: previous.sentences.last?.range.location ?? 0)
        } else if target >= page.sentences.count {
            guard loadPage(pageIndex + 1, direction: 1) else { return }
            move(to: 0)
        } else {
            move(to: page.sentences[target].range.location)
        }
    }

    /// Moves to another page, keeping the current play or pause state.
    func goToPage(_ index: Int) {
        guard state != .idle, pdf != nil, (0..<pageCount).contains(index), index != pageIndex else { return }
        guard loadPage(index, direction: index < pageIndex ? -1 : 1) else { return }
        move(to: 0)
    }

    /// Starts reading from a character offset on the current page, as when the user taps a sentence.
    func jump(toOffset offset: Int) {
        guard state != .idle else { return }
        speak(from: offset)
    }

    /// Applies new speed, voice or citation settings straight away.
    func settingsChanged() {
        guard state != .idle, page != nil else { return }
        let oldText = page?.text
        let offset = sentenceStart()
        let wasPlaying = state == .playing
        guard loadPage(pageIndex, direction: 1) else { return }
        let start = page?.text == oldText ? offset : 0
        if wasPlaying {
            speak(from: start)
        } else {
            silence()
            pendingOffset = start
            sentenceIndex = page?.sentenceIndex(containing: start)
        }
    }

    func setSleepTimer(_ timer: SleepTimer) {
        sleepTask?.cancel()
        sleepTask = nil
        sleepTimer = timer
        sleepDeadline = nil
        guard case .minutes(let minutes) = timer else { return }
        let deadline = Date.now.addingTimeInterval(TimeInterval(minutes * 60))
        sleepDeadline = deadline
        sleepTask = Task { [weak self] in
            try? await Task.sleep(until: .now + .seconds(minutes * 60))
            guard !Task.isCancelled else { return }
            self?.sleepTimerFired()
        }
    }

    // MARK: - Reading

    /// Loads the page at `index`, or the nearest page in `direction` that has text. Returns false if there is none.
    @discardableResult
    private func loadPage(_ index: Int, direction: Int) -> Bool {
        guard let pdf else { return false }
        let cleaner = TextCleaner(removesCitations: settings.skipsCitations)
        var candidate = index
        while (0..<pdf.pageCount).contains(candidate) {
            let content = PageContent(pdf: pdf, pageIndex: candidate, cleaner: cleaner)
            if !content.isEmpty {
                pageIndex = candidate
                page = content
                wordRange = nil
                sentenceIndex = nil
                if language == nil, content.text.count > 120 {
                    language = NLLanguageRecognizer.dominantLanguage(for: content.text)?.rawValue
                }
                return true
            }
            candidate += direction
        }
        return false
    }

    private func hasAnyText(from index: Int) -> Bool {
        guard let pdf else { return false }
        return (0..<pdf.pageCount).contains { !($0 == index) && !(pdf.page(at: $0)?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    /// Moves the reading position, speaking from there if playing or waiting there if paused.
    private func move(to offset: Int) {
        if state == .playing {
            speak(from: offset)
        } else {
            silence()
            pendingOffset = offset
            sentenceIndex = page?.sentenceIndex(containing: offset)
            reportProgress()
            updateNowPlaying()
        }
    }

    private func speak(from offset: Int) {
        log.debug("speak page \(self.pageIndex) from \(offset)")
        guard let page else { return }
        let text = page.text as NSString
        let start = min(max(offset, 0), text.length)
        let remainder = text.substring(from: start)
        guard !remainder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            pageFinished()
            return
        }

        silence()
        let next = AVSpeechUtterance(string: remainder)
        let settings = settings
        next.rate = SpeechSettings.utteranceRate(for: settings.rate)
        next.voice = voice(for: settings)
        next.prefersAssistiveTechnologySettings = false
        utterance = next
        utteranceOffset = start
        pendingOffset = nil
        sentenceIndex = page.sentenceIndex(containing: start)
        wordRange = nil

        activateAudioSession()
        synthesizer.speak(next)
        state = .playing
        reportProgress()
        updateNowPlaying()
    }

    /// Stops the synthesizer without changing state. Callbacks for the old utterance are ignored.
    private func silence() {
        utterance = nil
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    private func pageFinished() {
        if sleepTimer == .endOfPage {
            silence()
            setSleepTimer(.off)
            if loadPage(pageIndex + 1, direction: 1) {
                state = .paused
                pendingOffset = 0
                sentenceIndex = 0
                notice = String(localized: "Sleep timer ended. Reading will continue from the next page.")
                reportProgress()
                updateNowPlaying()
            } else {
                finishDocument(hadText: true)
            }
            return
        }
        if loadPage(pageIndex + 1, direction: 1) {
            speak(from: 0)
        } else {
            finishDocument(hadText: true)
        }
    }

    private func finishDocument(hadText: Bool) {
        if let documentID, hadText {
            onProgress?(documentID, max(pageCount - 1, 0), page?.length ?? 0, 1)
        }
        let finishedTitle = title
        silence()
        state = .playing // lets stop() run its clean-up
        stop()
        notice = hadText
            ? String(localized: "You've reached the end of “\(finishedTitle)”.")
            : String(localized: "This PDF has no text to read aloud. Scanned pages are pictures of text, which the voice can't read.")
    }

    private func sleepTimerFired() {
        sleepTimer = .off
        sleepDeadline = nil
        sleepTask = nil
        guard state == .playing else { return }
        pause()
        notice = String(localized: "Sleep timer ended.")
    }

    private var settings: SpeechSettings { .load(from: defaults) }

    private func voice(for settings: SpeechSettings) -> AVSpeechSynthesisVoice? {
        if let identifier = settings.voiceIdentifier, let chosen = AVSpeechSynthesisVoice(identifier: identifier) {
            return chosen
        }
        if let language, let matched = VoiceCatalog.bestVoice(forLanguage: language) {
            return matched
        }
        return AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.currentLanguageCode())
    }

    /// The start of the sentence being read, so resuming repeats a whole sentence rather than half a word.
    private func sentenceStart() -> Int {
        guard let page else { return 0 }
        let offset = currentOffset
        guard let index = page.sentenceIndex(containing: offset) else { return offset }
        return page.sentences[index].range.location
    }

    private func reportProgress() {
        guard let documentID else { return }
        onProgress?(documentID, pageIndex, currentOffset, progress)
    }

    // MARK: - Synthesizer callbacks

    fileprivate func spoke(_ range: NSRange, utteranceID: ObjectIdentifier) {
        guard let utterance, ObjectIdentifier(utterance) == utteranceID, let page else { return }
        let word = NSRange(location: range.location + utteranceOffset, length: range.length)
        wordRange = word
        let index = page.sentenceIndex(containing: word.location)
        if index != sentenceIndex {
            sentenceIndex = index
            reportProgress()
            updateNowPlaying()
        }
    }

    fileprivate func finished(utteranceID: ObjectIdentifier) {
        guard let utterance, ObjectIdentifier(utterance) == utteranceID else { return }
        self.utterance = nil
        pageFinished()
    }

    // MARK: - Audio session

    private func activateAudioSession() {
        guard !audioSessionActive else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
            audioSessionActive = true
        } catch {
            log.error("Audio session activation failed: \(error.localizedDescription)")
        }
    }

    /// Lets other apps' audio resume once reading has stopped.
    private func releaseAudioSession() {
        guard audioSessionActive else { return }
        audioSessionActive = false
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            log.debug("Audio session deactivation failed: \(error.localizedDescription)")
        }
    }

    private func observeAudioSession() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            let options = AVAudioSession.InterruptionOptions(rawValue: note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
            MainActor.assumeIsolated { self?.handleInterruption(type, options: options) }
        })
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
            // Headphones unplugged or disconnected: pause rather than read out loud.
            guard reason == .oldDeviceUnavailable else { return }
            MainActor.assumeIsolated { self?.pause() }
        })
    }

    private func handleInterruption(_ type: AVAudioSession.InterruptionType?, options: AVAudioSession.InterruptionOptions) {
        switch type {
        case .began:
            audioSessionActive = false
            if state == .playing {
                pause()
                resumeAfterInterruption = true
            }
        case .ended:
            if resumeAfterInterruption, options.contains(.shouldResume) {
                resume()
            }
            resumeAfterInterruption = false
        default:
            break
        }
    }

    // MARK: - Lock screen and Control Center

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { @Sendable [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { @Sendable [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { @Sendable [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }
        center.nextTrackCommand.addTarget { @Sendable [weak self] _ in
            Task { @MainActor in self?.skipSentence(by: 1) }
            return .success
        }
        center.previousTrackCommand.addTarget { @Sendable [weak self] _ in
            Task { @MainActor in self?.skipSentence(by: -1) }
            return .success
        }
        center.stopCommand.addTarget { @Sendable [weak self] _ in
            Task { @MainActor in self?.stop() }
            return .success
        }
    }

    private func updateNowPlaying() {
        guard state != .idle else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: String(localized: "Page \(pageIndex + 1) of \(pageCount)"),
            MPMediaItemPropertyAlbumTitle: "Speak Easy",
            MPNowPlayingInfoPropertyPlaybackRate: state == .playing ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyPlaybackProgress: Float(progress),
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
        ]
        if let artwork {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    /// Built outside the main actor: the system asks for the image on a background queue.
    nonisolated private static func makeArtwork() -> MPMediaItemArtwork? {
        guard let image = UIImage(named: "LogoEasy") else { return nil }
        return MPMediaItemArtwork(boundsSize: image.size) { @Sendable _ in image }
    }
}

extension SpeechController: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        let id = ObjectIdentifier(utterance)
        onMain { $0.spoke(characterRange, utteranceID: id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        onMain { $0.finished(utteranceID: id) }
    }

    /// Runs `work` on the main actor straight away when already there, keeping callbacks in order.
    nonisolated private func onMain(_ work: @escaping @MainActor @Sendable (SpeechController) -> Void) {
        if Thread.isMainThread {
            MainActor.assumeIsolated { work(self) }
        } else {
            Task { @MainActor [weak self] in
                if let self { work(self) }
            }
        }
    }
}
