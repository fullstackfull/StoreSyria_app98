import 'package:get/get.dart';

/// `RET-003` / `RET-004` — AN EXCHANGE AGAINST A DELIVERED ORDER, CLIENT SIDE.
/// =================================================================================================
///
/// The merchant web panel has recorded exchanges against a delivered order since `RET-003`; the
/// admin API gained its door in the same change that added these classes
/// (`api/admin/order-exchanges` to read, `api/admin/order-exchange` to record), and this is the
/// reader and the request body the phone sends through it.
///
/// -------------------------------------------------------------------------------------------------
/// WHAT THESE CLASSES ARE, AND WHAT THEY ARE NOT
/// -------------------------------------------------------------------------------------------------
///
/// They are READERS of a payload and a BUILDER of one request body. They touch no network, hold no
/// state, and compute no money. **The server's `OrderExchange` engine is the authority on every
/// figure, the refund entitlement, the `Manage Order` gate and every refusal** — it recomputes the
/// difference and the settlement inside a transaction, and a refusal here is printed from the
/// server's own sentence rather than guessed at. A client that re-derived the difference would drift
/// the first time the engine learned a new clamp, and this product has several.
///
/// WHY MONEY IS A `String` AND NOT A `double`. The columns are `decimal(15,2)` and the server hands
/// them back already formatted by `number_format(..., 2, '.', '')` — a fixed-point decimal string
/// like `"70.00"` or, for a refund, `"-70.00"`. Parsing it to a `double` here would reintroduce the
/// binary-floating error the server's fixed format exists to avoid, and the screen only ever
/// DISPLAYS it. It is kept verbatim.
///
/// WHY THE DIRECTION AND SETTLEMENT KEYS ARE TRANSLATED FROM THE KEY, NEVER PRINTED RAW. The admin
/// API does not run `SetLocate`, so any `*_label` the server could send would arrive in the
/// account's STORED language rather than the phone's — the same reason `order_shipment.dart`
/// translates `state` through its own table. These labels are resolved from the stable key through
/// GetX, and an unrecognised key falls to a neutral sentence rather than a raw lowercase token.

/// The three ways an exchange can settle money, as `App\Services\OrderExchange` writes `direction`.
class ExchangeDirection {
  const ExchangeDirection._();

  /// No money moves: the replacement is worth what the returned line was.
  static const String even = 'even';

  /// The customer owes the difference (the replacement is dearer).
  static const String collectFromCustomer = 'collect_from_customer';

  /// The store owes the customer the difference (the replacement is cheaper).
  static const String refundToCustomer = 'refund_to_customer';

  static const List<String> all = <String>[even, collectFromCustomer, refundToCustomer];

  /// The direction a stored value names, or `''` when it names none. Compared STRICTLY, the server's
  /// posture — the only writer of the column stores these three literals and nothing else.
  static String directionOf(Object? raw) {
    if (raw is! String) return '';
    return all.contains(raw) ? raw : '';
  }

  /// The merchant-language sentence for a direction. A value this app does not know falls to a
  /// neutral key rather than being printed raw.
  static String labelFor(String direction) {
    switch (direction) {
      case even:
        return 'exchange_direction_even'.tr;
      case collectFromCustomer:
        return 'exchange_direction_collect'.tr;
      case refundToCustomer:
        return 'exchange_direction_refund'.tr;
      default:
        return 'exchange_direction_unknown'.tr;
    }
  }
}

/// The settlement states this app names. The engine declares more; the rest fall to a neutral
/// sentence, never a raw token — see the class header on why no server label is preferred.
class ExchangeSettlement {
  const ExchangeSettlement._();

  static const String notRequired = 'not_required';
  static const String settled = 'settled';
  static const String awaitingProvider = 'awaiting_provider_confirmation';
  static const String refundUnavailable = 'refund_rail_unavailable';
  static const String refundRejected = 'refund_rejected_by_provider';
  static const String collectionDue = 'collection_due';
  static const String refundNotYetAsked = 'refund_rail_not_yet_asked';

  /// The merchant-language sentence for a settlement state, or a neutral one for a state this app
  /// has not been taught. Reporting a wrong settlement is worse than reporting a general one.
  static String labelFor(String state) {
    switch (state) {
      case notRequired:
        return 'exchange_settlement_not_required'.tr;
      case settled:
        return 'exchange_settlement_settled'.tr;
      case awaitingProvider:
        return 'exchange_settlement_awaiting_provider'.tr;
      case refundUnavailable:
        return 'exchange_settlement_refund_unavailable'.tr;
      case refundRejected:
        return 'exchange_settlement_refund_rejected'.tr;
      case collectionDue:
        return 'exchange_settlement_collection_due'.tr;
      case refundNotYetAsked:
        return 'exchange_settlement_refund_not_yet_asked'.tr;
      default:
        return 'exchange_settlement_other'.tr;
    }
  }
}

/// ONE RECORDED EXCHANGE, as `App\Support\Api\ExchangePayload::row()` serialises it. The record door
/// lists these and the write door returns the one it just recorded, through that one shaper, so both
/// screens read a row the same way.
class ExchangeRecord {
  ExchangeRecord({
    required this.exchangeId,
    required this.productId,
    required this.variantId,
    required this.replacementProductId,
    required this.replacementVariantId,
    required this.units,
    required this.originalRefundable,
    required this.originalShippingRefundable,
    required this.originalShippingSource,
    required this.replacementPrice,
    required this.replacementShippingCharge,
    required this.shippingPolicyConfirmed,
    required this.difference,
    required this.direction,
    required this.settlementState,
    this.settlementRail,
    this.currencyCode,
  });

  final int exchangeId;
  final int productId;
  final int variantId;
  final int replacementProductId;
  final int replacementVariantId;
  final int units;

  /// Fixed-point decimal strings, verbatim from the server — see the class-library header.
  final String originalRefundable;
  final String originalShippingRefundable;
  final String originalShippingSource;
  final String replacementPrice;
  final String replacementShippingCharge;
  final String difference;

  final bool shippingPolicyConfirmed;

  /// One of [ExchangeDirection.all], or `''` for a value this app does not know.
  final String direction;

  /// The engine's settlement-state key, labelled through [ExchangeSettlement].
  final String settlementState;

  /// Null when the row carries none — a missing rail and a named one are different facts, so this is
  /// never coerced to `''`.
  final String? settlementRail;
  final String? currencyCode;

  String get directionLabel => ExchangeDirection.labelFor(direction);
  String get settlementLabel => ExchangeSettlement.labelFor(settlementState);

  /// Whether the difference is a refund owed to the customer. Read from the DIRECTION, the server's
  /// own verdict, not from the sign of the string — the two cannot disagree, and the direction is
  /// what the engine actually decided.
  bool get isRefund => direction == ExchangeDirection.refundToCustomer;

  /// Whether the customer owes the difference.
  bool get isCollection => direction == ExchangeDirection.collectFromCustomer;

  factory ExchangeRecord.fromJson(Map<String, dynamic> json) => ExchangeRecord(
        exchangeId: _asInt(json['exchange_id']),
        productId: _asInt(json['product_id']),
        variantId: _asInt(json['variant_id']),
        replacementProductId: _asInt(json['replacement_product_id']),
        replacementVariantId: _asInt(json['replacement_variant_id']),
        units: _asInt(json['units']),
        originalRefundable: _money(json['original_refundable']),
        originalShippingRefundable: _money(json['original_shipping_refundable']),
        originalShippingSource: json['original_shipping_source']?.toString() ?? '',
        replacementPrice: _money(json['replacement_price']),
        replacementShippingCharge: _money(json['replacement_shipping_charge']),
        shippingPolicyConfirmed: _asBool(json['shipping_policy_confirmed']),
        difference: _money(json['difference']),
        direction: ExchangeDirection.directionOf(json['direction']),
        settlementState: json['settlement_state']?.toString() ?? '',
        // Reported as null when null, never '' — see the field doc.
        settlementRail: json['settlement_rail']?.toString(),
        currencyCode: json['currency_code']?.toString(),
      );
}

/// THE WHOLE EXCHANGE POSITION OF ONE ORDER, as `api/admin/order-exchanges` reports it.
///
/// IT FAILS CLOSED. An absent or unreadable payload gives [available] and [mayWrite] both false and
/// an empty list, so a screen offers no record form it cannot honour rather than one a submit would
/// refuse — the posture `ShipmentPosition.empty()` takes for the same reason.
class ExchangePosition {
  ExchangePosition({
    required this.orderId,
    required this.storeId,
    required this.available,
    required this.mayWrite,
    required this.exchanges,
  });

  final int orderId;
  final int storeId;

  /// Whether the exchange feature is installed on the platform at all. A READ the server performs.
  final bool available;

  /// Whether the record form should be offered — the server's verdict past the gate it just applied,
  /// so the app never presents a form that would be refused.
  final bool mayWrite;

  final List<ExchangeRecord> exchanges;

  bool get hasAny => exchanges.isNotEmpty;

  factory ExchangePosition.empty() => ExchangePosition(
        orderId: 0,
        storeId: 0,
        available: false,
        mayWrite: false,
        exchanges: const <ExchangeRecord>[],
      );

  factory ExchangePosition.fromJson(Map<String, dynamic>? json) {
    if (json == null) return ExchangePosition.empty();

    return ExchangePosition(
      orderId: _asInt(json['order_id']),
      storeId: _asInt(json['store_id']),
      available: _asBool(json['available']),
      mayWrite: _asBool(json['may_write']),
      exchanges: json['exchanges'] is List
          ? (json['exchanges'] as List)
              .whereType<Map<String, dynamic>>()
              .map(ExchangeRecord.fromJson)
              .toList(growable: false)
          : const <ExchangeRecord>[],
    );
  }
}

/// THE BODY OF `POST api/admin/order-exchange`.
///
/// SPELLED IN ONE PLACE, so a contract change is one edit here — the position `ShipmentRecordRequest`
/// takes, for the reason `base_api.dart` records about paths written inline.
///
/// **NO `store_id`.** The exchange is ABOUT an order; the server derives the store from the ORDER row
/// after `OrderPolicy::updateStatus` authorises the caller. A tenant predicate built from
/// caller-supplied input only compares the caller's own two values.
///
/// [replacementPrice] IS SENT AS THE MERCHANT QUOTED IT, never taken from the catalogue — `J41`: the
/// price of the item going out is a figure the merchant states at the counter, and the engine
/// records it verbatim. It is a fixed-point string for the reason the model header gives.
///
/// THE REPLACEMENT-VARIANT PICKER IS PARKED (`O3`). This body accepts [replacementProductId] and
/// [replacementVariantId] because the engine and the web form already do — transport parity — but no
/// screen in this app offers a variant picker, exactly as the web panel offers none. Exposing or
/// fencing that limb is the owner's money-path decision, not this client's.
class ExchangeRecordRequest {
  ExchangeRecordRequest({
    required this.orderId,
    required this.productId,
    required this.replacementPrice,
    this.variantId,
    this.replacementProductId,
    this.replacementVariantId,
    this.replacementShippingCharge,
    this.units,
    this.notes,
    this.lang,
  });

  final int orderId;

  /// A RETURNED line of the order. The engine refuses a line that was not returned.
  final int productId;

  /// The quoted price of the replacement, as a decimal string. Required: the engine refuses an
  /// exchange with no quoted price rather than pricing one itself.
  final String replacementPrice;

  final int? variantId;
  final int? replacementProductId;
  final int? replacementVariantId;

  /// Absent means 0.00; the engine refuses an unusable value. A blank field is left OUT.
  final String? replacementShippingCharge;

  /// Bounded by the engine to the returned quantity; absent lets the engine decide.
  final int? units;

  final String? notes;

  /// The DEVICE language, so the server's sentence comes back in the merchant's — the admin API
  /// cannot know it otherwise. See `base_api.dart`'s `announcementsUrl` note.
  final String? lang;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'order_id': orderId,
        'product_id': productId,
        'replacement_price': replacementPrice,
        if (variantId != null && variantId! > 0) 'variant_id': variantId,
        if (replacementProductId != null && replacementProductId! > 0)
          'replacement_product_id': replacementProductId,
        if (replacementVariantId != null && replacementVariantId! > 0)
          'replacement_variant_id': replacementVariantId,
        // ABSENT AND EMPTY ARE DIFFERENT INSTRUCTIONS: absent means "0.00", so a blank field is left
        // out rather than sent as an empty string the engine would read as unusable.
        if ((replacementShippingCharge ?? '').trim().isNotEmpty)
          'replacement_shipping_charge': replacementShippingCharge!.trim(),
        if (units != null && units! > 0) 'units': units,
        if ((notes ?? '').trim().isNotEmpty) 'notes': notes!.trim(),
        if ((lang ?? '').trim().isNotEmpty) 'lang': lang!.trim(),
      };
}

/// `int.tryParse` over the string form — a JSON number can arrive as an `int`, a `double` or a
/// numeric string depending on the driver. A value that is none reads as 0; the server owns every
/// figure that matters.
int _asInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is double) return raw.round();
  return int.tryParse(raw?.toString() ?? '') ?? 0;
}

/// A fixed-point money string, verbatim. A number that arrives as a JSON `num` (SQLite's affinity, a
/// re-decoded payload) is formatted to two places so the screen never shows `70` beside `70.00`; a
/// value already a string is trusted as the server's own `number_format` output.
String _money(Object? raw) {
  if (raw == null) return '0.00';
  if (raw is num) return raw.toStringAsFixed(2);
  final String s = raw.toString().trim();
  return s.isEmpty ? '0.00' : s;
}

bool _asBool(Object? raw) {
  if (raw is bool) return raw;
  if (raw is num) return raw != 0;
  final String s = (raw?.toString() ?? '').trim().toLowerCase();
  return s == 'true' || s == '1';
}
