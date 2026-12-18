# ADR-001: Native iOS and local-first architecture

- Status: Accepted (subject to device feasibility validation)
- Date: 2026-11-11

## Context
The product targets iPhone, requires on-device AI, native reminders/calendar and hands-free foreground interaction. Cross-platform abstractions would add complexity around audio, model runtimes and Apple frameworks.

## Decision
Use SwiftUI and native iOS frameworks. Keep AI inference and speech recognition local. Use a modular MVVM/Clean Architecture boundary.

## Consequences
- Requires macOS and Xcode for native build/sign/test.
- Better access to EventKit, App Intents, AVAudioEngine, Keychain and Apple speech output.
- Windows can be used for documentation and source editing but not native Xcode compilation.
