import XCTest
@testable import JarvisCore

final class LocalModelRegistryTests: XCTestCase {
    func testStreamingSHA256MatchesKnownNISTVectors() {
        var empty = StreamingSHA256()
        XCTAssertEqual(
            empty.finalizeHex(),
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        )

        var abc = StreamingSHA256()
        abc.update(Array("abc".utf8))
        XCTAssertEqual(
            abc.finalizeHex(),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        )

        var longVector = StreamingSHA256()
        longVector.update(Array("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".utf8))
        XCTAssertEqual(
            longVector.finalizeHex(),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
        )
    }

    func testVerifyGGUFChecksExtensionAndExpectedChecksum() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("JarvisModelTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let badExtURL = directory.appendingPathComponent("model.bin")
        try Data("abc".utf8).write(to: badExtURL)
        XCTAssertThrowsError(try StreamingSHA256.verifyGGUF(at: badExtURL, expectedSHA256: nil)) { error in
            XCTAssertEqual(error as? ModelVerificationFailure, .invalidFileExtension)
        }

        let ggufURL = directory.appendingPathComponent("qwen3.5-0.8b-q4.gguf")
        try Data("abc".utf8).write(to: ggufURL)
        let expected = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        let outcome = try StreamingSHA256.verifyGGUF(at: ggufURL, expectedSHA256: expected)
        XCTAssertEqual(outcome.sha256, expected)
        XCTAssertEqual(outcome.byteCount, 3)

        XCTAssertThrowsError(
            try StreamingSHA256.verifyGGUF(
                at: ggufURL,
                expectedSHA256: String(repeating: "0", count: 64)
            )
        ) { error in
            XCTAssertEqual(
                error as? ModelVerificationFailure,
                .checksumMismatch(expected: String(repeating: "0", count: 64), actual: expected)
            )
        }
    }

    func testDeviceMemoryGuardrailBlocksOversizedModels() {
        let guardrail = DeviceMemoryGuardrail(
            runtimeOverheadBytes: 400 * 1_024 * 1_024,
            maxBudgetFraction: 0.70
        )
        let available: UInt64 = 2_000 * 1_024 * 1_024 // ~2 GB typical iPhone 13 headroom

        let smallModel = guardrail.evaluateLoad(
            estimatedModelRAMBytes: 700 * 1_024 * 1_024,
            availableMemoryBytes: available
        )
        XCTAssertNoThrow(try smallModel.get())

        let largeModel = guardrail.evaluateLoad(
            estimatedModelRAMBytes: 1_500 * 1_024 * 1_024,
            availableMemoryBytes: available
        )
        if case .failure(let failure) = largeModel {
            if case .insufficientMemory = failure {
                // expected
            } else {
                XCTFail("Unexpected failure \(failure)")
            }
        } else {
            XCTFail("Expected oversized model to be blocked")
        }
    }

    func testToolCallGrammarBuilderIncludesCatalogToolsAndOmitsRequestID() {
        let gbnf = ToolCallGrammarBuilder.buildGBNF(for: .initial)
        for name in ToolCatalog.initial.names {
            XCTAssertTrue(gbnf.contains(name))
        }
        XCTAssertFalse(gbnf.contains("request_id"))
        XCTAssertTrue(gbnf.contains("reply-envelope"))
    }
}
