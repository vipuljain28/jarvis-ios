# ADR-011: Native EventKit adapter boundary

- Status: Proposed pending macOS/Xcode validation
- Date: 2026-11-13

## Context
Jarvis needs native calendar and reminder operations, but the policy engine and tool coordinator must remain portable and independently testable. EventKit authorization can change in iOS Settings and must be checked again at execution time.

## Decision
Keep `EventKitToolExecutor` in the iOS app target under `JarvisApp/Integrations`, outside the cross-platform `JarvisCore` Swift package. It owns one `EKEventStore`, exposes an authorization snapshot, requests only full access needed by the supported operations, and implements only the three allowlisted tools in the initial catalogue. Calendar queries are bounded to 31 days and 100 returned events. ISO-8601 inputs must include an explicit timezone. Create operations return success only after `EKEventStore.save` succeeds.

The coordinator remains responsible for user confirmation and policy evaluation. The adapter independently rechecks current EventKit authorization immediately before each operation. Audit events must not contain event/reminder content.

## Consequences
- Core unit tests remain runnable on Linux.
- iOS app target must link EventKit and include the required usage-description keys.
- Physical-device acceptance tests remain mandatory; this adapter is not considered production-ready until built and exercised on iOS.
- The current `ToolResult.summary` is a simple text transport. A typed structured result should be introduced before adding richer calendar UI or relying on model parsing of event details.
