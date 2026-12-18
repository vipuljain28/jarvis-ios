import Foundation

/// Platform-independent PCM frame used between AVFoundation capture and local ASR.
public struct PCMInputFrame: Sendable, Equatable {
    public let samples: [Float]
    public let sampleRate: Double

    public init(samples: [Float], sampleRate: Double) {
        self.samples = samples
        self.sampleRate = sampleRate
    }
}

public enum PCMProcessingError: Error, Equatable {
    case invalidSampleRate
    case sampleRateChanged(expected: Double, received: Double)
    case utteranceTooLong(maximumSeconds: Double)
    case emptyUtterance
}

/// Linear interpolation resampler for the first local-ASR integration slice.
/// WhisperKit requires mono Float32 PCM at 16 kHz. Production audio-quality
/// benchmarking must compare this implementation with an anti-aliased vDSP path.
public enum PCM16kResampler {
    public static let targetSampleRate = 16_000.0

    public static func resample(_ input: [Float], from sourceRate: Double) throws -> [Float] {
        guard sourceRate.isFinite, sourceRate > 0 else {
            throw PCMProcessingError.invalidSampleRate
        }
        guard !input.isEmpty else { return [] }
        guard abs(sourceRate - targetSampleRate) > 0.5 else { return input }

        let outputCount = max(1, Int((Double(input.count) * targetSampleRate / sourceRate).rounded()))
        if outputCount == 1 { return [input[0]] }

        let scale = sourceRate / targetSampleRate
        return (0..<outputCount).map { outputIndex in
            let sourcePosition = min(Double(input.count - 1), Double(outputIndex) * scale)
            let lowerIndex = Int(sourcePosition)
            let upperIndex = min(lowerIndex + 1, input.count - 1)
            let fraction = Float(sourcePosition - Double(lowerIndex))
            return input[lowerIndex] + (input[upperIndex] - input[lowerIndex]) * fraction
        }
    }
}

/// Bounded in-memory utterance accumulator. It accepts frames at one stable
/// hardware sample rate and emits 16 kHz mono PCM when the user ends the turn.
public struct PCMUtteranceBuffer: Sendable {
    public let maximumDurationSeconds: Double
    public private(set) var sourceSampleRate: Double?
    private var samples: [Float] = []

    public init(maximumDurationSeconds: Double = 15) {
        self.maximumDurationSeconds = max(0.5, maximumDurationSeconds)
    }

    public var durationSeconds: Double {
        guard let sourceSampleRate, sourceSampleRate > 0 else { return 0 }
        return Double(samples.count) / sourceSampleRate
    }

    public var sampleCount: Int { samples.count }

    public mutating func append(_ frame: PCMInputFrame) throws {
        guard frame.sampleRate.isFinite, frame.sampleRate > 0 else {
            throw PCMProcessingError.invalidSampleRate
        }
        if let sourceSampleRate, abs(sourceSampleRate - frame.sampleRate) > 0.5 {
            throw PCMProcessingError.sampleRateChanged(expected: sourceSampleRate, received: frame.sampleRate)
        }
        let rate = sourceSampleRate ?? frame.sampleRate
        let newDuration = Double(samples.count + frame.samples.count) / rate
        guard newDuration <= maximumDurationSeconds else {
            throw PCMProcessingError.utteranceTooLong(maximumSeconds: maximumDurationSeconds)
        }
        sourceSampleRate = rate
        samples.append(contentsOf: frame.samples)
    }

    public mutating func finish() throws -> [Float] {
        guard let sourceSampleRate, !samples.isEmpty else {
            throw PCMProcessingError.emptyUtterance
        }
        let converted = try PCM16kResampler.resample(samples, from: sourceSampleRate)
        reset()
        return converted
    }

    public mutating func reset() {
        samples.removeAll(keepingCapacity: false)
        sourceSampleRate = nil
    }
}

/// Small energy gate used for VAD experiments; not yet wired to turn segmentation.
public enum EnergyVoiceActivityDetector {
    public static func isSpeech(_ samples: [Float], rmsThreshold: Float = 0.012) -> Bool {
        guard !samples.isEmpty, rmsThreshold >= 0 else { return false }
        let energy = samples.reduce(Float.zero) { partial, sample in
            partial + sample * sample
        }
        let rms = sqrt(energy / Float(samples.count))
        return rms >= rmsThreshold
    }
}

/// Stable contract between microphone/audio preprocessing and an on-device ASR runtime.
public protocol LocalSpeechTranscribing: Sendable {
    func transcribe16kMono(_ samples: [Float]) async throws -> String
}
