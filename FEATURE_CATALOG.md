# Feature Catalog (`FEATURE_CATALOG.md`)

| Feature | Target Scope | Status in Repository | Validation Status |
|---|---|---|---|
| Typed tool catalog & strict decoder | 14 tools (`calendar.*`, `reminder.*`, `notes.*`, composers) | Implemented in `ToolCatalog.swift`, `ToolRequestDecoder.swift` | Automated unit tests (`JarvisCoreTests`) |
| Policy engine & one-shot coordinator | Actor serialization, permission recheck, replay guard | Implemented in `ToolPolicyEngine.swift`, `ToolExecutionCoordinator.swift` | Automated unit tests |
| Persistent protected audit trail | SQLite `audit.sqlite`, 30-day/500-event cap, purge | Implemented in `PersistentAuditStore.swift` + Settings UI | Core SQLite tests; iOS file protection pending device test |
| Local SQLite notes + UI | CRUD/search, opt-in toggle, confirmation on update/delete | Implemented in `LocalNotesRepository.swift`, `NotesView.swift` | Core SQLite tests; iOS UI/file protection pending |
| Foreground mic capture | Explicit Listen, interruption/background stop | Implemented in `ForegroundAudioCapture.swift`, `VoiceSessionStateMachine.swift` | FSM unit tests; real device audio test pending |
| VAD endpointing & 16 kHz PCM | Automatic hangover segmentation + 15s cap | Implemented in `VoiceActivitySegmenter.swift`, `PCMUtteranceBuffer.swift` | Automated unit tests; acoustic device tuning pending |
| WhisperKit local STT | `WhisperKit` 1.1.0, `download: false` | Implemented in `WhisperKitLocalTranscriber.swift`, wired via `project.yml` | Compiled in iOS CI; on-device transcription pending model + iPhone |
| Local TTS output | `AVSpeechSynthesizer` with `en-IN` / `hi-IN` / `en-US` | Implemented in `SpeechServices.swift`, wired in `AssistantView.swift` | Compiled in iOS CI; device test pending |
| EventKit calendar & reminders | List/create events, list/create/complete reminders + permission UI | Implemented in `EventKitToolExecutor.swift`, `SettingsAndModelsView.swift` | Mapper unit tests + iOS CI compile; device test pending |
| WhatsApp / Messages / Mail composers | Confirmed deep-link / URL-scheme composer opening | Implemented in `SystemComposerToolExecutor.swift` | Compiled in iOS CI; device URL test pending |
| GGUF import, SHA-256 & RAM guardrail | Streaming SHA-256 verifier, iPhone 13 RAM check, `.fileImporter` | Implemented in `LocalModelRegistry.swift`, `LocalModelManager.swift` | SHA-256 & guardrail unit tests; `.gguf` device test pending |
| GBNF grammar & Agent orchestrator | Constrained JSON grammar + `<untrusted_data>` isolation | Implemented in `ToolCallGrammarBuilder`, `AgentOrchestrator.swift` | Automated prompt-injection & orchestrator tests |
| `llama.cpp` C-API native engine | Link compiled `llama.xcframework` + token generation | Protocol + `#if canImport(llama)` boundary present; XCFramework absent | Blocked on building/pinning `llama.xcframework` (`JAR-020`) |
| Daily briefing, GitHub, Web, VPS | Planner, Keychain OAuth/PAT, web citations, HTTPS VPS gateway | Not implemented | Deferred behind local loop & device validation |
