/// `ORD-008` — THE WAREHOUSE WAVE, AS `GET api/admin/orders/pick-list` HANDS IT OVER.
///
/// WHY THIS FILE EXISTS. Four sibling order documents ship on the web — the invoice, the shipping
/// label, the per-order packing list and this wave — AND THIS APP HAD ONLY THE INVOICE.
/// `order.pick_list` is a web GET returning a Blade keyed on `?orders[]=`, so a merchant standing in
/// their own warehouse holding a phone had no way to see which SKUs a batch of orders needs. They
/// either walked the shelves once per order or went back to a desk.
///
/// -----------------------------------------------------------------------------------------------
/// A WAVE IS AGGREGATED BY SKU, NOT LISTED BY ORDER, AND THAT IS THE WHOLE POINT
/// -----------------------------------------------------------------------------------------------
///
/// The server's `PickList::forOrders()` keys every line on `product_id:variant_id:name` and sums the
/// quantities across the whole wave, so one SKU appearing in four orders is ONE row carrying the
/// total — which is what makes a wave faster than four packing slips. [PickListSku.orders] carries
/// the order references that contributed, so a picker can still see where the units are going.
///
/// NOTHING IS SUMMED HERE. The aggregation is the server's, and a second copy of it in this client
/// would be a second answer to "how many of this do I fetch" — written against whichever shape the
/// developer happened to read.
///
/// -----------------------------------------------------------------------------------------------
/// `refused` IS THE FIGURE THAT MAKES A COUNT INSUFFICIENT
/// -----------------------------------------------------------------------------------------------
///
/// An id belonging to another tenant, a deleted order, a duplicate, a non-numeric value, or anything
/// past the server's ceiling is DROPPED rather than refusing the whole wave — so a picker who asked
/// for eight orders can be handed six. The count of dropped ids travels with the answer precisely so
/// a client can say so; a screen that showed only what came back would send someone to the shop floor
/// twice. [PickListWave.refused] is never hidden.
///
/// -----------------------------------------------------------------------------------------------
/// A WAVE CARRIES NO MONEY, BY DESIGN
/// -----------------------------------------------------------------------------------------------
///
/// There is no price, no total and no currency anywhere in this payload, and the server's builder
/// has none to send: a picker is being told what to fetch off a shelf, and a mixed-currency total
/// across several orders is a figure this platform's metric layer refuses to compute rather than
/// guess. So no screen built on this model can print one, which is the correct dependency direction.
library;

/// ONE ORDER IN THE WAVE: the id that was asked for and the reference a human reads.
class PickListOrder {
  const PickListOrder({required this.id, required this.reference});

  final int id;

  /// Already formatted by the server (`'#' . $row->product_order_id`). NOT composed here — a client
  /// that built its own would print a different reference from the one on the web document and the
  /// shipping label, for the same order.
  final String reference;

  factory PickListOrder.fromJson(Map<String, dynamic> json) {
    return PickListOrder(
      id: _int(json['id']),
      reference: _text(json['reference']) ?? '',
    );
  }
}

/// ONE SKU TO FETCH: how many, from where, and for which orders.
class PickListSku {
  const PickListSku({
    required this.productId,
    required this.variantId,
    required this.name,
    required this.variantName,
    required this.code,
    required this.quantity,
    required this.backorder,
    required this.orders,
  });

  final int productId;
  final int variantId;
  final String name;

  /// The option a merchant picked ("500 g", "Blue"). Null when the line is a plain product.
  final String? variantName;

  /// THE LABEL ON THE SHELF, and null is ordinary rather than exceptional: `products.product_code`
  /// is added by a VENDORED module (`ProductBarCode`) and is declared by no migration in the host
  /// schema, so the server guards every read of it with `Schema::hasColumn()`. An installation
  /// without that module sends null for every SKU — which a screen must render as "no code" rather
  /// than as a blank it hides, because a picker scanning codes needs to know the row has none.
  final String? code;

  /// THE SUM ACROSS THE WHOLE WAVE for this SKU. Never recomputed here.
  final int quantity;

  /// ONE BACKORDERED LINE MAKES THE WHOLE SKU BACKORDERED — the server's own rule, and it is the
  /// honest aggregate: the picker is being told that some of these units may not be on the shelf,
  /// which is true of the total as soon as it is true of any line in it.
  final bool backorder;

  /// The references of the orders this row's units are for, de-duplicated by the server.
  final List<String> orders;

  bool get hasCode => (code ?? '').isNotEmpty;

  factory PickListSku.fromJson(Map<String, dynamic> json) {
    final Object? orders = json['orders'];

    return PickListSku(
      productId: _int(json['product_id']),
      variantId: _int(json['variant_id']),
      name: _text(json['name']) ?? '',
      variantName: _text(json['variant_name']),
      code: _text(json['code']),
      quantity: _int(json['quantity']),
      backorder: _bool(json['backorder']),
      orders: orders is List
          ? orders
              .map((Object? o) => _text(o))
              .whereType<String>()
              .toList(growable: false)
          : const <String>[],
    );
  }
}

/// THE WHOLE ANSWER OF `GET api/admin/orders/pick-list`.
class PickListWave {
  const PickListWave({
    required this.orders,
    required this.skus,
    required this.units,
    required this.distinct,
    required this.returned,
    required this.refused,
    required this.maxOrders,
  });

  final List<PickListOrder> orders;
  final List<PickListSku> skus;

  /// Every unit in the wave.
  final int units;

  /// How many SKU ROWS the walk has — the number of places a picker stops.
  final int distinct;

  /// How many of the requested ids the server ACCEPTED. With [refused], this is how a screen states
  /// what was asked for against what came back.
  final int returned;

  /// HOW MANY REQUESTED IDS WERE DROPPED. See the library note: never hidden.
  final int refused;

  /// The server's ceiling on one wave, published so the app can stop a merchant at the same number
  /// rather than discovering it through a refusal.
  final int maxOrders;

  bool get isEmpty => skus.isEmpty;

  /// True when the server dropped at least one id the merchant asked for.
  bool get someWereDropped => refused > 0;

  static const PickListWave empty = PickListWave(
    orders: <PickListOrder>[],
    skus: <PickListSku>[],
    units: 0,
    distinct: 0,
    returned: 0,
    refused: 0,
    // 50 ONLY AS A FLOOR FOR AN ANSWER THAT CARRIED NONE. `PickList::MAX_ORDERS` is the authority
    // and travels on every real answer; this is what an empty client state holds before one arrives.
    maxOrders: 50,
  );

  /// Read the envelope's `data`, wherever the transport put it — see the note in the membership
  /// model; this app's network layer sometimes hands over the envelope and sometimes the inner map.
  factory PickListWave.fromJson(Map<String, dynamic> json) {
    final Object? inner = json['data'];
    final Map<String, dynamic> body =
        inner is Map<String, dynamic> ? inner : json;

    return PickListWave(
      orders: _list(body['orders'])
          .map(PickListOrder.fromJson)
          .toList(growable: false),
      skus:
          _list(body['skus']).map(PickListSku.fromJson).toList(growable: false),
      units: _int(body['units']),
      distinct: _int(body['distinct']),
      returned: _int(body['returned']),
      refused: _int(body['refused']),
      maxOrders: body['max_orders'] == null ? 50 : _int(body['max_orders']),
    );
  }
}

String? _text(Object? value) {
  if (value == null) return null;

  final String text = value.toString().trim();

  return text.isEmpty ? null : text;
}

/// NO SILENT COERCION OF A SENTENCE INTO A FIGURE — one unreadable quantity must not empty a
/// picker's whole wave.
int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();

  return int.tryParse(value?.toString().trim() ?? '') ?? 0;
}

/// STRICT, AND FALSE BY DEFAULT. For [PickListSku.backorder] the safe direction is arguable in the
/// abstract and is not arguable here: the server computes it, and a client inventing `true` from an
/// unreadable value would mark a whole wave as short of stock on the strength of nothing.
bool _bool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value == 1;

  final String text = value?.toString().trim().toLowerCase() ?? '';

  return text == 'true' || text == '1';
}

List<Map<String, dynamic>> _list(Object? value) {
  if (value is! List) return const <Map<String, dynamic>>[];

  return value.whereType<Map<String, dynamic>>().toList(growable: false);
}
