#if os(iOS) && canImport(SwiftUI)
import Foundation
import SwiftUI
import JarvisCore

@MainActor
final class SpeechRecognitionController: ObservableObject {
    @Published private(set) var statusMessage = "Checking for a local WhisperKit model…"
    @Published private(set) var transcript = ""
    @Published private(set) var isReady = false
    @Published private(set) var isTranscribing = false

    private var transcriber: (any LocalSpeechTranscribing)?
    private var transcriptionTask: Task<Void, Never>?

    func prepare() async {
        let modelDirectory = Self.modelDirectory
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: modelDirectory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            isReady = false
            transcriber = nil
            statusMessage = "WhisperKit model not installed. Import or copy a multilingual Core ML model folder to Application Support/Jarvis/Models/WhisperKit."
            return
        }

        #if canImport(WhisperKit)
        do {
            transcriber = try await WhisperKitLocalTranscriber(modelDirectory: modelDirectory)
            isReady = true
            statusMessage = "Local WhisperKit is ready. Audio is processed on this iPhone."
        } catch {
            isReady = false
            transcriber = nil
            statusMessage = "Could not load the local speech model: \(error.localizedDescription)"
        }
        #else
        isReady = false
        transcriber = nil
        statusMessage = "WhisperKit is not included in this build. Enable WhisperKit in the build configuration."
        #endif
    }

    func consume(
        _ stream: AsyncStream<AudioInputFrame>,
        autoEndpointing: Bool,
        onUtterance: (@MainActor (String) async -> Void)? = nil
    ) {
        guard let transcriber else {
            statusMessage = "Local speech recognition is not ready; microphone capture was not started."
            return
        }
        transcriptionTask?.cancel()
        transcriptionTask = Task {
            if autoEndpointing {
                await consumeWithVAD(stream: stream, transcriber: transcriber, onUtterance: onUtterance)
            } else {
                await consumeManualTurn(stream: stream, transcriber: transcriber, onUtterance: onUtterance)
            }
        }
    }

    func cancel() {
        transcriptionTask?.cancel()
        transcriptionTask = nil
        isTranscribing = false
        statusMessage = "Voice processing stopped because Jarvis left the foreground."
    }

    private func consumeManualTurn(
        stream: AsyncStream<AudioInputFrame>,
        transcriber: any LocalSpeechTranscribing,
        onUtterance: (@MainActor (String) async -> Void)?
    ) async {
        var buffer = PCMUtteranceBuffer(maximumDurationSeconds: 15)
        do {
            for await frame in stream {
                try Task.checkCancellation()
                try buffer.append(PCMInputFrame(samples: frame.samples, sampleRate: frame.sampleRate))
            }
            try Task.checkCancellation()
            let samples = try buffer.finish()
            await transcribeSamples(samples, using: transcriber, onUtterance: onUtterance)
        } catch is CancellationError {
            isTranscribing = false
            statusMessage = "Transcription cancelled."
        } catch {
            isTranscribing = false
            statusMessage = "Local transcription failed: \(error.localizedDescription)"
        }
    }

    private func consumeWithVAD(
        stream: AsyncStream<AudioInputFrame>,
        transcriber: any LocalSpeechTranscribing,
        onUtterance: (@MainActor (String) async -> Void)?
    ) async {
        var segmenter = VoiceActivitySegmenter()
        do {
            for await frame in stream {
                try Task.checkCancellation()
                let event = segmenter.ingest(PCMInputFrame(samples: frame.samples, sampleRate: frame.sampleRate))
                switch event {
                case .listening, .tooShortDiscarded:
                    continue
                case .utteranceReady(let samples):
                    await transcribeSamples(samples, using: transcriber, onUtterance: onUtterance)
                case .failure(let error):
                    statusMessage = "Audio buffering error: \(error)"
                }
            }
            try Task.checkCancellation()
            if case .utteranceReady(let trailingSamples) = segmenter.flush() {
                await transcribeSamples(trailingSamples, using: transcriber, onUtterance: onUtterance)
            }
        } catch is CancellationError {
            isTranscribing = false
            statusMessage = "Transcription cancelled."
        } catch {
            isTranscribing = false
            statusMessage = "Local transcription failed: \(error.localizedDescription)"
        }
    }

    private func transcribeSamples(
        _ samples: [Float],
        using transcriber: any LocalSpeechTranscribing,
        onUtterance: (@MainActor (String) async -> Void)?
    ) async {
        isTranscribing = true
        defer { isTranscribing = false }
        statusMessage = "Transcribing locally…"
        do {
            let text = try await transcriber.transcribe16kMono(samples)
            transcript = text
            statusMessage = "Transcription complete. Audio was not saved or uploaded."
            if let onUtterance {
                await onUtterance(text)
            }
        } catch {
            statusMessage = "Local transcription failed: \(error.localizedDescription)"
        }
    }

    private static var modelDirectory: URL {
        LocalModelManager.whisperKitDirectory
    }
}
#endif
