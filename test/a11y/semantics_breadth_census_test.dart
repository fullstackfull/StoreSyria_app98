// THE BREADTH OF ACCESSIBILITY SEMANTICS, PINNED IN BOTH DIRECTIONS.
// =================================================================================================
//
// WHY A CENSUS AND NOT ANOTHER GUIDELINE RUN. `test/a11y/` already holds 42 files that mount real
// surfaces and judge them -- contrast, tap targets, labels, live regions, scroll under large text.
// Every one of them is about A SURFACE SOMEBODY CHOSE TO DRIVE. None of them can answer the
// question `G4` is actually about: HOW MANY OF THE APP'S SURFACES HAVE BEEN LOOKED AT AT ALL. A new
// screen can land tomorrow with no semantics on it and no existing case will notice, because no
// existing case knows that screen exists.
//
// ── THE POPULATION, AND WHY THE FIGURE IN THE BACKLOG IS NOT IT ──────────────────────────────────
//
// `IMPLEMENTATION-BACKLOG-2026-12-02.md` Bucket 2 #4 re-measures `G4` as **60 across 203 files**
// with `grep -rn "Semantics(\|semanticLabel" lib`. Two things are wrong with that as a denominator
// and one with the numerator, and all three are measurable:
//
//   1. THE GREP READS COMMENTS. This repository's accessibility work is heavily commented, and
//      those comments say "Semantics" constantly. Comment-stripped, the 60 was **54**.
//   2. 117 OF THE 203 FILES ARE NOT UI. Models, controllers, repositories, bindings, translations,
//      network and utils. A `fromJson` has nothing to semanticise; counting it as uncovered
//      overstates the gap and makes the ratio meaningless.
//   3. SO THE POPULATION USED HERE IS `lib/view/**.dart` PLUS `lib/store_go.dart` -- 86 files, the
//      app's entire widget surface and its root. `lib/store_go.dart` is included because it is the
//      only widget-bearing file outside `lib/view/` (measured: it is the one file outside that
//      directory containing `Widget build(` or `extends StatelessWidget`). 86 at that sweep,
//      87 since `accessible_rating_bar.dart` -- the figure is prose and the SET below is what
//      is asserted, so read the list rather than quoting the number.
//
// ── WHAT "UNCOVERED" DOES AND DOES NOT MEAN, STATED PLAINLY SO THE NUMBER IS NOT MISREAD ─────────
//
// A file in `uncoveredUiFiles` is a file carrying NO semantics marker of its own. It is NOT
// necessarily a file with an accessibility defect, and reading it that way would be the same
// mistake the backlog warns about. **Measured: 18 of the 25 uncovered files call `simpleAppBar`**,
// whose title is a `Semantics(header: true)` since this sweep -- so those screens have a heading
// landmark without a marker of their own. Others are pure helpers (`convert_to_ago.dart` formats a
// duration, `common_space_divider_widget.dart` returns a `SizedBox`) with nothing to name.
//
// What the list IS: the enumerated residue, so that it can be worked down deliberately and so that
// a NEW file cannot join it silently. That is the whole value of asserting it as a set.
//
// ── BOTH DIRECTIONS, WHICH IS THE PART THAT EARNS ITS KEEP ───────────────────────────────────────
//
// Each of the two sets is asserted to be EXACTLY the declared list, so the census fails on:
//
//   * a covered file that LOSES its semantics        (declared covered, measured uncovered)
//   * a new file with no semantics                   (measured uncovered, not declared)
//   * a file that GAINS semantics                    (declared uncovered, measured covered)
//   * a new file with semantics                      (measured covered, not declared)
//
// The third and fourth are not noise: they are how the list gets worked down, and the Laravel
// repository's `known-test-outcomes` gate is asserted in both directions for exactly this reason
// (`CLAUDE.md` §3 -- "an undeclared failure AND an unexpectedly-passing declared failure both fail
// it"). A one-directional ratchet lets a stale entry outlive its gap, and this repository has
// already been bitten by that twice in `translation_keys_test.dart`'s own notes.
//
// ── WHAT COUNTS AS A MARKER, AND WHY `tooltip:` IS ONE ───────────────────────────────────────────
//
// `Semantics(`, `SemanticsService`, `ExcludeSemantics(`, `MergeSemantics(`, `semanticLabel`,
// `semanticsLabel`, `excludeFromSemantics` and `tooltip:`. The last is in the list because
// `icon_button_names_test.dart` already treats it as THE accessible-name mechanism for an
// `IconButton` -- "Flutter's IconButton feeds it straight to the semantics node" -- and two
// censuses in one directory must not disagree about what a name is.
//
// `ExcludeSemantics` and `excludeFromSemantics` count as coverage, and that is deliberate: marking
// a decorative element as decorative is a semantics DECISION, and the alternative -- counting only
// labels -- would reward labelling a thumbnail that should be silent.
//
// COMMENTS AND STRING LITERALS ARE BOTH BLANKED, via `codeOnly` from `test/support/source_tree.dart`
// rather than `sourceWithoutComments`, which keeps string contents. Prose about semantics must not
// satisfy a census of semantics; `CLAUDE.md` records eight censuses satisfied or broken by prose
// about the thing they measured, and this file's own header is now a ninth candidate -- it says
// `Semantics(` more than twenty times.

// `Tristate` is `dart:ui`'s and the public `flutter/semantics.dart` does NOT re-export it
// (the re-export list lives in the src file, not the library), while `SemanticsNode`,
// `SemanticsData` and `SemanticsAction` are not in `material.dart`. Both imports are needed.
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';
import 'package:store_go_app/view/new_widgets/filter_tabs.dart';
import 'package:store_go_app/view/new_widgets/lang_widget.dart';
import 'package:store_go_app/view/new_widgets/shimmer.dart';

import '../support/golden_harness.dart';
import '../support/source_tree.dart';

/// Every spelling of "this file has made a semantics decision".
final RegExp _marker = RegExp(
  r'Semantics\('
  r'|SemanticsService'
  r'|ExcludeSemantics\('
  r'|MergeSemantics\('
  r'|semanticLabel'
  r'|semanticsLabel'
  r'|excludeFromSemantics'
  r'|tooltip:',
);

/// The population: the app's widget surface.
List<String> _uiFiles() {
  final List<String> out = <String>[];

  for (final file in libDartFiles()) {
    final String rel = relative(file);
    if (rel.startsWith('lib/view/') || rel == 'lib/store_go.dart') {
      out.add(rel);
    }
  }

  out.sort();
  return out;
}

bool _carriesSemantics(String rel) {
  final file = libDartFiles().firstWhere((f) => relative(f) == rel);
  return _marker.hasMatch(codeOnly(file.readAsStringSync()));
}

/// EVERY UI FILE THAT CARRIES AT LEAST ONE SEMANTICS DECISION.
///
/// Add to this list when a file gains semantics; the test below fails in both directions, so
/// neither a loss nor a gain can go unrecorded.
///
/// THE RATIO THAT USED TO SIT IN THIS DOCBLOCK IS GONE RATHER THAN UPDATED. It read "62 of 87 as
/// of 2026-12-06, up from 23", and by 2026-12-16 the real figures were 77 of 101 -- fifteen files
/// had gained semantics and fourteen had joined the population, and nothing asserted either
/// number, so the comment drifted in silence while the SET comparison below stayed exact. The
/// lists are the record; count them if you need a figure. This is the same correction the screen
/// state census took the same day, and the rule CLAUDE.md states as "delete the copy, do not
/// update it".
const List<String> coveredUiFiles = <String>[
    // `GAP-1045` / `J46` and `J47` (2026-12-16). The release-notes and feature-availability
    // screens. COVERED, and each for a reason the other does not have.
    //
    // Both mark their own title with `Semantics(header: true)` rather than borrowing
    // `simpleAppBar`'s heading, because each builds an app bar of its own -- which is the case the
    // heading test below asks directly, and the reason it is asked.
    //
    // THE FEATURES SCREEN ALSO CARRIES A LIVE REGION, and that is the one semantic here that is
    // not chrome. Its first row is a summary -- "@available of @total available on your account"
    // -- which is the only place the counts are stated as a sentence; a screen reader landing on a
    // list of rows each reading "Available" or "Not available" never hears the total. It is a
    // `Semantics(liveRegion: true)` so the figure is announced when the fetch replaces the
    // skeleton, rather than sitting silently above a list that has just changed under it.
    //
    // AND EVERY BADGE CARRIES A WORD. `feature_on` / `feature_off` are translated labels, not a
    // green dot and a grey one, so the availability of a feature does not travel by hue alone
    // (WCAG 1.4.1) -- the same rule the announcement screen's severity chips follow.
    'lib/view/screen/release_notes_screen/release_notes_screen.dart',
    'lib/view/screen/my_features_screen/my_features_screen.dart',
    // `INV-002`. The reserved-stock screen. COVERED: both section headings are
    // `Semantics(header: true)` and the app bar's reserve control is an `IconButton` with a
    // tooltip and the same string as its accessible name. The figures each carry a WORD as well
    // as a colour -- an over-promised line is named, not merely tinted red (WCAG 1.4.1).
    'lib/view/screen/stock_screen/stock_hold_screen.dart',
    'lib/view/screen/stock_screen/stocktake_screen.dart',
    // `MKT-005`/`GAP-191` and `ORD-008` (2026-12-13). Both carry `Semantics(header: true)` on the
    // app-bar title and on every section heading, and both reach their loading, empty and error
    // states through the SHARED widgets -- `EmptyState` is a `liveRegion`, so a screen reader is
    // told the list was replaced rather than hearing the surface go quiet.
    'lib/view/screen/marketing_screen/membership_tier_screen.dart',
    'lib/view/screen/order_screen/order_pick_list_screen.dart',
    // `RET-003`/`RET-004` and `RET-002` (2026-12-17). The exchange screen and the return-inspection
    // worklist. COVERED: each draws its own Material AppBar (not `simpleAppBar`) and marks its title
    // with `Semantics(header: true)` so the screen's name is reachable by the next-heading gesture,
    // and the returns worklist's verdict/condition badges each carry their label as text (WCAG 1.4.1).
    'lib/view/screen/order_screen/order_exchange_screen.dart',
    'lib/view/screen/order_screen/order_returns_screen.dart',
    // `ANA-002` (2026-12-17). The order-status count report. COVERED: it draws its own Material
    // AppBar (not `simpleAppBar`) and marks its title with `Semantics(header: true)` so the screen's
    // name is reachable by the next-heading gesture, and every count row carries its status as a WORD
    // (the app's own label map) beside the number, never a colour alone (WCAG 1.4.1).
    'lib/view/screen/order_screen/order_status_report_screen.dart',
    // `MKT-007` (2026-12-17). The recovery queue. COVERED: it draws its own Material AppBar (not
    // `simpleAppBar`) and marks its title with `Semantics(header: true)`, and every candidate row
    // carries its kind and held reason as WORDS (the app's own label maps) beside the icon, never a
    // colour or icon alone (WCAG 1.4.1); the "nothing is sent" banner is text, not a colour cue.
    'lib/view/screen/marketing_screen/recovery_queue_screen.dart',
    // `SAAS-001` (2026-12-17). The subscription invoices. COVERED: it draws its own Material AppBar
    // (not `simpleAppBar`) and marks its title with `Semantics(header: true)`, and the full-invoice
    // bottom sheet marks the invoice number as a header too; every figure is shown as a WORD-labelled
    // line (plan, period, amount, total paid, payment method) beside its value, never a colour alone.
    'lib/view/screen/plans/subscription_invoices_screen.dart',
    // `RET-002` (2026-12-17) MOVED THIS FILE OUT OF THE UNCOVERED LIST. The order list uses the
    // shared `simpleAppBar` (so its title is already a heading), and it now also carries one marker
    // of its own: the returns-worklist entry is an `IconButton` with a `tooltip:` that is its
    // accessible name, so TalkBack announces "Returns to inspect" rather than an unlabelled button.
    'lib/view/screen/order_screen/order_screen.dart',
    // `INV-001`/`INV-002` (2026-12-15). The warehouse screen. COVERED: the app-bar title and both
    // section headings are `Semantics(header: true)`, the "show more" control is a labelled
    // `Semantics(button: true)` over a 44dp box, and the not-installed notice is a `liveRegion` so a
    // reader is TOLD the installation has no warehouses rather than hearing an empty list. Each
    // allocation row carries ONE composed `Semantics(label:)` over an `ExcludeSemantics` subtree,
    // which is the decision worth recording: a row is an icon, a name and two numbers, and read out
    // piecemeal a screen reader says "12" with no idea which warehouse or whether it is the
    // recorded or the sellable figure. The deficit also carries a WORD and not only red (WCAG 1.4.1).
    'lib/view/screen/stock_screen/warehouse_screen.dart',
    // `INV-002` MOVED THIS FILE OUT OF THE RESIDUE LIST, and the note below about its twelve
    // icons still holds: what remains there is a judgement about which of its images are content.
    // It now carries one marker of its own -- `Semantics(button: true, label: 'reserved_stock')`
    // on the row that opens the reserved-stock screen -- because that row is an `InkWell` over an
    // information row rather than a button, and without a name it reaches TalkBack as an unlabelled
    // tappable.
    'lib/view/screen/product_screen/product_detail_screen.dart',
    // `PRICE-006`(b) (2026-12-18). The price-explanation screen. COVERED: it draws its own Material
    // AppBar (not `simpleAppBar`) and marks its title with `Semantics(header: true)` so the screen's
    // name is reachable by the next-heading gesture. This is the one read screen in the app that
    // shows the money, because a price breakdown with the figures stripped explains nothing; every
    // component carries its label as a WORD beside the amount, and an unreconciled breakdown is named
    // in a warning sentence, never signalled by colour alone (WCAG 1.4.1).
    'lib/view/screen/product_screen/price_explanation_screen.dart',
    'lib/view/screen/product_screen/backorder_policy_screen.dart',
    'lib/view/screen/product_screen/price_list_screen.dart',
    'lib/view/screen/product_screen/store_market_screen.dart',
    'lib/view/screen/product_screen/shipping_zone_screen.dart',
    'lib/view/screen/marketing_screen/loyalty_programme_screen.dart',
    'lib/view/screen/marketing_screen/referral_programme_screen.dart',
    'lib/view/screen/marketing_screen/segment_members_screen.dart',
    'lib/view/screen/marketing_screen/campaign_screen.dart',
    'lib/view/screen/order_screen/custom_report_screen.dart',
    'lib/view/screen/setting_screen/store_staff_screen.dart',
    'lib/view/screen/setting_screen/store_roles_screen.dart',
    'lib/view/screen/stock_screen/inventory_screen.dart',
    'lib/view/screen/stock_screen/stock_history_screen.dart',
    'lib/view/screen/order_screen/order_follow_up_screen.dart',
    'lib/view/screen/order_screen/return_policy_screen.dart',
    'lib/view/screen/order_screen/sales_channel_screen.dart',
    'lib/view/screen/order_screen/merchant_analytics_screen.dart',
    'lib/view/screen/order_screen/tax_rate_screen.dart',
    // AB-04 (Phase 07 App Builder). The App Studio workspace. COVERED: it draws its own Material
    // AppBar (not `simpleAppBar`) and marks its title with `Semantics(header: true)`, so the
    // screen's name is reachable by the next-heading gesture.
    'lib/view/screen/app_studio_screen/app_studio_screen.dart',
    // AB-04 v6. Its build card. COVERED: the card title is a heading, and each build's state is a
    // sentence in text -- the coloured icon beside it repeats that sentence and adds nothing.
    'lib/view/widget/app_studio_build_card.dart',
    // `G4`, 2026-12-06. The shared wrapper that answered this census's own open question
    // about `add_rating_screen.dart` -- see the residue header below.
    'lib/view/new_widgets/accessible_rating_bar.dart',
    'lib/view/new_widgets/app_snackbar.dart',
    'lib/view/new_widgets/app_txt_field.dart',
    'lib/view/new_widgets/balance_bottomsheet.dart',
    'lib/view/new_widgets/balance_card.dart',
    'lib/view/new_widgets/category_widget.dart',
    'lib/view/new_widgets/cod_collection_bottom_sheet.dart',
    'lib/view/new_widgets/coupon_widget.dart',
    'lib/view/new_widgets/customer_contact.dart',
    'lib/view/new_widgets/customer_picker_bottom_sheet.dart',
    'lib/view/new_widgets/customer_widget.dart',
    'lib/view/new_widgets/date_filter.dart',
    'lib/view/new_widgets/delivery_boy_bottom_sheet.dart',
    'lib/view/new_widgets/delivery_boy_widget.dart',
    'lib/view/new_widgets/exchange_currency_widget.dart',
    // `P05-MKT-ANA`(f). COVERED: the icon-only trigger carries a `Semantics(button:, label:)`
    // and a tooltip, the sheet title is a `Semantics(header: true)` landmark, and
    // `figureNoteSemanticsFragments` folds the basis, the flag and the caveats into the
    // dashboard tile's ONE merged label rather than adding a second focus stop.
    'lib/view/new_widgets/figure_note_sheet.dart',
    'lib/view/new_widgets/filter_tabs.dart',
    'lib/view/new_widgets/lang_widget.dart',
    'lib/view/new_widgets/my_plan_widget.dart',
    'lib/view/new_widgets/network_image_widget.dart',
    // `INV-008`, 2026-12-05. The record-a-parcel sheet.
    'lib/view/new_widgets/order_shipment_bottom_sheet.dart',
    'lib/view/new_widgets/order_status_badge.dart',
    'lib/view/new_widgets/payment_status_bottom_sheet.dart',
    'lib/view/new_widgets/pop_up_menu.dart',
    'lib/view/new_widgets/product_picker_bottom_sheet.dart',
    'lib/view/new_widgets/search_widget.dart',
    'lib/view/new_widgets/settings_card.dart',
    'lib/view/new_widgets/shimmer.dart',
    'lib/view/new_widgets/social_widget.dart',
    'lib/view/new_widgets/top_orders.dart',
    'lib/view/screen/announcement_screen/announcement_screen.dart',
    'lib/view/screen/auth/login_widget.dart',
    'lib/view/screen/coupon_screen/new_coupon_bottomsheet.dart',
    'lib/view/screen/customers/customer_bottom_sheet.dart',
    'lib/view/screen/customers/customers_details.dart',
    'lib/view/screen/dashboard_manager/dashboard_manager.dart',
    'lib/view/screen/delivery_boys/delivery_boy_bottom_sheet.dart',
    'lib/view/screen/home_screen/add_category_bottomsheet.dart',
    'lib/view/screen/home_screen/add_shipping_bottomsheet.dart',
    'lib/view/screen/home_screen/add_tax_bottomsheet.dart',
    'lib/view/screen/home_screen/home_screen.dart',
    'lib/view/screen/home_screen/home_screen_widget.dart',
    'lib/view/screen/home_screen/tax_screen.dart',
    'lib/view/screen/notification_screen/notification_screen.dart',
    'lib/view/screen/onboarding_screen/onboarding_screen.dart',
    'lib/view/screen/order_screen/create_order_screen.dart',
    'lib/view/screen/order_screen/invoice_pdf_view.dart',
    'lib/view/screen/order_screen/order_detail_screen.dart',
    'lib/view/screen/product_screen/add_new_product_screen.dart',
    'lib/view/screen/product_screen/product_widget.dart',
    'lib/view/screen/product_screen/products_screen.dart',
    'lib/view/screen/profile_screen/profile_screen.dart',
    'lib/view/screen/setting_screen/store_info_screen.dart',
    'lib/view/screen/statistics_screen/statistics_screen_widget.dart',
    'lib/view/screen/wallet/wallet_screen.dart',
    'lib/view/screen/welcome_screen.dart',
    'lib/view/widget/app_dialog.dart',
    'lib/view/widget/common_appbar_widget.dart',
    'lib/view/widget/common_button.dart',
    'lib/view/widget/common_drop_down_widget.dart',
    'lib/view/widget/common_snak_bar_widget.dart',
    'lib/view/widget/error_empty_state.dart',
    'lib/view/widget/icon_and_image.dart',
    'lib/view/widget/loading_widget.dart',
    // `P02-K8`. The brand/label create dialog and the picker's icon-only trigger. COVERED rather
    // than residue: the trigger is `Semantics(button: true, label: ...)` over an `IconButton` with
    // the same string as its tooltip -- an icon with no name reaches TalkBack as "button", which is
    // the `G4` finding this app was measured at zero of -- and the chosen-logo tick carries a
    // `Semantics` label because its meaning is in the label and not in its colour.
    'lib/view/widget/taxonomy_create_dialog.dart',
    // `INV-002`. The reserved-stock form. COVERED: the holder-type dropdown is wrapped in a
    // `Semantics` label -- a `DropdownButtonFormField` announces its VALUE and not what the value
    // is for -- and every field carries `semanticLabel`, because this form asks for four things
    // the service refuses a reservation without.
    'lib/view/widget/stock_hold_place_dialog.dart',
    // The membership tier's detail sheet. `Semantics(header: true)` on its own heading and on the
    // benefit heading inside it; it is read-only, so there is no field to label.
    'lib/view/widget/membership_tier_sheet.dart',
    // The membership tier's EDITOR sheet -- the write half of the pair above, which stays read-only
    // for exactly this reason. COVERED: `Semantics(header: true)` on its heading, and the published
    // toggle is a `SwitchListTile.adaptive` rather than a bare `Switch`, so the control carries its
    // own label -- a bare `Switch` beside a `Text` announces "on" and not what is on. Its three text
    // fields take a visible `labelText`, which IS the accessible name a `TextField` announces, so a
    // `semanticLabel` on top of one would say it twice.
    'lib/view/widget/membership_tier_editor_sheet.dart',
    // `MKT-004` (2026-12-18). The segment CREATE sheet. COVERED: `Semantics(header: true)` on its
    // heading, the publish toggle is a `SwitchListTile.adaptive` (carries its own label), and its
    // text fields take a visible `labelText` which IS the accessible name a `TextField` announces.
    // (Added here on the referral slice: it shipped on MKT-004(b) and this census — outside that
    // slice's test set — was the one gate that reddened on the new widget, so the disposition is
    // recorded now.)
    'lib/view/widget/membership_segment_create_sheet.dart',
    'lib/view/widget/theme_switch_overlay.dart',
    // `INV-001` / `INV-003`. The warehouse write sheet -- SET an allocation, or MOVE stock between
    // two warehouses. COVERED, and it is the clearest case in this list for why a dropdown needs a
    // marker even when it has a visible label: on a MOVE there are TWO warehouse pickers, both
    // `DropdownButtonFormField`, and a `DropdownButtonFormField` announces its SELECTED ITEM rather
    // than its `labelText` -- so unlabelled they read as two identical warehouse names with nothing
    // saying which is the source. `stock_hold_place_dialog.dart` above records the same measurement
    // for the same widget. Also `Semantics(header: true)` on the sheet's own heading, because a
    // modal sheet replaces the screen without replacing its app bar, and `liveRegion: true` on the
    // refusal notice, which is the only thing a blind merchant would otherwise have telling them a
    // save was refused rather than accepted -- the server's own sentence arrives there.
    'lib/view/widget/stocktake_write_sheet.dart',
    'lib/view/widget/warehouse_write_sheet.dart',
];


/// THE ENUMERATED RESIDUE -- UI files carrying no semantics marker of their own.
///
/// READ THE HEADER BEFORE TREATING AN ENTRY AS A DEFECT. Most of these are screens whose own
/// name comes from `simpleAppBar` and whose rows, cards, badges, fields, dropdowns, toasts and
/// empty states all come from the shared widgets in `coveredUiFiles` -- so the screen is
/// reachable without a marker in its own file. They are listed so the set can be worked down
/// on purpose, and so a NEW file cannot join them in silence.
///
/// Grouped by what is actually true of each, measured rather than assumed:
///
///  * NOTHING TO NAME. `convert_to_ago.dart` formats a duration into a string.
///    `common_space_divider_widget.dart` returns `SizedBox`es. `invoice.dart` builds a PDF
///    document with the `pdf` package, which has no semantics tree at all. `store_go.dart` is
///    the app root -- `GetMaterialApp` and the route table.
///  * ALREADY NAMED BY WHAT THEY PAINT. `status_pill.dart` and `transactions_widget.dart` are
///    content: each carries its own text, and their dots and glyphs are bare `Container`s and
///    unlabelled `Icon`s, which contribute no node. `powered_by_lynomia.dart` is a
///    `GestureDetector` around a `Text`, so it has a name; `link: true` would be the accurate
///    flag and is deliberately NOT set, because `test/support/a11y_sweep.dart` skips `isLink`
///    nodes when measuring tap targets (WCAG 2.1 exempts links), so adding it would quietly
///    remove this control from an existing census.
///  * LIST AND SETTINGS SCREENS WHOSE PARTS ARE ALL SHARED. MEASURED: 18 of these 25 call
///    `simpleAppBar`, so they already have a heading landmark; they draw their rows with the
///    `*_widget.dart` helpers, their list headings with `sectionHeaderWithFilterWidget`, their
///    pickers with `commonDropdownButtonWidget` and their options with `mainCard` -- every one
///    of those is in `coveredUiFiles`. That is why a marker count is a measure of ATTENTION,
///    not of defects, and why this list must be read with its header rather than quoted.
///  * ANSWERED, 2026-12-06 -- `add_rating_screen.dart`. This bullet used to call it GENUINELY
///    OPEN and say a wrapper could not be written blind, because whether a wrapper's label
///    reached the stars or replaced them depended on how `flutter_rating_bar`'s nodes merge
///    and only a driven tree could answer it. **The tree was driven.** The package contains no
///    `Semantics` at all, so there was nothing to merge WITH: the five stars were five nodes
///    with no label and no value, each offering `tap`, and the `3 / 5` caption was a separate
///    node belonging to none of them. The read-only bar on `product_detail_screen.dart` was
///    worse and this census did not know it -- `ignoreGestures: true` left five nodes with no
///    label and NO action, so a review's score was never announced. Both now draw
///    `AccessibleRatingBar` (in `coveredUiFiles`), which replaces the bar's nodes with one:
///    an adjustable control on the review form, one content node on the review card.
///    `rating_bar_accessible_name_test.dart` holds it, five mutants, in four combinations.
///    **The two screens stay in THIS list**, which is the header's point made by example: their
///    semantics now come from a shared widget, exactly as the 18 `simpleAppBar` screens' headings
///    do, so a marker count still measures attention rather than defects.
///  * STILL OPEN, AND NARROWER THAN IT LOOKS. `product_detail_screen.dart` has the largest
///    remaining icon count on one surface -- MEASURED 12, against 2 for the next -- and no
///    unnamed tappable among them, so what is left there is a judgement about which of its
///    images are content, not a missing name.
const List<String> uncoveredUiFiles = <String>[
    'lib/store_go.dart',
    'lib/view/new_widgets/convert_to_ago.dart',
    'lib/view/new_widgets/status_pill.dart',
    'lib/view/new_widgets/transactions_widget.dart',
    'lib/view/screen/category_screen/category_screen.dart',
    'lib/view/screen/coupon_screen/coupon_detail_screen.dart',
    'lib/view/screen/coupon_screen/coupon_screen.dart',
    'lib/view/screen/customers/customer_screen.dart',
    'lib/view/screen/delivery_boys/delivery_boy_screen.dart',
    'lib/view/screen/home_screen/shipping_screen.dart',
    'lib/view/screen/order_screen/invoice.dart',
    'lib/view/screen/plans/my_plan_screen.dart',
    'lib/view/screen/product_screen/add_rating_screen.dart',
    'lib/view/screen/setting_screen/app_settings.dart',
    'lib/view/screen/setting_screen/email_setting_screen.dart',
    'lib/view/screen/setting_screen/language_screen.dart',
    'lib/view/screen/setting_screen/loyality_setting_screen.dart',
    'lib/view/screen/setting_screen/payment_setting_screen/payment_setting_screen.dart',
    'lib/view/screen/setting_screen/setting_screen.dart',
    'lib/view/screen/setting_screen/store_setting_screen.dart',
    'lib/view/screen/statistics_screen/statistics_screen.dart',
    'lib/view/widget/common_space_divider_widget.dart',
    'lib/view/widget/powered_by_lynomia.dart',
];

/// Screen files excused from the heading rule, each with the reason it draws no title.
///
///  * `dashboard_manager.dart` -- the tab SHELL. Its heading is whichever tab is showing, and
///    each of those five screens supplies its own.
///  * `product_widget.dart` -- a card, not a screen; it lives under `screen/` by file placement
///    only, and a card inside a list must not announce itself as the surface's heading.
///  * `welcome_screen.dart` -- the splash. No text of any kind: a logo, a progress bar and an
///    automatic redirect. The logo is now named (`store_logo`), which is the only thing on it.
///  * `invoice.dart` -- not a screen. It builds a PDF with the `pdf` package, which has no
///    semantics tree at all. It is listed because it SURFACED when the rule was tightened from
///    `header:` to `header: true`: its `header: _buildHeader` is a `pw.MultiPage` page-header
///    callback, and the loose spelling let it pass for a heading landmark it does not have.
///    That is the dangerous-spellings lesson one more time -- `header:` is a SUBSTRING, and the
///    only safe predicate is the exact semantics spelling.
const List<String> headerlessByDesign = <String>[
  'lib/view/screen/dashboard_manager/dashboard_manager.dart',
  'lib/view/screen/order_screen/invoice.dart',
  'lib/view/screen/product_screen/product_widget.dart',
  'lib/view/screen/welcome_screen.dart',
];

/// The keys this sweep uses as accessible names -- spoken, never painted.
const List<String> accessibleNameKeys = <String>[
  'back',
  'clear_search',
  'close',
  'delete_note',
  'edit',
  'edit_exchange_rate',
  'remove_image',
  'change_photo',
  'choose_cover_image',
  'add_product_images',
  'loading_content',
  'image_failed_to_load',
  'no_image_for_this_item',
  'store_logo',
  'download',
];


void main() {
  setUp(resetThemeColours);

  test('the population is the widget surface and it is not empty', () {
    // ANTI-VACUITY. If `libDartFiles()` resolves the wrong root, or the `lib/view/` prefix stops
    // matching, every set below becomes empty and every set comparison against an empty declared
    // list would pass. The magnitude is asserted loosely -- a range, not a number -- because the
    // exact count is what the two lists already pin.
    final List<String> population = _uiFiles();

    expect(population.length, greaterThan(60),
        reason: 'the UI population collapsed to ${population.length} files, which means the '
            'path filter or the package root is wrong, not that the app shrank');
    expect(population, contains('lib/view/widget/common_appbar_widget.dart'));
    expect(population, contains('lib/store_go.dart'));
    expect(population.any((String p) => p.startsWith('lib/core/')), isFalse,
        reason: 'a controller or model reached the UI population, so the denominator is the '
            'wrong one again');
  });

  test('the two declared lists partition the population exactly', () {
    final List<String> population = _uiFiles();
    final Set<String> declared = <String>{...coveredUiFiles, ...uncoveredUiFiles};

    expect(coveredUiFiles.toSet().intersection(uncoveredUiFiles.toSet()), isEmpty,
        reason: 'a file is declared both covered and uncovered');
    expect(declared.length, coveredUiFiles.length + uncoveredUiFiles.length,
        reason: 'one of the declared lists holds a duplicate');
    expect(declared.difference(population.toSet()), isEmpty,
        reason: 'declared files that are no longer in lib/ -- delete them from the list');
    expect(population.toSet().difference(declared), isEmpty,
        reason: 'NEW UI FILE(S) WITH NO DISPOSITION. Add each to coveredUiFiles if it carries '
            'semantics, or to uncoveredUiFiles if it genuinely has nothing to name — and if it '
            'is a screen, read the heading case below before choosing');
  });

  test('every file declared COVERED still carries a semantics marker', () {
    final List<String> lost =
        coveredUiFiles.where((String rel) => !_carriesSemantics(rel)).toList();

    expect(lost, isEmpty,
        reason: 'these files are declared as carrying accessibility semantics and no longer do, '
            'so a screen reader lost whatever they used to say:\n  ${lost.join('\n  ')}');
  });

  test('every file declared UNCOVERED still carries none', () {
    final List<String> gained =
        uncoveredUiFiles.where(_carriesSemantics).toList();

    expect(gained, isEmpty,
        reason: 'these files now carry semantics and are still declared as having none. That is '
            'good news and the list is stale: MOVE each one into coveredUiFiles:\n  '
            '${gained.join('\n  ')}');
  });

  // ── THE PROPERTY THE SET COMPARISON CANNOT EXPRESS ─────────────────────────────────────────────
  //
  // A screen's own name is the one piece of accessibility a screen cannot borrow from a shared
  // widget unless it uses the shared app bar. So this is asked directly, and it is the case that
  // actually fails when somebody adds a screen: either it calls `simpleAppBar` (whose title IS a
  // heading) or it marks its own title with `header:`.
  test('every screen either uses the shared app bar or marks its own heading', () {
    final List<String> offenders = <String>[];

    for (final file in libDartFiles()) {
      final String rel = relative(file);
      if (!rel.startsWith('lib/view/screen/')) continue;
      if (headerlessByDesign.contains(rel)) continue;

      final String src = codeOnly(file.readAsStringSync());
      // `header: true`, NOT `header:`. The loose spelling passed `invoice.dart`, whose
      // `header: _buildHeader` is a `pw.MultiPage` page-header callback and not a semantics
      // flag at all -- a substring standing in for the thing it is a substring of.
      if (!src.contains('simpleAppBar') && !src.contains('header: true')) {
        offenders.add(rel);
      }
    }

    expect(offenders, isEmpty,
        reason: 'a screen-reader user lands on these surfaces with nothing marked as the '
            'heading, so "where am I" costs a swipe through the chrome. Either use '
            '`simpleAppBar`, or wrap the surface\'s own title in `Semantics(header: true)`. '
            'If the file genuinely draws no title of its own, add it to `headerlessByDesign` '
            'with the reason:\n  ${offenders.join('\n  ')}');
  });

  test('the headerless-by-design list is not stale', () {
    final List<String> fixed = <String>[];

    for (final rel in headerlessByDesign) {
      final file = libDartFiles().firstWhere((f) => relative(f) == rel);
      final String src = codeOnly(file.readAsStringSync());
      if (src.contains('simpleAppBar') || src.contains('header: true')) fixed.add(rel);
    }

    expect(fixed, isEmpty,
        reason: 'these are excused from the heading rule and now satisfy it anyway, so the '
            'exemption has outlived its reason: delete the entries:\n  ${fixed.join('\n  ')}');
  });

  // ── THE DETECTORS, MUTATION-CHECKED ───────────────────────────────────────────────────────────
  test('the marker pattern matches each spelling and nothing in prose', () {
    for (final String code in <String>[
      'return Semantics(label: x, child: y);',
      'SemanticsService.announce(m, d);',
      'ExcludeSemantics(child: thumb)',
      'MergeSemantics(child: row)',
      'Icon(Icons.x, semanticLabel: n)',
      'SvgPicture.asset(p, semanticsLabel: n)',
      'Image.asset(p, excludeFromSemantics: true)',
      'IconButton(tooltip: t, onPressed: f, icon: i)',
    ]) {
      expect(_marker.hasMatch(code), isTrue, reason: 'must match: $code');
    }

    // The thing that has broken censuses in this repository: prose about the subject.
    const String prose = '''
// This control has NO ACCESSIBLE NAME: a bare Semantics(label:) would be absorbed,
// and semanticLabel on the Icon is what Android reads. See excludeFromSemantics.
final x = 1;
''';
    expect(_marker.hasMatch(codeOnly(prose)), isFalse,
        reason: 'a comment about semantics satisfied the census, which is the exact failure '
            'mode CLAUDE.md records eight times over');

    // And a string literal, which is why `codeOnly` is used rather than `sourceWithoutComments`.
    expect(_marker.hasMatch(codeOnly("final s = 'Semantics(label:)';")), isFalse,
        reason: 'a string literal naming the marker satisfied the census');
  });

  test('the heading predicate is the semantics flag and not a substring of it', () {
    // THE PIN ON THE TIGHTENING ABOVE. `pw.MultiPage(header: _buildHeader, ...)` is a PDF
    // page-header callback; `pw.Container(header: x)` and a `DataColumn` both read the same.
    // Any of them satisfies a `header:` contains-check while marking no landmark whatsoever,
    // which is how `invoice.dart` passed this rule before it was tightened.
    const String pdfHeader = 'pw.MultiPage(header: _buildHeader, build: (c) => <pw.Widget>[]);';
    expect(pdfHeader.contains('header:'), isTrue,
        reason: 'premise: the loose spelling does match a PDF page header, which is the whole '
            'reason the exact one is used');
    expect(pdfHeader.contains('header: true'), isFalse,
        reason: 'the exact spelling must NOT match a PDF page header');
    expect('Semantics(header: true, child: t)'.contains('header: true'), isTrue,
        reason: 'and it must still match the real flag');
  });

  // ── THE BILINGUAL HALF: A NAME THAT EXISTS IN ONE LOCALE IS HALF A NAME ───────────────────────
  //
  // Every accessible name added by this sweep comes from the localisation layer, and
  // `translation_keys_test.dart` already asserts that each key exists in BOTH maps. What it does
  // NOT assert is that the Arabic side is Arabic: a key whose "translation" is the English string
  // passes a presence check and reads English aloud to an Arabic-speaking merchant. These names
  // are the one group of strings a sighted reviewer cannot catch from a screenshot, because they
  // are never painted -- so they are checked here instead.
  test('every accessible-name key has copy in both maps and Arabic copy in Arabic', () {
    final RegExp arabicScript = RegExp(r'[؀-ۿ]');
    final List<String> complaints = <String>[];

    for (final String key in accessibleNameKeys) {
      final String? e = en[key];
      final String? a = ar[key];

      if (e == null || e.trim().isEmpty) {
        complaints.add('$key: missing from en.dart');
        continue;
      }
      if (a == null || a.trim().isEmpty) {
        complaints.add('$key: missing from ar.dart');
        continue;
      }
      if (!arabicScript.hasMatch(a)) {
        complaints.add('$key: ar.dart holds "$a", which contains no Arabic letter');
      }
      if (a == e) {
        complaints.add('$key: both maps hold the identical string "$e"');
      }
    }

    expect(complaints, isEmpty,
        reason: 'an accessible name is spoken, never drawn, so a missing or English-in-Arabic '
            'entry is invisible to review:\n  ${complaints.join('\n  ')}');
  });

  // ── AND THE BEHAVIOURAL PREMISE: THE LABELS REALLY REACH THE TREE, IN BOTH DIRECTIONS ────────
  //
  // A source census cannot tell a `Semantics` that works from one that is absorbed by a merging
  // ancestor -- which is exactly what happened to the toast's close control in this sweep, where
  // a bare `Semantics(label:)` disappeared into the live region above it and was only found by
  // `toast_announcement_test.dart` going red. So three of the widgets changed here are mounted in
  // the app's real localisation shell and read off the real tree, in Arabic as well as English.
  Future<void> pump(WidgetTester tester, Widget child, GoldenCombination c) async {
    pinGoldenSurface(tester);
    await tester.pumpWidget(
      goldenHost(child: child, dark: c.dark, direction: c.direction),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }

  for (final GoldenCombination c in kFourCombinations) {
    final bool arabic = c.direction == TextDirection.rtl;

    testWidgets('the loading skeleton says it is loading in ${c.name}', (tester) async {
      // Disposed at the END OF THE BODY, not via `addTearDown`: tear-downs run after
      // flutter_test's own end-of-test verifications, so the handle is still live when the
      // framework checks for it and every case fails on the handle rather than the claim.
      final SemanticsHandle handle = tester.ensureSemantics();

      // `AppShimmer` DIRECTLY, not `ShimmerList`: the list nests six of them, so
      // `find.byType(AppShimmer)` would be ambiguous and `getSemantics` would throw on the
      // match count rather than on the thing under test.
      await pump(
        tester,
        const AppShimmer(child: SizedBox(width: 200, height: 80)),
        c,
      );

      expect(
        tester.getSemantics(find.byType(AppShimmer)),
        isSemantics(
          label: arabic ? ar['loading_content'] : en['loading_content'],
          isLiveRegion: true,
        ),
        reason: 'a skeleton screen draws no text, so without this label a merchant using a '
            'screen reader cannot tell "still loading" from "you have nothing"',
      );

      handle.dispose();
    });

    testWidgets('exactly one order filter reads as selected in ${c.name}', (tester) async {
      // Disposed at the END OF THE BODY, not via `addTearDown`: tear-downs run after
      // flutter_test's own end-of-test verifications, so the handle is still live when the
      // framework checks for it and every case fails on the handle rather than the claim.
      final SemanticsHandle handle = tester.ensureSemantics();

      await pump(
        tester,
        SizedBox(
          width: 360,
          child: Builder(
            builder: (BuildContext context) => orderStatusTabsWidget(
              context: context,
              selectedIndex: 2,
              onChanged: (_) {},
            ),
          ),
        ),
        c,
      );

      final List<String> selected = <String>[];
      var tappable = 0;

      void visit(SemanticsNode node) {
        final SemanticsData d = node.getSemanticsData();
        if (d.hasAction(SemanticsAction.tap) && !node.isMergedIntoParent) {
          tappable++;
          if (d.flagsCollection.isSelected == Tristate.isTrue) selected.add(d.label);
        }
        node.visitChildren((SemanticsNode child) {
          visit(child);
          return true;
        });
      }

      visit(tester.getSemantics(find.byType(View).first));

      expect(tappable, greaterThan(1),
          reason: 'the filter row contributed $tappable tappable node(s), so this case would '
              'pass over a row that never rendered');
      expect(selected, <String>[arabic ? ar['delivered']! : en['delivered']!],
          reason: 'the active filter is distinguished only by its navy fill, so `selected:` is '
              'the only thing that tells a screen reader which orders are on screen');

      handle.dispose();
    });

    testWidgets('the chosen language reads as selected in ${c.name}', (tester) async {
      // Disposed at the END OF THE BODY, not via `addTearDown`: tear-downs run after
      // flutter_test's own end-of-test verifications, so the handle is still live when the
      // framework checks for it and every case fails on the handle rather than the claim.
      final SemanticsHandle handle = tester.ensureSemantics();

      await pump(
        tester,
        Column(
          children: <Widget>[
            languageOption(
              // The map literal, NOT `.tr`: this title is built before `pumpWidget`, so GetX
              // has no locale yet and `.tr` would hand back the bare key.
              title: arabic ? ar['english']! : en['english']!,
              flag: Image.asset('assets/images/en.png',
                  width: 22, height: 14, excludeFromSemantics: true),
              selected: false,
              isDark: c.dark,
              onTap: () {},
            ),
            languageOption(
              title: arabic ? ar['arabic']! : en['arabic']!,
              flag: Image.asset('assets/images/sy.png',
                  width: 22, height: 14, excludeFromSemantics: true),
              selected: true,
              isDark: c.dark,
              onTap: () {},
            ),
          ],
        ),
        c,
      );

      expect(
        tester.getSemantics(find.text(arabic ? ar['arabic']! : en['arabic']!)),
        isSemantics(isSelected: true, isButton: true),
        reason: 'the active language is marked by a tint and an unlabelled check glyph, so '
            'without `selected:` both rows read identically — on the control that decides '
            'which language the merchant can read the app in',
      );
      expect(
        tester.getSemantics(find.text(arabic ? ar['english']! : en['english']!)),
        isSemantics(isSelected: false, isButton: true),
        reason: 'the inactive language must read as not selected, or the flag carries no '
            'information at all',
      );

      handle.dispose();
    });
  }
}
