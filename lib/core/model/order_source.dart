import 'package:get/get.dart';

/// P02-K8 / parity gap G8 — WHICH PATH CREATED THIS ORDER, in this client's words.
///
/// THE GAP THIS CLOSES, measured in both repositories. The merchant web names the creating path
/// on the order board and on the order detail page; this app did not, although `order_source`
/// was already on the wire for every order in the list. `DashboardController::OrderList`
/// paginates whole `Order` models and serialises `$orders->items()` directly, so no API change
/// was needed for the list — the key simply had no reader here.
///
/// THE VOCABULARY IS THE SERVER'S. `App\Models\Order` declares the sources and one naming rule,
/// `Order::orderSourceLabel()`. This class is that rule, nothing more.
/// `test/models/order_source_test.dart` pins every value against the server's own, in both
/// languages.
///
/// **THIS CLASS KNEW THREE SOURCES AND THE SERVER DECLARES SIX — corrected 2026-12-06.** `phone`
/// and `chat` arrived with `ORD-007` and `import` with `DATA-007`, each with its own
/// merchant-facing wording. For all three this class answered NULL, and because every caller
/// renders a null label as NO CHIP, an order *taken by phone* looked exactly like an order that
/// predates the column. The three Arabic strings are lifted from the server's own `ar.json` rather
/// than translated here, which is the same rule the first three already followed.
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

  /// The values `App\Models\Order::SOURCES` declares, in the order it declares them — which is the
  /// order the web filter offers. Exposed so a future filter in this app can offer the same set
  /// without re-deriving it from the label map, and a test pins the list: it was three long while
  /// the server's was six, so a filter built on it would have hidden half a merchant's orders.
  static const String pos = 'pos';
  static const String manual = 'manual';
  static const String phone = 'phone';
  static const String chat = 'chat';
  static const String storefront = 'storefront';
  static const String import = 'import';

  static const List<String> all = <String>[
    pos,
    manual,
    phone,
    chat,
    storefront,
    import,
  ];

  /// The merchant-facing name of a source, or NULL when the order carries none.
  ///
  /// NULL IN, NULL OUT — and a BLANK counts as null, because whitespace is not a source. Every
  /// caller renders that absence as an absence, which is what the web's own
  /// `@if ($ssSource !== null)` arm does.
  ///
  /// AN UNRECOGNISED NON-EMPTY VALUE IS ECHOED, and that is a deliberate change of rule rather
  /// than a fallback nobody thought about. This class knowing fewer sources than the server is not
  /// hypothetical — it is what just happened to `phone`, `chat` and `import`, and the symptom was
  /// SILENCE: no chip, indistinguishable from an order with no source, with nothing in either
  /// repository able to notice. Echoing the server's own stored word means the next source added
  /// server-side degrades to a chip reading `zid` — a worse chip and a far better signal, because
  /// somebody files it. It also keeps the rule the old behaviour was defending: the client names
  /// nothing the server has not defined, since the word shown IS the server's.
  static String? labelFor(String? source) {
    final String value = (source ?? '').trim();

    switch (value) {
      case pos:
        return 'order_source_pos'.tr;
      case manual:
        return 'order_source_manual'.tr;
      case phone:
        return 'order_source_phone'.tr;
      case chat:
        return 'order_source_chat'.tr;
      case storefront:
        return 'order_source_storefront'.tr;
      case import:
        return 'order_source_import'.tr;
      case '':
        return null;
      default:
        return value;
    }
  }
}
