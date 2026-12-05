// `P04-RET-02` -- THE RETURN WINDOW ON THE MERCHANT'S ORDER DETAIL. OWNER DECISION 10, 2026-12-05.
// =================================================================================================
//
// *"Expose the policy consistently through the storefront, merchant interface and Flutter where
// applicable."* This file is the Flutter limb's evidence. The server is the sole authority on the
// entitlement -- `App\Services\ReturnWindowPolicy` reads terms SNAPSHOTTED onto the order at
// creation, and the boundary arithmetic is verified against a real MariaDB -- so what is measured
// here is what a merchant READS, which is the half no server test can see.
//
// ── THE TRAP THIS FILE IS REALLY GUARDING ───────────────────────────────────────────────────────
//
// FOUR OF THE FIVE STATES MUST NOT LOOK LIKE A REFUSAL, and only one of them is one. `closed` is
// the only state the server enforces; `not_delivered`, `delivery_date_not_recorded` and
// `policy_not_recorded` all mean the return is ACCEPTED. The ruling is explicit -- *"do not invent a
// delivery date for historical orders where evidence is missing"* and no retrospective denial of
// existing return rights -- so a tile that read "no window" in a way a merchant takes for "no
// return" would turn the feature into the opposite of what was authorised. Each state is therefore
// asserted on its own, in words, and `policy_not_recorded` is asserted to draw NOTHING.
//
// AND THE CLOSED STATE CARRIES THE STATUTORY NOTE. *"Do not use the setting to remove mandatory
// rights relating to defective, incorrect or otherwise protected goods."* Server-side those three
// reasons are a constant consulted BEFORE any window, so a closed window still accepts them. The
// note is the only place the merchant is told, which makes its absence a loss of the carve-out
// rather than a cosmetic gap -- so it is asserted present on `closed` and absent on `open`.
//
// ── WHAT IS NOT CLAIMED ─────────────────────────────────────────────────────────────────────────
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

/// Mount the order detail for an order whose return window is [state].
Future<OrderController> _mount(
  WidgetTester tester, {
  required GoldenCombination combination,
  required String state,
  int? days,
  String? closesOn,
  int? daysLeft,
  bool open = false,
}) async {
  final api = ApiStub()
    ..on(
      'vieworder',
      orderDetailResponse(
        returnWindowState: state,
        returnWindowDays: days,
        returnWindowClosesOn: closesOn,
        returnWindowDaysLeft: daysLeft,
        returnWindowOpen: open,
      ),
    );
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
    testWidgets('an open window states the days remaining in ${combination.name}', (
      tester,
    ) async {
      await _mount(
        tester,
        combination: combination,
        state: 'open',
        days: 14,
        closesOn: '2026-03-24',
        daysLeft: 4,
        open: true,
      );

      expect(tester.takeException(), isNull);

      final context = tester.element(find.byType(OrderDetailScreen));

      // PREMISE: the combination really is the one it claims to be. Without this the four runs
      // could be four copies of light-LTR and nobody would know.
      expect(Directionality.of(context), combination.direction);
      expect(
        Theme.of(context).brightness,
        combination.dark ? Brightness.dark : Brightness.light,
      );

      // The tile's title is on screen in the merchant's own language, so the row is identifiable.
      expect(
        find.textContaining(
          combination.direction == TextDirection.rtl ? 'الإرجاع' : 'Return',
        ),
        findsWidgets,
        reason:
            'the return-window tile is not on the screen in ${combination.name}',
      );

      // The figure the server sent, printed. `4` is `days_left`, which is the whole content of
      // the sentence -- a tile that says "open" without it tells a merchant nothing they can act
      // on. ARABIC-INDIC DIGITS ARE NOT EXPECTED HERE and that is measured, not assumed:
      // `trParams` substitutes the stringified int, so the sentence carries Western digits in
      // both languages -- unlike `dateFormatted`, which localises them (see the stamp test).
      expect(
        find.textContaining('4'),
        findsWidgets,
        reason: 'the days remaining are not stated in ${combination.name}',
      );

      // AND NO STATUTORY NOTE ON AN OPEN WINDOW. The note says what survives the window CLOSING;
      // printing it on an open one would read as a limitation rather than a protection.
      expect(
        find.textContaining(
          combination.direction == TextDirection.rtl ? 'المعيبة' : 'Defective',
        ),
        findsNothing,
        reason:
            'the statutory note is shown on an OPEN window in ${combination.name}',
      );

      /// RENDERED EVIDENCE, and ONLY in a capture run -- `captureScreen` answers null with no
      /// `SS_CAPTURE_DIR`, so an ordinary `flutter test` is unchanged. The order detail screen is
      /// in no existing candidate set (`docs/evidence/route-1-screen-candidates/` holds four list
      /// screens), so this tile has never been looked at as pixels by anybody.
      final captured = await captureScreen(
        tester,
        captureName('order-detail-return-window-open', combination),
      );

      if (captureDir != null) {
        expect(
          captured,
          isNotNull,
          reason: 'a capture run produced no file for ${combination.name}',
        );
      }
    });

    testWidgets('a closed window names its date AND the statutory carve-out in '
        '${combination.name}', (tester) async {
      await _mount(
        tester,
        combination: combination,
        state: 'closed',
        days: 14,
        closesOn: '2026-03-24',
        daysLeft: 0,
      );

      expect(tester.takeException(), isNull);

      // The closing date, as the server sent it. NOT reformatted: `closes_on` is a calendar day
      // the server computed from the snapshotted terms, and re-deriving or re-parsing it on a
      // phone is exactly what `ReturnWindow`'s header refuses to do.
      expect(
        find.textContaining('2026-03-24'),
        findsWidgets,
        reason: 'the closing date is not stated in ${combination.name}',
      );

      // THE CARVE-OUT. This is the assertion that makes the feature match the ruling rather than
      // merely implement a window.
      expect(
        find.textContaining(
          combination.direction == TextDirection.rtl ? 'المعيبة' : 'Defective',
        ),
        findsWidgets,
        reason:
            'a closed window does not tell the merchant that defective, incorrect or '
            'misdescribed goods are still returnable, in ${combination.name}',
      );

      final captured = await captureScreen(
        tester,
        captureName('order-detail-return-window-closed', combination),
      );

      if (captureDir != null) {
        expect(captured, isNotNull);
      }
    });
  }

  /// THE SILENT STATE, AND IT IS THE DEFAULT FOR EVERY ORDER THAT ALREADY EXISTS.
  ///
  /// `policy_not_recorded` is what the server answers for an order placed before the terms were
  /// snapshotted, and in any environment where the migration has not been run -- which is
  /// production, because no production migration is authorised. The server never enforces a window
  /// it did not record, so the tile must say nothing at all: a row reading "unknown" would invite a
  /// merchant to refuse a return the platform accepts.
  testWidgets('an order with no recorded policy renders, and shows no tile', (
    tester,
  ) async {
    await _mount(
      tester,
      combination: kFourCombinations.first,
      state: 'policy_not_recorded',
    );

    expect(
      tester.takeException(),
      isNull,
      reason:
          'an order with no recorded return policy threw, so the screen is gone for every '
          'order that predates this feature',
    );

    // THE SCREEN IS STILL THERE -- this is not a test that passes because the page is blank. The
    // fulfilment tile beside it is the control.
    expect(find.text('Fulfilment stage'), findsWidgets);

    expect(
      find.textContaining('Return window'),
      findsNothing,
      reason: 'the tile is drawn for an order whose policy was never recorded',
    );
  });

  /// THE TWO STATES THAT ARE NOT ENFORCED AND ARE STILL SAID OUT LOUD.
  ///
  /// A named absence is a different thing from a blank. An undelivered order has not started its
  /// window -- the clock runs from CONFIRMED DELIVERY, which is the ruling's own distinction -- and
  /// a delivered order with no recorded stamp is the case the ruling addresses directly. Neither is
  /// a refusal, and neither may carry the statutory note, which belongs to `closed` alone.
  for (final state in <String, String>{
    'not_delivered': 'delivered',
    'delivery_date_not_recorded': 'delivery date',
  }.entries) {
    testWidgets('${state.key} is stated in words and is not a refusal', (
      tester,
    ) async {
      await _mount(
        tester,
        combination: kFourCombinations.first,
        state: state.key,
        days: 14,
      );

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Return window'), findsWidgets);
      expect(
        find.textContaining(state.value),
        findsWidgets,
        reason: '"${state.key}" does not explain itself to the merchant',
      );
      expect(
        find.textContaining('Defective'),
        findsNothing,
        reason: 'the statutory note belongs to the CLOSED state alone',
      );
    });
  }

  /// A FIGURE THE SERVER COULD NOT HAVE SENT. `window_days` and `days_left` are computed
  /// server-side and bounded there, so an unusable one is not a case that occurs -- but the tile
  /// must not take the merchant's whole order detail down if it ever does, and it must not print a
  /// deadline nobody sent. `ReturnWindow.sentenceFor` falls back to its dateless sentence.
  testWidgets('an open window with no days figure renders a sentence, not a blank', (
    tester,
  ) async {
    await _mount(
      tester,
      combination: kFourCombinations.first,
      state: 'open',
      open: true,
    );

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Return window'), findsWidgets);
    expect(
      find.textContaining('null'),
      findsNothing,
      reason: 'a missing figure reached the merchant as the word "null"',
    );
    // THE PLACEHOLDER TOKENS, NOT A BARE `@`, and that is a measurement rather than a style
    // choice: the first draft searched for `@` and found
    // `Text("amina.haddad@example.com")` -- the customer's own address in the billing card on
    // the same screen. A bare `@` is not a defect on this page, an unsubstituted `@count` or
    // `@date` is, so the assertion names the two tokens `trParams` fills.
    expect(
      find.textContaining('@count'),
      findsNothing,
      reason: 'an unfilled translation placeholder reached the merchant',
    );
    expect(find.textContaining('@date'), findsNothing);
  });
}
