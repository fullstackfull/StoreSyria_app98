import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/customer_model.dart';
import 'package:store_go_app/core/model/dashboard_model.dart';
import 'package:store_go_app/core/model/customer_orders_model.dart';
import 'package:store_go_app/core/model/order_bundle_line.dart';
import 'package:store_go_app/core/model/order_customisation_line.dart';
import 'package:store_go_app/core/model/my_plan_model.dart';
import 'package:store_go_app/core/model/order_detail_model.dart';
import 'package:store_go_app/core/model/notification_read_state.dart';
import 'package:store_go_app/core/model/product_model.dart';
import 'package:store_go_app/core/model/product_taxonomy.dart';
import 'package:store_go_app/core/model/top_order_model.dart';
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

      expect(
          d.keys.toSet(),
          <String>{
            'orderlist',
            'vieworder',
            'customerlist',
            'Top_orders',
            'customer/orders',
            'notification',
            'viewproduct',
            'productbrandlist',
            'productlabellist',
            'indexAllPlan',
            'dashboard',
          },
          reason: 'an endpoint was added to or removed from `response_keys_read` without a case '
              'below. Every published key must be parsed through its real model here, or the '
              'list becomes a derived record that nothing checks.');

      // 7 -> 14 on 2026-12-05 [`INV-008`]: the seven shipment keys `ShipmentPayload::forOrder()`
      // adds to `vieworder`. Each one is parsed through `OrderDetailData.fromJson` below and each
      // is checked against a payload that does NOT carry it, so the published list cannot become
      // a derived record that nothing checks.
      expect(
        d.values.fold<int>(0, (a, b) => a + b.length),
        // 7 -> 29 on 2026-12-05, and the arithmetic is the whole reason this note exists. THREE
        // lanes raised this same declaration on the same day from the same base of 7: `P04-FL-03`
        // added the ten owner-approved `cod_*` keys on `vieworder` and declared 17, `P04-RET-02`
        // (owner Decision 10) added the five `return_window_*` keys the merchant's return-window
        // tile reads and declared 12, and `INV-008` (Decision 8) added the seven `shipment_*` keys
        // and declared 14. NO FIGURE IS WRONG ON ITS OWN BRANCH AND NONE IS RIGHT HERE.
        //
        // Resolved by the integrator as 7 + 10 + 5 + 7 = 29 and then CHECKED against the merged
        // `client-endpoints.json` by RUNNING this case, rather than trusted as a sum -- which is
        // the only thing that distinguishes this from the kind of arithmetic that has twice given
        // a wrong answer in the sibling repository's Blade census, and once here: a first pass at
        // this very note summed three lane deltas that disagreed with the measurement.
        //
        // The figure is a DECLARATION that moves with the declaration beside it, not a
        // measurement of the tree: adding a key without adding a case below is what it refuses.
        // 29 -> 30 on 2026-12-06 [`P02-K12`]: `unread_count` on `notification`. The absence
        // rule is the reason it belongs in THIS file rather than only in the endpoint
        // manifest: the key is additive, so a server that has not been widened sends no
        // `unread_count` at all, and a reader that treated that absence as 0 would clear
        // the merchant's badge on every refresh.
        // 30 -> 33 on 2026-12-06 [`P02-K8`, G8's detail limb and G9]. `order_source` on
        // `vieworder` and on `customer/orders` -- ONE key on the server, because both
        // responses are built from `Order::order_detail()`, and two entries here because
        // this block is keyed by the path a reader diffs -- plus `author_name` on each
        // `notes` row of `vieworder`. All three are additive and NONE is sent yet, which
        // is exactly why they are published: a reader on the server side needs the list
        // of fields this client is built to render, not only the ones it already gets.
        // 33 -> 34 on 2026-12-06 [`J62`/`PRD-005` (ii)]. `bundle` on each `vieworder`
        // product line: the stored document the checkout wrote, which
        // `Order::order_detail()` had been DROPPING through its own rebuild -- both of that
        // method's branches replace the line with a fixed key list, so both web order
        // screens printed nothing for every bundle ever bought. The key is conditional on
        // the server side, set only when the line has one, so it is absent on every order
        // written before the feature and this client renders those lines unchanged.
        // 34 -> 35 on 2026-12-06 [`P02-K8` G8, third surface]. `order_source` on each
        // `Top_orders` row. The server carries it there as well, and `TopOrderItem.fromJson`
        // listed ten keys without it -- so the compact card drew nothing while the LIST CARD
        // DIRECTLY BELOW IT on the same screen drew the chip for the same order. Two cards on
        // one screen disagreeing is worse than an absence a merchant could read as a limit of
        // the app, which is why this entry is its own path rather than folded into `orderlist`.
        // 35 -> 43 on 2026-12-06 [`N-C2`, the brand and label picker]. EIGHT keys over THREE
        // entries, and they are the first entries here that are not additions to an existing
        // payload:
        //
        //   viewproduct      brand_id, label_id   -- ALREADY SENT, and never read. `ViewProduct()`
        //                                            serialises the whole row, so both columns
        //                                            have been on this wire since 2024 and
        //                                            `ProductData.fromJson` parsed them into
        //                                            fields nothing displayed.
        //   productbrandlist id, name, status     -- a new door
        //   productlabellist id, name, status     -- a new door, THREE keys and not five, because
        //                                            `product_labels` has no `logo` and no
        //                                            `is_popular` column
        //
        // `logo`, `is_popular` and `slug` ARE DELIBERATELY NOT DECLARED, which is the half worth
        // reading: the door serves them, and publishing a key this app does not render would pin
        // the server to a column for nobody's benefit. This list is what the client DEPENDS on.
        // 43 -> 51 on 2026-12-06 [`INV-008`'s shopper half, and `D-30`]. EIGHT keys over TWO
        // entries:
        //
        //   vieworder     the seven `customer_shipment*` keys -- ALREADY SENT and never read.
        //                 `Order::order_detail()` has carried them since `ShopperShipments`
        //                 landed, and the prefix is load-bearing server-side because `ViewOrder`
        //                 merges the MERCHANT's payload over the same array: an unprefixed key
        //                 would be silently replaced by the committed-basis figure.
        //   indexAllPlan  `state_label`, which the SaaS lane's plan-quota change publishes beside
        //                 `plan_status.status`. NOT SENT YET, and declared for exactly that
        //                 reason: `status` now carries lifecycle states and the plan screen was
        //                 printing it raw, so `in_grace` was about to reach a merchant.
        // 51 -> 54 on 2026-12-06 [`SAAS-001`, the subscription section]. THREE keys on one
        // entry, all three ALREADY SENT and none ever read: `is_trial_plan`,
        // `trial_expire_date` and `has_requested_plan` on `user_subscription`.
        // `Api\DashboardController::indexAllPlan()` has published that object since the
        // endpoint existed and the app parsed it into fields no widget displayed, so a merchant
        // on a trial could not see when the trial ends and one whose plan-change request was
        // unapproved read a screen that looked settled. `is_current_plan` and the duplicate
        // `plan_expire_date` are DELIBERATELY NOT DECLARED: the first is a constant `true` in
        // the handler, and the second is the same `users.plan_expire_date` the status row
        // already prints -- two figures for one date is worse than one.
        // 54 -> 55 on 2026-12-16 [`PRICE-003`]. `customisation` on each `vieworder`
        // product line -- ALREADY SENT since `PRD-003` and never declared, which makes it
        // the first entry in this list published to close a hole rather than to cover a
        // new feature: a server-side projection could have dropped the key with every
        // test in both repositories green. `PRICE-003` is what made the consequence
        // financial -- each entry now carries a `surcharge` the merchant's screen prints
        // -- so the key is declared with the money on it. The surcharge is NOT a second
        // entry here: it is a field INSIDE this key's value, and the case below parses it
        // through `OrderCustomisationLine` rather than declaring it as a top-level
        // response key it is not.
        // 55 -> 56 on 2026-12-16 [`P05-MKT-ANA`(f), the client half]. `figure_notes` on
        // `dashboard` -- ALREADY SENT since `ANA-007`(f) and never read, which makes this the
        // second entry published to close a hole rather than to cover a new feature. Repo A's
        // `App\Support\Api\DashboardFigureNotes` has been describing five figures on this
        // payload with a period, a basis, a caveat list and an authoritative flag, and
        // `DashboardData.fromJson` read NAMED KEYS ONLY and ignored it -- so the tiles went on
        // printing a HARDCODED client period, and for `products` that string says "in this
        // store" where the server's note says "as it stands now". One is about scope and one
        // about time, and a merchant holding the phone beside the web admin read both.
        //
        // ONE key and not five, deliberately: `period`, `basis`, `caveats` and `authoritative`
        // are fields INSIDE this key's value, parsed through `FigureNote` by the case below,
        // not top-level response keys they are not -- the same distinction `PRICE-003` records
        // for `surcharge` inside `customisation`.
        56,
        reason: 'the count is stated so a silent addition cannot pass. 7 -> 17 (P04-FL-03, ten '
            'cod_* keys), 7 -> 12 (P04-RET-02, five return_window_* keys) and 7 -> 14 (INV-008, '
            'seven shipment_* keys) were declared independently on three branches; 29 is all '
            'three, re-checked by running this case on the merged tree. 29 -> 30 adds '
            '`unread_count` on `notification` (P02-K12); 30 -> 33 adds `order_source` on '
            '`vieworder` and `customer/orders` and `author_name` on a note (P02-K8); '
            '33 -> 34 adds `bundle` on a vieworder product line (J62); 34 -> 35 adds '
            '`order_source` on a Top_orders row (P02-K8 G8); 35 -> 43 adds `brand_id` and '
            '`label_id` on viewproduct and three row keys on each of the two taxonomy '
            'pickers (N-C2); 43 -> 51 adds the seven `customer_shipment*` keys on vieworder '
            "(INV-008's shopper half) and `state_label` on indexAllPlan (D-30); 51 -> 54 "
            'adds the three `user_subscription` keys the subscription section reads '
            '(SAAS-001); 54 -> 55 adds `customisation` on a vieworder product line (PRICE-003, a key already sent since PRD-003 and never declared).',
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
        'order_source',
        'author_name',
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
        'return_window_state',
        'return_window_days',
        'return_window_closes_on',
        'return_window_days_left',
        'return_window_open',
        'shipment_fulfilment',
        'shipment_fulfilment_label',
        'shipment_remaining',
        'shipment_lines',
        'shipments',
        'shipment_reconciliation',
        'shipment_reconciliation_label',
        'bundle',
        'customisation',
        'customer_shipments',
        'customer_shipment_count',
        'customer_shipment_fulfilment',
        'customer_shipment_fulfilment_label',
        'customer_shipment_shipped',
        'customer_shipment_remaining',
        'customer_shipment_lines',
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

    /// `vieworder` -- the seven SHOPPER shipment keys (`INV-008`'s customer-facing half).
    ///
    /// A DIFFERENT ANSWER TO A DIFFERENT QUESTION, not a duplicate of the seven above. The server
    /// counts the states that COMMIT units for the merchant (`draft` + `dispatched` + `delivered`)
    /// and only the DEPARTED ones for the shopper, so a packed box on a bench moves one figure and
    /// not the other. These keys are what the merchant's own phone needs in order to see what their
    /// customer sees, and `customer_shipment` occurred ZERO times in this repository before
    /// `ShopperShipmentView`.
    ///
    /// THE PREFIX IS LOAD-BEARING AND BELONGS IN THIS FILE FOR THAT REASON. `ViewOrder` does
    /// `array_merge((array) $order, ShipmentPayload::forOrder(...))`, so a server-side rename that
    /// dropped the `customer_` prefix from any one of them would not fail -- it would silently
    /// serve the MERCHANT's committed-basis figure in its place, on the shopper's row, with no
    /// error anywhere. That is a wrong number rather than a blank tile, which is worse.
    test('vieworder: the seven shopper-shipment keys survive OrderDetailData.fromJson', () {
      final detail = OrderDetailData.fromJson(<String, dynamic>{
        'id': 1,
        'customer_shipments': <Map<String, dynamic>>[
          <String, dynamic>{
            'reference': 'SH-1042-1',
            'carrier': 'Al-Furat Express',
            'tracking_number': 'AF-99881',
            'state': 'dispatched',
            'state_label': 'Dispatched',
            'cancelled_in_flight': false,
            'dispatched_at': '2026-12-05 09:10:00',
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'line_key': '0',
                'product_id': 31,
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
            'name': 'Olive oil 1L',
            'ordered': 3,
            'shippable': 3,
            'shipped': 1,
            'remaining': 2,
          },
        ],
      });

      expect(detail.customerShipments.visible, isTrue,
          reason: 'the app no longer parses the shopper payload, so the customer-view section '
              'cannot be drawn and the published dependency is false');
      expect(detail.customerShipments.count, 1);
      expect(detail.customerShipments.fulfilment, 'partially_shipped');
      expect(detail.customerShipments.shipped, 1);
      expect(detail.customerShipments.remaining, 2);
      expect(detail.customerShipments.parcels.single.reference, 'SH-1042-1');
      expect(detail.customerShipments.parcels.single.trackingNumber, 'AF-99881');
      expect(detail.customerShipments.parcels.single.units, 1);
      expect(detail.customerShipments.lines.single.shippable, 3);

      // `customer_shipment_fulfilment_label` IS DECLARED AND DELIBERATELY NOT RENDERED, for the
      // reason the merchant label above records -- and here the reason is sharper, because the
      // admin API resolves it from `users.language` rather than from the phone's locale.
      expect(detail.customerShipments.serverFulfilmentLabel, 'مشحونة جزئياً');

      /// THE ABSENCE, which is the half that makes this a contract test rather than a parser test.
      /// A server without the migrations sends none of the seven, and the section must then be
      /// INVISIBLE rather than empty-and-captioned.
      final without = OrderDetailData.fromJson(<String, dynamic>{'id': 1});

      expect(without.customerShipments.visible, isFalse);
      expect(without.customerShipments.parcels, isEmpty);
    });

    /// `indexAllPlan` -- `plan_status.state_label` (`D-30`).
    ///
    /// NOT SENT YET, AND THAT IS WHY IT IS PUBLISHED. `plan_status.status` is a MACHINE value: the
    /// handler writes `active`, `expired`, `expiring_soon` and `unlimited` today and
    /// `App\Support\Saas\SubscriptionLifecycle` holds nine more, `in_grace` among them. The plan
    /// screen printed that value raw, so two of the four already reached a merchant as lower-case
    /// English tokens and the lifecycle rename was about to add `in_grace`.
    ///
    /// THE READER IS DEFENSIVE IN BOTH DIRECTIONS and this case asserts both: a state this app
    /// knows is translated client-side -- because the server resolves ITS sentence through
    /// `users.language`, not the phone's locale -- and a state it does not know prints the server's
    /// own sentence rather than a machine token or a blank.
    test('indexAllPlan: state_label survives PlanStatus.fromJson', () {
      expect(declared()['indexAllPlan'],
          <String>['has_requested_plan', 'is_trial_plan', 'state_label', 'trial_expire_date']);

      final PlanStatus known = PlanStatus.fromJson(<String, dynamic>{
        'status': 'in_grace',
        'state_label': 'Expired, within the grace period',
        'is_expired': true,
      });

      expect(known.stateLabel, 'Expired, within the grace period',
          reason: 'the app no longer reads `state_label`, so an unrecognised lifecycle state has '
              'nothing to print and the published dependency is false');
      expect(known.label, isNot('in_grace'),
          reason: 'the machine value reached the merchant, which is the defect this key exists to '
              'close');

      final PlanStatus unknown = PlanStatus.fromJson(<String, dynamic>{
        'status': 'suspended_by_operator',
        'state_label': 'Suspended by the platform',
      });

      expect(unknown.label, 'Suspended by the platform',
          reason: 'a state this app cannot name must still say something true, which is the only '
              'thing `state_label` is read for');

      final PlanStatus silent = PlanStatus.fromJson(<String, dynamic>{
        'status': 'suspended_by_operator',
      });

      expect(silent.label, isNot('suspended_by_operator'));
      expect(silent.label, isNotEmpty);
    });

    /// `indexAllPlan` -- the three `user_subscription` keys (`SAAS-001`).
    ///
    /// ALREADY SENT AND NEVER READ, which is why they are declared now rather than when the
    /// handler was written: `Api\DashboardController::indexAllPlan()` has published
    /// `user_subscription` since the endpoint existed, `UserSubscription.fromJson` has parsed it
    /// since the model was written, and NOTHING displayed any of it. Declaring them says that
    /// dropping them from the payload now has a visible consequence -- the subscription section
    /// would silently vanish for every merchant on a trial.
    test('indexAllPlan: the subscription keys survive UserSubscription.fromJson', () {
      final UserSubscription trialling = UserSubscription.fromJson(<String, dynamic>{
        'is_current_plan': true,
        'plan_expire_date': '2027-03-01',
        'trial_expire_date': '15-01-2027',
        'is_trial_plan': true,
        'has_requested_plan': false,
      });

      expect(trialling.isTrialPlan, isTrue);
      expect(trialling.trialExpireDate, '15-01-2027');
      expect(trialling.visible, isTrue);
      expect(trialling.trialEndDateLabel, '15-01-2027');

      final UserSubscription requested = UserSubscription.fromJson(<String, dynamic>{
        'is_current_plan': true,
        'is_trial_plan': false,
        'has_requested_plan': true,
      });

      expect(requested.hasRequestedPlan, isTrue);
      expect(requested.visible, isTrue,
          reason: 'a plan change awaiting approval is the second thing this section exists to '
              'say, and it is independent of the trial');
    });

    /// `customerlist` and `customer/orders` — the money ledger (P05-08). Both branches of
    /// `customerLedgerPayload()` send eight keys; the app reads the object, so `ledger` is the
    /// published dependency and the eight are asserted through it.
    test('the ledger object survives both customer models', () {
      expect(declared()['customerlist'], <String>['ledger']);
      // `contains` rather than equality on this one: `customer/orders` now publishes a second,
      // unrelated dependency (`order_source`, P02-K8), and this case is about the LEDGER. The
      // whole-list assertion for that path lives with the case that owns the other key, so one
      // path's two dependencies are each asserted by whoever declared them.
      expect(declared()['customer/orders'], contains('ledger'));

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

    /// `vieworder` -- the return-window tile (`P04-RET-02`, owner Decision 10).
    ///
    /// THESE FIVE ARE EXACTLY THE SHAPE THIS FILE EXISTS FOR. The design for an order with no
    /// recorded policy is to draw NOTHING -- `ReturnWindow.notRecorded` returns an empty widget
    /// list -- so dropping `return_window_state` server-side removes the tile from every merchant's
    /// screen and leaves the order detail looking entirely normal. No test in either repository
    /// would notice without this declaration.
    test('vieworder: the five return-window keys survive OrderDetailData.fromJson', () {
      final detail = OrderDetailData.fromJson(<String, dynamic>{
        'id': 1,
        'return_window_state': 'open',
        'return_window_days': 14,
        'return_window_closes_on': '2026-03-24',
        'return_window_days_left': 4,
        'return_window_open': true,
      });

      expect(detail.returnWindowState, 'open');
      expect(detail.returnWindowDays, 14);
      expect(detail.returnWindowClosesOn, '2026-03-24');
      expect(detail.returnWindowDaysLeft, 4);
      expect(detail.returnWindowOpen, isTrue);

      // The server sends JSON numbers today. A STRINGIFIED payload must parse to the same figures
      // rather than to null, because `days_left` is what the open-window sentence prints -- and
      // `return_window_open` is read as `"1"` as well as `true` for the same reason.
      final asStrings = OrderDetailData.fromJson(<String, dynamic>{
        'id': 1,
        'return_window_state': 'closed',
        'return_window_days': '14',
        'return_window_closes_on': '2026-03-24',
        'return_window_days_left': '0',
        'return_window_open': '0',
      });

      expect(asStrings.returnWindowDays, 14);
      expect(asStrings.returnWindowDaysLeft, 0);
      expect(asStrings.returnWindowOpen, isFalse);

      // AND A VALUE THAT IS NOT A NUMBER IS NULL, NOT ZERO. Zero days left means "today is the
      // last day" to `ReturnWindow.sentenceFor`, so coercing an unreadable figure to 0 would state
      // a deadline the server never sent.
      final unusable = OrderDetailData.fromJson(<String, dynamic>{
        'id': 1,
        'return_window_state': 'open',
        'return_window_days_left': 'soon',
      });

      expect(unusable.returnWindowDaysLeft, isNull);
    });

    /// `vieworder` and `customer/orders` — the order-source chip's two remaining surfaces, and
    /// the note author (`P02-K8`, parity gaps `G8` and `G9`).
    ///
    /// NONE OF THESE THREE KEYS IS SENT BY THE SERVER TODAY, and publishing them is the point.
    /// G8's list limb closed because `DashboardController::OrderList` paginates whole `Order`
    /// models; the detail screen and a customer's order history are both built from
    /// `Order::order_detail()`, an explicit key list that does not carry the column — so ONE
    /// additive key in the two handlers' own enrichment blocks lights both, and `author_name`
    /// on each `notes` row closes G9.
    ///
    /// THE CLIENT IS BUILT AGAINST THEM AND DRAWS NOTHING WITHOUT THEM, which is the same
    /// rendering an order older than the column gets. So this file is the one place a server-side
    /// reader can see what this client will render the moment the keys exist.
    test('vieworder: order_source and a note author survive their models', () {
      final detail = OrderDetailData.fromJson(<String, dynamic>{
        'id': 1,
        'order_source': 'manual',
        'notes': <Object?>[
          <String, dynamic>{
            'id': 9,
            'note': 'Customer asked for a later delivery',
            'note_type': 'private_note',
            'created_at': '2026-12-01 09:00:00',
            'author_name': 'ليلى حداد',
          },
          <String, dynamic>{
            'id': 10,
            'note': 'Order created',
            'status': 'Order Created',
            'created_at': '2026-12-01 08:00:00',
          },
        ],
      });

      expect(detail.orderSource, 'manual',
          reason: 'the detail screen no longer reads `order_source`, so G8 stays open on two '
              'surfaces rather than one');
      expect(detail.notes?.first.authorName, 'ليلى حداد');

      // THE ABSENCE, in the same list rather than a separate fixture: a generated "Order
      // created" note carries no author and must come back null, so the card draws no line at
      // all for it. An empty string is an absence too.
      expect(detail.notes?[1].authorName, isNull);
      expect(
        OrderDetailData.fromJson(<String, dynamic>{
          'id': 1,
          'notes': <Object?>[
            <String, dynamic>{'id': 11, 'note': 'x', 'author_name': '   '},
          ],
        }).notes?.first.authorName,
        isNull,
        reason: 'a blank author would make the card draw "by" with nothing after it',
      );
    });

    /// The third G8 surface, on its own response and its own model.
    test('customer/orders: order_source survives CustomerOrder.fromJson', () {
      expect(declared()['customer/orders'], <String>['ledger', 'order_source']);

      final order = CustomerOrder.fromJson(<String, dynamic>{
        'id': 5,
        'order_id': 'SS-5',
        'order_source': 'storefront',
      });

      expect(order.orderSource, 'storefront');
      expect(order.toJson()['order_source'], 'storefront');
    });

    /// `notification` — the unread badge (`P02-K12`).
    ///
    /// THE SERVER DOES NOT SEND THIS KEY YET, and that is exactly why it is published here rather
    /// than only waited for. `Api\DashboardController::noti()` answers `{status, data: <paginator>,
    /// count}`, where `count` is the TOTAL number of rows the caller may read; the app subtracts a
    /// device-local `last_notification_count` from it to guess at an unread figure, which is a
    /// different quantity from the web panel's bell and can never agree with a second device.
    /// `unread_count` is the additive key that replaces the guess.
    ///
    /// ABSENCE MUST NOT READ AS ZERO, and that is the half this case has teeth for. A reader that
    /// took a missing key as `0` would clear the badge on the first refresh against every server
    /// that has not been widened — the dishonesty this app removed from the dashboard once, where
    /// a withheld figure was being drawn as `0`. So the reader answers `null` for absence and the
    /// controller keeps its previous count.
    /// `Top_orders` — the top-orders strip's own chip (P02-K8 / G8, third surface).
    ///
    /// PARSED THROUGH `TopOrderItem` AND THEN THROUGH `toOrderData()`, because the strip renders
    /// the converted object: a key parsed and then dropped in the conversion is the same defect
    /// one layer down, and that conversion is where every other key of this row already travels.
    test('Top_orders: order_source survives TopOrderItem and its conversion', () {
      expect(declared()['Top_orders'], <String>['order_source']);

      final item = TopOrderItem.fromJson(<String, dynamic>{
        'id': 7,
        'order_number': 'TOP-7',
        'order_source': 'phone',
      });

      expect(item.orderSource, 'phone',
          reason: 'the app no longer reads `order_source` on a top-orders row, so the strip '
              'cannot draw the chip and the published dependency is false');
      expect(item.toOrderData().orderSource, 'phone');

      // THE TEETH: a row without the key must not acquire one.
      final legacy = TopOrderItem.fromJson(<String, dynamic>{'id': 8, 'order_number': 'TOP-8'});

      expect(legacy.orderSource, isNull);
      expect(legacy.toOrderData().orderSource, isNull);
    });

    test('notification: unread_count survives, and its absence is not a zero', () {
      expect(declared()['notification'], <String>['unread_count']);

      expect(
        NotificationReadState.unreadCountIn(<String, dynamic>{
          'status': true,
          'count': 42,
          'unread_count': 7,
        }),
        7,
      );

      // Nested, which is where the `ApiResponser` envelope of the two write endpoints puts it.
      expect(
        NotificationReadState.unreadCountIn(<String, dynamic>{
          'status': 1,
          'data': <String, dynamic>{'message': 'ok', 'unread_count': 0},
        }),
        0,
      );

      // A JSON string, which is what a Laravel accessor or a re-decoded payload can produce.
      expect(
        NotificationReadState.unreadCountIn(<String, dynamic>{'unread_count': '3'}),
        3,
      );

      // AND THE WEB PANEL'S OWN SPELLING, which is `unread` with no suffix:
      // `MerchantNotificationController::marked` — the reviewed writer the API addition is asked
      // to reuse rather than reimplement — answers `{'unread': N}` bare. A thin API wrapper over
      // that method is the likeliest implementation and the cheapest one, so the reader accepts
      // that shape too. This is tolerance for a shape the server ALREADY sends on the web route,
      // not an invented contract: `unread_count` stays the requested key and is read first.
      expect(
        NotificationReadState.unreadCountIn(<String, dynamic>{'unread': 4}),
        4,
      );
      expect(
        NotificationReadState.unreadCountIn(<String, dynamic>{
          'status': 1,
          'data': <String, dynamic>{'unread': 0},
        }),
        0,
      );

      // Precedence, asserted rather than assumed: when a body carries both, the requested key
      // wins, so a server sending both cannot make the badge depend on map iteration order.
      expect(
        NotificationReadState.unreadCountIn(
            <String, dynamic>{'unread_count': 2, 'unread': 9}),
        2,
      );

      // THE SERVER'S OWN ASSERTED FIXTURE, verbatim: `unread_count` 2 beside `count` 3. The two
      // are pinned apart on that side precisely so they cannot be confused, and the pairing
      // matters because `count` is the LARGER of the two here -- a reader that took `count` would
      // over-report the badge rather than under-report it, which looks like unread mail rather
      // than like a bug.
      expect(
        NotificationReadState.unreadCountIn(<String, dynamic>{
          'status': true,
          'unread_count': 2,
          'count': 3,
        }),
        2,
      );

      // THE TEETH: a server that has not been widened sends `count` and no `unread_count`, and
      // the answer must be null — not 0, and not the total.
      expect(
        NotificationReadState.unreadCountIn(<String, dynamic>{'status': true, 'count': 42}),
        isNull,
        reason: 'an absent unread_count read as a number would either clear the badge or report '
            'the total row count as unread',
      );

      // Shapes that are not a figure at all: a negative, a non-numeric string, a null, and a
      // body that is not a map.
      for (final body in <dynamic>[
        <String, dynamic>{'unread_count': -1},
        <String, dynamic>{'unread_count': 'many'},
        <String, dynamic>{'unread_count': null},
        <dynamic>[],
        'ok',
        null,
      ]) {
        expect(NotificationReadState.unreadCountIn(body), isNull,
            reason: 'unreadCountIn must refuse $body rather than invent a badge from it');
      }
    });

    /// `vieworder` — `bundle`, the document that says what a line was bought as (`J62`).
    ///
    /// PUBLISHED EVEN THOUGH IT IS CONDITIONAL, and that is the point rather than an exception.
    /// The server sets the key only when the line has one, so it is absent on every order written
    /// before the feature; a server-side reader diffing this list needs to know that when the key
    /// IS sent, this client renders it. The teeth are on `Product.bundle` really being the source:
    /// a line without the key must come back null rather than an empty document.
    test('vieworder: a line bundle survives Product.fromJson', () {
      expect(declared()['vieworder'], contains('bundle'));

      final document = <String, dynamic>{
        'parent': 9,
        'group': '0123456789abcdef',
        'kind': 'flexible',
        'selection': <String, dynamic>{'41': 2},
      };

      final line = Product.fromJson(<String, dynamic>{
        'product_id': 41,
        'name': 'Aleppo soap',
        'qty': 2,
        'bundle': document,
      });

      expect(line.bundle, isNotNull);
      expect(OrderBundleLine.documentOn(line)?.kind, 'flexible');
      expect(line.toJson()['bundle'], document);

      final bare = Product.fromJson(<String, dynamic>{
        'product_id': 41,
        'name': 'Aleppo soap',
        'qty': 2,
      });

      expect(bare.bundle, isNull);
      expect(OrderBundleLine.documentOn(bare), isNull);
      expect(bare.toJson().containsKey('bundle'), isFalse,
          reason: 'a round-trip of a pre-feature line must add no key, which is the rule the '
              'server applies when it preserves this one');
    });

    /// `vieworder` — `customisation`, what the shopper asked the store to MAKE, and from
    /// `PRICE-003` what it cost them (`PRD-003` / `PRD-004`).
    ///
    /// DECLARED FOR THE MONEY AND NOT FOR THE TEXT. The key itself has been on this wire since
    /// `PRD-003` and was never published here, so a server-side projection could have dropped it
    /// with every test in both repositories green — the exact hole this file exists to close, left
    /// open on a key that was already shipped. `PRICE-003` then put a charge inside each entry, so
    /// the consequence of dropping it stopped being a missing engraving instruction and became a
    /// merchant reading a smaller number than the customer was billed.
    ///
    /// CONDITIONAL ON BOTH SIDES, like `bundle` above: the server sets the key only when the stored
    /// line has one, and a round-trip of a pre-feature line must add nothing. The surcharge is
    /// conditional AGAIN and one level deeper — an answer recorded before the column existed
    /// carries no `surcharge` at all — so the reader is checked against such an entry, which must
    /// read as uncharged and render NO amount rather than a zero.
    ///
    /// `priceOf` IS CALLED ONLY ON THE UNCHARGED ARM, deliberately: it returns `''` before any
    /// translation lookup, and this file initialises no GetX translations. The charged arm is
    /// asserted on `surcharge` and `isCharged`, which is what the server's value actually reaches.
    /// `test/models/order_customisation_line_test.dart` drives the formatted output in both
    /// locales, with translations installed.
    test('vieworder: a line customisation survives Product.fromJson', () {
      expect(declared()['vieworder'], contains('customisation'));

      final List<dynamic> entries = <dynamic>[
        <String, dynamic>{
          'label': 'Engraving',
          'type': 'text',
          'value': 'For Dad',
          'file_path': '',
          'surcharge': '7.50',
        },
      ];

      final line = Product.fromJson(<String, dynamic>{
        'product_id': 41,
        'name': 'Aleppo soap',
        'qty': 2,
        'customisation': entries,
      });

      expect(line.customisation, isNotNull);
      expect(line.toJson()['customisation'], entries);

      final List<CustomisationAnswer> read = OrderCustomisationLine.on(line);

      expect(read, hasLength(1));
      expect(read.single.label, 'Engraving');
      expect(read.single.value, 'For Dad');
      expect(read.single.surcharge, 7.5,
          reason: 'the server publishes the amount as a 2-decimal STRING and this client parses '
              'it; a reader that ignored the key would leave every priced personalisation at 0 '
              'and the screen would look exactly right');
      expect(read.single.isCharged, isTrue);

      /* An answer recorded before the column existed: no `surcharge` key at all. */
      final historical = Product.fromJson(<String, dynamic>{
        'product_id': 41,
        'name': 'Aleppo soap',
        'qty': 2,
        'customisation': <dynamic>[
          <String, dynamic>{
            'label': 'Engraving',
            'type': 'text',
            'value': 'For Mum',
            'file_path': '',
          },
        ],
      });

      final CustomisationAnswer old = OrderCustomisationLine.on(historical).single;

      expect(old.value, 'For Mum');
      expect(old.isCharged, isFalse);
      expect(OrderCustomisationLine.priceOf(old, 'SYP'), '',
          reason: 'a historical answer must render with no amount beside it, not with a zero: '
              'nothing backfills orders.product_json and a past bill is what was paid');

      final bare = Product.fromJson(<String, dynamic>{
        'product_id': 41,
        'name': 'Aleppo soap',
        'qty': 2,
      });

      expect(bare.customisation, isNull);
      expect(OrderCustomisationLine.on(bare), isEmpty);
      expect(bare.toJson().containsKey('customisation'), isFalse,
          reason: 'a round-trip of a pre-feature line must add no key, which is the rule the '
              'server applies when it preserves this one');
    });

    /// THE TEETH. Every case above would still pass if the model ignored the key and something
    /// else happened to supply the value, so each reader is checked against a response that does
    /// NOT carry it: the field must come back null rather than a default. This is what makes the
    /// assertions above about the KEY rather than about the model having a field at all.
    test('each key really is the source, so a default cannot stand in for it', () {
      expect(OrderData.fromJson(<String, dynamic>{'id': 1}).orderSource, isNull);

      expect(CustomerOrder.fromJson(<String, dynamic>{'id': 1}).orderSource, isNull);

      final bare = OrderDetailData.fromJson(<String, dynamic>{'id': 1});
      expect(bare.orderSource, isNull);
      expect(bare.fulfilmentStage, isNull);
      expect(bare.fulfilmentStageLabel, isNull);
      expect(bare.fulfilmentPickedAt, isNull);
      expect(bare.fulfilmentPackedAt, isNull);
      expect(bare.returnWindowState, isNull);
      expect(bare.returnWindowDays, isNull);
      expect(bare.returnWindowClosesOn, isNull);
      expect(bare.returnWindowDaysLeft, isNull);
      expect(bare.returnWindowOpen, isNull);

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

      // THE SUBSCRIPTION SECTION FAILS CLOSED: a payload carrying none of its keys says nothing
      // rather than claiming a trial or a pending request. `visible` is the gate the screen
      // reads, so this is the assertion that keeps an absent `user_subscription` from drawing an
      // empty card under a heading.
      final UserSubscription noSubscription =
          UserSubscription.fromJson(<String, dynamic>{});
      expect(noSubscription.isTrialPlan, isFalse);
      expect(noSubscription.hasRequestedPlan, isFalse);
      expect(noSubscription.trialExpireDate, isNull);
      expect(noSubscription.visible, isFalse);

      // An absent ledger is WITHHELD, never zero -- P05-08 rule 1, asserted here too because
      // this is the file a server-side reader will open to see what the app expects.
      expect(CustomerData.fromJson(<String, dynamic>{'id': 4}).ledger.available, isFalse);
      expect(CustomerData.fromJson(<String, dynamic>{'id': 4}).ledger.paymentsCollected, isNull);
      expect(CustomerProfile.fromJson(<String, dynamic>{'id': 4}).ledger.available, isFalse);
    });

    /// `viewproduct` — the brand and label the product already carries (`N-C2`).
    ///
    /// THESE TWO ARE NOT A SERVER ADDITION. `ViewProduct()` serialises the whole `products` row,
    /// so both have been on this wire since the columns were created; what was missing was a
    /// reader. They are declared now because the product form's pickers DISPLAY them, and a
    /// server-side reader needs to know that dropping them from the payload would silently make
    /// every edit form show "no brand" for a product that has one.
    test('viewproduct: brand_id and label_id survive ProductData.fromJson', () {
      expect(declared()['viewproduct'], <String>['brand_id', 'label_id']);

      final ProductData product = ProductData.fromJson(<String, dynamic>{
        'id': 41,
        'name': 'Shirt',
        'brand_id': 4,
        'label_id': 9,
      });

      expect(product.brandId, 4);
      expect(product.labelId, 9);

      // BOTH SPELLINGS, because neither column carries an Eloquent cast and `as int?` on a JSON
      // string is a throw that takes the whole product parse -- the detail screen and the edit
      // form — down with it, not a wrong brand.
      final ProductData asStrings = ProductData.fromJson(<String, dynamic>{
        'id': 41,
        'brand_id': '4',
        'label_id': '9',
      });

      expect(asStrings.brandId, 4);
      expect(asStrings.labelId, 9);

      // ABSENT IS NULL AND NOT ZERO. A product with no brand is the common case, and `0` would
      // resolve to no row while claiming the field was set.
      final ProductData bareProduct = ProductData.fromJson(<String, dynamic>{'id': 41});

      expect(bareProduct.brandId, isNull);
      expect(bareProduct.labelId, isNull);
    });

    /// The two picker doors (`N-C2`).
    ///
    /// ONE CASE FOR BOTH, because the rows are read by one parser: the brand row carries `logo`
    /// and `is_popular` as well, and this client reads neither, so the two shapes are the same
    /// three keys as far as the app is concerned.
    test('productbrandlist / productlabellist: id, name and status survive the row parser', () {
      expect(declared()['productbrandlist'], <String>['id', 'name', 'status']);
      expect(declared()['productlabellist'], <String>['id', 'name', 'status']);

      final List<ProductTaxonomyTerm> brands =
          ProductTaxonomyTerm.listFrom(<String, dynamic>{
        'status': 1,
        'message': 'successfull',
        'data': <dynamic>[
          <String, dynamic>{
            'id': 4,
            'name': 'Damascus Steel',
            'slug': 'damascus-steel',
            'logo': 'uploads/brand/4.png',
            'status': 1,
            'is_popular': 1,
          },
        ],
        'max_price': 0,
      });

      expect(brands.single.id, 4);
      expect(brands.single.name, 'Damascus Steel');
      expect(brands.single.isActive, isTrue);

      final List<ProductTaxonomyTerm> labels =
          ProductTaxonomyTerm.listFrom(<String, dynamic>{
        'status': 1,
        'data': <dynamic>[
          <String, dynamic>{'id': 9, 'name': 'Clearance', 'slug': 'clearance', 'status': 0},
        ],
      });

      expect(labels.single.id, 9);
      expect(labels.single.name, 'Clearance');
      expect(labels.single.isActive, isFalse,
          reason: 'a disabled row is LISTED by the door rather than hidden, so that a product '
              'whose brand was switched off later still shows it instead of reading as unbranded');

      // THE ABSENCE RULE, which is why these belong here: a row with no usable id or no name is
      // DROPPED rather than offered. An item the merchant can pick and the server will refuse is
      // worse than one they never see.
      expect(
        ProductTaxonomyTerm.listFrom(<String, dynamic>{
          'status': 1,
          'data': <dynamic>[
            <String, dynamic>{'id': 0, 'name': 'Unusable'},
            <String, dynamic>{'id': 7},
          ],
        }),
        isEmpty,
      );
    });

    /// `P05-MKT-ANA`(f), the client half -- the dashboard figure's own description.
    ///
    /// ONE declared key, FOUR fields inside it. The server has been sending this since
    /// `ANA-007`(f) and `DashboardData.fromJson` ignored it, so the tiles printed a HARDCODED
    /// client period -- "in this store" over `products` where the server's note says "as it
    /// stands now". That is not two wordings of one claim: one is about SCOPE and one about TIME,
    /// and a merchant holding the phone beside the web admin could read both at once.
    ///
    /// THE ABSENCE RULE IS THE HALF THAT MATTERS HERE, and it runs the OPPOSITE way from
    /// `unread_count`'s. There, treating an absence as 0 would have cleared a badge; here the key
    /// is additive and an older server sends none, so the client must render exactly what it
    /// rendered before rather than a blank period line. `noteFor` answering `FigureNote.none` is
    /// what buys that, and the second half of this case is what proves it.
    test('dashboard: figure_notes survives the dashboard parser, and its absence is safe', () {
      expect(declared()['dashboard'], <String>['figure_notes']);

      final DashboardData described = DashboardData.fromJson(<String, dynamic>{
        'products': 12,
        'sales': 7,
        'order': 19,
        'figure_notes': <String, dynamic>{
          'products': <String, dynamic>{
            'period': 'as it stands now',
            'basis': 'counts the products in this store',
            'caveats': <dynamic>[],
            'authoritative': true,
          },
          'orderchart': <String, dynamic>{
            'period': 'the last 7 days',
            'basis': 'counts orders per day',
            'caveats': <dynamic>['excludes cancelled orders'],
            'authoritative': false,
          },
        },
      });

      expect(described.noteFor('products').period, 'as it stands now');
      expect(described.noteFor('products').basis,
          'counts the products in this store');
      expect(described.noteFor('products').caveats, isEmpty);
      expect(described.noteFor('products').authoritative, isTrue);

      expect(described.noteFor('orderchart').caveats,
          <String>['excludes cancelled orders']);
      expect(described.noteFor('orderchart').authoritative, isFalse);

      // THE FIGURES BESIDE IT KEEP THEIR SCALAR SHAPE. `products`, `sales` and `order` are
      // declared `int?` and assigned straight out of `dynamic` with no type check, so a server
      // that folded the note INTO the figure would be a TypeError here and a blank dashboard on
      // an installed phone that cannot be redeployed with it. This assertion is what says so.
      expect(described.products, 12);
      expect(described.sales, 7);
      expect(described.order, 19);

      // AND THE ABSENCE. An older server sends no `figure_notes` at all.
      final DashboardData bare = DashboardData.fromJson(<String, dynamic>{
        'products': 12,
        'sales': 7,
        'order': 19,
      });

      expect(bare.figureNotes, isEmpty);
      expect(bare.noteFor('products').isEmpty, isTrue,
          reason: 'an absent note must leave the tile exactly as it was, not blank its period');
      expect(bare.products, 12);
    });
  });
}
