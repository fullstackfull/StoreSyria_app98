# `tool/graph` — the architecture-graph generator

`build_graph.py` writes the three artifacts under `graphify-out/` from the first-party Dart
sources in `lib/`. Run it from the repository root:

```bash
python3 tool/graph/build_graph.py            # write graph.json, graph.html, GRAPH_REPORT.md
python3 tool/graph/build_graph.py --check    # build and print counts, write nothing
python3 tool/graph/build_graph.py --json-only
python3 tool/graph/build_graph.py --sha <sha>  # label the output with an explicit SHA
```

No network access, no Dart/Flutter SDK, no `pub get`, no build output. It reads the **working
tree**, so commit first if you want the SHA label to describe exactly what was scanned.

`viewer_template.html` is the offline viewer with a `__GRAPH_DATA_JSON__` placeholder. The
generator injects the data into it, so the viewer is **reviewed as committed source** rather than
regenerated as output. It references no external URL, CDN or font.

## Why this directory exists

The artifacts were first built on 2026-12-12 by a script that was never committed, while both
`CLAUDE.md` and `GRAPH_REPORT.md` told the reader to "regenerate from the build steps recorded in
`GRAPH_REPORT.md`" — steps that were never recorded. The instruction was not executable and the
graph went 210 commits stale (GAP-1436). The Laravel repository had the identical defect and fixed
it by committing its generator under `docs/architecture/tools/`.

## The rules, each from a measured defect

1. **Never regex raw source.** On the Laravel side a comment census put a scoped-model count at 6
   against a real 11, because it read prose about the thing it was counting. Every scan here runs
   over comment-stripped, string-preserving source (`strip_dart_comments`), which keeps newlines so
   `loc` and line numbers are unaffected.
2. **Read configuration by parsing it, not by guessing it.** Endpoint paths come from the real
   `static String` initialisers in `lib/utils/base_api.dart`, so a renamed or re-pointed constant
   moves the graph instead of being silently missed.
3. **Allowlist, never denylist.** `classify_kind` is an ordered allowlist that **raises** on a path
   it does not recognise, so a new area of `lib/` fails the build loudly instead of being swept into
   a catch-all nobody reads. `is_endpoint_fragment` is the same idea one level down: it selects by
   **shape**, because the previous generator selected by **name** and thereby hid a real endpoint.
4. **Read the whole declaration, not its first line.** Dart wraps long headers. A first-line-only
   reader dropped 20 clause values across 19 nodes in the 2026-12-12 artifact.
5. **Deterministic output.** Sorted ids and edges, so re-running on an unchanged tree is
   byte-identical and a diff means something.
6. **Measure the sanitization, do not promise it.** The generator scans the bytes it is about to
   write for URL schemes, hosts, absolute machine paths, private-key banners, API-key assignments
   and bearer literals, and **aborts rather than writing** on any hit. `GRAPH_REPORT.md`'s "Scan
   result" section is that measurement, not prose.

## Validating a change to the generator

Rebuild a known tree and compare against its published artifact — that is how the two corrections
above were found. Equality on *sets* (node ids, edges, endpoints) is the claim that matters; edge
*order* in the 2026-12-12 artifact was filesystem-walk order and is not reproduced:

```bash
W=$(mktemp -d)
git archive <old-sha> lib | tar -x -C "$W"
mkdir -p "$W/tool/graph" && cp tool/graph/* "$W/tool/graph/"
(cd "$W" && python3 tool/graph/build_graph.py --json-only --sha <old-sha>)
# then diff "$W/graphify-out/graph.json" against the artifact published at <old-sha>
```

The graph is a **navigation aid, not proof** that a feature is implemented. Verify against source.
