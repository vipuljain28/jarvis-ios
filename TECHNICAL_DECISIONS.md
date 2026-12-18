# Technical Decisions (`TECHNICAL_DECISIONS.md`)

Full Architecture Decision Records (ADRs) live in [docs/adr/](docs/adr/).

| ADR | Decision | Status |
|---|---|---|
| ADR-001 | Native iOS (SwiftUI + MVVM/clean boundaries) & local-first AI | Accepted |
| ADR-002 | `llama.cpp` + Metal + GGUF (`Qwen3.5-0.8B` / `2B`, `Qwen2.5-1.5B` fallback) | Proposed (device benchmark pending) |
| ADR-003 | `WhisperKit` local STT + `AVSpeechSynthesizer` TTS | Accepted |
| ADR-004 | Deterministic tool execution & fixed registry; no arbitrary shell/SQL | Accepted |
| ADR-005 | Dedicated authenticated HTTPS VPS gateway; zero SSH/root/DB creds | Accepted |
| ADR-006 | Zero incremental cost MVP; external network only for explicit actions | Accepted |
| ADR-007 | Strict JSON decode + locally generated `requestID` | Accepted |
| ADR-008 | Upstream runtime pinning (`argmax-oss-swift` 1.1.0, `ggml-org/llama.cpp`) | Accepted |
| ADR-009 | Actor-serialized `ToolExecutionCoordinator` + redacted audit events | Accepted |
| ADR-010 | Least-privilege EventKit authorization mapping (`fullAccess` vs `writeOnly`) | Accepted |
| ADR-011 | `EventKitToolExecutor` isolated in `JarvisApp/Integrations` | Proposed pending device test |
| ADR-012 | Windows + WSL2 + `xtool` evaluation route | Accepted (gated) |
| ADR-013 | Actor-isolated SQLite local notes with `NSFileProtectionComplete` | Accepted |
| ADR-014 | SwiftPM `JarvisApp` library product + `xtool.yml` + Notes UI | Accepted |
| ADR-015 | Explicit foreground microphone lifecycle + stop-on-interruption | Accepted |
| ADR-016 | Bounded 15s PCM buffer + `WhisperKit` 1.1.0 (`download: false`) | Accepted |
| ADR-017 | Persistent `SQLiteAuditStore`, streaming SHA-256, GBNF & iPhone memory guardrails | Accepted |
| ADR-018 | XcodeGen `project.yml` + GitHub Actions `macos-15` CI producing `Jarvis-unsigned.ipa` for Windows sideloading | Accepted |
