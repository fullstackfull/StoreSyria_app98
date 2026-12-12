import 'order_shipment.dart';

/// `INV-008` — WHAT THE SHOPPER HAS BEEN TOLD ABOUT THIS ORDER, ON THE MERCHANT'S OWN PHONE.
/// =================================================================================================
///
/// The owner's ruling of 2026-12-05 approves *"proper recorded shipments with an independent shipment
/// data model"* with *"order-line quantities and partial fulfilment"*, and asks for *"the intended
/// merchant-facing workflow and Flutter parity where applicable"*.
///
/// -------------------------------------------------------------------------------------------------
/// THIS IS NOT A SECOND READER OF THE MERCHANT'S CARD. IT IS A DIFFERENT QUESTION.
/// -------------------------------------------------------------------------------------------------
///
/// `App\Support\Api\ShipmentPayload` answers *where does this order stand for the person packing it*,
/// and [ShipmentPosition] reads it. `App\Support\Orders\ShopperShipments` answers *what has the
/// customer been told*, and this class reads that. The server computes them over DIFFERENT SETS OF
/// PARCELS, which its own header states:
///
///     merchant:  the states that COMMIT units   = draft + dispatched + delivered
///     shopper:   the states that have DEPARTED  =         dispatched + delivered
///
/// So a merchant who has packed one of three units reads *partially shipped* on their card while
/// their customer's page still says nothing has shipped — correctly, because the box is on the
/// bench. **Before this class the second figure was unreachable from the phone** (measured on the
/// integration head: `customer_shipment` occurred zero times in this repository), so a merchant
/// taking that phone call could only contradict their own storefront.
///
/// Both payloads arrive on the same `api/admin/vieworder` response. Every key here is prefixed
/// `customer_shipment` server-side *because* `ViewOrder` merges the merchant's payload over the
/// order array, and an unprefixed key would be silently replaced by the committed-basis figure.
///
/// -------------------------------------------------------------------------------------------------
/// NOTHING HERE DERIVES ANYTHING, AND THE EMPTINESS IS THE BRANCH
/// -------------------------------------------------------------------------------------------------
///
/// No count is recomputed, no state rule is applied and no parcel is filtered. The server decides
/// which parcels the shopper may see — a `draft` is invisible, a parcel cancelled *after* it had
/// departed is shown with its own sentence — and a second copy of that rule here is the drift this
/// codebase records eleven instances of.
///
/// **[visible] IS THE ONLY HONEST GATE, AND IT IS KEYED ON THE PARCEL LIST.**
/// `ShopperShipments::payloadFor()` states the trap: *"`customer_shipment_remaining` IS NOT ZERO ON
/// AN ORDER NOBODY HAS PACKED, and a client must branch on the EMPTINESS rather than on the
/// remainder."* Every unit of an untouched order really is still to come, so the remainder is the
/// order's whole quantity — and a section gated on `remaining == 0` would therefore appear on every
/// order ever placed.
///
/// -------------------------------------------------------------------------------------------------
/// THE LABELS ARE RESOLVED FROM THE KEYS
/// -------------------------------------------------------------------------------------------------
///
/// The rule [ShipmentFulfilment] and `CodCollectionState.stateLabel` already hold. The admin API
/// resolves its own labels through `OrderStatusContract::localeForRequest()`, which reads
/// `users.language` — the merchant's language **as stored on the server**, not the language the
/// phone is set to. The two part company the moment a merchant switches the app to Arabic. So the
/// server's sentence is kept ([ShopperParcel.serverStateLabel], [serverFulfilmentLabel]) and the
/// printed string comes from the stable key — except for a key this app has never heard of, where
/// the server's sentence is the only thing that says anything true and is shown verbatim.
class ShopperShipmentView {
  const ShopperShipmentView({
    required this.parcels,
    required this.count,
    required this.fulfilment,
    required this.serverFulfilmentLabel,
    required this.shipped,
    required this.remaining,
    required this.lines,
  });

  /// The parcels the SHOPPER can see, in the server's order. Never a `draft`.
  final List<ShopperParcel> parcels;

  /// `customer_shipment_count` — the server's own count of that list. Kept rather than derived from
  /// [parcels] so that a payload whose two halves disagree can be seen to disagree.
  final int count;

  /// One of [ShipmentFulfilment.all] — the same vocabulary the merchant's card uses, computed over
  /// the departed set. Anything unrecognised reads as [ShipmentFulfilment.unreadable].
  final String fulfilment;

  /// The server's rendered sentence for [fulfilment]. Kept and not printed; see the class note.
  final String serverFulfilmentLabel;

  /// Units that have DEPARTED.
  final int shipped;

  /// Units still to come. **Not a gate** — see [visible].
  final int remaining;

  final List<ShopperShipmentLine> lines;

  /// Whether there is anything true to tell the merchant about what their customer sees.
  ///
  /// THE PARCEL LIST, NOT THE REMAINDER. See the class note; this is the server's own documented
  /// branch, and `shopper_shipment_view_test.dart` drives the case where the two disagree.
  bool get visible => parcels.isNotEmpty;

  /// Units the customer was promised: what has gone plus what has not.
  ///
  /// The server does not publish this figure on the shopper payload — it publishes the two parts —
  /// and their sum is a definition rather than a derivation: `shippable = shipped + remaining` is
  /// how `ShopperShipments::forOrder()` builds the remainder in the first place.
  int get shippable => shipped + remaining;

  String get fulfilmentLabel => ShipmentFulfilment.labelFor(fulfilment);

  factory ShopperShipmentView.empty() => const ShopperShipmentView(
        parcels: <ShopperParcel>[],
        count: 0,
        fulfilment: ShipmentFulfilment.unshipped,
        serverFulfilmentLabel: '',
        shipped: 0,
        remaining: 0,
        lines: <ShopperShipmentLine>[],
      );

  factory ShopperShipmentView.fromJson(Map<String, dynamic>? json) {
    if (json == null) return ShopperShipmentView.empty();

    final String fulfilment = json['customer_shipment_fulfilment']?.toString() ?? '';

    return ShopperShipmentView(
      parcels: _listOf(json['customer_shipments'])
          .map(ShopperParcel.fromJson)
          .toList(growable: false),
      count: _asInt(json['customer_shipment_count']),
      /*
       * AN UNRECOGNISED FULFILMENT IS `unreadable`, NEVER `fully_shipped`. The same direction
       * `ShipmentPosition.fromJson` takes, and for the same reason: a screen that told a merchant
       * their customer had everything, on a value it could not read, is the expensive mistake.
       * An absent key lands here too, which is the shape a server without the migrations answers in.
       */
      fulfilment: ShipmentFulfilment.all.contains(fulfilment)
          ? fulfilment
          : ShipmentFulfilment.unreadable,
      serverFulfilmentLabel: json['customer_shipment_fulfilment_label']?.toString() ?? '',
      shipped: _asInt(json['customer_shipment_shipped']),
      remaining: _asInt(json['customer_shipment_remaining']),
      lines: _listOf(json['customer_shipment_lines'])
          .map(ShopperShipmentLine.fromJson)
          .toList(growable: false),
    );
  }
}

/// ONE PARCEL, AS THE CUSTOMER SEES IT.
///
/// FOUR THINGS THE SERVER DELIBERATELY WITHHOLDS and this class therefore cannot carry:
/// `warehouse_id`, `notes`, `recorded_by` and the reconciliation verdict. `ShopperShipments`' header
/// gives the reason for each — the first three are not the customer's business and `notes` is free
/// text a packer wrote for themselves, and the fourth would be the platform telling a customer that
/// its own two records disagree. **A merchant wanting any of them already has them on the merchant
/// card**, which is the right place for them.
class ShopperParcel {
  const ShopperParcel({
    required this.reference,
    required this.state,
    required this.serverStateLabel,
    required this.cancelledInFlight,
    required this.items,
    this.carrier,
    this.trackingNumber,
    this.dispatchedAt,
    this.deliveredAt,
    this.cancelledAt,
  });

  /// The merchant's own reference for the parcel, which is what the customer quotes back.
  final String reference;

  /// One of [ShipmentStates.recorded], or `''` when the stored value names none.
  ///
  /// A `draft` cannot reach here from a correct server, and this class does **not** filter one out
  /// if it does: the exclusion is the server's rule and `Inv008ShopperShipmentsTest` asserts it
  /// there. A second copy of the rule in the client would be a second place for it to drift.
  final String state;

  /// The server's rendered sentence for [state]. Kept, and printed only when [state] is `''`.
  final String serverStateLabel;

  /// Cancelled AFTER it had already departed — the one cancellation the customer has seen.
  ///
  /// It is shown rather than removed, which is the server's decision: the shopper has already had
  /// that tracking number, so the honest answer is that it is not coming and the units are back on
  /// the order.
  final bool cancelledInFlight;

  final String? carrier;
  final String? trackingNumber;
  final String? dispatchedAt;
  final String? deliveredAt;
  final String? cancelledAt;

  /// What this parcel holds of each order line.
  final List<ShipmentShippedLine> items;

  /// Units in this parcel.
  int get units => items.fold<int>(0, (int sum, ShipmentShippedLine l) => sum + l.quantity);

  /// What to print for [state].
  ///
  /// The key when this app knows it, and otherwise the SERVER'S OWN SENTENCE — the direction
  /// `OrderSource.labelFor` established: a value the client cannot name is still shown, because the
  /// server is the authority on its own vocabulary and an empty cell is a statement that there is
  /// nothing there. With neither available, [ShipmentStates.labelFor] names it unreadable rather
  /// than leaving the row blank.
  String get stateLabel {
    if (state.isNotEmpty) return ShipmentStates.labelFor(state);
    if (serverStateLabel.trim().isNotEmpty) return serverStateLabel.trim();

    return ShipmentStates.labelFor('');
  }

  factory ShopperParcel.fromJson(Map<String, dynamic> json) => ShopperParcel(
        reference: json['reference']?.toString() ?? '',
        state: ShipmentStates.stateOf(json['state']),
        serverStateLabel: json['state_label']?.toString() ?? '',
        cancelledInFlight: json['cancelled_in_flight'] == true,
        carrier: _text(json['carrier']),
        trackingNumber: _text(json['tracking_number']),
        dispatchedAt: _text(json['dispatched_at']),
        deliveredAt: _text(json['delivered_at']),
        cancelledAt: _text(json['cancelled_at']),
        items: _listOf(json['items'])
            .map(ShipmentShippedLine.fromJson)
            .toList(growable: false),
      );
}

/// ONE ORDER LINE, ON THE SHOPPER'S BASIS.
///
/// [shippable] is the figure both audiences start from — `ordered − withdrawn`, the one place a
/// return, an exchange or a cancelled order is subtracted — so this is not a rival to
/// [ShipmentLine]: the two differ only in which parcels were counted as shipped.
class ShopperShipmentLine {
  const ShopperShipmentLine({
    required this.lineKey,
    required this.name,
    required this.ordered,
    required this.shippable,
    required this.shipped,
    required this.remaining,
  });

  /// The ORDER'S own key for the line — `orders.product_json`'s array key, as a string.
  final String lineKey;
  final String name;
  final int ordered;
  final int shippable;
  final int shipped;
  final int remaining;

  factory ShopperShipmentLine.fromJson(Map<String, dynamic> json) => ShopperShipmentLine(
        lineKey: json['line_key']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        ordered: _asInt(json['ordered']),
        shippable: _asInt(json['shippable']),
        shipped: _asInt(json['shipped']),
        remaining: _asInt(json['remaining']),
      );
}

/// The maps of a JSON list, or nothing. A scalar where a list belongs is a payload this app cannot
/// read, and a screen that cannot draw is worse than one that draws an empty section.
List<Map<String, dynamic>> _listOf(Object? raw) => raw is List
    ? raw.whereType<Map<String, dynamic>>().toList(growable: false)
    : const <Map<String, dynamic>>[];

/// Null for an absent, null or blank string, so a caller can tell "the server said nothing" from
/// "the server said the empty string".
String? _text(Object? raw) {
  final String value = raw?.toString().trim() ?? '';

  return value.isEmpty ? null : value;
}

/// `int.tryParse` over the string form, for the reason `order_shipment.dart`'s own `_asInt` records:
/// a JSON number arrives as an `int`, a `double` or a numeric string depending on the driver.
int _asInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is double) return raw.round();

  return int.tryParse(raw?.toString() ?? '') ?? 0;
}
