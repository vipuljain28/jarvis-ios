# ADR-018: GitHub Actions macOS CI and Windows sideloadable IPA workflow

- Status: Accepted
- Date: 2026-12-16

## Context
The development machine runs Windows 11 without local Ubuntu WSL2, Swift 6.4, Xcode, or sufficient free space on `C:` (~9.8 GB free) for an extracted Apple iOS SDK. The user selected GitHub Actions `macos` runners paired with Windows sideloading (Sideloadly / AltStore).

## Decision
- Preserve `Package.swift` and `xtool.yml` for core SwiftPM testing and optional WSL2/`xtool` builds.
- Add `project.yml` (XcodeGen) defining the iOS 17+ `Jarvis` application target linking local `JarvisCore` and `WhisperKit` 1.1.0, merging `JarvisApp/Info.plist`.
- Add `.github/workflows/ios-ci.yml` running `swift test` on Linux (`swift:6.0-noble`) and `macos-15`, compiling `Jarvis.app` with `xcodebuild` (`CODE_SIGNING_ALLOWED=NO`), verifying privacy usage keys, and uploading `Jarvis-unsigned.ipa` as a downloadable artifact for Windows sideloading.
- Keep `bundleID: com.example.jarvis` in `xtool.yml` / `project.yml` until the user selects a custom identifier (Sideloadly/AltStore automatically re-sign the unsigned `.ipa` with the user's Apple ID during installation).

## Consequences
- Every branch push and PR validates both cross-platform `JarvisCoreTests` and real iOS SDK / Swift 6 compilation of `JarvisApp`, `EventKit`, `AVFoundation`, `CSQLite`, and `WhisperKit` 1.1.0.
- Free Apple ID sideloaded apps expire after 7 days and require re-signing via Sideloadly or AltStore.
