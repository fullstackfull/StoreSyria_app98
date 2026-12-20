import 'package:get/get.dart';

import '../../network/result.dart';

/// `PRICE-006` — "EXPLAIN HOW THIS PRICE WAS CALCULATED", CLIENT SIDE.
/// =================================================================================================
///
/// The merchant web panel has shown a price-explanation preview since `PRICE-006`
/// (`ProductController::price_explanation()`): the list price, every discount that applies, every
/// tax band by name and rate, and the figure the pricing engine will actually charge, each
/// component reconciled against that charge. The admin API grew its twin
/// (`GET api/admin/product-price-explanation`, reusing `PriceExplanation::forProduct()` verbatim),
/// and this is the reader of that payload.
///
/// WHAT THESE CLASSES ARE, AND WHAT THEY ARE NOT. They are READERS of a payload: no network, no
/// state. Unlike most of this app's models they DO carry money — that is the whole feature, because
/// a price breakdown with the figures removed explains nothing. The amounts are the server's own and
/// are shown as it sent them; nothing here computes, rounds or re-reconciles a figure.
///
/// THE ONE PROPERTY THAT MATTERS, CARRIED STRAIGHT FROM THE SERVER: [PriceExplanation.reconciled].
/// The server checks its components sum to the engine's own answer and sends `reconciled: false`
/// with a named residual rather than a breakdown that would be a lie. When it is false the screen
/// must say the breakdown is incomplete and not present it as the reason for the price — the server
/// decided that, and this reader only forwards the flag.
///
/// EVERYTHING FAILS CLOSED. A payload that cannot be read yields [PriceExplanationResult.empty],
/// which says `readable == false` — "nothing could be read", never a confident zero-priced product.

/// One line of the breakdown: a named amount with the server's own explanation of it.
class PriceComponent {
  /// The stable machine code (`base_list_price`, `flash_sale`, `tax_<id>`, `unexplained`, ...). Kept
  /// so the screen can key on it without parsing the human label, the same split the stock-hold and
  /// order-status payloads use between a `*_code`/value and its display string.
  final String code;

  /// The merchant-language label the server composed (the admin API runs no `SetLocate`, so the
  /// label travels already translated rather than being rebuilt here).
  final String label;

  /// The signed amount this component contributes, as the server sent it. May be negative (a
  /// discount) or zero (a suppressed layer the server names so the breakdown still adds up).
  final double amount;

  /// The server's sentence explaining this line.
  final String detail;

  const PriceComponent({
    required this.code,
    required this.label,
    required this.amount,
    required this.detail,
  });

  factory PriceComponent.fromJson(Map<String, dynamic> json) {
    return PriceComponent(
      code: json['code']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      amount: _double(json['amount']),
      detail: json['detail']?.toString() ?? '',
    );
  }

  /// Whether this is the residual the server adds when the components do not reconcile.
  bool get isUnexplained => code == 'unexplained';
}

/// One note: a stable code and the prose that travels with it, so the screen renders a sentence and
/// never has to invent prose for a code it does not recognise.
class PriceNote {
  final String code;
  final String text;

  const PriceNote({required this.code, required this.text});

  factory PriceNote.fromJson(Map<String, dynamic> json) {
    return PriceNote(
      code: json['code']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
    );
  }
}

/// The breakdown of one product line: which engine priced it, the charge, the components that
/// account for the charge, and whether they reconcile.
class PriceExplanation {
  /// `product_price` (the host engine) or `wholesale_price_list` (the price-list engine). Shown as
  /// a friendly label on the screen; kept raw here.
  final String engine;

  final int productId;
  final int variantId;
  final int qty;

  /// The charge per unit and the whole line, as the server sent them. Null when the server could not
  /// price the line at all (a missing product, a price-list engine that returned nothing) — distinct
  /// from a real zero.
  final double? unitCharged;
  final double? lineCharged;

  final List<PriceComponent> components;
  final double componentsTotal;

  /// The server's verdict that the components sum to the charge. When false the breakdown is
  /// incomplete and must be shown as such.
  final bool reconciled;

  /// The signed gap between the charge and the components when [reconciled] is false; 0 otherwise.
  final double residual;

  const PriceExplanation({
    required this.engine,
    required this.productId,
    required this.variantId,
    required this.qty,
    required this.unitCharged,
    required this.lineCharged,
    required this.components,
    required this.componentsTotal,
    required this.reconciled,
    required this.residual,
  });

  factory PriceExplanation.fromJson(Map<String, dynamic> json) {
    // `jsonList`/`jsonMap` from lib/network/result.dart, never a raw subscript cast: `"components":
    // []` (Laravel's empty collection) and a scalar both arrive without throwing, which is the
    // no_unguarded_parser_handoff ratchet's whole subject.
    final components = <PriceComponent>[];
    for (final row in jsonList(json['components'])) {
      if (row is Map) {
        components.add(PriceComponent.fromJson(jsonMap(row)));
      }
    }

    return PriceExplanation(
      engine: json['engine']?.toString() ?? '',
      productId: _int(json['product_id']),
      variantId: _int(json['variant_id']),
      qty: _int(json['qty']),
      unitCharged: _doubleOrNull(json['unit_charged']),
      lineCharged: _doubleOrNull(json['line_charged']),
      components: components,
      componentsTotal: _double(json['components_total']),
      reconciled: json['reconciled'] == true,
      residual: _double(json['residual']),
    );
  }

  /// True when the engine could not price the line, so there is a breakdown shell but no charge.
  bool get hasCharge => unitCharged != null;

  /// A friendly, merchant-language name for the engine that priced this line.
  String get engineLabel {
    switch (engine) {
      case 'wholesale_price_list':
        return 'price_engine_wholesale'.tr;
      case 'product_price':
        return 'price_engine_product_price'.tr;
      default:
        return engine;
    }
  }
}

/// The whole answer of `GET product-price-explanation`: the product it explains, its breakdown, and
/// the prose notes keyed by code.
class PriceExplanationResult {
  /// Whether the payload was read. False is "nothing could be read", distinct from a priced-at-zero
  /// product.
  final bool readable;

  final int productId;
  final String productName;
  final PriceExplanation explanation;
  final List<PriceNote> notes;

  const PriceExplanationResult({
    required this.readable,
    required this.productId,
    required this.productName,
    required this.explanation,
    required this.notes,
  });

  /// The fail-closed value: readable is false, no breakdown, no notes.
  factory PriceExplanationResult.empty() {
    return const PriceExplanationResult(
      readable: false,
      productId: 0,
      productName: '',
      explanation: PriceExplanation(
        engine: '',
        productId: 0,
        variantId: 0,
        qty: 1,
        unitCharged: null,
        lineCharged: null,
        components: <PriceComponent>[],
        componentsTotal: 0,
        reconciled: false,
        residual: 0,
      ),
      notes: <PriceNote>[],
    );
  }

  /// Read the `data` envelope of a successful `GET product-price-explanation`.
  factory PriceExplanationResult.fromData(Map<String, dynamic>? data) {
    // Not readable unless there is an explanation object. `jsonMap`/`jsonList` everywhere below, so
    // a missing or empty `product`/`notes`/`explanation` (Laravel serialises an empty collection as
    // `[]`) is read as absent rather than throwing on an implicit downcast.
    if (data == null || data['explanation'] is! Map) {
      return PriceExplanationResult.empty();
    }

    final product = jsonMap(data['product']);

    final notes = <PriceNote>[];
    for (final row in jsonList(data['notes'])) {
      if (row is Map) {
        notes.add(PriceNote.fromJson(jsonMap(row)));
      }
    }

    return PriceExplanationResult(
      readable: true,
      productId: _int(product['id']),
      productName: product['name']?.toString() ?? '',
      explanation: PriceExplanation.fromJson(jsonMap(data['explanation'])),
      notes: notes,
    );
  }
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

double? _doubleOrNull(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toDouble();
  }
  return double.tryParse(value.toString());
}

double _double(dynamic value) => _doubleOrNull(value) ?? 0.0;
