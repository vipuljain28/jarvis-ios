# Assistant-owned local notes

## Scope delivered in the core package

`JarvisCore` now includes an actor-isolated SQLite repository and a `LocalNotesToolExecutor` for:

- `notes.create` — create a note (title 1–160 characters, body up to 12,000 characters)
- `notes.list` — list recent note IDs and titles
- `notes.search` — SQLite LIKE search over title/body (ASCII case-insensitive; Hindi script matches exactly), with `%`, `_` and `\\` treated literally
- `notes.get` — read one note by UUID
- `notes.update` — update title/body; the policy engine requires confirmation
- `notes.delete` — delete by UUID; the policy engine requires confirmation

Read operations require `notes.read`. Mutations require `notes.write`. The tool executor is registered with `ToolExecutionCoordinator` by `JarvisAppServices`; it does not access files outside its injected database URL. The assistant receives `notes.read` and `notes.write` only after the user enables the Notes assistant-access toggle. The native Notes tab uses the same repository for direct list/search/create/edit/delete UI.

## Storage and privacy

The iOS factory places `notes.sqlite` under the app's Application Support/Jarvis directory. On iOS the repository applies `NSFileProtectionComplete` to the directory and database file and uses SQLite's DELETE journal mode, avoiding a persistent WAL sidecar. The database is app-sandbox local and this implementation does not provide sync or direct upload. Standard iOS device-backup behavior may include app data depending on the user's system settings; an explicit backup-exclusion policy has not yet been selected. The store contains note content, so diagnostics and audit events must not include SQL values, titles, bodies or search strings.

Complete file protection makes the database unavailable while the device is locked. This is an intentional initial privacy trade-off; the UI must report that notes are unavailable rather than silently falling back to an unprotected location. This is iOS Data Protection, not a separate application-level encryption scheme. Linux tests validate SQLite CRUD only and do not validate iOS file-protection behavior.

## App integration delivered; native validation remains

1. `JarvisAppServices` constructs the protected notes repository and registers `LocalNotesToolExecutor` alongside `EventKitToolExecutor` in `ToolExecutionCoordinator`.
2. The Notes tab provides list, title/body search, create, edit and delete. Delete uses an explicit confirmation dialog; controls have VoiceOver labels.
3. Assistant access to notes is off by default. The Notes screen toggle controls `notes.read` and `notes.write`; the app refreshes permissions before tool submission and confirmation.
4. `ToolApprovalViewModel` routes decoded requests through the coordinator; one-shot confirmation and permission rechecks remain enforced by the core actor.
5. Still required: compile the iOS target with the Darwin SDK, inspect the merged Info.plist, verify SQLite linking and `NSFileProtectionComplete`, and test permission revocation and CRUD on the physical iPhone.

No note content is written to the coordinator's redacted audit trail. `notes.update` and `notes.delete` are one-shot confirmation-gated; `notes.create` is a reversible local write and does not require an additional confirmation beyond the user's direct request.
