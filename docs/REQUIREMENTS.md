# Product Requirements — Jarvis iOS

## 1. Product objective
Provide a personal, voice-first assistant on iPhone that interprets English, Hindi and Hinglish requests and executes permitted actions through native iOS capabilities and explicitly configured integrations.

## 2. User requirements
- Hands-free conversation while the app is open in the foreground.
- Reminders, calendar and notes.
- WhatsApp and Apple Messages assistance.
- Email management.
- GitHub and coding workflows.
- Web search and research.
- Supported iPhone settings and app actions.
- Personal daily assistant, briefings and planning.
- Secure integration with the user's own VPS and software.
- Zero paid AI API and zero incremental infrastructure cost initially.
- All AI processing on-device.

## 3. Functional requirements
| ID | Requirement | Priority | Acceptance criteria |
|---|---|---:|---|
| FR-001 | Foreground voice session | P0 | User explicitly starts a session while the app is active; it listens, detects end of utterance, responds, and can continue until stopped, interrupted, the view disappears or the app leaves the foreground. It never auto-resumes after an audio interruption. |
| FR-002 | Local speech recognition | P0 | Audio is transcribed on-device; no audio is uploaded to a third-party transcription API. |
| FR-003 | Local reasoning | P0 | Requests are interpreted by an on-device model; airplane-mode conversation works after model download. |
| FR-004 | Spoken response | P0 | Replies are spoken using system TTS without a paid TTS service. |
| FR-005 | Tool calling | P0 | Model emits a typed tool request; app validates schema and permissions before execution. |
| FR-006 | Calendar | P1 | User can query and create events after EventKit authorization. |
| FR-007 | Reminders | P1 | User can query/create reminders after authorization. |
| FR-008 | Notes | P1 | Create/search/edit assistant-owned local notes. |
| FR-009 | WhatsApp/messages | P2 | Prepare message and open supported composer/deep link; user completes send. No silent sending. |
| FR-010 | Email | P2 | Compose email; provider API integration only after explicit OAuth setup. |
| FR-011 | GitHub | P2 | Read repositories/issues/PRs and perform explicitly authorized operations using least-privilege token. |
| FR-012 | Web research | P2 | Online search with source links; clearly distinguish online retrieval from local reasoning. |
| FR-013 | iPhone controls | P2 | Expose only public App Intents/Shortcuts actions; explain unsupported settings. |
| FR-014 | VPS/software | P2 | Call dedicated allowlisted HTTPS endpoints; no direct SSH/root/DB access. |
| FR-015 | Daily planning | P1 | Summarize user-approved calendar/reminders and create a proposed daily plan. |
| FR-016 | Tool execution audit | P0 | Record request identity, tool name, risk, timestamp and outcome without storing tool arguments or personal content. |

## 4. Non-functional requirements
- NFR-001 Privacy: local inference and local speech processing by default. Microphone capture requires explicit in-app activation and OS permission; captured PCM is held only in a bounded in-memory stream and is never uploaded.
- NFR-002 Cost: no paid AI API, no new server requirement for MVP.
- NFR-003 Security: secrets in Keychain; TLS; least privilege; explicit confirmation for consequential actions.
- NFR-004 Reliability: tool execution is deterministic and independent of model-generated prose.
- NFR-005 Performance: benchmark on the actual target phone; avoid hard-coded latency promises.
- NFR-006 Resource use: model loading/unloading, memory limits, thermal and battery testing.
- NFR-007 Accessibility: VoiceOver labels, dynamic type, clear listening/processing states.
- NFR-008 Localization: English, Hindi and Hinglish input/output; preserve user language preference.
- NFR-009 Offline: core conversation, notes, reminders/calendar where OS APIs permit, and planning over cached data should work without network.
- NFR-010 Observability: bounded redacted action history; never log tokens, message bodies, note content or sensitive arguments.
- NFR-011 Audit durability: persist redacted audit events using `NSFileProtectionComplete` and retention/deletion controls; `SQLiteAuditStore` (`audit.sqlite`, 30-day/500-event cap, plus manual Purge) is implemented and wired into `JarvisAppServices`, pending iPhone file-protection validation.

## 5. Explicit platform limitations
- iOS does not provide unrestricted continuous background microphone access or a general-purpose third-party Siri replacement.
- Private WhatsApp message reading and arbitrary silent sending are not available through a normal public app API.
- Messages and mail composition commonly require user interaction.
- Third-party apps cannot freely change arbitrary iOS system settings.
- Internet research, GitHub, provider email and VPS actions require connectivity.

## 6. MVP exit criteria
- App launches and works on the confirmed iPhone.
- Local model and local speech recognition demonstrated without network after assets are downloaded.
- English, Hindi and Hinglish test corpus passes agreed acceptance threshold.
- Foreground listening lifecycle is stable and visibly indicated.
- Reminder/calendar actions work with authorization and confirmation.
- Tool schemas reject malformed or unauthorized calls.
- No paid API key or cloud inference dependency exists.
- Security and device performance test reports are documented.

## Local notes implementation note (2026-11-14)
The platform-independent core has an actor-isolated SQLite repository and six allowlisted notes tools (create/list/search/get/update/delete). The iOS app composition root registers the executor with the serialized coordinator; the Notes tab provides list/search/create/edit/delete UI. Assistant access is opt-in and `notes.read`/`notes.write` are recalculated before tool execution and confirmation. Update/delete remain one-shot confirmation-gated. iOS file protection and native UI behavior still require physical-device validation; see `docs/NOTES_IMPLEMENTATION.md`, ADR-013 and ADR-014.

## Native EventKit implementation note (2026-11-13)
The initial native adapter supports bounded calendar listing, confirmed calendar creation, and confirmed reminder creation. It checks current OS authorization on every operation and requires timezone-qualified ISO-8601 timestamps. Reminder listing/completion and full native acceptance testing remain outstanding. No calendar/reminder content is written to the coordinator audit trail.

## Foreground microphone capture slice (2026-11-15)
The assistant screen now exposes a real microphone start/stop control. `ForegroundAudioCapture` requests iOS microphone permission using `AVAudioApplication`, configures `AVAudioSession` for play-and-record, and captures mono Float32 frames from `AVAudioEngine`. It stops when the app becomes inactive or the view disappears. Audio interruptions stop capture and require a fresh user tap; capture never restarts automatically. The microphone purpose string is present in `JarvisApp/Info.plist`. This slice does not yet transcribe speech: frames remain only in a bounded eight-frame in-memory stream and are dropped as new frames arrive when no consumer is attached. WhisperKit, 16 kHz resampling, VAD and end-of-utterance detection remain unimplemented. Native iOS compilation and device validation are pending. See ADR-015.


## Speech recognition implementation update (2026-11-16)
- The foreground capture stream now feeds a bounded 15-second PCM utterance buffer.
- Completed turns are converted to 16 kHz mono Float32 and passed to the local WhisperKit adapter when the opt-in dependency and a locally installed multilingual model are available.
- WhisperKit package version is pinned exactly to 1.1.0 behind `JARVIS_ENABLE_WHISPERKIT=1`; automatic model downloads are disabled.
- Audio remains in memory and is not persisted or uploaded.
- VAD/automatic turn endpointing, anti-aliased resampling validation, native iOS build and physical-device transcription remain outstanding.
