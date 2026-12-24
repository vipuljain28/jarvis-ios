# Implementation History (`IMPLEMENTATION_HISTORY.md`)

Full chronological engineering log lives in [docs/PROGRESS.md](docs/PROGRESS.md).

| Milestone | Scope | Source State |
|---|---|---|
| **v1 (2026-11-11)** | Product requirements, local-first architecture, security baseline, ADR-001..006, backlog & roadmap | Preserved in `docs/` |
| **v2 (2026-11-11 – 11-12)** | `JarvisCore` package, `ToolCatalog`, `ToolRequestDecoder`, `ToolPolicyEngine`, `ToolExecutionCoordinator`, `ToolApprovalViewModel`, `NativePermissionMapper` (30 tests) | Verified in `Sources/JarvisCore/` & `Tests/` |
| **v3 (2026-11-13)** | `EventKitToolExecutor` source, `docs/WSL_XTOOL_SETUP.md`, ADR-011..012 | Verified in `JarvisApp/Integrations/` |
| **v4 (2026-11-13)** | `CSQLite` module, `SQLiteNotesRepository`, `LocalNotesToolExecutor`, ADR-013 (41 tests) | Verified in `Sources/` & `Tests/` |
| **v5 (2026-11-14)** | `JarvisApp` SwiftPM library product, `xtool.yml`, `JarvisAppServices`, `NotesView`, ADR-014 | Verified in `Package.swift` & `JarvisApp/` |
| **v6 (2026-11-15)** | `VoiceSessionStateMachine`, `ForegroundAudioCapture`, `NSMicrophoneUsageDescription`, ADR-015 (47 tests) | Verified in `Sources/` & `JarvisApp/` |
| **v7–v8 (2026-11-16)** | `PCMUtteranceBuffer`, `PCM16kResampler`, `WhisperKitLocalTranscriber` (`argmax-oss-swift` 1.1.0 behind `JARVIS_ENABLE_WHISPERKIT=1`), `SpeechRecognitionController`, ADR-016 (55 tests) | Verified `v8` starting archive |
| **v9–v17 (reported externally)** | Reported GGUF import, model UI, `llama.cpp` adapter, lifecycle & GBNF in external ChatGPT chats | **Source archives unrecovered** |
| **v8.1 Handover + Core/App/CI Slice (2026-12-16)** | `SQLiteAuditStore` (`JAR-045`), `VoiceActivitySegmenter` (`JAR-031`), `StreamingSHA256` + `DeviceMemoryGuardrail` + `ToolCallGrammarBuilder` (`JAR-021..023` core), `AgentOrchestrator` (`JAR-011b`/`JAR-043`), `reminder.list`/`complete` (`JAR-051`), `SystemComposerToolExecutor` (`JAR-060..062`), `SettingsAndModelsView`, `AppleSpeechOutput` wiring (`JAR-032`), `project.yml` + `.github/workflows/ios-ci.yml`, and the 19-file handover suite | Verified in repository & GitHub Actions CI |
