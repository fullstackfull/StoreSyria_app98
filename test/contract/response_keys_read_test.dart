import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/customer_model.dart';
import 'package:store_go_app/core/model/customer_orders_model.dart';
import 'package:store_go_app/core/model/order_detail_model.dart';
import 'package:store_go_app/core/model/order_model.dart';

import '../support/source_tree.dart';

/// THE OTHER HALF OF THE CROSS-REPO CONTRACT — the FIELDS on a path, not the path.
/// =================================================================================================
///
/// `endpoint_contract_test.dart` protects the PATHS this app calls: rename one server-side and the
/// manifest check fails. Nothing protects the KEYS ON a path. Drop a field from a response and
/// **every test in both repositories stays green** — this app's tests stub the response, so they
/// keep sending the key, and the server's tests do not know the app reads it. What changes is a
/// merchant's screen, in production, silently.
///
/// THIS IS NOT HYPOTHETICAL AND THE PROOF IS NEXT DOOR. `order_source` reaches this client only
/// because `DashboardController::OrderList` paginates whole `Order` models with no `select()`.
/// Its sibling `Top_orders`, in the same controller, builds its rows with an explicit
/// `select('id', 'product_order_id', 'customer_id', 'order_date', 'final_price',
/// 'payment_status', 'delivered_status')` — which omits the column. So the exact refactor that
/// would blank the order-source chip has already been written once, in the same file, for the
/// neighbouring endpoint. Measured 2026-12-01 on the Laravel dev branch.
///
/// WHAT THIS FILE DOES, and the second half is the one that matters. It publishes the dependency
/// in `client-endpoints.json`, which the server side can diff — and then it PARSES A FIXTURE
/// THROUGH THE REAL MODEL for every declared key, so the declaration cannot become a stale
/// derived record of this repository kept in the other one. That failure mode has bitten this
/// project three times in two days; a published list nothing checks would be the fourth.
///
/// Deleting the reader line from `fromJson` turns the matching case red, which is the point: the
/// published list and the code that reads the keys cannot drift apart.
///
/// WHAT IT DELIBERATELY DOES NOT DO. It does not try to be a census of every key the app parses —
/// `OrderData.fromJson` alone reads thirty-five. It carries the keys whose ABSENCE WOULD BLANK A
/// SHIPPED TILE while leaving the screen looking entirely normal: the order-source chip, the
/// picked/packed fulfilment tile, and the customer money ledger. A missing `user_name` is visible
/// to anybody who opens the screen; a missing `order_source` is not, because the design for an
/// order that carries no source is to draw nothing at all.
void main() {
  final published = jsonDecode(
    File('${packageRoot().path}/test/contract/client-endpoints.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  Map<String, List<String>> declared() => (published['response_keys_read'] as Map)
      .map((k, v) => MapEntry(k as String, List<String>.from(v as List)));

  group('the response keys this client reads are published and really read', () {
    test('the published list is the one this file checks', () {
      final d = declared();

      expect(d.keys.toSet(), <String>{'orderlist', 'vieworder', 'customerlist', 'customer/orders'},
          reason: 'an endpoint was added to or removed from `response_keys_read` without a case '
              'below. Every published key must be parsed through its real model here, or the '
              'list becomes a derived record that nothing checks.');

      expect(
        d.values.fold<int>(0, (a, b) => a + b.length),
        17,
        reason: 'the count is stated so a silent addition cannot pass. It moved 7 -> 17 on '
            '2026-12-05 with `P04-FL-03`, the owner-approved COD collection state on '
            '`vieworder` -- ten keys, each asserted through the real model below.',
      );
    });

    /// `orderlist` — the order-source chip (P02-K8 / G8).
    test('orderlist: order_source survives OrderData.fromJson', () {
      expect(declared()['orderlist'], <String>['order_source']);

      final order = OrderData.fromJson(<String, dynamic>{
        'id': 1,
        'product_order_id': 'SS-1',
        'order_source': 'pos',
      });

      expect(order.orderSource, 'pos',
          reason: 'the app no longer reads `order_source`, so the order-source chip cannot be '
              'drawn and the published dependency is false');
      expect(order.toJson()['order_source'], 'pos');
    });

    /// `vieworder` — the picked/packed fulfilment tile (ORD-008's read limb).
    test('vieworder: the four fulfilment keys survive OrderDetailData.fromJson', () {
      expect(declared()['vieworder'], <String>[
        'fulfilment_stage',
        'fulfilment_stage_label',
        'fulfilment_picked_at',
        'fulfilment_packed_at',
        'cod_collection_state',
        'cod_collection_state_label',
        'cod_collection_recording_available',
        'cod_collection_settles',
        'cod_collection_settlement_pending_reason',
        'cod_collection_amount',
        'cod_collection_collected_at',
        'cod_collector_type',
        'cod_collector_type_label',
        'cod_collector_attribution',
      ]);

      final detail = OrderDetailData.fromJson(<String, dynamic>{
        'id': 1,
        'fulfilment_stage': 'packed',
        'fulfilment_stage_label': 'تم التغليف',
        'fulfilment_picked_at': '2026-11-28 09:15:00',
        'fulfilment_packed_at': '2026-11-29 14:40:00',
      });

      expect(detail.fulfilmentStage, 'packed');
      expect(detail.fulfilmentStageLabel, 'تم التغليف');
      expect(detail.fulfilmentPickedAt, '2026-11-28 09:15:00');
      expect(detail.fulfilmentPackedAt, '2026-11-29 14:40:00');
    });

    /// `vieworder` — the cash-collection tile (`P04-FL-03`, owner-approved 2026-12-05).
    ///
    /// THE SAME HAZARD AS `order_source`, ON A MONEY PATH. The ten keys are added in
    /// `Api\DashboardController::ViewOrder()` and NOT in `Order::order_detail()`, the shared
    /// builder — so a refactor that moved the enrichment, or a `select()` on the order lookup,
    /// would blank the whole tile while leaving an order screen that looks entirely normal. A
    /// merchant would then read "no collection recorded" for a collection they recorded.
    test('vieworder: the ten cash-collection keys survive OrderDetailData.fromJson', () {
      final detail = OrderDetailData.fromJson(<String, dynamic>{
        'id': 1,
        'currency_symbol': '\u0024',
        'cod_collection_state': 'pending_confirmation',
        'cod_collection_state_label': 'مسجَّل، بانتظار التأكيد',
        'cod_collection_recording_available': true,
        'cod_collection_settles': false,
        'cod_collection_settlement_pending_reason':
            'a courier collection must be confirmed by that courier, and this event was '
                'entered by somebody else',
        'cod_collection_amount': '250.00',
        'cod_collection_collected_at': '2026-12-01 09:00:00',
        'cod_collector_type': 'courier',
        'cod_collector_type_label': 'The delivery driver',
        'cod_collector_attribution': 'reported',
      });

      final cod = detail.codCollection;

      expect(cod, isNotNull,
          reason: 'the app no longer parses the cash-collection block, so the tile cannot be '
              'drawn and the published dependency is false');
      expect(cod!.state, 'pending_confirmation');
      expect(cod.stateLabel, 'مسجَّل، بانتظار التأكيد');
      expect(cod.recordingAvailable, isTrue);
      expect(cod.settles, isFalse);
      expect(cod.settlementPendingReason, contains('confirmed by that courier'));
      expect(cod.amount, '250.00');
      expect(cod.collectedAt, '2026-12-01 09:00:00');
      expect(cod.collectorType, 'courier');
      expect(cod.collectorTypeLabel, 'The delivery driver');
      expect(cod.collectorAttribution, 'reported');

      /// AND THE ROUND TRIP, because `toJson` is what
      /// `response_shape_resilience_test.dart` compares and a spread that dropped a key would
      /// otherwise be invisible.
      final round = detail.toJson();
      for (final key in declared()['vieworder']!.where((k) => k.startsWith('cod_'))) {
        expect(round.containsKey(key), isTrue, reason: '`toJson` dropped $key');
      }
    });

    /// `customerlist` and `customer/orders` — the money ledger (P05-08). Both branches of
    /// `customerLedgerPayload()` send eight keys; the app reads the object, so `ledger` is the
    /// published dependency and the eight are asserted through it.
    test('the ledger object survives both customer models', () {
      expect(declared()['customerlist'], <String>['ledger']);
      expect(declared()['customer/orders'], <String>['ledger']);

      final ledger = <String, dynamic>{
        'available': true,
        'payments_collected': '300.00 USD',
        'net_retained': '250.00 USD',
        'period': 'all time',
        'attribution': 'billing_email',
        'payments_collected_note': 'Money received.',
        'net_retained_note': 'Kept after refunds.',
        'order_value_note': 'Order value before refunds.',
      };

      final fromList = CustomerData.fromJson(<String, dynamic>{'id': 4, 'ledger': ledger});
      final fromProfile = CustomerProfile.fromJson(<String, dynamic>{'id': 4, 'ledger': ledger});

      for (final entry in <String, dynamic>{
        'customerlist': fromList.ledger,
        'customer/orders': fromProfile.ledger,
      }.entries) {
        final l = entry.value;

        expect(l.available, isTrue, reason: '${entry.key} dropped the ledger');
        expect(l.paymentsCollected, '300.00 USD', reason: '${entry.key} dropped payments_collected');
        expect(l.netRetained, '250.00 USD');
        expect(l.period, 'all time');
        expect(l.explainsZeroOrders, isTrue);
        expect(l.paymentsCollectedNote, 'Money received.');
        expect(l.netRetainedNote, 'Kept after refunds.');
        expect(l.orderValueNote, 'Order value before refunds.');
      }
    });

    /// THE TEETH. Every case above would still pass if the model ignored the key and something
    /// else happened to supply the value, so each reader is checked against a response that does
    /// NOT carry it: the field must come back null rather than a default. This is what makes the
    /// assertions above about the KEY rather than about the model having a field at all.
    test('each key really is the source, so a default cannot stand in for it', () {
      expect(OrderData.fromJson(<String, dynamic>{'id': 1}).orderSource, isNull);

      final bare = OrderDetailData.fromJson(<String, dynamic>{'id': 1});
      expect(bare.fulfilmentStage, isNull);
      expect(bare.fulfilmentStageLabel, isNull);
      expect(bare.fulfilmentPickedAt, isNull);
      expect(bare.fulfilmentPackedAt, isNull);

      // An absent ledger is WITHHELD, never zero -- P05-08 rule 1, asserted here too because
      // this is the file a server-side reader will open to see what the app expects.
      expect(CustomerData.fromJson(<String, dynamic>{'id': 4}).ledger.available, isFalse);
      expect(CustomerData.fromJson(<String, dynamic>{'id': 4}).ledger.paymentsCollected, isNull);
      expect(CustomerProfile.fromJson(<String, dynamic>{'id': 4}).ledger.available, isFalse);
    });
  });
}
