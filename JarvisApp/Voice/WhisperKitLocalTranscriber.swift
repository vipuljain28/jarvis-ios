#if os(iOS) && canImport(WhisperKit)
import Foundation
@preconcurrency import WhisperKit
import JarvisCore

/// WhisperKit v1.1.0 adapter. Model loading is strictly local: automatic downloads
/// are disabled, and callers must provide an already-installed model directory.
actor WhisperKitLocalTranscriber: LocalSpeechTranscribing {
    private let pipeline: WhisperKit

    init(modelDirectory: URL) async throws {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: modelDirectory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw TranscriberError.modelDirectoryMissing
        }

        pipeline = try await WhisperKit(
            modelFolder: modelDirectory.path,
            verbose: false,
            load: true,
            download: false
        )
    }

    func transcribe16kMono(_ samples: [Float]) async throws -> String {
        guard !samples.isEmpty else { throw TranscriberError.emptyAudio }
        let results = try await pipeline.transcribe(audioArray: samples)
        let text = results.map(\.text).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw TranscriberError.noSpeechRecognized }
        return text
    }

    enum TranscriberError: LocalizedError {
        case modelDirectoryMissing
        case emptyAudio
        case noSpeechRecognized

        var errorDescription: String? {
            switch self {
            case .modelDirectoryMissing:
                return "The local WhisperKit model is not installed. Import the model before enabling speech recognition."
            case .emptyAudio:
                return "No audio was captured for this utterance."
            case .noSpeechRecognized:
                return "No speech was recognized. Try again in a quieter environment."
            }
        }
    }
}
#endif
