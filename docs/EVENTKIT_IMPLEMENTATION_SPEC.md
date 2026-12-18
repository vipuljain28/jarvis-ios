# EventKit adapter implementation specification

## Scope
Implement `calendar.list_events`, `calendar.create_event`, and `reminder.create` as native iOS tool executors. The core permission mapper is implemented in `Sources/JarvisCore/NativePermissionMapper.swift`; the EventKit adapter must map actual OS status values into it.

## Authorization model (iOS 17+)
- Calendar read + direct write: request full event access with `requestFullAccessToEvents()` and include `NSCalendarsFullAccessUsageDescription`.
- Calendar write-only is insufficient for `calendar.list_events`; it grants only `calendar.write` and must never be mapped to `calendar.read`.
- Reminders read/create: request full reminders access with `requestFullAccessToReminders()` and include `NSRemindersFullAccessUsageDescription`.
- Check `EKEventStore.authorizationStatus(for: .event)` and `.reminder` before each operation; do not assume a previous grant remains valid.
- For an iOS 16-or-earlier compatibility target, add legacy `NSCalendarsUsageDescription` and `NSRemindersUsageDescription` strings and use the legacy request API only inside an availability fallback. Do not call legacy `requestAccess(to:)` on iOS 17+.

## Permission mapping
Map statuses into `NativeAuthorizationStatus`:
- `.fullAccess` → `.fullAccess`
- `.writeOnly` → `.writeOnly`
- `.notDetermined` → `.notDetermined`
- `.denied` → `.denied`
- `.restricted` → `.restricted`
- `.authorized` on supported legacy OS path → `.legacyAuthorized`
- `@unknown default` → `.unknown`

`NativePermissionSnapshot.grantedToolPermissions` is the only source for the `calendar.read`, `calendar.write`, `reminders.read`, and `reminders.write` scopes. Never infer access from an earlier user confirmation.

## Adapter requirements
- Keep one `EKEventStore` instance per adapter and do not mix EventKit objects from different stores.
- Parse ISO-8601 values strictly; reject invalid dates, start >= end, and unsupported time-zone assumptions.
- Calendar list: use a bounded date window, sort by start date, and return only the fields required for the user's request.
- Calendar create: require non-empty title, valid start/end, default calendar availability, and user confirmation through `ToolExecutionCoordinator`.
- Reminder create: require non-empty title; if a due date exists, convert it using an explicit calendar/time-zone policy.
- Return a `ToolResult` with the exact request ID passed to the executor. Never claim success before EventKit save succeeds.
- Do not log event titles, notes, attendee names, reminder titles or dates in the audit trail.
- Treat permission denial, restricted status, unavailable default calendars and EventKit errors as explicit failures.

## iOS adapter acceptance tests
1. First-run permission request appears with the configured usage string.
2. Calendar full access permits list/create; write-only never permits list.
3. Reminder full access permits create; denied/restricted statuses block execution.
4. Revoking access in Settings blocks the next action.
5. Invalid date, end-before-start, empty title and out-of-range query are rejected before save.
6. Saved event/reminder is visible in the Apple Calendar/Reminders app.
7. A failed save produces a failed tool result, not a success response.
8. Audit event contains no title, notes, attendee or reminder content.

## References
- Apple, *Accessing Calendar using EventKit and EventKitUI*: https://developer.apple.com/documentation/EventKit/accessing-calendar-using-eventkit-and-eventkitui
- Apple, *TN3153: Adopting API changes for EventKit in iOS 17*: https://developer.apple.com/documentation/technotes/tn3153-adopting-api-changes-for-eventkit-in-ios-17-macos-14-and-watchos-10

## App target configuration
Add these keys to the iOS app target's `Info.plist` (Xcode target > Info):
- `NSCalendarsFullAccessUsageDescription`: "Jarvis uses your calendar to show your schedule and create events you approve."
- `NSRemindersFullAccessUsageDescription`: "Jarvis uses Reminders to create reminders you approve."

The adapter currently targets iOS 17+. Do not add legacy usage strings or call legacy authorization APIs unless the deployment target is intentionally lowered and a separately reviewed compatibility implementation is added.

## Current implementation artifact
`JarvisApp/Integrations/EventKitToolExecutor.swift` implements the three allowlisted tools and permission requests. It is intentionally outside `JarvisCore` because EventKit is an Apple-platform framework. The current Linux test run cannot compile this file; validate it in an iOS app target on macOS/Xcode before marking JAR-046 complete.
