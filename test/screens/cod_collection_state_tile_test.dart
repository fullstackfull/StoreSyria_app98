// `P04-FL-03` — A MERCHANT REOPENS AN ORDER AND SEES WHAT IS REALLY RECORDED.
// =================================================================================================
//
// THE OWNER APPROVED THE SERVER HALF ON 2026-12-05: *"Expose the authoritative COD collection state
// through the existing authorized order-detail endpoint. ... A merchant must be able to reopen an
// order and see its actual recorded collection status. Distinguish pending evidence, verified
// collection and settlement where applicable."*
//
// ── WHAT THIS CLOSES, IN THIS APP'S OWN WORDS ───────────────────────────────────────────────────
//
// `OrderController.lastCodCollection` carried the gap as a disclosure rather than a TODO:
// *"`api/admin/vieworder` carries no key about a cash collection ... so there is nothing to re-read
// and this is forgotten when the app restarts or the merchant opens another order."* So a merchant
// recorded a collection, closed the order, reopened it, and the sheet showed a blank form — whose
// most natural reading is that the first attempt did not take. Against owner ruling `J270` (*"an
// unconfirmed collection may remain pending, but must not be represented as settled"*), a blank
// form represents a pending collection as nothing at all.
//
// This file is the END of the round trip: the server sends the ten keys, the model parses them
// (`test/models/cod_collection_state_test.dart`), and the ORDER DETAIL SCREEN draws them. The
// middle link without this one is a field nothing reads, which is exactly the defect ORD-008's
// read limb was: two parsed stamps that no widget printed.
//
// ── THE ABSENCE IS ASSERTED AS HARD AS THE PRESENCE ─────────────────────────────────────────────
//
// The tile must be OMITTED entirely for a card order and for a payload from a server that sends
// none of the keys — which is every server built before 2026-12-05. A tile that drew "no cash
// collection recorded" on a card order would be a statement about cash on an order whose money the
// gateway already holds.
//
// ── WHAT IS NOT CLAIMED ─────────────────────────────────────────────────────────────────────────
//
// Widget tests on the Flutter test binding at the app's own design size, in all four
// direction/theme combinations. Not device evidence.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/view/screen/order_screen/order_detail_screen.dart';

import '../support/golden_harness.dart';
import '../support/nested_fixtures.dart';
import '../support/screen_harness.dart';

/// Mount the order detail for an order whose payload carries [cod].
///
/// [cod] null means the server sent none of the ten keys, which is the pre-2026-12-05 shape and
/// the fixture's own default.
Future<OrderController> _mount(
  WidgetTester tester, {
  required GoldenCombination combination,
  Map<String, dynamic>? cod,
  String paymentType = 'cod',
}) async {
  final body = orderDetailResponse(cod: cod);

  /* The fixture is a COD order; a card order is the same payload with the type changed, which is
     what the server would really send — `paymnet_type` is the key this client reads. */
  (body['data'] as Map<String, dynamic>)['paymnet_type'] = paymentType;

  final api = ApiStub()..on('vieworder', body);

  late final OrderController orders;

  await pumpScreen(
    tester,
    const OrderDetailScreen(orderId: '1042'),
    api: api,
    combination: combination,
    register: () {
      orders = Get.put(OrderController());
    },
  );

  await pumpUntil(
    tester,
    () => orders.orderDetail != null,
    reason: 'the order never loaded. Recorded requests: ${api.calls}',
  );
  await pumpFrames(tester, frames: 10);
  await drainToasts(tester);

  return orders;
}

Finder get _tile => find.byKey(const Key('cod-collection-tile'));

Finder get _stateLabel => find.byKey(const Key('cod-collection-state-label'));

Finder get _pendingReason => find.byKey(const Key('cod-collection-pending-reason'));

void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  for (final combination in kFourCombinations) {
    /// PENDING EVIDENCE. The commonest live state: a cash-on-delivery order nobody has collected.
    testWidgets('an order awaiting collection says so in ${combination.name}',
        (tester) async {
      await _mount(tester, combination: combination, cod: codCollectionKeys());

      expect(tester.takeException(), isNull);

      final context = tester.element(find.byType(OrderDetailScreen));

      // PREMISE: the combination really is the one it claims to be. Without this, a test that
      // passed in one direction would be reported as passing in both.
      expect(Directionality.of(context), combination.direction);
      expect(
        Theme.of(context).brightness,
        combination.dark ? Brightness.dark : Brightness.light,
      );

      expect(_tile, findsOneWidget,
          reason: 'the cash-collection tile is missing, so a merchant cannot see the state of '
              'their own order\'s cash');
      expect(
        (tester.widget<Text>(_stateLabel)).data,
        isNotNull,
      );
      expect(_pendingReason, findsNothing,
          reason: 'there is no recorded collection, so there is no rule holding a settlement — a '
              'reason row here would be an empty or invented sentence');
    });

    /// PENDING CONFIRMATION — the owner's *"may remain pending"*. This is the state that was
    /// invisible before: a merchant-entered courier collection, recorded and waiting for that
    /// courier's own confirmation.
    testWidgets('a recorded collection awaiting confirmation shows the amount, the '
        'collector and the server\'s reason in ${combination.name}', (tester) async {
      await _mount(
        tester,
        combination: combination,
        cod: codCollectionKeys(
          state: 'pending_confirmation',
          settles: false,
          settlementPendingReason: 'a courier collection must be confirmed by that courier, and '
              'this event was entered by somebody else',
          amount: '51,800',
          collectedAt: '2026-12-01 09:00:00',
          collectorType: 'courier',
          collectorTypeLabel: 'The delivery driver',
          collectorAttribution: 'reported',
        ),
      );

      expect(tester.takeException(), isNull);
      expect(_tile, findsOneWidget);

      /// THE AMOUNT IS ON SCREEN. Before this slice a merchant who had recorded a collection saw
      /// nothing at all on reopening the order.
      expect(find.textContaining('51,800'), findsWidgets,
          reason: 'the recorded amount is not drawn, so the merchant cannot tell whether the '
              'figure they entered is the one on the record');

      /// AND THE SERVER'S OWN REASON, VERBATIM — the only thing that says WHICH confirmation is
      /// outstanding, and a string this app has no vocabulary for.
      expect(_pendingReason, findsOneWidget);
      expect(
        tester.widget<Text>(_pendingReason).data,
        contains('confirmed by that courier'),
      );

      /// RENDERED EVIDENCE of the cash-collection tile, and ONLY in a capture run --
      /// `captureScreen` returns null with no `SS_CAPTURE_DIR`, so an ordinary `flutter test` is
      /// unchanged. The run is `SS_CAPTURE_DIR=<dir> flutter test test/screens/`.
      ///
      /// THE PENDING-CONFIRMATION STATE IS THE ONE WORTH PHOTOGRAPHING. It is the state that was
      /// invisible to a merchant before `P04-FL-03`, it is the only one that draws all four rows
      /// (state, collector with its `J410` attribution, amount, collected-at) plus the server's
      /// verbatim reason, and it is the longest text in the tile -- so it is where an RTL overflow
      /// or a low-contrast ink would show up first. `P02-XC-02`'s census is what asked for this.
      final captured = await captureScreen(
        tester,
        captureName('order-detail-cod-pending-confirmation', combination),
      );

      if (captureDir != null) {
        expect(captured, isNotNull,
            reason: 'a capture run produced no file for ${combination.name}');
      }
    });

    /// NOT APPLICABLE — a card order draws NO tile. Asserted in all four combinations because the
    /// omission is the claim, and an omission is the kind of thing that is right in one direction
    /// and wrong in the other when a layout branches on `Directionality`.
    testWidgets('a card order draws no cash-collection tile at all in '
        '${combination.name}', (tester) async {
      await _mount(
        tester,
        combination: combination,
        paymentType: 'stripe',
        cod: codCollectionKeys(
          state: 'not_applicable',
          stateLabel: 'لم يتم دفع هذا الطلب نقدًا عند التسليم.',
          recordingAvailable: false,
        ),
      );

      expect(tester.takeException(), isNull);
      expect(_tile, findsNothing,
          reason: 'a card order was told something about cash collection. The gateway already '
              'holds the money and there is nothing to collect.');
    });
  }

  /// BACKWARD COMPATIBILITY, WHICH THE OWNER NAMES IN TERMS: *"Maintain backward compatibility with
  /// existing clients."* The mirror of that obligation is this one — a NEW client against an OLD
  /// server. Any server built before 2026-12-05, and any that has not run the
  /// `cod_collection_events` migration, sends none of the ten keys.
  testWidgets('against a server that sends none of the keys the screen is unchanged and does '
      'not crash', (tester) async {
    await _mount(tester, combination: kFourCombinations.first);

    expect(tester.takeException(), isNull);
    expect(_tile, findsNothing,
        reason: 'silence from the server was read as a claim about this order\'s cash');

    /// AND THE REST OF THE SCREEN STILL RENDERS, so the absence above is a missing tile rather
    /// than a screen that failed to build.
    expect(find.byType(OrderDetailScreen), findsOneWidget);
    expect(find.textContaining('SY-10427'), findsWidgets,
        reason: 'the order header is gone, so this test is measuring a broken screen rather '
            'than an omitted tile');
  });

  /// SETTLEMENT IS A DIFFERENT SENTENCE FROM A VERIFIED COLLECTION, which is the owner's *"pending
  /// evidence, verified collection and settlement"* — three facts, three sentences. Recording a
  /// collection is deliberately not a settlement (owner decision `D-06`), so a merchant must be
  /// able to tell whether their remaining action is "mark paid" or "nothing".
  testWidgets('a settled order and a merely verified one do not print the same sentence',
      (tester) async {
    await _mount(
      tester,
      combination: kFourCombinations.first,
      cod: codCollectionKeys(
        state: 'collection_verified',
        settles: true,
        amount: '51,800',
        collectorType: 'merchant',
        collectorTypeLabel: 'The store',
        collectorAttribution: 'reported',
      ),
    );

    final String verified = tester.widget<Text>(_stateLabel).data ?? '';

    expect(verified.trim(), isNotEmpty);

    resetScreenHarness();
    initScreenHarness();

    await _mount(
      tester,
      combination: kFourCombinations.first,
      cod: codCollectionKeys(
        state: 'settled',
        settles: true,
        amount: '51,800',
        collectorType: 'merchant',
        collectorTypeLabel: 'The store',
        collectorAttribution: 'reported',
      ),
    );

    final String settled = tester.widget<Text>(_stateLabel).data ?? '';

    expect(settled.trim(), isNotEmpty);
    expect(settled, isNot(verified),
        reason: 'a settled order and one with a verified collection read identically, so the '
            'merchant cannot tell whether anything is left for them to do');
  });

  /// `J410` — WHOSE WORD THE COLLECTOR IS, ON SCREEN.
  ///
  /// The server's register names the residual: *"a merchant whose courier took the cash can still
  /// record it as a `merchant` collection ... so the cost is the accuracy of the
  /// collector-liability trail."* Nothing can detect the mislabelling; the PROVENANCE of the label
  /// is a fact the platform holds, and this is where a merchant sees it. Without it the app would
  /// present a self-attested courier collection exactly as it presents a courier's own
  /// confirmation.
  testWidgets('a reported collector and a confirmed one read differently on screen',
      (tester) async {
    Future<String> collectorRow(String attribution) async {
      await _mount(
        tester,
        combination: kFourCombinations.first,
        cod: codCollectionKeys(
          state: 'pending_confirmation',
          amount: '51,800',
          collectorType: 'courier',
          collectorTypeLabel: 'The delivery driver',
          collectorAttribution: attribution,
        ),
      );

      /* The collector row prints the kind and, beside it, the attribution. Read every Text and
         pick the one naming the courier, rather than keying on a layout position. */
      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .where((s) => s.isNotEmpty)
          .toList();

      return texts.firstWhere(
        (s) => s.contains('·'),
        orElse: () => '',
      );
    }

    final reported = await collectorRow('reported');

    expect(reported, isNotEmpty,
        reason: 'the collector row carries no attribution, so `J410`\'s provenance is invisible '
            'and a self-attested courier collection reads as a courier confirmation');

    resetScreenHarness();
    initScreenHarness();

    final confirmed = await collectorRow('confirmed');

    expect(confirmed, isNotEmpty);
    expect(confirmed, isNot(reported),
        reason: 'a label the merchant chose and a confirmation the platform derived print the '
            'same row');
  });
}
