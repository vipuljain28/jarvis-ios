# ADR-013: SQLite-backed app-owned notes

- Status: Accepted for the initial local-notes implementation; iOS validation pending
- Date: 2026-11-13

## Context

Jarvis requires assistant-owned notes with create, search, read, update and delete operations. The feature must work offline, add no service cost, remain isolated from the user's LIMS/VPS, and avoid placing note content in prompts or audit logs unless the user explicitly asks to retrieve a note.

## Decision

Use a small SQLite database behind the `NotesRepository` protocol in `JarvisCore`. The repository is an actor, uses bound SQL parameters, applies title/body/query/limit bounds, and exposes only typed CRUD/search methods. The app stores the database under its private Application Support directory. On iOS, apply `NSFileProtectionComplete` to the containing directory and database file, and use SQLite DELETE journaling rather than a persistent WAL sidecar.

Expose six narrow tools: create, list, search, get, update and delete. Reads require `notes.read`; writes require `notes.write`; update and delete require one-shot confirmation. The coordinator audit trail continues to omit all note content and arguments.

## Consequences

- Notes are offline and incur no external service or API cost.
- No app-level sync is implemented; iOS device backups may include app data depending on system settings, and a backup-exclusion decision remains open.
- The app can test repository behavior on Linux with SQLite, independent of SwiftUI.
- Complete Data Protection makes notes unavailable while the device is locked; the app must surface that state and must not fall back to an unprotected path.
- iOS file-protection attributes and the SQLite module must be verified on the selected iOS toolchain/device.
- No note UI, export, sync, or migration/versioning workflow is included yet. Add schema migration before changing the table shape in a released build.
- This uses iOS Data Protection, not application-level SQLCipher encryption.

## Alternatives considered

- SwiftData: attractive native integration, but would tie repository tests to Apple SDK availability and the not-yet-created iOS app target.
- JSON file: simpler, but weaker query/update semantics and more risk of whole-file rewrite conflicts as notes grow.
- Cloud notes service: rejected for the zero-cost, local-first MVP and privacy boundary.
