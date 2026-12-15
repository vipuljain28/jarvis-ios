# Database Design (`DATABASE_DESIGN.md`)

Synced with [docs/NOTES_IMPLEMENTATION.md](docs/NOTES_IMPLEMENTATION.md) and `ADR-013` / `ADR-017`.

## Storage Locations & Protection
- **Path:** `Application Support/Jarvis/` (app-sandbox private, never shared container).
  - `notes.sqlite` — assistant-owned & UI-managed local notes (`SQLiteNotesRepository`).
  - `audit.sqlite` — redacted tool execution audit events (`SQLiteAuditStore`).
- **Protection & Journaling (`SQLiteStoreSupport.swift`):**
  - On iOS, directory and `.sqlite` files apply `FileProtectionType.complete` (`NSFileProtectionComplete`). Databases are intentionally unavailable while the iPhone is locked; no unprotected fallback is created.
  - Uses `PRAGMA journal_mode=DELETE;`, `PRAGMA synchronous=FULL;`, `PRAGMA foreign_keys=ON;`, `PRAGMA temp_store=MEMORY;`, `sqlite3_busy_timeout(3000)`, and bound SQL parameters everywhere.

## Schemas

### `notes` (`SQLiteNotesRepository`)
- `id TEXT PRIMARY KEY NOT NULL` (UUID string)
- `title TEXT NOT NULL CHECK(length(trim(title)) > 0)` (max 160 chars)
- `body TEXT NOT NULL` (max 12,000 chars)
- `created_at REAL NOT NULL`
- `updated_at REAL NOT NULL`
- Index: `idx_notes_updated_at ON notes(updated_at DESC, id ASC)`
- Search escapes `\`, `%`, `_` with `LIKE ? ESCAPE '\'`.

### `audit_events` (`SQLiteAuditStore`)
- `seq INTEGER PRIMARY KEY AUTOINCREMENT`
- `id TEXT NOT NULL UNIQUE`
- `request_id TEXT NOT NULL`
- `tool_name TEXT NOT NULL`
- `risk TEXT` (`readOnly` | `reversibleWrite` | `consequentialWrite` | `destructive`)
- `timestamp REAL NOT NULL`
- `outcome TEXT NOT NULL` (`confirmationRequired` | `cancelled` | `denied` | `succeeded` | `failed`)
- `failure_code TEXT`
- Index: `idx_audit_events_timestamp ON audit_events(timestamp DESC, seq DESC)`
- Retention: automatic pruning beyond 30 days and 500 events, plus manual `Purge Audit Log` action. Never stores tool arguments or personal content.
