import '../../network/result.dart';
import 'stock_hold_model.dart';

/// `INV-002` / `INV-009` — THE STOCK-LEVELS CATALOGUE, AS `api/admin/inventory` HANDS IT OVER.
/// =================================================================================================
///
/// The merchant web panel has had the stock-levels screen since `INV-002` — a paged walk of the
/// store's whole catalogue, each product and variant showing the three quantities a reorder decision
/// needs. The admin API gained its read door (`GET api/admin/inventory`) onto the SAME engine the web
/// screen renders, so the two surfaces cannot disagree. This is the reader of that payload.
///
/// IT REUSES [StockHoldLine], NOT A SECOND PARSER. Each product and variant line arrives in the one
/// `StockHoldPayload::line()` shape the stock-holds door already emits — the nine figures, the two
/// agreement booleans and the over-committed sentence — so this catalogue and the holds screen read a
/// line with the SAME class. A second line parser here would be the drift the server's own census
/// exists to refuse, one layer out.
///
/// EVERYTHING FAILS CLOSED. A payload that cannot be read yields [InventoryCatalogue.empty], which
/// says `readable == false` and carries no products — "nothing could be read", not "no products".
class InventoryProductRow {
  /// The product's own line: its stock column's three quantities.
  final StockHoldLine product;

  /// Each variant's own line. A variant is a DIFFERENT dimension — it sells from its own stock
  /// column — so its figures do not come to the product's and are not expected to.
  final List<StockHoldLine> variants;

  /// `INV-006`: the date this store has promised stock by for this product, `Y-m-d`, or null. The
  /// server has already dropped a date that has passed, so a stale promise never arrives.
  final String? promisedUntil;

  const InventoryProductRow({
    required this.product,
    required this.variants,
    required this.promisedUntil,
  });

  factory InventoryProductRow.fromJson(Map<String, dynamic> json) {
    final Object? line = json['product'];

    final variants = <StockHoldLine>[];
    for (final variant in jsonList(json['variants'])) {
      // The type test is the guard the parser-handoff census asks for: a line that is not a Map is
      // skipped rather than cast, so a malformed element cannot throw.
      if (variant is Map) {
        variants.add(StockHoldLine.fromJson(Map<String, dynamic>.from(variant)));
      }
    }

    return InventoryProductRow(
      product: line is Map
          ? StockHoldLine.fromJson(Map<String, dynamic>.from(line))
          : _missingLine,
      variants: variants,
      promisedUntil: _nullableString(json['promised_until']),
    );
  }

  bool get hasVariants => variants.isNotEmpty;
}

/// THE WHOLE ANSWER OF `GET api/admin/inventory`.
class InventoryCatalogue {
  /// Whether the payload was read. False is "nothing could be read", distinct from a real empty list.
  final bool readable;

  final List<InventoryProductRow> products;

  /// Whether the warehouse dimension is installed — so the screen may offer the per-warehouse link.
  /// Never decides a figure.
  final bool warehousesInstalled;

  /// False means this installation cannot hold anything — NOT that nothing is held. The screen says
  /// which, the web screen's own distinction.
  final bool ledgerInstalled;

  final int storeId;
  final int page;
  final int perPage;
  final int total;
  final int lastPage;

  const InventoryCatalogue({
    required this.readable,
    required this.products,
    required this.warehousesInstalled,
    required this.ledgerInstalled,
    required this.storeId,
    required this.page,
    required this.perPage,
    required this.total,
    required this.lastPage,
  });

  /// The fail-closed value: readable is false, no products. `ledgerInstalled` and
  /// `warehousesInstalled` start FALSE because nothing has said otherwise yet; the screen shows
  /// their messages only once a real answer carries them.
  factory InventoryCatalogue.empty() {
    return const InventoryCatalogue(
      readable: false,
      products: <InventoryProductRow>[],
      warehousesInstalled: false,
      ledgerInstalled: false,
      storeId: 0,
      page: 0,
      perPage: 0,
      total: 0,
      lastPage: 0,
    );
  }

  /// Read the `data` envelope of a successful `GET inventory`.
  factory InventoryCatalogue.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return InventoryCatalogue.empty();
    }

    final rows = <InventoryProductRow>[];
    for (final row in jsonList(data['products'])) {
      if (row is Map) {
        rows.add(InventoryProductRow.fromJson(Map<String, dynamic>.from(row)));
      }
    }

    return InventoryCatalogue(
      readable: true,
      products: rows,
      warehousesInstalled: data['warehouses_installed'] == true,
      ledgerInstalled: data['ledger_installed'] == true,
      storeId: _int(data['store_id']),
      page: _int(data['page']),
      perPage: _int(data['per_page']),
      total: _int(data['total']),
      lastPage: _int(data['last_page']),
    );
  }

  /// True when the store has no products — a real, readable empty catalogue.
  bool get isEmpty => readable && products.isEmpty;
}

/// A placeholder line for a row whose `product` key was absent or malformed. It reports `exists:
/// false` so the screen treats it as a gone row rather than inventing figures for it.
const StockHoldLine _missingLine = StockHoldLine(
  lineKey: '',
  productId: 0,
  variantId: 0,
  name: '',
  recorded: 0,
  available: 0,
  held: 0,
  overCommitted: 0,
  reserved: 0,
  onHand: 0,
  undeterminedOrders: 0,
  tracked: false,
  exists: false,
  reservedAgrees: false,
  heldAgrees: false,
);

int _int(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

String? _nullableString(dynamic value) {
  if (value == null) {
    return null;
  }
  final String text = value.toString().trim();
  return text.isEmpty ? null : text;
}
