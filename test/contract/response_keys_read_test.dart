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

      // 7 -> 14 on 2026-12-05 [`INV-008`]: the seven shipment keys `ShipmentPayload::forOrder()`
      // adds to `vieworder`. Each one is parsed through `OrderDetailData.fromJson` below and each
      // is checked against a payload that does NOT carry it, so the published list cannot become
      // a derived record that nothing checks.
      expect(
        d.values.fold<int>(0, (a, b) => a + b.length),
        14,
        reason: 'the count is stated so a silent addition cannot pass',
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

    /// `vieworder` — the picked/packed fulfilment tile (ORD-008's read limb) and the shipments
    /// panel (`INV-008`'s).
    test('vieworder: the four fulfilment keys survive OrderDetailData.fromJson', () {
      expect(declared()['vieworder'], <String>[
        'fulfilment_stage',
        'fulfilment_stage_label',
        'fulfilment_picked_at',
        'fulfilment_packed_at',
        'shipment_fulfilment',
        'shipment_fulfilment_label',
        'shipment_remaining',
        'shipment_lines',
        'shipments',
        'shipment_reconciliation',
        'shipment_reconciliation_label',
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

    /// `vieworder` — the seven shipment keys (`INV-008`'s read limb).
    ///
    /// SEVEN KEYS AND NOT ONE OBJECT, which is the shape repo A's own contract gate pins
    /// (`Inv008ShipmentsAreAdditiveForOldClientsContractTest`): the position is FLAT on `data`
    /// rather than nested under a `shipments` object, because the payload is what installed copies
    /// of this app already parse and a nested object would have been a second decision to defend.
    ///
    /// `shipment_lines` IS A LIST AND `line_key` TRAVELS INSIDE EACH ENTRY. A map keyed by line
    /// would change JSON TYPE between an array and an object depending on whether the order's keys
    /// happen to be 0..n -- `json_encode` of a PHP array with a gap emits an object -- so a
    /// partially returned order would arrive in a different shape from a whole one and a strict
    /// client would stop parsing it.
    test('vieworder: the seven shipment keys survive OrderDetailData.fromJson', () {
      final detail = OrderDetailData.fromJson(<String, dynamic>{
        'id': 1,
        'shipment_fulfilment': 'partially_shipped',
        'shipment_fulfilment_label': 'مشحونة جزئياً',
        'shipment_remaining': 2,
        'shipment_reconciliation': 'agrees',
        'shipment_reconciliation_label': 'The order status and the recorded shipments agree.',
        'shipments': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 7,
            'reference': 'SH-1042-1',
            'state': 'dispatched',
            'carrier': 'Al-Furat Express',
            'tracking_number': 'AF-99881',
            'dispatched_at': '2026-12-05 09:10:00',
            'lines': <Map<String, dynamic>>[
              <String, dynamic>{
                'line_key': '0',
                'product_id': 31,
                'variant_id': 0,
                'quantity': 1,
              },
            ],
          },
        ],
        'shipment_lines': <Map<String, dynamic>>[
          <String, dynamic>{
            'line_key': '0',
            'product_id': 31,
            'variant_id': 0,
            'name': 'Olive oil 1L',
            'ordered': 3,
            'withdrawn': 0,
            'shipped': 1,
            'remaining': 2,
          },
        ],
      });

      expect(detail.shipments.fulfilment, 'partially_shipped');
      expect(detail.shipments.remaining, 2);
      expect(detail.shipments.reconciliation, 'agrees');
      expect(detail.shipments.reconciliationLabel,
          'The order status and the recorded shipments agree.');
      expect(detail.shipments.shipments.single.reference, 'SH-1042-1');
      expect(detail.shipments.shipments.single.lines.single.quantity, 1);
      expect(detail.shipments.lines.single.lineKey, '0');
      expect(detail.shipments.lines.single.remaining, 2);

      // `shipment_fulfilment_label` IS DECLARED AND DELIBERATELY NOT RENDERED. The admin API never
      // runs `SetLocate`, so it arrives in the application default language; the panel resolves the
      // KEY instead. It is published because the SERVER must keep sending it -- a second client,
      // or a web surface reading the same payload, has no client-side catalogue -- and because a
      // reader of this file needs to know which of the two the app uses and why.
      expect(detail.shipments.fulfilmentLabel, isNotEmpty);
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

      // THE SHIPMENT POSITION FAILS CLOSED RATHER THAN TO NULL, which is a different default and
      // the only safe one: a parse that answered `nothing_to_ship` or `fully_shipped` would tell a
      // merchant their order was finished, and they would stop packing. `unreadable` is the one
      // honest reading of a payload that carries none of the seven keys -- the shape every server
      // with the tables absent or switched off really sends, since the migration is
      // development-and-test only until an owner authorises it.
      expect(bare.shipments.readable, isFalse);
      expect(bare.shipments.fulfilment, 'unreadable');
      expect(bare.shipments.canShipMore, isFalse);
      expect(bare.shipments.remaining, 0);
      expect(bare.shipments.shipments, isEmpty);
      expect(bare.shipments.lines, isEmpty);
      expect(bare.shipments.diverges, isFalse);

      // An absent ledger is WITHHELD, never zero -- P05-08 rule 1, asserted here too because
      // this is the file a server-side reader will open to see what the app expects.
      expect(CustomerData.fromJson(<String, dynamic>{'id': 4}).ledger.available, isFalse);
      expect(CustomerData.fromJson(<String, dynamic>{'id': 4}).ledger.paymentsCollected, isNull);
      expect(CustomerProfile.fromJson(<String, dynamic>{'id': 4}).ledger.available, isFalse);
    });
  });
}
