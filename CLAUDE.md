# StoreSyria_app98 — project notes

This repository is the shipped **admin Flutter app** for Store Syria. The multi-tenant
Laravel SaaS backend it talks to lives in the separate private `syriastore98` repository.
Flutter is pinned to 3.47.7; the admin API contract is covered by the backend's Contract
test suite and must be preserved.

## Architecture graph (sanitized dev aid)

`graphify-out/` holds a sanitized, offline architecture graph of this app, committed so a
future session can reuse it instead of re-deriving the structure from scratch:

- `graph.json` — nodes and edges (first-party Dart only).
- `graph.html` — a self-contained offline viewer (no external URLs; opens with no network).
- `GRAPH_REPORT.md` — a summary, the admin-API call paths, and the **source commit SHA** the
  graph was built from.

It is sanitized: no secrets, no PII, no generated or build output, and no absolute machine
paths. It is a **navigation aid, not proof** that a feature is implemented — always verify
against the source. Regenerate it from the build steps recorded in `GRAPH_REPORT.md` when
the app changes materially, and keep the source SHA in the report in step.
