import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/view/screen/order_screen/order_detail_screen.dart';

import '../support/golden_harness.dart';
import '../support/nested_fixtures.dart';
import '../support/screen_harness.dart';

/// `INV-008` — THE MERCHANT CAN NOW SEE WHAT THEIR CUSTOMER SEES.
/// =================================================================================================
///
/// `App\Support\Orders\ShopperShipments` has published seven `customer_shipment*` keys on the same
/// `vieworder` payload since it landed, and MEASURED on the integration head before this slice the
/// string `customer_shipment` occurred ZERO times in this repository. No key was missing and nothing
/// had to be fetched: the figure the customer can see was on the device and no surface showed it.
///
/// ── WHY IT IS NOT THE TILE ABOVE IT ──────────────────────────────────────────────────────────────
///
/// The server computes the two counts over DIFFERENT SETS OF PARCELS and says so in its own header:
/// the merchant's over the states that COMMIT units (`draft` + `dispatched` + `delivered`), the
/// shopper's over the states that have DEPARTED. So a merchant who has packed one of three units
/// reads *partially shipped* on their own card while their customer's page still says nothing has
/// shipped — and both are correct. `the two sections report the same order differently` drives
/// exactly that order, which is the one a merchant gets a phone call about.
///
/// ── THE GATE IS THE PARCEL LIST, NEVER THE REMAINDER ─────────────────────────────────────────────
///
/// `ShopperShipments::payloadFor()` states the trap: *"`customer_shipment_remaining` IS NOT ZERO ON
/// AN ORDER NOBODY HAS PACKED, and a client must branch on the EMPTINESS rather than on the
/// remainder."* `the section is absent on an order whose customer has nothing to see` holds the
/// seam with the remainder at THREE, so a section keyed on the remainder could not pass it.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  // `resetScreenHarness` ALONE. A `Get.delete<OrderController>(force: true)` runs `onClose`, which
  // disposes `TextEditingController`s the harness reset has already taken down -- the failure
  // `order_line_shipment_standing_test` records.
  tearDown(resetScreenHarness);

  /// The seven MERCHANT keys, so the tile above exists and the two can be compared. One dispatched
  /// parcel and one DRAFT: the draft is what makes the two counts differ.
  Map<String, dynamic> merchantBlock() => <String, dynamic>{
        'shipment_fulfilment': 'partially_shipped',
        'shipment_fulfilment_label': 'مشحونة جزئياً',
        'shipment_remaining': 1,
        'shipment_reconciliation': 'agrees',
        'shipment_reconciliation_label': 'The order status and the recorded shipments agree.',
        'shipments': <Map<String, dynamic>>[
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
            'notes': 'Left with the front desk',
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
          <String, dynamic>{
            'id': 8,
            'reference': 'SH-1042-2',
            'carrier': null,
            'tracking_number': null,
            'state': 'draft',
            'state_label': 'مسودة',
            'warehouse_id': 0,
            'dispatched_at': null,
            'delivered_at': null,
            'cancelled_at': null,
            'notes': null,
            'created_at': '2026-12-05 10:00:00',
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
        'shipment_lines': <Map<String, dynamic>>[
          <String, dynamic>{
            'line_key': '0',
            'product_id': 41,
            'variant_id': 0,
            'name': 'Aleppo Laurel Soap, 6 bars',
            'ordered': 3,
            'withdrawn': 0,
            'shipped': 2,
            'remaining': 1,
          },
        ],
      };

  /// The seven SHOPPER keys for the same order. ONE visible parcel — the draft is invisible by the
  /// server's own rule — and the labels are ARABIC even in the English cases, because the admin API
  /// resolves them from `users.language` and never from this phone.
  Map<String, dynamic> shopperBlock() => <String, dynamic>{
        'customer_shipments': <Map<String, dynamic>>[
          <String, dynamic>{
            'reference': 'SH-1042-1',
            'carrier': 'Al-Furat Express',
            'tracking_number': 'AF-99881',
            'state': 'dispatched',
            'state_label': 'تمّ الإرسال',
            'cancelled_in_flight': false,
            'dispatched_at': '2026-12-05 09:10:00',
            'delivered_at': null,
            'cancelled_at': null,
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'line_key': '0',
                'product_id': 41,
                'variant_id': 0,
                'quantity': 1,
              },
            ],
          },
        ],
        'customer_shipment_count': 1,
        'customer_shipment_fulfilment': 'partially_shipped',
        'customer_shipment_fulfilment_label': 'مشحونة جزئياً',
        'customer_shipment_shipped': 1,
        'customer_shipment_remaining': 2,
        'customer_shipment_lines': <Map<String, dynamic>>[
          <String, dynamic>{
            'line_key': '0',
            'name': 'Aleppo Laurel Soap, 6 bars',
            'ordered': 3,
            'shippable': 3,
            'shipped': 1,
            'remaining': 2,
          },
        ],
      };

  /// `ShopperShipments::NOTHING` through `payloadFor()`: nothing packed, or no migrations. **The
  /// remainder is THREE**, which is what makes this the seam rather than a blank payload.
  Map<String, dynamic> nothingTheCustomerSees() => <String, dynamic>{
        'customer_shipments': <dynamic>[],
        'customer_shipment_count': 0,
        'customer_shipment_fulfilment': 'unshipped',
        'customer_shipment_fulfilment_label': '',
        'customer_shipment_shipped': 0,
        'customer_shipment_remaining': 3,
        'customer_shipment_lines': <Map<String, dynamic>>[
          <String, dynamic>{
            'line_key': '0',
            'name': 'Aleppo Laurel Soap, 6 bars',
            'ordered': 3,
            'shippable': 3,
            'shipped': 0,
            'remaining': 3,
          },
        ],
      };

  Map<String, dynamic> response(List<Map<String, dynamic>> blocks) {
    final payload = orderDetailResponse();
    final data = payload['data'] as Map<String, dynamic>;
    for (final Map<String, dynamic> block in blocks) {
      data.addAll(block);
    }
    return payload;
  }

  ApiStub stub(List<Map<String, dynamic>> blocks) =>
      ApiStub()..on('/vieworder', response(blocks));

  /// The controller goes in through `register:` — `OrderController.onInit` reaches
  /// `StoreChangeService.instance`, so a `Get.put` outside the harness throws before the screen
  /// exists.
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

  String textOf(WidgetTester tester, String key) =>
      (tester.widget(find.byKey(Key(key))) as Text).data ?? '';

  group('the customer view of a part-shipped order', () {
    for (final combination in kFourCombinations) {
      testWidgets('in ${combination.name}', (tester) async {
        await openOrder(tester, stub(<Map<String, dynamic>>[merchantBlock(), shopperBlock()]),
            combination);

        expect(find.byKey(const Key('customer-shipment-view')), findsOneWidget,
            reason: 'the section the customer-facing payload feeds is not on the screen in '
                '${combination.name}');

        // ONE PARCEL, NOT TWO. The draft is invisible to the shopper by the server's rule, and the
        // merchant tile above shows both -- so a section that rendered the merchant's list would
        // pass a "is it there" check and fail here.
        expect(find.byKey(const Key('customer-shipment-parcel-0')), findsOneWidget);
        expect(find.byKey(const Key('customer-shipment-parcel-1')), findsNothing);

        // THE LABELS ARE THE PHONE'S LANGUAGE AND NOT THE SERVER'S. Both `*_label` keys in the
        // fixture are Arabic; the English cases must not print them.
        final bool arabic = combination.direction == TextDirection.rtl;

        expect(
          textOf(tester, 'customer-shipment-fulfilment'),
          arabic ? 'مشحونة جزئياً' : 'Partially shipped',
        );
        expect(
          textOf(tester, 'customer-shipment-state-0'),
          arabic ? 'تمّ الإرسال' : 'Dispatched',
        );

        // WHY THE TWO SECTIONS DISAGREE, printed — and PLURALISED, which in Arabic is a
        // correctness question rather than a copy preference: `plural.dart` exists because a
        // counted noun there has six forms and this fixture has exactly ONE draft, the form whose
        // numeral Arabic does not write at all.
        expect(
          textOf(tester, 'customer-shipment-drafts'),
          arabic
              ? 'طرد واحد مُعبَّأ ولم يُسلَّم بعد، لذلك لا يراه عميلك'
              : '1 parcel is packed and not handed over yet, so your customer cannot see it',
        );

        expect(
          Theme.of(tester.element(find.byType(OrderDetailScreen))).brightness,
          combination.dark ? Brightness.dark : Brightness.light,
        );

        // Scroll only for the evidence, after every assertion.
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
        await pumpFrames(tester, frames: 8);

        await captureScreen(
          tester,
          captureName('customer-shipment-view', combination),
        );
      });
    }

    testWidgets('the two sections report the same order differently', (tester) async {
      await openOrder(tester, stub(<Map<String, dynamic>>[merchantBlock(), shopperBlock()]),
          kFourCombinations.first);

      // The merchant has one unit left to ship; the customer has two still to come, because one of
      // the three is in a box that has not left. NEITHER FIGURE IS COMPUTED HERE -- both are the
      // server's, and the point of the case is that the screen shows both without reconciling them.
      expect(textOf(tester, 'shipment-remaining'), contains('1'));
      expect(find.text('1 / 3'), findsOneWidget);
    });

    testWidgets('the section is absent on an order whose customer has nothing to see',
        (tester) async {
      await openOrder(
        tester,
        stub(<Map<String, dynamic>>[nothingTheCustomerSees()]),
        kFourCombinations.first,
      );

      // THE SEAM. `customer_shipment_remaining` is 3 in this payload, so a section gated on the
      // remainder would be drawn here -- on every order nobody has packed, which is most of them.
      expect(find.byKey(const Key('customer-shipment-view')), findsNothing);
    });

    testWidgets('a server with no shipment migrations draws no section at all', (tester) async {
      await openOrder(tester, stub(<Map<String, dynamic>>[]), kFourCombinations.first);

      expect(find.byKey(const Key('customer-shipment-view')), findsNothing);
    });

    /// TWO DRAFTS, WHICH ARABIC SPELLS WITH A FORM ENGLISH DOES NOT HAVE. `pluralCategory`
    /// returns `two` for exactly 2 in Arabic (العدد والمعدود: المثنى) and `other` in English, so a
    /// sentence built as `'$n ' + plural` would read `2 طردان` here — the numeral written twice.
    testWidgets('two packed parcels take the Arabic dual', (tester) async {
      final Map<String, dynamic> block = merchantBlock();
      final List<Map<String, dynamic>> parcels =
          (block['shipments'] as List<Map<String, dynamic>>);
      parcels.add(<String, dynamic>{
        ...parcels[1],
        'id': 9,
        'reference': 'SH-1042-3',
      });

      await openOrder(
        tester,
        stub(<Map<String, dynamic>>[block, shopperBlock()]),
        kFourCombinations.firstWhere((GoldenCombination c) => c.direction == TextDirection.rtl),
      );

      expect(
        textOf(tester, 'customer-shipment-drafts'),
        'طردان مُعبَّآن ولم يُسلَّما بعد، لذلك لا يراهما عميلك',
      );
    });

    testWidgets('a parcel cancelled after it had departed keeps its own sentence', (tester) async {
      final Map<String, dynamic> block = shopperBlock();
      (block['customer_shipments'] as List<Map<String, dynamic>>)[0]
        ..['state'] = 'cancelled'
        ..['state_label'] = 'أُلغيت'
        ..['cancelled_in_flight'] = true
        ..['cancelled_at'] = '2026-12-06 11:00:00';

      await openOrder(tester, stub(<Map<String, dynamic>>[merchantBlock(), block]),
          kFourCombinations.first);

      expect(find.byKey(const Key('customer-shipment-cancelled-0')), findsOneWidget,
          reason: 'the customer has already seen this tracking number, so the row has to say that '
              'it is not coming rather than disappear');
    });
  });
}
