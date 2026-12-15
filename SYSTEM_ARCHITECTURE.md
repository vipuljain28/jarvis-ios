# System Architecture (`SYSTEM_ARCHITECTURE.md`)

Synced with [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) and verified code in `Sources/JarvisCore/` and `JarvisApp/`.

```mermaid
flowchart TD
  UI["SwiftUI App (AssistantView / NotesView / SettingsAndModelsView)"] --> Voice["ForegroundAudioCapture + VoiceActivitySegmenter"]
  Voice --> STT["WhisperKitLocalTranscriber (16 kHz local Core ML)"]
  STT --> Orch["AgentOrchestrator (JarvisCore)"]
  UI --> Orch
  Orch --> LLM["InferenceEngine (GGUF + GBNF / llama.cpp boundary)"]
  Orch --> Dec["ToolRequestDecoder (local UUID, 32 KB max)"]
  Dec --> Coord["ToolExecutionCoordinator (actor)"]
  Coord --> Policy["ToolPolicyEngine + ToolCatalog"]
  Coord --> Audit["SQLiteAuditStore (NSFileProtectionComplete)"]
  Coord --> EK["EventKitToolExecutor"]
  Coord --> Notes["LocalNotesToolExecutor -> SQLiteNotesRepository"]
  Coord --> Comp["SystemComposerToolExecutor (WhatsApp / SMS / Mail)"]
  Orch --> TTS["AppleSpeechOutput (AVSpeechSynthesizer)"]
```

## Module Boundaries
1. **`Sources/CSQLite`**: System library bridge to `libsqlite3` (`libsqlite3-dev` on Linux, Apple SDK `sqlite3` on iOS/macOS).
2. **`Sources/JarvisCore`** (Platform-independent Swift 6 package):
   - Contracts & Policy: `ToolContracts`, `ToolCatalog`, `ToolRequestDecoder`, `ToolPolicyEngine`, `ToolExecutionCoordinator`, `NativePermissionMapper`.
   - Storage: `SQLiteStoreSupport`, `SQLiteNotesRepository`, `LocalNotesToolExecutor`, `SQLiteAuditStore` (`AuditEventStoring`).
   - Audio & Voice FSM: `VoiceSessionStateMachine`, `PCMUtteranceBuffer`, `PCM16kResampler`, `EnergyVoiceActivityDetector`, `VoiceActivitySegmenter`.
   - Local AI Core: `StreamingSHA256`, `DeviceMemoryGuardrail`, `ToolCallGrammarBuilder`, `AgentPromptBuilder`, `AgentOrchestrator`.
3. **`JarvisApp`** (iOS 17+ SwiftUI application):
   - `App/`: `JarvisApp`, `JarvisRootView`, `JarvisAppServices`, `AssistantView`.
   - `Voice/`: `ForegroundAudioCapture`, `SpeechRecognitionController`, `WhisperKitLocalTranscriber`, `SpeechServices` (`AppleSpeechOutput`).
   - `AI/`: `InferenceEngine`, `LlamaCppInferenceEngine` (`#if canImport(llama)`), `LocalModelManager`.
   - `Agent/`: `ToolApprovalViewModel`, `ToolConfirmationView`.
   - `Integrations/`: `EventKitToolExecutor`, `LocalNotesRepositoryFactory`, `SystemComposerToolExecutor`.
   - `Notes/` & `Settings/`: `NotesView`, `NotesViewModel`, `SettingsAndModelsView`.
