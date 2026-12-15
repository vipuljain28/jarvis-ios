# Upstream dependencies and setup notes

| Component | Repository | Use | Integration status |
|---|---|---|---|
| llama.cpp | https://github.com/ggml-org/llama.cpp | Local Qwen inference; official iOS SwiftUI sample and XCFramework | Not integrated; Mac/Xcode required |
| WhisperKit | https://github.com/argmaxinc/argmax-oss-swift | Local speech-to-text Core ML | Not integrated; select and pin release in Xcode |
| Qwen model family | https://github.com/QwenLM/Qwen3.8 | Model-family documentation and links to model cards | Candidate assets not downloaded |
| SQLite | Apple iOS SDK / system `sqlite3` library | App-owned offline notes persistence through SwiftPM `CSQLite` system module | Core repository implemented; iOS SDK linking and file protection pending validation |

## Current upstream findings (checked 2026-11-15)
- llama.cpp maintains an iPhone SwiftUI example and documents building an XCFramework with `build-xcframework.sh`. See the upstream example and XCFramework documentation.
- The WhisperKit project has graduated to the Argmax Open-Source SDK package `argmax-oss-swift`; the package still exposes a standalone `WhisperKit` product. Release `1.0.0` introduced full Swift 6 concurrency support and breaking API removals; `1.1.0` is the latest release checked on 2026-11-15. The upstream project documents macOS 14+ and Xcode 16+ prerequisites. Pinning is deferred until its compatibility with the WSL2/xtool iOS SDK route is validated; do not use stale `transcribe(audioArray:)` examples from older releases.
- Qwen3.5 small variants (0.8B and 2B) are documented as available in official Qwen material; llama.cpp's Qwen3.5 support is stated in the model-family repository. We must still validate the exact GGUF, chat template and function/tool-call output.
- AVFoundation (`AVAudioApplication`, `AVAudioSession`, `AVAudioEngine`) is provided by the Apple SDK and adds no third-party package dependency. Microphone capture is now implemented as a foreground-only source adapter; it has no WhisperKit consumer yet.

## SQLite notes integration
- `CSQLite` is a SwiftPM system-library target backed by the platform SQLite library; no third-party SQLite package or service is added.
- Linux development requires the system SQLite headers/library (`libsqlite3-dev` on Ubuntu); the iOS SDK provides its own system SQLite framework.
- Validate the module map and `sqlite3` link with the actual WSL/xtool iOS SDK before treating the iOS app build as complete.

## Integration rules
1. Pin immutable package tags/commits and binary checksums before release.
2. Review each dependency's current licence and notices; keep model licence separate from runtime licence.
3. Keep large model weights and XCFramework binaries out of Git.
4. Do not download model assets to the user's device until the exact target device and available storage are known.
5. Do not enable network model inference or telemetry.
