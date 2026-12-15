# Known Limitations (`KNOWN_LIMITATIONS.md`)

## Hard iOS Platform Restrictions
1. **No continuous background wake-word listening:** iOS restricts always-on third-party microphone capture; Jarvis listens only while open in the foreground after an explicit user tap (`ADR-015`).
2. **No silent WhatsApp / iMessage sending or reading:** Third-party apps cannot read private WhatsApp/iMessage databases or send messages silently without user interaction (`SystemComposerToolExecutor` opens pre-filled composers only).
3. **No unrestricted iOS Settings access:** Only public App Intents/Shortcuts and explicit OS permission prompts are possible.

## Current Technical Gaps in This Repository
1. **No compiled `llama.cpp` runtime yet (`JAR-020`):** `LlamaCppInferenceEngine` is isolated behind `#if canImport(llama)`; local LLM generation returns `.modelUnavailable` until `llama.xcframework` is built, pinned, and linked.
2. **Unverified physical-device execution:** No code has run on a physical iPhone 13 yet. Audio hardware routing, `NSFileProtectionComplete` lock behavior, `WhisperKit` Core ML loading, EventKit persistence, and 4 GB RAM Jetsam pressure remain untested on hardware.
3. **Model assets excluded from Git:** Neither WhisperKit Core ML models nor `.gguf` LLM weights are bundled in the repo or `.ipa`; the user must explicitly install/import reviewed models after installing the app.
4. **Linear PCM resampler:** `PCM16kResampler` uses linear interpolation and should be benchmarked against `Accelerate`/`vDSP` before production.
5. **7-day sideload expiry (Free Apple ID):** Sideloading `Jarvis-unsigned.ipa` with a free Apple ID via Sideloadly or AltStore requires re-signing every 7 days unless upgraded to a paid Apple Developer Program membership.
6. **External integrations deferred:** Email OAuth, GitHub tools, web search, daily briefing, and the VPS HTTPS gateway are not yet implemented.
