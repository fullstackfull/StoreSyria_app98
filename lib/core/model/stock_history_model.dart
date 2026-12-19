import '../../network/result.dart';

/// `INV-003` — ONE PRODUCT'S STOCK-MOVEMENT HISTORY, AS `api/admin/inventory-history` HANDS IT OVER.
/// =================================================================================================
///
/// The merchant web panel answers *"why is this 7 and not 9"* on a per-product history screen
/// (`InventoryController::history`). The admin API gained its read door onto the SAME reader
/// (`StockHistory::forProduct`), so the two surfaces cannot disagree. This is the reader of that
/// payload.
///
/// FOUR PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - NO BALANCE AND NO TOTAL is computed here, because none travels (D-15 forbids inferring stock
///     from anything but the recorded column); this model sums nothing.
///   - ABSENCE IS ABSENCE: [recordsAvailable] carries the two dev-only tables' three-state reader, so
///     a zero-row history reads as "no record is available" and not "nothing happened".
///   - THE TWO KINDS STAY DISTINGUISHABLE: a [StockHistoryEntry] is a `movement` (a `direction` and a
///     `quantity`) or a `correction` (a `before` and an `after`); they are never flattened into one
///     signed number a reader would add up.
///   - EVERYTHING FAILS CLOSED. A payload that cannot be read yields [StockHistoryView.empty], which
///     says `readable == false` and carries no rows — "nothing could be read", not "no history".
class StockHistoryEntry {
  static const String kindMovement = 'movement';
  static const String kindCorrection = 'correction';

  /// `movement` or `correction`. Unknown kinds are kept verbatim so a new server kind renders as a
  /// neutral row rather than being silently dropped.
  final String kind;
  final int id;

  /// The timestamp, a string exactly as the server composed it; the client does not re-parse it.
  final String at;

  /// Set when the row belongs to a variant line (a variant movement carries `variant_id` with
  /// `product_id` NULL), else null.
  final int? variantId;

  // A movement's own half.
  final String? direction;
  final int? quantity;
  final bool applied;
  final int? orderId;
  final String? reason;
  final String? outcome;

  // A correction's own half.
  final int? before;
  final int? after;
  final String? source;
  final String? event;
  final int? actorId;
  final String? note;

  const StockHistoryEntry({
    required this.kind,
    required this.id,
    required this.at,
    required this.variantId,
    required this.direction,
    required this.quantity,
    required this.applied,
    required this.orderId,
    required this.reason,
    required this.outcome,
    required this.before,
    required this.after,
    required this.source,
    required this.event,
    required this.actorId,
    required this.note,
  });

  bool get isMovement => kind == kindMovement;
  bool get isCorrection => kind == kindCorrection;

  factory StockHistoryEntry.fromJson(Map<String, dynamic> json) {
    return StockHistoryEntry(
      kind: _string(json['kind']),
      id: _int(json['id']) ?? 0,
      at: _string(json['at']),
      variantId: _int(json['variant_id']),
      direction: _nullableString(json['direction']),
      quantity: _int(json['quantity']),
      applied: json['applied'] == true,
      orderId: _int(json['order_id']),
      reason: _nullableString(json['reason']),
      outcome: _nullableString(json['outcome']),
      before: _int(json['before']),
      after: _int(json['after']),
      source: _nullableString(json['source']),
      event: _nullableString(json['event']),
      actorId: _int(json['actor_id']),
      note: _nullableString(json['note']),
    );
  }
}

/// A variant line's label and current stock, as the header carries it, so the screen can name a
/// variant row without a second lookup.
class StockHistoryVariant {
  final int id;
  final String label;
  final int stock;

  const StockHistoryVariant({required this.id, required this.label, required this.stock});

  factory StockHistoryVariant.fromJson(Map<String, dynamic> json) {
    return StockHistoryVariant(
      id: _int(json['id']) ?? 0,
      label: _string(json['label']),
      stock: _int(json['stock']) ?? 0,
    );
  }
}

class StockHistoryView {
  /// Whether the payload could be read at all. False is "nothing could be read", never "no history".
  final bool readable;

  final int productId;
  final String productName;
  final bool variantProduct;
  final int productStock;

  final List<StockHistoryVariant> variants;

  /// Which halves of the history can answer at all — the server's own `records_available`.
  final bool movementsAvailable;
  final bool correctionsAvailable;

  final List<StockHistoryEntry> entries;

  const StockHistoryView({
    required this.readable,
    required this.productId,
    required this.productName,
    required this.variantProduct,
    required this.productStock,
    required this.variants,
    required this.movementsAvailable,
    required this.correctionsAvailable,
    required this.entries,
  });

  /// Fail-closed: nothing could be read.
  factory StockHistoryView.empty() => const StockHistoryView(
        readable: false,
        productId: 0,
        productName: '',
        variantProduct: false,
        productStock: 0,
        variants: <StockHistoryVariant>[],
        movementsAvailable: false,
        correctionsAvailable: false,
        entries: <StockHistoryEntry>[],
      );

  /// True when the history itself is empty but the read succeeded — distinct from [readable].
  bool get isEmpty => entries.isEmpty;

  /// True when NEITHER table exists on this installation, so the screen can say that no record is
  /// kept rather than that nothing has happened.
  bool get noRecordKept => !movementsAvailable && !correctionsAvailable;

  /// Build from the whole `data` block. Anything that is not a Map fails closed.
  factory StockHistoryView.fromData(dynamic data) {
    if (data is! Map) {
      return StockHistoryView.empty();
    }

    final map = Map<String, dynamic>.from(data);

    final product = jsonMap(map['product']);
    final available = jsonMap(map['records_available']);

    final variants = <StockHistoryVariant>[];
    for (final v in jsonList(map['variants'])) {
      if (v is Map) {
        variants.add(StockHistoryVariant.fromJson(Map<String, dynamic>.from(v)));
      }
    }

    final entries = <StockHistoryEntry>[];
    for (final row in jsonList(map['history'])) {
      // The parser-handoff guard the census asks for: a row that is not a Map is skipped rather
      // than cast, so a malformed element cannot throw.
      if (row is Map) {
        entries.add(StockHistoryEntry.fromJson(Map<String, dynamic>.from(row)));
      }
    }

    return StockHistoryView(
      readable: true,
      productId: _int(product['id']) ?? 0,
      productName: _string(product['name']),
      variantProduct: product['variant_product'] == true,
      productStock: _int(product['product_stock']) ?? 0,
      variants: variants,
      movementsAvailable: available['movements'] == true,
      correctionsAvailable: available['corrections'] == true,
      entries: entries,
    );
  }
}

String _string(dynamic value) => value == null ? '' : value.toString();

String? _nullableString(dynamic value) {
  if (value == null) {
    return null;
  }
  final s = value.toString();
  return s.isEmpty ? null : s;
}

int? _int(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}
