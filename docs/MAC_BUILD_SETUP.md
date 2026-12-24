# Mac / Xcode build setup

Native iOS build, signing, microphone permission testing and physical-device profiling can be evaluated through the WSL2 + xtool route documented in `WSL_XTOOL_SETUP.md`; macOS + Xcode remains the conventional alternative. The repository is SwiftPM-based and does not contain a `.xcodeproj`.

## Required host
- macOS 14 or later for the current Argmax Swift SDK documentation.
- Xcode 16 or later.
- A physical iPhone for microphone, model-memory, thermal and battery tests.

## Conventional Xcode route
1. Open the repository root as a Swift package or create an Xcode project that consumes the local package. The `JarvisApp` SwiftPM library product contains the iOS `@main` SwiftUI entry point.
2. Use iOS 17 or later (recheck each framework minimum before finalizing).
3. Verify the merged privacy usage strings in `JarvisApp/Info.plist`.
4. Add WhisperKit and llama.cpp only after their exact releases, licences, checksums and device compatibility have been reviewed.
5. Keep `.gguf`, Core ML model bundles and XCFramework binaries out of Git; download/install them separately and verify hashes.

## Privacy usage descriptions
Verify the merged `NSMicrophoneUsageDescription`, Calendar and Reminders usage descriptions before requesting access. For an iOS 17+ target, verify the current Apple-required keys for full Calendar and Reminders access against the EventKit documentation. The microphone permission is requested only after the user taps Listen. Do not add an audio background mode: this product only promises foreground listening.

## First device build gates
- App launches without requesting microphone/calendar/reminder access prematurely.
- Core package imports and unit tests pass.
- Microphone indicator is visibly represented by the app state; explicit stop, app inactivity, view disappearance and audio interruption all stop capture.
- Local model assets are not fetched until the user opts in and storage is checked.
- Model inference and transcription work with network disabled after assets are installed.
- Profile peak memory, cold/warm load, tokens/sec, thermal behaviour and battery drain.

## Do not do yet
- Do not sign or publish to the App Store.
- Do not create paid developer/cloud accounts.
- Do not connect production LIMS credentials or deploy a VPS gateway.
