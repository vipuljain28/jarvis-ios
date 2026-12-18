# AI Model Strategy (`AI_MODEL_STRATEGY.md`)

Synced with [docs/MODEL_EVALUATION.md](docs/MODEL_EVALUATION.md) and [docs/WHISPERKIT_INTEGRATION.md](docs/WHISPERKIT_INTEGRATION.md).

## Target Hardware Constraints (iPhone 13)
- **RAM:** 4 GB unified memory (practical iOS foreground Jetsam ceiling ~1.8–2.2 GB total across app, Core ML WhisperKit, GGUF weights, and KV cache).
- **Goal:** Zero paid cloud APIs; offline reasoning and transcription once verified local weights are imported.

## Speech Recognition (`WhisperKit` 1.1.0)
- Dependency: `https://github.com/argmaxinc/argmax-oss-swift.git` (`exactVersion: "1.1.0"`).
- Initialized with `download: false` pointing to `Application Support/Jarvis/Models/WhisperKit`.
- Requires a **multilingual** Core ML model (not `tiny.en`) to handle English, Hindi, and Hinglish code-switching.

## Local LLM (`llama.cpp` + GGUF)
- **Candidates to benchmark on iPhone 13:**
  1. `Qwen3.5-0.8B` quantized GGUF (Q4_K_M / Q4_0) — primary memory-constrained candidate when running concurrently with WhisperKit.
  2. `Qwen3.5-2B` quantized GGUF — quality candidate (must prove peak memory and thermal stability under 4 GB RAM).
  3. `Qwen2.5-1.5B-Instruct` GGUF — compatibility fallback.
- **Verification & Guardrails Implemented (`LocalModelRegistry.swift`, `LocalModelManager.swift`):**
  - Streaming 64 KB chunk FIPS 180-4 SHA-256 verification (`StreamingSHA256.verifyGGUF`) before importing `.gguf` files via `.fileImporter`.
  - `DeviceMemoryGuardrail` evaluates `estimatedRAMBytes + runtimeOverhead` against `os_proc_available_memory()` before loading.
  - `UIApplication.didReceiveMemoryWarningNotification` automatically triggers `unloadLLM()`.
  - `ToolCallGrammarBuilder` builds a GBNF grammar restricting `llama.cpp` output to `{"name": <catalog_tool>, "arguments": ...}` or `{"reply": "..."}` while forbidding `request_id`.
- **Remaining Work:** Compile and pin `llama.xcframework` from `ggml-org/llama.cpp` (`JAR-020`), wire C-API inference inside `LlamaCppInferenceEngine`, and run [docs/MODEL_EVALUATION.md](docs/MODEL_EVALUATION.md) (`>= 95%` tool accuracy across EN/HI/HX).
