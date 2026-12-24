# ADR-007: Typed tool contracts and local confirmation identity

- Status: Accepted for core prototype
- Date: 2026-11-11

## Context
The local model will propose actions. Its output can be malformed, hallucinated or influenced by untrusted content. Confirmation must apply to one exact request and cannot be forgeable by model output.

## Decision
- Keep a finite local tool catalogue with typed parameter definitions, permissions and risk classes.
- Decode only a strict JSON object containing `name` and `arguments`; reject prose and unexpected top-level fields.
- Generate the request UUID in app code, not in model output.
- Validate tool name, required/extra arguments, argument types, string length and granted permissions before any adapter is invoked.
- Require explicit confirmation for consequential and destructive actions, and bind confirmation to the app-generated request UUID.
- The policy engine only returns a decision; it never executes a tool.

## Consequences
- Tool execution is deterministic and unit-testable without an LLM or iOS device.
- The UI must display the exact action and arguments associated with the request UUID before marking it confirmed.
- Tool adapters remain responsible for domain-specific validation (dates, recipient resolution, URL allowlists and idempotency).
