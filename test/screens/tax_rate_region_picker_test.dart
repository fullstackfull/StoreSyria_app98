import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/view/screen/order_screen/tax_rate_screen.dart';

import '../support/screen_harness.dart';

/// `TAX-RATES` REGION PICKER — the cascade a merchant sets a rate's jurisdiction with, driven on
/// the real screen through the controlled network.
/// =================================================================================================
///
/// The server has always validated the AUD-4 cascade (a state needs its country, a city its state)
/// and this app could round-trip a rate's region unseen; what it could not do was SET one. These
/// cases assert the three properties that are the picker's own rather than the server's:
///
///  1. **THE CASCADE IS GATED LEFT-TO-RIGHT.** On a fresh rate only the country dropdown shows; a
///     state appears only once a country is chosen, a city only once a state is. That is the AUD-4
///     shape enforced on the client, so a merchant cannot build the inconsistent selection the
///     server would refuse.
///  2. **CHOOSING A COUNTRY FETCHES ITS STATES.** The option lists come from the geo doors, not from
///     anything baked into the app, so the selection drives a real read.
///  3. **AN EDIT SEEDS THE PICKER FROM THE RATE.** A regional rate opens showing its own country,
///     state and city — the round-trip that stops an edit silently resetting a rate to "everywhere".
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  setUp(resetScreenHarness);

  Map<String, Object?> method({
    int id = 100,
    String name = 'Standard',
    String? country,
    String? state,
    String? city,
    int? countryId,
    int? stateId,
    int? cityId,
  }) {
    return <String, Object?>{
      'id': id,
      'name': name,
      'tax_rate': '15',
      'priority': 1,
      'shipping_taxed': false,
      'country': country,
      'state': state,
      'city': city,
      'country_id': countryId,
      'state_id': stateId,
      'city_id': cityId,
    };
  }

  Map<String, Object?> taxRatesBody(List<Map<String, Object?>> methods) {
    return <String, Object?>{
      'status': 1,
      'data': <String, Object?>{
        'tax_enabled': true,
        'classes': <Object?>[
          <String, Object?>{
            'id': 5,
            'name': 'Goods',
            'method_count': methods.length,
            'methods': methods,
          },
        ],
      },
    };
  }

  /// The three geo doors. States/cities are keyed to Syria (215); each city carries its state_id,
  /// as the real cities door returns a whole country's cities at once.
  ApiStub geoStub(ApiStub api) {
    return api
      ..on('getStatesByCountry', <String, Object?>{
        'status': 1,
        'data': <Object?>[
          <String, Object?>{'id': 7, 'name': 'Damascus', 'country_id': 215},
          <String, Object?>{'id': 8, 'name': 'Aleppo', 'country_id': 215},
        ],
      })
      ..on('getCitiesByState', <String, Object?>{
        'status': 1,
        'data': <Object?>[
          <String, Object?>{'id': 42, 'name': 'Douma', 'country_id': 215, 'state_id': 7},
          <String, Object?>{'id': 43, 'name': 'Azaz', 'country_id': 215, 'state_id': 8},
        ],
      })
      ..on('countries', <String, Object?>{
        'status': 1,
        'data': <Object?>[
          <String, Object?>{'id': 215, 'name': 'Syria'},
        ],
      });
  }

  testWidgets('a fresh rate shows only the country level until one is chosen, then fetches its states',
      (tester) async {
    final ApiStub api = geoStub(ApiStub()..on('tax-rates', taxRatesBody(<Map<String, Object?>>[])));

    await pumpScreen(tester, const TaxRateScreen(), api: api);
    await pumpUntil(
      tester,
      () => find.byKey(const Key('tax-rates-list')).evaluate().isNotEmpty,
      reason: 'the tax-rates list never rendered',
    );

    await runWithApi(api, () async {
      await tester.tap(find.byKey(const Key('tax-class-add-5')));
      await pumpFrames(tester);

      // The picker is present and the country level fetched; nothing below it is shown yet.
      expect(find.byKey(const Key('tax-method-region-picker')), findsOneWidget);
      expect(api.sawRequestFor('countries'), isTrue,
          reason: 'opening the form must read the list of countries');
      expect(find.text('Country'), findsOneWidget);
      expect(find.text('State / Province'), findsNothing,
          reason: 'a state cannot be chosen before a country');
      expect(find.text('City'), findsNothing);

      // Choose Syria through the control itself, which must fetch its states and reveal the level.
      final DropdownButtonFormField<int> country =
          tester.widget(find.byType(DropdownButtonFormField<int>));
      country.onChanged!(215);
      await pumpFrames(tester);

      expect(api.sawRequestFor('getStatesByCountry'), isTrue,
          reason: 'choosing a country must read its states');
      expect(find.text('State / Province'), findsOneWidget);

      // Visual evidence of the open picker (a no-op unless SS_CAPTURE_DIR is set).
      await captureScreen(tester, 'flutter-tax-rate-region-picker');
    });

    expectNoRealNetwork('the tax-rate region picker');
  });

  testWidgets('editing a regional rate opens the picker seeded with its own country, state and city',
      (tester) async {
    final ApiStub api = geoStub(
      ApiStub()
        ..on(
          'tax-rates',
          taxRatesBody(<Map<String, Object?>>[
            method(
              country: 'Syria',
              state: 'Damascus',
              city: 'Douma',
              countryId: 215,
              stateId: 7,
              cityId: 42,
            ),
          ]),
        ),
    );

    await pumpScreen(tester, const TaxRateScreen(), api: api);
    await pumpUntil(
      tester,
      () => find.byKey(const Key('tax-rates-list')).evaluate().isNotEmpty,
      reason: 'the tax-rates list never rendered',
    );

    await runWithApi(api, () async {
      await tester.tap(find.byKey(const Key('tax-method-edit-100')));
      await pumpFrames(tester);

      expect(find.byKey(const Key('tax-method-region-picker')), findsOneWidget);
      // All three levels are shown because the rate carries all three ids...
      expect(find.text('Country'), findsOneWidget);
      expect(find.text('State / Province'), findsOneWidget);
      expect(find.text('City'), findsOneWidget);
      // ...and each shows the rate's OWN region, seeded before the network even answers.
      expect(find.text('Syria'), findsOneWidget);
      expect(find.text('Damascus'), findsOneWidget);
      expect(find.text('Douma'), findsOneWidget);
    });

    expectNoRealNetwork('the tax-rate region picker (edit)');
  });
}
