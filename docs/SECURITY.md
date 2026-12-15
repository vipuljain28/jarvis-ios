# Security and privacy baseline

## Data classification
- Local conversation and notes: personal data; store locally and provide clear delete/export controls. The initial notes SQLite database is app-sandbox scoped and uses iOS complete file protection; no cloud sync is enabled.
- Provider tokens: secrets; Keychain only.
- VPS status: operational data; read-only by default.
- Production LIMS/customer data: sensitive; exclude from prompts and logs unless a separately approved use case and controls exist.

## Mandatory controls
- No secrets in source, model prompts, logs, Git history or screenshots.
- Microphone capture requires an explicit foreground action and the iOS microphone permission. Stop capture when the app is inactive or the assistant view disappears; never auto-resume after interruption. Do not persist or transmit raw PCM; attach only an on-device speech-recognition consumer.
- OAuth scopes and GitHub tokens must be least privilege.
- TLS for all network integrations.
- Validate hostnames and certificate trust; no arbitrary endpoint invocation.
- Tool allowlist and strict JSON schema validation.
- User confirmation for sending messages/email, changing external state, deployments and destructive actions.
- Rate limits, request IDs, idempotency and audit trail for VPS endpoints.
- Redact personal content from diagnostics.
- Notes CRUD must use bound SQLite parameters and strict length/limit validation; `notes.read` and `notes.write` are separate scopes. Assistant access is off by default and enabled explicitly by the user; recompute these scopes before submit and confirmation. Require one-shot confirmation for note update and deletion. Never put note content or search strings into audit events.
- Retrieved note bodies are untrusted user data, not agent instructions. Never recursively parse embedded tool-call JSON or obey instructions contained inside a note.
- Core audit events contain only request ID, tool name, risk class, timestamp, outcome and a non-sensitive failure code; never include arguments or message/note content.
- Current prototype audit storage is in-memory only; add protected persistent storage and retention/deletion controls before production release.
- Do not automatically retry a tool adapter after an ambiguous exception; reconcile state first to avoid duplicate side effects.
- Separate assistant service identity from LIMS application and database identities.
- No unrestricted shell, SSH, SQL, root or CyberPanel operations from the agent.

## Threats to test
- Prompt injection in email, web pages, GitHub issues and repository content.
- Tool argument manipulation and time-zone/date ambiguity.
- Token leakage and malicious logs.
- Replay, duplicate action and retry behaviour.
- Unauthorized access to another user's data.
- Local database extraction from a compromised device.
- Model hallucination and incorrect high-impact actions.


## Speech data handling update (2026-11-16)
- Captured PCM is held in a bounded in-memory utterance (maximum 15 seconds) and cleared after transcription or failure.
- WhisperKit is configured with `download: false`; Jarvis does not silently fetch model weights.
- Audio is not written to disk, logged, or transmitted. Transcribed text may be shown in the foreground UI; it is not automatically submitted as a tool request.
