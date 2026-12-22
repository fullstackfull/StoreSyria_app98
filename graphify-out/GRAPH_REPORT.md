# Store Syria Admin App — Architecture Graph Report

Sanitized, offline, static architecture graph of the Flutter admin application (repo B, `StoreSyria_app98`), mirroring the Laravel architecture graph the project keeps for repo A.

> **This report is generated.** Do not hand-edit it, and do not hand-edit the counts: re-run `python3 tool/graph/build_graph.py` from the repository root. Every figure below is computed from the working tree at the SHA named under Provenance, including the leak-scan result — the build refuses to write an artifact that leaks a host, a URL scheme or an absolute path.

## Provenance

- **Source repository:** StoreSyria_app98 (Flutter admin app)
- **Source SHA:** `0737693ed565d5a2af6ca707ae42fef2796d7c6b`
- **Generated:** 2026-12-21
- **Tool:** tool/graph/build_graph.py (committed generator v2)
- **Dart package:** `store_go_app`
- **Scope:** first-party Dart only (lib/**/*.dart) — screens, widgets, controllers, services, repositories, models, routes, bindings and the HTTP/API client, plus the admin-API endpoint paths the app calls.
- **Method:** comment-stripped (string-preserving) lexical scan of each `.dart` file for library directives (`import`/`export`), type declarations (`class`/`mixin`/`enum`/`extension`), `API.<field>` endpoint references and `NetworkHttps.<method>` call sites. Endpoint paths are resolved by parsing the real `static String` initialisers in `lib/utils/base_api.dart`, not by pattern-matching prose. No Flutter/Dart SDK, `pub get` or `flutter test` is run by the generator; zero network egress.

### Lineage, and two corrections to the 2026-12-12 artifact

The first artifacts under `graphify-out/` were built on 2026-12-12 by a script that was never committed (GAP-1436). This generator was validated by rebuilding **that SHA's tree** and comparing: it reproduces the 2026-12-12 artifact exactly on file count, class count, import-edge count, package count and every per-kind count, and differs only by finding **more** — there is no field on which the older artifact holds something this generator misses. The two differences, both verified against source:

1. **One endpoint was missing.** `api/admin/base_url` is really called — `NetworkHttps.getRequest(API.imageBaseUrl)` in `lib/config/repository/dashboard_repository.dart` — and was excluded by a rule keyed on the constant's NAME. Endpoint fragments are now selected by SHAPE (`is_endpoint_fragment`), so a path cannot be hidden by what it is called.
2. **Twenty clause values were dropped across nineteen nodes** (14 `with`, 4 `extends`, 2 `implements`), because the older scan read only the FIRST LINE of a declaration header. Dart wraps long headers, so `class CategoryController extends GetxController` / `implements StoreAware {` lost its `implements`, and `AppShimmerState` lost `SingleTickerProviderStateMixin`. The header tail is now read across newlines.

## Counts

| Metric | Value |
|---|---:|
| First-party Dart files | 350 |
| Type declarations (class/enum) | 708 |
| Distinct admin-API endpoints called | 158 |
| Graph nodes (files + endpoints) | 508 |
| Graph edges (imports + calls) | 1615 |
| — import edges (file → file, first-party) | 1456 |
| — calls edges (file → endpoint) | 159 |
| Distinct external pub packages referenced | 35 |

## File nodes by kind

| Kind | Files | Description |
|---|---:|---|
| app | 2 | application entrypoints (main / root widget) |
| route | 1 | GetX route table |
| binding | 11 | GetX dependency bindings (per feature) |
| screen | 77 | pages / screens (view/screen/**) |
| widget | 52 | reusable widgets (view/new_widgets, view/widget) |
| controller | 58 | GetX controllers (core/controller/**) |
| service | 2 | cross-cutting services (fcm token, messaging) |
| repository | 50 | data repositories (config/repository/**) |
| network | 3 | HTTP client + endpoint catalog (network/**, utils/base_api.dart) |
| model | 76 | DTO / domain models (core/model/**) |
| logic | 2 | permissions & stock logic (core/permissions, core/stock) |
| config | 2 | theme / config |
| util | 11 | utilities (utils/**) |
| i18n | 3 | translations (ar / en / service) |

## HTTP / API client

- The HTTP layer is the singleton **`NetworkHttps`** (`lib/network/network.dart`), which composes every request URL as `API.baseUrl + <endpoint fragment>`. The base URL is intentionally **not** reproduced in these artifacts (it is a deployment detail).
- Endpoint fragments are declared centrally in the **`API`** class (`lib/utils/base_api.dart`). Each caller references `API.<field>`; the callers are listed per endpoint below.
- Request/response envelopes: `lib/network/result.dart`.

## Called admin-API endpoint paths (158)

Rendered as `api/admin/<path>` (no scheme, no host). These correspond to routes inside repo A's `routes/api.php` `Route::prefix('admin')` group and are useful for Laravel↔Flutter contract reconciliation.

- `api/admin/AddCustomer`  — customer_repository.dart
- `api/admin/Top_orders`  — order_repository.dart
- `api/admin/addcategory`  — category_controller.dart
- `api/admin/addcoupon`  — coupon_repository.dart
- `api/admin/addproduct`  — product_repository.dart
- `api/admin/addproductbrand`  — product_repository.dart
- `api/admin/addproductlable`  — product_repository.dart
- `api/admin/addreview`  — review_repository.dart
- `api/admin/addshipping`  — shipping_repository.dart
- `api/admin/addtax`  — tax_repository.dart
- `api/admin/addtaxmethod`  — tax_rate_repository.dart
- `api/admin/adminlogin`  — auth_controller.dart
- `api/admin/adminlogout`  — auth_controller.dart
- `api/admin/analytics-custom-report-run`  — custom_report_repository.dart
- `api/admin/analytics-custom-reports`  — custom_report_repository.dart
- `api/admin/announcements`  — support_repository.dart
- `api/admin/app-studio`  — app_studio_repository.dart
- `api/admin/app-studio/assets`  — app_studio_repository.dart
- `api/admin/app-studio/capabilities`  — app_studio_repository.dart
- `api/admin/app-studio/draft`  — app_studio_repository.dart
- `api/admin/app-studio/exports`  — app_studio_repository.dart
- `api/admin/app-studio/generate`  — app_studio_repository.dart
- `api/admin/app-studio/project`  — app_studio_repository.dart
- `api/admin/app-studio/validate`  — app_studio_repository.dart
- `api/admin/assignOrders`  — order_repository.dart
- `api/admin/backorder-policy`  — backorder_policy_repository.dart
- `api/admin/backorder-policy/default`  — backorder_policy_repository.dart
- `api/admin/backorder-policy/products/{product}/promise`  — backorder_policy_repository.dart
- `api/admin/base_url`  — dashboard_repository.dart
- `api/admin/categorylist`  — category_repository.dart
- `api/admin/changestore`  — dashboard_repository.dart
- `api/admin/countries`  — geo_repository.dart
- `api/admin/couponlist`  — coupon_repository.dart
- `api/admin/createOrderViaApi`  — order_repository.dart
- `api/admin/createproduct`  — product_repository.dart
- `api/admin/customer-segments`  — membership_tier_repository.dart
- `api/admin/customer-segments/{segment}`  — membership_tier_repository.dart
- `api/admin/customer-segments/{segment}/members`  — segment_member_repository.dart
- `api/admin/customer-segments/{segment}/members/{customer}`  — segment_member_repository.dart
- `api/admin/customer-segments/{segment}/tier`  — membership_tier_repository.dart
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
- `api/admin/deletetaxmethod`  — tax_rate_repository.dart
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
- `api/admin/getCitiesByState`  — geo_repository.dart
- `api/admin/getCurrenciesApi`  — store_settings_repository.dart
- `api/admin/getCurrentLanguageAndCurrency`  — store_settings_repository.dart
- `api/admin/getStatesByCountry`  — customer_repository.dart, geo_repository.dart
- `api/admin/getStoreInfo`  — store_settings_repository.dart
- `api/admin/getemailsetting`  — setting_repository.dart
- `api/admin/getloyalitysetting`  — loyalty_repository.dart
- `api/admin/help-topics`  — support_repository.dart
- `api/admin/indexAllPlan`  — plan_repository.dart
- `api/admin/inventory`  — inventory_repository.dart
- `api/admin/inventory-history`  — stock_history_repository.dart
- `api/admin/loyalitysetting`  — loyalty_repository.dart
- `api/admin/loyalty-programme`  — loyalty_programme_repository.dart
- `api/admin/marketing-campaigns`  — campaign_repository.dart
- `api/admin/merchant-analytics`  — merchant_analytics_repository.dart
- `api/admin/merchant-release-notes`  — release_notes_repository.dart
- `api/admin/my-features`  — feature_availability_repository.dart
- `api/admin/notification`  — notification_controller.dart
- `api/admin/notification/mark-all-as-read`  — notification_repository.dart
- `api/admin/notification/mark-as-read`  — notification_repository.dart
- `api/admin/order-exchange`  — order_repository.dart
- `api/admin/order-exchanges`  — order_repository.dart
- `api/admin/order-follow-up`  — order_follow_up_repository.dart
- `api/admin/order-return-inspection`  — order_repository.dart
- `api/admin/order-returns`  — order_repository.dart
- `api/admin/order-status-report`  — order_repository.dart
- `api/admin/orderlist`  — order_repository.dart
- `api/admin/orders/cod-collection`  — order_repository.dart
- `api/admin/orders/fulfilment-stage`  — order_repository.dart
- `api/admin/orders/notes/create`  — order_repository.dart
- `api/admin/orders/notes/delete`  — order_repository.dart
- `api/admin/orders/notes/update`  — order_repository.dart
- `api/admin/orders/pick-list`  — order_pick_list_repository.dart
- `api/admin/orders/shipment`  — order_repository.dart
- `api/admin/orders/shipment-state`  — order_repository.dart
- `api/admin/orders/update-status`  — order_repository.dart
- `api/admin/price-lists`  — price_list_repository.dart
- `api/admin/price-lists/{priceList}`  — price_list_repository.dart
- `api/admin/product-price-explanation`  — price_explanation_repository.dart
- `api/admin/productbrandlist`  — product_repository.dart
- `api/admin/productlabellist`  — product_repository.dart
- `api/admin/productlist`  — product_repository.dart
- `api/admin/recovery-queue`  — recovery_repository.dart
- `api/admin/referral-programme`  — referral_programme_repository.dart
- `api/admin/return-policy`  — return_policy_repository.dart
- `api/admin/reviewlist`  — review_repository.dart
- `api/admin/reviewstatus`  — review_repository.dart
- `api/admin/sales-channels`  — sales_channel_repository.dart
- `api/admin/searchCustomerByName`  — customer_repository.dart
- `api/admin/searchProductsByName`  — product_repository.dart
- `api/admin/searchdata`  — search_repository.dart
- `api/admin/searchproduct`  — product_repository.dart
- `api/admin/shipping-zones`  — shipping_zone_repository.dart
- `api/admin/shippinglist`  — shipping_repository.dart
- `api/admin/staticsdata`  — statistics_repository.dart
- `api/admin/stock-holds`  — stock_hold_repository.dart
- `api/admin/stock-holds/{hold}/release`  — stock_hold_repository.dart
- `api/admin/stocktake`  — stocktake_repository.dart
- `api/admin/stocktake/adjust`  — stocktake_repository.dart
- `api/admin/stocktake/count`  — stocktake_repository.dart
- `api/admin/store-markets`  — store_market_repository.dart
- `api/admin/store-roles`  — store_role_repository.dart
- `api/admin/store-staff`  — staff_repository.dart
- `api/admin/store/fcm-token`  — fcm_token_service.dart
- `api/admin/subscription-invoice`  — subscription_invoice_repository.dart
- `api/admin/subscription-invoices`  — subscription_invoice_repository.dart
- `api/admin/tax-rates`  — tax_rate_repository.dart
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
- `api/admin/updatetaxmethod`  — tax_rate_repository.dart
- `api/admin/view-used-coupon`  — coupon_repository.dart
- `api/admin/vieworder`  — order_repository.dart
- `api/admin/viewproduct`  — product_repository.dart
- `api/admin/wallet/add-balance`  — wallet_repository.dart
- `api/admin/wallet/deduct-balance`  — wallet_repository.dart
- `api/admin/wallet/transactions`  — wallet_repository.dart
- `api/admin/warehouses`  — warehouse_repository.dart
- `api/admin/warehouses/stock`  — warehouse_repository.dart
- `api/admin/warehouses/stock/{product}`  — warehouse_repository.dart
- `api/admin/warehouses/transfer/{product}`  — warehouse_repository.dart
- `api/admin/warehouses/{warehouse}`  — warehouse_repository.dart

## External pub packages referenced (names only)

Import counts across first-party files; versions are in `pubspec.lock` and are not reproduced here. These are **not** emitted as graph nodes (graph is first-party only).

| Package | Import sites |
|---|---:|
| `get` | 240 |
| `flutter` | 188 |
| `flutter_screenutil` | 83 |
| `cached_network_image` | 7 |
| `flutter_svg` | 5 |
| `http` | 5 |
| `intl` | 5 |
| `file_picker` | 3 |
| `flutter_html` | 3 |
| `pdf` | 3 |
| `url_launcher` | 3 |
| `dotted_border` | 2 |
| `firebase_messaging` | 2 |
| `image_picker` | 2 |
| `lottie` | 2 |
| `device_info_plus` | 1 |
| `device_preview` | 1 |
| `firebase_core` | 1 |
| `firebase_crashlytics` | 1 |
| `flutter_dotenv` | 1 |
| `flutter_local_notifications` | 1 |
| `flutter_localizations` | 1 |
| `flutter_rating_bar` | 1 |
| `flutter_slidable` | 1 |
| `get_storage` | 1 |
| `html` | 1 |
| `liquid_pull_to_refresh` | 1 |
| `logger` | 1 |
| `open_file` | 1 |
| `printing` | 1 |
| `qr_flutter` | 1 |
| `share_plus` | 1 |
| `stylish_bottom_bar` | 1 |
| `syncfusion_flutter_charts` | 1 |
| `visibility_detector` | 1 |

## Sanitization

- All paths are repo-relative; no absolute machine path is read into or emitted by any artifact.
- No credential, key, access token, password value, shared secret or private key is read into or emitted by any artifact.
- No API base URL, network host or URL scheme appears in `graph.json` or `graph.html`; only the architectural `api/admin/<path>` fragments are listed.
- `android/`, `ios/`, `build/`, `.dart_tool/`, signing material, service-account JSON, provisioning plists, keystores and any customer data are never read: the walk is scoped to `lib/`.

## Scan result

The generator runs this scan itself over the bytes it is about to write and **aborts instead of writing** on any hit, so this section is a measurement and not a promise:

- `graph.json`: **zero** URL schemes, **zero** hosts, **zero** absolute paths, **zero** private-key banners, **zero** credential assignments.
- `graph.html`: **zero** URL schemes, **zero** hosts, **zero** absolute paths, **zero** private-key banners, **zero** credential assignments.

The only matches for the words *password* / *token* in `graph.json` / `graph.html` are architectural identifiers — endpoint paths such as `api/admin/updatepassword` and `api/admin/store/fcm-token`, the `API` field names that carry them, and `core/services/fcm_token_service.dart`. These are structure, not secrets.

## Viewer

`graph.html` is a fully self-contained offline viewer (no external URL, CDN or font): force-directed canvas layout with pan, zoom, node drag, kind filtering, edge-type toggling, text search and a details panel. The graph data is embedded inline as JSON. It opens with networking fully disabled. The viewer shell is committed at `tool/graph/viewer_template.html`; the generator injects the data into it, so the viewer itself is reviewed as source rather than regenerated as output.

