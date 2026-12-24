# ADR-004: Deterministic and permissioned tool execution

- Status: Accepted
- Date: 2026-11-11

## Context
An LLM can hallucinate parameters or produce unsafe actions. Personal data and external accounts are involved.

## Decision
The model may only request tools from a fixed registry using typed JSON schemas. App code validates arguments, authorization, risk class and confirmation policy before execution. No arbitrary shell, SQL or code execution.

## Consequences
- More engineering effort than direct prompt-to-action execution.
- Auditable, testable and safer integrations.
- Destructive and consequential actions require explicit user confirmation.
