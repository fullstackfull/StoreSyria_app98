# Store Syria Admin App — Architecture Graph Report

Sanitized, offline, static architecture graph of the Flutter admin application (repo B, `StoreSyria_app98`), mirroring the Laravel architecture graph the project keeps for repo A.

> ## ⚠ THIS GRAPH IS STALE — measured 2026-12-17, and the numbers below are the proof
>
> Every count in this report was **correct for the SHA it names** and is **wrong for the current
> tree**. Verified both ways rather than asserted: this report claims 215 first-party Dart files, and
> `git ls-tree -r --name-only 256ab434e -- lib` really does give **215**, so the report did not rot —
> the tree moved past it.
>
> | | at `256ab434e` (this report) | at `0138da35f` (now) | drift |
> |---|---:|---:|---:|
> | commits | — | — | **210** |
> | first-party Dart files in `lib/` | 215 | **252** | **+37** |
> | distinct `API.<field>` endpoint references | 93 | **130** | **+37** |
> | `lib/**.dart` changed since | — | — | 55 files, **+12,584 / −35** |
>
> **Why this matters more for the endpoint half than the file half.** Being short 37 of 252 files is
> a 15% gap in the import graph. Being short 37 of 130 endpoints is a **28% gap in the one view a
> reader actually uses to trace Laravel ↔ Flutter integration** — and the missing endpoints are not
> scattered, they are whole features added after this graph was built: warehouses, stock holds,
> stocktake, order pick lists, membership tiers, release notes, merchant feature availability and
> priced order customisations. A reader tracing any of those against this graph finds nothing and may
> conclude the client half does not exist. It does; see `lib/config/repository/` and
> `lib/core/controller/stock_controller/`.
>
> **The regeneration instruction is not executable, which is why this banner exists instead of a
> refreshed graph.** The repository's `CLAUDE.md` says to "regenerate it from the build steps recorded
> in `GRAPH_REPORT.md`". This report records a **Tool** line and a **Method** line but **no build
> steps**, and no generator is committed anywhere in the repository — `tool/`, `scripts/` and
> `.github/scripts/` contain nothing graph-related, and no committed `.dart`, `.py`, `.sh`, `.js` or
> `.cjs` file mentions `graphify` or `graph.json`. This is the same defect the Laravel side found and
> fixed by committing its generator under `docs/architecture/tools/`; the Flutter side has not had
> that fix yet, so the residual is **commit a generator**, not "re-run the script".
>
> `graph.json` and `graph.html` beside this file were produced from the same SHA and are stale in
> exactly the same way. **Treat all three as a snapshot of `256ab434e`, which is what they are** — a
> navigation aid for the part of the app that existed then, and silent about the rest.
>
> One line in **Method** below is also now out of date in a harmless direction: it says no Dart SDK,
> `pub get` or `flutter test` was run. That was true of the graph build. It is no longer true of the
> repository — the pinned Flutter 3.47.7 verifies the app in place (`analyze` 0 errors / 0 warnings /
> 248 infos, `flutter test` 3,471 passed / 80 skipped / 0 failed).

## Provenance

- **Source repository:** StoreSyria_app98 (Flutter admin app)
- **Source SHA:** `256ab434e609253f1875d97ab114259b01eaec9e` (= PR #11 head, `256ab43`)
- **Generated:** 2026-12-12
- **Tool:** local Dart static-analysis script v1
- **Dart package:** `store_go_app`
- **Scope:** first-party Dart only (lib/**/*.dart) — screens, widgets, controllers, services, repositories, models, routes, bindings and the HTTP/API client, plus the admin-API endpoint paths the app calls.
- **Method:** comment-stripped (string-preserving) lexical scan of each `.dart` file for library directives (`import`/`export`), type declarations (`class`/`mixin`/`enum`/`extension`), `API.<field>` endpoint references and `NetworkHttps.<method>` call sites. No Flutter/Dart SDK, `pub get` or `flutter test` was run; zero network egress.

## Counts

| Metric | Value |
|---|---:|
| First-party Dart files | 215 |
| Type declarations (class/enum) | 437 |
| Distinct admin-API endpoints called | 93 |
| Graph nodes (files + endpoints) | 308 |
| Graph edges (imports + calls) | 1062 |
| — import edges (file → file, first-party) | 969 |
| — calls edges (file → endpoint) | 93 |
| Distinct external pub packages referenced | 35 |

## File nodes by kind

| Kind | Files | Description |
|---|---:|---|
| app | 2 | application entrypoints (main / root widget) |
| route | 1 | GetX route table |
| binding | 11 | GetX dependency bindings (per feature) |
| screen | 45 | pages / screens (view/screen/**) |
| widget | 43 | reusable widgets (view/new_widgets, view/widget) |
| controller | 29 | GetX controllers (core/controller/**) |
| service | 2 | cross-cutting services (fcm token, store change) |
| repository | 20 | data repositories (config/repository/**) — own every API call |
| network | 3 | HTTP client + endpoint catalog (network/**, utils/base_api.dart) |
| model | 41 | DTO / domain models (core/model/**) |
| logic | 2 | permissions & stock logic (core/permissions, core/stock) |
| config | 2 | theme / config |
| util | 11 | utilities (utils/**) |
| i18n | 3 | translations (ar / en / service) |

## HTTP / API client

- The HTTP layer is the singleton **`NetworkHttps`** (`lib/network/network.dart`), which composes every request URL as `API.baseUrl + <endpoint fragment>`. The base URL is intentionally **not** reproduced in these artifacts (it is a deployment detail).
- Endpoint fragments are declared centrally in the **`API`** class (`lib/utils/base_api.dart`); the 20 repositories under `lib/config/repository/**` are the only callers, each referencing `API.<field>`. This keeps the Flutter→Laravel API surface enumerable, which is why these paths are valuable for contract cross-reference.
- Request/response envelopes: `lib/network/result.dart`.

## Called admin-API endpoint paths (93)

Rendered as `api/admin/<path>` (no scheme, no host). These correspond to routes inside repo A's `routes/api.php` `Route::prefix('admin')` group and are useful for Laravel↔Flutter contract reconciliation.

- `api/admin/AddCustomer`  — customer_repository.dart
- `api/admin/Top_orders`  — order_repository.dart
- `api/admin/addcategory`  — category_controller.dart
- `api/admin/addcoupon`  — coupon_repository.dart
- `api/admin/addproduct`  — product_repository.dart
- `api/admin/addreview`  — review_repository.dart
- `api/admin/addshipping`  — shipping_repository.dart
- `api/admin/addtax`  — tax_repository.dart
- `api/admin/adminlogin`  — auth_controller.dart
- `api/admin/adminlogout`  — auth_controller.dart
- `api/admin/announcements`  — support_repository.dart
- `api/admin/assignOrders`  — order_repository.dart
- `api/admin/categorylist`  — category_repository.dart
- `api/admin/changestore`  — dashboard_repository.dart
- `api/admin/couponlist`  — coupon_repository.dart
- `api/admin/createOrderViaApi`  — order_repository.dart
- `api/admin/createproduct`  — product_repository.dart
- `api/admin/customer/orders`  — customer_repository.dart
- `api/admin/customerlist`  — customer_repository.dart
- `api/admin/dashboard`  — dashboard_repository.dart
- `api/admin/deletecategory`  — category_repository.dart
- `api/admin/deletecoupon`  — coupon_repository.dart
- `api/admin/deleteorder`  — order_repository.dart
- `api/admin/deleteproduct`  — product_repository.dart
- `api/admin/deletereview/`  — review_repository.dart
- `api/admin/deleteshipping`  — shipping_repository.dart
- `api/admin/deletestore`  — store_settings_repository.dart
- `api/admin/deletetax`  — tax_repository.dart
- `api/admin/deliveryboyStore`  — delivery_boy_repository.dart
- `api/admin/deliveryboysDestroy`  — delivery_boy_repository.dart
- `api/admin/deliveryboysIndex`  — delivery_boy_repository.dart
- `api/admin/deliveryboysReset-password`  — delivery_boy_repository.dart
- `api/admin/deliveryboysUpdate`  — delivery_boy_repository.dart
- `api/admin/destroyCustomer`  — customer_repository.dart
- `api/admin/editprofile`  — profile_controller.dart
- `api/admin/emailsetting`  — setting_repository.dart
- `api/admin/generatecode`  — coupon_repository.dart
- `api/admin/get-currency-rates`  — store_settings_repository.dart
- `api/admin/getActivePaymentMethods`  — payment_setting_repository.dart
- `api/admin/getAvailableLanguages`  — store_settings_repository.dart
- `api/admin/getCurrenciesApi`  — store_settings_repository.dart
- `api/admin/getCurrentLanguageAndCurrency`  — store_settings_repository.dart
- `api/admin/getStatesByCountry`  — customer_repository.dart
- `api/admin/getStoreInfo`  — store_settings_repository.dart
- `api/admin/getemailsetting`  — setting_repository.dart
- `api/admin/getloyalitysetting`  — loyalty_repository.dart
- `api/admin/help-topics`  — support_repository.dart
- `api/admin/indexAllPlan`  — plan_repository.dart
- `api/admin/loyalitysetting`  — loyalty_repository.dart
- `api/admin/notification`  — notification_controller.dart
- `api/admin/notification/mark-all-as-read`  — notification_repository.dart
- `api/admin/notification/mark-as-read`  — notification_repository.dart
- `api/admin/orderlist`  — order_repository.dart
- `api/admin/orders/cod-collection`  — order_repository.dart
- `api/admin/orders/fulfilment-stage`  — order_repository.dart
- `api/admin/orders/notes/create`  — order_repository.dart
- `api/admin/orders/notes/delete`  — order_repository.dart
- `api/admin/orders/shipment`  — order_repository.dart
- `api/admin/orders/shipment-state`  — order_repository.dart
- `api/admin/orders/update-status`  — order_repository.dart
- `api/admin/productbrandlist`  — product_repository.dart
- `api/admin/productlabellist`  — product_repository.dart
- `api/admin/productlist`  — product_repository.dart
- `api/admin/reviewlist`  — review_repository.dart
- `api/admin/reviewstatus`  — review_repository.dart
- `api/admin/searchCustomerByName`  — customer_repository.dart
- `api/admin/searchProductsByName`  — product_repository.dart
- `api/admin/searchdata`  — search_repository.dart
- `api/admin/searchproduct`  — product_repository.dart
- `api/admin/shippinglist`  — shipping_repository.dart
- `api/admin/staticsdata`  — statistics_repository.dart
- `api/admin/store/fcm-token`  — fcm_token_service.dart
- `api/admin/taxlist`  — tax_repository.dart
- `api/admin/testmail`  — setting_repository.dart
- `api/admin/toggle-currency-status`  — store_settings_repository.dart
- `api/admin/update-currency-rate`  — store_settings_repository.dart
- `api/admin/update-customer`  — customer_repository.dart
- `api/admin/updateCurrencyApi`  — store_settings_repository.dart
- `api/admin/updateStoreLanguage`  — store_settings_repository.dart
- `api/admin/updateStoreOwnerInfo`  — store_settings_repository.dart
- `api/admin/updatecategory`  — category_controller.dart
- `api/admin/updatecoupon`  — coupon_repository.dart
- `api/admin/updatepassword`  — profile_controller.dart
- `api/admin/updateproduct`  — product_repository.dart
- `api/admin/updatereview`  — review_repository.dart
- `api/admin/updateshipping`  — shipping_repository.dart
- `api/admin/updatetax`  — tax_repository.dart
- `api/admin/view-used-coupon`  — coupon_repository.dart
- `api/admin/vieworder`  — order_repository.dart
- `api/admin/viewproduct`  — product_repository.dart
- `api/admin/wallet/add-balance`  — wallet_repository.dart
- `api/admin/wallet/deduct-balance`  — wallet_repository.dart
- `api/admin/wallet/transactions`  — wallet_repository.dart

## External pub packages referenced (names only)

Import counts across first-party files; versions are in `pubspec.lock` and are not reproduced here. These are **not** emitted as graph nodes (graph is first-party only).

| Package | Import sites |
|---|---:|
| `flutter` | 141 |
| `get` | 136 |
| `flutter_screenutil` | 63 |
| `cached_network_image` | 7 |
| `intl` | 5 |
| `http` | 5 |
| `flutter_svg` | 5 |
| `flutter_html` | 3 |
| `url_launcher` | 3 |
| `pdf` | 3 |
| `file_picker` | 2 |
| `firebase_messaging` | 2 |
| `lottie` | 2 |
| `dotted_border` | 2 |
| `image_picker` | 1 |
| `device_info_plus` | 1 |
| `flutter_local_notifications` | 1 |
| `device_preview` | 1 |
| `firebase_core` | 1 |
| `firebase_crashlytics` | 1 |
| `flutter_dotenv` | 1 |
| `get_storage` | 1 |
| `flutter_localizations` | 1 |
| `logger` | 1 |
| `html` | 1 |
| `flutter_rating_bar` | 1 |
| `stylish_bottom_bar` | 1 |
| `liquid_pull_to_refresh` | 1 |
| `qr_flutter` | 1 |
| `share_plus` | 1 |
| `flutter_slidable` | 1 |
| `printing` | 1 |
| `open_file` | 1 |
| `syncfusion_flutter_charts` | 1 |
| `visibility_detector` | 1 |

## Sanitization

- All paths are repo-relative; the absolute home-directory prefix is stripped.
- No credential, key, access token, password value, shared secret or private key is read into or emitted by any artifact.
- No API base URL, network host or URL scheme appears in `graph.json` or `graph.html`; only the architectural `api/admin/<path>` fragments are listed.
- `android/`, `ios/`, `build/`, `.dart_tool/`, signing material, service-account JSON, provisioning plists, keystores and any customer PII were never read.

## Scan result

A post-build `grep` over the three artifacts for the absolute home prefix, `api[_]key`, access-token / password-value / shared-secret markers, private-key banners and the `https` URL scheme returned **no credential or host leakage**:

- `graph.json` and `graph.html`: **zero** URL schemes, **zero** hosts, **zero** absolute paths, **zero** private-key banners.
- The only matches for the words *password* / *token* in `graph.json` / `graph.html` are architectural identifiers — the endpoint paths `api/admin/updatepassword`, `api/admin/deliveryboysReset-password`, `api/admin/store/fcm-token`, the `API` field names `updatePasswordUrl` / `fcmTokenUrl`, the file `core/services/fcm_token_service.dart` and the class `FcmTokenService`. These are structure, not secrets.
- Matches inside this report itself are limited to this methodology/scan prose.
- Nothing required manual redaction; no artifact had to be withheld.

## Viewer

`graph.html` is a fully self-contained offline viewer (no external URL, CDN or font): force-directed canvas layout with pan, zoom, node drag, kind filtering, edge-type toggling, text search and a details panel. The graph data is embedded inline as JSON. It opens with networking fully disabled.

