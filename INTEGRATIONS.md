# Integrations (`INTEGRATIONS.md`)

## Implemented iOS Adapters (`JarvisApp/Integrations/`)
1. **Local Notes (`LocalNotesToolExecutor` + `LocalNotesRepositoryFactory`):**
   - Tools: `notes.create`, `notes.list`, `notes.search`, `notes.get`, `notes.update`, `notes.delete`.
   - Access is off by default (`jarvis.notesAssistantAccessEnabled` toggle in Notes or Models & Tools tab).
2. **Apple EventKit (`EventKitToolExecutor`):**
   - Tools: `calendar.list_events` (bounded 31-day window / max 100 events), `calendar.create_event` (confirmed), `reminder.create` (confirmed), `reminder.list`, `reminder.complete` (confirmed).
   - Rechecks live `EKEventStore.authorizationStatus` on every call; maps `.writeOnly` strictly to `calendar.write` (`NativePermissionMapper`).
   - Requires `NSCalendarsFullAccessUsageDescription` and `NSRemindersFullAccessUsageDescription` in `JarvisApp/Info.plist`.
3. **System Composers (`SystemComposerToolExecutor`):**
   - Tools: `whatsapp.prepare_message` (`whatsapp://send`), `messages.prepare_message` (`sms:`), `email.prepare_draft` (`mailto:`).
   - Opt-in toggle (`jarvis.composersAccessEnabled`), one-shot user confirmation required before opening the external composer; user taps Send in the target app.

## Planned / Deferred Integrations
- **Email OAuth (P2):** Read/manage inbox via explicit Keychain-backed OAuth with least-privilege scopes.
- **GitHub Workflows (P2):** Read repos/issues/PRs and explicit user-approved actions via scoped Keychain token.
- **Web Research (P2):** Explicit online search tool returning citations/URLs clearly marked as external untrusted data.
- **App Intents / Shortcuts (P2):** Public iOS controls only.
- **VPS / LIMS Gateway (P2, `ADR-005`):** Dedicated authenticated HTTPS endpoint (status & backups first), completely isolated from SSH/root/production DB credentials.
