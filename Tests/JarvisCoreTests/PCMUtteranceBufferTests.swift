import XCTest
@testable import JarvisCore

final class PCMUtteranceBufferTests: XCTestCase {
    func testResamplerKeepsSixteenKilohertzInputUnchanged() throws {
        let input: [Float] = [0, 0.25, -0.5, 1]
        XCTAssertEqual(try PCM16kResampler.resample(input, from: 16_000), input)
    }

    func testResamplerConvertsFortyEightKilohertzToSixteenKilohertz() throws {
        let input = (0..<48_000).map { Float($0) / 48_000 }
        let output = try PCM16kResampler.resample(input, from: 48_000)
        XCTAssertEqual(output.count, 16_000)
        XCTAssertEqual(output.first ?? -1, 0, accuracy: 0.0001)
        XCTAssertEqual(output[1], 3.0 / 48_000, accuracy: 0.0001)
    }

    func testResamplerConvertsFortyFourPointOneKilohertzToSixteenKilohertz() throws {
        let output = try PCM16kResampler.resample(Array(repeating: 0.2, count: 44_100), from: 44_100)
        XCTAssertEqual(output.count, 16_000)
        XCTAssertTrue(output.allSatisfy { abs($0 - 0.2) < 0.0001 })
    }

    func testUtteranceBufferCombinesFramesAndResamplesOnFinish() throws {
        var buffer = PCMUtteranceBuffer(maximumDurationSeconds: 2)
        try buffer.append(PCMInputFrame(samples: Array(repeating: 0.1, count: 24_000), sampleRate: 48_000))
        try buffer.append(PCMInputFrame(samples: Array(repeating: 0.1, count: 24_000), sampleRate: 48_000))

        let result = try buffer.finish()
        XCTAssertEqual(result.count, 16_000)
        XCTAssertEqual(buffer.sampleCount, 0)
        XCTAssertEqual(buffer.durationSeconds, 0)
    }

    func testUtteranceBufferRejectsSampleRateChange() throws {
        var buffer = PCMUtteranceBuffer()
        try buffer.append(PCMInputFrame(samples: [0.1, 0.2], sampleRate: 48_000))
        XCTAssertThrowsError(try buffer.append(PCMInputFrame(samples: [0.3], sampleRate: 44_100))) { error in
            XCTAssertEqual(error as? PCMProcessingError, .sampleRateChanged(expected: 48_000, received: 44_100))
        }
    }

    func testUtteranceBufferEnforcesMaximumDuration() throws {
        var buffer = PCMUtteranceBuffer(maximumDurationSeconds: 1)
        try buffer.append(PCMInputFrame(samples: Array(repeating: 0, count: 48_000), sampleRate: 48_000))
        XCTAssertThrowsError(try buffer.append(PCMInputFrame(samples: [0], sampleRate: 48_000)))
    }

    func testFinishRejectsEmptyUtterance() {
        var buffer = PCMUtteranceBuffer()
        XCTAssertThrowsError(try buffer.finish())
    }

    func testEnergyVADSeparatesSilenceFromSpeech() {
        XCTAssertFalse(EnergyVoiceActivityDetector.isSpeech(Array(repeating: 0, count: 512)))
        XCTAssertTrue(EnergyVoiceActivityDetector.isSpeech(Array(repeating: 0.1, count: 512)))
    }
}
