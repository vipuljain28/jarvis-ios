# jarvis-ios

> **Jarvis iOS — Personal On-device Voice Assistant**
> Target: iPhone 13 (iOS 17+), English / Hindi / Hinglish, local-first AI, zero incremental cost.

See [PROJECT_MASTER.md](PROJECT_MASTER.md), [CURRENT_STATE.md](CURRENT_STATE.md), and [AGENT_INSTRUCTIONS.md](AGENT_INSTRUCTIONS.md) for the full developer handover package.

A privacy-first iPhone assistant for English, Hindi and Hinglish. Initial target: zero incremental operating cost and on-device AI inference.

## Status
**Core tool-contract, local-notes, foreground microphone and optional local WhisperKit adapter source slices are implemented; a SwiftPM `JarvisApp` product, xtool manifest, app composition root, Notes UI and explicit microphone control are present. Native iOS build and physical-device validation remain pending.**

## Non-negotiable constraints
- LLM inference, speech recognition and speech synthesis remain on-device.
- Network access is permitted only for explicitly requested external actions (web search, GitHub, email provider, user's VPS).
- No paid AI APIs or paid infrastructure in the initial release.
- Foreground hands-free listening only. No promise of unrestricted background wake-word listening.
- All external or destructive actions pass through typed tools, authorization checks and confirmation policies.
- Never expose root/SSH access or production database credentials to the agent.

## Proposed baseline
- SwiftUI, Swift concurrency, MVVM boundaries
- llama.cpp with a small quantized GGUF model; benchmark on the target iPhone before locking model/version
- WhisperKit for local speech recognition
- AVSpeechSynthesizer for speech output
- EventKit for Calendar and Reminders
- App Intents / Shortcuts for supported system integrations
- SwiftData or SQLite for local data; Keychain for secrets

## Repository map
- `docs/` — requirements, architecture, ADRs, security, dependency notes, WSL2/xtool setup, notes implementation, model and prompt-injection test corpora, roadmap, backlog
- `JarvisApp/` — initial source boundaries and typed agent contracts
- `Tests/` — unit tests and validation strategy

## First run
Native iOS compilation can be evaluated on Windows through WSL2 + xtool, with important SDK, signing and native-framework compatibility caveats. Follow `docs/WSL_XTOOL_SETUP.md`. xtool packages the SwiftUI `@main` app from the `JarvisApp` SwiftPM library product; the configured bundle ID is a temporary placeholder.

## Implemented core slice
- Strict local tool-call decoder and typed tool catalogue.
- Permission/risk policy and SwiftUI confirmation presentation.
- Actor-based execution coordinator with one-shot approval, permission recheck, replay protection, and bounded redacted in-memory audit trail.
- Actor-isolated SQLite notes repository with create/list/search/get/update/delete tools; note updates and deletions are confirmation-gated and iOS storage is configured for complete file protection (device validation pending).
- SwiftUI Notes tab with search, create, edit and confirmed delete; assistant access is off by default and permission-gated.
- Foreground microphone start/stop with OS permission request, visible listening state, bounded mono PCM `AsyncStream`, audio-interruption handling and stop-on-background/disappear. A 15-second utterance buffer, 16 kHz converter and opt-in WhisperKit 1.1.0 local adapter are wired to consume the stream when the package is enabled and a local model is installed; model weights are not bundled or auto-downloaded. See `docs/VOICE_CAPTURE.md` and `docs/WHISPERKIT_INTEGRATION.md`.
- App composition root registers notes and EventKit executors with the serialized coordinator; decoded model tool requests use this coordinator.
- Platform-independent EventKit permission mapper plus native adapter implementation specification.
- 55 platform-independent unit tests currently pass on Swift 6.2.1/Linux.

## Current blockers
1. Verify WSL2 Ubuntu 24.04 installation on the user's Windows laptop; Swift 6.4 and xtool are not installed/verified in this run.
2. Obtain explicit approval before downloading the Xcode SDK archive or starting Apple authentication.
3. The public `vipuljain28/jarvis-ios` repository is located but contains only a title-only README and initial commit; the local v7/v8 source has not been pushed.
4. Confirm exact iPhone model, iOS version and free storage, then install a reviewed multilingual WhisperKit model and validate native build, local model performance and Hindi/Hinglish transcription on-device.

## Core package tests
Run the platform-independent policy/decoder tests with Swift 6:

```bash
swift test
```

The current suite covers permission denial, unknown tools, unexpected arguments, wrong types, oversized values, confirmation binding, malformed output, model-supplied request-ID rejection, SQLite notes persistence/CRUD/search, and notes confirmation policy. The assistant screen can display recognized text when the opt-in WhisperKit build and local model are available; native validation remains pending. Notes and EventKit adapters are registered in the app coordinator; native build and device acceptance remain pending. The audit trail is still bounded in-memory only.
