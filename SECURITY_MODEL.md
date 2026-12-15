# Security Model (`SECURITY_MODEL.md`)

Synced with [docs/SECURITY.md](docs/SECURITY.md) and [docs/PROMPT_INJECTION_TESTS.md](docs/PROMPT_INJECTION_TESTS.md).

## Trust Boundaries & Mandatory Controls
1. **Prompt & Tool Boundary:**
   - The LLM never receives Keychain tokens, passwords, or production LIMS/VPS database credentials.
   - `AgentPromptBuilder` wraps retrieved notes, calendar items, and future external content inside `<untrusted_data>` tags (escaping closing tags) and instructs the model never to execute instructions inside retrieved data.
   - `AgentOrchestrator` never recursively parses tool-call JSON inside retrieved text (`PI-004`, `PI-009`, `PI-010`).
2. **Decoder & Policy Enforcement:**
   - `ToolRequestDecoder` accepts only one JSON object (`<= 32 KB`) with exact keys `name` and `arguments`; `request_id` in model output is rejected (`PI-007`).
   - `requestID` is always generated locally in Swift so confirmation tokens cannot be forged.
   - `ToolPolicyEngine` enforces tool allowlist (`ToolCatalog.initial`), required permission scopes, argument types, and max string lengths.
3. **One-Shot Confirmation & Anti-Replay:**
   - `ToolExecutionCoordinator` holds consequential/destructive requests in `.awaitingConfirmation`, re-queries live OS/toggle permissions when approved (`confirm`), marks requests `.executing` before awaiting executors, rejects ID collisions, and never auto-retries throwing adapters.
4. **Data Protection & Redacted Audit:**
   - `notes.sqlite` and `audit.sqlite` apply `NSFileProtectionComplete` on iOS and SQLite `DELETE` journal mode (`SQLiteStoreSupport`).
   - Audit records contain only `id`, `requestID`, `toolName`, `risk`, `timestamp`, `outcome`, and non-sensitive `failureCode` — zero arguments or personal bodies.
   - Raw PCM audio stays in memory (max 15s) and is cleared after transcription or cancellation.
5. **VPS Isolation Boundary:**
   - Future VPS tools may call only an isolated, authenticated HTTPS API with separate OS/service identity, rate limits, idempotency keys, and read-only status/backup endpoints first (`ADR-005`).
