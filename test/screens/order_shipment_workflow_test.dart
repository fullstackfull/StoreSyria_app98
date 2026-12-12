// `INV-008` -- THE MERCHANT'S SHIPMENT WORKFLOW, DRIVEN ON THE REAL SCREEN AND THE REAL SHEET.
// =================================================================================================
//
// The owner's ruling of 2026-12-05 asks for *"the intended merchant-facing workflow"* and for
// *"Flutter parity where required by the original plan"* (§04-D: «شحنات جزئية ومستودعات متعددة»).
// This file is that verification by EXECUTION: it mounts `OrderDetailScreen` against a stubbed
// `api/admin/vieworder`, reads what the server sent, presses the controls, opens the record sheet,
// types into it, and asserts what went on the wire and what the merchant was shown.
//
// ── WHY A PRESS AND A POST, AND NOT A WIDGET-TREE INSPECTION ────────────────────────────────────
//
// The shapes a false green takes here are specific, and every one of them has been measured in this
// repository:
//
//   * A PANEL CAN RENDER THE RIGHT WORDS FROM THE WRONG SOURCE. The admin API never runs
//     `SetLocate`, so `shipment_fulfilment_label` arrives in the APPLICATION default language, not
//     the merchant's. The fixture's label is deliberately ARABIC in every combination, so an
//     English run that shows it is showing the defect rather than the feature.
//   * A CONTROL CAN EXIST AND POST NOTHING, OR POST TO THE WRONG DOOR. `/orders/update-status` is
//     the plausible wrong answer -- it writes `orders.delivered_status`, which `INV-008` must never
//     touch -- so the PATH and the BODY are both asserted.
//   * A REFUSAL CAN BE SHOWN AS A SUCCESS. The server refuses at HTTP **200** with `status: 0`
//     (`ApiResponser::error()`), so a refusal lands in `onSuccess` and only `apiRefused` tells it
//     apart. A 401 would force the shipped app to log the merchant out, which is why the server
//     answers 403 for an unauthorised merchant and 200 for every refusal.
//   * A STEPPER CAN LET A MERCHANT ASK FOR MORE THAN REMAINS. The real bound is the server's, under
//     a row lock, and is proved on MariaDB by `verify-inv008-shipment-migrations-on-mysql.php` with
//     two processes racing one order. What is asserted HERE is the affordance: the plus control
//     stops at the server's own `remaining`, so the common case never spends a refusal.
//
// ── WHAT IS NOT CLAIMED ─────────────────────────────────────────────────────────────────────────
//
// There is no Android SDK in this environment, so nothing here is device or build evidence. These
// are widget tests on the Flutter test binding at the app's own 360x800 design size.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/model/order_detail_model.dart';
import 'package:store_go_app/core/model/order_shipment.dart';
import 'package:store_go_app/view/new_widgets/order_shipment_bottom_sheet.dart';
import 'package:store_go_app/view/screen/order_screen/order_detail_screen.dart';

import '../support/golden_harness.dart';
import '../support/nested_fixtures.dart';
import '../support/screen_harness.dart';

/// The two endpoints, spelled once each. These are `API.recordOrderShipmentUrl` and
/// `API.updateOrderShipmentStateUrl`; `test/contract/endpoint_contract_test.dart` pins the constants
/// themselves, and these literals are what makes this file fail if a screen starts posting
/// somewhere else entirely.
const String _recordPath = '/orders/shipment';
const String _statePath = '/orders/shipment-state';

/// The door `INV-008` must never reach: it writes `orders.delivered_status`.
const String _statusPath = '/orders/update-status';

/// The seven keys `ShipmentPayload::forOrder()` adds to `vieworder`, in the server's own shapes.
///
/// `shipment_fulfilment_label` IS ARABIC HERE ON PURPOSE -- that is what the real API sends, for the
/// reason the fixture's own ORD-008 note records.
Map<String, dynamic> _shipmentBlock({
  String fulfilment = 'partially_shipped',
  int remaining = 2,
  String reconciliation = 'agrees',
  String reconciliationLabel = 'The order status and the recorded shipments agree.',
  List<Map<String, dynamic>>? shipments,
  List<Map<String, dynamic>>? lines,
}) =>
    <String, dynamic>{
      'shipment_fulfilment': fulfilment,
      'shipment_fulfilment_label': 'مشحونة جزئياً',
      'shipment_remaining': remaining,
      'shipment_reconciliation': reconciliation,
      'shipment_reconciliation_label': reconciliationLabel,
      'shipments': shipments ?? <Map<String, dynamic>>[_parcel()],
      'shipment_lines': lines ?? <Map<String, dynamic>>[_line()],
    };

Map<String, dynamic> _parcel({
  int id = 7,
  String reference = 'SH-1042-1',
  String state = 'dispatched',
  String? dispatchedAt = '2026-12-05 09:10:00',
  String? deliveredAt,
  String? cancelledAt,
}) =>
    <String, dynamic>{
      'id': id,
      'reference': reference,
      'carrier': 'Al-Furat Express',
      'tracking_number': 'AF-99881',
      'state': state,
      'state_label': 'تمّ الإرسال',
      'warehouse_id': 0,
      'dispatched_at': dispatchedAt,
      'delivered_at': deliveredAt,
      'cancelled_at': cancelledAt,
      'notes': null,
      'created_at': '2026-12-05 09:00:00',
      'lines': <Map<String, dynamic>>[
        <String, dynamic>{
          'line_key': '0',
          'product_id': 31,
          'variant_id': 0,
          'quantity': 1,
        },
      ],
    };

Map<String, dynamic> _line({
  String lineKey = '0',
  String name = 'Olive oil 1L',
  int ordered = 3,
  int withdrawn = 0,
  int shipped = 1,
  int remaining = 2,
}) =>
    <String, dynamic>{
      'line_key': lineKey,
      'product_id': 31,
      'variant_id': 0,
      'name': name,
      'ordered': ordered,
      'withdrawn': withdrawn,
      'shipped': shipped,
      'remaining': remaining,
    };

/// `vieworder` with the shipment block merged into `data`.
///
/// MERGED HERE RATHER THAN ADDED TO `orderDetailResponse` ITSELF. `nested_fixtures.dart` is read by
/// more than twenty files and seven lanes are editing this repository at once; widening a shared
/// fixture is how one test reddens twenty, which is the judgement `screen_harness.dart`'s own note
/// records for the harness.
Map<String, dynamic> _orderWithShipments({
  Map<String, dynamic>? block,
  int orderStatus = 4,
}) {
  final response = orderDetailResponse(orderStatus: orderStatus);
  final data = response['data'] as Map<String, dynamic>;

  data.addAll(block ?? _shipmentBlock());

  return response;
}

/// A successful state move, in the server's envelope — the shape `shipmentPosition()` returns.
Map<String, dynamic> _stateMoved(String state) => <String, dynamic>{
      'status': 1,
      'message': 'successfull',
      'data': <String, dynamic>{
        'message': 'Shipment updated.',
        'order_id': 1042,
        'product_order_id': 'SY-10427',
        // THE TWO KEYS THAT SAY THE ORDER STATUS DID NOT MOVE.
        'order_status': 4,
        'order_status_key': 'confirmed',
        ..._shipmentBlock(
          shipments: <Map<String, dynamic>>[
            _parcel(state: state, deliveredAt: '2026-12-05 11:00:00'),
          ],
        ),
      },
    };

/// A successful record, with the position the server recomputed.
Map<String, dynamic> _recorded() => <String, dynamic>{
      'status': 1,
      'message': 'successfull',
      'data': <String, dynamic>{
        'message': 'Shipment recorded.',
        'order_id': 1042,
        'product_order_id': 'SY-10427',
        'shipment_id': 9,
        'order_status': 4,
        'order_status_key': 'confirmed',
        ..._shipmentBlock(
          fulfilment: 'fully_shipped',
          remaining: 0,
          shipments: <Map<String, dynamic>>[
            _parcel(),
            _parcel(id: 9, reference: 'SH-1042-2', state: 'draft', dispatchedAt: null),
          ],
          lines: <Map<String, dynamic>>[_line(shipped: 3, remaining: 0)],
        ),
      },
    };

/// A refusal, in the shape `ApiResponser::error()` produces: HTTP **200**, `status: 0`, sentence in
/// `data.message` — **and the current position beside it**.
///
/// THE POSITION IS PART OF THE REFUSAL, AND THE FIRST DRAFT OF THIS FIXTURE LEFT IT OUT. Both
/// handlers answer `['message' => ...] + $this->shipmentPosition($order, $shipments)`, so a refused
/// caller is told what the order really has left — which is the only thing that lets a merchant fix
/// their own entry. Omitting it made the payload UNREADABLE, so `_adoptShipmentPosition`'s parse
/// guard refused it and the test could not tell an adopted refusal from a rejected one. The
/// mutation roster measured that: row 17 SURVIVED against a payload the server never sends.
Map<String, dynamic> _refused(String sentence) => <String, dynamic>{
      'status': 0,
      'message': 'fail',
      'data': <String, dynamic>{
        'message': sentence,
        ..._shipmentBlock(),
      },
    };

/// An [ApiStub] that also keeps the REQUEST BODIES.
///
/// `ApiStub.calls` records method, path and query and deliberately not the body, so a test that
/// asserts a `store_id` is absent cannot use it. The forwarding copy and the reason for it are
/// `cod_collection_workflow_test.dart`'s measurement, reproduced because that class is private to
/// that file.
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

      /// A COPY, NOT THE REQUEST ITSELF: `MockClient.send` FINALIZES what it is given, and a
      /// finalized `Request` cannot be sent again.
      final http.Request forwarded = http.Request(request.method, request.url)
        ..bodyBytes = request.bodyBytes
        ..followRedirects = request.followRedirects
        ..maxRedirects = request.maxRedirects
        ..persistentConnection = request.persistentConnection;

      forwarded.headers.addAll(request.headers);

      return http.Response.fromStream(await inner.send(forwarded));
    });
  }

  Map<String, dynamic> bodyFor(String fragment) {
    final matches = posted.where((p) => p.path.contains(fragment));

    if (matches.isEmpty) {
      fail('nothing was POSTed to a path containing "$fragment". Posted: '
          '${posted.map((p) => p.path).toList()}');
    }

    return jsonDecode(matches.last.body) as Map<String, dynamic>;
  }
}

/// Run an interaction inside the stub's zone.
///
/// `pumpScreen` installs the `MockClient` with `http.runWithClient` and that zone ENDS when it
/// returns, so a tap dispatched afterwards reaches the real client and the control looks dead.
Future<void> interact(ApiStub api, Future<void> Function() body) =>
    http.runWithClient(body, api.client);

/// Mount the order screen and wait for the detail to land.
Future<OrderController> _mount(
  WidgetTester tester,
  ApiStub api, {
  GoldenCombination combination = const GoldenCombination(
    'light-ltr',
    dark: false,
    direction: TextDirection.ltr,
  ),
}) async {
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

  return orders;
}

/// A bare host, whose only job is to hand the top-level sheet function a `BuildContext`.
///
/// THE CHEAPEST SURFACE THAT IS STILL THE REAL ONE. An earlier draft of the COD file mounted the
/// 2,500-line order screen and hunted an icon that appears on two badges, so `.first` opened the
/// wrong sheet and every case failed looking for a control never on screen. Driving the function is
/// the same code path with none of that guesswork.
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

/// Whether the `Semantics` wrapping [control] reports itself as enabled.
///
/// READ FROM THE SEMANTICS AND NOT FROM `InkWell.onTap`, because the semantics are what a screen
/// reader announces and a control that is visually faded while still announcing itself as enabled is
/// a defect this repository has measured before. `excludeSemantics` means the explicit node is the
/// only one, so there is exactly one to read.
bool _semanticsEnabled(WidgetTester tester, Finder control) {
  final Finder semantics =
      find.ancestor(of: control, matching: find.byType(Semantics)).first;

  return tester.widget<Semantics>(semantics).properties.enabled ?? false;
}

/// The `EditableText` inside the field carrying [key] — `enterText` needs the editable itself, and
/// the `Key` sits on `AppTextField`, a wrapper.
Finder _field(String key) => find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byType(EditableText),
    );

void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  // ───────────────────────────────────────────────────────────────────────────────────────────────
  // The payload
  // ───────────────────────────────────────────────────────────────────────────────────────────────

  group('OrderDetailData carries the shipment position', () {
    test('it parses, and ORD-008 and the order status are untouched beside it', () {
      final detail = OrderDetailData.fromJson(
          _orderWithShipments()['data'] as Map<String, dynamic>);

      expect(detail.shipments.fulfilment, 'partially_shipped');
      expect(detail.shipments.remaining, 2);
      expect(detail.shipments.shipments, hasLength(1));
      expect(detail.shipments.lines.single.remaining, 2);

      // THE ADDITIVE CLAIM IN THREE LINES: the shipment block is an extra reading and never a
      // replacement. ORD-008's stage and the order status both survive it.
      expect(detail.orderStatus, 4);
      expect(detail.orderStatusText, 'Comfirmed');
      expect(detail.fulfilmentStage, 'not_started');
    });

    test('an order from a server with no shipment tables reads unreadable', () {
      // NOT HYPOTHETICAL: the migrations are development-and-test only until an owner authorises
      // them, and a server with the tables absent answers without these keys.
      final detail = OrderDetailData.fromJson(
          orderDetailResponse()['data'] as Map<String, dynamic>);

      expect(detail.shipments.readable, isFalse);
      expect(detail.shipments.canShipMore, isFalse);
      // AND THE ORDER STILL PARSED, which is the whole point of failing closed rather than throwing.
      expect(detail.orderStatus, 4);
    });
  });

  // ───────────────────────────────────────────────────────────────────────────────────────────────
  // The panel, in all four combinations
  // ───────────────────────────────────────────────────────────────────────────────────────────────

  for (final combination in kFourCombinations) {
    testWidgets('the shipments panel reads from the KEY in ${combination.name}',
        (tester) async {
      final api = ApiStub()..on('vieworder', _orderWithShipments());

      await _mount(tester, api, combination: combination);

      expect(tester.takeException(), isNull);

      final context = tester.element(find.byType(OrderDetailScreen));

      // PREMISE: the combination really is the one it claims to be, so nothing below can be green
      // because every run was secretly light-LTR.
      expect(Directionality.of(context), combination.direction);
      expect(Theme.of(context).brightness,
          combination.dark ? Brightness.dark : Brightness.light);

      final bool rtl = combination.direction == TextDirection.rtl;

      expect(find.byKey(const Key('shipments-tile')), findsOneWidget,
          reason: 'the shipments panel is not on the screen in ${combination.name}');

      expect(find.text(rtl ? 'الشحنات' : 'Shipments'), findsWidgets);
      expect(find.text(rtl ? 'مشحونة جزئياً' : 'Partially shipped'), findsWidgets,
          reason: 'the fulfilment reading is not in the merchant\'s language');

      // THE KEY, NOT THE SERVER'S STRING. In ENGLISH the server's own label is Arabic (that is what
      // the real API sends), so finding it in an English run would mean the panel printed it.
      if (!rtl) {
        final Finder serverLabel = find.descendant(
          of: find.byKey(const Key('shipments-tile')),
          matching: find.text('مشحونة جزئياً'),
        );
        expect(serverLabel, findsNothing,
            reason: 'the panel printed the server\'s pre-rendered label, which arrives in the '
                'application default language rather than the merchant\'s');
      }

      // ORD-008'S TILE IS STILL THERE: *"preserve existing ORD-008 functionality"*, on screen.
      expect(find.text(rtl ? 'مرحلة التجهيز' : 'Fulfilment stage'), findsWidgets,
          reason: 'the fulfilment-stage tile disappeared when the shipments panel arrived');

      // AND SO IS THE ORDER STATUS.
      expect(find.text(rtl ? 'مؤكد' : 'Confirmed'), findsWidgets);

      // P02-XC-02 EVIDENCE. `captureScreen` writes only when `SS_CAPTURE_DIR` is set, so an
      // ordinary run photographs nothing and commits nothing; the capture run is
      // `SS_CAPTURE_DIR=<dir> flutter test test/screens/`.
      //
      // A CAPTURE RATHER THAN A `kNoCaptureWithReason` ENTRY, which the ORD-008 workflow file next
      // door chose for itself. The difference is that this case mounts the WHOLE order screen in
      // all four combinations with a populated shipment position, so a picture of it IS the
      // evidence for the panel -- the parcel card, the per-line figures, the reconciliation notice
      // and the record control, in Arabic RTL and English LTR, light and dark. The ORD-008 file's
      // reason does not transfer, so neither does its disposition.
      await captureScreen(
          tester, captureName('flutter-order-shipments', combination));
    });

    testWidgets('the parcel controls are the legitimate steps in ${combination.name}',
        (tester) async {
      final api = ApiStub()..on('vieworder', _orderWithShipments());

      await _mount(tester, api, combination: combination);

      final bool rtl = combination.direction == TextDirection.rtl;

      // Out of `dispatched`: deliver or cancel. Not "two controls" -- the two NAMED ones, so a pair
      // of wrong buttons cannot pass.
      expect(find.text(rtl ? 'تعليمها كمُسلَّمة' : 'Mark as delivered'), findsOneWidget);
      expect(find.text(rtl ? 'إلغاء الشحنة' : 'Cancel the shipment'), findsOneWidget);

      // AND NOT A SECOND DISPATCH: `dispatched -> dispatched` is not a move, and the server refuses
      // it with "The shipment is already in that state."
      expect(find.text(rtl ? 'تعليمها كمُرسَلة' : 'Mark as dispatched'), findsNothing);

      expect(tester.takeException(), isNull);
    });
  }

  // ───────────────────────────────────────────────────────────────────────────────────────────────
  // Divergence: the half that makes the two unable to disagree SILENTLY
  // ───────────────────────────────────────────────────────────────────────────────────────────────

  testWidgets('an agreeing order prints NO reconciliation notice', (tester) async {
    final api = ApiStub()..on('vieworder', _orderWithShipments());

    await _mount(tester, api);

    // A NOTICE THAT FIRES ON THE HAPPY PATH IS ONE NOBODY READS BY THE SECOND WEEK. The server's
    // `reconcile()` gained a `departed_shipments` parameter for exactly this, after the API contract
    // assertion caught a DRAFT parcel being reported as a divergence on a confirmed order.
    expect(find.byKey(const Key('shipment-reconciliation')), findsNothing);
  });

  testWidgets('a diverging order prints the SERVER\'s sentence', (tester) async {
    const String sentence =
        'This order is marked delivered while some units are on no shipment.';

    final api = ApiStub()
      ..on(
        'vieworder',
        _orderWithShipments(
          block: _shipmentBlock(
            reconciliation: 'delivered_while_units_remain_unshipped',
            reconciliationLabel: sentence,
          ),
        ),
      );

    await _mount(tester, api);

    expect(find.byKey(const Key('shipment-reconciliation')), findsOneWidget);
    expect(find.text(sentence), findsOneWidget,
        reason: 'the panel showed its own words for a verdict whose vocabulary is a product '
            'decision in flight, so a client copy would be the version that goes stale');
  });

  testWidgets('a server with no shipment record says so, and offers no record control',
      (tester) async {
    final api = ApiStub()..on('vieworder', orderDetailResponse());

    await _mount(tester, api);

    expect(find.byKey(const Key('shipment-unreadable')), findsOneWidget);

    // AND NO CONTROL. A button that posts to an endpoint this installation does not have is a
    // round trip spent to be told "Shipments are not available on this installation yet."
    expect(find.byKey(const Key('shipment-record-button')), findsNothing);
    expect(find.byKey(const Key('shipment-remaining')), findsNothing);
  });

  // ───────────────────────────────────────────────────────────────────────────────────────────────
  // The journey: moving a parcel's state
  // ───────────────────────────────────────────────────────────────────────────────────────────────

  testWidgets('pressing deliver posts the order id, the shipment id and the state',
      (tester) async {
    final api = BodyRecordingStub()
      ..on(_statePath, _stateMoved('delivered'))
      ..on('vieworder', _orderWithShipments());

    final orders = await _mount(tester, api);

    await interact(api, () async {
      await tester.tap(find.text('Mark as delivered'));
      await pumpFrames(tester, frames: 12);
      await drainToasts(tester);
    });

    expect(api.sawRequestFor(_statePath), isTrue,
        reason: 'the control did not reach the shipment-state endpoint. Recorded: ${api.calls}');

    // AND NOT THE STATUS DOOR, which is the plausible wrong answer: it writes
    // `orders.delivered_status`, and `INV-008` must never move that column.
    expect(api.sawRequestFor(_statusPath), isFalse,
        reason: 'the shipment control posted to the order-status endpoint. Recorded: ${api.calls}');

    final body = api.bodyFor('shipment-state');

    expect(body['order_id'], 1042);
    expect(body['shipment_id'], 7);
    expect(body['state'], 'delivered');

    // NO store_id ON THE WIRE: the server derives the store from the ORDER row after the policy has
    // authorised the caller.
    expect(body.containsKey('store_id'), isFalse);

    // THE LOCAL STATE CAME FROM THE SERVER'S ANSWER, not from an optimistic local edit.
    expect(orders.orderDetail!.shipments.shipments.single.state, 'delivered');
    expect(orders.orderDetail!.shipments.shipments.single.deliveredAt,
        '2026-12-05 11:00:00');

    // AND THE ORDER STATUS DID NOT MOVE.
    expect(orders.orderDetail!.orderStatus, 4);
  });

  testWidgets('a refusal is reported as a refusal, not as a success', (tester) async {
    // THE VERDICT, NOT ONLY THE SCREEN. `ApiResponser::error()` answers HTTP **200** with
    // `status: 0`, so a refusal lands in `onSuccess` and ONLY `apiRefused` tells it apart. The
    // controller's own comment records this as a measured defect for `updateOrderStatus`.
    //
    // AND THE REFUSAL CARRIES A READABLE POSITION, so the parse guard inside
    // `_adoptShipmentPosition` cannot stand in for the refusal check: a screen reading this payload
    // as a success would show a success toast and tell the merchant the move was made.
    const String sentence = 'A shipment cannot go from Delivered to Dispatched.';

    final api = BodyRecordingStub()
      ..on(_statePath, _refused(sentence))
      ..on('vieworder', _orderWithShipments());

    final orders = await _mount(tester, api);

    late bool verdict;

    await interact(api, () async {
      verdict = await orders.updateOrderShipmentState(
        orderId: 1042,
        shipmentId: 7,
        state: 'dispatched',
      );
      await pumpFrames(tester, frames: 12);
      await drainToasts(tester);
    });

    expect(verdict, isFalse,
        reason: 'the controller reported a refused move as a success, so the screen would tell '
            'the merchant the parcel moved');
    expect(orders.orderDetail!.shipments.shipments.single.state, 'dispatched');
  });

  testWidgets('an illegal move is refused at HTTP 200 and nothing is adopted', (tester) async {
    const String sentence = 'A shipment cannot go from Delivered to Dispatched.';

    final api = BodyRecordingStub()
      ..on(_statePath, _refused(sentence))
      ..on('vieworder', _orderWithShipments());

    final orders = await _mount(tester, api);

    await interact(api, () async {
      await tester.tap(find.text('Mark as delivered'));
      await pumpFrames(tester, frames: 12);
      await drainToasts(tester);
    });

    // THE REFUSAL LANDS IN `onSuccess` -- HTTP 200 with `status: 0` -- so only `apiRefused` tells it
    // apart. A screen that adopted this payload would show a delivered parcel the server refused to
    // deliver.
    expect(orders.orderDetail!.shipments.shipments.single.state, 'dispatched');
    expect(orders.orderDetail!.shipments.shipments.single.deliveredAt, isNull);
    expect(tester.takeException(), isNull);
  });

  // ───────────────────────────────────────────────────────────────────────────────────────────────
  // The journey: recording a parcel
  // ───────────────────────────────────────────────────────────────────────────────────────────────

  testWidgets('the record control opens the sheet from the order screen', (tester) async {
    final api = ApiStub()..on('vieworder', _orderWithShipments());

    await _mount(tester, api);

    expect(find.byKey(const Key('shipment-record-button')), findsOneWidget);

    await interact(api, () async {
      await tester.tap(find.byKey(const Key('shipment-record-button')));
      await pumpFrames(tester, frames: 14);
    });

    expect(find.byKey(const Key('shipment-submit')), findsOneWidget,
        reason: 'the record sheet did not open');
    expect(find.byKey(const Key('shipment-line-0')), findsOneWidget);
  });

  testWidgets('choosing units and submitting posts the line key and the quantity',
      (tester) async {
    final api = BodyRecordingStub()..on(_recordPath, _recorded());

    final host = await _bareHost(tester, api);

    await interact(api, () async {
      showOrderShipmentSheet(
        context: host,
        orderId: 1042,
        position: ShipmentPosition.fromJson(_shipmentBlock()),
      );
      await pumpFrames(tester, frames: 14);

      // TWO UNITS OF THE ONE LINE THAT HAS TWO LEFT.
      await tester.tap(find.byKey(const Key('shipment-plus-0')));
      await pumpFrames(tester, frames: 4);
      await tester.tap(find.byKey(const Key('shipment-plus-0')));
      await pumpFrames(tester, frames: 4);

      await tester.enterText(_field('shipment-reference-field'), 'SH-1042-9');
      await tester.enterText(_field('shipment-carrier-field'), 'Al-Furat');
      await pumpFrames(tester, frames: 4);

      await tester.tap(find.byKey(const Key('shipment-submit')));
      await pumpFrames(tester, frames: 14);
      await drainToasts(tester);
    });

    final body = api.bodyFor('shipment');

    expect(body['order_id'], 1042);

    // THE LINE KEY IS THE ORDER'S OWN KEY, NOT AN INDEX. A returned line can be absent from the
    // figures while its neighbours keep their keys, so a position is not an identity.
    expect(body['lines'], <String, dynamic>{'0': 2});

    expect(body['reference'], 'SH-1042-9');
    expect(body['carrier'], 'Al-Furat');
    expect(body.containsKey('tracking_number'), isFalse,
        reason: 'a blank optional field was sent as an empty string; absent means "generate one"');
    expect(body.containsKey('store_id'), isFalse);

    // AND THE SHEET CLOSED on success.
    expect(find.byKey(const Key('shipment-submit')), findsNothing);
  });

  testWidgets('the plus control stops at the server\'s own remaining', (tester) async {
    final api = BodyRecordingStub()..on(_recordPath, _recorded());

    final host = await _bareHost(tester, api);

    await interact(api, () async {
      showOrderShipmentSheet(
        context: host,
        orderId: 1042,
        position: ShipmentPosition.fromJson(
          _shipmentBlock(lines: <Map<String, dynamic>>[_line(remaining: 2)]),
        ),
      );
      await pumpFrames(tester, frames: 14);

      // FOUR PRESSES AGAINST A LINE WITH TWO LEFT.
      for (int i = 0; i < 4; i++) {
        await tester.tap(find.byKey(const Key('shipment-plus-0')));
        await pumpFrames(tester, frames: 3);
      }

      await tester.tap(find.byKey(const Key('shipment-submit')));
      await pumpFrames(tester, frames: 14);
      await drainToasts(tester);
    });

    // THE AFFORDANCE, NOT THE BOUND. The real bound is the server's, recomputed under a row lock
    // and proved on MariaDB with two processes racing one order. What this asserts is that the
    // common case never spends a refusal: a merchant cannot ask for three of a two-unit remainder.
    expect(api.bodyFor('shipment')['lines'], <String, dynamic>{'0': 2});
  });

  testWidgets('the plus control is DISABLED at the ceiling, which is the mechanism',
      (tester) async {
    // MEASURED BY THE MUTATION ROSTER, AND THE REASON THIS CASE EXISTS. Row 8 of
    // `tool/mutate_inv008_shipments.py` removed the clamp inside `_change` and the case above
    // stayed GREEN -- correctly, because the third tap lands on a DISABLED control and never
    // reaches the handler. So the case above was measuring the right OUTCOME through a mechanism it
    // did not name, and deleting the disabled state would have been invisible to it.
    //
    // This asserts the mechanism directly, through the semantics the screen reader reads rather
    // than through the private widget state: `enabled: chosen < line.remaining`.
    final api = ApiStub();
    final host = await _bareHost(tester, api);

    showOrderShipmentSheet(
      context: host,
      orderId: 1042,
      position: ShipmentPosition.fromJson(
        _shipmentBlock(lines: <Map<String, dynamic>>[_line(remaining: 1)]),
      ),
    );
    await pumpFrames(tester, frames: 14);

    final Finder plus = find.byKey(const Key('shipment-plus-0'));
    final Finder minus = find.byKey(const Key('shipment-minus-0'));

    // AT ZERO: the plus is live and the minus is not -- a control that takes a unit out of an
    // empty parcel is a control that does nothing.
    expect(_semanticsEnabled(tester, plus), isTrue);
    expect(_semanticsEnabled(tester, minus), isFalse);

    await tester.tap(plus);
    await pumpFrames(tester, frames: 4);

    // AT THE CEILING of a one-unit remainder: the plus is dead, the minus is live.
    expect(_semanticsEnabled(tester, plus), isFalse,
        reason: 'the plus control is still live at the line\'s remaining, so a merchant can ask '
            'for more than the order has left');
    expect(_semanticsEnabled(tester, minus), isTrue);
  });

  testWidgets('a line with nothing left gets no stepper at all', (tester) async {
    final api = ApiStub();

    final host = await _bareHost(tester, api);

    showOrderShipmentSheet(
      context: host,
      orderId: 1042,
      position: ShipmentPosition.fromJson(
        _shipmentBlock(
          remaining: 1,
          lines: <Map<String, dynamic>>[
            _line(shipped: 3, remaining: 0),
            _line(lineKey: '1', name: 'Soap', ordered: 1, shipped: 0, remaining: 1),
          ],
        ),
      ),
    );
    await pumpFrames(tester, frames: 14);

    expect(find.byKey(const Key('shipment-line-0')), findsNothing,
        reason: 'a fully shipped line was offered a quantity control');
    expect(find.byKey(const Key('shipment-line-1')), findsOneWidget);
  });

  testWidgets('an empty parcel posts NOTHING and the sheet stays open', (tester) async {
    final api = BodyRecordingStub()..on(_recordPath, _recorded());

    final host = await _bareHost(tester, api);

    await interact(api, () async {
      showOrderShipmentSheet(
        context: host,
        orderId: 1042,
        position: ShipmentPosition.fromJson(_shipmentBlock()),
      );
      await pumpFrames(tester, frames: 14);

      await tester.tap(find.byKey(const Key('shipment-submit')));
      await pumpFrames(tester, frames: 14);
      await drainToasts(tester);
    });

    // THE SERVER REFUSES AN EMPTY PARCEL BY NAME, but its sentence is about a form it cannot see,
    // and a merchant who pressed Record with nothing selected is reading an error about their own
    // omission in the wrong place. So the sheet catches it, and spends no request.
    expect(api.posted.where((p) => p.path.contains('shipment')), isEmpty);
    expect(find.byKey(const Key('shipment-submit')), findsOneWidget);
    expect(find.byKey(const Key('shipment-chosen-summary')), findsOneWidget);
  });

  testWidgets('a refusal keeps the sheet open with the merchant\'s entry intact',
      (tester) async {
    final api = BodyRecordingStub()
      ..on(_recordPath,
          _refused('That is more than this order has left to ship. Nothing was recorded.'));

    final host = await _bareHost(tester, api);

    await interact(api, () async {
      showOrderShipmentSheet(
        context: host,
        orderId: 1042,
        position: ShipmentPosition.fromJson(_shipmentBlock()),
      );
      await pumpFrames(tester, frames: 14);

      await tester.tap(find.byKey(const Key('shipment-plus-0')));
      await pumpFrames(tester, frames: 4);

      await tester.enterText(_field('shipment-reference-field'), 'SH-1042-9');
      await pumpFrames(tester, frames: 4);

      await tester.tap(find.byKey(const Key('shipment-submit')));
      await pumpFrames(tester, frames: 14);
      await drainToasts(tester);
    });

    // THE SHEET STAYS, so the entry is still in front of the merchant to correct. Closing it would
    // make them re-pick every line to act on the server's message.
    expect(find.byKey(const Key('shipment-submit')), findsOneWidget);
    expect(find.text('SH-1042-9'), findsOneWidget);
    expect(find.byKey(const Key('shipment-chosen-0')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // ───────────────────────────────────────────────────────────────────────────────────────────────
  // Accessibility: the two things this repository has measured wrong before
  // ───────────────────────────────────────────────────────────────────────────────────────────────

  testWidgets('every shipment control clears 44dp and announces its name ONCE', (tester) async {
    final api = ApiStub()..on('vieworder', _orderWithShipments());

    await _mount(tester, api);

    for (final key in const <String>[
      'shipment-record-button',
      'shipment-move-7-delivered',
      'shipment-move-7-cancelled',
    ]) {
      final Finder control = find.byKey(Key(key));
      expect(control, findsOneWidget, reason: '$key is not on the screen');

      final Size size = tester.getSize(
        find.ancestor(of: control, matching: find.byType(SizedBox)).first,
      );

      // WCAG 2.2 2.5.8's enhanced level and Apple's HIG floor. `kMinInteractiveDimension` is
      // Material's 48 and is what the SHARED buttons are held to; these are chips inside a tile, so
      // 44 is the honest target and is asserted rather than assumed.
      expect(size.height, greaterThanOrEqualTo(44.0),
          reason: '$key is ${size.height}dp high');
    }

    // ANNOUNCED ONCE. `P2.5-A11Y` measured `"Mark as picked\nMark as picked"` on the ORD-008
    // control, because a `Semantics.label` and its `Text` child BOTH contribute; `excludeSemantics`
    // is what makes the explicit name the only one.
    // `tester.getSemantics(find.byType(View).first)` AND NOT `pipelineOwner.semanticsOwner`, which
    // is deprecated after v3.10 and would have cost an analyzer info against a ceiling of 248 that
    // this slice is not allowed to raise. It is also the route `semantics_breadth_census_test.dart`
    // already uses for a whole-tree walk.
    final SemanticsNode root = tester.getSemantics(find.byType(View).first);
    final List<String> labels = <String>[];

    void walk(SemanticsNode node) {
      final String label = node.label;
      if (label.contains('Mark as delivered') || label.contains('Record a shipment')) {
        labels.add(label);
      }
      node.visitChildren((child) {
        walk(child);
        return true;
      });
    }

    walk(root);

    for (final label in labels) {
      expect(label.split('\n').length, 1,
          reason: 'a shipment control announces its name more than once: "$label"');
    }
    expect(labels, isNotEmpty,
        reason: 'no shipment control carries a semantic name at all');
  });
  /// ── A PARCEL STATE THIS APP HAS NEVER BEEN TAUGHT ─────────────────────────────────────────
  ///
  /// `ShipmentStates.stateOf()` normalises an unrecognised value to `''`, so before the fallback
  /// the row printed "Not recognised" while the payload carried a true sentence for it. The
  /// server's vocabulary can grow without this app's: `shipment_states` is the server's machine,
  /// and `ShipmentStates` is a transcription of it at a moment in time.
  ///
  /// THE ORDER IS THE POINT, not the fallback. A state the app DOES know is translated by the app
  /// — the case above this one asserts that for the fulfilment reading, with the fixture's Arabic
  /// `state_label` as its witness — because the server resolves its labels from `users.language`,
  /// the account's stored language, and not from the locale this phone is running in.
  testWidgets('a parcel state the app cannot name prints the server sentence', (tester) async {
    final api = ApiStub()
      ..on(
        'vieworder',
        _orderWithShipments(
          block: _shipmentBlock(
            shipments: <Map<String, dynamic>>[
              _parcel(state: 'held_at_customs'),
            ],
          ),
        ),
      );

    await _mount(tester, api);

    expect(find.byKey(const Key('shipments-tile')), findsOneWidget,
        reason: 'the panel is not on the screen, so nothing below is about a parcel row');

    // The fixture's parcels carry `'state_label': 'تمّ الإرسال'`, which is what the real API
    // sends; for a state the app cannot name that sentence is the only true thing available.
    expect(
      find.descendant(
        of: find.byKey(const Key('shipments-tile')),
        matching: find.text('تمّ الإرسال'),
      ),
      findsOneWidget,
      reason: 'the row fell back to the generic "Not recognised" while the payload carried a '
          'sentence for this state',
    );

    // SCOPED TO THE STATE ROW, because the panel says TWO different things about this parcel and
    // only one of them changed. The row now names the state; the caption below it still explains
    // why no action is offered, and `noTargetsReasonFor` deliberately answers "not recognised"
    // for a stored state nobody can act on — a different statement from "we cannot name it".
    expect(
      find.descendant(
        of: find.byKey(const Key('shipment-state-7')),
        matching: find.text('Not recognised'),
      ),
      findsNothing,
      reason: 'the state row fell back to the generic sentence',
    );
    expect(find.byKey(const Key('shipment-no-targets-7')), findsOneWidget,
        reason: 'the panel stopped saying why it offers no action on an unactionable parcel');

    expect(find.textContaining('held_at_customs'), findsNothing,
        reason: 'the machine value reached the merchant');
  });
}
