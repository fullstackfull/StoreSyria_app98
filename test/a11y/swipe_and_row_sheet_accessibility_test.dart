import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/delivery_boy/delivery_boy_controller.dart';
import 'package:store_go_app/core/controller/home_controller/shipping_controller.dart';
import 'package:store_go_app/view/screen/delivery_boys/delivery_boy_screen.dart';
import 'package:store_go_app/view/screen/home_screen/shipping_screen.dart';
import 'package:store_go_app/view/widget/common_button.dart';

import '../support/a11y_sweep.dart';
import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// THE FOUR SITES AN EARLIER PASS COULD NOT REACH -- and all of them were clean.
/// =================================================================================================
///
/// `shipping_screen` x2 and `delivery_boy_screen` x2 were recorded as **unmeasured, not clean**,
/// because no trigger could be found for them. Reading each screen's source rather than guessing
/// at a widget type found two DIFFERENT causes, and **neither was a product fault**:
///
///   * **Shipping renders its add control perfectly.** `CommonIconButton` is there, the list
///     parses, `listLen=1`. The earlier "no trigger" was an error in the probe, not a fact about
///     the screen -- recorded here so the roster is not left implying a defect that never existed.
///   * **The delivery fixture had the wrong ENVELOPE.** `DeliveryBoyModel.fromJson` reads
///     `json['data']` only `if (json['data'] is List)`, while every other list in this app is a
///     paginator (`{current_page, data: [...]}`). The paginator shape parsed to ZERO rows, the
///     screen drew its empty state, and the row menus the probe was hunting for did not exist to
///     be found. Read the model, not the sibling fixture -- the same lesson as `categorylist`
///     versus `createproduct`.
///
/// THE SHIPPING ROW'S EDIT IS A SWIPE, not a menu: the row is a `Slidable` with an end action
/// pane, so it needs a DRAG before anything is tappable, and the drag direction has to follow the
/// reading direction. No other sheet in this app is reached that way, which is why a
/// menu-shaped probe found nothing.
///
/// SIX SURFACES, ALL CLEAN: the shipping add sheet, the shipping row-edit sheet behind the swipe,
/// the delivery row menu, the delivery row-edit sheet, and the delivery CHANGE-PASSWORD sheet.
/// The delivery row-edit is the FOURTH row-edit to inherit a repair made elsewhere -- after
/// coupon, customer and category -- so "the fix propagates" now rests on four measurements.
///
/// A clean result is only worth having if the surface was really there, so every case asserts the
/// sheet rendered before it asserts anything about it.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Future<void> assertAccessible(WidgetTester tester,
      [String where = 'the surface under test']) async {
    final handle = tester.ensureSemantics();
    try {
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    } finally {
      handle.dispose();
    }

    /// AND THEN THE REST OF THE SURFACE. Everything above judges the FIRST SCREENFUL. A control
    /// below the fold is never built, so it has no render object, no semantics node, and no
    /// guideline can fail on it -- which made a clean verdict here a clean verdict over an
    /// UNKNOWN. Measured on the five pushed detail screens: every finding in that batch, seven
    /// accessibility findings and one layout break, was past the first screenful.
    ///
    /// The sweep drives the whole scroll extent and measures each target UNCLIPPED. The two
    /// measurement corrections behind that -- clipped rects mid-scroll, and why accumulating the
    /// guideline's own failures reads LOW -- are documented in `test/support/a11y_sweep.dart`.
    ///
    /// A surface with nothing below the fold reports `scrolled: false`. That is a real negative,
    /// not an omission, so it is not asserted: see the sweep's own controls in
    /// `test/support/a11y_sweep_test.dart`.
    final SweepResult swept = await sweepSurface(
      tester,
      size: kGoldenDesignSize,
      pump: () => pumpFrames(tester, frames: 8),
      onOffset: () =>
          expectLater(tester, meetsGuideline(labeledTapTargetGuideline)),
    );

    expectSweepSawSomething(swept, where);
    expectEveryTargetReachable(swept, where);
  }

  /// A BARE LIST. See the note above: the paginator envelope parses to nothing here.
  Map<String, Object?> deliveryList() => <String, Object?>{
        'status': 1,
        'data': <Object?>[
          <String, Object?>{
            'id': 7, 'name': 'سامر', 'email': 's@e.com', 'contact': '0991',
            'status': 1, 'commission_percentage': '5', 'is_commission_enabled': 1,
          },
        ],
      };

  /// `ShippingData.status` is a **String?** where its siblings use an int, so `'status': 1`
  /// throws inside `fromJson` and the screen renders nothing at all.
  Map<String, Object?> shippingList() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'current_page': 1, 'last_page': 1, 'per_page': 10, 'total': 1,
          'data': <Object?>[
            <String, Object?>{
              'id': 1, 'title': 'Standard', 'amount': '10', 'status': '1',
              'charges_type': 'fixed',
            },
          ],
        },
      };

  for (final c in kFourCombinations) {
    testWidgets('the shipping add sheet in ${c.name}', (tester) async {
      await pumpScreen(tester, const ShippingScreen(),
          api: ApiStub()..on('shippinglist', shippingList()),
          combination: c, register: () { Get.put(ShippingController()); });
      await pumpFrames(tester, frames: 15);
      await drainToasts(tester);

      final trigger = find.byType(CommonIconButton);
      expect(trigger, findsWidgets,
          reason: 'the shipping screen drew no add control, so either the list failed to parse '
              'or the screen stopped rendering it');

      await tester.tap(trigger.first, warnIfMissed: false);
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the shipping add sheet never opened');
      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the shipping row-edit sheet, reached by swiping, in ${c.name}', (tester) async {
      await pumpScreen(tester, const ShippingScreen(),
          api: ApiStub()..on('shippinglist', shippingList()),
          combination: c, register: () { Get.put(ShippingController()); });
      await pumpFrames(tester, frames: 15);
      await drainToasts(tester);

      final row = find.byType(Slidable);
      expect(row, findsWidgets,
          reason: 'no shipping row rendered, so there is nothing to swipe');

      /// THE DRAG FOLLOWS THE READING DIRECTION. An `endActionPane` opens by dragging towards the
      /// END of the row, which is leftwards in LTR and rightwards in RTL -- a fixed offset would
      /// silently test nothing in one of the two.
      await tester.drag(row.first, Offset(c.direction == TextDirection.rtl ? 250 : -250, 0));
      await pumpFrames(tester, frames: 20);

      /// TAP THE ACTION BY ITS LABEL, not by position. The end pane holds EDIT and DELETE, and
      /// `find...first` picks a different one of them in RTL than in LTR -- measured: the swipe
      /// revealed the pane in both directions, and tapping the first descendant opened the sheet
      /// in LTR and nothing in RTL. Position is reading-order dependent; the label is not, and
      /// tapping the wrong one here would have fired a DELETE.
      ///
      /// The finder is built AFTER the pump, so `.tr` resolves against the combination's locale.
      /// Built as an eagerly-evaluated argument it would resolve against whatever locale was in
      /// force before the screen was pumped -- which is how an earlier probe searched for an
      /// English string on an Arabic screen.
      final action = find.text('edit'.tr);
      expect(action, findsWidgets, reason: 'the swipe revealed no edit action');

      await tester.tap(action.first, warnIfMissed: false);
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the shipping row-edit sheet never opened after the swipe');
      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the delivery row menu and its edit sheet in ${c.name}', (tester) async {
      late final DeliveryBoyController controller;
      await pumpScreen(tester, const DeliveryBoyScreen(),
          api: ApiStub()..on('deliveryboy', deliveryList()),
          combination: c, register: () { controller = Get.put(DeliveryBoyController()); });
      await pumpFrames(tester, frames: 15);
      await drainToasts(tester);

      /// PREMISE, and the one this batch was written for: with the paginator envelope this is
      /// ZERO and everything below silently tests an empty screen.
      expect(controller.deliveryBoyList.length, 1,
          reason: 'the delivery list parsed to '
              '${controller.deliveryBoyList.length} rows. `DeliveryBoyModel.fromJson` wants '
              '`data` as a bare List, not a paginator.');

      final menu = find.byType(PopupMenuButton<String>);
      expect(menu, findsWidgets, reason: 'the delivery row drew no menu');

      await tester.tap(menu.first, warnIfMissed: false);
      await pumpFrames(tester, frames: 20);
      await drainToasts(tester);
      await assertAccessible(tester);

      await tester.tap(find.text('change'.tr).first, warnIfMissed: false);
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the delivery row-edit sheet never opened');
      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the delivery change-password sheet in ${c.name}', (tester) async {
      await pumpScreen(tester, const DeliveryBoyScreen(),
          api: ApiStub()..on('deliveryboy', deliveryList()),
          combination: c, register: () { Get.put(DeliveryBoyController()); });
      await pumpFrames(tester, frames: 15);
      await drainToasts(tester);

      await tester.tap(find.byType(PopupMenuButton<String>).first, warnIfMissed: false);
      await pumpFrames(tester, frames: 20);
      await drainToasts(tester);

      await tester.tap(find.text('change_password'.tr).first, warnIfMissed: false);
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the change-password sheet never opened');
      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
