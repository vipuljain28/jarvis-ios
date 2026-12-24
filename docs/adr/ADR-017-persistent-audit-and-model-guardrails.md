# ADR-017: Persistent protected audit store, streaming GGUF verification, and agent orchestrator

- Status: Accepted; core unit tests added, iOS SDK and device validation pending
- Date: 2026-12-16

## Context
Jarvis v8 kept tool audit events only in memory, lacked VAD endpointing wiring, lacked a platform-independent GGUF integrity/memory guardrail layer, and did not wire `AssistantView` to an orchestrator or TTS output. Reported external prototypes (`v9–v17`) were unrecovered, so missing capabilities must be rebuilt cleanly from verified contracts.

## Decision
1. Extract shared SQLite connection, bound-parameter, and `NSFileProtectionComplete` helpers into `SQLiteStoreSupport` and add `SQLiteAuditStore` (`AuditEventStoring`) storing redacted audit events (`audit.sqlite`) with 30-day/500-event retention and manual purge.
2. Add `VoiceActivitySegmenter` in `JarvisCore` using RMS speech detection, pre-roll framing, silence hangover, and a 15-second utterance cap.
3. Add pure-Swift streaming SHA-256 verification (`StreamingSHA256`), `DeviceMemoryGuardrail`, and `ToolCallGrammarBuilder` (GBNF) in `JarvisCore`, plus `LocalModelManager` with `.fileImporter` and memory-warning unloading in `JarvisApp`.
4. Add `AgentOrchestrator` and `AgentPromptBuilder` in `JarvisCore` wrapping retrieved data inside `<untrusted_data>` boundaries and routing outputs strictly through `ToolRequestDecoder` and `ToolExecutionCoordinator`.
5. Expand `EventKitToolExecutor` with `reminder.list`/`reminder.complete`, add `SystemComposerToolExecutor` for confirmed WhatsApp/Messages/Mail drafts, and wire `AppleSpeechOutput` (`en-IN`/`hi-IN`/`en-US`) into `AssistantView`.

## Consequences
- All core contracts, SHA-256 hashing, GBNF generation, VAD segmentation, SQLite audit retention, and prompt-injection checks run in `swift test` without Apple-only dependencies.
- Native `llama.cpp` inference remains gated behind `#if canImport(llama)` until `llama.xcframework` is compiled and pinned (`JAR-020`).
- Physical iPhone 13 device testing remains mandatory before claiming production readiness.
