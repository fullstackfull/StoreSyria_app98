import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/view/screen/order_screen/order_detail_screen.dart';

import '../support/golden_harness.dart';
import '../support/nested_fixtures.dart';
import '../support/screen_harness.dart';

/// `J62` / `PRD-005` clause (ii) — THE ORDER DETAIL SAYS WHEN A LINE WAS BOUGHT AS A BUNDLE.
/// =================================================================================================
///
/// The server-side half is a Laravel lane's: a `bundle` key on each `product_json` line, preserved
/// through `Order::order_detail()`'s rebuild, which had been dropping it — both of that method's
/// branches replace the line with a fixed list of keys, so both web order screens printed nothing
/// for every bundle ever bought, silently and in both directions.
///
/// `test/models/order_bundle_line_test.dart` owns the document rules and the join. What only a
/// driven screen shows is that row *n* gets ITS OWN bundle: the sentence is built from the order's
/// other lines, so a join that ignored the group token would put the same sentence on every row of
/// the order and look perfectly plausible.
///
/// THE SEAM IS THE DEFAULT HERE, as it is on the server. The key is set only when the line has one,
/// so every order written before the feature — every order on any live installation — renders
/// exactly as it did, and the fixture's own default carries no bundle at all.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  const String groupToken = '0123456789abcdef';

  Map<String, dynamic> bundleDoc({
    String kind = 'flexible',
    String group = groupToken,
    Map<String, dynamic>? selection,
  }) =>
      <String, dynamic>{
        'parent': 9,
        'group': group,
        'kind': kind,
        'selection': selection ?? <String, dynamic>{'41': 2, '55': 1},
      };

  /// The shared fixture's own line maps with the two keys this file varies overwritten, rather
  /// than hand-built ones — several of those keys are strings on the wire and the real parser
  /// casts them, so a plausible literal map is a different shape from the server's.
  List<Map<String, dynamic>> products({
    Object? firstBundle,
    Object? secondBundle,
  }) =>
      <Map<String, dynamic>>[
        <String, dynamic>{
          ...orderProductLine(qty: 2),
          'product_id': 41,
          if (firstBundle != null) 'bundle': firstBundle,
        },
        <String, dynamic>{
          ...orderProductLine(name: 'Damask Rose Water, 250ml', qty: 1, price: '12,000'),
          'product_id': 55,
          if (secondBundle != null) 'bundle': secondBundle,
        },
      ];

  Future<void> openOrder(
    WidgetTester tester,
    List<Map<String, dynamic>> lines,
    GoldenCombination c,
  ) async {
    late OrderController orders;
    final api = ApiStub()..on('/vieworder', orderDetailResponse(products: lines));

    await pumpScreen(
      tester,
      const OrderDetailScreen(orderId: '1042'),
      api: api,
      combination: c,
      register: () {
        orders = Get.put(OrderController());
      },
    );

    await pumpUntil(tester, () => orders.orderDetail != null,
        reason: 'the order never loaded. Recorded requests: ${api.calls}');
    await pumpFrames(tester, frames: 10);
    await drainToasts(tester);

    expect(tester.takeException(), isNull, reason: 'the order detail threw in ${c.name}');
  }

  String? textAt(WidgetTester tester, String key) {
    final finder = find.byKey(Key(key));
    if (finder.evaluate().isEmpty) return null;
    return (tester.widget(finder) as Text).data;
  }

  group('both lines of a bundle', () {
    for (final combination in kFourCombinations) {
      testWidgets('name it and its members in ${combination.name}', (tester) async {
        await openOrder(
          tester,
          products(firstBundle: bundleDoc(), secondBundle: bundleDoc()),
          combination,
        );

        final bool arabic = combination.direction == TextDirection.rtl;

        expect(textAt(tester, 'bundle-label-1'), arabic ? 'حزمة بالاختيار' : 'Bundle choice');
        expect(textAt(tester, 'bundle-label-2'), arabic ? 'حزمة بالاختيار' : 'Bundle choice');

        // The SAME sentence on both rows is correct here and is the thing worth stating: they
        // were bought together, so each names the whole bundle.
        final String expected = arabic
            ? 'جزء من حزمة: 2 × Aleppo Laurel Soap, 6 bars, 1 × Damask Rose Water, 250ml'
            : 'Part of a bundle: 2 × Aleppo Laurel Soap, 6 bars, 1 × Damask Rose Water, 250ml';

        expect(textAt(tester, 'bundle-sentence-1'), expected);
        expect(textAt(tester, 'bundle-sentence-2'), expected);

        expect(
          Theme.of(tester.element(find.byType(OrderDetailScreen))).brightness,
          combination.dark ? Brightness.dark : Brightness.light,
        );

        await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
        await pumpFrames(tester, frames: 8);

        await captureScreen(
          tester,
          captureName('order-line-bundle', combination),
        );
      });
    }

    testWidgets('a fixed bundle wears the other badge', (tester) async {
      await openOrder(
        tester,
        products(firstBundle: bundleDoc(kind: 'fixed'), secondBundle: bundleDoc(kind: 'fixed')),
        kFourCombinations.first,
      );

      expect(textAt(tester, 'bundle-label-1'), 'Bundle');
    });
  });

  group('the rows that must say nothing', () {
    testWidgets('an order whose lines carry no bundle key at all', (tester) async {
      await openOrder(tester, products(), kFourCombinations.first);

      expect(textAt(tester, 'bundle-label-1'), isNull);
      expect(textAt(tester, 'bundle-sentence-1'), isNull);
      expect(textAt(tester, 'bundle-label-2'), isNull);

      // The products still render, which is what makes the absence meaningful rather than a
      // screen that failed to build.
      expect(find.text('Aleppo Laurel Soap, 6 bars'), findsOneWidget);
      expect(find.text('Damask Rose Water, 250ml'), findsOneWidget);
    });

    /// ONE LINE IN A BUNDLE AND ONE NOT. The second row must stay bare, which is the case a join
    /// that ignored the group token would fail — and it would fail PLAUSIBLY, by captioning the
    /// whole order.
    testWidgets('a line outside the bundle stays bare', (tester) async {
      await openOrder(
        tester,
        products(firstBundle: bundleDoc(selection: <String, dynamic>{'41': 2})),
        kFourCombinations.first,
      );

      expect(textAt(tester, 'bundle-sentence-1'),
          'Part of a bundle: 2 × Aleppo Laurel Soap, 6 bars');
      expect(textAt(tester, 'bundle-label-2'), isNull);
      expect(textAt(tester, 'bundle-sentence-2'), isNull);
    });

    /// A DOCUMENT THE SERVER'S OWN READER REFUSES renders as an ordinary line rather than as an
    /// error. `decode()` answers `[]` for a group that is not 16 hex characters.
    testWidgets('a malformed document is an ordinary line, not a broken one', (tester) async {
      await openOrder(
        tester,
        products(firstBundle: bundleDoc(group: 'nope')),
        kFourCombinations.first,
      );

      expect(textAt(tester, 'bundle-label-1'), isNull);
      expect(find.text('Aleppo Laurel Soap, 6 bars'), findsOneWidget);
    });
  });
}
