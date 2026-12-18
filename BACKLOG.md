# Engineering Backlog (`BACKLOG.md`)

Authoritative master backlog synced with [docs/BACKLOG.md](docs/BACKLOG.md).

## Epic E0 — Readiness & Build Pipeline
- [ ] **JAR-001** Confirm exact iPhone 13 iOS version & free storage (P0)
- [x] **JAR-002** Choose Windows iOS build route (P0) — GitHub Actions `macos-15` `.ipa` + Windows Sideloadly/AltStore (`ADR-018`); WSL2 + `xtool` retained as secondary option (`ADR-012`)
- [x] **JAR-003** Connect `vipuljain28/jarvis-ios` GitHub repository & CI workflow (P0)
- [ ] **JAR-004** Select project license and review all dependency licenses (`WhisperKit`, `llama.cpp`, Qwen weights) (P1)
- [ ] **JAR-005..007** Optional WSL2/xtool local route (P2 if GitHub Actions + Sideloadly is primary)

## Epic E1 — iOS Shell & Voice Lifecycle
- [x] **JAR-010** SwiftUI app shell & `JarvisApp` entry point (P0)
- [x] **JAR-011a/b** Connect foreground listening, processing, speaking, tool confirmation, and session UI (`AssistantView` + `AgentOrchestrator`) (P0 — unit tested & iOS CI compiled; device test pending)
- [ ] **JAR-012** Foreground microphone permission & lifecycle (P0) — `JAR-012a` code complete; **`JAR-012b` physical iPhone validation pending**

## Epic E2 — Local AI (`llama.cpp` & GGUF)
- [x] **JAR-020** Compile/pin `llama.xcframework` from `ggml-org/llama.cpp` (`b13435`) and wire `LlamaCppInferenceEngine` C-API calls (P0 — CI build & on-device benchmark pending)
- [x] **JAR-021** GGUF import UI, storage path, and streaming SHA-256 verification (`LocalModelRegistry`, `LocalModelManager`) (P0 — core tested; device test pending)
- [x] **JAR-022** Model lifecycle, `DeviceMemoryGuardrail`, and memory-warning unload (P0 — core tested; iPhone Jetsam validation pending)
- [x] **JAR-023** GBNF grammar builder (`ToolCallGrammarBuilder`) & strict constrained tool/reply parser (`AgentOrchestrator`) (P0 — core tested; live `llama.cpp` decoding pending `JAR-020`)
- [ ] **JAR-024** Benchmark `Qwen3.5-0.8B` / `2B` (and `Qwen2.5-1.5B` fallback) on physical iPhone 13 (P0)

## Epic E3 — Speech & Voice Loop
- [x] **JAR-030a/b** Bounded PCM buffer, 16 kHz converter, `WhisperKit` 1.1.0 adapter (`download: false`) (P0)
- [ ] **JAR-030c** Install reviewed multilingual WhisperKit Core ML model on iPhone 13 & validate transcription (P0 — Xcode build verified in CI; model + device test pending)
- [x] **JAR-031** VAD turn-taking & silence hangover segmenter (`VoiceActivitySegmenter`) (P0 — unit tested; acoustic tuning + vDSP resampler check pending)
- [x] **JAR-032** `AVSpeechSynthesizer` output + `en-IN`/`hi-IN`/`en-US` selector (`AppleSpeechOutput`) (P1 — wired; device check pending)
- [ ] **JAR-033** Run full English/Hindi/Hinglish audio + tool corpus on device (P0)

## Epic E4 — Tool Platform & Security
- [x] **JAR-040..042** Typed `ToolCatalog`, `ToolPolicyEngine`, `ToolExecutionCoordinator`, confirmation UI (P0)
- [x] **JAR-043** Automated prompt-injection & malformed-output tests in `AgentOrchestratorTests` (P0 — model-level adversarial testing pending `JAR-020`)
- [x] **JAR-045** Persistent SQLite audit store (`SQLiteAuditStore`) with `NSFileProtectionComplete` & purge/prune controls (P1 — unit tested; iOS file protection pending device test)
- [ ] **JAR-046** Native EventKit adapter + Settings permission request buttons (P1 — source wired; device test pending)
- [x] **JAR-047** Platform-independent EventKit permission mapper (P1)

## Epic E5 — Productivity
- [ ] **JAR-050** EventKit calendar read/create device validation (P1)
- [x] **JAR-051** EventKit reminder read/create/complete source implementation (`reminder.list`, `reminder.create`, `reminder.complete`) (P1 — device test pending)
- [x] **JAR-052** Local SQLite notes CRUD/search + UI (`JAR-052c` physical iPhone validation pending) (P1)
- [ ] **JAR-053** Daily briefing and plan proposal (P1)

## Epic E6 & E7 — Communications, Online & VPS
- [x] **JAR-060..062** Confirmed WhatsApp, Messages, and Mail composer executor (`SystemComposerToolExecutor`) (P2 — device URL-scheme verification pending; provider email OAuth pending)
- [ ] **JAR-063..064** GitHub least-privilege read tools & cited web search (P2)
- [ ] **JAR-070..073** Dedicated read-only VPS HTTPS gateway, threat model, rate limits & audit (P2 / P0 before deployment)

## Epic E8 — Release Readiness
- [ ] **JAR-080..084** Memory/thermal/battery profiling, accessibility/localization pass, offline tests, security review, MVP release checklist (P0)
