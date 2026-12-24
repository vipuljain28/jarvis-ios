# Product Requirements (`PRODUCT_REQUIREMENTS.md`)

Authoritative summary synced with [docs/REQUIREMENTS.md](docs/REQUIREMENTS.md).

## Functional Requirements

| ID | Capability | Priority | Target Behavior & Acceptance Boundary | Current Status |
|---|---|---|---|---|
| FR-001 | Foreground voice session | P0 | Explicit user start while active; VAD or manual stop; stops on background, view disappear, or audio interruption; never auto-resumes. | Source implemented (`ForegroundAudioCapture`, `VoiceActivitySegmenter`); iPhone device test pending |
| FR-002 | Local speech recognition | P0 | On-device `WhisperKit` 1.1.0 with `download: false`; zero network upload or disk PCM files. | Source implemented (`WhisperKitLocalTranscriber`); multilingual Core ML model + device check pending |
| FR-003 | Local reasoning | P0 | On-device quantized Qwen GGUF via `llama.cpp` (`InferenceEngine`); offline airplane-mode operation. | Core contracts, SHA-256 importer, GBNF builder, and `#if canImport(llama)` boundary implemented; XCFramework linking pending |
| FR-004 | Spoken response | P0 | System `AVSpeechSynthesizer` (`AppleSpeechOutput`) with English/Hindi (`en-IN`, `hi-IN`, `en-US`) selector. | Source implemented and wired to `AssistantView`; device test pending |
| FR-005 | Deterministic tool calling | P0 | Strict JSON decode, schema validation, permission check, one-shot confirmation, serialized coordinator. | Implemented & unit-tested in `JarvisCore` |
| FR-006 | Calendar read/create | P1 | EventKit bounded 31-day read (`calendar.list_events`) and confirmed create (`calendar.create_event`). | Source implemented (`EventKitToolExecutor`); device validation pending |
| FR-007 | Reminders read/create/complete | P1 | EventKit list (`reminder.list`), confirmed create (`reminder.create`), confirmed complete (`reminder.complete`). | Source implemented; device validation pending |
| FR-008 | Local notes CRUD/search | P1 | App-sandbox SQLite (`NSFileProtectionComplete`), explicit opt-in toggle, confirmation on update/delete. | Implemented (`SQLiteNotesRepository`, `NotesView`); iPhone file-protection test pending |
| FR-009 | WhatsApp / Messages draft | P2 | Open pre-filled composer after confirmation (`SystemComposerToolExecutor`); user sends manually. | Source implemented; device URL-scheme verification pending |
| FR-010 | Email composition / OAuth | P2 | Initial `mailto:` composer; provider OAuth only after explicit Keychain/scope review. | `mailto:` composer implemented; OAuth pending |
| FR-011 | GitHub workflows | P2 | Least-privilege read/PR workflows using Keychain PAT/OAuth. | Deferred to P6 |
| FR-012 | Web research | P2 | Explicit online search with citations clearly labeled as remote. | Deferred to P6 |
| FR-013 | iPhone controls | P2 | Public App Intents / Shortcuts only. | Deferred |
| FR-014 | VPS / LIMS integration | P2 | Dedicated authenticated HTTPS gateway with strict isolation; zero SSH/root/DB credentials. | Deferred to P7 |
| FR-015 | Daily briefing & planning | P1 | Summarize approved calendar/reminders into a proposed plan. | Deferred (`JAR-053`) |
| FR-016 | Redacted persistent audit | P0/P1 | Persist request ID, tool name, risk, timestamp, outcome, failure code without arguments or content; purge/prune controls. | Implemented (`SQLiteAuditStore` + Settings UI); device check pending |

## Non-Functional Requirements
- **Privacy (NFR-001):** On-device audio/reasoning; bounded 15s PCM buffer cleared after transcription.
- **Cost (NFR-002):** Zero paid APIs or paid servers for MVP.
- **Security (NFR-003):** Keychain for future secrets; TLS; one-shot confirmation; `<untrusted_data>` prompt isolation.
- **Resource Use (NFR-006):** `DeviceMemoryGuardrail` + `UIApplication.didReceiveMemoryWarningNotification` automatic model unload for iPhone 13 4 GB RAM constraint.
- **Audit Durability (NFR-011):** `SQLiteAuditStore` with `NSFileProtectionComplete`, 30-day / 500-event cap, and explicit Purge button.
