# Current State (`CURRENT_STATE.md`)

## What Exists and Works in Source Today
- **Platform-independent `JarvisCore` (`Sources/JarvisCore/`)**:
  - Typed tool catalog (14 allowlisted tools), strict JSON decoder, schema/permission policy engine, serialized `ToolExecutionCoordinator`.
  - Persistent SQLite notes repository + executor (`notes.sqlite`) and persistent SQLite audit store (`audit.sqlite`) via shared `SQLiteStoreSupport`.
  - Foreground voice session FSM, 15s PCM utterance buffer, 16 kHz linear resampler, and `VoiceActivitySegmenter` (energy VAD + hangover).
  - Pure-Swift streaming SHA-256 GGUF verifier, iPhone memory guardrail, GBNF grammar builder, and `<untrusted_data>`-isolated `AgentOrchestrator`.
- **iOS 17+ `JarvisApp` (`JarvisApp/`)**:
  - Three-tab UI (`Assistant`, `Notes`, `Models & Tools`).
  - `ForegroundAudioCapture` + `SpeechRecognitionController` + `WhisperKitLocalTranscriber` (1.1.0) + `AppleSpeechOutput` (`en-IN` / `hi-IN` / `en-US`).
  - `EventKitToolExecutor` (`calendar.list_events`, `calendar.create_event`, `reminder.create`, `reminder.list`, `reminder.complete`) + EventKit permission buttons in Settings.
  - `SystemComposerToolExecutor` (confirmed WhatsApp, Messages, and Mail URL composers).
  - `LocalModelManager` + `.fileImporter` for `.gguf` files with SHA-256 checks and automatic memory-warning unload.
- **Automated Build & Packaging (`.github/workflows/ios-ci.yml` + `project.yml`)**:
  - Compiles `JarvisCore` tests on Linux/macOS and builds an unsigned `Jarvis.app` / `Jarvis-unsigned.ipa` with Xcode + `WhisperKit` 1.1.0 on GitHub Actions `macos-15`.

## What Is Still Missing or Unverified
1. **`llama.cpp` XCFramework binary & C-API wiring (`JAR-020`):** `LlamaCppInferenceEngine` is isolated behind `#if canImport(llama)`; the pinned `llama.xcframework` is not yet built/linked, so local LLM text/tool generation returns `.modelUnavailable` until linked.
2. **Physical iPhone 13 validation (`JAR-001`, `JAR-012b`, `JAR-030c`, `JAR-052c`):** Audio hardware, `NSFileProtectionComplete`, EventKit prompts, WhisperKit Hindi/Hinglish WER, and GGUF RAM/thermal limits have not yet been executed on a physical iPhone 13.
3. **Anti-aliased vDSP resampling:** `PCM16kResampler` uses linear interpolation and needs on-device quality benchmarking against Accelerate/vDSP.
4. **Later integrations (`JAR-053`, `JAR-063..073`):** Daily briefing, Keychain OAuth/PAT, GitHub read/write adapters, web research, and VPS HTTPS gateway remain unimplemented.
