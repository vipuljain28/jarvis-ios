# Test Strategy (`TEST_STRATEGY.md`)

Synced with [Tests/VALIDATION_PLAN.md](Tests/VALIDATION_PLAN.md), [docs/MODEL_EVALUATION.md](docs/MODEL_EVALUATION.md), and [docs/PROMPT_INJECTION_TESTS.md](docs/PROMPT_INJECTION_TESTS.md).

## 1. Automated Cross-Platform Core Tests (`JarvisCoreTests`)
Executed on Linux (`ubuntu-24.04` Swift 6.0 container) and macOS via `.github/workflows/ios-ci.yml`:
- `ToolRequestDecoderTests`: strict JSON decode, markdown fence stripping, local `requestID`, 32 KB limit, forged `request_id` rejection.
- `ToolPolicyEngineTests`: allowlist, scope enforcement (`calendar.read`, `reminders.read/write`, `notes.read/write`), type/length checks, revocation at confirmation.
- `ToolExecutionCoordinatorTests`: actor serialization, one-shot confirmation, concurrent replay guard, missing executor fail-closed, mismatched result ID.
- `PersistentAuditStoreTests`: SQLite audit persistence across reopen, retention pruning, `purgeAll`, redaction of arguments/note bodies.
- `LocalNotesRepositoryTests` & `LocalNotesToolExecutorTests`: SQLite CRUD, LIKE wildcard escaping, Unicode/embedded-NUL preservation, confirmation gating.
- `NativePermissionMapperTests`: iOS 17 `fullAccess` vs `writeOnly` vs denied/restricted mapping.
- `VoiceSessionStateMachineTests`: permission gating, denial retry, interruption stop/reset, backgrounding stop.
- `PCMUtteranceBufferTests` & `VoiceActivitySegmenterTests`: 48/44.1 kHz -> 16 kHz resampling, silence hangover segmentation, transient noise discard, 15s cap.
- `LocalModelRegistryTests`: NIST FIPS 180-4 SHA-256 vectors, GGUF extension/mismatch verification, `DeviceMemoryGuardrail`, GBNF grammar coverage.
- `AgentOrchestratorTests`: conversational reply, tool dispatch + confirmation hold, model unavailable, prompt-injection cases (`PI-005`..`PI-010`).

## 2. Automated iOS SDK Build Verification (`.github/workflows/ios-ci.yml`)
- Runs `xcodegen generate` + `xcodebuild` for `generic/platform=iOS` on `macos-15`, compiling `JarvisApp` + `JarvisCore` + `WhisperKit` 1.1.0, verifying `Info.plist` privacy keys, and packaging `Jarvis-unsigned.ipa`.

## 3. Mandatory Physical iPhone 13 Acceptance Gates (Manual Device Tests)
No feature is production-ready until verified on the physical iPhone 13:
- **Build & Install:** Sideload `Jarvis-unsigned.ipa` via Sideloadly or AltStore (or `xtool`); verify launch without premature permission prompts.
- **Audio & WhisperKit:** Grant/deny mic permission; test backgrounding, view disappear, phone call interruption (no auto-resume); test English/Hindi/Hinglish recordings in quiet/noisy environments with a local multilingual Core ML model.
- **Local LLM (`JAR-024`):** After linking `llama.xcframework`, pass `>= 95%` accuracy on the 20-prompt EN/HI/HX corpus, peak RAM under iOS Jetsam limits alongside WhisperKit, 15-minute thermal/battery test, and airplane-mode execution.
- **Data Protection & EventKit:** Verify `notes.sqlite` / `audit.sqlite` unavailability when locked; test Calendar/Reminders permission revocation and save persistence in Apple apps; test WhatsApp/Messages/Mail composer handoff.
