import '../../network/result.dart';

/// `TAX-RATES` — THE STORE'S TAX CLASSES AND THEIR RATES, AS `api/admin/tax-rates` HANDS THEM OVER.
/// =================================================================================================
///
/// The merchant web panel shows these over two screens — `taxes.index` lists the tax CLASSES (each a
/// name) and `taxes.show` opens one and lists its rate METHODS. The admin API gained a READ door that
/// returns both in one payload, so the app shows in one screen what percentage each class charges and
/// where it applies. This is the reader of that payload.
///
/// THREE PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - A RATE IS A PERCENTAGE, NOT MONEY. [TaxMethodView.taxRate] is the server's trimmed string
///     ("15", "7.5"); no price, order total or currency travels, so this model reads none.
///   - A NULL JURISDICTION MEANS "EVERYWHERE". [country]/[state]/[city] are null when the method
///     names none (the web datatable's `*`), kept nullable so the screen can say "all".
///   - EVERYTHING FAILS CLOSED. A payload that cannot be read yields [TaxRatesView.empty], which says
///     `readable == false` — "nothing could be read", distinct from a readable store that has
///     configured no tax class ([classes] empty, [readable] true).
class TaxMethodView {
  final int id;
  final String name;

  /// The rate as the server trimmed it — a percentage string, never a currency amount.
  final String taxRate;
  final int priority;

  /// Whether this rate also applies to shipping.
  final bool shippingTaxed;

  /// The jurisdiction. Null is "applies everywhere" (the web screen's `*`), not "unknown".
  final String? country;
  final String? state;
  final String? city;

  /// THE RAW JURISDICTION IDS, null = everywhere. The [country]/[state]/[city] above are display
  /// names; these are what the WRITE doors round-trip, because `UpdateTaxMethod` writes
  /// `country_id = $request->country_id ?: null` — so an edit form that re-saved without them would
  /// silently reset a regional rate to "everywhere", a money-path data loss. The form now offers a
  /// country → state → city picker (seeded from these on an edit), so a merchant can both KEEP a
  /// rate's jurisdiction across an edit and SET one when creating; the server re-checks the AUD-4
  /// cascade either way.
  final int? countryId;
  final int? stateId;
  final int? cityId;

  const TaxMethodView({
    required this.id,
    required this.name,
    required this.taxRate,
    required this.priority,
    required this.shippingTaxed,
    required this.country,
    required this.state,
    required this.city,
    required this.countryId,
    required this.stateId,
    required this.cityId,
  });

  factory TaxMethodView.fromJson(Map<String, dynamic> json) {
    return TaxMethodView(
      id: _int(json['id']) ?? 0,
      name: _string(json['name']),
      taxRate: _string(json['tax_rate']),
      priority: _int(json['priority']) ?? 0,
      shippingTaxed: json['shipping_taxed'] == true,
      country: _nullableString(json['country']),
      state: _nullableString(json['state']),
      city: _nullableString(json['city']),
      countryId: _int(json['country_id']),
      stateId: _int(json['state_id']),
      cityId: _int(json['city_id']),
    );
  }
}

class TaxClassView {
  final int id;
  final String name;
  final int methodCount;
  final List<TaxMethodView> methods;

  const TaxClassView({
    required this.id,
    required this.name,
    required this.methodCount,
    required this.methods,
  });

  factory TaxClassView.fromJson(Map<String, dynamic> json) {
    final methods = <TaxMethodView>[];
    for (final row in jsonList(json['methods'])) {
      if (row is Map) {
        methods.add(TaxMethodView.fromJson(Map<String, dynamic>.from(row)));
      }
    }

    return TaxClassView(
      id: _int(json['id']) ?? 0,
      name: _string(json['name']),
      methodCount: _int(json['method_count']) ?? methods.length,
      methods: methods,
    );
  }
}

class TaxRatesView {
  /// Whether the payload could be read at all. False is "nothing could be read", never "no classes".
  final bool readable;

  /// Whether tax is switched on for the store. False still carries the classes; the screen shows a
  /// notice. (The web screen redirects when tax is off; the app chooses to show the data regardless.)
  final bool taxEnabled;

  final List<TaxClassView> classes;

  const TaxRatesView({
    required this.readable,
    required this.taxEnabled,
    required this.classes,
  });

  /// Fail-closed: nothing could be read.
  factory TaxRatesView.empty() => const TaxRatesView(
        readable: false,
        taxEnabled: false,
        classes: <TaxClassView>[],
      );

  /// True when the read succeeded but no tax class is configured.
  bool get isEmpty => classes.isEmpty;

  factory TaxRatesView.fromData(dynamic data) {
    if (data is! Map) {
      return TaxRatesView.empty();
    }

    final map = Map<String, dynamic>.from(data);

    final classes = <TaxClassView>[];
    for (final row in jsonList(map['classes'])) {
      if (row is Map) {
        classes.add(TaxClassView.fromJson(Map<String, dynamic>.from(row)));
      }
    }

    return TaxRatesView(
      readable: true,
      taxEnabled: map['tax_enabled'] == true,
      classes: classes,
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
