# Progress log

## 2026-11-11 — Project kickoff
### Completed
- Consolidated product requirements and explicit iOS limitations.
- Defined local-first architecture and typed tool execution boundary.
- Recorded six architecture decisions (ADRs).
- Created delivery roadmap, security baseline and prioritized backlog.
- Set up recurring project-resumption task in ChatGPT.

### Not yet completed
- No GitHub repository has been created or modified. The connected GitHub account currently exposes no repositories and the available connector does not provide repository creation.
- No native iOS app has been compiled or run.
- No model has been benchmarked on the physical iPhone.
- No VPS changes have been made.

### Current blockers
1. Exact target iPhone and iOS version not confirmed.
2. Mac/Xcode access not confirmed.
3. GitHub repository needs to be created or connected.
4. Physical-device benchmarking is required before locking model size.

### Next task
Create the native SwiftUI app shell on a Mac, then validate a minimal local llama.cpp inference spike before adding more features.


## 2026-11-11 — Core agent safety slice
### Completed
- Added a Swift Package Manager `JarvisCore` module that builds on Linux and can be consumed by an Xcode app target.
- Added typed tool contracts and an initial allowlisted catalogue for calendar read/create, reminders, local notes and message/email draft preparation.
- Added strict model-output decoding: only `name` and `arguments` are accepted; prose, malformed JSON and extra top-level fields are rejected.
- Generate request IDs locally after decoding so model output cannot forge confirmation identity.
- Added policy evaluation for tool allowlisting, required permissions, unknown/missing/extra arguments, type checks, max string lengths and confirmation requirements.
- Added a SwiftUI placeholder screen that clearly states it does not yet record audio or send data.
- Added ADR-007 documenting the tool-contract and confirmation-identity decision.
- Marked JAR-040 and JAR-041 complete.

### Validation
- `swift test` on Swift 6.2.1 / Linux: **12 tests passed, 0 failures**.
- This validates only the platform-independent core package. It does not validate SwiftUI, Apple frameworks, model inference, speech, or physical-device performance.

### Not completed / blockers
- GitHub account `vipuljain28` currently returns no repositories through the connected GitHub integration; no remote commit was made.
- `xcodebuild` is unavailable in this environment; native iOS build and signing remain blocked on Mac/Xcode access.
- Exact iPhone model, iOS version and available storage remain unconfirmed.
- WhisperKit and llama.cpp have not yet been integrated or benchmarked.

### Next task
Implement a permission/confirmation presentation flow in SwiftUI and connect it to the tested policy engine; then create the actual Xcode project on a Mac and validate the local inference feasibility on the target phone.


## 2026-11-11 — Approval UI and upstream review
### Completed
- Added a SwiftUI tool-confirmation review component that displays the tool name and every argument before approval.
- Added `ToolApprovalViewModel` to bridge strict decoding and the pure policy engine; it rechecks permissions when the user approves.
- Kept native execution intentionally disconnected; approval does not claim or perform the action.
- Added a regression test proving that confirmation cannot bypass a permission revoked before approval.
- Added ADR-008 and dependency notes based on current upstream documentation: Argmax's maintained Swift package for WhisperKit and the official llama.cpp iOS SwiftUI/XCFramework path.
- Updated the model evaluation shortlist to Qwen3.5-0.8B and Qwen3.5-2B first, retaining Qwen2.5 1.5B only as a fallback pending device/runtime validation.

### Validation
- `swift test`: **13 tests passed, 0 failures** for the cross-platform core package.
- SwiftUI files are not compiled in this Linux environment. `xcodebuild` remains unavailable.

### Next task
Create the Xcode app project on macOS, add the local `JarvisCore` package and pin WhisperKit/llama.cpp dependencies; then implement the real audio-capture-to-WhisperKit path and benchmark on the target iPhone.


## 2026-11-11 — Hardening and build hand-off
### Completed
- Added a 32 KB maximum model tool-payload size to the strict decoder and a regression test.
- Fixed the SwiftUI sheet dismissal binding so approving an action does not accidentally clear the approved request as if it had been cancelled.
- Added permission-revocation-at-confirmation coverage.
- Removed obsolete app-local duplicate tool contract/policy stubs; `JarvisCore` is the single source of truth.
- Added Mac/Xcode setup instructions and a prompt-injection acceptance corpus.

### Validation
- `swift test`: **14 tests passed, 0 failures**.
- `swift build -c release`: passed.
- SwiftUI app source remains uncompiled/unverified because Xcode is unavailable in this environment.

### Remaining blockers
- No connected remote repository was returned for `vipuljain28`; no push or issue creation occurred.
- No Mac/Xcode or physical iPhone is available to this run.
- Exact device/iOS version and storage remain unknown.

### Next task
On a Mac, create the Xcode iOS app target and add `JarvisCore`, WhisperKit and the llama.cpp XCFramework following `docs/MAC_BUILD_SETUP.md`. Then implement and device-test AVAudioEngine capture plus local WhisperKit transcription before enabling hands-free listening.


## 2026-11-11 — Model selection updated
- Replaced the stale fixed Qwen2.5 recommendation with a benchmark shortlist: Qwen3.5-0.8B for memory-constrained testing and Qwen3.5-2B for quality; Qwen2.5 1.5B remains only a fallback.
- Added a multilingual tool-call evaluation protocol with English, Hindi, Hinglish, ambiguity and prompt-injection cases.
- No model weights were downloaded; exact device and free storage are still unknown.


## 2026-11-12 — Serialized execution and audit slice
### Inspected before changes
- Reopened the latest generated `jarvis-ios-project-update.zip` and inspected the package manifest, core contracts, catalogue, policy engine, decoder, existing tests, SwiftUI approval flow, requirements, ADRs, backlog and progress log.
- Rechecked the connected GitHub account `vipuljain28`; the integration returned no accessible repositories, so no remote changes were attempted.

### Completed
- Added `ToolExecutionCoordinator`, an actor-based execution boundary for concrete tool adapters.
- Added strict executor registration by tool name; duplicate handlers fail during setup.
- Added one-shot confirmation that rechecks current permissions at approval time.
- Added request replay protection, request-ID collision rejection, in-flight duplicate protection and executor-result request-ID validation.
- Added fail-closed behaviour for missing adapters and ambiguous adapter errors; no automatic retries are performed.
- Added a bounded redacted in-memory audit trail that omits arguments, note content, message bodies and secrets.
- Added ADR-009 and updated architecture, security, requirements, roadmap, backlog and README.
- Marked JAR-042 complete for the core confirmation/execution/audit slice. Added JAR-045 for protected persistent audit storage and JAR-046 for native EventKit adapters.

### Validation
- `swift test` on Swift 6.2.1 / Linux: **24 tests passed, 0 failures**.
- Added tests for one-shot confirmation, permission revocation, cancellation, request-ID collision, immediate dispatch, missing executor, mismatched executor result ID, bounded redacted audit and concurrent replay while an adapter is in flight.
- This validates only the platform-independent package; it does not compile or validate SwiftUI, EventKit, WhisperKit, llama.cpp, AVAudioEngine or an iPhone build.

### Remaining blockers
- No accessible GitHub repository is exposed by the connected account; no commit was made.
- No macOS/Xcode toolchain or physical iPhone is available in this run.
- Exact target iPhone model, iOS version and free storage remain unknown.
- Native executors are not yet connected; the UI still accurately reports that native execution is not connected.

### Next task
Implement and test the native EventKit calendar/reminder adapter and permission mapping on a Mac/Xcode target, then wire the approval view model to the coordinator. Do not connect production VPS actions until the separate authenticated gateway has passed isolation and security review.


## 2026-11-12 — EventKit permission boundary prepared
### Completed
- Added a platform-independent EventKit authorization mapper. Calendar write-only access grants `calendar.write` only and cannot authorize event reads; full access grants read/write. Reminder permissions are granted only for full or guarded legacy-authorized states.
- Added six unit tests covering full access, write-only access, denied/restricted/not-determined states and the legacy fallback mapping.
- Added `docs/EVENTKIT_IMPLEMENTATION_SPEC.md` with iOS 17 authorization APIs, Info.plist keys, adapter requirements and device acceptance tests.
- Added ADR-010 and backlog item JAR-047; JAR-046 remains open for the native EventKit adapter and OS permission request flow.

### Validation
- `swift test`: **30 tests passed, 0 failures** on Swift 6.2.1 / Linux.
- `swift build -c release`: passed.
- The EventKit framework adapter itself has not been compiled because this environment has no macOS/Xcode SDK.

### Next task
Implement the iOS EventKit executor on a Mac/Xcode target, use full access only for the calendar/reminder read-and-write features, then connect it to `ToolExecutionCoordinator` and test on the physical iPhone.

## 2026-11-13 — EventKit adapter source drafted

- Inspected the v2 archive, existing backlog, EventKit specification, tool contracts/catalogue, permission mapper and coordinator before editing.
- Added `JarvisApp/Integrations/EventKitToolExecutor.swift`: iOS 17+ EventKit permission requests, authorization mapping, bounded calendar listing (31-day window/100 results), calendar event creation, and reminder creation.
- Adapter checks live OS authorization again at execution time; rejects timezone-less/invalid timestamps; reports success only after EventKit save succeeds; returns content-free errors.
- Added ADR-011 and documented required Info.plist usage strings and validation boundary.
- Updated backlog and requirements. JAR-046 remains open pending Xcode integration/build and physical-device tests; reminder read/complete is not implemented.
- Validation: `swift test` for the cross-platform JarvisCore package; the iOS-only EventKit source cannot be compiled in this Linux environment.
- Blockers: no connected GitHub repository; no macOS/Xcode or iPhone build/test access confirmed. No remote commit, account creation, paid service, deployment or production change performed.
- Next: add adapter to an Xcode iOS app target, verify Swift 6 concurrency/EventKit API availability, wire live permission snapshots into coordinator submit/confirm, then test grant/revoke and save flows on a device.


## 2026-11-13 — Windows/WSL2 xtool route prepared
### Inspected before changes
- Reopened and inspected the latest v3 archive, `Package.swift`, README, backlog, progress log, EventKit adapter and app source layout.
- Confirmed `Package.swift` exposes only the `JarvisCore` library and test target; it is not yet an xtool app package. SwiftUI sources remain under `JarvisApp/` outside a SwiftPM executable target.
- Confirmed the user has no WSL2 installed and has a physical iPhone for USB testing.
- Reviewed current upstream xtool Linux/Windows installation and first-app documentation. The guide specifies Swift 6.4, usbmuxd/libimobiledevice, an Xcode XIP-derived iOS SDK, Apple signing, a SwiftPM executable product and `xtool.yml`.

### Completed
- Added `docs/WSL_XTOOL_SETUP.md` with staged Windows PowerShell, Ubuntu, Swift 6.4, xtool, USBIPD/iPhone, SDK/authentication approval gates, migration steps and acceptance checklist.
- Added read-only `scripts/xtool-doctor.sh` for environment checks once WSL is installed.
- Added ADR-012 selecting WSL2 + xtool for evaluation while recording limitations and security/approval gates.
- Added JAR-005 through JAR-008 to the backlog.
- No existing source files or package manifest were overwritten. No commands were run on the user's Windows machine.

### Validation
- Inspected archive structure and confirmed current manifest is library-only.
- Hosted Linux environment reports Swift 6.2.1, not Swift 6.4 required by current xtool guide; this is not the user's Windows/WSL environment.
- WSL install, xtool install, USB passthrough, SDK extraction, Apple authentication and iPhone deployment remain unexecuted.

### Blockers / next resumable step
- This chat cannot execute administrative PowerShell commands on the user's Windows laptop. User must run Phase 1 in `docs/WSL_XTOOL_SETUP.md` and restart if prompted.
- Do not download Xcode XIP or run `xtool setup` until the user reviews disk-space and Apple authentication implications and explicitly approves.
- Next: install WSL2 Ubuntu 24.04, then report `wsl -l -v` output (omit personal Linux username). Continue with Swift 6.4 and xtool. After toolchain verification, add the SwiftUI executable target and xtool manifest as a separate reviewable change.


## 2026-11-13 — Local notes repository and tool slice
### Inspected before changes
- Reopened the v4 xtool archive and inspected the package manifest, current backlog, requirements, tool catalogue/policy/coordinator, existing app source, and EventKit adapter/specification.
- Confirmed `JarvisCore` still had no notes repository or CRUD executor; `notes.create` was the only notes tool.
- Queried the connected GitHub installation for `jarvis` and searched for `jarvis-ios` under `vipuljain28`; both returned no repositories. No remote write was attempted.

### Completed
- Added a SwiftPM `CSQLite` system-library module and actor-isolated `SQLiteNotesRepository` with create/list/search/get/update/delete operations.
- Added an iOS factory targeting the private Application Support/Jarvis directory; the repository applies complete iOS file protection to the directory and database file and uses DELETE journaling.
- Added `LocalNotesToolExecutor` and six narrow tools. Reads require `notes.read`; writes require `notes.write`; update/delete require one-shot confirmation. Search wildcards are escaped and SQL uses bound parameters.
- Added repository persistence/validation/search/CRUD tests, executor flow tests and policy tests for read scope and destructive confirmation.
- Added `docs/NOTES_IMPLEMENTATION.md`, ADR-013, and updated requirements, security, architecture, backlog and README.
- Marked the core implementation subtask JAR-052a complete; app wiring/UI subtask JAR-052b remains open.

### Validation
- `swift test` on Swift 6.2.1 / Linux: **41 tests passed, 0 failures** after correcting SQLite timestamp assertions for floating-point precision, adding coordinator confirmation coverage, and verifying Unicode/embedded-NUL body round-tripping.
- `swift build -c release`: passed. `swift package dump-package`: passed.
- Linux tests validate SQLite behavior, not iOS file-protection attributes, SwiftUI integration or the iOS SQLite module build.

### Blockers / next task
- WSL2 installation state has not been reported by the user; this run cannot execute elevated PowerShell on the user's Windows laptop.
- Connected GitHub search still returns no accessible `jarvis-ios` repository; no commit was made.
- No iOS SDK/xtool/physical-device build was run, so `NSFileProtectionComplete` and the SwiftPM CSQLite module remain unverified on iOS.
- Next: verify `wsl -l -v` on the user's machine, then install Swift 6.4/xtool and complete the gated iOS package migration. Once a buildable app target exists, register `LocalNotesToolExecutor` in the app composition root and build the notes UI; do not download the Xcode XIP or authenticate with Apple until explicitly approved.


## 2026-11-14 — SwiftPM app target and native notes UI wired
### Inspected before changes
- Verified the uploaded v5 archive checksum and inspected the full project tree, `Package.swift`, backlog, notes repository/executor, EventKit adapter, existing app shell, tool approval view model, permissions and progress log.
- Re-ran the baseline `swift test`: 41 tests passed before changes.
- Queried the connected GitHub account (`vipuljain28`) and searched its accessible repositories for `jarvis-ios`; no repositories were returned. No remote branch, commit or repository creation was attempted.
- Checked the current xtool first-party sample and configuration schema. The app is a SwiftPM **library** product containing `@main`, not an executable product; `xtool.yml` selects that product and can merge a custom Info.plist through `infoPath`.

### Completed
- Added `JarvisApp` as a SwiftPM library product/target while preserving `JarvisCore` and `JarvisCoreTests`.
- Added `xtool.yml` selecting `JarvisApp`, plus a temporary `com.example.jarvis` bundle-ID placeholder. It must be replaced with a user-selected identifier before signing/installing.
- Added `JarvisApp/Info.plist` with only the iOS 17+ EventKit full-access usage descriptions currently required; microphone/speech usage descriptions are deliberately deferred until those features are implemented.
- Added `JarvisAppServices` as the composition root. It creates the protected SQLite notes repository and registers `LocalNotesToolExecutor` and `EventKitToolExecutor` with `ToolExecutionCoordinator`.
- Added the SwiftUI Notes tab with list, search, create, edit and explicit delete confirmation. Notes remain app-local; assistant access is off by default and is enabled through a user-facing toggle.
- Updated `ToolApprovalViewModel` to submit/confirm through the coordinator and refresh EventKit plus notes permissions before submit and confirmation. A pending request blocks another request until approved or cancelled.
- Added iOS-conditional compilation guards to Apple-framework UI/audio sources so Linux can validate the SwiftPM graph without pretending to compile SwiftUI/EventKit.
- Updated `Package.swift`, README, requirements, architecture, security, notes implementation, roadmap, WSL/xtool setup, backlog and progress. Corrected the earlier setup note's executable-product assumption. Added ADR-014.
- Extended `scripts/xtool-doctor.sh` to check Swift 6.4, xtool, USB tools, package graph, core tests and the JarvisApp release product.

### Validation
- `swift package dump-package`: passed; products are `JarvisCore` and `JarvisApp` library products, with `JarvisCoreTests` preserved.
- `swift test` on Swift 6.2.1 / Linux: **41 tests passed, 0 failures**.
- `swift build -c release`: passed, including the `JarvisApp` package product's Linux-compatible portions.
- `swiftc -frontend -parse` over every `JarvisApp/**/*.swift`: passed.
- `xtool.yml` parsed with PyYAML; required product and Info.plist fields verified.
- `JarvisApp/Info.plist` XML parse: passed.
- Important boundary: Linux conditional compilation excludes SwiftUI/EventKit code from type-checking. These checks do not prove an iOS SDK build, Info.plist merge, EventKit authorization, CSQLite iOS linking, `NSFileProtectionComplete` or physical-device behavior.

### Blockers / next resumable step
- No WSL2 command output has been provided since the earlier report that WSL2 was not installed; this run cannot inspect or control the user's Windows laptop. Continue with `wsl --list --verbose` and the documented WSL2 setup.
- The authenticated GitHub account is connected but exposes no accessible repositories; no commit was made.
- Swift 6.4/xtool and USB passthrough are not verified on the user's machine. The hosted runner has Swift 6.2.1.
- Do not download the Xcode XIP or start Apple authentication until the user explicitly approves the download and authentication trade-offs. Do not replace the placeholder bundle ID without the user's choice.
- Next: verify WSL2, Swift 6.4 and xtool; after the user-approved SDK/authentication gates, run `xtool dev build`, inspect the merged Info.plist and install to the iPhone. Then complete JAR-052c and EventKit permission/device tests before proceeding to model/audio integration.


## 2026-11-15 — Foreground microphone permission and capture lifecycle
### Inspected before changes
- Opened the complete v6 archive and reviewed `Package.swift`, `JarvisApp/AssistantView.swift`, `SpeechServices.swift`, `Info.plist`, app composition, backlog, requirements, architecture, security and progress history.
- Re-ran the v6 baseline on Swift 6.2.1/Linux: 41 tests passed, 0 failures.
- Queried the connected GitHub installation for `jarvis-ios`; no accessible repositories were returned. No branch, commit or remote write was attempted.
- Checked current Apple documentation for `AVAudioApplication.requestRecordPermission`, `AVAudioEngine` and audio-node taps.

### Completed
- Added `VoiceSessionStateMachine` with explicit states for permission request, listening, processing, speaking, interruption and failure. Invalid transitions are ignored; backgrounding always stops; interruption end returns to idle and requires a new user tap.
- Added six platform-independent state-machine tests.
- Added `ForegroundAudioCapture` using `AVAudioApplication.requestRecordPermission`, `AVAudioSession` play-and-record configuration and `AVAudioEngine` input tap. Frames are downmixed to mono Float32, carry their original sample rate and are exposed through a bounded eight-frame `AsyncStream`.
- Added explicit microphone start/stop UI and visible listening status. Capture stops when the app becomes inactive or the Assistant view disappears.
- Added `NSMicrophoneUsageDescription` to the app Info.plist. No background audio capability was added.
- Added `docs/VOICE_CAPTURE.md`, ADR-015 and updated requirements, architecture, security, roadmap, backlog and README.
- Marked JAR-011a and JAR-012a complete; native validation and the transcription consumer remain open.

### Validation
- Baseline before changes: `swift test` 41 passed, 0 failures.
- After changes: `swift test` **47 passed, 0 failures**; six new state-machine tests cover permission gating, denial/retry, conversation transitions, interruption restart policy, background stop and invalid events.
- `swift build -c release`: passed. `swift package dump-package`: passed.
- `swiftc -frontend -parse` over all `Sources/**/*.swift` and `JarvisApp/**/*.swift`: passed.
- `JarvisApp/Info.plist` parsed and required microphone/Calendar/Reminders strings verified; `xtool.yml` and SwiftPM product graph validated; `scripts/xtool-doctor.sh` passed `bash -n`.
- Linux conditional compilation excludes AVFoundation/SwiftUI implementation from type checking. These checks do not prove the permission prompt, audio route, interruption behavior or actual microphone frames on an iPhone.

### Blockers / next task
- The connected GitHub installation returned no `jarvis-ios` repository; no commit was made.
- WSL2/Swift 6.4/xtool and iPhone USB passthrough remain unverified because no Windows command output or device session is available.
- The Xcode SDK download and Apple authentication gates remain unapproved and untouched.
- Next: add and pin the open-source WhisperKit dependency only after validating its current package/product compatibility with the xtool route; implement 16 kHz conversion, local model loading and local transcription; then build and verify the full permission/audio/ASR path on the iPhone.

## 2026-11-16 — Repository inspection and local WhisperKit pipeline
### Inspected before changes
- Opened and verified the v7 ZIP archive from the current conversation, then inspected `Package.swift`, microphone capture, assistant UI, app composition, requirements, architecture, security, backlog and the progress history.
- Re-ran the repository state check for `vipuljain28/jarvis-ios`: the public `main` branch has one commit (`Initial commit`, `6fb472cc2272bd72dd64acfb81256f2b15d3b4d0`) and `README.md` contains only `# jarvis-ios`. `Package.swift` and `docs/PROGRESS.md` do not exist remotely. The repository metadata reports size 0 KB. No remote file was overwritten and no branch/commit/push was made.
- Inspected upstream `argmaxinc/argmax-oss-swift` `v1.1.0` package manifest and `WhisperKit` initializer/transcribe API. Confirmed a standalone `WhisperKit` product, iOS 16+ package platform, model-folder initializer and `transcribe(audioArray:)` API. Upstream prerequisites state macOS 14+ and Xcode 16+.

### Completed
- Added `PCMInputFrame`, `PCM16kResampler`, `PCMUtteranceBuffer` and a simple RMS energy helper in `Sources/JarvisCore/PCMUtteranceBuffer.swift`.
- Added eight tests covering 48 kHz/44.1 kHz conversion, 16 kHz pass-through, bounded utterances, sample-rate consistency, empty utterances and energy gating.
- Added the `LocalSpeechTranscribing` contract and a WhisperKit v1.1.0 adapter using a supplied local model directory with automatic downloads disabled.
- Added `SpeechRecognitionController` to consume the foreground audio stream, buffer the user-ended utterance, transcribe locally and display the recognized text in the Assistant screen.
- Added an explicit opt-in SwiftPM dependency gate: `JARVIS_ENABLE_WHISPERKIT=1` enables exact version `1.1.0`; the default Linux/core test graph remains dependency-free.
- Added `docs/WHISPERKIT_INTEGRATION.md` and ADR-016; updated requirements, architecture, security, voice capture, roadmap, backlog and README.
- Marked JAR-030a and JAR-030b source slices complete. JAR-030c native package/model/device validation remains open. JAR-031 VAD/turn-taking remains open.

### Validation
- `swift test` on Swift 6.2.1/Linux: **55 tests passed, 0 failures** (47 existing + 8 PCM/audio tests).
- `swift build -c release`: passed.
- `swift package dump-package`: passed with the default dependency-free graph.
- `JARVIS_ENABLE_WHISPERKIT=1 swift package dump-package`: passed; manifest includes exact `argmax-oss-swift` 1.1.0 and `WhisperKit` product.
- `swiftc -frontend -parse` over all Swift source/test files: passed.
- The WhisperKit-enabled package was not resolved or built because the current Linux environment cannot validate the Apple CoreML/AVFoundation SDK path; no model was downloaded.
- These checks do not type-check the iOS-only AVFoundation/SwiftUI/WhisperKit implementation or prove audio quality, model loading, offline behavior or multilingual accuracy on an iPhone.

### Blockers / next resumable step
- Repository is now located but remains a title-only shell. Local v7/v8 project source is not in GitHub. Do not treat the earlier statement “repository not found” as current; the correct state is “public repo found, source not yet imported.” No remote write was made in this slice.
- The user's WSL2/Swift 6.4/xtool state is still unverified. The hosted runner is Swift 6.2.1/Linux.
- Native iOS SDK, macOS/Xcode environment and physical iPhone session are unavailable here. The Xcode SDK download and Apple authentication approval gates remain untouched.
- The local multilingual WhisperKit model directory is not installed. No weights were downloaded or bundled; model size/licence/device suitability need review.
- The first resampler is linear interpolation and requires comparison with an anti-aliased Accelerate/vDSP implementation. RMS helper is not a complete VAD.
- Next: validate the WhisperKit-enabled build on the user's supported Apple SDK route, select/import a multilingual model after confirming iPhone model/storage, then test microphone→16 kHz→WhisperKit transcripts. After that implement VAD/endpointing (JAR-031). Separately, create a review branch to import the full local project into the empty GitHub repository only after confirming the desired import strategy; preserve the existing README and initial commit.


## 2026-12-16 — Handover package, core/app completion slice, and GitHub Actions iOS CI
### Inspected before changes
- Inspected the complete `v8` source tree (`Package.swift`, `xtool.yml`, `Sources/JarvisCore/`, `JarvisApp/`, `Tests/JarvisCoreTests/`, `docs/`, `scripts/`).
- Confirmed local Windows environment has `gh` (authenticated as `vipuljain28`), `git`, `usbipd`, and stopped Docker Desktop, with no Swift toolchain, no Ubuntu WSL2 distro, ~9.83 GB free on `C:`, and no USB-attached iPhone.
- Inspected public `vipuljain28/jarvis-ios` repository: `main` contains only commit `6fb472cc2272bd72dd64acfb81256f2b15d3b4d0` (`Initial commit`, `# jarvis-ios`).
- Confirmed reported `v9–v17` local LLM archives were not recovered; kept `llama.cpp` runtime status strictly distinct from implemented contracts.

### Completed
- Extracted `SQLiteStoreSupport` and added `SQLiteAuditStore` (`JAR-045`) with `NSFileProtectionComplete`, 30-day/500-event retention, prune, and purge controls, wired into `ToolExecutionCoordinator` and `JarvisAppServices`.
- Added `VoiceActivitySegmenter` (`JAR-031`) and wired `Auto VAD` + manual Stop modes into `SpeechRecognitionController` and `AssistantView`.
- Added `StreamingSHA256` (pure-Swift FIPS 180-4 chunked verification), `DeviceMemoryGuardrail`, and `ToolCallGrammarBuilder` (GBNF) in `LocalModelRegistry.swift` (`JAR-021..023`), plus `LocalModelManager` with `.fileImporter` and memory-warning unload.
- Added `AgentOrchestrator` & `AgentPromptBuilder` (`JAR-011b`, `JAR-043`) with `<untrusted_data>` wrapping and fail-closed validation, wired into `ToolApprovalViewModel` and `AssistantView`.
- Added `reminder.list` and `reminder.complete` (`JAR-051`) to `ToolCatalog` and `EventKitToolExecutor`.
- Added `SystemComposerToolExecutor` (`JAR-060..062`) for confirmed WhatsApp, Messages, and Mail draft opening; added `LSApplicationQueriesSchemes` to `JarvisApp/Info.plist`.
- Updated `AppleSpeechOutput` (`JAR-032`) with `en-IN` / `hi-IN` / `en-US` selection and wired it into `AssistantView`; added `SettingsAndModelsView` tab (`Models & Tools`).
- Added unit tests (`PersistentAuditStoreTests`, `VoiceActivitySegmenterTests`, `LocalModelRegistryTests`, `AgentOrchestratorTests`, plus reminder policy coverage).
- Added `project.yml` (XcodeGen) and `.github/workflows/ios-ci.yml` to run Linux/macOS `swift test`, build `Jarvis.app` + `WhisperKit` 1.1.0 with real Xcode, and upload `Jarvis-unsigned.ipa` for Windows sideloading (`ADR-018`).
- Generated the 19-document developer handover suite at repository root and added `ADR-017` and `ADR-018`.

### Validation & Blockers
- Local host cannot run `swift test` directly (no Swift/Ubuntu WSL2; Docker Desktop engine stopped) or attach iPhone over USB (no USB connection detected).
- Verification runs via GitHub Actions on the review branch (`swift:6.0-noble` + `macos-15` Xcode build).
- Remaining blockers for end-to-end iPhone 13 production readiness: compiling/linking `llama.xcframework` (`JAR-020`), installing a local multilingual WhisperKit Core ML model + GGUF model, sideloading `Jarvis-unsigned.ipa` via Sideloadly/AltStore, and completing physical-device tests.

### Next task
Verify GitHub Actions CI passes on the review branch, download `Jarvis-unsigned.ipa` from Actions artifacts, sideload onto iPhone 13 via Sideloadly/AltStore, and compile/pin `llama.xcframework` (`JAR-020`).
