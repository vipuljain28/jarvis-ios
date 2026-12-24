# Validation plan

## Device matrix
Record exact iPhone model, iOS version, free storage, battery health if available, and thermal conditions.

## Local AI
- Model download integrity (SHA-256).
- First-load time, warm-start time, peak memory and tokens/second.
- 20 representative tool-selection prompts in English, Hindi and Hinglish.
- Malformed JSON, unknown tool, hallucinated arguments and prompt-injection cases.
- Offline inference after model assets are present.

## Microphone lifecycle (physical iPhone required)
- Grant microphone permission and confirm the foreground Listen action starts an audio session and receives mono PCM frames.
- Deny microphone permission and confirm no engine/tap starts; retry only after the user changes permission in Settings.
- Move the app to inactive/background and navigate away from the Assistant view; verify capture stops and the audio session deactivates.
- Trigger a phone call or other audio interruption; verify capture stops and does not restart automatically when the interruption ends.
- Confirm no audio files are created and no microphone payload is sent over the network; verify the PCM stream remains bounded to eight frames.
- Verify the merged `NSMicrophoneUsageDescription` is present in the built app.

## Speech
- Quiet room, office noise and outdoor noise.
- English, Hindi, Hinglish and language switching within one sentence.
- Proper nouns, Indian names, dates, times and currency.
- Verify transcription is local and audio is not uploaded.

## Tools
- Permission denied, permission revoked, duplicate request, timeout and retry.
- Time-zone and daylight-saving/date-boundary cases.
- Confirmation required for sends, writes and destructive actions.
- Tool result must reflect actual OS/provider result; never claim success before completion.

## Performance
- 15-minute foreground voice session.
- Repeated model load/unload.
- Battery drain and thermal throttling.
- App background/foreground transitions and interruption handling.
