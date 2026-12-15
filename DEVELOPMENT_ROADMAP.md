# Development Roadmap (`DEVELOPMENT_ROADMAP.md`)

Synced with [docs/ROADMAP.md](docs/ROADMAP.md).

| Phase | Scope | Exit Gate | Status |
|---|---|---|---|
| **P0** | Environment, repo, GitHub Actions CI (`Jarvis-unsigned.ipa`), sideload workflow | CI builds iOS `.ipa`; device specs recorded | CI ready; iPhone 13 specs/sideload pending |
| **P1** | SwiftUI 3-tab shell, foreground mic, interruption lifecycle, SQLite notes & audit | Builds & runs on iPhone; mic & file protection verified | Source implemented; iOS CI compiled; device test pending |
| **P2** | `llama.cpp` XCFramework (`JAR-020`), GGUF SHA-256 import, RAM guardrails, GBNF | Offline Qwen inference benchmark passes on iPhone 13 | SHA-256, UI, GBNF & `#if canImport(llama)` ready; XCFramework pending |
| **P3** | `WhisperKit` 1.1.0, VAD endpointing, `AVSpeechSynthesizer`, EN/HI/HX corpus | Foreground voice loop stable on iPhone 13 | Source wired; multilingual model & device test pending |
| **P4** | EventKit calendar/reminders (`list`/`create`/`complete`) & local notes | CRUD & permission revocation tests pass on iPhone | Source implemented; device test pending |
| **P5** | WhatsApp / Apple Messages / Mail confirmed composers | User-confirmed handoff tested on device | Source implemented; device test pending |
| **P6** | Daily briefing (`JAR-053`), Keychain OAuth, GitHub & Web search | Least-privilege tools pass prompt-injection suite | Not started |
| **P7** | Dedicated authenticated HTTPS VPS gateway | Threat model, rate limits & isolation review pass | Not started |
| **P8** | Profiling, accessibility, offline/failure hardening, release checklist | 15-min voice/thermal/battery & security audit pass | Not started |
