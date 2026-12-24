# Foreground microphone capture

## Scope

This slice proves the iOS permission and audio-session lifecycle. It does **not** yet provide speech recognition, voice activity detection (VAD), end-of-utterance detection or a conversation loop.

## Capture contract

`ForegroundAudioCapture.start()` must be called only after an explicit user action while the app is active. It:

1. Requests microphone permission through `AVAudioApplication.requestRecordPermission()`.
2. Configures `AVAudioSession` as `.playAndRecord` with `.defaultToSpeaker`.
3. Installs an `AVAudioEngine` input tap and starts the engine.
4. Downmixes each input buffer to mono Float32 and preserves the hardware sample rate in `AudioInputFrame`.
5. Exposes frames through `frameStream`, an `AsyncStream` with `.bufferingNewest(8)`.

The eight-frame cap is a backpressure safeguard, not an utterance buffer. At 48 kHz with 1,024-frame callbacks it represents roughly 170 ms. A future local consumer must drain the stream promptly and append samples to its own strictly bounded in-memory utterance buffer. If the consumer falls behind, older stream frames are dropped rather than allowing unbounded memory growth.

## Lifecycle

- Explicit Stop: stop the engine, remove the input tap, finish the stream and deactivate the audio session.
- Assistant view disappears: same as Stop.
- App scene becomes inactive: same as Stop.
- Audio interruption begins: stop the engine and remove the tap; do not resume automatically.
- Audio interruption ends: return to idle. The user must tap Listen again.
- Permission denied: enter failed state and show Settings guidance; do not attempt to record.

No background audio capability is configured. No raw audio file is created and no network endpoint receives PCM data.

## WhisperKit integration contract (not implemented yet)

The next adapter should:

- Consume `frameStream` on-device and immediately append each frame to a bounded ring/utterance buffer.
- Convert from the source sample rate to the selected WhisperKit model's expected 16 kHz mono Float32 format.
- Use VAD to detect speech start/end and enforce a maximum utterance duration.
- Invoke the pinned open-source WhisperKit API locally; do not use Argmax Pro or a remote transcription endpoint.
- Return transcript text plus language metadata to the conversation orchestrator.
- Clear the utterance buffer after transcription, cancellation or session stop.
- Expose dropped-frame/overflow telemetry without recording audio samples or transcript text in diagnostic logs.

## Validation still required

Run the microphone permission, route, interruption, background and view-disappearance tests in `Tests/VALIDATION_PLAN.md` on a physical iPhone after an iOS SDK build is available. Linux tests only cover `VoiceSessionStateMachine`; they do not type-check or execute AVFoundation code.

## Local transcription consumer (2026-11-16)
The microphone stream is now consumed by `SpeechRecognitionController` when the local WhisperKit model is installed and the build is enabled with `JARVIS_ENABLE_WHISPERKIT=1`. Each user-stopped utterance is limited to 15 seconds and converted to mono 16 kHz Float32. See `docs/WHISPERKIT_INTEGRATION.md` for the model path, explicit no-download policy and validation limits. VAD-based automatic endpointing is still a separate backlog item; the user currently taps Stop to end a turn.
