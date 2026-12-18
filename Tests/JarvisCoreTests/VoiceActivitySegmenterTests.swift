import XCTest
@testable import JarvisCore

final class VoiceActivitySegmenterTests: XCTestCase {
    func testSilenceOnlyDoesNotEmitUtterance() {
        var segmenter = VoiceActivitySegmenter(configuration: .init(
            speechRMSThreshold: 0.02,
            silenceHangoverSeconds: 0.5,
            minimumSpeechSeconds: 0.2,
            maximumUtteranceSeconds: 5.0
        ))

        let silence = PCMInputFrame(samples: Array(repeating: 0.001, count: 16_000), sampleRate: 16_000)
        XCTAssertEqual(segmenter.ingest(silence), .listening)
        XCTAssertEqual(segmenter.flush(), .listening)
    }

    func testSpeechFollowedByHangoverEmitsSixteenKilohertzUtterance() {
        var segmenter = VoiceActivitySegmenter(configuration: .init(
            speechRMSThreshold: 0.02,
            silenceHangoverSeconds: 0.5,
            minimumSpeechSeconds: 0.2,
            maximumUtteranceSeconds: 5.0,
            preRollFrames: 1
        ))

        let preRollSilence = PCMInputFrame(samples: Array(repeating: 0.001, count: 4_800), sampleRate: 48_000)
        let speech = PCMInputFrame(samples: Array(repeating: 0.1, count: 24_000), sampleRate: 48_000)
        let silence = PCMInputFrame(samples: Array(repeating: 0.0, count: 24_000), sampleRate: 48_000)

        XCTAssertEqual(segmenter.ingest(preRollSilence), .listening)
        XCTAssertEqual(segmenter.ingest(speech), .listening)
        XCTAssertTrue(segmenter.isSpeaking)

        let event = segmenter.ingest(silence)
        guard case .utteranceReady(let samples) = event else {
            return XCTFail("Expected utteranceReady, got \(event)")
        }
        // 0.1s pre-roll + 0.5s speech + 0.5s silence = 1.1s at 16 kHz = 17,600 samples
        XCTAssertEqual(samples.count, 17_600)
        XCTAssertFalse(segmenter.isSpeaking)
    }

    func testShortTransientSpikeIsDiscarded() {
        var segmenter = VoiceActivitySegmenter(configuration: .init(
            speechRMSThreshold: 0.02,
            silenceHangoverSeconds: 0.4,
            minimumSpeechSeconds: 0.25,
            maximumUtteranceSeconds: 5.0,
            preRollFrames: 0
        ))

        let click = PCMInputFrame(samples: Array(repeating: 0.2, count: 1_600), sampleRate: 16_000) // 0.1s
        let silence = PCMInputFrame(samples: Array(repeating: 0.0, count: 8_000), sampleRate: 16_000) // 0.5s

        XCTAssertEqual(segmenter.ingest(click), .listening)
        XCTAssertEqual(segmenter.ingest(silence), .tooShortDiscarded)
        XCTAssertFalse(segmenter.isSpeaking)
    }

    func testMaximumDurationTriggersFlushWithoutDroppingUtterance() {
        var segmenter = VoiceActivitySegmenter(configuration: .init(
            speechRMSThreshold: 0.02,
            silenceHangoverSeconds: 0.5,
            minimumSpeechSeconds: 0.2,
            maximumUtteranceSeconds: 1.0,
            preRollFrames: 0
        ))

        let halfSecondSpeech = PCMInputFrame(samples: Array(repeating: 0.1, count: 8_000), sampleRate: 16_000)
        XCTAssertEqual(segmenter.ingest(halfSecondSpeech), .listening)
        XCTAssertEqual(segmenter.ingest(halfSecondSpeech), .listening)

        let thirdFrame = segmenter.ingest(halfSecondSpeech)
        guard case .utteranceReady(let samples) = thirdFrame else {
            return XCTFail("Expected max duration flush, got \(thirdFrame)")
        }
        XCTAssertEqual(samples.count, 16_000)
    }
}
