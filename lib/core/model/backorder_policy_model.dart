import 'package:get/get.dart';

import '../../network/result.dart';

/// `INV-006(b)` — THE BACKORDER POLICY, CLIENT SIDE.
/// =================================================================================================
///
/// The merchant web panel has shown the backorder policy since `INV-006` — which of a store's
/// products permit ordering beyond available stock, and the promised-restock date each one carries.
/// The admin API gained its read door (`GET api/admin/backorder-policy`) onto the SAME reader the web
/// screen renders (`App\Services\Commerce\BackorderPromises` + the store's own product rows), so the
/// two surfaces cannot disagree. This is the reader of that payload.
///
/// WHAT THESE CLASSES ARE, AND WHAT THEY ARE NOT. They are READERS of a payload: no network, no
/// state, NO MONEY. A backorder choice is a permission and a promised date is a calendar fact; the
/// door carries no price, and none is shown.
///
/// THE STRICT CHOICE IS THE DEFAULT. The server lists only the two PERMISSIVE choices
/// (`notify_customer`, `allow`) — a product left at `not_allow`, the shipped form's own default, is
/// not a backorder product and is not listed. `storeDefault` names what a new product lands on.
///
/// EVERYTHING FAILS CLOSED. A payload that cannot be read yields [BackorderPolicyPage.empty], which
/// says `readable == false` and carries no products — "nothing could be read", not "no backorders".
class BackorderProduct {
  final int id;
  final String name;

  /// The product's choice in the server's vocabulary: `notify_customer` | `allow` (a listed product
  /// is never `not_allow`). Labelled by [choiceLabel].
  final String stockOrderStatus;

  /// The future-dated promised-restock date (ISO `Y-m-d`), or empty when the store set none or it has
  /// lapsed — the server drops a passed date on read, exactly as the web screen does.
  final String promisedDate;

  const BackorderProduct({
    required this.id,
    required this.name,
    required this.stockOrderStatus,
    required this.promisedDate,
  });

  factory BackorderProduct.fromJson(Map<String, dynamic> json) {
    return BackorderProduct(
      id: _int(json['id']),
      name: json['name']?.toString() ?? '',
      stockOrderStatus: json['stock_order_status']?.toString() ?? '',
      promisedDate: json['promised_date']?.toString() ?? '',
    );
  }

  /// The merchant-language label for this product's backorder choice. Known choices go through a
  /// literal `.tr`; an unknown value falls back to the raw server string rather than an empty cell.
  String get choiceLabel => _choiceLabel(stockOrderStatus);

  /// True when the store set a future promised-restock date for this product.
  bool get hasPromisedDate => promisedDate.isNotEmpty;
}

/// The merchant-language label for a backorder choice value, shared by the row label, the
/// store-default line AND the write screen's choice selector, so the three cannot drift. Public so the
/// edit dialog labels each option through the one map rather than a second copy of it.
String backorderChoiceLabel(String choice) {
  switch (choice) {
    case 'not_allow':
      return 'backorder_choice_not_allow'.tr;
    case 'notify_customer':
      return 'backorder_choice_notify_customer'.tr;
    case 'allow':
      return 'backorder_choice_allow'.tr;
    default:
      return choice;
  }
}

/// Backwards-compatible private alias retained so existing call sites in this file are unchanged.
String _choiceLabel(String choice) => backorderChoiceLabel(choice);

/// The whole backorder-policy payload: the store default, the listed products, and the page window.
class BackorderPolicyPage {
  /// Whether the payload was read. False is "nothing could be read", distinct from a real empty list.
  final bool readable;

  /// The choice a new product lands on, in the server's vocabulary (`not_allow` by default).
  final String storeDefault;

  /// The choice vocabulary the server published (`['not_allow','notify_customer','allow']`), kept so
  /// a client never invents a code the server does not know.
  final List<String> choices;

  final List<BackorderProduct> products;
  final int page;
  final int perPage;
  final int total;
  final int lastPage;

  const BackorderPolicyPage({
    required this.readable,
    required this.storeDefault,
    required this.choices,
    required this.products,
    required this.page,
    required this.perPage,
    required this.total,
    required this.lastPage,
  });

  /// The fail-closed value: readable is false, no products, strict default.
  factory BackorderPolicyPage.empty() {
    return const BackorderPolicyPage(
      readable: false,
      storeDefault: 'not_allow',
      choices: <String>[],
      products: <BackorderProduct>[],
      page: 0,
      perPage: 0,
      total: 0,
      lastPage: 0,
    );
  }

  /// Read the `data` envelope of a successful `GET backorder-policy`.
  factory BackorderPolicyPage.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return BackorderPolicyPage.empty();
    }

    final products = <BackorderProduct>[];
    for (final row in jsonList(data['products'])) {
      // The type test is the guard the parser-handoff census asks for: a row that is not a Map is
      // skipped rather than cast, so a malformed element cannot throw.
      if (row is Map) {
        products.add(BackorderProduct.fromJson(Map<String, dynamic>.from(row)));
      }
    }

    final choices = <String>[];
    for (final choice in jsonList(data['choices'])) {
      choices.add(choice?.toString() ?? '');
    }

    return BackorderPolicyPage(
      readable: true,
      storeDefault: data['store_default']?.toString() ?? 'not_allow',
      choices: choices,
      products: products,
      page: _int(data['page']),
      perPage: _int(data['per_page']),
      total: _int(data['total']),
      lastPage: _int(data['last_page']),
    );
  }

  /// The merchant-language label for the store's default choice.
  String get storeDefaultLabel => _choiceLabel(storeDefault);

  /// True when the store has no backorder-choice products — a real, readable empty list.
  bool get isEmpty => readable && products.isEmpty;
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
