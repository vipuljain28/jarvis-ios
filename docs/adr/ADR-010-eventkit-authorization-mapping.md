# ADR-010: Least-privilege EventKit authorization mapping

- Status: Accepted for native adapter implementation
- Date: 2026-11-12

## Context
Calendar and Reminders use granular authorization on iOS 17+. Calendar write-only access is not sufficient for the requested event-list feature. Reminder access is requested separately. Treating a generic authorized state as full access would risk allowing reads that the OS does not permit.

## Decision
- Use full calendar access for the initial feature set because Jarvis must both list and create events.
- Use full reminders access because Jarvis must read and create reminders.
- Map calendar `.writeOnly` to `calendar.write` only; never grant `calendar.read` from it.
- Map `.fullAccess` to the corresponding read and write scopes.
- Map legacy `.authorized` to full read/write only in a guarded pre-iOS-17 compatibility path.
- Map denied, restricted, not-determined and unknown states to no permission.
- Re-read EventKit authorization status before each operation and feed the snapshot to the core policy engine.

## Consequences
- The permission mapper is platform-independent and unit-tested.
- The native adapter must request access with the iOS 17 granular async APIs and include matching Info.plist usage descriptions.
- If the deployment target includes iOS 16 or earlier, the app must include the legacy usage descriptions and guarded fallback path.
- The exact deployment target remains pending confirmation of the user's iPhone and iOS version.
