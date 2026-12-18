import '../../network/result.dart';

/// `PRICE-002(c)` — THE STORE'S MARKETS, CLIENT SIDE.
/// =================================================================================================
///
/// A market is a region a store sells into and names for itself ("Gulf", "الشام") — `PRICE-002`'s
/// fourth axis, the one a price-list row targets with its `market_id`. The merchant web panel has had
/// the markets screen since `PRICE-002`; the admin API gained its read door
/// (`GET api/admin/store-markets`) onto the SAME reader the web screen renders
/// (`App\Support\Commerce\MarketDirectory::forStore()`), so the two surfaces cannot disagree. This is
/// the reader of that payload.
///
/// WHAT THESE CLASSES ARE, AND WHAT THEY ARE NOT. They are READERS of a payload: no network, no
/// state, and NO MONEY. A market is a name, a handle and two flags; the only number on a row is
/// [priceCount], the count of the store's own price rows that target it — a visibility figure so a
/// merchant sees a market is not an empty label, NOT a price a shopper is charged. These classes move
/// nothing: there is no write door here, and nothing marks, renames, (de)activates or deletes a
/// market or moves the default.
///
/// EVERYTHING FAILS CLOSED. A payload that cannot be read yields [StoreMarketPage.empty], which says
/// `readable == false` and carries no rows — "nothing could be read", not "no markets".
class StoreMarketRow {
  final int id;
  final String name;
  final String code;
  final bool isDefault;
  final bool isActive;

  /// How many of the store's own price rows target this market. A visibility figure, not a charge.
  final int priceCount;

  const StoreMarketRow({
    required this.id,
    required this.name,
    required this.code,
    required this.isDefault,
    required this.isActive,
    required this.priceCount,
  });

  factory StoreMarketRow.fromJson(Map<String, dynamic> json) {
    return StoreMarketRow(
      id: _int(json['id']),
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      isDefault: json['is_default'] == true,
      isActive: json['is_active'] == true,
      priceCount: _int(json['price_count']),
    );
  }
}

/// The whole markets payload: the store's markets, the default-market id and the page window.
class StoreMarketPage {
  /// Whether the payload was read. False is "nothing could be read", distinct from a real empty list.
  final bool readable;

  final List<StoreMarketRow> markets;

  /// The id of the market a shopper is priced in before choosing, or null when the store has none.
  final int? defaultMarketId;

  final int page;
  final int perPage;
  final int total;
  final int lastPage;

  const StoreMarketPage({
    required this.readable,
    required this.markets,
    required this.defaultMarketId,
    required this.page,
    required this.perPage,
    required this.total,
    required this.lastPage,
  });

  /// The fail-closed value: readable is false, no rows.
  factory StoreMarketPage.empty() {
    return const StoreMarketPage(
      readable: false,
      markets: <StoreMarketRow>[],
      defaultMarketId: null,
      page: 0,
      perPage: 0,
      total: 0,
      lastPage: 0,
    );
  }

  /// Read the `data` envelope of a successful `GET store-markets`.
  factory StoreMarketPage.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return StoreMarketPage.empty();
    }

    final markets = <StoreMarketRow>[];
    for (final row in jsonList(data['markets'])) {
      // The type test is the guard the parser-handoff census asks for: a row that is not a Map is
      // skipped rather than cast, so a malformed element cannot throw.
      if (row is Map) {
        markets.add(StoreMarketRow.fromJson(Map<String, dynamic>.from(row)));
      }
    }

    return StoreMarketPage(
      readable: true,
      markets: markets,
      defaultMarketId: _nullableInt(data['default_market_id']),
      page: _int(data['page']),
      perPage: _int(data['per_page']),
      total: _int(data['total']),
      lastPage: _int(data['last_page']),
    );
  }

  /// True when the store has no markets — a real, readable empty list.
  bool get isEmpty => readable && markets.isEmpty;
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

/// Null when the server sent JSON null (the store has no default market), otherwise the integer.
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
