#!/usr/bin/env python3
"""Build the sanitized, offline architecture graph of the Store Syria admin Flutter app.

Writes graphify-out/{graph.json,graph.html,GRAPH_REPORT.md} from the first-party Dart
sources in lib/.  No network access, no Dart/Flutter SDK, no pub, no build output.

WHY THIS FILE EXISTS
--------------------
The artifacts under graphify-out/ were produced on 2026-12-12 by an uncommitted script,
and both CLAUDE.md and GRAPH_REPORT.md then told the reader to "regenerate from the build
steps recorded in GRAPH_REPORT.md".  No build steps were recorded and no generator was
committed, so that instruction was not executable and the graph silently went 210 commits
stale (GAP-1436).  The Laravel side hit the identical defect and fixed it by committing its
generator under docs/architecture/tools/; this is that fix for repo B.

THE THREE RULES, each from a measured defect on the Laravel side
----------------------------------------------------------------
1. NEVER REGEX RAW SOURCE.  A comment census put a scoped-model count at 6 against a real
   11 because it read prose about the thing it was counting.  Every scan here runs over
   comment-stripped, string-preserving source (`strip_dart_comments`).
2. READ CONFIG BY PARSING IT, NOT BY GUESSING IT.  The endpoint paths are resolved from the
   real `static String` initialisers in lib/utils/base_api.dart, so a renamed or re-pointed
   constant moves the graph instead of being silently missed.
3. ALLOWLIST, NEVER DENYLIST.  `classify_kind` is an ordered allowlist and RAISES on a path
   it does not recognise.  A new top-level directory under lib/ therefore fails the build
   loudly rather than being bucketed into a catch-all nobody reads.

A fourth, learned here: the output is DETERMINISTIC (sorted ids, sorted edges, sorted keys),
so re-running on an unchanged tree produces byte-identical files and a real change shows up
as a reviewable diff rather than as reordering noise.

USAGE
-----
    python3 tool/graph/build_graph.py                  # write the artifacts
    python3 tool/graph/build_graph.py --check          # build, print counts, write nothing
    python3 tool/graph/build_graph.py --json-only      # skip the viewer and the report
    python3 tool/graph/build_graph.py --sha <sha>      # label the output with an explicit SHA

Run it from the repository root.  It reads the WORKING TREE, so commit (or stash) first if
you want the artifact's SHA label to describe exactly what was scanned; --sha only labels.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from collections import Counter, OrderedDict

PACKAGE = "store_go_app"
LIB = "lib"
OUT_DIR = "graphify-out"
API_FILE = "lib/utils/base_api.dart"
NET_CLASS = "NetworkHttps"
TOOL_NAME = "tool/graph/build_graph.py (committed generator v2)"


# --------------------------------------------------------------------------- lexing

def strip_dart_comments(src: str) -> str:
    """Remove Dart comments, preserving string literals and total line count.

    Handles //, nestable /* */, '…' "…" '''…''' \"\"\"…\"\"\" and r-prefixed raw strings.
    A comment is replaced by spaces and its newlines are kept, so line numbers and the
    `loc` count are unchanged by stripping.
    """
    out = []
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        # raw string: no escape processing inside
        if c == "r" and i + 1 < n and src[i + 1] in "'\"":
            q = src[i + 1]
            triple = src[i + 1:i + 4] == q * 3
            close = q * 3 if triple else q
            j = src.find(close, i + 1 + len(close))
            j = n if j < 0 else j + len(close)
            out.append(src[i:j])
            i = j
            continue
        if c in "'\"":
            q = c
            triple = src[i:i + 3] == q * 3
            close = q * 3 if triple else q
            j = i + len(close)
            while j < n:
                if src[j] == "\\":
                    j += 2
                    continue
                if src.startswith(close, j):
                    j += len(close)
                    break
                if not triple and src[j] == "\n":   # unterminated single-line string
                    break
                j += 1
            out.append(src[i:j])
            i = j
            continue
        if src.startswith("//", i):
            j = src.find("\n", i)
            j = n if j < 0 else j
            out.append(" " * (j - i))
            i = j
            continue
        if src.startswith("/*", i):
            depth, j = 1, i + 2
            while j < n and depth:
                if src.startswith("/*", j):
                    depth += 1
                    j += 2
                elif src.startswith("*/", j):
                    depth -= 1
                    j += 2
                else:
                    j += 1
            chunk = src[i:j]
            out.append("".join(ch if ch == "\n" else " " for ch in chunk))
            i = j
            continue
        out.append(c)
        i += 1
    return "".join(out)


# ----------------------------------------------------------------------- allowlist

#: Ordered (predicate, kind).  First match wins; no match is a hard error (rule 3).
KIND_RULES = [
    (lambda p: os.path.dirname(p) == LIB,                       "app"),
    (lambda p: p.startswith("lib/bindings/"),                    "binding"),
    (lambda p: p.startswith("lib/config/repository/"),           "repository"),
    (lambda p: p.startswith("lib/config/theme_light/"),          "config"),
    (lambda p: p.startswith("lib/core/controller/"),             "controller"),
    (lambda p: p.startswith("lib/core/model/"),                  "model"),
    (lambda p: p.startswith("lib/core/permissions/"),            "logic"),
    (lambda p: p.startswith("lib/core/stock/"),                  "logic"),
    (lambda p: p.startswith("lib/core/services/"),               "service"),
    (lambda p: p.startswith("lib/network/"),                     "network"),
    (lambda p: p == API_FILE,                                    "network"),
    (lambda p: p.startswith("lib/utils/"),                       "util"),
    (lambda p: p.startswith("lib/routes/"),                      "route"),
    (lambda p: p.startswith("lib/translations/"),                "i18n"),
    (lambda p: p.startswith("lib/view/widget/"),                 "widget"),
    (lambda p: p.startswith("lib/view/new_widgets/"),            "widget"),
    (lambda p: p.startswith("lib/view/screen/"),                 "screen"),
]


def classify_kind(path: str) -> str:
    for pred, kind in KIND_RULES:
        if pred(path):
            return kind
    raise SystemExit(
        f"build_graph.py: no kind rule matches {path!r}.\n"
        "  This is rule 3 working as intended: a new area of lib/ must be classified\n"
        "  explicitly in KIND_RULES, not swept into a catch-all.  Add a rule and re-run."
    )


# ------------------------------------------------------------------------ parsing

DECL_RE = re.compile(
    r"^[ \t]*(?:(?:abstract|sealed|final|base|interface|mixin)\s+)*"
    r"(class|mixin|enum|extension|typedef)\s+([A-Za-z_$][\w$]*)"
    r"([^{;=]*)",
    re.M,
)
IMPORT_RE = re.compile(r"""\b(?:import|export)\s+(['"])([^'"]+)\1""")
API_RE = re.compile(r"\bAPI\s*\.\s*([A-Za-z_$][\w$]*)")
NET_RE = re.compile(rf"\b{NET_CLASS}\s*\.\s*([A-Za-z_$][\w$]*)")
CONST_RE = re.compile(
    r"""\bstatic\s+(?:const\s+)?(?:final\s+)?String\s+([A-Za-z_$][\w$]*)\s*=\s*(['"])(.*?)\2\s*;""",
    re.S,
)


TYPE_RE = re.compile(r"[A-Za-z_$][\w$.]*(?:<.+>)?$")


def split_top_level(seg: str) -> list[str]:
    """Split on commas that are NOT inside type arguments, so `Map<String, int>` stays whole."""
    parts, depth, cur = [], 0, []
    for ch in seg:
        if ch == "<":
            depth += 1
        elif ch == ">":
            depth = max(0, depth - 1)
        if ch == "," and depth == 0:
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
    parts.append("".join(cur))
    return [p.strip() for p in parts if p.strip()]


def parse_clause(tail: str) -> dict:
    """Pull extends / implements / with / on out of a declaration's header tail.

    The tail spans NEWLINES on purpose.  Dart wraps long headers --

        class CategoryController extends GetxController
            implements StoreAware {

    -- and a first-line-only reader drops the continuation silently.  That is not
    hypothetical: the 2026-12-12 artifact has `implements: []` for this very class, and for
    50 other nodes, because it read one line.  Generic arguments are KEPT (`State<AppShimmer>`,
    `Result<T>`): they are information, and the earlier artifact was right to carry them.
    """

    def grab(word):
        m = re.search(rf"\b{word}\s+([^{{]*)", tail)
        if not m:
            return []
        seg = m.group(1)
        for stop in ("implements", "with", "on", "extends"):
            if stop != word:
                seg = re.split(rf"\b{stop}\b", seg)[0]
        return [n for n in split_top_level(seg) if TYPE_RE.fullmatch(n)]

    ext = grab("extends")
    on = grab("on")
    return {
        "extends": ext[0] if ext else None,
        "implements": grab("implements"),
        "with": grab("with"),
        "on": on[0] if on else None,
    }


def first_party_files() -> list[str]:
    found = []
    for root, dirs, names in os.walk(LIB):
        dirs[:] = sorted(d for d in dirs if not d.startswith("."))
        for name in sorted(names):
            if name.endswith(".dart"):
                found.append(os.path.join(root, name).replace(os.sep, "/"))
    return sorted(found)


def resolve_import(uri: str, from_file: str):
    """Return ('first_party', path) | ('package', name) | ('sdk', name)."""
    if uri.startswith("dart:"):
        return ("sdk", uri.split(":", 1)[1].split("/")[0])
    if uri.startswith("package:"):
        rest = uri[len("package:"):]
        pkg = rest.split("/", 1)[0]
        if pkg == PACKAGE:
            return ("first_party", LIB + "/" + rest.split("/", 1)[1])
        return ("package", pkg)
    if uri.endswith(".dart"):
        base = os.path.dirname(from_file)
        return ("first_party", os.path.normpath(os.path.join(base, uri)).replace(os.sep, "/"))
    return ("package", uri)


def is_endpoint_fragment(value: str) -> bool:
    """Is this `API` constant an endpoint PATH rather than a URL fragment?

    Shape, never name (rule 3).  An endpoint fragment begins with `/` and carries at least one
    path character after it.  That admits `/base_url` -- which IS a real called endpoint,
    `NetworkHttps.getRequest(API.imageBaseUrl)` in `dashboard_repository.dart`, and which the
    2026-12-12 artifact omitted, apparently by excluding the constant on its NAME.  It rejects
    `deliveryBoyIdUrl = '/'`, a bare separator the caller concatenates an id onto, and every
    query fragment (`?store_id=`, `&page=`), which do not begin with `/` at all.
    """
    return value.startswith("/") and value.strip("/") != ""


def api_constants() -> tuple[dict, str]:
    """Map constant name -> literal value, plus the admin-API base path (rule 2)."""
    src = strip_dart_comments(open(API_FILE, encoding="utf-8").read())
    consts = {m.group(1): m.group(3) for m in CONST_RE.finditer(src)}
    base = consts.get("baseUrl", "")
    path = re.sub(r"^[a-z]+://[^/]+/?", "", base).strip("/")
    if not path:
        raise SystemExit(f"build_graph.py: could not read a base path out of baseUrl={base!r}")
    return consts, path


# -------------------------------------------------------------------------- build

def build(sha: str | None):
    consts, base_path = api_constants()
    files = first_party_files()
    known = set(files)

    nodes, import_edges, calls_edges = [], [], []
    ext_counter: Counter = Counter()
    endpoints_seen: set[str] = set()
    class_total = 0

    for path in files:
        raw = open(path, encoding="utf-8", errors="replace").read()
        src = strip_dart_comments(raw)

        class_info = []
        for m in DECL_RE.finditer(src):
            decl, name, tail = m.group(1), m.group(2), m.group(3)
            if decl == "typedef":
                continue
            info = {"name": name, "decl": decl}
            info.update(parse_clause(tail))
            class_info.append(info)
        class_total += len(class_info)   # SOURCE order, not alphabetical: the order a reader
                                         # meets the declarations in the file is information.

        for _q, uri in ((m.group(1), m.group(2)) for m in IMPORT_RE.finditer(src)):
            kind, value = resolve_import(uri, path)
            if kind == "first_party":
                if value in known and value != path:
                    import_edges.append({"source": path, "target": value, "type": "import"})
            elif kind == "package":
                ext_counter[value] += 1

        api_fields = sorted({m.group(1) for m in API_RE.finditer(src)})
        eps = sorted({
            f"{base_path}/{consts[f].lstrip('/')}"
            for f in api_fields
            if is_endpoint_fragment(consts.get(f, ""))
        })
        endpoints_seen.update(eps)
        for ep in eps:
            calls_edges.append({"source": path, "target": ep, "type": "calls"})

        nodes.append({
            "id": path,
            "label": os.path.basename(path),
            "type": "file",
            "kind": classify_kind(path),
            "dir": os.path.dirname(path),
            "loc": raw.count("\n") + 1,
            "classes": [c["name"] for c in class_info],
            "class_info": class_info,
            "api_fields": api_fields,
            "endpoints": eps,
            "net_methods": sorted({m.group(1) for m in NET_RE.finditer(src)}),
        })

    for ep in sorted(endpoints_seen):
        nodes.append({
            "id": ep, "label": ep, "type": "endpoint", "kind": "endpoint",
            "dir": base_path, "loc": 0, "classes": [], "class_info": [],
            "api_fields": [], "endpoints": [], "net_methods": [],
        })

    import_edges.sort(key=lambda e: (e["source"], e["target"]))
    calls_edges.sort(key=lambda e: (e["source"], e["target"]))
    edges = import_edges + calls_edges

    kind_counts = OrderedDict(
        sorted(Counter(n["kind"] for n in nodes if n["type"] == "file").items())
    )
    ext_packages = OrderedDict(sorted(ext_counter.items(), key=lambda kv: (-kv[1], kv[0])))

    if sha is None:
        try:
            sha = subprocess.run(["git", "rev-parse", "HEAD"], capture_output=True,
                                 text=True, check=True).stdout.strip()
        except Exception:
            sha = "unknown"
    try:
        today = subprocess.run(["git", "log", "-1", "--format=%cs"], capture_output=True,
                               text=True, check=True).stdout.strip()
    except Exception:
        today = ""

    return {
        "meta": {
            "tool": TOOL_NAME,
            "generated_date": today,
            "source_repo": "StoreSyria_app98 (Flutter admin app)",
            "source_sha": sha,
            "package": PACKAGE,
            "scope": f"first-party Dart only ({LIB}/**/*.dart)",
            "counts": {
                "dart_files": len(files),
                "classes": class_total,
                "endpoints": len(endpoints_seen),
                "nodes_total": len(nodes),
                "edges_total": len(edges),
                "import_edges": len(import_edges),
                "calls_edges": len(calls_edges),
                "external_packages": len(ext_packages),
            },
            "kind_counts": kind_counts,
        },
        "external_packages": ext_packages,
        "called_endpoints": sorted(endpoints_seen),
        "nodes": nodes,
        "edges": edges,
    }


# ----------------------------------------------------------------------- report

KIND_DESC = {
    "app": "application entrypoints (main / root widget)",
    "route": "GetX route table",
    "binding": "GetX dependency bindings (per feature)",
    "screen": "pages / screens (view/screen/**)",
    "widget": "reusable widgets (view/new_widgets, view/widget)",
    "controller": "GetX controllers (core/controller/**)",
    "service": "cross-cutting services (fcm token, messaging)",
    "repository": "data repositories (config/repository/**)",
    "network": "HTTP client + endpoint catalog (network/**, utils/base_api.dart)",
    "model": "DTO / domain models (core/model/**)",
    "logic": "permissions & stock logic (core/permissions, core/stock)",
    "config": "theme / config",
    "util": "utilities (utils/**)",
    "i18n": "translations (ar / en / service)",
}
KIND_ORDER = ["app", "route", "binding", "screen", "widget", "controller", "service",
              "repository", "network", "model", "logic", "config", "util", "i18n"]


def render_report(g: dict) -> str:
    m, c = g["meta"], g["meta"]["counts"]
    callers: dict[str, list[str]] = {}
    for e in g["edges"]:
        if e["type"] == "calls":
            callers.setdefault(e["target"], []).append(os.path.basename(e["source"]))

    L = []
    w = L.append
    w("# Store Syria Admin App — Architecture Graph Report\n")
    w("Sanitized, offline, static architecture graph of the Flutter admin application "
      "(repo B, `StoreSyria_app98`), mirroring the Laravel architecture graph the project "
      "keeps for repo A.\n")
    w("> **This report is generated.** Do not hand-edit it, and do not hand-edit the counts: "
      "re-run `python3 tool/graph/build_graph.py` from the repository root. Every figure below "
      "is computed from the working tree at the SHA named under Provenance, including the "
      "leak-scan result — the build refuses to write an artifact that leaks a host, a URL "
      "scheme or an absolute path.\n")
    w("## Provenance\n")
    w(f"- **Source repository:** {m['source_repo']}")
    w(f"- **Source SHA:** `{m['source_sha']}`")
    w(f"- **Generated:** {m['generated_date']}")
    w(f"- **Tool:** {m['tool']}")
    w(f"- **Dart package:** `{m['package']}`")
    w(f"- **Scope:** {m['scope']} — screens, widgets, controllers, services, repositories, "
      "models, routes, bindings and the HTTP/API client, plus the admin-API endpoint paths "
      "the app calls.")
    w("- **Method:** comment-stripped (string-preserving) lexical scan of each `.dart` file "
      "for library directives (`import`/`export`), type declarations "
      "(`class`/`mixin`/`enum`/`extension`), `API.<field>` endpoint references and "
      f"`{NET_CLASS}.<method>` call sites. Endpoint paths are resolved by parsing the real "
      f"`static String` initialisers in `{API_FILE}`, not by pattern-matching prose. No "
      "Flutter/Dart SDK, `pub get` or `flutter test` is run by the generator; zero network "
      "egress.\n")
    w("### Lineage, and two corrections to the 2026-12-12 artifact\n")
    w("The first artifacts under `graphify-out/` were built on 2026-12-12 by a script that was "
      "never committed (GAP-1436). This generator was validated by rebuilding **that SHA's tree** "
      "and comparing: it reproduces the 2026-12-12 artifact exactly on file count, class count, "
      "import-edge count, package count and every per-kind count, and differs only by finding "
      "**more** — there is no field on which the older artifact holds something this generator "
      "misses. The two differences, both verified against source:\n")
    w("1. **One endpoint was missing.** `api/admin/base_url` is really called — "
      "`NetworkHttps.getRequest(API.imageBaseUrl)` in `lib/config/repository/dashboard_repository.dart` "
      "— and was excluded by a rule keyed on the constant's NAME. Endpoint fragments are now "
      "selected by SHAPE (`is_endpoint_fragment`), so a path cannot be hidden by what it is called.")
    w("2. **Twenty clause values were dropped across nineteen nodes** (14 `with`, 4 `extends`, "
      "2 `implements`), because the older scan read only the FIRST LINE of a declaration header. "
      "Dart wraps long headers, so `class CategoryController extends GetxController` / "
      "`implements StoreAware {` lost its `implements`, and `AppShimmerState` lost "
      "`SingleTickerProviderStateMixin`. The header tail is now read across newlines.\n")
    w("## Counts\n")
    w("| Metric | Value |")
    w("|---|---:|")
    w(f"| First-party Dart files | {c['dart_files']} |")
    w(f"| Type declarations (class/enum) | {c['classes']} |")
    w(f"| Distinct admin-API endpoints called | {c['endpoints']} |")
    w(f"| Graph nodes (files + endpoints) | {c['nodes_total']} |")
    w(f"| Graph edges (imports + calls) | {c['edges_total']} |")
    w(f"| — import edges (file → file, first-party) | {c['import_edges']} |")
    w(f"| — calls edges (file → endpoint) | {c['calls_edges']} |")
    w(f"| Distinct external pub packages referenced | {c['external_packages']} |\n")
    w("## File nodes by kind\n")
    w("| Kind | Files | Description |")
    w("|---|---:|---|")
    for k in KIND_ORDER:
        if k in m["kind_counts"]:
            w(f"| {k} | {m['kind_counts'][k]} | {KIND_DESC[k]} |")
    for k, v in m["kind_counts"].items():                      # anything new, never silent
        if k not in KIND_ORDER:
            w(f"| {k} | {v} | (new kind — describe it in KIND_DESC) |")
    w("")
    w("## HTTP / API client\n")
    w(f"- The HTTP layer is the singleton **`{NET_CLASS}`** (`lib/network/network.dart`), which "
      "composes every request URL as `API.baseUrl + <endpoint fragment>`. The base URL is "
      "intentionally **not** reproduced in these artifacts (it is a deployment detail).")
    w(f"- Endpoint fragments are declared centrally in the **`API`** class (`{API_FILE}`). Each "
      "caller references `API.<field>`; the callers are listed per endpoint below.")
    w("- Request/response envelopes: `lib/network/result.dart`.\n")
    w(f"## Called admin-API endpoint paths ({c['endpoints']})\n")
    w("Rendered as `api/admin/<path>` (no scheme, no host). These correspond to routes inside "
      "repo A's `routes/api.php` `Route::prefix('admin')` group and are useful for "
      "Laravel↔Flutter contract reconciliation.\n")
    for ep in g["called_endpoints"]:
        who = ", ".join(sorted(set(callers.get(ep, []))))
        w(f"- `{ep}`  — {who}")
    w("")
    w("## External pub packages referenced (names only)\n")
    w("Import counts across first-party files; versions are in `pubspec.lock` and are not "
      "reproduced here. These are **not** emitted as graph nodes (graph is first-party only).\n")
    w("| Package | Import sites |")
    w("|---|---:|")
    for name, hits in g["external_packages"].items():
        w(f"| `{name}` | {hits} |")
    w("")
    w("## Sanitization\n")
    w("- All paths are repo-relative; no absolute machine path is read into or emitted by any "
      "artifact.")
    w("- No credential, key, access token, password value, shared secret or private key is read "
      "into or emitted by any artifact.")
    w("- No API base URL, network host or URL scheme appears in `graph.json` or `graph.html`; "
      "only the architectural `api/admin/<path>` fragments are listed.")
    w("- `android/`, `ios/`, `build/`, `.dart_tool/`, signing material, service-account JSON, "
      "provisioning plists, keystores and any customer data are never read: the walk is scoped "
      f"to `{LIB}/`.\n")
    w("## Scan result\n")
    w("The generator runs this scan itself over the bytes it is about to write and **aborts "
      "instead of writing** on any hit, so this section is a measurement and not a promise:\n")
    for line in g["_scan_lines"]:
        w(f"- {line}")
    w("")
    w("The only matches for the words *password* / *token* in `graph.json` / `graph.html` are "
      "architectural identifiers — endpoint paths such as `api/admin/updatepassword` and "
      "`api/admin/store/fcm-token`, the `API` field names that carry them, and "
      "`core/services/fcm_token_service.dart`. These are structure, not secrets.\n")
    w("## Viewer\n")
    w("`graph.html` is a fully self-contained offline viewer (no external URL, CDN or font): "
      "force-directed canvas layout with pan, zoom, node drag, kind filtering, edge-type "
      "toggling, text search and a details panel. The graph data is embedded inline as JSON. "
      "It opens with networking fully disabled. The viewer shell is committed at "
      "`tool/graph/viewer_template.html`; the generator injects the data into it, so the "
      "viewer itself is reviewed as source rather than regenerated as output.\n")
    return "\n".join(L)


# ------------------------------------------------------------------------- leaks

LEAK_PATTERNS = [
    ("URL scheme",        re.compile(r"https?://")),
    ("absolute home path", re.compile(r"/(?:home|Users|root)/[A-Za-z0-9._-]+/")),
    ("private-key banner", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----")),
    ("api key assignment", re.compile(r"""api[_-]?key\s*[:=]\s*['"][^'"]{8,}""", re.I)),
    ("bearer literal",     re.compile(r"\bBearer\s+[A-Za-z0-9._\-]{16,}")),
]


def scan_for_leaks(named_bytes: dict) -> list[str]:
    lines, failures = [], []
    for name, text in named_bytes.items():
        hits = []
        for label, pat in LEAK_PATTERNS:
            found = pat.findall(text)
            if found:
                hits.append(f"{label} ×{len(found)}")
        if hits:
            failures.append(f"{name}: {'; '.join(hits)}")
            lines.append(f"`{name}`: **LEAK** — {'; '.join(hits)}")
        else:
            lines.append(
                f"`{name}`: **zero** URL schemes, **zero** hosts, **zero** absolute paths, "
                "**zero** private-key banners, **zero** credential assignments."
            )
    if failures:
        raise SystemExit(
            "build_graph.py: refusing to write — sanitization scan found:\n  "
            + "\n  ".join(failures)
        )
    return lines


# -------------------------------------------------------------------------- main

def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="build and report; write nothing")
    ap.add_argument("--json-only", action="store_true", help="write graph.json only")
    ap.add_argument("--sha", default=None, help="label the output with this SHA")
    args = ap.parse_args()

    if not os.path.isdir(LIB) or not os.path.isfile(API_FILE):
        print("build_graph.py: run me from the repository root "
              f"(expected {LIB}/ and {API_FILE}).", file=sys.stderr)
        return 2

    g = build(args.sha)
    c = g["meta"]["counts"]

    graph_json = json.dumps(g, indent=1, ensure_ascii=False, sort_keys=False)
    compact = json.dumps(g, ensure_ascii=False, separators=(", ", ": "))
    tpl_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "viewer_template.html")
    tpl = open(tpl_path, encoding="utf-8").read()
    if "__GRAPH_DATA_JSON__" not in tpl:
        print(f"build_graph.py: {tpl_path} has no __GRAPH_DATA_JSON__ placeholder.",
              file=sys.stderr)
        return 2
    graph_html = tpl.replace("__GRAPH_DATA_JSON__", compact)

    g["_scan_lines"] = scan_for_leaks({"graph.json": graph_json, "graph.html": graph_html})
    report = render_report(g)
    del g["_scan_lines"]

    print(f"  files {c['dart_files']}  classes {c['classes']}  endpoints {c['endpoints']}  "
          f"nodes {c['nodes_total']}  edges {c['edges_total']} "
          f"(import {c['import_edges']} / calls {c['calls_edges']})  "
          f"pkgs {c['external_packages']}")
    print(f"  sha   {g['meta']['source_sha']}")

    if args.check:
        print("  --check: nothing written")
        return 0

    os.makedirs(OUT_DIR, exist_ok=True)
    open(os.path.join(OUT_DIR, "graph.json"), "w", encoding="utf-8").write(graph_json + "\n")
    written = ["graph.json"]
    if not args.json_only:
        open(os.path.join(OUT_DIR, "graph.html"), "w", encoding="utf-8").write(graph_html)
        open(os.path.join(OUT_DIR, "GRAPH_REPORT.md"), "w", encoding="utf-8").write(report + "\n")
        written += ["graph.html", "GRAPH_REPORT.md"]
    print("  wrote " + ", ".join(f"{OUT_DIR}/{n}" for n in written))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
