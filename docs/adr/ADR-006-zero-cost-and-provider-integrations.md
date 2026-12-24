# ADR-006: Zero incremental cost and integration boundaries

- Status: Accepted
- Date: 2026-11-11

## Decision
MVP uses open-source local runtimes and Apple-provided frameworks. No paid AI API, no new server and no paid developer membership are assumed. External integrations are optional and may require free provider accounts, OAuth approval or API quotas.

## Consequences
- Public web search, GitHub and provider email still require internet and credentials.
- “On-device AI” does not mean all information retrieval is offline.
- App Store distribution, cloud Mac builds, API quota overages or new hosting are not included in the zero-cost target.
