# Changelog (`CHANGELOG.md`)

## [0.8.1] - 2026-12-16
### Added
- `SQLiteStoreSupport` shared SQLite protection/binding helper and `SQLiteAuditStore` (`JAR-045`) with `NSFileProtectionComplete`, 30-day/500-event retention, prune, and purge controls.
- `VoiceActivitySegmenter` (`JAR-031`) with RMS speech detection, pre-roll framing, silence hangover, minimum speech filter, and 15-second utterance cap.
- `LocalModelRegistry` (`JAR-021..023`): pure-Swift streaming FIPS 180-4 SHA-256 verification (`StreamingSHA256`), `DeviceMemoryGuardrail`, and `ToolCallGrammarBuilder` (GBNF).
- `AgentOrchestrator` & `AgentPromptBuilder` (`JAR-011b`, `JAR-043`) with `<untrusted_data>` isolation and fail-closed JSON validation.
- `reminder.list` and `reminder.complete` in `ToolCatalog` and `EventKitToolExecutor` (`JAR-051`).
- `SystemComposerToolExecutor` (`JAR-060..062`) for confirmed WhatsApp, Apple Messages, and Mail draft launching.
- `LocalModelManager`, `SettingsAndModelsView`, updated `AssistantView` / `JarvisRootView` / `JarvisAppServices`, `SpeechRecognitionController` VAD wiring, and `AppleSpeechOutput` (`en-IN` / `hi-IN` / `en-US`).
- `project.yml` (XcodeGen) and `.github/workflows/ios-ci.yml` for Linux/macOS `swift test` and unsigned iOS `.ipa` artifacts (`Jarvis-unsigned.ipa`).
- Complete 19-document developer handover suite at repository root and `ADR-017` / `ADR-018`.

### Verified in Core Tests
- Expanded `JarvisCoreTests` covering `SQLiteAuditStore`, `VoiceActivitySegmenter`, `StreamingSHA256`, `DeviceMemoryGuardrail`, `ToolCallGrammarBuilder`, `AgentOrchestrator` prompt-injection cases, and reminder policy checks.

## [0.8.0] - 2026-11-16
### Baseline (`jarvis-ios-project-v8-whisperkit`)
- `JarvisCore` (55 unit tests): tool contracts, catalog, strict decoder, policy engine, serialized coordinator, EventKit permission mapper, SQLite notes CRUD/search, voice FSM, PCM buffer/resampler.
- `JarvisApp`: SwiftUI shell, Notes tab, confirmation sheet, foreground mic capture, `WhisperKit` 1.1.0 opt-in adapter, `EventKitToolExecutor` (`calendar.*`, `reminder.create`), `xtool.yml`.
