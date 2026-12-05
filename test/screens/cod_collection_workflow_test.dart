// `P04-FL-03` / `J57` -- THE MERCHANT'S CASH-COLLECTION WORKFLOW, DRIVEN ON THE REAL SCREEN.
// =================================================================================================
//
// WHAT THIS EXISTS TO PROVE, and it is a user-visible regression rather than a new feature.
//
// Repo A's `P04-COD-01` promoted the `cod_collection_events` migration, which flipped
// `CodSettlementRule::mechanismIsAvailable()` from false to true. That predicate gates BOTH
// payment-status doors -- including `Api\DashboardController::updateStatus()`, which is the only
// endpoint this app has ever written a payment status through. So from that merge on, a merchant
// marking a COD order **Paid** in this app is refused, and before this slice the app had nowhere to
// record the collection that would release it: `grep -rln 'cod.collection' lib/` returned nothing.
//
// AND THE REFUSAL ITSELF WAS REPORTED AS A SUCCESS, which is worse than the missing screen.
// `updateStatus()` keys every one of its twelve exits on **`success`** and writes no `status` key,
// while `apiRefused` read `status` alone and failed OPEN on absence -- so the refusal landed in
// `onSuccess`, `orderDetail.orderStatus` was overwritten with the status the server had just
// declined, the list was re-fetched and the merchant got a GREEN toast. That is measured, not
// inferred: `test/network/api_refused_test.dart` carries the twelve-exit census.
//
// ── WHY A PRESS AND NOT A TREE INSPECTION ───────────────────────────────────────────────────────
//
// The same three traps `order_fulfilment_stage_workflow_test.dart` names, plus one of this
// slice's own:
//
//   * A control can exist and post NOTHING, or post to the WRONG endpoint. The body and the path
//     are both asserted, because `/orders/update-status` is a perfectly plausible wrong answer
//     that writes `orders.delivered_status`.
//   * **A `store_id` IN THE BODY WOULD BE INVISIBLE TO EVERY OTHER TEST.** The server derives the
//     store from the ORDER row after its policy has authorised the caller, and CLAUDE.md records
//     four separate defects produced by a tenant predicate built from a caller-supplied
//     `store_id`. Its ABSENCE is asserted on the real wire bytes.
//   * A PENDING collection can be drawn as a SETTLED one. Owner ruling `J270`: *"An unconfirmed
//     collection may remain pending, but must not be represented as settled."* A merchant-entered
//     COURIER collection stays pending until that courier confirms, so the response's `settles`
//     is what the screen must follow -- and a test that only asserts "a toast appeared" cannot
//     tell the two apart.
//
// ── WHAT IS NOT CLAIMED ─────────────────────────────────────────────────────────────────────────
//
// There is no Android SDK here, so none of this is device or build evidence. These are widget
// tests on the Flutter test binding at the app's own 360x800 design size.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/model/cod_collection.dart';
import 'package:store_go_app/core/model/order_model.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/view/new_widgets/cod_collection_bottom_sheet.dart';
import 'package:store_go_app/view/new_widgets/payment_status_bottom_sheet.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `API.recordCodCollectionUrl`'s value, written out so this file fails if the sheet starts
/// posting somewhere else entirely. The CONSTANT is pinned by
/// `test/contract/endpoint_contract_test.dart`.
const String _collectionPath = '/orders/cod-collection';

/// `API.updateOrderStatusUrl`'s value, for the same reason.
const String _statusPath = '/orders/update-status';

/// `CodSettlementRule::MESSAGE_EVIDENCE_REQUIRED`, verbatim.
const String _evidenceRequired =
    'Record the cash collection before marking this order paid.';

/// `CodSettlementRule::MESSAGE_CONFIRMATION_PENDING`, verbatim -- the SECOND refusal sentence
/// this door has, and the one whose remedy is not "record a collection".
const String _confirmationPending =
    'This order has a recorded cash collection that is not yet confirmed, so '
    'it cannot be marked paid.';

/// `CodSettlementRule::REASON_COURIER_NOT_SELF_CONFIRMED`, verbatim.
const String _courierNotSelfConfirmed =
    'a courier collection must be confirmed by that courier, and this event was '
    'entered by somebody else';

/// The COD settlement refusal, in `updateStatus()`'s own envelope: HTTP **200**, `success: false`,
/// and NO `status` key at all -- which is the shape that used to read as a success.
Map<String, dynamic> _paidRefused() => <String, dynamic>{
      'success': false,
      'message': _evidenceRequired,
      'data': <String, dynamic>{
        'order_id': 1042,
        'product_order_id': 'SY-10427',
        'delivered_status': 4,
        'delivered_status_name': 'Comfirmed',
        'payment_status': 'Unpaid',
        'updated_at': '2026-12-05T09:00:00.000000Z',
      },
    };

/// A recorded collection, in `ApiResponser::success()`'s envelope.
Map<String, dynamic> _collectionRecorded({
  required bool settles,
  String? pendingReason,
}) =>
    <String, dynamic>{
      'status': 1,
      'message': 'successfull',
      'data': <String, dynamic>{
        'message': 'The cash collection has been recorded.',
        'order_id': 1042,
        'product_order_id': 'SY-10427',
        // UNCHANGED BY THE CALL, which is the endpoint's design: recording is not settling.
        'payment_status': 'Unpaid',
        'settles': settles,
        'settlement_pending_reason': pendingReason,
      },
    };

/// A refusal from the recording door, in `ApiResponser::error()`'s envelope: HTTP 200, `status: 0`.
Map<String, dynamic> _collectionRefused(String sentence) => <String, dynamic>{
      'status': 0,
      'message': sentence,
      'data': <String, dynamic>{'message': sentence},
    };

/// An [ApiStub] that also keeps the REQUEST BODIES.
///
/// `ApiStub.calls` records method, path and query and deliberately not the body, so a test that
/// asserts a `store_id` is absent cannot use it. This wraps the stub's own client rather than
/// re-implementing its rule matching, so the dispatch behaviour stays the harness's.
class BodyRecordingStub extends ApiStub {
  BodyRecordingStub({super.fallbackStatus, super.fallbackBody});

  final List<({String path, String body})> posted =
      <({String path, String body})>[];

  @override
  http.Client client() {
    final http.Client inner = super.client();

    return MockClient((http.Request request) async {
      if (request.method == 'POST') {
        posted.add((path: request.url.path, body: request.body));
      }

      /// A COPY, NOT THE REQUEST ITSELF. `MockClient.send` FINALIZES what it is given, and a
      /// finalized `Request` cannot be sent again -- so forwarding the original threw inside the
      /// repository's own `catch`, which turned every call into a transport failure and left the
      /// screen looking as though it had never fetched anything. Measured: `calls` stayed empty
      /// while the stub was installed and working.
      final http.Request forwarded = http.Request(request.method, request.url)
        ..bodyBytes = request.bodyBytes
        ..followRedirects = request.followRedirects
        ..maxRedirects = request.maxRedirects
        ..persistentConnection = request.persistentConnection;

      forwarded.headers.addAll(request.headers);

      return http.Response.fromStream(await inner.send(forwarded));
    });
  }

  /// The decoded body of the last POST whose path contains [fragment].
  Map<String, dynamic> bodyFor(String fragment) {
    final matches = posted.where((p) => p.path.contains(fragment));

    if (matches.isEmpty) {
      fail('nothing was POSTed to a path containing "$fragment". Posted: '
          '${posted.map((p) => p.path).toList()}');
    }

    return jsonDecode(matches.last.body) as Map<String, dynamic>;
  }
}

/// A COD order that has been delivered and is still unpaid -- the row a merchant is trying to
/// settle, and the only row on which the gate can fire.
OrderData _codOrder() => OrderData(
      // THE NUMERIC `orders.id`. `productOrderId` is the human reference and the two are
      // different identifiers: the recording endpoint keys on the first, the status endpoint on
      // the second, and posting one where the other belongs asks the server about an order that
      // cannot exist.
      id: 1042,
      productOrderId: 'SY-10427',
      paymentStatus: 'Unpaid',
      deliveredStatus: 4,
      finalPrice: '51,800',
      paymentType: 'cod',
    );

/// The `EditableText` inside the field carrying [key].
///
/// `enterText` needs the `EditableText` itself, and the `Key` sits on `AppTextField`, which is a
/// wrapper around a `TextFormField`. `find.byKey` therefore resolves to the wrapper and
/// `showKeyboard` throws `Bad state: No element` -- which reads as "the control is not on screen"
/// and is not.
Finder _field(String key) => find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byType(EditableText),
    );

/// A bare host, whose only job is to give a top-level sheet function a `BuildContext`.
///
/// THE CHEAPEST SURFACE THAT IS STILL THE REAL ONE, and it is the shape
/// `order_money_surface_accessibility_test.dart` records as the one to prefer: both sheets here
/// are top-level functions over a context, so a 2,500-line screen adds nothing but icon-hunting.
/// An earlier draft of this file DID mount `OrderDetailScreen` and tapped
/// `Icons.keyboard_arrow_down_rounded`, which that screen draws on TWO badges -- so `.first`
/// opened the order-STATUS sheet and every case failed looking for a control that was never on
/// screen. Driving the function is the same code path with none of that guesswork.
Future<BuildContext> _bareHost(
  WidgetTester tester,
  ApiStub api, {
  GoldenCombination combination = const GoldenCombination(
    'light-ltr',
    dark: false,
    direction: TextDirection.ltr,
  ),
}) async {
  late BuildContext host;

  await pumpScreen(
    tester,
    Builder(builder: (context) {
      host = context;

      return const Scaffold(body: SizedBox.shrink());
    }),
    api: api,
    combination: combination,
    register: () {
      Get.put(OrderController());
    },
  );

  await drainToasts(tester);

  return host;
}

/// Run an interaction inside the stub's zone.
///
/// `pumpScreen` installs the `MockClient` with `http.runWithClient` and that zone ENDS when it
/// returns, so a tap dispatched afterwards reaches the real client and the control looks dead.
/// `order_fulfilment_stage_workflow_test.dart` records the same measurement.
Future<void> interact(ApiStub api, Future<void> Function() body) =>
    http.runWithClient(body, api.client);

/// Open the payment-status sheet on [order] and ask for Paid.
///
/// THE TWO OPTIONAL GETTERS ARE PASSED, exactly as the three real call sites now pass them: they
/// are what carries the numeric `orders.id` and the order's own total through to the remedy.
Future<void> _askForPaid(
  WidgetTester tester,
  BuildContext host,
  OrderData order,
  TextDirection direction, {
  bool withRemedy = true,
}) async {
  showPaymentStatusBottomSheet<OrderData>(
    host,
    order,
    getPaymentStatus: (m) => m.paymentStatus ?? 'Unpaid',
    getProductOrderId: (m) => m.productOrderId ?? '',
    getDeliveredStatus: (m) => m.deliveredStatus ?? 0,
    setPaymentStatus: (m, v) {
      m.paymentStatus = v;
    },
    getOrderId: withRemedy ? (m) => m.id : null,
    getOrderTotal: withRemedy ? (m) => m.finalPrice : null,
  );

  await pumpFrames(tester, frames: 25);

  await tester.tap(
    find.text(direction == TextDirection.rtl ? 'مدفوع' : 'Paid').last,
  );
  await pumpFrames(tester, frames: 8);

  await tester.tap(
    find.text(direction == TextDirection.rtl ? 'تأكيد التحديث' : 'Confirm Update'),
  );
  await pumpFrames(tester, frames: 20);
}

void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  // ───────────────────────────────────────────────────────────────────────────────────────────────
  // DELIVERABLE 1 -- the refusal is a refusal, and it carries the remedy
  // ───────────────────────────────────────────────────────────────────────────────────────────────

  group('the refused Paid transition', () {
    testWidgets('is NOT reported as a success, and the order keeps its status',
        (tester) async {
      final api = BodyRecordingStub()..on('update-status', _paidRefused());
      final host = await _bareHost(tester, api);
      final OrderData order = _codOrder();

      await interact(api, () async {
        await _askForPaid(tester, host, order, TextDirection.ltr);
      });

      expect(api.sawRequestFor('update-status'), isTrue,
          reason: 'the sheet never reached the endpoint. Calls: ${api.calls}');

      // THE REGRESSION, IN ONE LINE. Before this slice `apiRefused` read `status` alone, which
      // `updateStatus()` does not send, so the refusal read as a SUCCESS: `setPaymentStatus` ran
      // and the merchant's screen said Paid while the server said Unpaid.
      expect(order.paymentStatus, 'Unpaid',
          reason: 'the refusal was applied to the local model as though the '
              'write had happened');

      await drainToasts(tester);
    });

    testWidgets('offers the route to fix it, in the server\'s own words',
        (tester) async {
      final api = BodyRecordingStub()..on('update-status', _paidRefused());
      final host = await _bareHost(tester, api);

      await interact(api, () async {
        await _askForPaid(tester, host, _codOrder(), TextDirection.ltr);
      });

      // THE SERVER'S SENTENCE, not a generic "could not update". It is the only thing that tells
      // a merchant what to do, and it is the server's to word.
      expect(find.textContaining(_evidenceRequired), findsWidgets,
          reason: 'the merchant was not shown the server\'s own reason');

      // AND THE REMEDY IS REACHABLE FROM HERE, which is the whole of `J57`: a refusal whose
      // remedy is unreachable from the surface that shows it is a locked door.
      expect(find.text('Record cash collection'), findsWidgets);
    });

    testWidgets('and offers it in Arabic too', (tester) async {
      final api = BodyRecordingStub()..on('update-status', _paidRefused());
      final host = await _bareHost(
        tester,
        api,
        combination: const GoldenCombination('light-rtl',
            dark: false, direction: TextDirection.rtl),
      );

      await interact(api, () async {
        await _askForPaid(tester, host, _codOrder(), TextDirection.rtl);
      });

      expect(find.text('تسجيل تحصيل نقدي'), findsWidgets,
          reason: 'the remedy is English-only, so an Arabic merchant -- this '
              'platform\'s primary language -- cannot reach it');
      expect(find.textContaining('record_cash_collection'), findsNothing,
          reason: 'GetX rendered the raw key, which is what a missing Arabic '
              'entry looks like');
    });

    testWidgets('a caller that supplies no order id still sees the reason',
        (tester) async {
      // The three real call sites all pass the getters now. This is the compatibility half: a
      // future caller that does not must still get the server's sentence, just without the offer.
      final api = BodyRecordingStub()..on('update-status', _paidRefused());
      final host = await _bareHost(tester, api);

      await interact(api, () async {
        await _askForPaid(tester, host, _codOrder(), TextDirection.ltr,
            withRemedy: false);
      });

      await pumpFrames(tester, frames: 10);

      expect(find.text('Record cash collection'), findsNothing,
          reason: 'an offer was made that cannot succeed: the recording door '
              'needs the numeric order id and the order total');
      expect(find.textContaining(_evidenceRequired), findsWidgets,
          reason: 'the refusal was swallowed when no remedy was available, '
              'which is the generic-failure defect in a new place');

      await drainToasts(tester);
    });
  });

  // ───────────────────────────────────────────────────────────────────────────────────────────────
  // DELIVERABLE 2 -- the recording sheet, and what goes on the wire
  // ───────────────────────────────────────────────────────────────────────────────────────────────

  group('the recording sheet', () {
    /// The host `openSheet` last mounted, for a case that re-opens the sheet.
    late BuildContext lastHost;

    /// Drive the refusal, accept the offer, and leave the recording sheet open.
    Future<BodyRecordingStub> openSheet(
      WidgetTester tester, {
      required Map<String, dynamic> collectionResponse,
      GoldenCombination combination = const GoldenCombination(
        'light-ltr',
        dark: false,
        direction: TextDirection.ltr,
      ),
      bool signedIn = true,
    }) async {
      /// THE SIGNED-IN MERCHANT'S `users.id`, WHICH THE REAL APP ALWAYS HOLDS HERE and the test
      /// binding does not: `Prefs.getUserID()` reads GetStorage, which starts empty, and the
      /// `merchant` collector id comes from the session rather than the form. Seeded because a
      /// merchant who is not signed in cannot be on an order screen at all -- and `signedIn:
      /// false` drives the other half, where the sheet must SAY so rather than go quiet.
      Prefs.setUserID(signedIn ? '7' : '');

      final api = BodyRecordingStub()
        ..on('update-status', _paidRefused())
        ..on('cod-collection', collectionResponse)
        ..on('deliveryboysIndex', <String, dynamic>{
          'status': 1,
          'data': <dynamic>[
            <String, dynamic>{'id': 31, 'name': 'Samir'},
          ],
        });

      final host = await _bareHost(tester, api, combination: combination);
      lastHost = host;

      await interact(api, () async {
        await _askForPaid(tester, host, _codOrder(), combination.direction);

        await tester.tap(
          find
              .text(combination.direction == TextDirection.rtl
                  ? 'تسجيل تحصيل نقدي'
                  : 'Record cash collection')
              .last,
        );
        await pumpFrames(tester, frames: 25);
      });

      return api;
    }

    Future<void> submit(ApiStub api, WidgetTester tester, String evidence,
        {String? collector}) async {
      await interact(api, () async {
        await tester.enterText(_field('cod-evidence-field'), evidence);
        await pumpFrames(tester, frames: 4);

        if (collector != null) {
          await tester.tap(find.byKey(Key('cod-collector-$collector')));
          await pumpFrames(tester, frames: 8);
        }

        /// AND THE COURIER IS CHOSEN, because choosing the TYPE names nobody. The dropdown's own
        /// validator holds the form until a row is picked, so a test that only tapped the chip
        /// measured the validator rather than the request -- which is how this case first read as
        /// "nothing was posted".
        if (collector == CodCollector.courier) {
          await tester.tap(find.byKey(const Key('cod-courier-dropdown')));
          await pumpFrames(tester, frames: 14);

          await tester.tap(find.text('Samir').last);
          await pumpFrames(tester, frames: 14);
        }

        await tester.ensureVisible(find.byKey(const Key('cod-submit')));
        await tester.tap(find.byKey(const Key('cod-submit')));
        await pumpFrames(tester, frames: 25);
      });
    }

    testWidgets('posts exactly the six keys the endpoint accepts, and NO store_id',
        (tester) async {
      final api = await openSheet(
        tester,
        collectionResponse: _collectionRecorded(settles: true),
      );

      await submit(api, tester, 'Receipt 88213');

      final body = api.bodyFor('cod-collection');

      expect(
        body.keys.toSet(),
        <String>{
          'order_id',
          'collector_type',
          'collector_id',
          'amount',
          'collected_at',
          'evidence',
        },
      );

      expect(body.containsKey('store_id'), isFalse,
          reason: 'A tenant predicate built from caller-supplied input only '
              'compares the caller\'s own two values. The server derives the '
              'store from the ORDER row after its policy has authorised the '
              'caller.');

      // AND NOT THESE TWO, which are the server\'s to write: a caller-supplied
      // `recorded_by_type=deliveryboy` would self-attest a COURIER confirmation.
      expect(body.containsKey('recorded_by'), isFalse);
      expect(body.containsKey('recorded_by_type'), isFalse);

      // THE NUMERIC `orders.id`, not the human `product_order_id`.
      expect(body['order_id'], 1042);
      expect(body['collector_type'], CodCollector.merchant);
      // THE SESSION'S OWN `users.id`, never a value the form could name: the server resolves a
      // `merchant` collector against the order's store owner and its staff.
      expect(body['collector_id'], 7);
      expect(body['evidence'], 'Receipt 88213');

      // PRE-FILLED FROM THE ORDER'S OWN TOTAL, with the display separators stripped: the server
      // refuses an amount that does not settle the order, and PHP's `is_numeric()` answers false
      // for `51,800`.
      expect(body['amount'], '51800');

      // AND THE TIME CARRIES ITS OFFSET, so `strtotime()` has nothing to guess.
      expect(
        body['collected_at'] as String,
        matches(RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(Z|[+-]\d{2}:\d{2})$')),
      );

      await drainToasts(tester);
    });

    testWidgets('it posts to the collection door and NOT to the status door again',
        (tester) async {
      final api = await openSheet(
        tester,
        collectionResponse: _collectionRecorded(settles: true),
      );

      await submit(api, tester, 'Receipt 88213');

      // Recording a collection is deliberately NOT a settlement -- owner decision `D-06`. A sheet
      // that helpfully re-posted `payment_status=Paid` would be asserting a settlement the
      // merchant did not ask for.
      expect(
        api.posted.where((p) => p.path.contains('update-status')).length,
        1,
        reason: 'the sheet posted to the status endpoint as well as the '
            'collection endpoint',
      );
      expect(api.posted.any((p) => p.path.endsWith(_collectionPath)), isTrue,
          reason: 'posted to: ${api.posted.map((p) => p.path).toList()}');
      expect(_statusPath, isNotEmpty);

      await drainToasts(tester);
    });

    testWidgets('a courier collection names the courier the merchant chose',
        (tester) async {
      final api = await openSheet(
        tester,
        collectionResponse: _collectionRecorded(
          settles: false,
          pendingReason: _courierNotSelfConfirmed,
        ),
      );

      await submit(api, tester, 'Waybill 4471', collector: CodCollector.courier);

      final body = api.bodyFor('cod-collection');

      expect(body['collector_type'], CodCollector.courier);
      // The id came from `deliveryboysIndex`, i.e. from a row of this store -- which is what the
      // server resolves `collector_id` against.
      expect(body['collector_id'], 31);

      await drainToasts(tester);
    });

    testWidgets('a PENDING collection is shown as pending, never as settled',
        (tester) async {
      // `J270`, verbatim: *"An unconfirmed collection may remain pending, but must not be
      // represented as settled."* A merchant-entered COURIER collection is exactly that case.
      final api = await openSheet(
        tester,
        collectionResponse: _collectionRecorded(
          settles: false,
          pendingReason: _courierNotSelfConfirmed,
        ),
      );

      await submit(api, tester, 'Waybill 4471', collector: CodCollector.courier);

      final CodCollectionOutcome? outcome =
          Get.find<OrderController>().lastCodCollection.value;

      expect(outcome, isNotNull,
          reason: 'the sheet never recorded anything. Posted: '
              '${api.posted.map((p) => p.path).toList()}');
      expect(outcome!.settles, isFalse);
      expect(outcome.pendingReason, _courierNotSelfConfirmed);

      // AND THE MERCHANT IS TOLD IT IS PENDING, not that it is done. This is the assertion a bare
      // "a toast appeared" could not make: the two outcomes must not share a sentence.
      expect(find.textContaining('pending confirmation'), findsWidgets,
          reason: 'a pending collection was announced without saying so');
      expect(find.textContaining('may now mark this order paid'), findsNothing,
          reason: 'a pending collection was represented as settled, which is '
              'what owner ruling J270 forbids');

      await drainToasts(tester);
    });

    testWidgets('a collection that SETTLES says so, and differently',
        (tester) async {
      final api = await openSheet(
        tester,
        collectionResponse: _collectionRecorded(settles: true),
      );

      await submit(api, tester, 'Receipt 88213');

      final CodCollectionOutcome? outcome =
          Get.find<OrderController>().lastCodCollection.value;

      expect(outcome?.settles, isTrue);
      expect(find.textContaining('may now mark this order paid'), findsWidgets);
      expect(find.textContaining('pending confirmation'), findsNothing);

      await drainToasts(tester);
    });

    testWidgets('a refusal from the recording door is shown and nothing is kept',
        (tester) async {
      const String sentence = 'evidence must carry a traceable reference -- at '
          'least 1 consecutive digit, such as a receipt, waybill or signature '
          'number.';

      final api = await openSheet(
        tester,
        collectionResponse: _collectionRefused(sentence),
      );

      await submit(api, tester, 'the driver took it');

      // `ApiResponser::error()` answers HTTP 200, so this lands in `onSuccess` and only
      // `apiRefused` tells it from a success.
      expect(Get.find<OrderController>().lastCodCollection.value, isNull,
          reason: 'a refused recording was remembered as a recorded one');
      expect(find.textContaining('traceable reference'), findsWidgets,
          reason: 'the merchant was not told what was wrong with their entry, '
              'so they cannot fix it');

      // AND THE SHEET STAYED OPEN with their entry in it, so the message is actionable rather
      // than a sentence they must retype everything to act on.
      expect(find.byKey(const Key('cod-submit')), findsOneWidget);

      await drainToasts(tester);
    });

    testWidgets('blank evidence is refused locally, with no request spent',
        (tester) async {
      final api = await openSheet(
        tester,
        collectionResponse: _collectionRecorded(settles: true),
      );

      await submit(api, tester, '   ');

      expect(api.posted.any((p) => p.path.endsWith(_collectionPath)), isFalse,
          reason: 'a round trip was spent to be told something the sheet '
              'already knew');
      expect(find.text('Enter the supporting evidence for this collection'),
          findsWidgets);

      await drainToasts(tester);
    });

    testWidgets('a session with no account id SAYS so, rather than going quiet',
        (tester) async {
      /// THE DEAD-BUTTON CASE, and it is the same defect class as the one this whole file
      /// exists for, one layer in. A `merchant` collection carries the SESSION'S `users.id`,
      /// which no form field can supply, so an empty one cannot be caught by a validator -- an
      /// earlier draft returned from `_submit` after a bare `setState(() {})` and the merchant
      /// got nothing at all: no request, no message, no change on screen.
      final api = await openSheet(
        tester,
        collectionResponse: _collectionRecorded(settles: true),
        signedIn: false,
      );

      // Said BEFORE the press, where it can still be acted on.
      expect(find.textContaining('account could not be identified'), findsWidgets,
          reason: 'the sheet offered a store collection it cannot record');

      await submit(api, tester, 'Receipt 88213');

      expect(api.posted.any((p) => p.path.endsWith(_collectionPath)), isFalse,
          reason: 'a request that cannot succeed was spent');

      // AND THE PRESS IS ANSWERED.
      expect(find.textContaining('Say who collected the cash'), findsWidgets,
          reason: 'the button did nothing and said nothing');

      await drainToasts(tester);
    });

    testWidgets('a pending collection is STILL pending when the sheet re-opens',
        (tester) async {
      /// `J270` AFTER THE TOAST HAS GONE, which is the half a toast cannot carry. *"An
      /// unconfirmed collection may remain pending, but must not be represented as settled."* A
      /// merchant who records a courier collection and comes back to this sheet would otherwise
      /// find a blank form -- and the most natural reading of a blank form is that the first
      /// attempt did not take, which invites a SECOND collection event against the same cash.
      final api = await openSheet(
        tester,
        collectionResponse: _collectionRecorded(
          settles: false,
          pendingReason: _courierNotSelfConfirmed,
        ),
      );

      await submit(api, tester, 'Waybill 4471', collector: CodCollector.courier);

      // THE TOAST IS GONE. `drainToasts` pumps ten seconds, so this is the state the merchant is
      // actually in when they come back -- not the instant after the press.
      await drainToasts(tester);

      await interact(api, () async {
        showCodCollectionSheet(
          context: lastHost,
          orderId: 1042,
          productOrderId: 'SY-10427',
          orderTotal: '51,800',
        );
        await pumpFrames(tester, frames: 25);
      });

      expect(find.byKey(const Key('cod-prior-pending')), findsOneWidget,
          reason: 'the re-opened sheet says nothing about the collection this '
              'session already recorded, so it reads as not recorded');
      expect(find.textContaining('still pending confirmation'), findsWidgets);

      // AND THE SERVER'S OWN REASON, which is the only thing that says WHICH confirmation is
      // outstanding.
      expect(find.textContaining(_courierNotSelfConfirmed), findsWidgets);

      // IT IS NOT DRAWN AS SETTLED, anywhere.
      expect(find.textContaining('may now mark this order paid'), findsNothing);

      await drainToasts(tester);
    });

    testWidgets('a pending collection is NOT offered the recording sheet again',
        (tester) async {
      /// THE SERVER'S OWN WARNING, HELD TO ON THIS SIDE. `MESSAGE_CONFIRMATION_PENDING` exists
      /// because *"a merchant can record a courier's collection, be refused the settlement
      /// because the courier has not confirmed it, and be told to record the thing they have
      /// just recorded."* Offering the sheet there invites a SECOND event against the same cash.
      final api = await openSheet(
        tester,
        collectionResponse: _collectionRecorded(
          settles: false,
          pendingReason: _courierNotSelfConfirmed,
        ),
      );

      await submit(api, tester, 'Waybill 4471', collector: CodCollector.courier);
      await drainToasts(tester);

      /// The merchant tries Paid again, and the server now refuses with its OTHER sentence. A
      /// SECOND stub, not another `on` call: `ApiStub` matches rules FIRST-match, so re-declaring
      /// `update-status` on the same stub would keep answering with the first rule and the case
      /// would measure the wrong refusal.
      final second = BodyRecordingStub()
        ..on('update-status', <String, dynamic>{
          'success': false,
          'message': _confirmationPending,
          'data': <String, dynamic>{'order_id': 1042},
        });

      await interact(second, () async {
        await _askForPaid(tester, lastHost, _codOrder(), TextDirection.ltr);
      });

      expect(find.text('Record cash collection'), findsNothing,
          reason: 'the merchant was told to record a collection they had just '
              'recorded, which is a second event against the same cash');

      // AND THE SERVER'S SENTENCE IS STILL SHOWN, so the refusal is not swallowed with the offer.
      expect(find.textContaining('not yet confirmed'), findsWidgets,
          reason: 'suppressing the offer also suppressed the reason');

      await drainToasts(tester);
    });

    testWidgets('a SETTLED collection leaves no pending notice behind',
        (tester) async {
      // The other direction, so the notice cannot be a constant that happens to read right.
      final api = await openSheet(
        tester,
        collectionResponse: _collectionRecorded(settles: true),
      );

      await submit(api, tester, 'Receipt 88213');
      await drainToasts(tester);

      await interact(api, () async {
        showCodCollectionSheet(
          context: lastHost,
          orderId: 1042,
          productOrderId: 'SY-10427',
          orderTotal: '51,800',
        );
        await pumpFrames(tester, frames: 25);
      });

      expect(find.byKey(const Key('cod-prior-pending')), findsNothing,
          reason: 'a settled collection was announced as pending');

      await drainToasts(tester);
    });
  });

  // ───────────────────────────────────────────────────────────────────────────────────────────────
  // Bilingual and both themes
  // ───────────────────────────────────────────────────────────────────────────────────────────────

  for (final combination in kFourCombinations) {
    testWidgets('the sheet renders in ${combination.name}', (tester) async {
      final api = BodyRecordingStub()
        ..on('update-status', _paidRefused())
        ..on('cod-collection', _collectionRecorded(settles: true))
        ..on('deliveryboysIndex', <String, dynamic>{
          'status': 1,
          'data': <dynamic>[
            <String, dynamic>{'id': 31, 'name': 'Samir'},
          ],
        });

      final host = await _bareHost(tester, api, combination: combination);

      await interact(api, () async {
        await _askForPaid(tester, host, _codOrder(), combination.direction);
        await tester.tap(
          find
              .text(combination.direction == TextDirection.rtl
                  ? 'تسجيل تحصيل نقدي'
                  : 'Record cash collection')
              .last,
        );
        await pumpFrames(tester, frames: 25);
      });

      final context = tester.element(find.byKey(const Key('cod-submit')));

      // PREMISE: the combination really is the one it claims to be, so nothing below is green
      // because every run was secretly light-LTR.
      expect(Directionality.of(context), combination.direction);
      expect(Theme.of(context).brightness,
          combination.dark ? Brightness.dark : Brightness.light);

      // The three collector choices, each from a translated key rather than a wire value.
      for (final String type in CodCollector.all) {
        expect(find.byKey(Key('cod-collector-$type')), findsOneWidget,
            reason: '$type is not offered in ${combination.name}');
      }

      expect(find.byKey(const Key('cod-amount-field')), findsOneWidget);
      expect(find.byKey(const Key('cod-evidence-field')), findsOneWidget);
      expect(find.byKey(const Key('cod-collected-at')), findsOneWidget);

      // NO RAW KEY ON SCREEN. GetX renders the key itself when a catalogue entry is missing, so a
      // key that reached a merchant's eyes is what an untranslated string looks like here -- and
      // the Arabic combinations are the ones where that happens, because `en` is also the
      // fallback.
      expect(find.textContaining('cod_'), findsNothing,
          reason: 'an untranslated key is being rendered to the merchant');

      expect(tester.takeException(), isNull);

      /// RENDERED EVIDENCE, AND ONLY WHEN A CAPTURE RUN ASKS FOR IT. `captureScreen` returns null
      /// with no `SS_CAPTURE_DIR`, so an ordinary `flutter test` is byte-for-byte what it was and
      /// this adds no file, no assertion and no time to it. `P02-XC-02`:
      /// `capture_coverage_census_test.dart` requires it of every file here that mounts a
      /// surface, and this one is a surface `docs/evidence/` can hold no picture of because it
      /// did not exist until this slice.
      ///
      /// THE SHEET IS IN THE PHOTOGRAPH BECAUSE THE BOUNDARY IS PINNED ABOVE THE NAVIGATOR. A
      /// capture taken from the first `RenderRepaintBoundary` found by searching down would hold
      /// the page and nothing above it, so a `showModalBottomSheet` would be outside the frame --
      /// 20 blank captures measured that, and `kCaptureBoundaryKey` is the repair.
      final captured = await captureScreen(
        tester,
        captureName('cod-collection-sheet', combination),
      );

      if (captureDir != null) {
        expect(captured, isNotNull,
            reason: 'a capture run produced no file for ${combination.name}');
      }
    });
  }
}
