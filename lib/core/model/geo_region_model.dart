/// `TAX-RATES` REGION PICKER — THE GEO CASCADE A TAX RATE'S JURISDICTION IS CHOSEN FROM.
/// =================================================================================================
///
/// The admin API exposes the platform's geography over three READ doors — `/countries`,
/// `/getStatesByCountry?country_id=` and `/getCitiesByState?country_id=` — onto the same global
/// `countries`/`states`/`cities` reference tables the web tax-method form picks a region from. This
/// is the reader of all three: one shape, because every row is the same `{id, name}` with an
/// optional parent id, so the picker needs one model and one parser.
///
/// WHY `parentId` IS NULLABLE AND WHAT IT MEANS PER DOOR. A country has none. A state carries its
/// `country_id`. A city carries BOTH a `country_id` and a `state_id`, and the cities door filters by
/// COUNTRY (not state, despite its name), returning every city of the country — so the picker reads
/// [GeoRegion.stateId] to narrow the list to the chosen state on the client. Nothing here charges
/// anything: a region is a policy parameter, and the chosen ids are validated by the AUD-4 cascade
/// server-side on the write.
class GeoRegion {
  final int id;
  final String name;

  /// The owning country, present on a state and a city, null on a country.
  final int? countryId;

  /// The owning state, present only on a city — the field the cities list is filtered by on the
  /// client, because the cities door returns a whole country's cities at once.
  final int? stateId;

  const GeoRegion({
    required this.id,
    required this.name,
    this.countryId,
    this.stateId,
  });

  factory GeoRegion.fromJson(Map<String, dynamic> json) {
    return GeoRegion(
      id: _int(json['id']) ?? 0,
      name: json['name'] == null ? '' : json['name'].toString(),
      countryId: _int(json['country_id']),
      stateId: _int(json['state_id']),
    );
  }

  /// Parse the `data` array of any of the three geo doors into regions, dropping anything without a
  /// usable id so a malformed row can never become a nameless, un-selectable option.
  static List<GeoRegion> listFrom(dynamic data) {
    final regions = <GeoRegion>[];
    if (data is List) {
      for (final row in data) {
        if (row is Map) {
          final region = GeoRegion.fromJson(Map<String, dynamic>.from(row));
          if (region.id > 0 && region.name.isNotEmpty) {
            regions.add(region);
          }
        }
      }
    }
    return regions;
  }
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
