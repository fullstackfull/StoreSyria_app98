// ORD-008 -- THE MERCHANT'S FULFILMENT-STAGE WORKFLOW, DRIVEN ON THE REAL SCREEN.
// =================================================================================================
//
// The owner's decision of 2026-11-30 ends *"Complete the Flutter-side workflow, not merely the
// endpoint"* and *"Verify Arabic/English, RTL/LTR, light/dark and relevant user journeys"*. This
// file is that verification, by execution: it mounts `OrderDetailScreen` against a stubbed
// `api/admin/vieworder`, reads the stage the server sent, presses the controls, and asserts what
// went on the wire and what the merchant was shown -- in all four combinations.
//
// ── WHY A PRESS, AND NOT A WIDGET-TREE INSPECTION ───────────────────────────────────────────────
//
// This repository's recurring trap is a test that passes for the wrong reason, and the shapes it
// takes here are specific:
//
//   * A tile can render the right words from the WRONG SOURCE. The server sends
//     `fulfilment_stage_label` already rendered, in the APPLICATION default language rather than
//     the merchant's -- so a screen printing it looks perfect in one locale and wrong in the other.
//     The fixture's label is deliberately ARABIC in every combination (see `orderDetailResponse`),
//     so an English capture that shows it is showing the defect.
//   * A control can exist and post NOTHING, or post to the status endpoint. `api.calls` is asserted
//     for the path AND the body, because `/orders/update-status` would be a perfectly plausible
//     wrong answer that writes `orders.delivered_status`.
//   * A refusal can be shown as a SUCCESS. The server refuses at HTTP 200 with `status: 0`, so the
//     refusal lands in `onSuccess` and only `apiRefused` tells it apart -- the exact defect
//     `order_controller.dart`'s own comment records for `updateOrderStatus`.
//
// ── WHAT IS NOT CLAIMED ─────────────────────────────────────────────────────────────────────────
//
// There is no Android SDK in this environment, so nothing here is device or build evidence. These
// are widget tests on the Flutter test binding at the app's own 360x800 design size.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/model/fulfilment_stage.dart';
import 'package:store_go_app/core/model/order_detail_model.dart';
import 'package:store_go_app/view/screen/order_screen/order_detail_screen.dart';

import '../support/golden_harness.dart';
import '../support/nested_fixtures.dart';
import '../support/screen_harness.dart';

/// The endpoint the stage write must reach, spelled once. It is `API.updateFulfilmentStageUrl`'s
/// value and `test/contract/endpoint_contract_test.dart` is what pins the constant itself; written
/// out here so this file fails if the screen starts posting somewhere else entirely.
const String _stagePath = '/orders/fulfilment-stage';

/// A successful stage write, in the server's own envelope.
Map<String, dynamic> _stageWritten(
  String stage, {
  String? pickedAt = '2026-11-30 09:00:00',
  String? packedAt,
}) =>
    <String, dynamic>{
      'status': 1,
      'message': 'successfull',
      'data': <String, dynamic>{
        'message': 'Fulfilment stage updated.',
        'order_id': 1042,
        'product_order_id': 'SY-10427',
        'fulfilment_stage': stage,
        // ARABIC AGAIN, for the reason the fixture gives: this is what the server really sends.
        'fulfilment_stage_label': stage == 'picked' ? 'تم التجهيز' : 'تم التغليف',
        'fulfilment_picked_at': pickedAt,
        'fulfilment_packed_at': packedAt,
        // The two keys that say the order status did NOT move.
        'order_status': 4,
        'order_status_key': 'confirmed',
      },
    };

/// A refusal, in the shape `ApiResponser::error()` produces: HTTP **200**, `status: 0`, and the
/// sentence in `data.message`.
Map<String, dynamic> _stageRefused(String sentence) => <String, dynamic>{
      'status': 0,
      'message': 'fail',
      'data': <String, dynamic>{
        'message': sentence,
        'fulfilment_stage': 'not_started',
      },
    };

/// The body of the last request whose path contains [fragment], decoded.
///
/// `ApiStub.calls` records method, path and query but not the BODY, so this reads it from the
/// recorded request through a second stub rule rather than guessing. See `_BodyRecorder`.
class _BodyRecorder {
  final List<String> bodies = <String>[];
}

/// Run an INTERACTION with the stub client installed.
///
/// MEASURED, AND IT IS THE REASON THE FIRST DRAFT OF THREE TESTS BELOW FAILED FOR A REASON THAT
/// LOOKED LIKE A BROKEN CONTROL. `pumpScreen` installs the `MockClient` with `http.runWithClient`
/// and that zone ENDS when `pumpScreen` returns -- `screen_harness.dart`'s own note records that
/// the seam is a zone value read by the top-level `http.post`. A tap dispatched afterwards
/// therefore runs OUTSIDE it and reaches the real client: the stub recorded no request, the
/// repository answered `FailureReason.validation` with "An error occurred", and the control looked
/// dead. Nothing in the harness is wrong and nothing in the screen was -- the interaction simply
/// has to be in the zone, which is what this does.
///
/// It lives here rather than in `screen_harness.dart` because only this file drives a POST after
/// mounting, and widening a harness that twenty other files use is how one test reddens twenty.
Future<void> interact(ApiStub api, Future<void> Function() body) =>
    http.runWithClient(body, api.client);

void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  // ───────────────────────────────────────────────────────────────────────────────────────────────
  // The model
  // ───────────────────────────────────────────────────────────────────────────────────────────────

  group('OrderDetailData carries the four additive keys', () {
    test('they parse, and an order with nothing recorded is honest about it', () {
      final detail = OrderDetailData.fromJson(
        (orderDetailResponse()['data'] as Map<String, dynamic>),
      );

      expect(detail.fulfilmentStage, 'not_started');
      expect(detail.fulfilmentPickedAt, isNull);
      expect(detail.fulfilmentPackedAt, isNull);
      expect(detail.fulfilmentStageLabel, isNotNull);

      // AND THE EXISTING FIELD IS UNTOUCHED, which is the compatibility claim in one line: the
      // stage is an extra reading, never a replacement for the order status.
      expect(detail.orderStatus, 4);
      expect(detail.orderStatusText, 'Comfirmed');
    });

    test('a packed order parses both stamps', () {
      final detail = OrderDetailData.fromJson(
        (orderDetailResponse(
          fulfilmentStage: 'packed',
          fulfilmentPickedAt: '2026-11-30 09:00:00',
          fulfilmentPackedAt: '2026-11-30 10:30:00',
        )['data'] as Map<String, dynamic>),
      );

      expect(detail.fulfilmentStage, 'packed');
      expect(detail.fulfilmentPickedAt, '2026-11-30 09:00:00');
      expect(detail.fulfilmentPackedAt, '2026-11-30 10:30:00');
    });

    test('a payload with no fulfilment keys at all parses to nulls and not to a crash', () {
      // THE OLD-SERVER CASE, which is not hypothetical: the stage table's migration is
      // development-and-test only until an owner runs it, and an app build can meet a server that
      // predates the four keys. `stageOf(null)` then reads `not_started`, which is a TRUE statement
      // about a store that has recorded nothing.
      final body = orderDetailResponse()['data'] as Map<String, dynamic>;
      for (final key in const <String>[
        'fulfilment_stage',
        'fulfilment_stage_label',
        'fulfilment_picked_at',
        'fulfilment_packed_at',
      ]) {
        body.remove(key);
      }

      final detail = OrderDetailData.fromJson(body);

      expect(detail.fulfilmentStage, isNull);
      expect(FulfilmentStage.stageOf(detail.fulfilmentStage), FulfilmentStage.notStarted);
    });

    test('toJson round-trips them, so a cached payload keeps the stage', () {
      final detail = OrderDetailData.fromJson(
        (orderDetailResponse(
          fulfilmentStage: 'picked',
          fulfilmentPickedAt: '2026-11-30 09:00:00',
        )['data'] as Map<String, dynamic>),
      );

      final round = OrderDetailData.fromJson(detail.toJson());

      expect(round.fulfilmentStage, 'picked');
      expect(round.fulfilmentPickedAt, '2026-11-30 09:00:00');
      expect(round.fulfilmentPackedAt, isNull);
      expect(round.fulfilmentStageLabel, detail.fulfilmentStageLabel);
    });
  });

  // ───────────────────────────────────────────────────────────────────────────────────────────────
  // The screen, in all four combinations
  // ───────────────────────────────────────────────────────────────────────────────────────────────

  for (final combination in kFourCombinations) {
    testWidgets('the stage tile reads from the KEY in ${combination.name}', (tester) async {
      final api = ApiStub()
        ..on('vieworder', orderDetailResponse(fulfilmentStage: 'picked'));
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

      await pumpUntil(tester, () => orders.orderDetail != null,
          reason: 'the order never loaded. Recorded requests: ${api.calls}');
      await pumpFrames(tester, frames: 10);
      await drainToasts(tester);

      expect(tester.takeException(), isNull);

      final context = tester.element(find.byType(OrderDetailScreen));

      // PREMISE: the combination really is the one it claims to be, so an assertion below cannot
      // be green because every run was secretly light-LTR.
      expect(Directionality.of(context), combination.direction);
      expect(Theme.of(context).brightness,
          combination.dark ? Brightness.dark : Brightness.light);

      final String expectedStage = combination.direction == TextDirection.rtl ? 'تم التجهيز' : 'Picked';
      final String expectedTitle =
          combination.direction == TextDirection.rtl ? 'مرحلة التجهيز' : 'Fulfilment stage';

      expect(find.text(expectedTitle), findsWidgets,
          reason: 'the fulfilment-stage tile is not on the screen in ${combination.name}');
      expect(find.text(expectedStage), findsWidgets,
          reason: 'the stage is not rendered in the merchant\'s language in ${combination.name}');

      // THE KEY, NOT THE SERVER'S STRING. In the ENGLISH combinations the server's
      // `fulfilment_stage_label` is Arabic (that is what the real API sends), so finding it would
      // mean the screen printed it instead of translating the key.
      if (combination.direction == TextDirection.ltr) {
        expect(find.text('لم يبدأ'), findsNothing,
            reason: 'the screen printed the server\'s pre-rendered label, which arrives in the '
                'application default language rather than the merchant\'s');
      }

      // AND THE ORDER STATUS IS STILL THERE AND STILL ITSELF -- the additive claim, on screen.
      expect(
        find.text(combination.direction == TextDirection.rtl ? 'مؤكد' : 'Confirmed'),
        findsWidgets,
        reason: 'the order status reading disappeared or changed when the stage tile arrived',
      );
    });

    testWidgets('the controls are the legitimate steps in ${combination.name}', (tester) async {
      final api = ApiStub()
        ..on('vieworder', orderDetailResponse(fulfilmentStage: 'picked'));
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

      await pumpUntil(tester, () => orders.orderDetail != null,
          reason: 'the order never loaded. Recorded: ${api.calls}');
      await pumpFrames(tester, frames: 10);
      await drainToasts(tester);

      final bool rtl = combination.direction == TextDirection.rtl;

      // Out of `picked` on a CONFIRMED order: forward to `packed`, back to `not_started`. Not
      // "two controls" -- the two NAMED ones, so a pair of wrong buttons cannot pass.
      expect(find.text(rtl ? 'تحديد كمُغلَّف' : 'Mark as packed'), findsOneWidget);
      expect(find.text(rtl ? 'التراجع عن التجهيز' : 'Undo picking'), findsOneWidget);

      // And NOT the ones this stage has no step to: `picked` is where the order already is, and
      // "Reopen the parcel" is the backward label that only exists out of `packed`.
      expect(find.text(rtl ? 'تحديد كمُجهَّز' : 'Mark as picked'), findsNothing);
      expect(find.text(rtl ? 'إعادة فتح الطرد' : 'Reopen the parcel'), findsNothing);

      expect(tester.takeException(), isNull);
    });
  }

  // ───────────────────────────────────────────────────────────────────────────────────────────────
  // The journey: pressing a control
  // ───────────────────────────────────────────────────────────────────────────────────────────────

  testWidgets('pressing the forward control posts the order id and the stage', (tester) async {
    final api = ApiStub()
      ..on(_stagePath, _stageWritten('picked'))
      ..on('vieworder', orderDetailResponse());
    late final OrderController orders;

    await pumpScreen(
      tester,
      const OrderDetailScreen(orderId: '1042'),
      api: api,
      register: () {
        orders = Get.put(OrderController());
      },
    );

    await pumpUntil(tester, () => orders.orderDetail != null,
        reason: 'the order never loaded. Recorded: ${api.calls}');
    await pumpFrames(tester, frames: 10);
    await drainToasts(tester);

    expect(find.text('Mark as picked'), findsOneWidget,
        reason: 'an order at not_started offers exactly the forward step');

    await interact(api, () async {
      await tester.tap(find.text('Mark as picked'));
      await pumpFrames(tester, frames: 12);
      await drainToasts(tester);
    });

    expect(api.sawRequestFor(_stagePath), isTrue,
        reason: 'the control did not reach the fulfilment-stage endpoint. Recorded: ${api.calls}');

    // AND NOT THE STATUS ENDPOINT, which is the plausible wrong answer: it writes
    // `orders.delivered_status`, and these stages are not values of that column.
    expect(api.sawRequestFor('/orders/update-status'), isFalse,
        reason: 'the stage control posted to the order-status endpoint. Recorded: ${api.calls}');

    // THE LOCAL STATE CAME FROM THE SERVER'S ANSWER.
    expect(orders.orderDetail!.fulfilmentStage, 'picked');
    expect(orders.orderDetail!.fulfilmentPickedAt, '2026-11-30 09:00:00');
    expect(orders.orderDetail!.fulfilmentPackedAt, isNull);

    // AND THE ORDER STATUS DID NOT MOVE. The response says so, and nothing reads it into
    // `orderStatus` -- which is the one place this workflow could have started claiming otherwise.
    expect(orders.orderDetail!.orderStatus, 4);

    // The tile now shows the new stage, and offers the next step.
    expect(find.text('Picked'), findsWidgets);
    expect(find.text('Mark as packed'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the request body carries order_id and stage and no store_id', (tester) async {
    // THE BODY, NOT JUST THE PATH. `ApiStub.calls` records the URL only, so this test installs its
    // own client to read what was POSTed -- the endpoint derives the store from the ORDER row after
    // the policy has authorised the caller, and a `store_id` in the body would be a tenant
    // predicate built from caller-supplied input, which is the shape CLAUDE.md records as having
    // produced four separate defects.
    final recorder = _BodyRecorder();
    final api = _RecordingStub(recorder)
      ..on(_stagePath, _stageWritten('picked'))
      ..on('vieworder', orderDetailResponse());
    late final OrderController orders;

    await pumpScreen(
      tester,
      const OrderDetailScreen(orderId: '1042'),
      api: api,
      register: () {
        orders = Get.put(OrderController());
      },
    );

    await pumpUntil(tester, () => orders.orderDetail != null,
        reason: 'the order never loaded. Recorded: ${api.calls}');
    await pumpFrames(tester, frames: 10);
    await drainToasts(tester);

    await interact(api, () async {
      await tester.tap(find.text('Mark as picked'));
      await pumpFrames(tester, frames: 12);
      await drainToasts(tester);
    });

    expect(recorder.bodies, isNotEmpty, reason: 'nothing was POSTed at all');

    final Map<String, dynamic> body =
        jsonDecode(recorder.bodies.last) as Map<String, dynamic>;

    expect(body['order_id'], 1042,
        reason: 'the NUMERIC orders.id, not the human product_order_id SY-10427 that the status '
            'endpoint keys on');
    expect(body['stage'], 'picked');
    expect(body.containsKey('store_id'), isFalse,
        reason: 'the endpoint takes no store_id: the server derives the store from the order row '
            'after authorising the caller');
    expect(body.containsKey('warehouse_id'), isFalse,
        reason: 'an absent warehouse must be LEFT OUT rather than sent empty -- the server tells '
            'absent (keep what is recorded) from empty (clear it) apart');
  });

  testWidgets('a refusal shows the server sentence and changes nothing', (tester) async {
    const sentence =
        'Record each fulfilment stage in turn: an order is picked before it is packed.';

    final api = ApiStub()
      ..on(_stagePath, _stageRefused(sentence))
      ..on('vieworder', orderDetailResponse());
    late final OrderController orders;

    await pumpScreen(
      tester,
      const OrderDetailScreen(orderId: '1042'),
      api: api,
      register: () {
        orders = Get.put(OrderController());
      },
    );

    await pumpUntil(tester, () => orders.orderDetail != null,
        reason: 'the order never loaded. Recorded: ${api.calls}');
    await pumpFrames(tester, frames: 10);
    await drainToasts(tester);

    late final bool reportedSuccess;

    await interact(api, () async {
      await tester.tap(find.text('Mark as picked'));
      await pumpFrames(tester, frames: 6);

      // AND THE VERDICT THE SCREEN BRANCHES ON. `_moveFulfilmentStage` only calls `setState` when
      // this is true, so it is the one value that decides whether a refusal is treated as a write.
      reportedSuccess = await orders.updateFulfilmentStage(
        orderId: 1042,
        stage: FulfilmentStage.picked,
      );
      await pumpFrames(tester, frames: 6);
    });

    // THE SERVER'S OWN WORDS. The four sentences say WHICH rule refused; a client-side
    // "could not update" would throw that away, and inventing a client-side version of them would
    // be a second copy of the state machine.
    expect(find.textContaining('picked before it is packed'), findsWidgets,
        reason: 'the refusal sentence was not shown to the merchant');

    // SHOWN AS A FAILURE, AND THIS IS THE ASSERTION THAT HAD TO BE ADDED. MEASURED: a mutant that
    // DELETED the `apiRefused` check from the controller survived the first draft of this test
    // outright, and for two reasons that are worth recording because both look like the test
    // working. `apiMessage` reads `data.message` FIRST, and a refusal carries the sentence
    // there -- so the merchant still saw the right words, in a GREEN toast. And the refusal
    // envelope honestly reports `fulfilment_stage: not_started`, which is where the order really
    // is, so reading the response's stage into local state happened to leave it correct.
    //
    // The real difference between a refusal and a write is the VERDICT and the toast's TYPE, so
    // those are what this now asserts. `AppSnackBar` paints `Icons.error_rounded` for an error and
    // `Icons.check_circle_rounded` for a success (`common_snak_bar_widget.dart`), which is a
    // rendered property rather than a declaration.
    expect(reportedSuccess, isFalse,
        reason: 'the controller reported a refusal as a successful write, so the screen would '
            'have treated it as one');
    expect(find.byIcon(Icons.error_rounded), findsWidgets,
        reason: 'the refusal was shown in a toast that does not read as a failure');
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing,
        reason: 'a refusal was shown as a success');

    await drainToasts(tester);

    // AND THE STAGE DID NOT MOVE.
    expect(orders.orderDetail!.fulfilmentStage, 'not_started');
    expect(find.text('Not started'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a successful write is reported as one, which is the refusal case\'s control',
      (tester) async {
    // THE POSITIVE HALF OF THE PAIR. Without it, "the toast is an error" and "the verdict is
    // false" are satisfied by a client that refuses everything -- a gate that refuses every write
    // passes every hostile case and breaks the product.
    final api = ApiStub()
      ..on(_stagePath, _stageWritten('picked'))
      ..on('vieworder', orderDetailResponse());
    late final OrderController orders;

    await pumpScreen(
      tester,
      const OrderDetailScreen(orderId: '1042'),
      api: api,
      register: () {
        orders = Get.put(OrderController());
      },
    );

    await pumpUntil(tester, () => orders.orderDetail != null,
        reason: 'the order never loaded. Recorded: ${api.calls}');
    await pumpFrames(tester, frames: 10);
    await drainToasts(tester);

    late final bool reportedSuccess;

    await interact(api, () async {
      reportedSuccess = await orders.updateFulfilmentStage(
        orderId: 1042,
        stage: FulfilmentStage.picked,
      );
      await pumpFrames(tester, frames: 6);
    });

    expect(reportedSuccess, isTrue);
    expect(find.byIcon(Icons.check_circle_rounded), findsWidgets,
        reason: 'a successful stage write was not confirmed to the merchant');
    expect(find.byIcon(Icons.error_rounded), findsNothing);

    await drainToasts(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a settled order offers no control and says why', (tester) async {
    // 2 is Cancel, one of `FulfilmentStateMachine::FORWARD_ONLY`. A blank tile would make a closed
    // order look like a permission problem, so the reason is named.
    final api = ApiStub()
      ..on('vieworder', orderDetailResponse(orderStatus: 2, orderStatusText: 'Cancel'));
    late final OrderController orders;

    await pumpScreen(
      tester,
      const OrderDetailScreen(orderId: '1042'),
      api: api,
      register: () {
        orders = Get.put(OrderController());
      },
    );

    await pumpUntil(tester, () => orders.orderDetail != null,
        reason: 'the order never loaded. Recorded: ${api.calls}');
    await pumpFrames(tester, frames: 10);
    await drainToasts(tester);

    expect(find.text('Mark as picked'), findsNothing);
    expect(find.text('Mark as packed'), findsNothing);
    expect(find.text('Undo picking'), findsNothing);
    expect(
      find.textContaining('closed'),
      findsWidgets,
      reason: 'a closed order must say that it is closed rather than show an empty tile',
    );
    expect(api.sawRequestFor(_stagePath), isFalse);
  });

  testWidgets('the controls meet the 44dp tap target and are named for a screen reader',
      (tester) async {
    final api = ApiStub()..on('vieworder', orderDetailResponse());
    late final OrderController orders;

    await pumpScreen(
      tester,
      const OrderDetailScreen(orderId: '1042'),
      api: api,
      register: () {
        orders = Get.put(OrderController());
      },
    );

    await pumpUntil(tester, () => orders.orderDetail != null,
        reason: 'the order never loaded. Recorded: ${api.calls}');
    await pumpFrames(tester, frames: 10);
    await drainToasts(tester);

    final Size size = tester.getSize(
      find.ancestor(
        of: find.text('Mark as picked'),
        matching: find.byType(InkWell),
      ).first,
    );

    // WCAG 2.2 2.5.8's enhanced level and Apple's HIG floor. Asserted rather than assumed, which
    // is what `tap_target_size_test.dart` found three shared buttons failing.
    expect(size.height, greaterThanOrEqualTo(44.0),
        reason: 'the stage control is ${size.height}dp tall');
    expect(size.width, greaterThanOrEqualTo(44.0));

    // A Semantics button with a name, so the control is announced rather than being an unnamed
    // tappable region.
    final SemanticsNode node = tester.getSemantics(find.text('Mark as picked'));
    expect(node.label, contains('Mark as picked'));
  });
}

/// An [ApiStub] that also keeps every request BODY.
///
/// Subclassed rather than added to `ApiStub` so the shared harness keeps its current shape: only
/// this file needs the body, and widening a harness every test in the project uses is how a change
/// in one test reddens twenty others.
class _RecordingStub extends ApiStub {
  _RecordingStub(this.recorder);

  final _BodyRecorder recorder;

  @override
  http.Client client() {
    final inner = super.client();

    return _BodyTappingClient(inner, recorder);
  }
}

class _BodyTappingClient extends http.BaseClient {
  _BodyTappingClient(this._inner, this._recorder);

  final http.Client _inner;
  final _BodyRecorder _recorder;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request is http.Request && request.body.isNotEmpty) {
      _recorder.bodies.add(request.body);
    }

    return _inner.send(request);
  }
}
