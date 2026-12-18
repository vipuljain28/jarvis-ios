# ADR-012: Windows + WSL2 + xtool as the initial iOS build route

- Status: Accepted for evaluation; SDK/authentication and native compatibility remain gated
- Date: 2026-11-13

## Context

The development host is Windows, WSL2 is not installed, and the user has a physical iPhone for USB testing but no confirmed Mac/Xcode access. The SwiftPM manifest currently exports only the platform-independent `JarvisCore` library; SwiftUI and EventKit sources are outside a SwiftPM executable target.

## Decision

Evaluate xtool from Ubuntu 24.04 under WSL2. Preserve the existing core library and tests. Add a dedicated SwiftUI executable product and xtool manifest only as a separate reviewed change after the WSL/Swift/xtool toolchain is verified.

## Consequences and constraints

- Avoids purchasing a Mac for the initial experiment.
- Requires WSL2, compatible Swift toolchain, xtool, an Apple iOS SDK extracted from Xcode XIP, Apple signing/provisioning, and USB device bridging.
- xtool is not a full Xcode IDE or Simulator replacement.
- Current upstream Linux/Windows guide specifies Swift 6.4 and Xcode 27.x; verify exact versions at setup time.
- Password-based Apple authentication is documented as using private Apple APIs. Never put credentials in chat or source files; require explicit user approval before authentication.
- Do not download the large Xcode XIP or begin Apple authentication until user approval after checking disk space and reviewing trade-offs.
- EventKit, WhisperKit, llama.cpp/Metal and AVAudioEngine each require separate native compatibility validation.

## Alternatives

1. Mac + Xcode: most complete support, but hardware cost.
2. Hosted macOS CI: possible recurring cost and no direct USB debugging.
3. Windows-only Swift core development: works for core tests but cannot deliver an iPhone build.

## Validation

See `docs/WSL_XTOOL_SETUP.md`. This decision does not claim WSL, xtool, SDK, signing or device installation is complete.
