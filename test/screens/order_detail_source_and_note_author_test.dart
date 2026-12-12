// `P02-K8` -- PARITY GAPS `G8` (DETAIL LIMB) AND `G9`, ON THE MERCHANT'S REAL ORDER DETAIL.
// =================================================================================================
//
// WHAT WAS OPEN AND WHY IT STAYED OPEN. `G8` closed on the order LIST a month ago, because
// `DashboardController::OrderList` paginates whole `Order` models and the raw column was already
// on the wire. Three surfaces were left, and two of them -- the order DETAIL and a customer's
// order HISTORY -- are built from `Order::order_detail()`, an explicit key list that does not
// carry it. `G9` is the same shape one level down: `order_notes.created_by` is written by both
// human note writers, including this app's own, and reaches no response.
//
// So the merchant saw which path created an order on one screen and not on the next, and saw a
// wall of unattributed notes on an order several people had touched.
//
// ── WHY THE CLIENT IS BUILT AGAINST KEYS THE SERVER DOES NOT SEND ───────────────────────────────
//
// Three additive keys are required: `order_source` on `vieworder` and on `customer/orders` (ONE
// key on the server, since both are built from the same method) and `author_name` on each `notes`
// row. They are published in `test/contract/client-endpoints.json` for the server side to diff.
//
// Until they exist this screen draws EXACTLY what it drew before -- no chip, no author line, no
// spacing -- which is also the rendering an order older than either column gets. That single
// rendering for both cases is deliberate: the server defines no `SOURCE_UNKNOWN` and names no
// author it cannot resolve across a tenant, so an invented word would present an absence as a
// record. The absent cases below are the half that keeps this honest.
//
// ── WHAT THIS FILE DELIBERATELY DOES NOT DO ─────────────────────────────────────────────────────
//
// It does not pass `order_source` through navigation from the order list, which is the one
// client-side route to the same pixels. `OrderDetailScreen` is reachable from four places and
// only the list holds the value, so the same order would show a source opened one way and none
// opened another, with nothing on screen to explain the difference. An honest absence is a rule
// this surface already follows; an inconsistent presence is not the same thing.
//
// Widget tests on the Flutter test binding at the app's own design size, in all four
// direction x theme combinations. Not device evidence.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/view/screen/order_screen/order_detail_screen.dart';

import '../support/golden_harness.dart';
import '../support/nested_fixtures.dart';
import '../support/screen_harness.dart';

/// Two notes: one typed by a person the server could name, and one generated note that carries no
/// author at all. Both in the same payload rather than two fixtures, because the absence is the
/// case a careless implementation gets wrong and it has to be rendered BESIDE a present one.
const List<Map<String, dynamic>> _notes = <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 91,
    'order_id': 1042,
    'note': 'Customer asked for delivery after six.',
    'note_type': 'private_note',
    'created_at': '2026-12-01 09:00:00',
    'author_name': 'Rana Khoury',
  },
  <String, dynamic>{
    'id': 92,
    'order_id': 1042,
    'note': 'Successfully created order of SY-10427.',
    'status': 'Order Created',
    'created_at': '2026-12-01 08:00:00',
  },
];

/// Every AUTHOR line on screen, and the regex is anchored for a measured reason.
///
/// The first version of this file counted `Text` widgets *containing* `by `, which also matched
/// the payment row's own `Paid by cod` -- so the "no author anywhere" cases read as one author
/// line and the two-note case read as two. The same shape as a substring finder matching a
/// fixture title, one screen over.
///
/// `note_by` is `by @name` / `بواسطة @name`, so an author line is a string that BEGINS with the
/// word and has a name after it. Anchoring is what makes this a count of authors rather than a
/// count of prepositions.
Finder _authorLines() => find.byWidgetPredicate((widget) {
      if (widget is! Text) return false;
      final data = widget.data;

      return data != null && RegExp(r'^(by|بواسطة)\s+\S').hasMatch(data);
    });

Future<OrderController> _mount(
  WidgetTester tester, {
  required GoldenCombination combination,
  String? orderSource,
  List<Map<String, dynamic>>? notes,
}) async {
  final api = ApiStub()
    ..on('vieworder', orderDetailResponse(orderSource: orderSource, notes: notes));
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

void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  for (final combination in kFourCombinations) {
    final arabic = combination.direction == TextDirection.rtl;

    testWidgets('the detail names the creating path and the note author in ${combination.name}',
        (tester) async {
      final orders = await _mount(
        tester,
        combination: combination,
        orderSource: 'manual',
        notes: _notes,
      );

      /// PREMISE, so a red run says which half broke. If the model stopped carrying either key
      /// the screen would be bare too, and without these two lines that would read as a
      /// rendering fault rather than a parse one.
      expect(orders.orderDetail?.orderSource, 'manual');
      expect(orders.orderDetail?.notes?.first.authorName, 'Rana Khoury');
      expect(orders.orderDetail?.notes?[1].authorName, isNull);

      /// `G8`. The server's own vocabulary, through `OrderSource.labelFor`, which is the same
      /// rule the list card uses -- so the two surfaces cannot drift into two words for one
      /// thing. `test/models/order_source_test.dart` pins both languages against the server's.
      expect(
        find.text(arabic ? 'مُدخَل يدوياً' : 'Entered manually'),
        findsOneWidget,
        reason: 'the order detail drew no source chip in ${combination.name}, so the same fact '
            'still appears on the order list and disappears one tap deeper',
      );

      /// `G9`. The author beside the timestamp, in the slot the web uses.
      expect(
        find.text(arabic ? 'بواسطة Rana Khoury' : 'by Rana Khoury'),
        findsOneWidget,
        reason: 'the note author is missing in ${combination.name}',
      );

      /// AND THE GENERATED NOTE IS UNATTRIBUTED. Exactly one author line for two notes: the
      /// `findsOneWidget` above is doing both jobs, and a fallback word would make this count
      /// two.
      expect(
        _authorLines(),
        findsOneWidget,
        reason: 'a second author line appeared, so the generated "Order created" note is being '
            'attributed to somebody. Four kinds of note legitimately have no author and the web '
            'renders nothing at all for them.',
      );

      expect(
        Theme.of(tester.element(find.byType(OrderDetailScreen))).brightness,
        combination.dark ? Brightness.dark : Brightness.light,
        reason: 'the detail rendered the wrong brightness in ${combination.name}',
      );

      /// RENDERED EVIDENCE, and only when a capture run asks for it: `captureScreen` returns null
      /// with no `SS_CAPTURE_DIR`, so an ordinary `flutter test` is unchanged.
      final captured = await captureScreen(
        tester,
        captureName('order-detail-source-and-author', combination),
      );

      if (captureDir != null) {
        expect(captured, isNotNull,
            reason: 'a capture run produced no file for ${combination.name}');
      }
    });

    /// THE SEAM, driven in every combination because it is the state every merchant is in today.
    testWidgets('a server that sends neither key draws neither, in ${combination.name}',
        (tester) async {
      final orders = await _mount(tester, combination: combination, notes: _notes);

      expect(orders.orderDetail?.orderSource, isNull);

      for (final label in const <String>[
        'Entered manually',
        'مُدخَل يدوياً',
        'Point of sale',
        'نقطة البيع',
        'Storefront',
        'واجهة المتجر',
      ]) {
        expect(find.text(label), findsNothing,
            reason: 'a source chip reading "$label" was drawn for an order carrying no '
                '`order_source` at all. There is no `SOURCE_UNKNOWN` on the server and an '
                'invented word would present an absence as a record.');
      }

      /// The notes still render, with the one author the payload does name -- so "no key" is
      /// narrow rather than a whole section going dark.
      expect(find.text(arabic ? 'بواسطة Rana Khoury' : 'by Rana Khoury'), findsOneWidget);
    });
  }

  /// A SERVER THAT NAMES NO AUTHOR AT ALL draws no author line anywhere, which is both the
  /// pre-key state and the state of an order whose notes all predate `created_by`.
  testWidgets('no author on any note means no author line at all', (tester) async {
    await _mount(
      tester,
      combination: kFourCombinations.first,
      notes: const <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 93,
          'note': 'An old note nobody is recorded against.',
          'note_type': 'private_note',
          'created_at': '2026-10-01 08:00:00',
        },
      ],
    );

    expect(_authorLines(), findsNothing);
    expect(find.text('An old note nobody is recorded against.'), findsOneWidget,
        reason: 'the note itself must still render; the absence is the AUTHOR, not the note');
  });

  /// An empty author string is an absence too. A server that answers `""` for a user whose name
  /// is blank must not make the card draw "by" with nothing after it.
  testWidgets('a blank author is an absence, not an empty name', (tester) async {
    await _mount(
      tester,
      combination: kFourCombinations.first,
      notes: const <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 94,
          'note': 'A note whose author resolved to a blank name.',
          'note_type': 'private_note',
          'created_at': '2026-10-01 08:00:00',
          'author_name': '   ',
        },
      ],
    );

    expect(_authorLines(), findsNothing);
  });
}
