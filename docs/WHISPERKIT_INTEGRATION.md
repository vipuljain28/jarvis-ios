# Local speech recognition — WhisperKit integration

## Current implementation slice

- `JarvisCore/PCMUtteranceBuffer.swift` provides a platform-independent mono Float32 PCM frame contract, a bounded 15-second utterance buffer, 16 kHz conversion and a simple RMS energy helper.
- `JarvisApp/Voice/WhisperKitLocalTranscriber.swift` adapts the current `WhisperKit` API (`transcribe(audioArray:)`) and disables automatic model downloads.
- `JarvisApp/Voice/SpeechRecognitionController.swift` consumes the foreground microphone stream, converts a completed utterance and invokes the local recognizer.
- The Assistant screen shows the recognized text. It refuses to start capture until a local model is installed and loaded.
- The default SwiftPM build remains dependency-free. Enable the pinned integration explicitly with `JARVIS_ENABLE_WHISPERKIT=1`.

## Dependency and API decision

- Package: `https://github.com/argmaxinc/argmax-oss-swift`
- Product: `WhisperKit`
- Exact version: `1.1.0`
- The upstream `v1.1.0` manifest exposes a standalone `WhisperKit` library product and supports iOS 16+.
- The current API accepts 16 kHz Float32 samples through `transcribe(audioArray:)`; older `transcribe(audioArray:)` examples from the previous package generation must not be assumed to have the same options or result shape.
- Upstream package prerequisites currently state macOS 14+ and Xcode 16+. The dependency is opt-in because the Windows/WSL2/xtool route has not been verified against this package and the native Apple SDK is not installed in the current environment.

## Explicit model installation

No model weights are bundled, fetched or downloaded by Jarvis. Place a compatible multilingual WhisperKit Core ML model directory at:

`Application Support/Jarvis/Models/WhisperKit/`

The app checks for this directory and calls WhisperKit with `download: false`. Model selection, size, provenance and storage requirements must be reviewed against the target iPhone before model installation. Use a multilingual model (not `tiny.en`) for English, Hindi and Hinglish; actual Hinglish accuracy requires a user-approved evaluation corpus.

## Audio contract and limitations

- Input is mono Float32 PCM at the sample rate reported by AVAudioEngine.
- The utterance buffer rejects sample-rate changes within one utterance and caps each utterance at 15 seconds.
- The initial resampler uses linear interpolation. It is a functional 16 kHz adapter, not yet a production-grade anti-aliased resampler. Compare against Accelerate/vDSP or a validated polyphase resampler on-device before release.
- The RMS helper is an experimental energy gate only. Automatic speech endpointing, noise robustness and VAD hangover are not implemented; JAR-031 remains open.
- The stream consumer must be active immediately after capture starts because the microphone AsyncStream is bounded. No audio is persisted or sent over a network.

## Validation and acceptance still required

1. Enable `JARVIS_ENABLE_WHISPERKIT=1` on a supported Mac/Xcode environment and resolve/build the pinned package.
2. Type-check the adapter and SwiftUI integration with the iOS SDK.
3. Install a compatible multilingual model explicitly; verify the model is loaded locally with no automatic download.
4. Test short and maximum-duration utterances on the actual iPhone, including 44.1 kHz and 48 kHz input routes.
5. Evaluate English, Hindi and Hinglish transcripts, code-switching, proper nouns, numbers and noisy environments.
6. Replace or validate the linear resampler and implement VAD/endpointing before claiming hands-free conversational turn-taking.
