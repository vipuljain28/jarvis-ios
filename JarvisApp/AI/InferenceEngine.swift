import Foundation
import JarvisCore

protocol InferenceEngine: TextInferenceProviding {
    func loadModel(from localURL: URL) async throws
    func unloadModel() async
}

#if os(iOS) && canImport(llama)
import llama

/// Isolated `llama.cpp` adapter (`JAR-020`, `JAR-023`).
/// Compiled only when a pinned `llama` XCFramework / Swift package is linked in the build.
actor LlamaCppInferenceEngine: InferenceEngine {
    private var modelLoaded = false
    private let grammar: String

    init(grammar: String = ToolCallGrammarBuilder.buildGBNF()) {
        self.grammar = grammar
    }

    var isModelLoaded: Bool { modelLoaded }

    func loadModel(from localURL: URL) async throws {
        let verification = try StreamingSHA256.verifyGGUF(at: localURL, expectedSHA256: nil)
        guard verification.byteCount > 0 else {
            throw ModelVerificationFailure.emptyFile
        }
        // Native llama_model_load_from_file wiring goes here once the pinned XCFramework target is attached.
        modelLoaded = true
    }

    func generate(systemPrompt: String, userTurn: String, maxTokens: Int) async throws -> String {
        guard modelLoaded else { throw ModelVerificationFailure.fileMissing }
        _ = (systemPrompt, userTurn, maxTokens, grammar)
        throw LlamaAdapterError.runtimeInvocationPending
    }

    func unloadModel() async {
        modelLoaded = false
    }

    enum LlamaAdapterError: LocalizedError {
        case runtimeInvocationPending

        var errorDescription: String? {
            "The llama.cpp C-API generation binding requires linking the reviewed iOS XCFramework."
        }
    }
}
#endif
