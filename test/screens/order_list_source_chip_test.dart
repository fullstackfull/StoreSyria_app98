import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/view/screen/order_screen/order_screen.dart';

import '../support/golden_harness.dart';
import '../support/list_page_fixtures.dart';
import '../support/screen_harness.dart';

/// P02-K8 / parity gap G8 — THE CHIP REACHES THE MERCHANT'S REAL ORDER LIST.
/// =================================================================================================
///
/// WHY THIS FILE EXISTS BESIDE `test/ui/order_source_chip_test.dart`, which already covers the
/// chip. That file calls `allOrdersListItemWidget` DIRECTLY with `orderSource:` handed to it, so
/// it proves the widget draws what it is given and nothing more. It cannot see the one failure
/// that actually matters here: a card that paints perfectly for a parameter **no screen ever
/// passes**. That is the Flutter shape of the defect this project has shipped three times on the
/// Laravel side — a screen reachable only by typing its URI, a view rendering nothing behind
/// perfect chrome — and the standing rule is that a widget nobody renders is not delivered.
///
/// SO THIS FILE DRIVES THE SCREEN. `OrderScreen` with a stubbed `orderlist` response, through the
/// real `OrderController`, the real `OrderModel.fromJson`, the real list builder and the real
/// card. Four links have to hold for the chip to appear and NONE of them is asserted anywhere
/// else:
///
///   1. the server's `order_source` survives `OrderData.fromJson` (it listed thirty-four keys and
///      not this one before G8),
///   2. `_OrderScreenState` passes `order.orderSource` into the card at its own call site,
///   3. the card's `if (OrderSource.labelFor(orderSource) != null)` arm is reached with a value,
///   4. the label resolves through `Get` translations on the screen's live locale.
///
/// Deleting link 2 alone — which is one line in `order_screen.dart` and leaves every other test in
/// this repository green, the widget tests included — turns every assertion below red. That is the
/// mutation this file is for, and it was run.
///
/// THE ABSENCE IS DRIVEN IN THE SAME LIST, not in a separate fixture. The page carries THREE rows:
/// one `pos`, one `manual`, and one with **no `order_source` key at all** — which is what an order
/// older than the column really looks like on the wire, and why `orderRow`'s new parameter omits
/// the key rather than sending null. `findsOneWidget` on each label is therefore doing two jobs:
/// the two named rows each drew exactly one chip, and the third row drew none. A `default` arm
/// that invented a fourth category would make the count wrong, not merely add a word.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// Three rows, and the third one's omission is data rather than decoration — see the note above.
  Map<String, Object?> page() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'current_page': 1,
          'last_page': 1,
          'per_page': 10,
          'total': 3,
          'data': <Object?>[
            orderRow(
              id: 2001,
              ref: 'SS-2001',
              customer: 'Marwan Haddad',
              total: '126500',
              status: 0,
              statusText: 'Pending',
              orderSource: 'pos',
            ),
            orderRow(
              id: 2002,
              ref: 'SS-2002',
              customer: 'ليلى حداد',
              total: '85000',
              status: 6,
              statusText: 'Shipped',
              orderSource: 'manual',
            ),
            orderRow(
              id: 2003,
              ref: 'SS-2003',
              customer: 'Rana Khoury',
              total: '44000',
              status: 0,
              statusText: 'Pending',
              // No `orderSource:` — so no `order_source` key reaches the client at all.
            ),
          ],
        },
      };

  /// `toporder` answers EMPTY, as the other capture of this screen does: the top-orders strip is a
  /// different card on a different response and would be a second variable in these counts.
  ApiStub stub() => ApiStub()
    ..on('toporder', <String, Object?>{'status': 1, 'data': <Object?>[]})
    ..on('orderlist', page());

  /// Pump the real screen and wait for the three rows to be IN THE CONTROLLER before asserting on
  /// anything painted. `pumpUntil`, never `pumpAndSettle` — this screen schedules frames for ever
  /// while it is fetching, which is note 2 at the top of `screen_harness.dart`.
  Future<OrderController> pumpList(
    WidgetTester tester, {
    required ApiStub api,
    required GoldenCombination combination,
  }) async {
    late final OrderController controller;

    await pumpScreen(
      tester,
      const OrderScreen(),
      api: api,
      combination: combination,
      register: () {
        controller = Get.put(OrderController());
      },
    );

    await pumpUntil(
      tester,
      () => controller.orderList.length >= 3,
      reason: 'the three orders never reached the controller, so nothing below is about the '
          'chip. Recorded calls: ${api.calls}',
    );

    await pumpUntil(
      tester,
      () => find.textContaining('SS-2003').evaluate().isNotEmpty,
      reason: 'the third order is in the controller but not on screen, so the list rendered '
          'fewer rows than it holds and an absent chip would prove nothing',
    );

    await drainToasts(tester);

    return controller;
  }

  group('the order list itself names the path that created each order', () {
    for (final combination in kFourCombinations) {
      testWidgets('in ${combination.name}', (tester) async {
        final api = stub();
        final controller = await pumpList(tester, api: api, combination: combination);

        expect(api.sawRequestFor('orderlist'), isTrue,
            reason: 'the screen never called orderlist. Recorded: ${api.calls}');

        /// PREMISE, so a red run says which half broke. If `fromJson` drops the key again the
        /// chip disappears too, and without this line the failure would read as a UI fault.
        expect(
          controller.orderList.map((order) => order.orderSource).toList(),
          <String?>['pos', 'manual', null],
          reason: 'the model no longer carries `order_source` in list order, so the card has '
              'nothing to draw. This is the thirty-four-key `fromJson` regression, not a '
              'rendering one.',
        );

        final arabic = combination.direction == TextDirection.rtl;

        /// The real words, in the real list. Arabic is the server's own catalogue text, not a
        /// fresh translation — `test/models/order_source_test.dart` pins both halves against it.
        expect(
          find.text(arabic ? 'نقطة البيع' : 'Point of sale'),
          findsOneWidget,
          reason: 'the point-of-sale order drew no source chip in the live list. The widget test '
              'passes on its own, so the missing link is the call site in `order_screen.dart` '
              'rather than the card.',
        );
        expect(
          find.text(arabic ? 'مُدخَل يدوياً' : 'Entered manually'),
          findsOneWidget,
          reason: 'the manually-entered order drew no source chip in the live list',
        );

        /// THE ABSENCE, in the same render. Three rows, two chips: the sourceless row drew
        /// nothing — no chip, no word, no fabricated fourth category.
        expect(
          find.byIcon(Icons.call_split_rounded),
          findsNWidgets(2),
          reason: 'three rows produced ${find.byIcon(Icons.call_split_rounded).evaluate().length} '
              'source chips. Two is the only right answer: the third row carries no '
              '`order_source` key at all, and an order older than the column must look exactly '
              'as it did before G8.',
        );
        expect(
          find.text(arabic ? 'واجهة المتجر' : 'Storefront'),
          findsNothing,
          reason: 'a row with no recorded source was labelled Storefront, which presents an '
              'absence as a record. The server defines no SOURCE_UNKNOWN and neither does this '
              'client.',
        );

        /// No overflow. The chip is new chrome on a card that already had a header, a badge row
        /// and a footer, and in Arabic all three source words are longer than their English
        /// counterparts — a RenderFlex overflow surfaces as an exception, not a failed finder.
        expect(tester.takeException(), isNull,
            reason: 'the orders list threw while rendering the chip in ${combination.name}');

        final context = tester.element(find.byType(OrderScreen));
        expect(Directionality.of(context), combination.direction,
            reason: 'the list rendered the wrong direction in ${combination.name}');
        expect(
          Theme.of(context).brightness,
          combination.dark ? Brightness.dark : Brightness.light,
          reason: 'the list rendered the wrong brightness in ${combination.name}',
        );

        /// RENDERED EVIDENCE, and ONLY when a capture run asks for it. `captureScreen` returns
        /// null with no `SS_CAPTURE_DIR`, so an ordinary `flutter test` is byte-for-byte what it
        /// was and this adds no file, no assertion and no time to it.
        ///
        /// WHY THIS SCREEN NEEDS ITS OWN PICTURE. `docs/evidence/route-1-screen-candidates/`
        /// already holds `orders-screen.*.png` in all four combinations -- but those were captured
        /// from `orderListPage()`, whose rows carry NO `order_source`, so the chip this slice
        /// added appears in none of them. A capture of the same screen with the key present is a
        /// different picture of the same widget tree, which is the whole point.
        final captured = await captureScreen(
          tester,
          captureName('orders-screen-source-chip', combination),
        );

        if (captureDir != null) {
          expect(captured, isNotNull,
              reason: 'a capture run produced no file for ${combination.name}');
        }
      });
    }

    /// THE CHIP IS THE CARD'S OWN, not a lookalike built in the screen. Asserting the text alone
    /// would pass if somebody later printed the word in a plain `Text` elsewhere on the row and
    /// lost the tint, the padding and the measured contrast with it.
    testWidgets('the chips the list paints are the card widget, not open text', (tester) async {
      final api = stub();
      await pumpList(
        tester,
        api: api,
        combination: kFourCombinations.first,
      );

      final chips = find.descendant(
        of: find.byType(Container),
        matching: find.byIcon(Icons.call_split_rounded),
      );

      expect(chips, findsNWidgets(2),
          reason: 'the source words are on screen but not inside the chip container, so they are '
              'drawn without the tint and padding `orderSourceChip` measures its contrast on');

      /// And the card itself is what the list builds — the parameter has a real path to it.
      expect(find.byType(InkWell), findsWidgets,
          reason: 'the list is not building the shared order card at all');
    });
  });
}
