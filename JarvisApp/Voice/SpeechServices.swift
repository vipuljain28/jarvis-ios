#if os(iOS) && canImport(AVFoundation) && canImport(SwiftUI)
import Foundation
import AVFoundation
import SwiftUI

enum SpeechLanguageOption: String, CaseIterable, Identifiable, Sendable {
    case englishIndia = "en-IN"
    case hindi = "hi-IN"
    case englishUS = "en-US"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .englishIndia: "English (IN)"
        case .hindi: "Hindi (hi-IN)"
        case .englishUS: "English (US)"
        }
    }
}

@MainActor
protocol SpeechOutputService {
    var isSpeaking: Bool { get }
    func speak(_ text: String, language: String)
    func stop()
}

/// On-device AVSpeechSynthesizer output with language selection (`JAR-032`).
@MainActor
final class AppleSpeechOutput: NSObject, ObservableObject, SpeechOutputService, AVSpeechSynthesizerDelegate {
    @Published private(set) var isSpeaking = false
    private let synthesizer = AVSpeechSynthesizer()
    var onSpeakingFinished: (@MainActor () -> Void)?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, language: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isSpeaking = false
            self?.onSpeakingFinished?()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isSpeaking = false
        }
    }
}
#endif
