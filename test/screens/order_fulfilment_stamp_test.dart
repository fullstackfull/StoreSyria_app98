// ORD-008, READ LIMB — WHEN the parcel was picked and WHEN it was packed.
// =================================================================================================
//
// WHAT WAS LEFT UNREAD. `6c4c8aa` closed the stage workflow: `OrderDetailData` parses all four
// additive keys, the tile names the stage and offers the legitimate steps, and the write reaches
// `POST api/admin/orders/fulfilment-stage`. But two of the four keys arrived and were never drawn
// — `fulfilment_picked_at` and `fulfilment_packed_at` were parsed into fields nothing read. A
// merchant could see THAT a parcel was packed and not WHEN, while the web panel prints both:
// `order/partials/fulfilment-stage.blade.php` renders a `Picked :` row and a `Packed :` row, each
// behind its own `! empty()`.
//
// NO NEW TRANSLATION KEY. The web spends `__('Picked')` and `__('Packed')` on those two rows, and
// this app already has `picked` and `packed` in both maps from the same slice, so the merchant
// reads the same two words on both surfaces and the maps stay symmetric.
//
// ── THE TRAP THIS FILE IS REALLY GUARDING ───────────────────────────────────────────────────────
//
// These two stamps are nullable database timestamps, and the row must be OMITTED for an order that
// was never picked — which is most orders — rather than printed with nothing after its label. So
// the absence is asserted as hard as the presence, and a third test drives a value the server
// could not have sent.
//
// WHEN THIS WAS WRITTEN THE STAKES WERE HIGHER: `helper.dart`'s `dateFormatted` called
// `DateTime.parse`, which throws on `''`, so `dateFormatted(date: x ?? '')` — the shape the rest
// of this screen uses for `note.createdAt` — blew the whole order detail away. `dateFormatted` now
// answers `''` for an unreadable date, so these tests no longer stand between a null stamp and a
// blank screen; they stand between it and an empty label.
//
// ── WHAT IS NOT CLAIMED ─────────────────────────────────────────────────────────────────────────
//
// Widget tests on the Flutter test binding at the app's own design size. Not device evidence.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/view/screen/order_screen/order_detail_screen.dart';

import '../support/golden_harness.dart';
import '../support/nested_fixtures.dart';
import '../support/screen_harness.dart';

/// Mount the order detail for an order whose stage and stamps are [stage]/[picked]/[packed].
Future<OrderController> _mount(
  WidgetTester tester, {
  required GoldenCombination combination,
  required String stage,
  String? picked,
  String? packed,
}) async {
  final api = ApiStub()
    ..on(
      'vieworder',
      orderDetailResponse(
        fulfilmentStage: stage,
        fulfilmentPickedAt: picked,
        fulfilmentPackedAt: packed,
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
    testWidgets('a packed parcel says when it was picked and packed in '
        '${combination.name}', (tester) async {
      await _mount(
        tester,
        combination: combination,
        stage: 'packed',
        picked: '2026-11-28 09:15:00',
        packed: '2026-11-29 14:40:00',
      );

      expect(tester.takeException(), isNull);

      final context = tester.element(find.byType(OrderDetailScreen));

      // PREMISE: the combination really is the one it claims to be.
      expect(Directionality.of(context), combination.direction);
      expect(
        Theme.of(context).brightness,
        combination.dark ? Brightness.dark : Brightness.light,
      );

      // The two stamps, in the DIGITS THE MERCHANT'S LOCALE REALLY USES — which is the half of
      // this that a naive assertion gets wrong. The first draft of this test looked for '28' in
      // all four combinations and failed in both RTL ones: measured on the rendered tree, Arabic
      // formats the same instant as '٢٨-١١-٢٠٢٦ ٠٩:١٥ ص', with Arabic-Indic digits and ص for AM,
      // while English gives '28-11-2026 09:15 AM'. So the expectation is per-locale, and asserting
      // it this way proves the stamp goes through `dateFormatted`'s locale-aware path rather than
      // printing the server's raw ISO string.
      final bool arabic = combination.direction == TextDirection.rtl;
      final String pickedDay = arabic ? '٢٨' : '28';
      final String packedDay = arabic ? '٢٩' : '29';

      expect(
        find.textContaining(pickedDay),
        findsWidgets,
        reason:
            'the picked stamp is not on the screen in ${combination.name}, so the merchant can '
            'see that a parcel was picked and not when',
      );
      expect(
        find.textContaining(packedDay),
        findsWidgets,
        reason: 'the packed stamp is not on the screen in ${combination.name}',
      );

      // AND NOT THE RAW WIRE VALUE. `2026-11-28 09:15:00` is what the server sent; a screen
      // printing it would satisfy a digit search while showing the merchant a database timestamp.
      expect(
        find.textContaining('2026-11-28 09:15:00'),
        findsNothing,
        reason: 'the raw server timestamp is on screen instead of a formatted date',
      );

      /// RENDERED EVIDENCE of the stage tile, and ONLY in a capture run -- `captureScreen`
      /// returns null with no `SS_CAPTURE_DIR`, so an ordinary `flutter test` is unchanged.
      ///
      /// THE ORDER DETAIL SCREEN IS IN NO EXISTING CANDIDATE SET.
      /// `docs/evidence/route-1-screen-candidates/` holds four list screens and this is not one
      /// of them, so the picked/packed tile -- the whole of ORD-008's read limb, and the one
      /// surface whose Arabic-Indic date digits were measured rather than assumed -- has never
      /// been looked at as pixels by anybody.
      final captured = await captureScreen(
        tester,
        captureName('order-detail-fulfilment-packed', combination),
      );

      if (captureDir != null) {
        expect(captured, isNotNull,
            reason: 'a capture run produced no file for ${combination.name}');
      }
    });
  }

  /// THE ABSENCE. Every order that was never picked carries two nulls, and `DateTime.parse('')`
  /// throws — so the wrong implementation does not merely omit a line, it takes the whole order
  /// detail down.
  testWidgets('an order with nothing recorded renders, and shows no stamp', (
    tester,
  ) async {
    await _mount(tester, combination: kFourCombinations.first, stage: 'not_started');

    expect(
      tester.takeException(),
      isNull,
      reason:
          'a null fulfilment stamp threw, so the screen is gone for every order that was '
          'never picked',
    );

    // The stage tile is still there — this is not a test that passes because the screen is blank.
    expect(find.text('Fulfilment stage'), findsWidgets);
    expect(find.text('Not started'), findsWidgets);

    // And no stamp row: the labels the web prints only behind `! empty()`.
    expect(find.textContaining('Picked:'), findsNothing);
    expect(find.textContaining('Packed:'), findsNothing);
  });

  /// A PICKED-BUT-NOT-PACKED PARCEL — the real half-way state, where one stamp is set and one is
  /// null. The row that exists must render and the row that does not must not.
  testWidgets('a picked parcel shows one stamp, not two', (tester) async {
    await _mount(
      tester,
      combination: kFourCombinations.first,
      stage: 'picked',
      picked: '2026-11-28 09:15:00',
    );

    expect(tester.takeException(), isNull);
    // `kFourCombinations.first` is light-LTR, so English digits.
    expect(find.textContaining('28'), findsWidgets);
    expect(find.textContaining('Packed:'), findsNothing);
  });

  /// A VALUE THE SERVER COULD NOT HAVE SENT. The admin API serialises these two through
  /// `?->toISOString()`, so a non-date is not a case that occurs — but the screen must not take
  /// the merchant's whole order detail down if it ever does, which is the same failure mode as
  /// the null and is one line of defence away from it.
  testWidgets('a malformed stamp does not take the screen down', (tester) async {
    await _mount(
      tester,
      combination: kFourCombinations.first,
      stage: 'picked',
      picked: 'not-a-timestamp',
    );

    expect(
      tester.takeException(),
      isNull,
      reason: 'an unparseable stamp threw out of the build',
    );
    expect(find.text('Fulfilment stage'), findsWidgets);
  });
}
