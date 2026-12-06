# Regenerated repo A API-contract manifests — 2026-12-06

These two files belong to **repo A** (`syriastore98`), at
`tests/Support/ApiContract/manifests/`. They are copied here as evidence because **this lane may
not write into the Laravel checkout**, and because that checkout was mid-integration with
`php artisan test` processes running when they were produced — writing into a tree a suite is
reading is the measurement hazard `CLAUDE.md` records, and `FlutterEndpointManifestTest` reads
exactly these files.

## How they were produced

An isolated copy of the generator and `routes/api.php` was built with `git archive HEAD` from the
Laravel integration branch, at the same directory depth the generator expects
(`$root = dirname(__DIR__, 4)`), and run against this worktree:

```
php <scratch>/tests/Support/ApiContract/bin/generate-manifests.php --app-repo=/path/to/StoreSyria_app98
```

Nothing was written into the Laravel checkout.

## To land them in repo A

From a quiet `syriastore98` worktree, after this branch is merged into `StoreSyria_app98`:

```
php tests/Support/ApiContract/bin/generate-manifests.php --app-repo=../StoreSyria_app98
php artisan test tests/Unit/ApiContract
```

Regenerating is preferred to copying these files: the generator is the source of truth and a copy
is a derived record that can go stale, which is the failure this project has met repeatedly.

## What changed

`flutter-endpoints.json` — **94 → 95** declared fields.

Seven live endpoint constants arrived since the manifest was last generated:

| field | path |
|---|---|
| `productBrandListUrl` | `/productbrandlist` |
| `productLabelListUrl` | `/productlabellist` |
| `notificationMarkReadUrl` | `/notification/mark-as-read` |
| `notificationMarkAllReadUrl` | `/notification/mark-all-as-read` |
| `recordCodCollectionUrl` | `/orders/cod-collection` |
| `recordOrderShipmentUrl` | `/orders/shipment` |
| `updateOrderShipmentStateUrl` | `/orders/shipment-state` |

Six left, and all six were **commented out**, which the extractor records with a `commented` flag
rather than dropping — they were the payment-gateway residue deleted under ruling `D-31`:
`getCodPaymentUrl`, `codPaymentUrl`, `getBankPaymentUrl`, `bankPaymentUrl`, `getStripePaymentUrl`,
`stripePaymentUrl`.

**That flag is why the two figures do not match the app's own count.** `client-endpoints.json` in
this repository declares the endpoints the client CALLS; the repo A manifest records every
declaration in `base_api.dart`, commented ones included. The difference was exactly the eight
commented declarations before `D-31` and is two afterwards (`createReviewUrl`, `reviewStatusUrl` —
review endpoints, deliberately left; see the ruling's "name any that are not gateway residue").

`server-api-routes.json` — **211 → 219** parsed route paths, the eight above plus
`/api/admin/cod-collection-confirm`.

---

## Re-run against the INTEGRATED server tree — 2026-12-06, and the result is a finding

The files above were first produced against Laravel head `10e9d4885`. Five lanes have merged into
`claude/affectionate-mendel-298yrd` since, so the question *"did the server's API surface move in a
direction the Flutter app did not ask for?"* was re-asked against the integrated head
**`f2fbae242`**, in a fresh isolated mirror and with the three `tests/Unit/ApiContract` tests run on
both sides of the regeneration.

**THE ANSWER IS NO, AND THE EVIDENCE IS THAT THE BYTES DID NOT MOVE.** The manifests regenerated
against `f2fbae242` are **byte-identical** to the two committed here. So:

| | |
|---|---|
| endpoints removed | **0** |
| endpoint paths changed | **0** |
| fragments changed | **0** (18 → 18) |
| base path changed | no (`/api/admin`) |
| server routes removed | **0** |

Everything that moved, moved **additively and in the direction the app asked for**: the seven live
constants listed above, and eight server routes — the same seven plus
`/api/admin/cod-collection-confirm`, which **this app does not call and has no constant for**. That
one is the courier's own confirmation door; its absence from `base_api.dart` is correct, not a gap.

There is therefore **no compatibility question on this surface**: no installed copy of the admin app
loses a path, and nothing it calls was renamed.

### The two tests this will redden in repo A, with the values the fix needs

`tests/Unit/ApiContract` is **16 tests / 394 assertions GREEN** against the manifests as committed in
repo A today. Against the regenerated ones it is **16 / 397 with 2 failures**, both of them by
design — `FlutterEndpointManifestTest` pins the manifest whole precisely so a regeneration cannot
land silently, and its own message says the pins move *"in the SAME commit as the manifest"*:

| pin | from | to |
|---|---|---|
| `test_the_endpoint_count_is_the_measured_one` | `94` | `95` |
| `test_the_field_to_path_map_is_pinned_whole` | `270929573667e7230858529b3ce5ce1fe3a2f67bfefb876b45f26b6cc7554b32` | `c81c1355599543d8963afbb7e3f7a6066d3beecb9fcfcef8eff9ecd4cd4018d9` |

Both values are measured, not computed by hand: the count is the generator's own output and the
hash was produced by the recipe in that test's own failure message, run against the regenerated
file.

**Those two edits are repo A source and this lane does not write repo A**, so they are handed over
rather than made. The landing is one commit:

```
php tests/Support/ApiContract/bin/generate-manifests.php --app-repo=../StoreSyria_app98
# update the two pins in tests/Unit/ApiContract/FlutterEndpointManifestTest.php
php artisan test tests/Unit/ApiContract
```

### Nothing was written into the Laravel checkout, and the run could not have collided with a suite

The mirror was built with `git archive`, the generator wrote into the mirror, and PHPUnit ran with
the mirror as its working directory, `--no-configuration`, `--do-not-cache-result`, and repo A's
`vendor/autoload.php` read by absolute path. No file under `/home/user/syriastore98` was created or
modified, including `storage/`.
