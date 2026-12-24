# ADR-009: Serialized tool execution and redacted audit events

- Status: Accepted for core prototype
- Date: 2026-11-12

## Context
The existing policy engine validates model-proposed actions and the SwiftUI review flow obtains user approval, but there was no common execution boundary to serialize dispatch, prevent request replay, re-check authorization at the point of approval, or record action outcomes.

## Decision
- Introduce an actor-based `ToolExecutionCoordinator` in the platform-independent `JarvisCore` package.
- Register executors only for explicit tool names; reject duplicate handler registration.
- Retain the exact decoded request while awaiting confirmation. The model cannot mutate arguments after the user reviews them.
- Re-evaluate current permissions when confirmation is accepted.
- Mark a request as executing before awaiting an adapter, preventing actor reentrancy from dispatching the same request twice.
- Reject request-ID reuse with different request content and reject repeated submissions of a completed, failed, cancelled, denied or executing request.
- Validate that an executor returns the same request ID it received.
- Do not automatically retry a throwing adapter because it may have performed a side effect before the error surfaced.
- Record bounded audit events containing request ID, tool name, risk, timestamp, outcome and a non-sensitive failure code. Never record arguments, message bodies, note content or credentials.

## Consequences
- The execution boundary can be tested without iOS frameworks or an LLM.
- Native adapters still need domain-specific validation and OS permission checks.
- The current audit trail is in-memory and bounded. Protected persistent audit storage is required before a production release and is tracked separately.
- This coordinator does not make the placeholder SwiftUI screen operational; the native app must inject concrete executors and connect the view model to this actor.
