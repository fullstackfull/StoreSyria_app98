# Regenerated repo A API-contract manifests — 2026-12-06

These two files belong to **repo A** (`syriastore98`), at
`tests/Support/ApiContract/manifests/`. They are copied here as evidence because **this lane may
not write into the Laravel checkout**, and because that checkout was mid-integration with
`php artisan test` processes running when they were produced — writing into a tree a suite is
reading is the measurement hazard `CLAUDE.md` records, and `FlutterEndpointManifestTest` reads
exactly these files.

## How they were produced

An isolated copy of the generator and `routes/api.php` was built with `git show HEAD:<path>` from
the Laravel integration head **`10e9d4885`**, at the same directory depth the generator expects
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
