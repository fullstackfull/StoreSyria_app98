import 'package:get/get.dart';

/// `P04-FL-03` / `J57` -- THE CASH-COLLECTION RECORDING CONTRACT, IN ONE PLACE.
/// =================================================================================================
///
/// WHY THIS FILE EXISTS, AND IT IS NOT PARITY FOR ITS OWN SAKE.
///
/// Repo A's `P04-COD-01` promoted the `cod_collection_events` migration, which flipped
/// `CodSettlementRule::mechanismIsAvailable()` from false to true -- and that predicate gates BOTH
/// payment-status doors, including `Api\DashboardController::updateStatus()`, which is the only
/// endpoint this app has ever written an order's payment status through
/// (`OrderRepository.updateOrderStatus`). So from that merge on, a merchant marking a COD order
/// **Paid** in this app is refused with `CodSettlementRule::MESSAGE_EVIDENCE_REQUIRED` --
/// *"Record the cash collection before marking this order paid."* -- and before this slice there
/// was nowhere in the app to record one. `grep -rln 'cod.collection' lib/` returned nothing.
///
/// That is the failure mode owner ruling `J57` refused in terms: *"Complete the approved collection
/// and settlement workflow rather than declaring the functionality complete through a disabled door
/// alone."* A refusal whose remedy is unreachable from the surface that shows it is the same locked
/// door, one client over.
///
/// -------------------------------------------------------------------------------------------------
///  THE SHAPE IS PROVISIONAL, SO IT IS SPELLED ONCE
/// -------------------------------------------------------------------------------------------------
///
/// `Api\CodCollectionRecordingController` is under independent review and `collector_id` /
/// `collector_type` are specifically what the reviewer is examining -- repo A's own `J410` option D
/// work. [CodCollectionRequest.toJson] is therefore the ONLY place in this app that spells the
/// request body, so a contract change is one edit here rather than a hunt through a screen, a
/// repository and a controller. `test/models/cod_collection_test.dart` asserts the key set in both
/// directions, so an incomplete edit fails rather than posting a body with a stale key.
///
/// -------------------------------------------------------------------------------------------------
///  THERE IS NO `store_id`, AND THAT IS THE ENDPOINT'S DESIGN RATHER THAN AN OMISSION HERE
/// -------------------------------------------------------------------------------------------------
///
/// The server derives the store from the ORDER row, after `OrderPolicy::recordCashCollection` has
/// authorised the caller: `CodCollectionService::record()` files the event under
/// `$order->store_id`. A tenant predicate built from caller-supplied input only compares the
/// caller's own two values with each other, which CLAUDE.md records as having produced four
/// separate defects. `OrderRepository.updateFulfilmentStage` carries the same note for the same
/// reason and is the authorised `ORD-008` precedent this follows.
///
/// `recorded_by` AND `recorded_by_type` ARE ALSO ABSENT, and that one is a security property rather
/// than a convenience: the server writes the authenticated user's id and the literal `'user'`,
/// because a caller-supplied `recorded_by_type=deliveryboy` would let a merchant self-attest a
/// COURIER confirmation -- which is the whole of what repo A's `J410` reported and `J270` answered.
/// They are not in its validator and this app must never offer them.
class CodCollectionRequest {
  const CodCollectionRequest({
    required this.orderId,
    required this.collectorType,
    required this.collectorId,
    required this.amount,
    required this.collectedAt,
    required this.evidence,
  });

  /// `orders.id` -- the NUMERIC id the detail payload carries as `id`, not the human
  /// `product_order_id` (`#1041`) that `updateOrderStatus` keys on. The two are different
  /// identifiers and posting the wrong one asks the server about an order that cannot exist.
  final int orderId;

  /// One of [CodCollector.all].
  final String collectorType;

  /// WHICH merchant, courier or company. Resolved against rows by
  /// `CodCollectionService::collectorDoesNotBelongToThisStore()`: a `merchant` against the store's
  /// own owner or its staff, a `courier` against the `delivery_boys` of the ORDER's store, and a
  /// `delivery_company` against nothing, because no such table exists yet.
  final int collectorId;

  /// The amount collected, AS THE MERCHANT TYPED IT.
  ///
  /// A String and not a double, deliberately. The server judges it with `is_numeric()` and compares
  /// `(float) $amount` against the order's own `final_price` within a tolerance, so whether a
  /// collection settles is ITS decision. Re-rounding or re-formatting money on the way out would be
  /// this client inventing a figure, and `final_price` arrives here as a String in the first place.
  final String amount;

  /// WHEN the cash changed hands -- not when the row was written. Reconciliation keys on this.
  final DateTime collectedAt;

  /// The supporting evidence. What counts as sufficient is the store owner's to define and the
  /// floor is server configuration (`config/cod.php`'s `evidence_reference_digits`), so this client
  /// asserts nothing about its content beyond not posting whitespace.
  final String evidence;

  /// ARABIC-INDIC DIGITS NORMALISED TO ASCII -- U+0660..U+0669.
  ///
  /// THIS IS A BILINGUAL DEFECT AND NOT A HYPOTHETICAL. Arabic is this product's primary language,
  /// an Arabic keyboard emits those code points for the digits, and PHP's `is_numeric()` answers
  /// **false** for every one of them. So a merchant typing `١٥٠` would have been refused with a
  /// message about a number they can read on their own screen, with no way to tell what was wrong.
  ///
  /// A TRANSLITERATION, NOT A SANITISER. Only the ten digits are rewritten; every other character
  /// is left exactly as typed. Stripping an unexpected character would make `is_numeric()` pass on
  /// a value the merchant did not enter, which is worse than a refusal that names the field.
  static String asciiDigits(String input) {
    const int arabicZero = 0x0660;

    return String.fromCharCodes(
      input.runes.map((int rune) {
        final int offset = rune - arabicZero;

        return offset >= 0 && offset <= 9 ? 0x30 + offset : rune;
      }),
    );
  }

  /// The body of `POST api/admin/orders/cod-collection`.
  ///
  /// `collected_at` CARRIES ITS UTC OFFSET. The server normalises with `strtotime()` and stores
  /// `date('Y-m-d H:i:s', ...)` in the APPLICATION timezone, which `config/app.php` defaults to
  /// UTC. A bare local wall clock would therefore be read as UTC, and a collection a Damascus
  /// merchant recorded at 14:00 would be stored as 14:00 UTC -- three hours late, in the one field
  /// reconciliation keys on. `strtotime()` honours an ISO-8601 offset, so sending one removes the
  /// guess entirely. There is no web form to diverge from: repo A's web door is an API route with
  /// no Blade view.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'order_id': orderId,
        'collector_type': collectorType,
        'collector_id': collectorId,
        'amount': asciiDigits(amount.trim()),
        'collected_at': _iso8601WithOffset(collectedAt),
        'evidence': evidence.trim(),
      };

  /// `2026-12-05T14:30:00+03:00`, or `...Z` for a UTC instant.
  ///
  /// Written out rather than taken from `toIso8601String()`, which drops the offset for a local
  /// DateTime and emits microseconds -- neither of which `strtotime()` needs and the first of which
  /// is the defect this method exists to avoid.
  static String _iso8601WithOffset(DateTime at) {
    String two(int value) => value.toString().padLeft(2, '0');

    final String date =
        '${at.year.toString().padLeft(4, '0')}-${two(at.month)}-${two(at.day)}';
    final String time = '${two(at.hour)}:${two(at.minute)}:${two(at.second)}';

    if (at.isUtc) return '${date}T${time}Z';

    final Duration offset = at.timeZoneOffset;
    final String sign = offset.isNegative ? '-' : '+';
    final Duration magnitude = offset.abs();

    return '$date' 'T' '$time$sign${two(magnitude.inHours)}'
        ':${two(magnitude.inMinutes.remainder(60))}';
  }
}

/// WHO TOOK THE CASH. `CodCollectionService::COLLECTOR_TYPES`, transcribed.
///
/// Three answers and not free text: an unrecognised fourth is a mistake rather than a new kind of
/// collector, and the server refuses it by name. Transcribed rather than fetched because there is
/// no endpoint that publishes the vocabulary, and pinned by `test/models/cod_collection_test.dart`
/// so the transcription cannot drift silently.
class CodCollector {
  const CodCollector._();

  /// The store's own owner, or a staff member of that store.
  static const String merchant = 'merchant';

  /// A `delivery_boys` row of the ORDER's store.
  static const String courier = 'courier';

  /// A delivery company. Resolved against no table, because none exists yet -- repo A's service
  /// says so in terms and keeps the positive-integer check and nothing more, because refusing it
  /// would remove the only way to record a delivery company's collection at all.
  static const String deliveryCompany = 'delivery_company';

  static const List<String> all = <String>[merchant, courier, deliveryCompany];

  /// The merchant-facing name, in the merchant's own language.
  static String labelFor(String type) {
    switch (type) {
      case merchant:
        return 'cod_collector_merchant'.tr;
      case courier:
        return 'cod_collector_courier'.tr;
      case deliveryCompany:
        return 'cod_collector_delivery_company'.tr;
      default:
        return type;
    }
  }
}

/// WHAT THE SERVER DID WITH A RECORDED COLLECTION -- recorded, and whether it SETTLES.
///
/// TWO FACTS AND NOT ONE, because the merchant's next action depends on which. A recorded
/// collection that settles means the order may now be marked Paid; one that does not is the owner's
/// *"may remain pending"* case -- a merchant-entered courier collection awaiting that courier's own
/// confirmation through `Api\CodCourierConfirmationController`.
///
/// `payment_status` IS UNCHANGED BY THE CALL AND THAT IS THE POINT, not an omission: recording a
/// collection is deliberately not a settlement (owner decision `D-06`), so this reads back as
/// "still Unpaid, as expected".
class CodCollectionOutcome {
  const CodCollectionOutcome({
    required this.settles,
    required this.pendingReason,
    required this.orderId,
    required this.productOrderId,
    required this.paymentStatus,
  });

  /// Whether the server will now accept a Paid transition for this order.
  final bool settles;

  /// WHICH rule holds the settlement, when [settles] is false. One of
  /// `CodSettlementRule`'s `REASON_*` sentences, which an operator reading a support ticket can
  /// match against the log.
  final String? pendingReason;

  final int orderId;
  final String productOrderId;
  final String paymentStatus;

  /// IT FAILS CLOSED ON `settles`, WHICH IS OWNER RULING `J270` VERBATIM.
  ///
  /// *"An unconfirmed collection may remain pending, but must not be represented as settled."* So an
  /// absent, null or unrecognised `settles` reads as **pending**, and the screen shows a pending
  /// collection as pending.
  ///
  /// THIS IS THE OPPOSITE DEFAULT FROM `apiRefused`, deliberately, and the two are not
  /// inconsistent. There, absence must not start REFUSING screens that work today, so it fails
  /// open. Here, absence must not CLAIM that money has settled, so it fails closed. Each default is
  /// the one whose wrong answer costs less.
  factory CodCollectionOutcome.fromResponse(dynamic body) {
    final dynamic data = body is Map ? body['data'] : null;
    final Map<dynamic, dynamic> payload =
        data is Map ? data : const <dynamic, dynamic>{};

    final String reason = payload['settlement_pending_reason']?.toString() ?? '';

    return CodCollectionOutcome(
      settles: _isTrue(payload['settles']),
      pendingReason: reason.trim().isEmpty ? null : reason.trim(),
      orderId: int.tryParse(payload['order_id']?.toString() ?? '') ?? 0,
      productOrderId: payload['product_order_id']?.toString() ?? '',
      paymentStatus: payload['payment_status']?.toString() ?? '',
    );
  }

  /// Only an explicit true is true. Everything else -- absent, null, false, a word nobody has
  /// seen -- is pending.
  static bool _isTrue(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value == 1;

    final String text = value?.toString().trim().toLowerCase() ?? '';

    return text == 'true' || text == '1';
  }
}
