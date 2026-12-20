import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/geo_region_model.dart';

/// `TAX-RATES` REGION PICKER — the geo reader, which parses three doors of the same shape.
///
/// The picker's whole correctness rests on three things this model must get right, each asserted
/// below: a city carries a `state_id` the picker filters on (the cities door returns a whole
/// country), a malformed row never becomes a nameless un-selectable option, and the int coercion
/// survives the string ids these legacy tables sometimes hand back.
void main() {
  group('GeoRegion.fromJson', () {
    test('reads a country (no parent ids)', () {
      final c = GeoRegion.fromJson(<String, dynamic>{'id': 215, 'name': 'Syria'});

      expect(c.id, 215);
      expect(c.name, 'Syria');
      expect(c.countryId, isNull);
      expect(c.stateId, isNull);
    });

    test('reads a state carrying its country_id', () {
      final s = GeoRegion.fromJson(
        <String, dynamic>{'id': 7, 'name': 'Damascus', 'country_id': 215},
      );

      expect(s.id, 7);
      expect(s.countryId, 215);
      expect(s.stateId, isNull);
    });

    test('reads a city carrying BOTH country_id and state_id', () {
      // The cities door returns every city of the country, so the state_id is what the picker
      // filters on — if this stopped being read, the city dropdown would show every city in Syria.
      final city = GeoRegion.fromJson(
        <String, dynamic>{'id': 42, 'name': 'Douma', 'country_id': 215, 'state_id': 7},
      );

      expect(city.id, 42);
      expect(city.countryId, 215);
      expect(city.stateId, 7);
    });

    test('coerces string ids, because these legacy tables sometimes send them', () {
      final s = GeoRegion.fromJson(
        <String, dynamic>{'id': '7', 'name': 'Damascus', 'country_id': '215', 'state_id': null},
      );

      expect(s.id, 7);
      expect(s.countryId, 215);
      expect(s.stateId, isNull);
    });
  });

  group('GeoRegion.listFrom', () {
    test('parses a list of maps', () {
      final list = GeoRegion.listFrom(<dynamic>[
        <String, dynamic>{'id': 1, 'name': 'Damascus', 'country_id': 215},
        <String, dynamic>{'id': 2, 'name': 'Aleppo', 'country_id': 215},
      ]);

      expect(list, hasLength(2));
      expect(list.map((r) => r.name), <String>['Damascus', 'Aleppo']);
    });

    test('drops rows with no usable id or name, so none becomes a blank option', () {
      final list = GeoRegion.listFrom(<dynamic>[
        <String, dynamic>{'id': 1, 'name': 'Damascus'},
        <String, dynamic>{'id': 0, 'name': 'Bad'}, // id 0 is the picker's "any" sentinel
        <String, dynamic>{'id': 2, 'name': ''}, // nameless
        'not a map',
      ]);

      expect(list, hasLength(1));
      expect(list.single.name, 'Damascus');
    });

    test('returns an empty list for a non-list (fails closed)', () {
      expect(GeoRegion.listFrom(null), isEmpty);
      expect(GeoRegion.listFrom(<String, dynamic>{'id': 1}), isEmpty);
    });
  });
}
