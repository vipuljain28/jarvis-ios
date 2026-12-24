# ADR-003: Local speech recognition and synthesis

- Status: Accepted for prototype
- Date: 2026-11-11

## Decision
Use WhisperKit for on-device speech-to-text and AVSpeechSynthesizer for spoken output. Keep audio capture in AVAudioEngine and make listening state explicit in the UI.

## Consequences
- No paid speech API.
- Hindi/Hinglish accuracy and language switching must be benchmarked using representative recordings.
- Foreground listening only; do not promise an always-on background wake word.
