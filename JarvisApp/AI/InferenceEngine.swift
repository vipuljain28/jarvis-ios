import Foundation
import JarvisCore

protocol InferenceEngine: TextInferenceProviding {
    func loadModel(from localURL: URL) async throws
    func unloadModel() async
}

#if os(iOS) && canImport(llama)
import llama

/// Owns raw llama.cpp C pointers so `deinit` can release them without Swift 6 actor-isolation errors.
private final class LlamaRuntimeState: @unchecked Sendable {
    let model: OpaquePointer
    let context: OpaquePointer
    let vocab: OpaquePointer
    let sampling: UnsafeMutablePointer<llama_sampler>
    let batch: OpaquePointer

    init(
        model: OpaquePointer,
        context: OpaquePointer,
        vocab: OpaquePointer,
        sampling: UnsafeMutablePointer<llama_sampler>,
        batch: OpaquePointer
    ) {
        self.model = model
        self.context = context
        self.vocab = vocab
        self.sampling = sampling
        self.batch = batch
    }

    deinit {
        llama_sampler_free(sampling)
        llama_batch_ext_free(batch)
        llama_free(context)
        llama_model_free(model)
        llama_backend_free()
    }
}

/// Isolated `llama.cpp` adapter (`JAR-020`, `JAR-023`) targeting ggml-org/llama.cpp `b13435`.
actor LlamaCppInferenceEngine: InferenceEngine {
    private var state: LlamaRuntimeState?
    private let grammar: String

    init(grammar: String = ToolCallGrammarBuilder.buildGBNF()) {
        self.grammar = grammar
    }

    var isModelLoaded: Bool { state != nil }

    func loadModel(from localURL: URL) async throws {
        let verification = try StreamingSHA256.verifyGGUF(at: localURL, expectedSHA256: nil)
        guard verification.byteCount > 0 else {
            throw ModelVerificationFailure.emptyFile
        }

        state = nil
        llama_backend_init()

        var modelParams = llama_model_default_params()
        #if targetEnvironment(simulator)
        modelParams.n_gpu_layers = 0
        #endif

        guard let model = llama_model_load_from_file(localURL.path, modelParams) else {
            llama_backend_free()
            throw LlamaAdapterError.modelLoadFailed
        }

        let nThreads = Int32(max(1, min(6, ProcessInfo.processInfo.processorCount - 2)))
        var ctxParams = llama_context_default_params()
        ctxParams.n_ctx = 2048
        ctxParams.n_threads = nThreads
        ctxParams.n_threads_batch = nThreads

        guard let context = llama_init_from_model(model, ctxParams) else {
            llama_model_free(model)
            llama_backend_free()
            throw LlamaAdapterError.contextInitFailed
        }

        guard let vocab = llama_model_get_vocab(model) else {
            llama_free(context)
            llama_model_free(model)
            llama_backend_free()
            throw LlamaAdapterError.contextInitFailed
        }

        guard let batch = llama_batch_ext_init(context) else {
            llama_free(context)
            llama_model_free(model)
            llama_backend_free()
            throw LlamaAdapterError.contextInitFailed
        }
        let sparams = llama_sampler_chain_default_params()
        guard let sampling = llama_sampler_chain_init(sparams) else {
            llama_batch_ext_free(batch)
            llama_free(context)
            llama_model_free(model)
            llama_backend_free()
            throw LlamaAdapterError.contextInitFailed
        }

        if let grammarSampler = llama_sampler_init_grammar(vocab, grammar, "root") {
            llama_sampler_chain_add(sampling, grammarSampler)
        }
        llama_sampler_chain_add(sampling, llama_sampler_init_temp(0.2))
        llama_sampler_chain_add(sampling, llama_sampler_init_dist(42))

        state = LlamaRuntimeState(
            model: model,
            context: context,
            vocab: vocab,
            sampling: sampling,
            batch: batch
        )
    }

    func generate(systemPrompt: String, userTurn: String, maxTokens: Int) async throws -> String {
        guard let state else { throw ModelVerificationFailure.fileMissing }

        llama_memory_clear(llama_get_memory(state.context), true)
        llama_sampler_reset(state.sampling)

        let formattedPrompt = """
        <|im_start|>system
        \(systemPrompt)<|im_end|>
        <|im_start|>user
        \(userTurn)<|im_end|>
        <|im_start|>assistant
        """

        let promptTokens = tokenize(text: formattedPrompt, vocab: state.vocab, addBos: true)
        let contextCapacity = Int(llama_n_ctx(state.context))
        let maxNewTokens = max(16, min(maxTokens, max(16, contextCapacity - promptTokens.count - 8)))
        guard promptTokens.count + 8 < contextCapacity else {
            throw LlamaAdapterError.promptTooLong
        }

        llama_batch_ext_clear(state.batch)
        for index in 0..<promptTokens.count {
            addToken(
                promptTokens[index],
                pos: Int32(index),
                logits: index == promptTokens.count - 1,
                to: state.batch
            )
        }

        guard llama_process(state.context, LLAMA_PROCESS_TYPE_DECODE, state.batch) == 0 else {
            throw LlamaAdapterError.decodeFailed
        }

        var currentPos = Int32(promptTokens.count)
        var pendingUTF8: [CChar] = []
        var output = ""

        for _ in 0..<maxNewTokens {
            if Task.isCancelled { break }
            await Task.yield()

            let nextToken = llama_sampler_sample(state.sampling, state.context, -1)
            if llama_vocab_is_eog(state.vocab, nextToken) {
                break
            }

            let piece = tokenToPiece(token: nextToken, vocab: state.vocab)
            pendingUTF8.append(contentsOf: piece)
            let utf8Bytes = pendingUTF8.map { UInt8(bitPattern: $0) }
            if let decoded = String(bytes: utf8Bytes, encoding: .utf8) {
                pendingUTF8.removeAll()
                output.append(decoded)
            }

            llama_batch_ext_clear(state.batch)
            addToken(nextToken, pos: currentPos, logits: true, to: state.batch)
            currentPos += 1

            guard llama_process(state.context, LLAMA_PROCESS_TYPE_DECODE, state.batch) == 0 else {
                break
            }
        }

        if !pendingUTF8.isEmpty {
            output.append(String(decoding: pendingUTF8.map { UInt8(bitPattern: $0) }, as: UTF8.self))
        }
        return output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func unloadModel() async {
        state = nil
    }

    private func addToken(_ token: llama_token, pos: llama_pos, logits: Bool, to batch: OpaquePointer) {
        let idx = llama_batch_ext_add_token(batch, 0, token)
        guard idx >= 0 else { return }
        var mutablePos = pos
        llama_batch_ext_set_pos(batch, idx, &mutablePos)
        llama_batch_ext_set_output_logits(batch, idx, logits)
    }

    private func tokenize(text: String, vocab: OpaquePointer, addBos: Bool) -> [llama_token] {
        let utf8Count = text.utf8.count
        let capacity = utf8Count + (addBos ? 1 : 0) + 1
        let buffer = UnsafeMutablePointer<llama_token>.allocate(capacity: capacity)
        defer { buffer.deallocate() }
        let count = llama_tokenize(vocab, text, Int32(utf8Count), buffer, Int32(capacity), addBos, true)
        guard count > 0 else { return [] }
        return (0..<Int(count)).map { buffer[$0] }
    }

    private func tokenToPiece(token: llama_token, vocab: OpaquePointer) -> [CChar] {
        let small = UnsafeMutablePointer<Int8>.allocate(capacity: 16)
        small.initialize(repeating: 0, count: 16)
        defer { small.deallocate() }
        let count = llama_token_to_piece(vocab, token, small, 16, 0, false)
        if count >= 0 {
            return Array(UnsafeBufferPointer(start: small, count: Int(count)))
        }
        let needed = Int(-count)
        let large = UnsafeMutablePointer<Int8>.allocate(capacity: needed)
        large.initialize(repeating: 0, count: needed)
        defer { large.deallocate() }
        let written = llama_token_to_piece(vocab, token, large, Int32(needed), 0, false)
        return Array(UnsafeBufferPointer(start: large, count: max(0, Int(written))))
    }

    enum LlamaAdapterError: LocalizedError {
        case modelLoadFailed
        case contextInitFailed
        case promptTooLong
        case decodeFailed

        var errorDescription: String? {
            switch self {
            case .modelLoadFailed:
                return "Could not load the GGUF model file with llama.cpp."
            case .contextInitFailed:
                return "Could not initialize the llama.cpp inference context."
            case .promptTooLong:
                return "The prompt exceeded the local model context window."
            case .decodeFailed:
                return "Local llama.cpp token decoding failed."
            }
        }
    }
}
#endif
