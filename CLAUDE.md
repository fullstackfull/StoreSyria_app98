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
against the source.

**IT IS CURRENTLY STALE, AND THE SENTENCE THAT USED TO SIT HERE WAS NOT EXECUTABLE.** This
paragraph said to "regenerate it from the build steps recorded in `GRAPH_REPORT.md`". That
report records a Tool line and a Method line and **no build steps**, and no generator is
committed anywhere in this repository — measured 2026-12-17 across `tool/`, `scripts/`,
`.github/scripts/` and every committed `.dart`/`.py`/`.sh`/`.js`/`.cjs` file for `graphify`
or `graph.json`. So a reader following that instruction found nothing to run. This is the
same defect the Laravel side recorded and fixed by committing its generator under
`docs/architecture/tools/`; the fix here is to **commit a generator**, which has not been
done. Measured drift at `0138da35f` against the graph's `256ab434e`: 210 commits, `lib/`
**215 → 252** Dart files, distinct `API.<field>` endpoint references **93 → 130**. The
endpoint half is the one that bites — 37 missing of 130 is a 28% blind spot covering
warehouses, stock holds, stocktake, order pick lists, membership tiers, release notes,
feature availability and priced customisations, so the graph is silent about features that
do exist and a reader may conclude the client half is missing. `GRAPH_REPORT.md` now carries
the same measurement as a banner, in the artifact itself, because the artifact is what gets
opened. **Do not quote its counts as current**, and keep the source SHA in step whenever a
generator does land.
