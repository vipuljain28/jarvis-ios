# ADR-015: Explicit foreground microphone lifecycle

- Status: Accepted for the first voice-capture slice; native build/device validation pending
- Date: 2026-11-15

## Context

Jarvis requires hands-free interaction while its iOS app is open, but iOS does not permit a general-purpose third-party assistant to continuously listen in the background. The app also did not yet request microphone permission or own an audio-session lifecycle.

## Decision

- The user explicitly taps Listen while the app is active. Only then does the app request `AVAudioApplication.requestRecordPermission()` and start `AVAudioEngine`.
- Configure `AVAudioSession` with `.playAndRecord` and `.defaultToSpeaker`; do not add a background audio capability.
- Capture mono Float32 PCM frames in memory, preserving the hardware sample rate. Expose them through an `AsyncStream` with `.bufferingNewest(8)` so a stalled/missing consumer cannot create an unbounded audio backlog. The future WhisperKit adapter is responsible for conversion to its required sample rate (normally 16 kHz).
- Do not write microphone PCM to disk or send it to any network endpoint. If no local speech consumer is attached, only the most recent eight frames can remain buffered; older frames are dropped.
- Stop capture on explicit stop, assistant view disappearance, or app scene becoming inactive.
- On audio interruption, stop the engine and remove its tap. After interruption ends, return to idle and require a new explicit user tap; do not restart recording automatically.
- Add `NSMicrophoneUsageDescription` before any microphone API is invoked.
- Keep session state transitions in `VoiceSessionStateMachine` so they can be unit-tested without AVFoundation.

## Consequences

- The UI can now request permission and exercise real foreground microphone capture independently of the not-yet-integrated speech recognizer.
- The current capture adapter exposes a bounded PCM `AsyncStream` but has no WhisperKit consumer. No transcription or end-of-utterance detection is claimed.
- `AVAudioEngine`, `AVAudioSession`, permission prompt and interruption behavior still require an iOS SDK build and physical-device tests. Linux parsing is not native type checking.
- The interruption policy is intentionally conservative: the user must tap again after a call or other interruption.

## Alternatives considered

- Background wake-word listening: rejected because iOS does not provide unrestricted background microphone access to ordinary apps.
- Auto-resume after audio interruption: rejected to avoid unexpected microphone activation.
- Persisting temporary audio files: rejected; future local transcription should consume bounded in-memory audio.
- Apple's remote speech recognition: rejected because the product requirement mandates on-device transcription.

## References

- Apple `AVAudioApplication.requestRecordPermission`: https://developer.apple.com/documentation/avfaudio/avaudioapplication/requestrecordpermission%28completionhandler%3A%29
- Apple `AVAudioEngine`: https://developer.apple.com/documentation/avfaudio/avaudioengine
- Apple `AVAudioNode.installTap`: https://developer.apple.com/documentation/avfaudio/avaudionode/installtap%28onbus%3Abuffersize%3Aformat%3Ablock%3A%29
