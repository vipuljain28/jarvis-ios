# ADR-016: Local WhisperKit transcription boundary

- Status: Accepted for implementation; native build and device validation pending
- Date: 2026-11-16

## Context

Jarvis v7 captures mono Float32 audio in the foreground but has no speech-recognition consumer. WhisperKit requires 16 kHz Float32 audio arrays. The previous package generation changed APIs, and the project must avoid network model inference or implicit model downloads.

## Decision

1. Introduce a platform-independent PCM frame/utterance contract in `JarvisCore`.
2. Bound a single utterance to 15 seconds and reject source sample-rate changes within a turn.
3. Convert to 16 kHz before invoking the ASR runtime.
4. Use the Argmax Open-Source SDK `WhisperKit` product at exact version `1.1.0`, but gate dependency resolution behind `JARVIS_ENABLE_WHISPERKIT=1` until the user's xtool/Apple SDK route is validated.
5. Initialize WhisperKit with an explicitly installed local model directory and `download: false`.
6. Keep audio in memory only; do not persist recordings or send audio to network services.
7. Keep VAD/automatic endpointing separate as JAR-031.

## Consequences

- Core PCM conversion and bounded buffering can be unit-tested on Linux without resolving Apple-only dependencies.
- The default build remains dependency-free; the native ASR-enabled build must set the explicit environment flag.
- The first resampler uses linear interpolation for an initial integration slice. It needs on-device quality/performance validation and may be replaced by a filtered Accelerate implementation.
- A multilingual model must be installed manually. English-only model variants are not acceptable for the English/Hindi/Hinglish requirement.
- Native package resolution, model loading, audio routing, latency, memory and multilingual accuracy remain unverified until tested on the target iPhone.

## Alternatives considered

- Apple Speech framework: rejected for the initial path because the requirement is explicit local Whisper-based recognition and predictable on-device behavior.
- Cloud transcription: rejected because speech recognition must remain on-device and there must be no paid AI API.
- Automatic model download on first launch: rejected to avoid unreviewed network transfer, storage pressure and model licensing/provenance ambiguity.
