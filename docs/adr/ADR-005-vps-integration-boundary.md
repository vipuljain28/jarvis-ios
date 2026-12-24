# ADR-005: Dedicated VPS integration gateway

- Status: Accepted
- Date: 2026-11-11

## Context
The user has production LIMS workloads on an existing VPS. The assistant may need software status and backup information.

## Decision
Do not expose SSH, root access, CyberPanel, MySQL or production database credentials to the iPhone agent. Add a separate authenticated HTTPS API with allowlisted endpoints, separate service identity, scoped credentials, rate limiting and audit logging. Prefer read-only status endpoints first.

## Consequences
- Requires careful isolation and capacity review before deployment.
- No direct access to production LIMS data by default.
- Writes/deployments remain out of scope until separately reviewed and explicitly approved.
