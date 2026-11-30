import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/order_model.dart';
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';
import 'package:store_go_app/view/new_widgets/top_orders.dart';

/// P02-K8 / parity gap G8 — the order card names which path created the order.
///
/// WHAT WAS MISSING, measured on both surfaces. The web's list card prints a badge with the
/// creating path (`order/partials/kanban-card.blade.php`, behind `@if ($ssSource !== null)`);
/// the app's card printed nothing, although `order_source` was already on the wire — the admin
/// API's `OrderList` serialises whole `Order` models, so the key reached this client and had no
/// reader. TWO HALVES had to be closed and both are asserted here: `OrderData.fromJson` has to
/// KEEP the key, and the card has to DRAW it.
///
/// THE ABSENCE IS ASSERTED AS HARD AS THE PRESENCE. An order carrying no source predates the
/// column; the server deliberately defines no `SOURCE_UNKNOWN` and the web renders nothing at
/// all for it. So the third test here would fail on the obvious wrong fix — a chip reading
/// "Unknown" or defaulting to Storefront — which is the fabrication the whole design forbids.
///
/// RTL IS CHECKED BECAUSE THE CHIP IS NEW CHROME IN A ROW THAT ALREADY HAD TWO CHILDREN. The
/// Arabic merchant must see the Arabic word from the server's own catalogue, laid out
/// right-to-left, with no overflow — `tester.takeException()` is what catches the overflow,
/// since a RenderFlex overflow is reported as an exception rather than a failed finder.
void main() {
  setUpAll(() => Get.addTranslations({'en': en, 'ar': ar}));
  setUp(() => Get.locale = const Locale('en', 'US'));

  Widget host(Widget Function(BuildContext) build, {TextDirection? direction}) =>
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (context, _) => MaterialApp(
          home: Directionality(
            textDirection: direction ?? TextDirection.ltr,
            child: Scaffold(body: Builder(builder: build)),
          ),
        ),
      );

  Widget card(BuildContext context, {String? source}) => allOrdersListItemWidget(
    context: context,
    orderId: '#1001',
    date: '12 Jan 2026',
    maskedName: 'Layla',
    price: '120.00 \$',
    primaryBadgeLabel: 0,
    secondaryBadgeLabel: 'Paid',
    orderSource: source,
  );

  group('the card names the path that created the order', () {
    testWidgets('a point-of-sale order says so', (tester) async {
      await tester.pumpWidget(host((c) => card(c, source: 'pos')));
      await tester.pumpAndSettle();

      expect(
        find.text('Point of sale'),
        findsOneWidget,
        reason: 'the merchant cannot tell a till sale from a storefront order',
      );
    });

    testWidgets('a manually entered order says so', (tester) async {
      await tester.pumpWidget(host((c) => card(c, source: 'manual')));
      await tester.pumpAndSettle();

      expect(find.text('Entered manually'), findsOneWidget);
    });

    testWidgets('an order with no recorded source shows no chip at all', (
      tester,
    ) async {
      await tester.pumpWidget(host((c) => card(c, source: null)));
      await tester.pumpAndSettle();

      for (final label in <String>[
        'Point of sale',
        'Entered manually',
        'Storefront',
      ]) {
        expect(
          find.text(label),
          findsNothing,
          reason:
              'an order older than the column has no source, and naming one '
              'presents a fabrication as a record',
        );
      }
    });

    testWidgets('a source the server does not define shows no chip either', (
      tester,
    ) async {
      await tester.pumpWidget(host((c) => card(c, source: 'marketplace')));
      await tester.pumpAndSettle();

      expect(find.text('Storefront'), findsNothing);
      expect(find.text('marketplace'), findsNothing);
    });
  });

  group('the chip is bilingual and fits in both directions', () {
    testWidgets('Arabic, right to left, from the server catalogue', (
      tester,
    ) async {
      Get.locale = const Locale('ar');
      addTearDown(() => Get.locale = const Locale('en', 'US'));

      await tester.pumpWidget(
        host((c) => card(c, source: 'storefront'), direction: TextDirection.rtl),
      );
      await tester.pumpAndSettle();

      expect(find.text('واجهة المتجر'), findsOneWidget);
      expect(
        tester.takeException(),
        isNull,
        reason: 'the new chip overflows the card header in Arabic RTL',
      );
    });

    testWidgets('English, left to right, no overflow', (tester) async {
      await tester.pumpWidget(host((c) => card(c, source: 'manual')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  /// THE WIRE HALF. A card that can draw the chip is useless if the model drops the key, and
  /// this is the half that was actually missing — `OrderData.fromJson` listed thirty-four keys
  /// and not this one.
  group('the model keeps the key the server already sends', () {
    test('order_source survives fromJson', () {
      final order = OrderData.fromJson(<String, dynamic>{
        'id': 7,
        'order_source': 'pos',
      });

      expect(order.orderSource, 'pos');
    });

    test('an order without the key reads null rather than a default', () {
      final order = OrderData.fromJson(<String, dynamic>{'id': 7});

      expect(order.orderSource, isNull);
    });

    test('and it survives the round trip back to json', () {
      final order = OrderData.fromJson(<String, dynamic>{
        'id': 7,
        'order_source': 'manual',
      });

      expect(order.toJson()['order_source'], 'manual');
    });
  });
}
