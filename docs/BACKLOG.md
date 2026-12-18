# Engineering backlog

Priority: P0 = blocking foundation; P1 = MVP; P2 = later integration.

## Epic E0 — Project readiness
- [ ] JAR-001 Confirm exact iPhone model, iOS version and free storage (P0)
- [x] JAR-002 Confirm Mac/Xcode access or choose build route (P0) — selected GitHub Actions `macos-15` `.ipa` + Windows Sideloadly/AltStore (`ADR-018`); WSL2 + `xtool` retained as secondary option (`ADR-012`).
- [x] JAR-003 Create/connect `vipuljain28/jarvis-ios` GitHub repository (P0) — connected via review branch/PR and `.github/workflows/ios-ci.yml` (`ADR-018`).
- [ ] JAR-004 Select licence and review dependency licences (P1)

## Epic E1 — iOS shell
- [x] JAR-010 Create SwiftUI app target and app lifecycle (P0) — SwiftPM `JarvisApp` library product and iOS `@main` shell added; native SDK build/device launch still pending.
- [ ] JAR-011 Build assistant screen with visible listening/thinking/executing states (P0)
  - [x] JAR-011a Add visible foreground listening/setup states and live execution status surface.
  - [x] JAR-011b Connect transcription, reasoning, speaking and tool-execution phases to the same session UI. (Source wired via `AgentOrchestrator`, `ToolApprovalViewModel`, `AppleSpeechOutput`, `AssistantView`; device test pending.)
- [ ] JAR-012 Add microphone permission and audio-session lifecycle (P0)
  - [x] JAR-012a Add explicit microphone permission request, AVAudioEngine capture, interruption handling and stop-on-background/disappear behavior.
  - [ ] JAR-012b Validate native build, permission prompt, real microphone frames, interruptions and foreground-only behavior on iPhone.
- [ ] JAR-013 Add local persistence abstraction (P1)

## Epic E2 — Local AI
- [x] JAR-020 Integrate llama.cpp through a pinned, reproducible dependency (P0) — `ggml-org/llama.cpp` `b13435` XCFramework linked in CI (`project.yml`) and wired in `LlamaCppInferenceEngine`; device benchmark pending JAR-024
- [x] JAR-021 Add model download/import and integrity verification (P0) — streaming pure-Swift SHA-256 verifier + `.fileImporter` UI implemented (`LocalModelRegistry`, `LocalModelManager`)
- [x] JAR-022 Implement model lifecycle and memory guardrails (P0) — `DeviceMemoryGuardrail` + memory-warning auto-unload implemented; iPhone 13 Jetsam verification pending
- [x] JAR-023 Implement constrained structured tool output parser (P0) — `ToolCallGrammarBuilder` (GBNF) + `AgentOrchestrator` + `ToolRequestDecoder` implemented; live `llama.cpp` execution pending JAR-020
- [ ] JAR-024 Benchmark Qwen3.5-0.8B / 2B candidates on actual iPhone (P0) — protocol in `docs/MODEL_EVALUATION.md`; blocked on device/Mac

## Epic E3 — Voice
- [ ] JAR-030 Integrate WhisperKit local transcription (P0)
  - [x] JAR-030a Add bounded PCM utterance buffering, 16 kHz conversion, transcriber protocol and unit tests.
  - [x] JAR-030b Add WhisperKit 1.1.0 opt-in package pin, local-only adapter (`download: false`) and Assistant transcript consumer.
  - [ ] JAR-030c Resolve/build the enabled dependency with the native Apple SDK, install an explicitly reviewed multilingual model and validate transcription on iPhone.
  - Note: the first resampler is linear interpolation and must be evaluated/replaced with anti-aliased conversion before release.
- [x] JAR-031 Add VAD and turn-taking (P0) — `VoiceActivitySegmenter` implemented and wired behind `Auto VAD` toggle in `SpeechRecognitionController`; acoustic device tuning pending.
- [x] JAR-032 Add AVSpeechSynthesizer output and language selection (P1) — `AppleSpeechOutput` (`en-IN`, `hi-IN`, `en-US`) wired to `AssistantView`; device verification pending.
- [ ] JAR-033 Build English/Hindi/Hinglish evaluation corpus (P0)

## Epic E4 — Tool platform
- [x] JAR-040 Define typed Tool protocol and registry (P0) — `Sources/JarvisCore/ToolContracts.swift`, `ToolCatalog.swift`
- [x] JAR-041 Implement schema validation and risk policy (P0) — `ToolPolicyEngine.swift`
- [x] JAR-042 Add confirmation UI and execution audit log (P0) — confirmation UI plus serialized `ToolExecutionCoordinator`, one-shot confirmation, replay/ID-collision rejection and bounded redacted in-memory audit events; see ADR-009
- [x] JAR-043 Add prompt-injection and malformed-output tests (P0) — malformed-output, `<untrusted_data>` wrapping, and `PI-005..PI-010` orchestrator tests automated in `AgentOrchestratorTests`; live model adversarial tests remain pending JAR-020.
- [x] JAR-045 Persist audit events with iOS data protection and retention/deletion controls (P1) — `SQLiteAuditStore` + Settings purge control added; device file-protection check pending.
- [ ] JAR-046 Implement native EventKit calendar/reminder executors and iOS permission request flows (P1) — adapter and Settings permission buttons added; device acceptance tests remain.
- [x] JAR-047 Map EventKit authorization states to core tool permissions (P1) — `NativePermissionMapper.swift`; six permission-mapping tests

## Epic E5 — Productivity
- [ ] JAR-050 EventKit permission and calendar read/create (P1) — source adapter drafted; native validation pending
- [x] JAR-051 EventKit reminder read/create/complete (P1) — `reminder.list`, `reminder.create`, and `reminder.complete` implemented in `EventKitToolExecutor`; device validation pending
- [x] JAR-052 Assistant-owned local notes CRUD/search (P1) — core, app composition, opt-in assistant permission and native list/editor UI source are implemented; iOS build/device validation remains.
  - [x] JAR-052a Implement actor-isolated SQLite CRUD/search, six allowlisted tools, read/write scopes and confirmation tests.
  - [x] JAR-052b Register the notes executor in the app coordinator and add accessible notes list/editor UI with explicit delete confirmation.
  - [ ] JAR-052c Validate SQLite linking, iOS file protection, search/edit/delete UI and assistant permission revocation on a physical iPhone.
- [ ] JAR-053 Daily briefing and plan proposal (P1)

## Epic E6 — Communications and online tools
- [x] JAR-060 WhatsApp message preparation/deep-link flow (P2) — `SystemComposerToolExecutor` implemented; device verification pending
- [x] JAR-061 Messages composer flow (P2) — `SystemComposerToolExecutor` implemented; device verification pending
- [ ] JAR-062 Email composition; later provider OAuth (P2) — `mailto:` draft composer implemented; provider OAuth pending
- [ ] JAR-063 GitHub read-only tools and least-privilege auth (P2)
- [ ] JAR-064 Web search adapter with citations/source links (P2)

## Epic E7 — VPS
- [ ] JAR-070 Define dedicated read-only VPS API contract (P2)
- [ ] JAR-071 Threat model and isolation review (P0 before deployment)
- [ ] JAR-072 Implement status/backup endpoints only (P2)
- [ ] JAR-073 Add auth, rate limits, audit, idempotency and monitoring (P0 before deployment)

## Epic E8 — Release readiness
- [ ] JAR-080 Device memory/thermal/battery profiling (P0)
- [ ] JAR-081 Accessibility and localization pass (P1)
- [ ] JAR-082 Offline and network-failure tests (P1)
- [ ] JAR-083 Security and privacy review (P0)
- [ ] JAR-084 MVP acceptance test and release checklist (P0)

## Epic E0 — Windows/xtool build route
- [ ] JAR-005 Install WSL2 Ubuntu 24.04 and Swift 6.4; verify on user's Windows laptop (P0)
- [ ] JAR-006 Install xtool and validate USB iPhone passthrough (P0)
- [ ] JAR-007 Obtain user approval for Xcode XIP download and Apple authentication; install SDK only after approval (P0)
- [x] JAR-008 Add SwiftPM SwiftUI app library product and xtool.yml without disturbing JarvisCore tests (P0) — temporary bundle ID placeholder must be replaced before signing; native build pending.
