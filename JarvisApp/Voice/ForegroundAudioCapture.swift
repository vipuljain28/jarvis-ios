#if os(iOS) && canImport(AVFoundation) && canImport(SwiftUI)
import Foundation
import AVFoundation
import SwiftUI
import JarvisCore

/// A copied, mono PCM frame. The source sample rate is retained so the local
/// transcriber can resample to its required rate without guessing.
struct AudioInputFrame: Sendable {
    let samples: [Float]
    let sampleRate: Double
}

/// Captures microphone audio only after an explicit foreground user action.
/// Frames are delivered in memory to an optional local consumer; this class
/// never writes audio to disk or sends it over the network.
@MainActor
final class ForegroundAudioCapture: ObservableObject {
    @Published private(set) var phase: VoiceSessionPhase = .idle
    @Published private(set) var statusMessage = "Microphone is off."
    private(set) var frameStream: AsyncStream<AudioInputFrame>?

    private let engine = AVAudioEngine()
    private var frameContinuation: AsyncStream<AudioInputFrame>.Continuation?
    private var stateMachine = VoiceSessionStateMachine()
    private var tapInstalled = false
    private var interruptionObserver: NSObjectProtocol?

    func start(onStreamReady: ((AsyncStream<AudioInputFrame>) -> Void)? = nil) async {
        guard stateMachine.apply(.startRequested) else { return }
        syncPhase()
        statusMessage = "Requesting microphone permission…"

        let permissionGranted = await AVAudioApplication.requestRecordPermission()
        guard stateMachine.phase == .requestingPermission else { return }
        guard permissionGranted else {
            _ = stateMachine.apply(.permissionDenied)
            syncPhase()
            statusMessage = "Microphone permission denied. Enable it in Settings to use voice input."
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                throw CaptureError.inputUnavailable
            }

            let streamPair = AsyncStream<AudioInputFrame>.makeStream(bufferingPolicy: .bufferingNewest(8))
            frameStream = streamPair.stream
            frameContinuation = streamPair.continuation
            // Attach the consumer before the audio engine starts so the bounded
            // newest-frame buffer cannot discard the beginning of an utterance.
            onStreamReady?(streamPair.stream)
            Self.installMonoTap(on: input, format: format, continuation: streamPair.continuation)
            tapInstalled = true

            engine.prepare()
            try engine.start()
            _ = stateMachine.apply(.permissionGranted)
            syncPhase()
            statusMessage = "Microphone active in the foreground. PCM stays in a bounded in-memory stream and is never saved or uploaded."
            installInterruptionObserver()
        } catch {
            stopEngineAndSession()
            _ = stateMachine.apply(.audioCaptureFailed)
            syncPhase()
            statusMessage = "Could not start microphone capture: \(error.localizedDescription)"
        }
    }

    func stop(message: String = "Microphone is off.") {
        stopEngineAndSession()
        _ = stateMachine.apply(.stopRequested)
        syncPhase()
        statusMessage = message
    }

    private func handleInterruptionBegan() {
        guard stateMachine.apply(.audioInterruptionBegan) else { return }
        stopEngineAndSession(deactivateSession: false, removeObserver: false)
        syncPhase()
        statusMessage = "Audio was interrupted. Tap Listen to resume; Jarvis will not restart the microphone automatically."
    }

    private func handleInterruptionEnded() {
        guard stateMachine.apply(.audioInterruptionEnded) else { return }
        stopEngineAndSession()
        syncPhase()
        statusMessage = "Audio interruption ended. Tap Listen to start a new session."
    }

    private func installInterruptionObserver() {
        removeInterruptionObserver()
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            guard
                let rawValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                let type = AVAudioSession.InterruptionType(rawValue: rawValue)
            else { return }

            let began = type == .began
            Task { @MainActor [weak self] in
                if began {
                    self?.handleInterruptionBegan()
                } else {
                    self?.handleInterruptionEnded()
                }
            }
        }
    }

    private func stopEngineAndSession(deactivateSession: Bool = true, removeObserver: Bool = true) {
        if engine.isRunning { engine.stop() }
        if tapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        if removeObserver { removeInterruptionObserver() }
        frameContinuation?.finish()
        frameContinuation = nil
        frameStream = nil
        if deactivateSession {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func removeInterruptionObserver() {
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
            self.interruptionObserver = nil
        }
    }

    private func syncPhase() {
        phase = stateMachine.phase
    }

    /// Must remain `nonisolated` so Swift 6 does not assert `@MainActor` on CoreAudio's realtime tap thread.
    private nonisolated static func installMonoTap(
        on input: AVAudioInputNode,
        format: AVAudioFormat,
        continuation: AsyncStream<AudioInputFrame>.Continuation
    ) {
        input.installTap(onBus: 0, bufferSize: 1_024, format: format) { buffer, _ in
            guard let channels = buffer.floatChannelData else { return }
            let frameCount = Int(buffer.frameLength)
            let channelCount = Int(buffer.format.channelCount)
            let sampleRate = buffer.format.sampleRate
            guard frameCount > 0, channelCount > 0, sampleRate > 0 else { return }

            var mono = [Float](repeating: 0, count: frameCount)
            for frameIndex in 0..<frameCount {
                var sum: Float = 0
                for channelIndex in 0..<channelCount {
                    sum += channels[channelIndex][frameIndex]
                }
                mono[frameIndex] = sum / Float(channelCount)
            }

            let frame = AudioInputFrame(samples: mono, sampleRate: sampleRate)
            _ = continuation.yield(frame)
        }
    }

    private enum CaptureError: LocalizedError {
        case inputUnavailable

        var errorDescription: String? {
            "The iPhone did not expose a usable microphone input format."
        }
    }
}
#endif
