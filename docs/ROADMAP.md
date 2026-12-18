# Delivery roadmap

Estimates are engineering effort ranges, not calendar promises. Device/Mac access and model feasibility are critical dependencies.

| Phase | Scope | Exit gate |
|---|---|---|
| P0 | Confirm device, Mac, repository, storage; bootstrap project | Build environment ready |
| P1 | SwiftUI shell, microphone permission/audio lifecycle, local persistence | App builds and runs on device; foreground capture and interruption behavior verified |
| P2 | llama.cpp model loading and structured output | Offline inference benchmark passes |
| P3 | WhisperKit, VAD, TTS, English/Hindi/Hinglish evaluation | Foreground voice loop stable |
| P4 | EventKit calendar/reminders and local notes | CRUD and permission tests pass |
| P5 | WhatsApp/Messages/email composition | User-confirmed composition flow works |
| P6 | GitHub and online research tools | Least-privilege integrations pass |
| P7 | VPS read-only gateway | Isolation/security review passes |
| P8 | Planning, hardening, accessibility, battery/thermal tests | MVP acceptance checklist passes |

## Core tool execution progress
The platform-independent confirmation, replay protection and redacted in-memory audit slice is implemented and tested. The foreground microphone lifecycle is implemented in iOS source with a tested platform-independent state machine; native device validation and the WhisperKit consumer remain open. The SwiftUI approval flow now routes through the app coordinator; notes and EventKit executors are registered, and notes UI is wired. Remaining native work includes EventKit permission request UI/device tests, persistent protected audit storage, and iOS SDK/device validation.

## Recommended sequence
Do not start GitHub/email/VPS integrations before the local voice loop and deterministic tool framework are stable. Do not deploy anything to the production VPS during early development.

## 2026-11-16 speech pipeline update
- Completed the platform-independent PCM/utterance pipeline and a guarded WhisperKit 1.1.0 adapter source slice.
- Remaining before the ASR milestone can be called done: resolve the opt-in package with the native Apple SDK, install a multilingual model explicitly, type-check/build on iOS and verify English/Hindi/Hinglish on the target iPhone.
- VAD/automatic endpointing remains JAR-031.
