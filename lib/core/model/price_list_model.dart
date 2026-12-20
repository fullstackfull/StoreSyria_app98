import '../../network/result.dart';

/// `PRICE-002(b)` — THE STORE'S CONFIGURED PRICE LISTS, CLIENT SIDE.
/// =================================================================================================
///
/// The merchant web panel has shown the price-list screen since `PRICE-002` — a store's per-product
/// base prices, each optionally targeted at a customer segment and a market, with a priority and an
/// active flag. The admin API gained its read door (`GET api/admin/price-lists`) onto the SAME reader
/// the web screen renders (`App\Support\Commerce\PriceListDirectory::forStore()`), so the two surfaces
/// cannot disagree. This is the reader of that payload.
///
/// WHAT THESE CLASSES ARE, AND WHAT THEY ARE NOT. They are READERS of a payload: no network, no
/// state. A `unit_price` LEGITIMATELY TRAVELS — a merchant looking at their price list must see the
/// price — and it arrives as a STRING the server already trimmed (`12.3450` → `12.345`, `12.0000` →
/// `12`), so the app renders it verbatim and never re-formats a money value it did not compute. These
/// classes move nothing: there is no write door here.
///
/// A NULL TARGET MEANS "EVERY". `customerGroupId == null` (and so `segmentName == null`) is a
/// store-wide row that applies to every customer; `marketId == null` (and `marketName == null`) is a
/// row that applies in every market — the shape of every row a merchant stored before the segment and
/// market axes existed. The screen renders those as the word "every" rather than a blank.
///
/// EVERYTHING FAILS CLOSED. A payload that cannot be read yields [PriceListPage.empty], which says
/// `readable == false` and carries no rows — "nothing could be read", not "no price lists".
class PriceListRow {
  final int id;
  final int productId;
  final String productName;
  final int variantId;

  /// The targeted customer segment id, or null for a store-wide row that applies to every customer.
  final int? customerGroupId;

  /// The segment's name, resolved through the store's own segments, or null for a store-wide row. An
  /// empty string is a row whose segment id names no segment of this store (a restored-dump remnant) —
  /// distinct from null, which is "every customer".
  final String? segmentName;

  /// The targeted market id, or null for a row that applies in every market.
  final int? marketId;

  /// The market's name, resolved through the store's own markets, or null for an every-market row. An
  /// empty string is a row whose market id names no market of this store.
  final String? marketName;

  /// The configured unit price, already formatted by the server (trailing zeros trimmed) — a string,
  /// rendered verbatim, never re-parsed into a number the client would then re-format.
  final String unitPrice;

  final bool isActive;
  final int priority;

  const PriceListRow({
    required this.id,
    required this.productId,
    required this.productName,
    required this.variantId,
    required this.customerGroupId,
    required this.segmentName,
    required this.marketId,
    required this.marketName,
    required this.unitPrice,
    required this.isActive,
    required this.priority,
  });

  factory PriceListRow.fromJson(Map<String, dynamic> json) {
    return PriceListRow(
      id: _int(json['id']),
      productId: _int(json['product_id']),
      productName: json['product_name']?.toString() ?? '',
      variantId: _int(json['variant_id']),
      customerGroupId: _nullableInt(json['customer_group_id']),
      segmentName: _nullableString(json['segment_name']),
      marketId: _nullableInt(json['market_id']),
      marketName: _nullableString(json['market_name']),
      unitPrice: json['unit_price']?.toString() ?? '',
      isActive: json['is_active'] == true,
      priority: _int(json['priority']),
    );
  }

  /// True when this row applies to every customer (no segment targeted).
  bool get appliesToEveryCustomer => customerGroupId == null;

  /// True when this row applies in every market (no market targeted).
  bool get appliesToEveryMarket => marketId == null;
}

/// The whole price-list payload: the configured rows and the page window.
class PriceListPage {
  /// Whether the payload was read. False is "nothing could be read", distinct from a real empty list.
  final bool readable;

  final List<PriceListRow> rows;
  final int page;
  final int perPage;
  final int total;
  final int lastPage;

  const PriceListPage({
    required this.readable,
    required this.rows,
    required this.page,
    required this.perPage,
    required this.total,
    required this.lastPage,
  });

  /// The fail-closed value: readable is false, no rows.
  factory PriceListPage.empty() {
    return const PriceListPage(
      readable: false,
      rows: <PriceListRow>[],
      page: 0,
      perPage: 0,
      total: 0,
      lastPage: 0,
    );
  }

  /// Read the `data` envelope of a successful `GET price-lists`.
  factory PriceListPage.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return PriceListPage.empty();
    }

    final rows = <PriceListRow>[];
    for (final row in jsonList(data['rows'])) {
      // The type test is the guard the parser-handoff census asks for: a row that is not a Map is
      // skipped rather than cast, so a malformed element cannot throw.
      if (row is Map) {
        rows.add(PriceListRow.fromJson(Map<String, dynamic>.from(row)));
      }
    }

    return PriceListPage(
      readable: true,
      rows: rows,
      page: _int(data['page']),
      perPage: _int(data['per_page']),
      total: _int(data['total']),
      lastPage: _int(data['last_page']),
    );
  }

  /// True when the store has configured no price-list rows — a real, readable empty list.
  bool get isEmpty => readable && rows.isEmpty;
}

int _int(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

/// Null when the server sent JSON null (every-customer / every-market), otherwise the integer.
int? _nullableInt(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value.toString());
}

/// Null when the server sent JSON null (every-customer / every-market), otherwise the string (which
/// may be empty for an id that names nothing in this store).
String? _nullableString(dynamic value) {
  if (value == null) {
    return null;
  }
  return value.toString();
}
