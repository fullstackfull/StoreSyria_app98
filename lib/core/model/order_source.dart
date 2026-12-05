import 'package:get/get.dart';

/// P02-K8 / parity gap G8 — WHICH PATH CREATED THIS ORDER, in this client's words.
///
/// THE GAP THIS CLOSES, measured in both repositories. The merchant web names the creating path
/// on the order board and on the order detail page; this app did not, although `order_source`
/// was already on the wire for every order in the list. `DashboardController::OrderList`
/// paginates whole `Order` models and serialises `$orders->items()` directly, so no API change
/// was needed for the list — the key simply had no reader here.
///
/// THE VOCABULARY IS THE SERVER'S. `App\Models\Order` declares three sources and one naming
/// rule, `Order::orderSourceLabel()`. This class is that rule, nothing more: three recognised
/// values and a `default` that answers NULL. `test/models/order_source_test.dart` pins every
/// value against the server's own, in both languages.
///
/// NULL IS AN ABSENCE, NOT A FOURTH CATEGORY — and this is the whole reason the method returns
/// `String?` rather than a fallback word. The server's docblock is explicit that there is
/// deliberately no `SOURCE_UNKNOWN`: an order carrying no source predates the column, so naming
/// it would present a thing nobody established as a thing somebody recorded. Callers render the
/// absence as an absence. The web's list card does exactly that — its badge sits behind
/// `@if ($ssSource !== null)` in `order/partials/kanban-card.blade.php` — so a legacy order shows
/// no chip on either surface rather than an invented "Unknown" one.
///
/// THE DETAIL SCREEN IS NOT CLOSED BY THIS CLASS, and that is not an oversight. The admin API's
/// order-detail response is an explicit key list built by `Order::order_detail()`, which does not
/// carry `order_source`, and the `order_source_label` accessor is deliberately kept out of
/// `Order::$appends`. Adding a key to that response is a public API contract change and is the
/// owner's to authorise, so the detail limb of G8 stays open and recorded rather than guessed at.
class OrderSource {
  const OrderSource._();

  /// The three values `App\Models\Order::SOURCES` declares, in the order the web filter offers
  /// them. Exposed so a future filter in this app can offer the same three without re-deriving
  /// them from the label map.
  static const String pos = 'pos';
  static const String manual = 'manual';
  static const String storefront = 'storefront';

  static const List<String> all = <String>[pos, manual, storefront];

  /// The merchant-facing name of a source, or NULL when the order carries none.
  ///
  /// NULL IN, NULL OUT, and every caller must render that absence as an absence.
  static String? labelFor(String? source) {
    switch (source) {
      case pos:
        return 'order_source_pos'.tr;
      case manual:
        return 'order_source_manual'.tr;
      case storefront:
        return 'order_source_storefront'.tr;
      default:
        return null;
    }
  }
}
