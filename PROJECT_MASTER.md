# Project Master (`PROJECT_MASTER.md`)

## Vision & Objective
**Jarvis iOS** is a privacy-first, local-first personal voice assistant targeting **iPhone 13 (iOS 17+)** with **zero incremental operating cost**. It understands **English, Hindi, and Hinglish** requests and executes safe, permission-gated actions through native iOS capabilities and explicitly approved external integrations.

## Core Design Pillars
1. **On-device AI by default:** Speech recognition (`WhisperKit`), reasoning (`llama.cpp` + quantized Qwen GGUF), and speech synthesis (`AVSpeechSynthesizer`) run locally on the iPhone after explicit local model installation.
2. **Deterministic safety boundary:** The LLM only proposes typed JSON (`{"name": ..., "arguments": ...}`) or a conversational `{"reply": ...}`. Deterministic Swift code generates `requestID`, validates schemas/permissions, enforces one-shot confirmation, and executes adapters.
3. **Strict iOS realism:** Foreground-only listening, user-confirmed message/mail composers (never silent send), and public Apple EventKit/App Intents boundaries.
4. **Zero-cost, Windows-compatible workflow:** Windows development pairs with **GitHub Actions `macos-15` runners** (`project.yml` + `.github/workflows/ios-ci.yml`) to compile the iOS app into `Jarvis-unsigned.ipa` for Windows sideloading via **Sideloadly** or **AltStore** (with `xtool.yml` preserved as a WSL2 fallback).

## Source Provenance
- **Available baseline:** `v8` source (`jarvis-ios-project-v8-whisperkit`) + incremental core/app/CI completions added in the current slice.
- **Unrecovered target (`v9–v17`):** Earlier external ChatGPT sessions reportedly explored GGUF import, model management, `llama.cpp` adapter, memory guardrails, and GBNF grammar generation (`v13–v17`). Those source files were not recovered; clean boundary implementations and contracts are now rebuilt in `JarvisCore`/`JarvisApp`, while the compiled `llama.cpp` XCFramework binary and physical iPhone 13 benchmarks remain pending (`JAR-020`, `JAR-024`).
