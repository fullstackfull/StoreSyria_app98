import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/model/top_order_model.dart';
import 'package:store_go_app/view/screen/order_screen/order_screen.dart';

import '../support/golden_harness.dart';
import '../support/list_page_fixtures.dart';
import '../support/screen_harness.dart';

/// `P02-K8` G8, THIRD SURFACE — THE TOP-ORDERS STRIP, WHICH WAS THE ONE LEFT SILENT.
/// =================================================================================================
///
/// `GET Top_orders` now carries `order_source` per row. `TopOrderItem.fromJson` listed ten keys and
/// not that one, so the value was dropped before `toOrderData()` could carry it and the compact
/// card had nothing to draw — while the list card DIRECTLY BELOW IT on the same screen drew the
/// chip for the same order. That is the worst version of a parity gap: not an absence a merchant
/// could read as "this app does not show that", but two cards on one screen disagreeing.
///
/// AND THE STRIP IS NOT A DUPLICATE OF THE LIST. Top orders are the highest-value orders, selected
/// by the server; the list below is paginated and filtered, so a top order need not be on screen at
/// all. Reading "where did my biggest order come from" off the strip is exactly the question the
/// chip answers.
///
/// THIS FILE DRIVES THE SCREEN rather than the widget, for `order_list_source_chip_test.dart`'s
/// reason: a card that paints perfectly for a parameter no screen passes is the Flutter shape of a
/// defect this project has shipped three times. Four links have to hold and none is asserted
/// elsewhere — `TopOrderItem.fromJson` keeping the key, `toOrderData()` carrying it,
/// `_OrderScreenState` passing it at the strip's own call site, and `topOrderCardWidget` reaching
/// its label arm.
///
/// THE ABSENCE IS DRIVEN IN THE SAME STRIP. Three rows: one `pos`, one `phone` — a source this
/// client could not name at all until today — and one with **no `order_source` key**, which is what
/// an order older than the column really looks like on the wire.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Map<String, Object?> topRow({
    required int id,
    required String ref,
    required String customer,
    String? orderSource,
  }) =>
      <String, Object?>{
        'id': id,
        'order_number': ref,
        'customer_id': 3,
        'customer_name': customer,
        'order_date': '2026-12-01 10:00:00',
        'final_price': '126500',
        'payment_status': 'Paid',
        'delivered_status': 1,
        'delivered_status_text': 'Delivered',
        if (orderSource != null) 'order_source': orderSource,
      };

  Map<String, Object?> topOrders() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'store_id': 7,
          'store_name': 'Damascus Textiles',
          'count': 3,
          'currency_symbol': 'ل.س',
          'top_orders': <Object?>[
            topRow(id: 3001, ref: 'TOP-3001', customer: 'Marwan Haddad', orderSource: 'pos'),
            topRow(id: 3002, ref: 'TOP-3002', customer: 'ليلى حداد', orderSource: 'phone'),
            topRow(id: 3003, ref: 'TOP-3003', customer: 'Rana Khoury'),
          ],
        },
      };

  /// `orderlist` CARRIES ONE ROW WITH NO `order_source`, AND BOTH HALVES OF THAT ARE REQUIRED.
  ///
  /// ONE ROW, because the strip is not reachable with an empty list: `_OrderScreenState` returns
  /// the `EmptyState` sliver when `orderList.isEmpty`, BEFORE the builder that draws the strip, so
  /// an empty-list stub paints no strip however many top orders the controller holds. Measured —
  /// this file first failed exactly there, with three orders in `topOrderList` and nothing on
  /// screen. (Worth recording as a product observation and not fixed here: a merchant whose
  /// filter matches no orders loses the top-orders strip too, which is a surface that has nothing
  /// to do with the filter.)
  ///
  /// AND NO SOURCE ON IT, because the list card draws the same chip from the same helper, so a
  /// row carrying one would make every count below ambiguous about which card drew it.
  /// `Top_orders` WITH ITS CAPITALS. `ApiStub.on` matches the path fragment case-SENSITIVELY and
  /// the admin route really is `/api/admin/Top_orders`, so a rule keyed `toporder` never matches
  /// and the fixture is never served -- which is how this file first failed, with the request
  /// recorded, a `Success` logged and an empty strip. `order_list_source_chip_test.dart` keys its
  /// own (deliberately empty) top-orders rule the lowercase way, which is harmless there only
  /// because an unmatched request and an empty list look the same.
  ApiStub stub() => ApiStub()
    ..on('Top_orders', topOrders())
    ..on('orderlist', <String, Object?>{
      'status': 1,
      'data': <String, Object?>{
        'current_page': 1,
        'last_page': 1,
        'per_page': 10,
        'total': 1,
        'data': <Object?>[
          orderRow(
            id: 4001,
            ref: 'SS-4001',
            customer: 'Hadi Nasr',
            total: '12000',
            status: 0,
            statusText: 'Pending',
            // No `orderSource:` — see the note above.
          ),
        ],
      },
    });

  Future<OrderController> pumpStrip(
    WidgetTester tester, {
    required ApiStub api,
    required GoldenCombination combination,
  }) async {
    late final OrderController controller;

    await pumpScreen(
      tester,
      const OrderScreen(),
      api: api,
      combination: combination,
      register: () {
        controller = Get.put(OrderController());
      },
    );

    await pumpUntil(
      tester,
      () => controller.topOrderList.length >= 3,
      reason: 'the three top orders never reached the controller, so nothing below is about the '
          'chip. Recorded calls: ${api.calls}',
    );

    await pumpUntil(
      tester,
      () => find.textContaining('TOP-3001').evaluate().isNotEmpty,
      reason: 'the strip holds three orders and painted none of them',
    );

    await drainToasts(tester);

    return controller;
  }

  group('the model keeps the key the strip needs', () {
    test('TopOrderItem parses order_source and toOrderData carries it', () {
      final model = TopOrderModel.fromJson(topOrders());
      final items = model.data?.topOrders ?? <TopOrderItem>[];

      expect(items.length, 3);
      expect(items.map((i) => i.orderSource).toList(), <String?>['pos', 'phone', null]);
      expect(
        items.map((i) => i.toOrderData().orderSource).toList(),
        <String?>['pos', 'phone', null],
        reason: 'the strip renders through `toOrderData()`, so a value parsed and then dropped in '
            'the conversion is the same defect one layer down',
      );
    });
  });

  group('the top-orders strip names the path that created each order', () {
    for (final combination in kFourCombinations) {
      testWidgets('in ${combination.name}', (tester) async {
        final api = stub();
        final controller = await pumpStrip(tester, api: api, combination: combination);

        expect(api.sawRequestFor('Top_orders'), isTrue,
            reason: 'the screen never called Top_orders. Recorded: ${api.calls}');

        /// PREMISE, so a red run says which half broke.
        expect(
          controller.topOrderList.map((order) => order.orderSource).toList(),
          <String?>['pos', 'phone', null],
          reason: 'the controller no longer carries `order_source` in strip order, so the card '
              'has nothing to draw. A parsing regression, not a rendering one.',
        );

        final isRtl = combination.direction == TextDirection.rtl;

        expect(find.text(isRtl ? 'نقطة البيع' : 'Point of sale'), findsOneWidget);
        expect(find.text(isRtl ? 'مأخوذ بالهاتف' : 'Taken by phone'), findsOneWidget,
            reason: '`phone` is one of the three sources this client could not name at all until '
                'today, and the symptom was a blank space rather than an error');

        /// The third row drew NONE, which is what `findsOneWidget` above is also asserting: a
        /// `default` arm inventing a fourth category would make these counts two, not one.
        expect(find.text(isRtl ? 'واجهة المتجر' : 'Storefront'), findsNothing);

        /// RENDERED EVIDENCE, and ONLY when a capture run asks for it. `captureScreen` answers
        /// null with no `SS_CAPTURE_DIR`, so an ordinary `flutter test` is byte-for-byte what it
        /// was.
        ///
        /// THE CLAIM HERE IS ABOUT RENDERING, which is why a picture is the right evidence and
        /// not an extra: the chip shares the date's ROW on a 260w card, so whether it fits beside
        /// a long Arabic date is a question no finder can answer. `orders-screen-source-chip.*`
        /// already exists for the LIST card; this is the strip, which is a different card.
        final captured = await captureScreen(
          tester,
          captureName('orders-screen-top-source-chip', combination),
        );

        if (captureDir != null) {
          expect(captured, isNotNull,
              reason: 'a capture run produced no file for ${combination.name}');
        }
      });
    }
  });
}
