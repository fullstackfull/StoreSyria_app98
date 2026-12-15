/// `INV-001` / `INV-002` — WHERE THE UNITS ACTUALLY ARE, ON A PHONE.
/// ===========================================================================
///
/// The web panel has shipped a full warehouse surface since `INV-001`: the list
/// of a store's warehouses, and a per-product breakdown of which warehouse holds
/// how many. `api/admin` had **no warehouse door at all**, so a merchant
/// standing in their own warehouse holding this app could see what was
/// *reserved* (`stock-holds`) and what was *picked* (`orders/pick-list`) but not
/// **where anything is** — the one question the building they are standing in
/// asks.
///
/// These classes carry the server's own arrays through unchanged. Nothing here
/// computes a figure: every number is read from `WarehouseInventory`, which is
/// the single builder both the browser and this app call, so the two surfaces
/// cannot come to disagree about a count. That is the same rule
/// `StockHoldSnapshot` follows and it is the reason this file holds no
/// arithmetic whatsoever — a sum computed here would be a second opinion about
/// stock, and stock has exactly one.
library;

int _int(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();

  return int.tryParse('${value ?? ''}') ?? 0;
}

/// `null` is a REAL answer here and not a missing one: `totalFor()` returns null
/// for a product that is not this store's, and `defaultWarehouseId()` for a
/// store that has configured no default. Collapsing either to `0` would print a
/// figure for something there is no figure for.
int? _intOrNull(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();

  return int.tryParse('$value');
}

bool _bool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;

  final String text = '${value ?? ''}'.toLowerCase();

  return text == 'true' || text == '1';
}

String _text(dynamic value) => value == null ? '' : '$value';

String? _textOrNull(dynamic value) {
  if (value == null) return null;

  final String text = '$value'.trim();

  return text.isEmpty ? null : text;
}

List<Map<String, dynamic>> _rows(dynamic value) {
  if (value is! List) return const <Map<String, dynamic>>[];

  return value
      .whereType<Map>()
      .map((row) => row.map((key, v) => MapEntry('$key', v)))
      .toList();
}

/// One of the store's warehouses, in the server's automatic-selection order
/// (`priority`, then `id`) — the order is the LIST's and is not re-sorted here,
/// because that order is what the sourcing engine itself walks.
class Warehouse {
  const Warehouse({
    required this.id,
    required this.name,
    required this.code,
    required this.isDefault,
    required this.isActive,
    required this.priority,
    required this.address,
  });

  final int id;
  final String name;
  final String? code;

  /// THE DEFAULT IS NOT AN ALLOCATION. Its figure is the derived remainder of
  /// everything the named warehouses hold, which is why the server refuses an
  /// allocation against it — an app offering one would be offering a refusal.
  final bool isDefault;

  final bool isActive;
  final int priority;
  final String? address;

  factory Warehouse.fromJson(Map<String, dynamic> json) => Warehouse(
        id: _int(json['id']),
        name: _text(json['name']),
        code: _textOrNull(json['code']),
        isDefault: _bool(json['is_default']),
        isActive: _bool(json['is_active']),
        priority: _int(json['priority']),
        address: _textOrNull(json['address']),
      );
}

/// How many of one product sit in one warehouse — a row of
/// `WarehouseInventory::breakdownFor()`.
class WarehouseAllocation {
  const WarehouseAllocation({
    required this.warehouseId,
    required this.name,
    required this.isDefault,
    required this.isActive,
    required this.quantity,
    required this.available,
  });

  final int warehouseId;
  final String name;
  final bool isDefault;
  final bool isActive;

  /// What is RECORDED here.
  final int quantity;

  /// What is SELLABLE from here, which is not the same number: the service
  /// clamps a negative recorded figure to zero for availability while keeping
  /// the negative visible above, so an over-committed warehouse reads as the
  /// deficit it is instead of quietly as zero.
  final int available;

  factory WarehouseAllocation.fromJson(Map<String, dynamic> json) =>
      WarehouseAllocation(
        warehouseId: _int(json['warehouse_id']),
        name: _text(json['name']),
        isDefault: _bool(json['is_default']),
        isActive: _bool(json['is_active']),
        quantity: _int(json['quantity']),
        available: _int(json['available']),
      );
}

/// A variant sells from its OWN stock, sourced from a `product_warehouse_stock`
/// row keyed on `variant_id` and not from the product's row. The web screen
/// printed the product's breakdown beside a sentence saying otherwise until
/// `P04-P4-02` gap (c) fixed it; this app carries the per-variant breakdown from
/// the start so the same defect cannot arrive here.
class WarehouseVariantStock {
  const WarehouseVariantStock({
    required this.id,
    required this.label,
    required this.stock,
    required this.breakdown,
  });

  final int id;
  final String label;
  final int stock;
  final List<WarehouseAllocation> breakdown;

  factory WarehouseVariantStock.fromJson(Map<String, dynamic> json) =>
      WarehouseVariantStock(
        id: _int(json['id']),
        label: _text(json['label']),
        stock: _int(json['stock']),
        breakdown: _rows(json['breakdown'])
            .map(WarehouseAllocation.fromJson)
            .toList(),
      );
}

/// One product on the stock-levels page, with its breakdown and its variants'.
class WarehouseProductStock {
  const WarehouseProductStock({
    required this.id,
    required this.name,
    required this.sku,
    required this.variantProduct,
    required this.total,
    required this.breakdown,
    required this.variants,
  });

  final int id;
  final String name;
  final String? sku;

  /// Whether this product sells from variant rows. The server answers the
  /// question once, from `products.variant_product`, so the app asks it rather
  /// than re-deciding it from whether `variants` happens to be empty — a
  /// variant product whose rows all carry a drifted `store_id` is deliberately
  /// listed with NO variants, and inferring the flag would mislabel it simple.
  final bool variantProduct;

  /// The authoritative total this breakdown must sum to, or `null` when the
  /// service has none to give.
  final int? total;

  final List<WarehouseAllocation> breakdown;
  final List<WarehouseVariantStock> variants;

  /// Whether the figures the merchant is looking at add up. Compared, never
  /// computed: `quantity` and `total` both come from the service, and this only
  /// says whether they agree, so the screen can show a warning instead of
  /// silently printing a breakdown that does not reconcile.
  bool get reconciles {
    if (total == null || breakdown.isEmpty) return true;

    int sum = 0;
    for (final WarehouseAllocation row in breakdown) {
      sum += row.quantity;
    }

    return sum == total;
  }

  factory WarehouseProductStock.fromJson(Map<String, dynamic> json) =>
      WarehouseProductStock(
        id: _int(json['id']),
        name: _text(json['name']),
        sku: _textOrNull(json['sku']),
        variantProduct: _bool(json['variant_product']),
        total: _intOrNull(json['total']),
        breakdown: _rows(json['breakdown'])
            .map(WarehouseAllocation.fromJson)
            .toList(),
        variants: _rows(json['variants'])
            .map(WarehouseVariantStock.fromJson)
            .toList(),
      );
}

/// The answer to `GET api/admin/warehouses`.
///
/// `installed` IS CARRIED RATHER THAN ASSUMED. The warehouse migration is
/// development-and-test only until an owner runs it, so the dimension is absent
/// on a production installation and the server says so in its own sentence. An
/// app that rendered an empty list for that case would tell a merchant they have
/// no warehouses, which is the confident lie the web screen's own comment exists
/// to avoid.
class WarehouseList {
  const WarehouseList({
    required this.storeId,
    required this.installed,
    required this.warehouses,
    required this.defaultWarehouseId,
  });

  final int storeId;
  final bool installed;
  final List<Warehouse> warehouses;
  final int? defaultWarehouseId;

  static const WarehouseList empty = WarehouseList(
    storeId: 0,
    installed: true,
    warehouses: <Warehouse>[],
    defaultWarehouseId: null,
  );

  bool get isEmpty => warehouses.isEmpty;

  factory WarehouseList.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> data = json['data'] is Map
        ? (json['data'] as Map).map((key, value) => MapEntry('$key', value))
        : json;

    return WarehouseList(
      storeId: _int(data['store_id']),
      installed: data.containsKey('installed') ? _bool(data['installed']) : true,
      warehouses: _rows(data['warehouses']).map(Warehouse.fromJson).toList(),
      defaultWarehouseId: _intOrNull(data['default_warehouse_id']),
    );
  }
}

/// The answer to `GET api/admin/warehouses/stock`, one page of it.
///
/// PAGINATED, because a real store's catalogue is not a page: the server asks
/// `WarehouseInventory` for one breakdown per row, so an unpaginated door would
/// be a query per product over the whole catalogue.
class WarehouseStockPage {
  const WarehouseStockPage({
    required this.storeId,
    required this.installed,
    required this.warehouses,
    required this.products,
    required this.page,
    required this.perPage,
    required this.total,
    required this.lastPage,
  });

  final int storeId;
  final bool installed;
  final List<Warehouse> warehouses;
  final List<WarehouseProductStock> products;
  final int page;
  final int perPage;
  final int total;
  final int lastPage;

  static const WarehouseStockPage empty = WarehouseStockPage(
    storeId: 0,
    installed: true,
    warehouses: <Warehouse>[],
    products: <WarehouseProductStock>[],
    page: 1,
    perPage: 20,
    total: 0,
    lastPage: 1,
  );

  bool get hasMore => page < lastPage;

  factory WarehouseStockPage.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> data = json['data'] is Map
        ? (json['data'] as Map).map((key, value) => MapEntry('$key', value))
        : json;

    final int page = _int(data['page']);
    final int lastPage = _int(data['last_page']);

    return WarehouseStockPage(
      storeId: _int(data['store_id']),
      installed: data.containsKey('installed') ? _bool(data['installed']) : true,
      warehouses: _rows(data['warehouses']).map(Warehouse.fromJson).toList(),
      products:
          _rows(data['products']).map(WarehouseProductStock.fromJson).toList(),
      page: page < 1 ? 1 : page,
      perPage: _int(data['per_page']),
      total: _int(data['total']),
      lastPage: lastPage < 1 ? 1 : lastPage,
    );
  }

  /// A later page appended to the pages already held. The WAREHOUSE list and the
  /// totals come from the NEWER answer, because a warehouse renamed between two
  /// requests should read as its new name rather than the name the first page
  /// happened to carry.
  WarehouseStockPage followedBy(WarehouseStockPage next) => WarehouseStockPage(
        storeId: next.storeId,
        installed: next.installed,
        warehouses: next.warehouses,
        products: <WarehouseProductStock>[...products, ...next.products],
        page: next.page,
        perPage: next.perPage,
        total: next.total,
        lastPage: next.lastPage,
      );
}
