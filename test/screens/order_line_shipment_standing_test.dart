import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/view/screen/order_screen/order_detail_screen.dart';

import '../support/golden_harness.dart';
import '../support/nested_fixtures.dart';
import '../support/screen_harness.dart';

/// `INV-008` — THE ORDER DETAIL NOW SAYS WHICH PRODUCTS HAVE GONE.
/// =================================================================================================
///
/// `shipment_lines` has been on `vieworder` since INV-008 landed and this app has parsed every field
/// of it since the same day. **It was read in exactly one place** — `order_shipment_bottom_sheet`,
/// filtered to `remaining > 0`, i.e. only to decide what a NEW parcel may take. So a merchant
/// opening a part-shipped order was told at the order level that two units were left and nothing at
/// all about which products they belonged to. No key was missing; nothing was fetched twice. The
/// answer was already on the device and no surface showed it.
///
/// ── WHAT THESE CASES HOLD THAT THE MODEL CASES CANNOT ────────────────────────────────────────────
///
/// `test/models/shipment_line_standing_test.dart` owns the arithmetic and the four standings. What
/// only a driven screen can show is the JOIN: that row *n* of the product card is handed line *n*'s
/// standing and not some other line's. That is the failure this file exists for — a caption that is
/// present, correctly worded, correctly translated, and attached to the wrong product.
///
/// ── THE SEAM, WHICH IS THE COMMONEST ORDER IN THE SYSTEM ─────────────────────────────────────────
///
/// With no shipment keys on the response, and with a readable record that has no parcel and nothing
/// withdrawn, the card renders exactly as it did before — no caption, no extra spacing. Both are
/// driven here, because "nothing renders" is the state almost every order is in.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  // `resetScreenHarness` ALONE, and the controller is deliberately NOT force-deleted. A
  // `Get.delete<OrderController>(force: true)` runs `onClose`, which disposes the controller's
  // `TextEditingController`s -- and the harness reset has already taken them down, so every case
  // failed with "A TextEditingController was used after being disposed" from inside the tearDown
  // rather than from anything under test. `order_shipment_workflow_test` registers the same
  // controller and resets exactly this way.
  tearDown(resetScreenHarness);

  /// Two product lines with DIFFERENT product ids, which the shared fixture cannot give (it
  /// hard-codes 41 on both) and which the fail-closed case needs.
  ///
  /// Built here rather than by widening `nested_fixtures.dart`, which is the judgement
  /// `order_shipment_workflow_test.dart` already recorded for the shipment block: that file is read
  /// by more than twenty others and several lanes are editing this repository at once.
  /// Two product lines with DIFFERENT product ids.
  ///
  /// `orderProductLine` hard-codes 41 on every line, and the fail-closed case needs two ids — so
  /// each line is the SHARED fixture's own map with `product_id` overwritten, rather than a
  /// hand-built one. The first draft did hand-build them and `getOrderDetailData` answered
  /// *"type 'int' is not a subtype of type 'String?'"*: several of those keys are strings on the
  /// wire and the model casts them, so a plausible-looking literal map is a different shape from
  /// the server's. Overwriting one key cannot drift from the real shape; copying ten can.
  ///
  /// Not widened in `nested_fixtures.dart` for the reason `order_shipment_workflow_test` records
  /// about the shipment block: that file is read by more than twenty others.
  List<Map<String, dynamic>> products() => <Map<String, dynamic>>[
        <String, dynamic>{...orderProductLine(qty: 3), 'product_id': 41},
        <String, dynamic>{
          ...orderProductLine(name: 'Damask Rose Water, 250ml', qty: 1, price: '12,000'),
          'product_id': 55,
        },
      ];

  Map<String, dynamic> shipmentLine({
    required String lineKey,
    required int productId,
    required int ordered,
    required int shipped,
    required int remaining,
    int withdrawn = 0,
    String name = 'line',
  }) =>
      <String, dynamic>{
        'line_key': lineKey,
        'product_id': productId,
        'variant_id': 0,
        'name': name,
        'ordered': ordered,
        'withdrawn': withdrawn,
        'shipped': shipped,
        'remaining': remaining,
      };

  /// The seven keys `ShipmentPayload::forOrder()` merges into `vieworder`, in the server's shapes.
  /// `shipment_fulfilment_label` is ARABIC even in the English cases because that is what the real
  /// API sends — it never runs `SetLocate` — and the screen translates the stable key instead.
  Map<String, dynamic> shipmentBlock({
    required List<Map<String, dynamic>> lines,
    List<Map<String, dynamic>>? parcels,
    String fulfilment = 'partially_shipped',
    int remaining = 2,
  }) =>
      <String, dynamic>{
        'shipment_fulfilment': fulfilment,
        'shipment_fulfilment_label': 'مشحونة جزئياً',
        'shipment_remaining': remaining,
        'shipment_reconciliation': 'agrees',
        'shipment_reconciliation_label': 'The order status and the recorded shipments agree.',
        'shipments': parcels ??
            <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 7,
                'reference': 'SH-1042-1',
                'carrier': 'Al-Furat Express',
                'tracking_number': 'AF-99881',
                'state': 'dispatched',
                'state_label': 'تمّ الإرسال',
                'warehouse_id': 0,
                'dispatched_at': '2026-12-05 09:10:00',
                'delivered_at': null,
                'cancelled_at': null,
                'notes': null,
                'created_at': '2026-12-05 09:00:00',
                'lines': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'line_key': '0',
                    'product_id': 41,
                    'variant_id': 0,
                    'quantity': 1,
                  },
                ],
              },
            ],
        'shipment_lines': lines,
      };

  Map<String, dynamic> response({Map<String, dynamic>? block}) {
    final payload = orderDetailResponse(products: products());
    final data = payload['data'] as Map<String, dynamic>;
    if (block != null) data.addAll(block);
    return payload;
  }

  ApiStub stub({Map<String, dynamic>? block}) =>
      ApiStub()..on('/vieworder', response(block: block));

  /// THE CONTROLLER GOES IN THROUGH `register:`, NOT BEFORE THE PUMP.
  ///
  /// `OrderController.onInit` reaches `StoreChangeService.instance`, so a `Get.put` outside the
  /// harness throws *"StoreChangeService not found"* before the screen exists — which is how all
  /// eight cases first failed. `pumpScreen`'s `register` callback runs inside the harness's own
  /// registrations, and `order_shipment_workflow_test` drives this same screen exactly this way.
  Future<OrderController> openOrder(
    WidgetTester tester,
    ApiStub api,
    GoldenCombination c,
  ) async {
    late OrderController orders;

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

    return orders;
  }

  /// Every standing caption on the card, in row order, so a case can assert the JOIN rather than
  /// the presence of a string somewhere on the screen.
  List<String> standings(WidgetTester tester) {
    final List<String> out = <String>[];
    for (int row = 1; row <= 8; row++) {
      final finder = find.byKey(Key('shipment-line-standing-${row - 1}'));
      if (finder.evaluate().isEmpty) continue;
      out.add((tester.widget(finder) as Text).data ?? '');
    }
    return out;
  }

  group('a part-shipped order names each line', () {
    for (final combination in kFourCombinations) {
      testWidgets('in ${combination.name}', (tester) async {
        final api = stub(
          block: shipmentBlock(
            lines: <Map<String, dynamic>>[
              shipmentLine(
                lineKey: '0',
                productId: 41,
                ordered: 3,
                shipped: 1,
                remaining: 2,
                name: 'Aleppo Laurel Soap, 6 bars',
              ),
              shipmentLine(
                lineKey: '1',
                productId: 55,
                ordered: 1,
                shipped: 1,
                remaining: 0,
                name: 'Damask Rose Water, 250ml',
              ),
            ],
          ),
        );

        await openOrder(tester, api, combination);

        // NO SCROLLING TO FIND THEM. The product rows come from a `ListView.separated` with
        // `shrinkWrap: true` and `NeverScrollableScrollPhysics` inside the page's own scroll view,
        // so every row is BUILT whether or not it is on screen and a key finder reaches it. An
        // earlier draft called `scrollUntilVisible`, which threw `Bad state: No element` from
        // inside `dragUntilVisible` — a harness failure that reads nothing like "the caption is
        // missing", which is the wrong failure for this file to produce.
        final bool arabic = combination.direction == TextDirection.rtl;

        // THE JOIN, IN ORDER. Row one is part-shipped and row two is complete, and the two
        // sentences are different, so a swap cannot pass.
        expect(
          standings(tester),
          arabic
              ? <String>['شُحنت 1 من 3', 'شُحنت 1 بالكامل']
              : <String>['1 of 3 shipped', 'All 1 shipped'],
        );

        expect(
          Theme.of(tester.element(find.byType(OrderDetailScreen))).brightness,
          combination.dark ? Brightness.dark : Brightness.light,
        );

        // SCROLL ONLY FOR THE EVIDENCE, and after every assertion has been made. The captions are
        // findable without it, but a PNG of the top of the page is not evidence of a caption lower
        // down -- so the capture is taken with the product card in view. The drag cannot change
        // what was already asserted above it.
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
        await pumpFrames(tester, frames: 8);

        await captureScreen(
          tester,
          captureName('order-line-shipment-standing', combination),
        );
      });
    }

    /// WITHDRAWN UNITS LEAVE THE DENOMINATOR, driven on the screen because that is where a merchant
    /// would read "1 of 3" and go looking for two units nobody owes.
    testWidgets('a returned unit is not outstanding work', (tester) async {
      final api = stub(
        block: shipmentBlock(
          remaining: 1,
          lines: <Map<String, dynamic>>[
            shipmentLine(
              lineKey: '0',
              productId: 41,
              ordered: 3,
              withdrawn: 1,
              shipped: 1,
              remaining: 1,
            ),
            shipmentLine(
              lineKey: '1',
              productId: 55,
              ordered: 1,
              withdrawn: 1,
              shipped: 0,
              remaining: 0,
            ),
          ],
        ),
      );

      await openOrder(tester, api, kFourCombinations.first);

      expect(standings(tester), <String>['1 of 2 shipped', 'All 1 withdrawn']);
    });
  });

  group('when the card must look untouched', () {
    testWidgets('an order whose response carries no shipment keys at all', (tester) async {
      await openOrder(tester, stub(), kFourCombinations.first);

      expect(standings(tester), isEmpty);

      // AND THE PRODUCTS STILL RENDER, which is the half that makes the emptiness meaningful
      // rather than a screen that failed to build.
      expect(find.text('Aleppo Laurel Soap, 6 bars'), findsOneWidget);
      expect(find.text('Damask Rose Water, 250ml'), findsOneWidget);
    });

    testWidgets('a readable record with no parcel and nothing withdrawn', (tester) async {
      final api = stub(
        block: shipmentBlock(
          fulfilment: 'unshipped',
          remaining: 4,
          parcels: <Map<String, dynamic>>[],
          lines: <Map<String, dynamic>>[
            shipmentLine(lineKey: '0', productId: 41, ordered: 3, shipped: 0, remaining: 3),
            shipmentLine(lineKey: '1', productId: 55, ordered: 1, shipped: 0, remaining: 1),
          ],
        ),
      );

      await openOrder(tester, api, kFourCombinations.first);

      expect(standings(tester), isEmpty,
          reason: 'every line of every unshipped order would otherwise carry an identical '
              'caption saying what the order-level tile says once');
      expect(find.text('Aleppo Laurel Soap, 6 bars'), findsOneWidget);
    });

    /// FAIL CLOSED. The shipment lines are keyed by position and their product ids belong to the
    /// OTHER rows, so the two lists are not aligned and nothing may be attributed. A caption here
    /// would tell a merchant that a product has shipped when a different one has.
    testWidgets('a positional match whose products disagree says nothing', (tester) async {
      final api = stub(
        block: shipmentBlock(
          lines: <Map<String, dynamic>>[
            shipmentLine(lineKey: '0', productId: 55, ordered: 3, shipped: 1, remaining: 2),
            shipmentLine(lineKey: '1', productId: 41, ordered: 1, shipped: 1, remaining: 0),
          ],
        ),
      );

      await openOrder(tester, api, kFourCombinations.first);

      expect(standings(tester), isEmpty,
          reason: 'attributing shipped units to the wrong product is how a merchant ships twice');
      expect(find.text('Aleppo Laurel Soap, 6 bars'), findsOneWidget);
    });
  });
}
