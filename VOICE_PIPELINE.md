# Voice Pipeline (`VOICE_PIPELINE.md`)

Synced with [docs/VOICE_CAPTURE.md](docs/VOICE_CAPTURE.md) and [docs/WHISPERKIT_INTEGRATION.md](docs/WHISPERKIT_INTEGRATION.md).

## End-to-End Foreground Flow
1. **Explicit Start (`ForegroundAudioCapture`):** User taps Microphone while app is active (`scenePhase == .active`). Requests `AVAudioApplication.requestRecordPermission()`, configures `AVAudioSession` (`.playAndRecord`, `.defaultToSpeaker`), and installs an `AVAudioEngine` input tap (buffer `1024`, downmixed to mono Float32, preserving hardware sample rate).
2. **Backpressure & Segmentation (`VoiceActivitySegmenter` / `PCMUtteranceBuffer`):**
   - `AsyncStream` uses `.bufferingNewest(8)` so slow consumers never grow unbounded queues.
   - With `Auto VAD` enabled, `VoiceActivitySegmenter` tracks RMS speech energy, 3-frame pre-roll, `1.1s` silence hangover, `0.25s` minimum speech filter, and `15s` hard utterance cap before flushing `PCM16kResampler` 16 kHz mono samples.
   - With `Auto VAD` disabled, tapping Stop flushes `PCMUtteranceBuffer` to 16 kHz mono.
3. **On-Device Transcription (`SpeechRecognitionController` -> `WhisperKitLocalTranscriber`):** Transcribes 16 kHz Float32 PCM locally with `download: false`.
4. **Reasoning & Policy (`AgentOrchestrator` -> `ToolApprovalViewModel`):** Passes transcript into local `AgentOrchestrator`; tool calls pass strict decode/policy/confirmation (`ToolConfirmationView`).
5. **Spoken Output (`AppleSpeechOutput`):** `AVSpeechSynthesizer` speaks responses using selected locale (`en-IN`, `hi-IN`, `en-US`) when `Speak` is enabled.

## Lifecycle & Safety Rules
- App leaving foreground (`scenePhase != .active`) or `AssistantView.onDisappear` immediately stops `ForegroundAudioCapture`, cancels transcription, and stops `AppleSpeechOutput`.
- Audio interruptions (`AVAudioSession.interruptionNotification`) stop capture and return `VoiceSessionStateMachine` to `.idle` on end — requiring a fresh user tap.
- `PCM16kResampler` currently uses linear interpolation; validate/upgrade with `Accelerate`/`vDSP` on-device before release.
