// P2-07-14 / WS K16 — loading, empty and error states, as a census rather than a sweep.
// =================================================================================================
//
// THE ACCEPTANCE IS "each screen has all three and none of them is a blank page", and taken
// literally that is wrong for most of this app. An EMPTY state is meaningless on a form: "Add
// product" cannot be empty, and putting an inbox icon reading "nothing here yet" above a form
// would be worse than the gap it closed. So the screens are classified, and each kind is held to
// what it can actually have:
//
//   collection  a list or dashboard of records  -> loading + empty + error
//   form        a form or a single record       -> loading + SOME failure feedback
//   staticPage  no network at all               -> none required
//
// AND "SOME FAILURE FEEDBACK" IS NOT A WEAKENING — it is the acceptance read properly, after a
// measurement corrected the first version of this file. That version demanded `ErrorState` on
// forms too and named twelve screens as gaps. They are not: a form is ALWAYS ON SCREEN, so it is
// never the blank page the acceptance is about, and these screens already report failure through
// the app's snackbar helper — measured on the controllers today, `profile_controller` calls it ten
// times and `add_review_controller` nine. Replacing that with a full-screen `ErrorState` would
// throw away the merchant's typed input to show an error, which is worse than the gap it closed.
//
// THIS SENTENCE USED TO CITE `shipping_controller` AS THE SECOND EXAMPLE, at "seven" calls — which
// was wrong twice over. The count is NINE, and more to the point `shipping_screen` is not a form:
// it is a paginated list and it is classified as a collection below. The toast was the only thing
// reporting a failed list load there, and a toast gone in three seconds is not a state — which is
// the defect the reclassification records. Numbers in a comment go stale; these were re-measured.
//
// A collection is the opposite case and keeps the strict rule: with nothing to render it IS a
// blank page, which is exactly when a merchant needs to be told whether their catalogue is empty
// or the request failed.
//
// THE CLASSIFICATION IS EXHAUSTIVE AND THAT IS THE RATCHET. Every `.dart` file under
// `lib/view/screen` must appear exactly once below, so a NEW screen fails this test until someone
// classifies it — which is the moment to decide which states it owes. A census that silently
// skipped unknown files would go stale the first time a screen was added.
//
// AND IT USED TO SAY `*_screen.dart` THERE, WHICH IS HOW IT WENT STALE WITHOUT GOING WRONG. The
// subject set was exhaustive in both directions — nothing unclassified, nothing stale — but it
// RECOGNISED a screen by its FILENAME, and fifteen files in the one directory it reads are not
// named that way. FIVE of them build a `Scaffold` of their own, so they are full pages a merchant
// navigates to, and the rule below had never been applied to any of them:
// `customers/customers_details.dart` (a paginated list of a customer's orders),
// `auth/login_widget.dart`, `dashboard_manager/dashboard_manager.dart`,
// `setting_screen/app_settings.dart` and `order_screen/invoice_pdf_view.dart`. Nothing else
// asserted state ownership for them either — the capture tests mount them, which is a different
// claim. So the set is now every `.dart` file with no name test at all, and `fragment` carries the
// ten that render inside another surface, cross-checked against the source so that parking a real
// page there fails instead of passing.
//
// That is the two-axis trap from CLAUDE.md arriving in a census whose SAFE SET was already right:
// a correct both-directions pin over a subject set that a RECOGNISER had already narrowed. It is
// the same shape as the forced-logout census hole — three files excluding `lib/network/network.dart`
// by name — and it is worth looking for anywhere a test decides what its subject is before it
// decides whether the subject passes.
//
// WHAT IS MEASURED IS THE SOURCE, not a rendered frame, and the limit is stated rather than
// implied: this asserts that a screen WIRES the shared widgets, not that the widget appears under
// the right conditions at runtime. That limit was measured, not assumed — wrapping a screen's
// error branch in `if (false)` leaves `ErrorState(` in the file and this census still passes,
// while deleting the call fails it. So the census catches a screen that never wired a state and
// cannot catch one whose condition is wrong; the latter needs a widget test driving the
// controller, which is the next increment on this row. Driving every surface through real failure
// and empty responses needs a device or an emulator, and this container has neither (the same B4
// constraint recorded against P2-07-5).
//
// THE BREAKDOWN THAT USED TO SIT HERE IS GONE RATHER THAN UPDATED, AND DELETING IT IS THE RULE
// THIS PARAGRAPH ITSELF RECORDED ARRIVING AT ITS OWN TEXT. It read "38 ... 19 collections, 13
// forms and 6 static pages" until 2026-12-13, was re-measured to "36 ... 20 collections, 10 forms
// and 6 static pages" that day -- and WAS STALE AGAIN BY 2026-12-16, against an asserted 40 and a
// real 24/10/6, because four surfaces had been classified in between and no reader compares a
// comment to a map. Twice in three days, in the one paragraph warning that it happens. So the
// count lives in the assertion below, which is the only copy anything enforces; read it there.
// The population is `kScreenKinds` and nothing else restates it. The widget tests that do drive behaviour live beside this file; the census is
// what stops a screen being added with no states at all.
//
// The shared widgets already exist — `EmptyState` and `ErrorState` in
// `lib/view/widget/error_empty_state.dart`, the latter taking an `onRetry` — and eleven screens
// already use all three. This row is adoption, not invention.

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

import '../support/source_tree.dart';

enum ScreenKind { collection, form, staticPage, fragment, dead }

/// Every screen under `lib/view/screen`, classified. Keyed by path relative to that directory.
const Map<String, ScreenKind> kScreenKinds = {
  // ---- collections: a list or a dashboard of records ----
  'category_screen/category_screen.dart': ScreenKind.collection,
  'coupon_screen/coupon_screen.dart': ScreenKind.collection,
  'customers/customer_screen.dart': ScreenKind.collection,
  'delivery_boys/delivery_boy_screen.dart': ScreenKind.collection,
  'home_screen/home_screen.dart': ScreenKind.collection,
  'home_screen/tax_screen.dart': ScreenKind.collection,

  // MOVED OUT OF THE FORMS BLOCK. It was never a form: it has a ScrollController, an
  // infinite-scroll listener, Slidable rows and a paginated model, and the `form` entry was what
  // let it ship with none of the three states — the form rule is satisfied by any toast anywhere
  // in the controller, and `shipping_controller` has nine. Reclassifying it is what makes this
  // census name the gap instead of excusing it.
  'home_screen/shipping_screen.dart': ScreenKind.collection,
  // SUPPORT-002. A collection, and it owes all three states for a reason worth
  // stating: an empty announcement list is the NORMAL case on most days, and a
  // failed fetch leaves it empty too -- so a screen whose whole job is to carry
  // maintenance notices would otherwise tell a merchant whose network dropped
  // that the platform has announced nothing.
  'announcement_screen/announcement_screen.dart': ScreenKind.collection,
  'notification_screen/notification_screen.dart': ScreenKind.collection,
  // `GAP-1045` / `J46` and `J47` (2026-12-16) -- the other two thirds of the parity row the
  // announcement entry above closed first. Both are collections, and both owe all three states
  // for the same reason that entry gives: a list that is normally empty, fetched over a network
  // that can fail, where "nothing to show" and "the request failed" are the two readings a
  // merchant has to be able to tell apart.
  //
  // THE EMPTY CASE IS THE ORDINARY ONE ON BOTH, which is what makes the error state load-bearing
  // rather than decorative. A platform that has published no release note yet answers
  // `release_notes: []` on a perfectly good request, and a merchant whose account carries none of
  // the disclosed features answers `features: []` the same way -- so on both screens a dropped
  // connection renders exactly what success renders, and only a separate error state tells the
  // two apart.
  //
  // Neither screen writes anything and neither takes a parameter: each is a single GET of a
  // server-rendered list, which is why there is no form beside them and no fourth state.
  'release_notes_screen/release_notes_screen.dart': ScreenKind.collection,
  'my_features_screen/my_features_screen.dart': ScreenKind.collection,
  'order_screen/order_screen.dart': ScreenKind.collection,
  'plans/my_plan_screen.dart': ScreenKind.collection,

  // `SAAS-001`'s subscription invoices (2026-12-17). A collection: the account's issued plan-payment
  // invoices, newest first, with loading + empty + error; tapping a row opens it in full. Its
  // admin-API read doors are the web billing screen's twin.
  'plans/subscription_invoices_screen.dart': ScreenKind.collection,
  'product_screen/products_screen.dart': ScreenKind.collection,
  'setting_screen/payment_setting_screen/payment_setting_screen.dart': ScreenKind.collection,
  'statistics_screen/statistics_screen.dart': ScreenKind.collection,
  'wallet/wallet_screen.dart': ScreenKind.collection,
  // `INV-002`'s reserved-stock ledger (2026-12-13). A collection: two lists of records, and with
  // nothing in either it IS the blank page this census is about -- which is exactly what the
  // PREMISE case caught. The screen had wired loading and error through the shared widgets and
  // answered the empty case with a one-line note of its own, so a screen reader was never told the
  // list had been replaced. It now renders `EmptyState` when the whole ledger is empty and keeps
  // the note only for a section with content below it.
  'stock_screen/stock_hold_screen.dart': ScreenKind.collection,
  // `INV-001` / `INV-002` — the warehouse screen, read only. A collection: it
  // lists warehouses and then a paginated breakdown, and it owns all three
  // states. The third is worth naming because it has a FOURTH of its own: the
  // dimension may not be installed on this server at all, which is neither an
  // error nor an empty list, and the screen says so in the installation's own
  // sentence rather than offering a retry that cannot succeed.
  'stock_screen/warehouse_screen.dart': ScreenKind.collection,
  // `INV-003` — the stocktake screen (2026-12-15), the first surface in this app that can CHANGE a
  // stock figure. A collection: the catalogue, paginated, each line carrying what is recorded, what
  // is free and what is held, with the two write forms reached from the rows.
  //
  // IT OWES ALL THREE STATES AND IT OWES A FOURTH AND A FIFTH, which is why it is worth naming here
  // rather than filed beside its two siblings. The third is the empty catalogue. The fourth is
  // `may_write: false` — a perfectly successful read by a principal holding `Manage Products` and
  // not `Edit Products` — where the figures are shown and the forms withheld, and the screen SAYS
  // which, because a merchant who cannot see why an action is missing concludes the app is broken.
  // The fifth is `record_installed: false`: `stock_corrections` is absent on that installation, the
  // counts still apply, and withholding the form over a missing audit table would be withholding a
  // working feature. None of the three extra states is an error and none is an empty list.
  'stock_screen/stocktake_screen.dart': ScreenKind.collection,
  // `INV-009` — the stock-levels catalogue (2026-12-18), the admin-app twin of the merchant web
  // panel's stock-levels screen. A collection, and READ ONLY: it lists the store's products and
  // variants, each with the server's nine figures, and writes no stock column (stocktakes and
  // holds are the two siblings above). It owns all three states — the catalogue, a readable empty
  // store, and an error-with-retry on an unreadable or refused read — and the empty state means a
  // real empty store, distinct from the error the refusal sentence lands in.
  'stock_screen/inventory_screen.dart': ScreenKind.collection,

  // `INV-003` — one product's stock-movement history (2026-12-18), the admin-app twin of the web
  // `InventoryController::history` screen, reached from a stock-levels product card. A collection: a
  // time-ordered list of movements and corrections, and with nothing recorded it IS the blank page
  // this census is about. It owns all three states, and the EMPTY state is two distinct sentences by
  // design -- "nothing recorded yet" when the record tables exist, "no record is kept" when they do
  // not (`records_available`) -- while the error-with-retry lands the refusal/read-failure sentence,
  // so a merchant never reads a failed fetch as a product that never moved. READ ONLY; no money.
  'stock_screen/stock_history_screen.dart': ScreenKind.collection,

  // `ORD-009`'s "needs follow-up" centre (2026-12-18). A collection: every order waiting on the
  // merchant, grouped by the REASON each one is. With nothing waiting it IS the blank page this
  // census is about, and it owes all three states for the reason the rest do -- a merchant told
  // "nothing needs following up" when the request FAILED stops checking, so the error-with-retry
  // lands the refusal/read-failure sentence while the empty state is the honest "nothing waiting".
  // READ ONLY; no money travels (a reason is a fact about the order's status columns).
  'order_screen/order_follow_up_screen.dart': ScreenKind.collection,

  // `CHAN-001`'s sales channels (2026-12-18). A collection: every channel the store registered,
  // whether each is in step or failing, and the orders imported. It owes all three states, and the
  // empty state carries TWO sentences for two different facts -- the read succeeded but no channel
  // is connected (`available` true) vs the channel tables are not installed on this store
  // (`available` false) -- which is why a collection and not a form. Its admin-API read door
  // `sales-channels` is the web `MerchantChannelController::index` screen's READ twin onto the SAME
  // channel services through `MerchantChannelAccess`; reached from the Settings hub on the
  // `Manage Products` name, it sends no store id, writes nothing (every channel write stays on the
  // web panel behind `OperatorCatalogueWrite`), and carries NO money.
  'order_screen/sales_channel_screen.dart': ScreenKind.collection,

  // `MKT-005`/`GAP-191`'s membership tiers (2026-12-13). A collection: the store's customer
  // segments, each with what its tier shows a shopper. With no segments it IS the blank page this
  // census is about -- and the three states mean three different things here, which is why it owes
  // all three: a merchant told "no customer segments yet" when the request failed will create a
  // duplicate of one they already have, and `Manage Customer` withheld is a refusal carrying the
  // server's own sentence rather than a fault. The detail is a SHEET
  // (`lib/view/widget/membership_tier_sheet.dart`), not a second surface, so it is not here.
  'marketing_screen/membership_tier_screen.dart': ScreenKind.collection,

  // `MKT-007`'s recovery queue (2026-12-17). A collection: the store's held recovery candidates,
  // newest first, with loading + empty + error. It also carries a banner stating nothing is sent.
  'marketing_screen/recovery_queue_screen.dart': ScreenKind.collection,

  // `ORD-008`'s warehouse wave (2026-12-13). A collection: the SKU walk for a batch of orders.
  // FOUR states rather than three, and the fourth is the one no census can see -- the wave came
  // back and the server DROPPED some of the ids the merchant asked for, so the screen looks
  // correct and is short. That is a banner above the walk rather than a state, and it is driven by
  // `test/ui/order_pick_list_screen_test.dart`; the three this census holds it to are the request
  // failing, every id being dropped (the refusal), and real orders with nothing pickable in them.
  'order_screen/order_pick_list_screen.dart': ScreenKind.collection,

  // `RET-002`'s return-inspection worklist (2026-12-17). A collection: every returned line of the
  // store across orders, paginated, each line carrying its recorded condition. With nothing waiting
  // it IS the blank page this census is about, so it owes all three states, and the three mean
  // different things here: "no returns to inspect" (empty) is calm news, a failed read is an error
  // the merchant retries, and the inspection records simply not being installed on this server is
  // neither -- it renders `EmptyState` with the installation's own sentence rather than an error
  // offering a retry that cannot succeed. The screen also WRITES (the per-line verdict control), so
  // its failure is reported through the controller's `commonToast`; the write does not change its
  // kind -- the surface is still a list of returned lines.
  'order_screen/order_returns_screen.dart': ScreenKind.collection,

  // ANA-002. The order-status count report: a dashboard of records (counts by status). It has a
  // loading spinner, a readable-but-empty state (no orders in the window) and an error-with-retry on
  // an unreadable read -- the strict collection triad.
  'order_screen/order_status_report_screen.dart': ScreenKind.collection,

  // `ANA-003` custom report definitions (2026-12-19). A collection: with no saved reports it IS a
  // blank page, so it owes the strict triad -- a shimmer while loading, an empty state that still
  // offers the build control, and an error-with-retry on an unreadable read. The build sheet in the
  // same file is a form, but the FILE is a collection and the census keys on the file.
  'order_screen/custom_report_screen.dart': ScreenKind.collection,

  // `STAFF-001` the merchant's team roster (2026-12-19). A collection: a shimmer while loading, a
  // readable "no colleagues yet" empty state, and an error-with-retry on an unreadable/refused read.
  'setting_screen/store_staff_screen.dart': ScreenKind.collection,

  // `ROLE-001` the tenant's roles & permissions (2026-12-19). A collection, same triad as the team
  // roster: shimmer while loading, a readable "no roles yet" empty state, error-with-retry.
  'setting_screen/store_roles_screen.dart': ScreenKind.collection,

  'coupon_screen/coupon_detail_screen.dart': ScreenKind.collection,

  // PRICE-006(b). The price-explanation screen: a data-backed read of one product's price
  // breakdown. A loading spinner, a readable-but-unpriced empty state (the engine could not price
  // the line) and an error-with-retry on an unreadable/refused read -- the strict collection triad.
  'product_screen/price_explanation_screen.dart': ScreenKind.collection,
  'product_screen/backorder_policy_screen.dart': ScreenKind.collection,
  'product_screen/price_list_screen.dart': ScreenKind.collection,
  // PRICE-002(c). The store-markets screen: a collection of the store's markets — loading, a
  // readable empty state (the store has no markets) and an error-with-retry on an
  // unreadable/refused read.
  'product_screen/store_market_screen.dart': ScreenKind.collection,
  // SHIP-ZONES(a). The shipping-zones screen: a collection of the store's shipping zones — loading,
  // a readable empty state (no zones configured) and an error-with-retry on an unreadable/refused
  // read. Read only and NO money: a zone is a name, a region and a list of method NAMES.
  'product_screen/shipping_zone_screen.dart': ScreenKind.collection,

  'order_screen/order_detail_screen.dart': ScreenKind.collection,

  'setting_screen/store_info_screen.dart': ScreenKind.collection,

  // The three above were first classified as forms and the census refused them: each already
  // renders `EmptyState`, because each shows a LIST inside a record — a coupon's usages, an
  // order's line items, a store's configured entries. The test caught the misclassification
  // rather than my reading of the file names.

  // ---- forms and single records: loading + error, but nothing to be "empty" of ----
  'order_screen/create_order_screen.dart': ScreenKind.form,
  // `RET-003`/`RET-004`'s exchange recorder. A form, not a collection: it reads one order's lines
  // to pick the returned item and a replacement, quotes a price and SUBMITS -- the list of lines is
  // the input to a write, not the subject of the screen. It reports failure through `commonToast`
  // (`exchange_choose_a_line`, `exchange_quote_a_price`, the server's own refusal sentence) and has
  // no empty state, which is correct for a form. It arrived unclassified on `ca41dbc` and this
  // PREMISE is what named it.
  'order_screen/order_exchange_screen.dart': ScreenKind.form,
  // MKT-005(a). The first-party loyalty-programme screen: a single record, not a list -- the
  // merchant's rules and a performance summary rendered unconditionally, with a status banner that
  // states (off/active/vendored/unavailable) in words. It owns a loading state and an
  // error-with-retry on an unreadable/refused read; it has no empty state and nothing to be empty
  // of, which is correct for a form. Read only; the only money (the point value and the outstanding
  // balance's value) travels as a string. First classified as a collection, which the census
  // refused for want of an empty state -- it has no list inside the record to be empty of.
  'marketing_screen/loyalty_programme_screen.dart': ScreenKind.form,
  // MKT-005(a). The first-party referral-programme screen, the sibling of the loyalty one: a single
  // record, not a list -- the rule (percentage + payout threshold) and a performance summary rendered
  // unconditionally, with a status banner stating off/active/unavailable in words. It owns a loading
  // state and an error-with-retry on an unreadable/refused read; it has no empty state and nothing to
  // be empty of, which is correct for a form. Read only; the rule lives in the vendored
  // affiliate_settings and the two money figures (payout threshold, total granted) travel as strings.
  'marketing_screen/referral_programme_screen.dart': ScreenKind.form,
  // AB-04 (Phase 07 App Builder). The merchant App Studio workspace: a single record, not a list --
  // the store's one app project, rendered either as a pre-creation intro with a create action or as
  // the created project with a configuration editor. It owns a loading state and an
  // error-with-retry on an unreadable/refused read; it has no empty state and nothing to be empty of
  // (a store has exactly zero or one project, and "zero" is the intro, not an empty list), which is
  // correct for a form. Read + create + save-draft; NO money, and -- deliberately -- NO export or
  // download (that surface is owner-gated and absent), so the screen states that in words.
  'app_studio_screen/app_studio_screen.dart': ScreenKind.form,
  // MKT-004. The static-segment members screen: a COLLECTION -- loading, a readable empty state ("no
  // customers in this segment yet"), and an error-with-retry on an unreadable/refused read. Reached
  // from the membership-tier screen's per-card menu for a static segment; it lists members (id+name),
  // adds one through the shared customer picker and removes one. Its admin-API doors
  // (`customer-segments/{id}/members` GET/POST, `.../{customer}` DELETE) carry no money and no e-mail.
  'marketing_screen/segment_members_screen.dart': ScreenKind.collection,
  // MKT-camp. The marketing-campaigns list: a COLLECTION -- loading, an empty state (which says
  // either "no campaigns yet" or "not available on this store" by the server's `available` flag),
  // and an error-with-retry on an unreadable/refused read. Reached from the Settings hub on
  // `Manage Campaigns`; READ ONLY (sending stays on the web), NO message body, NO money.
  'marketing_screen/campaign_screen.dart': ScreenKind.collection,
  // RET-02. The return-policy screen: a single record, not a list -- the configured window, the
  // basis and the statutory carve-out, rendered unconditionally, with an edit form that posts the
  // window. It owns a loading state and an error-with-retry on an unreadable/refused read; it has no
  // empty state and nothing to be empty of (a window of 0 is a legitimate value, not "empty"), which
  // is correct for a form. The write (`POST api/admin/return-policy`) mirrors the web Refund-tab
  // panel's own gate and `integer|min:0|max:365` validator; a refusal flashes the server's sentence.
  'order_screen/return_policy_screen.dart': ScreenKind.form,

  // `ANA-SUMMARY`'s merchant analytics headline (2026-12-18). A single record, not a list: the five
  // operational KPIs always exist as tiles (a figure with no value shows a dash), so there is nothing
  // to be empty OF — a form, not a collection. It owes loading and an error-with-retry on an
  // unreadable/refused read. Its admin-API read door `merchant-analytics` is the web `/analytics`
  // dashboard's READ twin onto the SAME `MerchantAnalyticsFigures::forStore` reader; reached from the
  // Settings hub on the `Manage Reports` name, it sends no store id, writes nothing, and carries NO
  // money (the payments/profit tiles stay on the web dashboard).
  'order_screen/merchant_analytics_screen.dart': ScreenKind.form,
  'order_screen/tax_rate_screen.dart': ScreenKind.collection,
  'product_screen/add_new_product_screen.dart': ScreenKind.form,
  'product_screen/add_rating_screen.dart': ScreenKind.form,
  'product_screen/product_detail_screen.dart': ScreenKind.form,
  'profile_screen/profile_screen.dart': ScreenKind.form,
  'setting_screen/email_setting_screen.dart': ScreenKind.form,
  'setting_screen/language_screen.dart': ScreenKind.form,
  'setting_screen/loyality_setting_screen.dart': ScreenKind.form,



  'setting_screen/store_setting_screen.dart': ScreenKind.form,

  // ---- static: no network, so no state to show ----
  'onboarding_screen/onboarding_screen.dart': ScreenKind.staticPage,
  'setting_screen/setting_screen.dart': ScreenKind.staticPage,
  'welcome_screen.dart': ScreenKind.staticPage,

  // =============================================================================================
  // THE FIFTEEN THE FILENAME RECOGNISER COULD NOT SEE. Everything above is named
  // `*_screen.dart`; these are not, and until this change the premise test's subject set was
  // `.where((p) => p.endsWith('_screen.dart'))`, so none of them had to be classified and none
  // was. FIVE of them carry a `Scaffold(` of their own -- they are full pages a merchant
  // navigates to -- and the state-ownership rule had never been applied to one of them.
  // =============================================================================================

  // A paginated list of a customer's orders, with an infinite-scroll listener and a page model.
  // It is the same shape as `customer_screen` and it already owns all three states; what was
  // missing was anything that would notice if it stopped.
  'customers/customers_details.dart': ScreenKind.collection,

  // The login form. Its failure feedback is `auth_controller.dart`'s error toasts
  // (`commonToast(type: AppSnackBarType.error, ...)` at four sites), which is what
  // `login_refusal_message_test.dart` drives.
  'auth/login_widget.dart': ScreenKind.form,

  // The five-tab shell. A `TabController` and an `ever()` on the index; no request of its own,
  // so there is no state for it to show -- the tabs it hosts are classified above.
  'dashboard_manager/dashboard_manager.dart': ScreenKind.staticPage,

  // Navigation rows plus the theme and language toggles. Measured rather than assumed: it
  // `Get.put`s `StoreSettingController` and then reads NOTHING off it -- no
  // `storeSettingController.` appears anywhere in the file -- so nothing on it is data-backed.
  'setting_screen/app_settings.dart': ScreenKind.staticPage,

  // The invoice preview. Its PDF is built from `widget.orderDetailData`, already in memory, and
  // its only await is `Printing.info()` -- a platform channel, not a request. Its
  // `CircularProgressIndicator` is `PdfPreview`'s own rasteriser, not a fetch.
  'order_screen/invoice_pdf_view.dart': ScreenKind.staticPage,

  // ---- dead: 100% commented out, so there is no screen here at all ----
  //
  // THE SET IS NOW EMPTY, AND THE KIND STAYS. `P06-07` carried three screens here and their three
  // controllers -- *"All six files are 100% commented out, 815 lines, 0 live. Reviving them
  // exposes financial configuration"* -- and they were classified `dead` because they had
  // PASSED THE FORM RULE ON THEIR COMMENTS: reading raw source credited all three with a loading
  // state and with failure feedback from code that does not run.
  //
  // OWNER DECISION `J50` / `I11` answered that row on 2026-12-02: *"Payment gateway credential
  // configuration remains web-only. Do not revive sensitive Flutter gateway editors under the
  // current authentication model. Remove demonstrably dead commented files only after verifying
  // zero live references."* All six were removed in that change, after a repository-wide search
  // for every import, class name, route name and fixture reference found none live.
  //
  // THE KIND IS KEPT ON PURPOSE, because it is now a two-way ratchet with nothing parked in it:
  // the count below must be ZERO, so a new entry here fails; and `kind != dead && isDead` below
  // fails if a 100%-commented screen arrives classified as anything else. Either way a file that
  // runs no code cannot sit in `lib/view/screen` reading as a promise. The CAPABILITY half of the
  // ruling -- that no gateway credential editor comes back under any name -- is asserted by
  // `test/security/flutter_gateway_credential_surface_test.dart`, which replaced the guard these
  // three entries used to provide.

  // ---- fragments: no Scaffold of their own, so they cannot BE the blank page ----
  //
  // Each of these renders inside one of the surfaces above, or inside a modal sheet raised from
  // one. They are not exempt from having states -- the editors show their own progress, and
  // `bottom_sheet_editors_capture_test.dart` mounts four of them -- but the acceptance this file
  // enforces is about a PAGE that comes up blank, and a fragment has a page around it. The
  // classification is cross-checked against the source below, so a surface cannot be parked here
  // to quiet the premise.
  'coupon_screen/new_coupon_bottomsheet.dart': ScreenKind.fragment,
  'customers/customer_bottom_sheet.dart': ScreenKind.fragment,
  'delivery_boys/delivery_boy_bottom_sheet.dart': ScreenKind.fragment,
  'home_screen/add_category_bottomsheet.dart': ScreenKind.fragment,
  'home_screen/add_shipping_bottomsheet.dart': ScreenKind.fragment,
  'home_screen/add_tax_bottomsheet.dart': ScreenKind.fragment,
  'home_screen/home_screen_widget.dart': ScreenKind.fragment,
  'order_screen/invoice.dart': ScreenKind.fragment,
  'product_screen/product_widget.dart': ScreenKind.fragment,
  'statistics_screen/statistics_screen_widget.dart': ScreenKind.fragment,
};

const String _screenDir = 'lib/view/screen';

List<String> _screensOnDisk() {
  final dir = Directory(_screenDir);
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .map((f) => f.path.replaceFirst('$_screenDir/', ''))
      .where((p) => p.endsWith('.dart'))
      .toList()
    ..sort();
}

/// The screen's source WITH COMMENTS AND STRING LITERALS BLANKED OUT.
///
/// THIS WAS RAW SOURCE UNTIL 2026-12-02 AND THREE SCREENS PASSED ON THEIR COMMENTS. The three
/// gateway editors under `payment_setting_screen/` were 100% commented out -- 480 lines between
/// them and not one live statement, which `P06-07` recorded as the reason reviving them was a
/// product decision. Reading raw source credited all three with a loading state and with failure
/// feedback **from the commented-out code**, so "every form screen reports failure somehow"
/// passed for three files that contain no code. Measured at the time: those three were the ONLY
/// files in `lib/view/screen` whose verdict moves when comments are stripped.
///
/// **THE THREE ARE GONE** -- owner decision `J50`/`I11` answered `P06-07` *no* and they were
/// deleted. The stripping stays, and is not a precaution either: it is what makes the `dead`
/// count below enforceable at zero, because a new 100%-commented screen is only visible as such
/// once its comments are blanked.
String _read(String relative) =>
    codeOnly(File('$_screenDir/$relative').readAsStringSync());

/// True when [relative] contains no statement outside a comment.
bool _isEntirelyCommentedOut(String relative) =>
    _read(relative).replaceAll(RegExp(r'\s'), '').isEmpty;

bool _hasLoading(String src) =>
    RegExp(r'CircularProgressIndicator|Shimmer|isLoading|LoadingWidget').hasMatch(src);
bool _hasEmpty(String src) => src.contains('EmptyState(');
bool _hasError(String src) => src.contains('ErrorState(');

/// A form reports failure if the screen OR the controllers it uses say something when a call
/// fails. The snackbar helper is the app's established way; `ErrorState` also counts.
bool _reportsFailure(String relative) {
  final src = _read(relative);
  if (_hasError(src) || RegExp(r'SnackBar|snakBar|snackBar|Toast').hasMatch(src)) return true;

  for (final controller in RegExp(r'(\w+Controller)').allMatches(src).map((m) => m.group(1)!)) {
    for (final f in Directory('lib/core/controller').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final csrc = f.readAsStringSync();
      final String ccode = codeOnly(csrc);
      if (!ccode.contains('class $controller')) continue;
      if (RegExp(r'SnackBar|snakBar|snackBar|showSnack|Toast').hasMatch(ccode)) return true;
    }
  }
  return false;
}

void main() {
  group('P2-07-14 — every data-backed screen owns its states', () {
    test('PREMISE: the classification covers every screen exactly once', () {
      final onDisk = _screensOnDisk().toSet();
      final classified = kScreenKinds.keys.toSet();

      expect(onDisk.difference(classified), isEmpty,
          reason: 'these screens are not classified, so nobody has decided which states they '
              'owe — classify them in kScreenKinds rather than letting the census skip them');
      expect(classified.difference(onDisk), isEmpty,
          reason: 'these classified screens no longer exist, so the census is stale');
    });

    test('PREMISE: the subject set is derived, and `fragment` is checked against the source', () {
      // THE SECOND AXIS, and the one the first version of this file got wrong. Its subject set
      // was right in both directions -- nothing unclassified, nothing stale -- but it RECOGNISED
      // a screen by its filename, `endsWith('_screen.dart')`, so fifteen files in the directory
      // it reads were never in the set to begin with. Five of them are full pages.
      //
      // So the set is now every `.dart` file under `lib/view/screen` with no name test at all,
      // and `fragment` -- the one kind that owes nothing -- is tied to a property of the SOURCE
      // rather than to whoever wrote the entry. A `Scaffold` is what makes a surface able to be
      // the blank page this census is about; a file with one cannot be a fragment, and a file
      // without one cannot be anything else. Both directions, because "park the new screen in
      // `fragment`" is the only cheap way to make this premise pass without deciding anything.
      //
      // Measured when this was written: 38 surfaces, all 38 with a `Scaffold(`, and 10
      // fragments, none with one. The `Scaffold(` property is what the loop below re-measures on
      // every run, so it needs no number here -- and the surface count that used to be repeated
      // in this sentence is gone for the reason the header now gives: it was a third copy of a
      // figure one assertion already holds, and it was stale.
      final List<String> miscast = <String>[];

      kScreenKinds.forEach((String path, ScreenKind kind) {
        final bool hasScaffold = _read(path).contains('Scaffold(');
        final bool isDead = _isEntirelyCommentedOut(path);

        // `dead` is tied to the bytes, both ways. A file with a live statement cannot hide here,
        // and a file with none cannot be held to a rule about what a merchant sees.
        if (kind == ScreenKind.dead && !isDead) {
          miscast.add('$path is classified `dead` and has live statements. If it was revived, '
              'classify it as a collection, a form or a staticPage -- which is the decision '
              'P06-07 is waiting for -- and let the rules above apply to it');
          return;
        }
        if (kind != ScreenKind.dead && isDead) {
          miscast.add('$path contains no statement outside a comment, so it is `dead`. It was '
              'classified `$kind`, and every rule below would then be satisfied by its '
              'commented-out code');
          return;
        }
        if (isDead) return;

        if (kind == ScreenKind.fragment && hasScaffold) {
          miscast.add('$path is classified `fragment` but builds its own Scaffold, so it IS a '
              'surface — classify it as a collection, a form or a staticPage and let the rules '
              'above apply to it');
        }
        if (kind != ScreenKind.fragment && !hasScaffold) {
          miscast.add('$path is classified `$kind` but builds no Scaffold, so it renders inside '
              'another surface — either it is a `fragment`, or this app has grown a second way '
              'of being a page and this check has to learn it');
        }
      });

      expect(miscast, isEmpty, reason: miscast.join('\n'));

      // And the counts, so a change to either population is announced rather than absorbed.
      int countOf(ScreenKind kind) =>
          kScreenKinds.values.where((ScreenKind k) => k == kind).length;

      expect(
        countOf(ScreenKind.collection) + countOf(ScreenKind.form) + countOf(ScreenKind.staticPage),
        // 35 -> 36 on 2026-12-13: `INV-002`'s reserved-stock ledger, classified above.
        // 36 -> 38 on 2026-12-13: `MKT-005`/`GAP-191`'s membership tiers and `ORD-008`'s warehouse
        // wave, both collections, both classified above. Two parity items that needed a NEW SERVER
        // ROUTE, which is why they arrive after the rest of the Flutter work rather than with it.
        // 38 -> 39 on 2026-12-15: `INV-001`/`INV-002`'s warehouse screen, the third parity item of
        // the same shape -- a shipped web surface with no `api/admin` door and no screen here.
        // 39 -> 40 on 2026-12-15: `INV-003`'s stocktake screen, the FOURTH of that shape and the
        // first that writes. The web panel has had `stocktake`, `stocktake/count` and
        // `stocktake/adjust` since 2026-12-06 while `api/admin` declared no stocktake route at
        // all, so a merchant could read a stock figure here and had to open a desktop browser to
        // correct it.
        // 40 -> 42 on 2026-12-16: `GAP-1045`'s release notes and feature-availability screens,
        // the fifth and sixth of that shape. THIS PREMISE IS WHAT CAUGHT THEM -- both arrived
        // unclassified in a run of the whole suite and the census named them by path, which is
        // the ratchet working as the header describes rather than a test that had to be hunted
        // for. Both are read-only, so neither is the write case the entry above records.
        // 42 -> 44 on 2026-12-17: `RET-002`'s return-inspection worklist (a collection, and the
        // SECOND write surface after the stocktake screen) and `RET-003`/`RET-004`'s exchange
        // recorder (a form). BOTH were caught by this PREMISE: the worklist was shipped in the same
        // session that classified it here, and the exchange screen had been unclassified since
        // `ca41dbc` -- a run of the whole suite named them by path, the ratchet working as the
        // header describes rather than a test hunted for.
        // 44 -> 45 on 2026-12-17: `ANA-002`'s order-status count report (a collection: loading, a
        // readable-but-empty "no orders in this window" state, and an error-with-retry on an
        // unreadable read). Its admin-API read door is the web order-status report's twin.
        // 45 -> 46 on 2026-12-17: `MKT-007`'s recovery queue (a collection: loading, a
        // readable-but-empty "nothing waiting" state, and an error-with-retry). Its admin-API read
        // door is the web recovery queue's twin; the screen carries a banner stating nothing is sent.
        // 46 -> 47 on 2026-12-17: `SAAS-001`'s subscription invoices (a collection: loading, a
        // readable-but-empty "no invoices yet" state, and an error-with-retry; a row opens the full
        // invoice in a sheet). Its admin-API read doors are the web billing screen's twin.
        // 47 -> 48 on 2026-12-18: `PRICE-006`(b)'s price-explanation screen (a collection: loading,
        // a readable-but-unpriced empty state, and an error-with-retry on an unreadable read). Its
        // admin-API read door `product-price-explanation` is the web price-preview's twin, and it is
        // the one read screen that shows the money, because a breakdown with the figures removed
        // explains nothing.
        // 48 -> 49 on 2026-12-18: `INV-006`(b)'s backorder-policy screen (a collection: loading, a
        // readable-but-empty "no products accept backorders" state, and an error-with-retry on an
        // unreadable read). Its admin-API read door `backorder-policy` is the web backorder-policy
        // screen's twin; it carries NO money (a backorder is a permission and a date, not a figure).
        // 49 -> 50 on 2026-12-18: `PRICE-002`(b)'s price-lists screen (a collection: loading, a
        // readable-but-empty "no price lists configured" state, and an error-with-retry on an
        // unreadable read). Its admin-API read door `price-lists` is the web price-list screen's twin;
        // a `unit_price` shows (a merchant must see their price) but the screen writes and re-prices
        // nothing, and it sends no store/market/segment id so the caller cannot steer the pricing.
        // 50 -> 51 on 2026-12-18: `PRICE-002`(c)'s store-markets screen (a collection: loading, a
        // readable-but-empty "no markets configured" state, and an error-with-retry on an unreadable
        // read). Its admin-API read door `store-markets` is the web markets screen's twin; it carries
        // NO money (a market is a name, a handle and two flags; the only number is a price-row count)
        // and sends no `market_id`, so the caller cannot name or steer a market.
        // 51 -> 52 on 2026-12-18: `INV-009`(a)'s stock-levels catalogue (a collection: loading, a
        // readable-but-empty "no products yet" state, and an error-with-retry on an unreadable or
        // refused read). Its admin-API read door `inventory` is the web stock-levels screen's twin
        // and shares the one figure engine the stock-holds screen reads, so the three surfaces
        // cannot disagree; it writes no stock column and sends no store id, so the caller cannot
        // name or steer a store.
        // 52 -> 53 on 2026-12-18: `SHIP-ZONES(a)`'s shipping-zones screen (a collection: loading, a
        // readable-but-empty "no zones configured" state, and an error-with-retry on an unreadable or
        // refused read). Its admin-API read door `shipping-zones` is the web zones screen's twin; it
        // carries NO money (a zone is a name, a region and a list of method names; the only figure is
        // the method count) and sends no store/zone id, so the caller cannot name or steer anything.
        // 53 -> 54 on 2026-12-18: `MKT-005(a)`'s first-party loyalty-programme screen (a form -- a
        // single record, not a list: loading and an error-with-retry on an unreadable or refused
        // read, and otherwise the rules and performance cards under a status banner stating
        // off/active/vendored/unavailable in words; no empty state, nothing to be empty of).
        // Its admin-API read door `loyalty-programme` is the web loyalty screen's twin onto the SAME
        // `LoyaltyProgramme` authority; it sends no store id and writes nothing, and the only money
        // (the point value and the outstanding balance's value) travels as a server-composed string.
        // 54 -> 55 on 2026-12-18: `INV-003`'s stock-history screen (a collection: loading, a readable
        // empty state -- two sentences, "nothing recorded yet" vs "no record kept", by the server's
        // `records_available` -- and an error-with-retry on an unreadable/refused read). Its admin-API
        // read door `inventory-history` is the web history screen's twin onto the SAME
        // `StockHistory::forProduct` reader; reached from a stock-levels product card, it sends the
        // product id in the query and no store id, writes nothing, and carries NO money.
        // 55 -> 56 on 2026-12-18: `ORD-009`'s "needs follow-up" centre (a collection: loading, a
        // readable empty "nothing needs following up" state, and an error-with-retry on an
        // unreadable/refused read). Its admin-API read door `order-follow-up` is the web follow-up
        // screen's twin onto the SAME `OrderFollowUp::reasonsFor` authority; reached from an orders
        // app-bar action, it sends no store id, writes nothing, and carries NO money (a reason is a
        // fact about the order's status columns).
        // 56 -> 57 on 2026-12-18: `RET-02`'s return-policy screen (a form -- a single record, not a
        // list: loading and an error-with-retry on an unreadable/refused read, and otherwise the
        // window, basis and statutory carve-out; no empty state, nothing to be empty of). Its
        // admin-API doors `return-policy` (GET read + POST write) are the web Refund-tab panel's twin
        // onto the SAME `ReturnWindowPolicy` authority; reached from the returns worklist's app bar,
        // it sends no store id and carries NO money (a window is a number of days and a policy). The
        // write posts only the day-count through the web twin's own gate and `0..365` validator.
        // 57 -> 58 on 2026-12-18: `CHAN-001`'s sales-channels screen (a collection: loading, an empty
        // state carrying two sentences -- no channel connected vs the channel tables not installed --
        // and an error-with-retry on an unreadable/refused read). Its admin-API read door
        // `sales-channels` is the web `MerchantChannelController::index` screen's READ twin onto the
        // SAME channel services through `MerchantChannelAccess`; reached from the Settings hub on the
        // `Manage Products` name, it sends no store id, writes nothing, and carries NO money.
        // 58 -> 59 on 2026-12-18: `ANA-SUMMARY`'s merchant-analytics screen (a form -- the five
        // operational KPI tiles always exist, nothing to be empty of: loading + error-with-retry, no
        // empty state). Its admin-API read door `merchant-analytics` is the web `/analytics`
        // dashboard's READ twin onto the SAME `MerchantAnalyticsFigures::forStore` reader; reached from
        // the Settings hub on the `Manage Reports` name, it sends no store id, writes nothing, and
        // carries NO money (the payments/profit tiles stay on the web dashboard).
        // 59 -> 60 on 2026-12-18: `TAX-RATES`'s tax-rates screen (a collection -- the store's tax
        // classes, each with its rate methods: loading + a readable-but-empty state (no class
        // configured) + error-with-retry). Its admin-API read door `tax-rates` is the web
        // `TaxController::index`+`::show` screens' READ twin onto the SAME store-scoped `taxes`/
        // `tax_methods` tables; reached from the Settings hub on the `Manage Tax` name, it sends no
        // store id, writes nothing, and carries NO money (a tax rate is a percentage, not currency).
        // 60 -> 61 on 2026-12-18: `MKT-005(a)`'s first-party referral-programme screen (a form -- the
        // rule (percentage + payout threshold) and a performance summary always rendered, nothing to
        // be empty of: loading + error-with-retry, no empty state). Its admin-API read door
        // `referral-programme` is the web referral screen's READ twin onto the SAME
        // `ReferralProgramme::summaryFor` reader; reached from the Settings hub on the `Manage
        // Referrals` name, it sends no store id, writes nothing, and carries NO money (the two money
        // figures are server-composed strings; summary only, no ledger row).
        // 61 -> 62 on 2026-12-18: `MKT-004`'s static-segment members screen (a collection: loading, a
        // readable "no customers in this segment yet" empty state, and an error-with-retry on an
        // unreadable/refused read). Reached from the membership-tier card menu for a static segment;
        // its admin-API doors `customer-segments/{id}/members` (GET/POST/DELETE) send no store id,
        // and carry NO money and NO e-mail (id + name only).
        // 62 -> 63 on 2026-12-19: `MKT-camp`'s marketing-campaigns list (a collection: loading, an
        // empty state that says "no campaigns yet" or "not available on this store" by the server's
        // `available` flag, and error-with-retry). READ ONLY (sending stays on the web); no body, no money.
        // 63 -> 64 on 2026-12-19: `ANA-003`'s custom-report definitions (a collection: loading, a
        // readable "no saved reports yet" empty state that still offers the build control, and an
        // error-with-retry on an unreadable read). A FULL JOURNEY -- list, a build sheet (a form in
        // the same file), and delete. Its admin-API doors `analytics-custom-reports` (GET/POST/DELETE)
        // are the web `analytics/reports` journey's twin onto the SAME `CustomReportDefinitions`
        // store; reached from the Settings hub on the `Manage Reports` name, it sends no store id, and
        // carries NO money or PII (a definition is metadata; the figures it produces stay on the web).
        // 64 -> 65 on 2026-12-19: `STAFF-001`'s team roster (a collection: loading, a readable "no
        // colleagues yet" empty state, and an error-with-retry on an unreadable/refused read). Its
        // admin-API read door `store-staff` is the web `users` roster's twin; reached from the
        // Settings hub on the `Manage User` name, it sends no store id, writes nothing, and carries
        // NO contact PII (name, role names, type and two status flags — never email or phone).
        // 66 -> 67 on 2026-12-21: `AB-04`'s App Studio workspace (a form -- the store's one app
        // project, shown as a pre-creation intro or a created project with a configuration editor;
        // loading and an error-with-retry on an unreadable/refused read, no empty state). Its
        // admin-API doors (`app-studio` GET, `app-studio/project` + `app-studio/draft` POST) carry NO
        // money and NO app source/export (that surface is owner-gated and absent).
        // 65 -> 66 on 2026-12-19: `ROLE-001`'s roles & permissions screen (a collection: loading, a
        // readable "no roles yet" empty state, and an error-with-retry). Its admin-API read door
        // `store-roles` is the web `roles` roster's twin and the companion to the team screen;
        // reached from the Settings hub on the `Manage Role` name, it sends no store id, writes
        // nothing, and carries NO PII (role and permission names only).
        67,
        reason: 'the number of navigable surfaces changed. That is the population the three '
            'rules below apply to, and the acceptance quotes it',
      );
      expect(
        countOf(ScreenKind.fragment),
        10,
        reason: 'the number of fragments changed. A new one is fine; a new one that is really a '
            'surface is what the cross-check above exists to refuse',
      );
      expect(
        countOf(ScreenKind.dead),
        0,
        reason: 'a 100%-commented-out screen is in `lib/view/screen` again. The three that used '
            'to be here were the COD, Stripe and bank-transfer gateway editors, 480 lines with '
            'no live statement, deleted under owner decision J50/I11; a file that runs no code '
            'reads as a promise the product has not made. Delete it, or say which decision wants '
            'it kept',
      );
    });

    test('PREMISE: the shared state widgets exist to be adopted', () {
      final widget = File('lib/view/widget/error_empty_state.dart').readAsStringSync();
      expect(widget, contains('class EmptyState'));
      expect(widget, contains('class ErrorState'));
      expect(widget, contains('onRetry'),
          reason: 'an error state a merchant cannot retry from is a dead end');
    });

    test('every collection screen has loading, empty AND error', () {
      final gaps = <String>[];

      kScreenKinds.forEach((path, kind) {
        if (kind != ScreenKind.collection) return;
        final src = _read(path);
        final missing = <String>[
          if (!_hasLoading(src)) 'loading',
          if (!_hasEmpty(src)) 'empty',
          if (!_hasError(src)) 'error',
        ];
        if (missing.isNotEmpty) gaps.add('$path -> missing ${missing.join(", ")}');
      });

      expect(gaps, isEmpty,
          reason: 'a list with no empty state is a blank page the first time a merchant opens '
              'it, and one with no error state is a blank page whenever the network fails:\n'
              '${gaps.join("\n")}');
    });

    test('every form screen reports failure somehow', () {
      final gaps = <String>[];

      kScreenKinds.forEach((path, kind) {
        if (kind != ScreenKind.form) return;
        if (!_reportsFailure(path)) gaps.add(path);
      });

      expect(gaps, isEmpty,
          reason: 'these forms fail SILENTLY — the merchant presses save, nothing visible '
              'happens, and they cannot tell whether it worked:\n${gaps.join("\n")}');
    });

    test('no form screen pretends to be empty', () {
      final wrong = <String>[];

      kScreenKinds.forEach((path, kind) {
        if (kind != ScreenKind.form) return;
        if (_hasEmpty(_read(path))) wrong.add(path);
      });

      expect(wrong, isEmpty,
          reason: 'an empty state on a form is meaningless — "Add product" cannot be empty — and '
              'if one of these is really a collection, reclassify it instead: ${wrong.join(", ")}');
    });
  });
}
