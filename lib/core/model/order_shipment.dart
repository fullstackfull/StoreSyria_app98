import 'package:get/get.dart';

/// `INV-008` — RECORDED SHIPMENTS, CLIENT SIDE: THE PARCELS, THE REMAINDER, AND THE STATES.
/// =================================================================================================
///
/// The owner's ruling of 2026-12-05 approves *"proper recorded shipments with an independent
/// shipment data model"*, with *"order-line quantities and partial fulfilment"*, and asks that the
/// order-level fulfilment status be *"derived or reconciled from authoritative shipment transitions
/// so the two cannot silently disagree"*.
///
/// -------------------------------------------------------------------------------------------------
/// WHAT THESE CLASSES ARE, AND WHAT THEY ARE NOT
/// -------------------------------------------------------------------------------------------------
///
/// They are READERS of a payload and a PREDICATE over four strings. They touch no network and hold
/// no state, and they decide exactly one thing: which controls a screen may draw. **The server is
/// the authority on every actual move and every bound.** `api/admin/orders/shipment` recomputes what
/// the order has left to ship inside a transaction holding a row lock, and
/// `api/admin/orders/shipment-state` applies the transition rules as a conditional UPDATE — so a
/// refusal here is printed from the server's own sentence rather than guessed at.
///
/// **NOTHING IN THIS FILE DERIVES THE ORDER'S SHIPPING POSITION.** `shipment_fulfilment` arrives on
/// the wire, computed by the server from the rows on every read and stored in no column, which is
/// what makes the rows and the reported status unable to disagree. A client-side recount of
/// `ordered - shipped` would be a second derivation that drifts the first time the server learns
/// about a new way units leave an order — a cancellation, a return, an exchange — and this product
/// has all three.
///
/// WHY THE STATE ADJACENCY IS COPIED HERE WHEN THE FULFILMENT STATUS IS NOT. The payload carries each
/// parcel's `state` and no `targets` list, and repo A's contract ratchet
/// (`Inv008ShipmentsAreAdditiveForOldClientsContractTest`) pins the seven added keys so a client
/// already on a merchant's phone keeps parsing the same payload. Four states and four legal moves is
/// a closed, tiny fact; `test/models/order_shipment_test.dart` asserts every one of them against the
/// server's own machine, transcribed.
class ShipmentStates {
  const ShipmentStates._();

  /// Recorded and not yet gone: a packed box on a bench.
  static const String draft = 'draft';

  /// With the courier.
  static const String dispatched = 'dispatched';

  /// Received by the customer.
  static const String delivered = 'delivered';

  /// Withdrawn. **The only state that releases its units back to the order.**
  static const String cancelled = 'cancelled';

  /// Every state the server will store, in workflow order.
  static const List<String> recorded = <String>[draft, dispatched, delivered, cancelled];

  /// The states in which a parcel has physically LEFT.
  ///
  /// A DIFFERENT QUESTION FROM "does it hold units": a `draft` parcel HOLDS its units (otherwise a
  /// merchant could defeat the over-ship bound by making drafts) and has not departed. The server
  /// reconciles its divergence verdicts on this distinction, and conflating the two put an amber
  /// notice on the happy path.
  static const List<String> departed = <String>[dispatched, delivered];

  /// The server's own adjacency, transcribed from `App\Support\Orders\ShipmentState::TRANSITIONS`.
  ///
  /// `draft` → dispatch or cancel · `dispatched` → deliver or cancel · `delivered` and `cancelled`
  /// are TERMINAL. A delivered parcel is not cancellable: the goods are with the customer, and
  /// undoing that is a RETURN, which is a different workflow with an inspection gate of its own.
  static const Map<String, List<String>> _transitions = <String, List<String>>{
    draft: <String>[dispatched, cancelled],
    dispatched: <String>[delivered, cancelled],
    delivered: <String>[],
    cancelled: <String>[],
  };

  /// The state a stored value names, or `''` when it names none.
  ///
  /// Compared STRICTLY, which is the server's posture: `'Draft'`, `'draft '` and `0` are
  /// unrecognised rather than coerced, because the only writer of that column stores the four
  /// literals and nothing else — so a value that is not one of them was not written by this product,
  /// and guessing which state a human meant is how a workflow invents a state nobody declared.
  static String stateOf(Object? raw) {
    if (raw is! String) return '';

    return recorded.contains(raw) ? raw : '';
  }

  /// The moves a screen may offer out of [from]. Empty for a terminal or unrecognised state.
  static List<String> targetsFrom(String from) =>
      List<String>.unmodifiable(_transitions[from] ?? const <String>[]);

  /// Whether a parcel in [state] has left.
  static bool hasLeft(String state) => departed.contains(state);

  /// The display name of a state, in the merchant's language.
  ///
  /// NOT `state.tr`. GetX returns the KEY when a lookup misses, so an unrecognised value would be
  /// printed to the merchant verbatim — the defect `getOrderLabel`'s `default:` records, where
  /// `'unknown'` had no entry and rendered the raw lowercase word.
  /// [serverLabel] is the payload's `state_label` and is used ONLY for a state this app cannot
  /// name. It is never preferred over a known state: `ShipmentPayload` resolves it through
  /// `OrderStatusContract::localeForRequest()`, which reads `users.language` — the account's
  /// STORED language, which a merchant changes on the web and not in this app — so printing it
  /// over a state the app can translate would put the account's language inside a screen running
  /// in the phone's. That is the defect `D-30` closed on the plan screen's status row.
  static String labelFor(String state, {String serverLabel = ''}) {
    switch (state) {
      case draft:
        return 'shipment_state_draft'.tr;
      case dispatched:
        return 'shipment_state_dispatched'.tr;
      case delivered:
        return 'shipment_state_delivered'.tr;
      case cancelled:
        return 'shipment_state_cancelled'.tr;
      default:
        return serverLabel.trim().isNotEmpty
            ? serverLabel.trim()
            : 'shipment_state_unrecognised'.tr;
    }
  }

  /// What the control that moves a parcel to [target] should say.
  static String controlLabelFor(String target) {
    switch (target) {
      case dispatched:
        return 'mark_as_dispatched'.tr;
      case delivered:
        return 'mark_as_delivered'.tr;
      case cancelled:
        return 'cancel_the_shipment'.tr;
      default:
        return 'shipment_state_unrecognised'.tr;
    }
  }

  /// Why a screen is drawing no controls for a parcel: it is finished, or it cannot be read.
  ///
  /// NAMED RATHER THAN LEFT BLANK, and the two facts really are different: a delivered or cancelled
  /// parcel genuinely has nowhere to go, while an unrecognised stored state is a record nobody can
  /// read. A blank card would make them look like one.
  static String noTargetsReasonFor(String state) {
    if (state == delivered || state == cancelled) return 'shipment_no_further_step'.tr;

    return 'shipment_state_unrecognised'.tr;
  }
}

/// The order-level shipping positions the server derives, and the divergence verdicts it reports.
///
/// THE KEYS ARE THE SERVER'S STABLE ONES and the LABELS ARE RESOLVED FROM THE KEY, never from the
/// server's string: the admin API does not run `SetLocate`, so a `*_label` arrives in whichever
/// language the request resolved — the same reason `order_detail_screen.dart` translates the integer
/// `order_status` through `StatusBadgeHelper.getOrderLabel` instead of printing `order_status_text`.
class ShipmentFulfilment {
  const ShipmentFulfilment._();

  static const String nothingToShip = 'nothing_to_ship';
  static const String unshipped = 'unshipped';
  static const String partiallyShipped = 'partially_shipped';
  static const String fullyShipped = 'fully_shipped';
  static const String unreadable = 'unreadable';

  static const List<String> all = <String>[
    nothingToShip,
    unshipped,
    partiallyShipped,
    fullyShipped,
    unreadable,
  ];

  /// [serverLabel] is `shipment_fulfilment_label`, used ONLY for a value this app cannot name —
  /// see the locale reasoning on [ShipmentStates.labelFor].
  static String labelFor(String fulfilment, {String serverLabel = ''}) {
    switch (fulfilment) {
      case nothingToShip:
        return 'shipment_nothing_to_ship'.tr;
      case unshipped:
        return 'shipment_not_shipped'.tr;
      case partiallyShipped:
        return 'shipment_partially_shipped'.tr;
      case fullyShipped:
        return 'shipment_fully_shipped'.tr;
      case unreadable:
        return 'shipment_record_unreadable'.tr;
      default:
        return serverLabel.trim().isNotEmpty
            ? serverLabel.trim()
            : 'shipment_state_unrecognised'.tr;
    }
  }
}

/// ONE LINE OF AN ORDER, AND HOW MANY OF ITS UNITS ARE STILL SHIPPABLE.
///
/// [lineKey] is the ORDER'S OWN key for the line — `orders.product_json`'s array key, which the
/// server sends as a string because `json_decode($json, true)` yields `'0'`, `'1'` for a JSON list
/// and arbitrary strings for an object. **A write must send this key back verbatim**; an index into
/// this list is not it, because a line the merchant returned may be absent from the figures while
/// its neighbours keep their original keys.
class ShipmentLine {
  ShipmentLine({
    required this.lineKey,
    required this.productId,
    required this.variantId,
    required this.name,
    required this.ordered,
    required this.withdrawn,
    required this.shipped,
    required this.remaining,
  });

  final String lineKey;
  final int productId;
  final int variantId;
  final String name;

  /// What the customer bought, before anything was withdrawn.
  final int ordered;

  /// Units no longer shippable: cancelled, returned or exchanged.
  final int withdrawn;

  /// Units already on a live parcel.
  final int shipped;

  /// What a new parcel may still take. **The server re-checks this inside a lock**, so it is an
  /// affordance here and never the control.
  final int remaining;

  /// What may still be shipped of this line at all, ever.
  ///
  /// `ordered` is what the customer bought BEFORE anything was withdrawn, and [withdrawn] counts
  /// units cancelled, returned or exchanged — so `ordered` is the wrong denominator for "how much
  /// of this line is done". A line of three with one returned can only ever ship two: against
  /// `ordered` it reads a third complete when it is half complete, and the missing third reads as
  /// the merchant's outstanding work when nobody owes it.
  int get shippable => (ordered - withdrawn).clamp(0, ordered);

  /// The one sentence to show beside this line, with its tone. Never called for an empty line —
  /// [ShipmentPosition.standingFor], which owns the decision about whether to say anything.
  ShipmentLineStanding get standing {
    if (shippable <= 0) {
      return ShipmentLineStanding(
        label: 'shipment_line_all_withdrawn'
            .trParams(<String, String>{'count': withdrawn.toString()}),
        tone: ShipmentLineTone.withdrawn,
      );
    }

    // `>=` and not `==`: the server re-checks the bound inside a lock, and a figure above the
    // shippable count would be a disagreement this caption must not render as arithmetic.
    if (shipped >= shippable) {
      return ShipmentLineStanding(
        label: 'shipment_line_all_shipped'
            .trParams(<String, String>{'count': shippable.toString()}),
        tone: ShipmentLineTone.shipped,
      );
    }

    if (shipped > 0) {
      return ShipmentLineStanding(
        label: 'shipment_line_partially_shipped'.trParams(<String, String>{
          'shipped': shipped.toString(),
          'total': shippable.toString(),
        }),
        tone: ShipmentLineTone.partial,
      );
    }

    return ShipmentLineStanding(
      label: 'shipment_line_not_shipped'.tr,
      tone: ShipmentLineTone.pending,
    );
  }

  factory ShipmentLine.fromJson(Map<String, dynamic> json) => ShipmentLine(
        lineKey: json['line_key']?.toString() ?? '',
        productId: _asInt(json['product_id']),
        variantId: _asInt(json['variant_id']),
        name: json['name']?.toString() ?? '',
        ordered: _asInt(json['ordered']),
        withdrawn: _asInt(json['withdrawn']),
        shipped: _asInt(json['shipped']),
        remaining: _asInt(json['remaining']),
      );
}

/// ONE RECORDED PARCEL.
class OrderShipment {
  OrderShipment({
    required this.id,
    required this.reference,
    required this.state,
    this.carrier,
    this.trackingNumber,
    this.dispatchedAt,
    this.deliveredAt,
    this.cancelledAt,
    this.notes,
    this.serverStateLabel = '',
    this.lines = const <ShipmentShippedLine>[],
  });

  final int id;
  final String reference;

  /// The STABLE key, one of [ShipmentStates.recorded], or `''` for a value this app does not know.
  final String state;

  final String? carrier;
  final String? trackingNumber;
  final String? dispatchedAt;
  final String? deliveredAt;
  final String? cancelledAt;
  final String? notes;

  /// The payload's `state_label`, kept ONLY as the fallback for a [state] this app cannot name.
  /// Read [stateLabel], never this.
  final String serverStateLabel;

  final List<ShipmentShippedLine> lines;

  /// WHAT THE PARCEL ROW PRINTS: this app's own translation of [state], or the server's sentence
  /// for a state it has never been taught. See [ShipmentStates.labelFor] for why that order and
  /// not the other.
  String get stateLabel => ShipmentStates.labelFor(state, serverLabel: serverStateLabel);

  /// The moves a screen may offer for this parcel.
  List<String> get targets => ShipmentStates.targetsFrom(state);

  /// Whether this parcel has physically left.
  bool get hasLeft => ShipmentStates.hasLeft(state);

  factory OrderShipment.fromJson(Map<String, dynamic> json) => OrderShipment(
        id: _asInt(json['id']),
        reference: json['reference']?.toString() ?? '',
        state: ShipmentStates.stateOf(json['state']),
        carrier: json['carrier']?.toString(),
        trackingNumber: json['tracking_number']?.toString(),
        /// `?.toString()` rather than a cast: these are database timestamps the server passes
        /// through verbatim, so one can arrive as a string from MySQL and, on a driver that hands
        /// back a DateTime or from a re-decoded payload, as something else.
        dispatchedAt: json['dispatched_at']?.toString(),
        deliveredAt: json['delivered_at']?.toString(),
        cancelledAt: json['cancelled_at']?.toString(),
        serverStateLabel: json['state_label']?.toString() ?? '',
        notes: json['notes']?.toString(),
        lines: json['lines'] is List
            ? (json['lines'] as List)
                .whereType<Map<String, dynamic>>()
                .map(ShipmentShippedLine.fromJson)
                .toList(growable: false)
            : const <ShipmentShippedLine>[],
      );
}

/// One product line's shipping standing: the sentence, already in the merchant's language, and the
/// tone a screen should paint it in.
///
/// THE COPY DECISION LIVES HERE AND NOT IN THE WIDGET, which is the position `OrderSource.labelFor`
/// and `ShipmentFulfilment.labelFor` already take in this app: a caption chosen in a `build()` is a
/// caption no test can reach without mounting a screen.
class ShipmentLineStanding {
  const ShipmentLineStanding({required this.label, required this.tone});

  final String label;
  final ShipmentLineTone tone;
}

/// The four standings a line can be in. A TONE, not a colour — the screens own their palettes, and
/// a model that named a `Color` would have to know which theme it was being read in.
enum ShipmentLineTone {
  /// Everything shippable has gone.
  shipped,

  /// Some of it has gone.
  partial,

  /// None of it has gone, on an order where something else has.
  pending,

  /// None of it can ever go: every unit was cancelled, returned or exchanged.
  withdrawn,
}

/// What one parcel holds of one order line.
class ShipmentShippedLine {
  ShipmentShippedLine({
    required this.lineKey,
    required this.productId,
    required this.variantId,
    required this.quantity,
  });

  final String lineKey;
  final int productId;
  final int variantId;
  final int quantity;

  factory ShipmentShippedLine.fromJson(Map<String, dynamic> json) => ShipmentShippedLine(
        lineKey: json['line_key']?.toString() ?? '',
        productId: _asInt(json['product_id']),
        variantId: _asInt(json['variant_id']),
        quantity: _asInt(json['quantity']),
      );
}

/// THE ORDER'S WHOLE SHIPPING POSITION, as the server reports it — the read endpoint and both writes
/// carry exactly these seven keys, through one shaper (`App\Support\Api\ShipmentPayload`).
///
/// IT FAILS CLOSED AND SAYS SO. An absent or unreadable payload gives [fulfilment] `unreadable` and
/// [remaining] `0`, so a screen shows "the record could not be read" rather than offering a merchant
/// the whole order to ship again. Reporting "nothing shipped" for a read that could not answer is
/// how units that have already gone out get shipped twice.
class ShipmentPosition {
  ShipmentPosition({
    required this.fulfilment,
    required this.remaining,
    required this.reconciliation,
    required this.reconciliationLabel,
    required this.shipments,
    required this.lines,
    this.serverFulfilmentLabel = '',
    this.fulfilmentIsNamed = true,
  });

  final String fulfilment;
  final int remaining;

  /// The payload's `shipment_fulfilment_label`, kept ONLY as the fallback for a value this app
  /// cannot name. Read [fulfilmentLabel], never this — the server resolves it from
  /// `users.language`, not from the phone's locale.
  final String serverFulfilmentLabel;

  /// Whether [fulfilment] is a value this app can name, as opposed to one normalised INTO
  /// [ShipmentFulfilment.unreadable] because the server sent something new.
  ///
  /// THE TWO ARE DIFFERENT FACTS AND ONLY THIS FLAG KEEPS THEM APART. An absent payload is
  /// genuinely unreadable and must say so. A payload carrying `awaiting_customs` is perfectly
  /// readable BY THE SERVER, which sent a sentence for it — telling the merchant "the record
  /// could not be read" there would be false. The normalisation itself is unchanged, so [readable]
  /// still answers false and every logic path keyed on it still fails closed. ([canShipMore] is
  /// `remaining > 0` alone and was never keyed on readability — checked, not assumed.)
  final bool fulfilmentIsNamed;

  /// The server's divergence verdict between the parcels and `orders.delivered_status`.
  ///
  /// `agrees` when they say the same thing. Anything else is a disagreement the server has
  /// classified and **deliberately not repaired**: nine other doors write that column and what it
  /// should mean once parcels exist is an open question for the owner, so the app REPORTS it.
  final String reconciliation;

  /// The sentence to show for [reconciliation] — **the SERVER's own words**, unlike every other
  /// label here, because this is the one string whose vocabulary is a product decision in flight
  /// and a client copy would be the version that goes stale.
  final String reconciliationLabel;

  final List<OrderShipment> shipments;
  final List<ShipmentLine> lines;

  static const String _agrees = 'agrees';

  /// Whether the parcels and the order status disagree.
  bool get diverges => reconciliation.isNotEmpty && reconciliation != _agrees;

  /// Whether anything of this order may still go on a parcel.
  bool get canShipMore => remaining > 0;

  /// Whether the record could be read at all.
  bool get readable => fulfilment != ShipmentFulfilment.unreadable;

  /// HOW MANY PARCELS ARE PACKED AND NOT YET HANDED OVER.
  ///
  /// `INV-008`. The merchant's figures count the states that COMMIT units (`draft` + `dispatched` +
  /// `delivered`) while the customer is told only what has DEPARTED, so these parcels are exactly
  /// the reason this card and the shopper's page can report different counts of the same order.
  /// Naming them is what lets the order screen say WHY instead of leaving a merchant on a phone call
  /// to contradict their own storefront; `ShopperShipmentView` is the other half.
  ///
  /// A COUNT OF ROWS AND NOT A RECONCILIATION. It compares nothing and judges nothing — the server
  /// owns both counts, and the divergence verdict it does publish is [reconciliation], which is
  /// about `orders.delivered_status` and a different question entirely.
  int get draftParcels =>
      shipments.where((OrderShipment s) => s.state == ShipmentStates.draft).length;

  String get fulfilmentLabel => fulfilmentIsNamed
      ? ShipmentFulfilment.labelFor(fulfilment)
      : ShipmentFulfilment.labelFor('', serverLabel: serverFulfilmentLabel);

  /// WHERE ONE PRODUCT LINE OF THIS ORDER STANDS, or `null` when there is nothing to say.
  ///
  /// `shipment_lines` has been on the wire and parsed since `INV-008`, and was read in exactly one
  /// place — the record-a-parcel sheet, filtered to `remaining > 0`, i.e. only to decide what a new
  /// parcel may take. So the order detail could tell a merchant that three units were left and not
  /// which products they belonged to, with the answer already on the device.
  ///
  /// ── THE MATCH, AND WHY IT FAILS CLOSED ─────────────────────────────────────────────────────────
  ///
  /// [ShipmentLine.lineKey] is the stored `product_json` array KEY — `OrderShipments`' own `$slot`,
  /// preserved through `Order::order_detail()`'s `$products[$key] = [...]` — and the app's product
  /// list is built from that same decoded array in that same order, so position is the match the
  /// server's contract offers. It is nevertheless a positional coupling between two independently
  /// built lists, so [productId] is checked too and a disagreement answers `null`. Attributing
  /// "2 shipped" to the wrong product is how a merchant ships the same units twice, which is worse
  /// than saying nothing.
  ///
  /// ── THE SEAM ───────────────────────────────────────────────────────────────────────────────────
  ///
  /// An order with no parcel recorded and nothing withdrawn answers `null` for every line, so the
  /// commonest order in the system renders exactly as it did before this change. Without that gate
  /// every line of every unshipped order would carry an identical "Not shipped yet" caption saying
  /// what the order-level tile says once.
  ShipmentLineStanding? standingFor({required int index, required String? productId}) {
    if (!readable || lines.isEmpty) return null;

    final int? rowProduct = int.tryParse((productId ?? '').trim());
    if (rowProduct == null || rowProduct <= 0) return null;

    final String key = index.toString();

    for (final ShipmentLine line in lines) {
      if (line.lineKey != key) continue;

      // FAIL CLOSED: the position matched and the product did not, so the lists are not aligned.
      if (line.productId != rowProduct) return null;

      if (line.ordered <= 0) return null;

      // Nothing recorded and nothing withdrawn: this line is in the state the whole order is in,
      // and the order-level tile already says so.
      if (shipments.isEmpty && line.withdrawn <= 0) return null;

      return line.standing;
    }

    return null;
  }

  factory ShipmentPosition.empty() => ShipmentPosition(
        fulfilment: ShipmentFulfilment.unreadable,
        remaining: 0,
        reconciliation: '',
        reconciliationLabel: '',
        shipments: const <OrderShipment>[],
        lines: const <ShipmentLine>[],
      );

  factory ShipmentPosition.fromJson(Map<String, dynamic>? json) {
    if (json == null) return ShipmentPosition.empty();

    final fulfilment = json['shipment_fulfilment']?.toString() ?? '';
    final bool named = ShipmentFulfilment.all.contains(fulfilment) || fulfilment.trim().isEmpty;

    return ShipmentPosition(
      fulfilment: ShipmentFulfilment.all.contains(fulfilment)
          ? fulfilment
          : ShipmentFulfilment.unreadable,
      serverFulfilmentLabel: json['shipment_fulfilment_label']?.toString() ?? '',
      fulfilmentIsNamed: named,
      remaining: _asInt(json['shipment_remaining']),
      reconciliation: json['shipment_reconciliation']?.toString() ?? '',
      reconciliationLabel: json['shipment_reconciliation_label']?.toString() ?? '',
      shipments: json['shipments'] is List
          ? (json['shipments'] as List)
              .whereType<Map<String, dynamic>>()
              .map(OrderShipment.fromJson)
              .toList(growable: false)
          : const <OrderShipment>[],
      lines: json['shipment_lines'] is List
          ? (json['shipment_lines'] as List)
              .whereType<Map<String, dynamic>>()
              .map(ShipmentLine.fromJson)
              .toList(growable: false)
          : const <ShipmentLine>[],
    );
  }
}

/// THE BODY OF `POST api/admin/orders/shipment`.
///
/// SPELLED IN EXACTLY ONE PLACE, so a contract change is one edit in this file — the position
/// `CodCollectionRequest` takes, for the reason the three order endpoints in `base_api.dart` record:
/// a shape written inline is outside the cross-repository manifest.
///
/// **NO `store_id`.** The server derives the store from the ORDER row after
/// `OrderPolicy::updateStatus` has authorised the caller, because a tenant predicate built from
/// caller-supplied input only compares the caller's own two values.
///
/// THE QUANTITIES GO AS INTEGERS KEYED BY `line_key`, which is the order's own key for the line and
/// not an index into any list this app holds. An empty [units] map is sent as-is rather than
/// suppressed: the server refuses it with a sentence that says what to do, and swallowing it here
/// would leave a merchant pressing a button that does nothing.
class ShipmentRecordRequest {
  ShipmentRecordRequest({
    required this.orderId,
    required this.units,
    this.reference,
    this.carrier,
    this.trackingNumber,
    this.notes,
  });

  final int orderId;

  /// `line_key` → units in this parcel.
  final Map<String, int> units;

  final String? reference;
  final String? carrier;
  final String? trackingNumber;
  final String? notes;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'order_id': orderId,
        'lines': units,
        // ABSENT AND EMPTY ARE DIFFERENT INSTRUCTIONS for the reference: absent means "generate
        // one", so a blank field is left OUT rather than sent as an empty string.
        if ((reference ?? '').trim().isNotEmpty) 'reference': reference!.trim(),
        if ((carrier ?? '').trim().isNotEmpty) 'carrier': carrier!.trim(),
        if ((trackingNumber ?? '').trim().isNotEmpty) 'tracking_number': trackingNumber!.trim(),
        if ((notes ?? '').trim().isNotEmpty) 'notes': notes!.trim(),
      };
}

/// `int.tryParse` over the string form, because a JSON number can arrive as an `int`, a `double`, or
/// a numeric string depending on the driver and whether the payload has been re-decoded. A value
/// that is none of those reads as 0 rather than throwing — a screen that cannot draw is worse than
/// one that draws a zero, and the server is the authority on every figure that matters.
int _asInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is double) return raw.round();

  return int.tryParse(raw?.toString() ?? '') ?? 0;
}
