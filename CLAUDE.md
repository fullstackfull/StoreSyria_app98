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

**THE GENERATOR IS COMMITTED AT `tool/graph/build_graph.py` AND THE GRAPH IS REGENERATED
(2026-12-17).** Re-run it from the repository root; it writes all three artifacts and is
deterministic, so an unchanged tree produces byte-identical files and a real change reads as a
reviewable diff:

```bash
python3 tool/graph/build_graph.py            # --check builds and writes nothing
```

The sentence that used to sit here said to "regenerate it from the build steps recorded in
`GRAPH_REPORT.md`". That report recorded a Tool line and a Method line and **no build steps**, and
no generator was committed anywhere — so a reader following it found nothing to run and the graph
went 210 commits stale (GAP-1436). That is the defect the Laravel side had and fixed by committing
its generator under `docs/architecture/tools/`; this is the same fix. `GRAPH_REPORT.md` is now
**generated** — do not hand-edit it or its counts.

**The generator was validated by rebuilding the OLD artifact's own tree, and that is the part worth
copying.** Against `256ab434e` it reproduces the 2026-12-12 artifact exactly on file count (215),
class count (437), import edges (969), package count (35) and every per-kind count, and differs only
by finding **more** — there is no field on which the old artifact holds something the generator
misses. Two corrections came out of it, each verified against source, and each is a hazard this
project records elsewhere arriving in a tool: (a) `api/admin/base_url` is really called
(`NetworkHttps.getRequest(API.imageBaseUrl)` in `dashboard_repository.dart`) and was excluded by a
rule keyed on the constant's **name**, so fragments are now chosen by **shape** — a dangerous-name
list is short by the name nobody thought of; (b) **twenty clause values across nineteen nodes**
(14 `with`, 4 `extends`, 2 `implements`) were dropped because the old scan read only the **first
line** of a declaration header, and Dart wraps them (`class CategoryController extends GetxController`
/ `implements StoreAware {` lost its `implements`).

**AND THE DRIFT FIGURE THAT USED TO BE IN THIS PARAGRAPH WAS WRONG IN THE WAY THIS PROJECT RECORDS
MOST OFTEN: it conflated three different quantities under one name.** It read *"distinct
`API.<field>` endpoint references **93 → 130**"*. The `93` was the old artifact's **resolved
endpoint path** count — itself one short of the real **94** at its own SHA — and the `130` was the
number of **constants declared** in `base_api.dart` at HEAD, which is neither a reference count nor
a path count. Measured properly, `256ab434e` → `badbf70`: Dart files **215 → 252**, distinct
`API.<field>` **references** **112 → 129**, resolved endpoint **paths** **94 → 110**, declared
constants **113 → 130**. Three of those four move by a similar amount, which is exactly why one
careless label could stand in for any of them. Name the quantity, or quote none.

Current counts live in the generated `GRAPH_REPORT.md`; **nothing asserts them, so re-measure rather
than quoting this file**, and keep the source SHA in step whenever the artifacts are rebuilt.
