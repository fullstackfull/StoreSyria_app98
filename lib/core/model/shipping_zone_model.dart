import '../../network/result.dart';

/// `SHIP-ZONES(a)` — THE STORE'S SHIPPING ZONES, CLIENT SIDE.
/// =================================================================================================
///
/// A shipping zone is a region a store ships to ("الشام", "Gulf") and the set of shipping methods it
/// offers there. The merchant web panel has had the zones screen since the platform shipped; the
/// admin API gained its read door (`GET api/admin/shipping-zones`) onto the SAME `shipping_zones`
/// rows the web screen renders, so the two surfaces cannot disagree. This is the reader of that
/// payload.
///
/// WHAT THESE CLASSES ARE, AND WHAT THEY ARE NOT. They are READERS of a payload: no network, no
/// state, and NO MONEY. A zone is a name, a region and a list of method NAMES; the only number on a
/// row is [methodCount], the count of methods attached — never a charge. These classes move nothing:
/// there is no write door here, and nothing creates, renames or deletes a zone or re-prices a method.
///
/// EVERYTHING FAILS CLOSED. A payload that cannot be read yields [ShippingZonePage.empty], which says
/// `readable == false` and carries no rows — "nothing could be read", not "no zones".
class ShippingZoneRow {
  final int id;
  final String zoneName;

  /// The region the zone covers. Either may be null — a zone can be country-wide with no state.
  final int? countryId;
  final String? countryName;
  final int? stateId;
  final String? stateName;

  /// The NAMES of the shipping methods offered in this zone, in the order the zone lists them. Names
  /// only: the server publishes no charge on this door.
  final List<String> methodNames;

  /// How many methods this zone offers. A visibility figure, not a charge.
  final int methodCount;

  const ShippingZoneRow({
    required this.id,
    required this.zoneName,
    required this.countryId,
    required this.countryName,
    required this.stateId,
    required this.stateName,
    required this.methodNames,
    required this.methodCount,
  });

  factory ShippingZoneRow.fromJson(Map<String, dynamic> json) {
    final names = <String>[];
    for (final name in jsonList(json['method_names'])) {
      final text = name?.toString() ?? '';
      if (text.isNotEmpty) {
        names.add(text);
      }
    }

    return ShippingZoneRow(
      id: _int(json['id']),
      zoneName: json['zone_name']?.toString() ?? '',
      countryId: _nullableInt(json['country_id']),
      countryName: _nullableString(json['country_name']),
      stateId: _nullableInt(json['state_id']),
      stateName: _nullableString(json['state_name']),
      methodNames: names,
      methodCount: _int(json['method_count']),
    );
  }

  bool get hasRegion => (countryName != null && countryName!.isNotEmpty) ||
      (stateName != null && stateName!.isNotEmpty);

  /// The region as one line, state then country, or null when the zone names neither.
  String? get regionLine {
    final parts = <String>[];
    if (stateName != null && stateName!.isNotEmpty) parts.add(stateName!);
    if (countryName != null && countryName!.isNotEmpty) parts.add(countryName!);
    return parts.isEmpty ? null : parts.join(', ');
  }
}

/// The whole zones payload: the store's zones and the page window.
class ShippingZonePage {
  /// Whether the payload was read. False is "nothing could be read", distinct from a real empty list.
  final bool readable;

  final List<ShippingZoneRow> zones;

  final int page;
  final int perPage;
  final int total;
  final int lastPage;

  const ShippingZonePage({
    required this.readable,
    required this.zones,
    required this.page,
    required this.perPage,
    required this.total,
    required this.lastPage,
  });

  /// The fail-closed value: readable is false, no rows.
  factory ShippingZonePage.empty() {
    return const ShippingZonePage(
      readable: false,
      zones: <ShippingZoneRow>[],
      page: 0,
      perPage: 0,
      total: 0,
      lastPage: 0,
    );
  }

  /// Read the `data` envelope of a successful `GET shipping-zones`.
  factory ShippingZonePage.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return ShippingZonePage.empty();
    }

    final zones = <ShippingZoneRow>[];
    for (final row in jsonList(data['zones'])) {
      // The type test is the guard the parser-handoff census asks for: a row that is not a Map is
      // skipped rather than cast, so a malformed element cannot throw.
      if (row is Map) {
        zones.add(ShippingZoneRow.fromJson(Map<String, dynamic>.from(row)));
      }
    }

    return ShippingZonePage(
      readable: true,
      zones: zones,
      page: _int(data['page']),
      perPage: _int(data['per_page']),
      total: _int(data['total']),
      lastPage: _int(data['last_page']),
    );
  }

  /// True when the store has no zones — a real, readable empty list.
  bool get isEmpty => readable && zones.isEmpty;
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

String? _nullableString(dynamic value) {
  if (value == null) {
    return null;
  }
  final String text = value.toString().trim();
  return text.isEmpty ? null : text;
}
