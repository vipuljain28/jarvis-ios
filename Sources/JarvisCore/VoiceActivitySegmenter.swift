import Foundation

public enum VoiceSegmentEvent: Equatable, Sendable {
    case listening
    case utteranceReady([Float])
    case tooShortDiscarded
    case failure(PCMProcessingError)
}

/// Energy-based VAD and silence-hangover turn segmenter (`JAR-031`).
/// Buffers bounded speech segments and automatically flushes resampled 16 kHz mono PCM
/// once trailing silence exceeds `silenceHangoverSeconds` or utterance length hits the cap.
public struct VoiceActivitySegmenter: Sendable {
    public struct Configuration: Equatable, Sendable {
        public let speechRMSThreshold: Float
        public let silenceHangoverSeconds: Double
        public let minimumSpeechSeconds: Double
        public let maximumUtteranceSeconds: Double
        public let preRollFrames: Int

        public init(
            speechRMSThreshold: Float = 0.015,
            silenceHangoverSeconds: Double = 1.1,
            minimumSpeechSeconds: Double = 0.25,
            maximumUtteranceSeconds: Double = 15.0,
            preRollFrames: Int = 3
        ) {
            self.speechRMSThreshold = max(0.001, speechRMSThreshold)
            self.silenceHangoverSeconds = max(0.2, silenceHangoverSeconds)
            self.minimumSpeechSeconds = max(0.05, minimumSpeechSeconds)
            self.maximumUtteranceSeconds = max(1.0, maximumUtteranceSeconds)
            self.preRollFrames = max(0, preRollFrames)
        }
    }

    public let configuration: Configuration
    public private(set) var isSpeaking = false
    private var preRoll: [PCMInputFrame] = []
    private var buffer: PCMUtteranceBuffer
    private var speechDurationSeconds: Double = 0
    private var trailingSilenceSeconds: Double = 0

    public init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
        self.buffer = PCMUtteranceBuffer(maximumDurationSeconds: configuration.maximumUtteranceSeconds)
    }

    public mutating func ingest(_ frame: PCMInputFrame) -> VoiceSegmentEvent {
        guard frame.sampleRate.isFinite, frame.sampleRate > 0 else {
            reset()
            return .failure(.invalidSampleRate)
        }
        guard !frame.samples.isEmpty else { return .listening }

        let frameDuration = Double(frame.samples.count) / frame.sampleRate
        let hasSpeech = EnergyVoiceActivityDetector.isSpeech(
            frame.samples,
            rmsThreshold: configuration.speechRMSThreshold
        )

        if !isSpeaking {
            if hasSpeech {
                isSpeaking = true
                speechDurationSeconds = frameDuration
                trailingSilenceSeconds = 0
                do {
                    for prior in preRoll where abs(prior.sampleRate - frame.sampleRate) <= 0.5 {
                        if buffer.durationSeconds + Double(prior.samples.count) / prior.sampleRate
                            <= configuration.maximumUtteranceSeconds {
                            try buffer.append(prior)
                        }
                    }
                    preRoll.removeAll()
                    try buffer.append(frame)
                } catch let error as PCMProcessingError {
                    reset()
                    return .failure(error)
                } catch {
                    reset()
                    return .failure(.emptyUtterance)
                }
            } else {
                appendPreRoll(frame)
            }
            return .listening
        }

        let projectedDuration = buffer.durationSeconds + frameDuration
        if projectedDuration > configuration.maximumUtteranceSeconds {
            return flushActiveUtterance()
        }

        do {
            try buffer.append(frame)
        } catch let error as PCMProcessingError {
            reset()
            return .failure(error)
        } catch {
            reset()
            return .failure(.emptyUtterance)
        }

        if hasSpeech {
            speechDurationSeconds += frameDuration
            trailingSilenceSeconds = 0
            return .listening
        }

        trailingSilenceSeconds += frameDuration
        if trailingSilenceSeconds >= configuration.silenceHangoverSeconds {
            return flushActiveUtterance()
        }
        return .listening
    }

    /// Forces flushing any buffered speech (for example when the user taps Stop).
    public mutating func flush() -> VoiceSegmentEvent {
        guard isSpeaking else { return .listening }
        return flushActiveUtterance()
    }

    public mutating func reset() {
        isSpeaking = false
        preRoll.removeAll(keepingCapacity: false)
        buffer.reset()
        speechDurationSeconds = 0
        trailingSilenceSeconds = 0
    }

    private mutating func appendPreRoll(_ frame: PCMInputFrame) {
        guard configuration.preRollFrames > 0 else { return }
        if let lastRate = preRoll.last?.sampleRate, abs(lastRate - frame.sampleRate) > 0.5 {
            preRoll.removeAll()
        }
        preRoll.append(frame)
        if preRoll.count > configuration.preRollFrames {
            preRoll.removeFirst(preRoll.count - configuration.preRollFrames)
        }
    }

    private mutating func flushActiveUtterance() -> VoiceSegmentEvent {
        let validSpeech = speechDurationSeconds >= configuration.minimumSpeechSeconds
        defer { reset() }
        guard validSpeech else {
            return .tooShortDiscarded
        }
        do {
            let samples = try buffer.finish()
            return .utteranceReady(samples)
        } catch let error as PCMProcessingError {
            return .failure(error)
        } catch {
            return .failure(.emptyUtterance)
        }
    }
}
