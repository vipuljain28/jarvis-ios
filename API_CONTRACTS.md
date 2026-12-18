# API & Tool Contracts (`API_CONTRACTS.md`)

## Model Output Contract
The local LLM must output exactly one JSON object (`<= 32,000` bytes) in one of two shapes:
1. **Conversational reply:** `{"reply": "<response text>"}`
2. **Tool call:** `{"name": "<catalog_tool_name>", "arguments": { ... }}`
   - Any top-level `request_id`, extra top-level keys, surrounding prose, or unknown tool/argument names are rejected by `ToolRequestDecoder` and `ToolPolicyEngine`.

## Allowlisted `ToolCatalog.initial` Contracts

| Tool Name | Risk | Confirm? | Required Permission(s) | Key Parameters |
|---|---|---|---|---|
| `calendar.list_events` | `readOnly` | No | `calendar.read` | `start_iso8601`, `end_iso8601` (tz-aware, `<= 31` days) |
| `calendar.create_event` | `consequentialWrite` | Yes | `calendar.write` | `title`, `start_iso8601`, `end_iso8601`, `notes?` |
| `reminder.create` | `reversibleWrite` | Yes | `reminders.write` | `title`, `due_iso8601?` |
| `reminder.list` | `readOnly` | No | `reminders.read` | `include_completed?`, `limit?` |
| `reminder.complete` | `reversibleWrite` | Yes | `reminders.write` | `reminder_id` |
| `notes.create` | `reversibleWrite` | No | `notes.write` | `title`, `body` |
| `notes.list` | `readOnly` | No | `notes.read` | `limit?` |
| `notes.search` | `readOnly` | No | `notes.read` | `query`, `limit?` |
| `notes.get` | `readOnly` | No | `notes.read` | `note_id` |
| `notes.update` | `reversibleWrite` | Yes | `notes.write` | `note_id`, `title?`, `body?` |
| `notes.delete` | `destructive` | Yes | `notes.write` | `note_id` |
| `whatsapp.prepare_message` | `consequentialWrite` | Yes | `contacts.read` | `recipient`, `message` |
| `messages.prepare_message` | `consequentialWrite` | Yes | `contacts.read` | `recipient`, `message` |
| `email.prepare_draft` | `consequentialWrite` | Yes | `email.compose` | `to`, `subject`, `body` |

## Future VPS HTTPS Gateway Contract (Deferred to P7)
- Separate authenticated HTTPS API (`ADR-005`), Bearer/mTLS service token in Keychain, `X-Request-ID` idempotency keys, per-endpoint rate limiting, and read-only status/backup endpoints only until writes undergo isolated security review.
