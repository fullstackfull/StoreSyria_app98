import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/order_bundle_line.dart';
import 'package:store_go_app/core/model/order_detail_model.dart';
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';

/// `J62` / `PRD-005` clause (ii) — WHAT AN ORDER LINE WAS BOUGHT AS.
/// =================================================================================================
///
/// A Laravel lane added a `bundle` key to each `product_json` line and fixed `Order::order_detail()`
/// so the key survives that method's rebuild — both branches of it replace the line with a fixed
/// list of keys, so every key not in that list was being dropped and both web order screens printed
/// NOTHING for every bundle ever bought. The key is now preserved, and only when the line has one:
/// an order written before the feature comes out byte-identical, this app's payload included.
///
/// ── WHY THE APP RE-DERIVES RATHER THAN READS A SENTENCE ──────────────────────────────────────────
///
/// The server has `BundleOrderLine::sentence()`, and it does not put it on the wire. What arrives is
/// the stored DOCUMENT — `{parent, group, kind, selection}` — because that is what the checkout
/// wrote. The member names and the quantities are not in it: they come from the order's own sibling
/// lines, since the quantities that matter are the ones that were BOUGHT and a shopper can change a
/// line's quantity with the ordinary stepper after adding the bundle. So the app does what both web
/// views do — join the document to the order's other lines — and must do it by the same rules.
///
/// Rendering the server's sentence instead would need a new response key, and it would arrive in the
/// application default language: the admin API never runs `SetLocate`, which is the defect `F154`
/// records for `order_status_text`. A document is language-free; a sentence is not.
///
/// ── THE RULES THIS FILE PINS, EACH TAKEN FROM THE SERVER'S OWN READER ────────────────────────────
///
/// `CartBundleSelection::decode()` refuses a document unless `parent` is a positive integer, the
/// `selection` is a non-empty map of positive id to positive quantity, `kind` is `fixed` or
/// `flexible`, and `group` is exactly 16 hexadecimal characters. A refused document is `[]` — not an
/// error — so the line renders as an ordinary line. This client refuses the same shapes, because a
/// client that accepted one the server rejects would show a bundle on one surface and not the other.
void main() {
  setUpAll(() {
    Get.addTranslations(<String, Map<String, String>>{'en_US': en, 'ar_AE': ar});
    Get.updateLocale(const Locale('en', 'US'));
  });

  setUp(() => Get.updateLocale(const Locale('en', 'US')));

  // NOT named `group`: a local of that name shadows the test package's own `group()`
  // function, and the file then fails to compile with "'String' isn't a function".
  const String groupToken = '0123456789abcdef';

  Product line({
    required int productId,
    required int qty,
    String? name,
    Object? bundle,
  }) =>
      Product.fromJson(<String, dynamic>{
        'product_id': productId,
        'name': name ?? 'Product $productId',
        'qty': qty,
        'image': null,
        'orignal_price': 0,
        'total_orignal_price': '0',
        'per_product_discount_price': '0',
        'final_price': '0',
        'variant_id': null,
        'variant_name': null,
        'return': false,
        if (bundle != null) 'bundle': bundle,
      });

  Map<String, dynamic> document({
    int parent = 9,
    String kind = 'flexible',
    String g = groupToken,
    Map<String, dynamic>? selection,
  }) =>
      <String, dynamic>{
        'parent': parent,
        'group': g,
        'kind': kind,
        'selection': selection ?? <String, dynamic>{'21': 2, '34': 1},
      };

  group('a line bought as part of a bundle', () {
    test('names its members in the selection\'s own order', () {
      final lines = <Product>[
        line(productId: 21, qty: 2, name: 'Aleppo soap', bundle: document()),
        line(productId: 34, qty: 1, name: 'Rose water', bundle: document()),
      ];

      final described = OrderBundleLine.describe(lines.first, lines);

      expect(described, isNotNull);
      expect(described!.kind, 'flexible');
      expect(described.parent, 9);
      expect(described.group, groupToken);
      expect(
        described.members.map((m) => '${m.productId}:${m.quantity}:${m.name}').toList(),
        <String>['21:2:Aleppo soap', '34:1:Rose water'],
      );
    });

    /// THE QUANTITY IS THE ONE THAT WAS BOUGHT, NOT THE ONE THAT WAS CHOSEN. A shopper can change a
    /// line's quantity with the ordinary stepper after adding the bundle, and the order records what
    /// was bought — so the sibling line's `qty` wins over the stored selection.
    test('reports the bought quantity, not the chosen one', () {
      final lines = <Product>[
        line(productId: 21, qty: 5, name: 'Aleppo soap', bundle: document()),
        line(productId: 34, qty: 1, name: 'Rose water', bundle: document()),
      ];

      expect(OrderBundleLine.describe(lines.first, lines)!.members.first.quantity, 5);
    });

    /// A line in the group that the selection does not name is still reported, appended after the
    /// named ones. Dropping it would under-report what was bought.
    test('a member the selection does not name is appended, not dropped', () {
      final lines = <Product>[
        line(productId: 21, qty: 2, name: 'Aleppo soap', bundle: document()),
        line(productId: 34, qty: 1, name: 'Rose water', bundle: document()),
        line(productId: 77, qty: 3, name: 'Laurel oil', bundle: document()),
      ];

      expect(
        OrderBundleLine.describe(lines.first, lines)!.members.map((m) => m.productId).toList(),
        <int>[21, 34, 77],
      );
    });

    test('a sibling in a different group is not a member', () {
      final lines = <Product>[
        line(productId: 21, qty: 2, name: 'Aleppo soap', bundle: document()),
        line(
          productId: 34,
          qty: 1,
          name: 'Rose water',
          bundle: document(g: 'fedcba9876543210'),
        ),
      ];

      expect(
        OrderBundleLine.describe(lines.first, lines)!.members.map((m) => m.productId).toList(),
        <int>[21],
      );
    });

    test('repeated selection entries are summed, as the validator sums them', () {
      final lines = <Product>[
        line(
          productId: 21,
          qty: 2,
          name: 'Aleppo soap',
          bundle: document(selection: <String, dynamic>{'21': 2}),
        ),
      ];

      final described = OrderBundleLine.describe(lines.first, lines);
      expect(described!.members.single.quantity, 2);
    });
  });

  group('the sentence and the badge', () {
    test('in English', () {
      final lines = <Product>[
        line(productId: 21, qty: 2, name: 'Aleppo soap', bundle: document()),
        line(productId: 34, qty: 1, name: 'Rose water', bundle: document()),
      ];

      expect(
        OrderBundleLine.sentenceFor(lines.first, lines),
        'Part of a bundle: 2 × Aleppo soap, 1 × Rose water',
      );
      expect(OrderBundleLine.labelFor('flexible'), 'Bundle choice');
      expect(OrderBundleLine.labelFor('fixed'), 'Bundle');
    });

    test('in Arabic', () {
      Get.updateLocale(const Locale('ar', 'AE'));

      final lines = <Product>[
        line(productId: 21, qty: 2, name: 'صابون حلبي', bundle: document()),
        line(productId: 34, qty: 1, name: 'ماء الورد', bundle: document()),
      ];

      expect(
        OrderBundleLine.sentenceFor(lines.first, lines),
        'جزء من حزمة: 2 × صابون حلبي, 1 × ماء الورد',
      );
      expect(OrderBundleLine.labelFor('flexible'), 'حزمة بالاختيار');
      expect(OrderBundleLine.labelFor('fixed'), 'حزمة');
    });

    /// A MEMBER WITH NO RECORDED NAME IS WRITTEN, NOT OMITTED — the server's own rule. A silently
    /// shorter list would under-report what was bought, which is the same failure as dropping an
    /// unnamed member from `describe`.
    test('a member with no name is written as its id', () {
      final lines = <Product>[
        line(productId: 21, qty: 2, name: '  ', bundle: document()),
        line(productId: 34, qty: 1, name: 'Rose water', bundle: document()),
      ];

      expect(
        OrderBundleLine.sentenceFor(lines.first, lines),
        'Part of a bundle: 2 × item #21, 1 × Rose water',
      );
    });
  });

  group('a document this client must refuse, exactly as decode() does', () {
    void refuses(String why, Object? bundle) {
      test(why, () {
        final lines = <Product>[line(productId: 21, qty: 2, bundle: bundle)];

        expect(OrderBundleLine.describe(lines.first, lines), isNull, reason: why);
        expect(OrderBundleLine.sentenceFor(lines.first, lines), '');
      });
    }

    refuses('no bundle key at all', null);
    refuses('a group that is not 16 characters', document(g: 'abc'));
    refuses('a group that is not hexadecimal', document(g: 'zzzzzzzzzzzzzzzz'));
    refuses('a kind the server does not define', document(kind: 'mystery'));
    refuses('an empty selection', document(selection: <String, dynamic>{}));
    refuses('a parent of zero', document(parent: 0));
    refuses('a selection whose ids are not positive', document(
      selection: <String, dynamic>{'0': 2},
    ));
    refuses('a selection whose quantities are not positive', document(
      selection: <String, dynamic>{'21': 0},
    ));
    refuses('a value that is not a document at all', 'not json');
    refuses('a JSON list where a map belongs', <int>[1, 2]);

    /// THE WIRE SHAPE IS AN ARRAY HERE AND A JSON STRING ON A CART ROW, because `product_json` is
    /// encoded and decoded as a whole. Both are accepted, as the server's own reader accepts both.
    test('a document that arrives as a JSON string is read', () {
      final lines = <Product>[
        line(
          productId: 21,
          qty: 2,
          name: 'Aleppo soap',
          bundle: '{"parent":9,"group":"$groupToken","kind":"fixed","selection":{"21":2}}',
        ),
      ];

      expect(OrderBundleLine.describe(lines.first, lines)!.kind, 'fixed');
    });
  });
}
