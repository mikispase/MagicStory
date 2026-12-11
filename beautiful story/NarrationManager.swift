//
//  NarrationManager.swift
//  beautiful story
//

import AVFoundation
import SwiftUI

@Observable
final class NarrationManager: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    var isSpeaking: Bool = false
    var isPaused: Bool = false
    var spokenRange: NSRange?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Reads out text at a slow, clear, classic children's story pace
    func speak(text: String, languageCode: String = "en-US") {
        stop()

        configureAudioSession()

        let utterance = AVSpeechUtterance(string: text)
        // Set a slower, gentle rate ideal for children listening to classic bedtime stories
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.72 // Slower pace (~0.36)
        utterance.pitchMultiplier = 1.05 // Warm, slightly friendly pitch
        utterance.preUtteranceDelay = 0.2
        utterance.postUtteranceDelay = 0.3

        // Prefer matching voice for the selected language
        if let voice = AVSpeechSynthesisVoice(language: languageCode) {
            utterance.voice = voice
        } else if let shortCode = languageCode.split(separator: "-").first.map(String.init),
                  let fallbackVoice = AVSpeechSynthesisVoice.speechVoices().first(where: { $0.language.hasPrefix(shortCode) }) {
            utterance.voice = fallbackVoice
        }

        isSpeaking = true
        isPaused = false
        spokenRange = nil
        synthesizer.speak(utterance)
    }

    func pause() {
        if synthesizer.isSpeaking && !synthesizer.isPaused {
            synthesizer.pauseSpeaking(at: .immediate)
            isPaused = true
        }
    }

    func resume() {
        if synthesizer.isPaused {
            synthesizer.continueSpeaking()
            isPaused = false
        }
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        isPaused = false
        spokenRange = nil
    }

    private func configureAudioSession() {
        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            print("Audio session configuration error: \(error.localizedDescription)")
        }
        #endif
    }

    // MARK: - AVSpeechSynthesizerDelegate

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = true
            self.isPaused = false
        }
    }

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in
            guard self.isSpeaking else { return }
            self.spokenRange = characterRange
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
            self.isPaused = false
            self.spokenRange = nil
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
            self.isPaused = false
            self.spokenRange = nil
        }
    }
}
