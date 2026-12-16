import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/order_customisation_line.dart';
import 'package:store_go_app/core/model/order_detail_model.dart';
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';

/// `PRD-003` / `PRD-004` / `PRICE-003` — WHAT THE SHOPPER ASKED THE STORE TO MAKE, AND ITS PRICE.
/// =================================================================================================
///
/// The Laravel side wrote a `customisation` key onto every basket line on 2026-12-05 and taught
/// `Order::order_detail()` to carry it through that method's rebuild — so the key has been on this
/// app's `order-detail` payload ever since, and **this app read it nowhere**. Measured before the
/// reader was written: `customisation` / `customization` occurred ZERO times in `lib/`. A merchant
/// opening an engraved order on the phone saw the product name and nothing else, while the web order
/// screen showed the engraving.
///
/// ── THE RULES THIS FILE PINS, EACH TAKEN FROM THE SERVER'S OWN READER ────────────────────────────
///
/// `CustomisationOrderLine::on()` answers `[]` for a line with no key, a value that does not parse,
/// and an entry that is not a `{label, value}` pair — *"an absence is never rendered as a claim"*.
/// A label with neither a value nor a file is a field the shopper LEFT BLANK, and printing the label
/// alone would read as *"they chose nothing for this"*. This client refuses the same shapes, so the
/// phone and the web screen cannot disagree about whether an order carries a personalisation.
///
/// ── AND THE ONE RULE THAT IS ABOUT MONEY ─────────────────────────────────────────────────────────
///
/// Each entry may carry a `surcharge`: the per-UNIT amount recorded when the shopper answered, which
/// the server had ALREADY added into the line's `final_price` before the order was written. So this
/// client must print it and never add it. A reader that summed these into the line total would
/// double-charge the display on every personalised order — the same second-answer-to-one-question
/// hazard `J62` forbids, arriving on the read side. `test_the_reader_performs_no_arithmetic_on_the
/// _line_total` is the case that pins it.
void main() {
  setUpAll(() {
    Get.addTranslations(<String, Map<String, String>>{'en_US': en, 'ar_AE': ar});
    Get.updateLocale(const Locale('en', 'US'));
  });

  setUp(() => Get.updateLocale(const Locale('en', 'US')));

  Product line({Object? customisation, String finalPrice = '40.00', String qty = '1'}) =>
      Product.fromJson(<String, dynamic>{
        'product_id': 7,
        'name': 'Blue mug',
        'qty': qty,
        'final_price': finalPrice,
        'variant_id': 0,
        'return': 0,
        if (customisation != null) 'customisation': customisation,
      });

  Map<String, dynamic> answer({
    String label = 'Engraving',
    String type = 'text',
    String value = 'For Dad',
    String filePath = '',
    Object? surcharge,
  }) =>
      <String, dynamic>{
        'label': label,
        'type': type,
        'value': value,
        'file_path': filePath,
        if (surcharge != null) 'surcharge': surcharge,
      };

  group('what reaches the screen', () {
    test('an answered field is read back as a label and a value', () {
      final List<CustomisationAnswer> answers =
          OrderCustomisationLine.on(line(customisation: <dynamic>[answer()]));

      expect(answers, hasLength(1));
      expect(answers.single.label, 'Engraving');
      expect(answers.single.value, 'For Dad');
      expect(OrderCustomisationLine.describe(answers.single), 'Engraving: For Dad');
      expect(OrderCustomisationLine.has(line(customisation: <dynamic>[answer()])), isTrue);
    });

    test('a line with no key carries nothing and is not marked', () {
      expect(OrderCustomisationLine.on(line()), isEmpty);
      expect(OrderCustomisationLine.has(line()), isFalse);
      expect(OrderCustomisationLine.perUnitTotal(line()), 0);
    });

    test('a JSON string is decoded, because product_json round-trips as a whole', () {
      final Product carrier = line(customisation: jsonEncode(<dynamic>[answer()]));

      expect(OrderCustomisationLine.on(carrier), hasLength(1));
      expect(OrderCustomisationLine.on(carrier).single.value, 'For Dad');
    });

    test('an unparseable or wrongly shaped value is an absence, not an error', () {
      expect(OrderCustomisationLine.on(line(customisation: '{not json')), isEmpty);
      expect(OrderCustomisationLine.on(line(customisation: 42)), isEmpty);
      expect(OrderCustomisationLine.on(line(customisation: <dynamic>['a string'])), isEmpty);
      expect(
        OrderCustomisationLine.on(line(customisation: <dynamic>[<String, dynamic>{}])),
        isEmpty,
      );
    });

    test('a label with neither a value nor a file is not printed as an answer', () {
      final Product blank = line(customisation: <dynamic>[answer(value: '')]);

      expect(OrderCustomisationLine.on(blank), isEmpty,
          reason: 'a field the shopper left blank would read as "they chose nothing for this"');
    });

    test('a file answer is named and its path is never printed', () {
      final Product uploaded = line(customisation: <dynamic>[
        answer(type: 'file', value: '', filePath: 'uploads/stores/9/artwork-7f3.png'),
      ]);

      final CustomisationAnswer only = OrderCustomisationLine.on(uploaded).single;

      expect(only.hasFile, isTrue);
      expect(only.isFile, isTrue);
      expect(OrderCustomisationLine.describe(only), 'Engraving: a file the customer uploaded');
      expect(
        OrderCustomisationLine.describe(only),
        isNot(contains('uploads/')),
        reason: 'a stored path is an internal storage key and nothing merchant-facing prints one',
      );
    });
  });

  group('the price half', () {
    test('a recorded surcharge is read as the per-unit amount', () {
      final CustomisationAnswer only = OrderCustomisationLine.on(
        line(customisation: <dynamic>[answer(surcharge: '12.00')]),
      ).single;

      expect(only.surcharge, 12.0);
      expect(only.isCharged, isTrue);
      expect(OrderCustomisationLine.priceOf(only, 'SYP'), '+12.00 SYP');
    });

    test('an answer that cost nothing renders no badge at all', () {
      final CustomisationAnswer free =
          OrderCustomisationLine.on(line(customisation: <dynamic>[answer()])).single;

      expect(free.surcharge, 0);
      expect(free.isCharged, isFalse);
      expect(OrderCustomisationLine.priceOf(free, 'SYP'), '',
          reason: 'an order placed before PRICE-003 must render exactly as it did before');
    });

    test('a negative recorded amount is floored rather than shown as a reduction', () {
      final CustomisationAnswer tampered = OrderCustomisationLine.on(
        line(customisation: <dynamic>[answer(surcharge: '-5.00')]),
      ).single;

      expect(tampered.surcharge, 0,
          reason: 'CustomisationSurcharge::cleanAmount() cannot store a negative, so one on the '
              'wire is a corrupt record; showing it as a reduction would let a tampered '
              'product_json print a refund that never happened');
      expect(OrderCustomisationLine.priceOf(tampered, 'SYP'), '');
    });

    test('a numeric and a string amount read the same', () {
      expect(
        OrderCustomisationLine.on(line(customisation: <dynamic>[answer(surcharge: 12)]))
            .single
            .surcharge,
        12.0,
      );
      expect(
        OrderCustomisationLine.on(line(customisation: <dynamic>[answer(surcharge: '12.00')]))
            .single
            .surcharge,
        12.0,
      );
    });

    /// THE CASE THAT KEEPS THIS READER HONEST. The per-unit total is INFORMATIONAL: the server put
    /// the surcharge into `final_price` before the order was written, so a screen that added this
    /// to the line total would charge the customer twice on the display.
    test('the reader performs no arithmetic on the line total', () {
      final Product carrier = line(
        customisation: <dynamic>[
          answer(surcharge: '5.00'),
          answer(label: 'Finish', type: 'select', value: 'gold', surcharge: '12.00'),
        ],
        finalPrice: '57.00',
        qty: '2',
      );

      expect(OrderCustomisationLine.perUnitTotal(carrier), 17.0);
      expect(carrier.finalPrice, '57.00',
          reason: 'the reader must not rewrite the price the server sent');
    });
  });

  group('round-tripping a line', () {
    test('a pre-feature line gains no key when it is written back', () {
      expect(line().toJson().containsKey(OrderCustomisationLine.key), isFalse,
          reason: 'an unconditional write would add `customisation: null` to every line of every '
              'order, which is the opposite of the graceful seam the server built');
    });

    test('a personalised line keeps its answers verbatim', () {
      final Product carrier = line(customisation: <dynamic>[answer(surcharge: '5.00')]);
      final Product again = Product.fromJson(carrier.toJson());

      expect(OrderCustomisationLine.on(again), hasLength(1));
      expect(OrderCustomisationLine.on(again).single.surcharge, 5.0);
    });
  });

  group('both languages', () {
    test('the frame is translated and the merchant\'s own words are not', () {
      final CustomisationAnswer only = OrderCustomisationLine.on(
        line(customisation: <dynamic>[answer(label: 'نقش', value: 'لأبي', surcharge: '5.00')]),
      ).single;

      Get.updateLocale(const Locale('ar', 'AE'));

      expect(OrderCustomisationLine.describe(only), 'نقش: لأبي',
          reason: 'a label a merchant typed must appear as they typed it, in either language');
      expect(OrderCustomisationLine.priceOf(only, 'ل.س'), '+5.00 ل.س');

      final CustomisationAnswer uploaded = OrderCustomisationLine.on(
        line(customisation: <dynamic>[answer(type: 'file', value: '', filePath: 'uploads/a.png')]),
      ).single;

      expect(OrderCustomisationLine.describe(uploaded), contains('ملف'),
          reason: 'the file placeholder is the part this client supplies, so it IS translated');
    });
  });
}
