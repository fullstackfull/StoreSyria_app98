// P04-FL-02 / P04-P4-03 -- THE REAL SHEET, DRIVEN, FROM EVERY STATE AN ORDER CAN BE IN.
// =================================================================================================
//
// `order_status_transitions_test.dart` asserts the PREDICATE against the server's rules. This file
// asserts that the SHEET ASKS IT -- which is a different question, and the one that would have gone
// unanswered if only the predicate were tested. A correct predicate nobody calls is the shape of
// defect this repo keeps finding: a test that passes for the wrong reason.
//
// So every case below opens the real `OrderStatusBottomSheet` on a real host, in all four
// combinations where direction matters, and asserts over what is ON SCREEN:
//
//   * no status the server refuses is offered;
//   * every status the server permits IS offered, so the fix cannot have cost a workflow;
//   * a cancelled or returned order offers nothing and SAYS SO, rather than drawing a blank sheet;
//   * Confirm cannot post an echo, which used to be reported to the merchant as a success.
//
// WHY `getOrderDescription` IS THE PROBE and not the badge label. Both are rendered per row, and
// `getOrderLabel` for 2 is `cancelled` while `getOrderDescription` is `order_desc_cancelled` -- but
// the sheet's HEADER and its toasts also carry status words, so matching on a label would count
// chrome as an option. The description string appears once per OPTION ROW and nowhere else, which
// is what makes it a count of options. Measured both ways before choosing.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/model/order_model.dart';
import 'package:store_go_app/core/model/order_status_transitions.dart';
import 'package:store_go_app/view/new_widgets/order_status_badge.dart';
import 'package:store_go_app/view/new_widgets/payment_status_bottom_sheet.dart';
import 'package:store_go_app/view/widget/app_dialog.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// A bare host whose only job is to give the sheet a `BuildContext` -- the shape
  /// `order_money_surface_accessibility_test.dart` established for these two sheets.
  Future<BuildContext> bareHost(WidgetTester tester, GoldenCombination c) async {
    late BuildContext ctx;
    await pumpScreen(
      tester,
      Builder(builder: (context) {
        ctx = context;
        return const Scaffold(body: SizedBox.shrink());
      }),
      api: ApiStub(),
      combination: c,
      register: () {
        Get.put(OrderController());
      },
    );
    await drainToasts(tester);
    return ctx;
  }

  Future<void> openSheetFor(
      WidgetTester tester, GoldenCombination c, int deliveredStatus) async {
    final ctx = await bareHost(tester, c);
    final order = OrderData(
      id: 1,
      productOrderId: 'SS-1',
      paymentStatus: 'unpaid',
      deliveredStatus: deliveredStatus,
    );

    OrderStatusBottomSheet.show<OrderData>(
      ctx,
      order,
      getOrderStatus: (m) => m.deliveredStatus ?? 0,
      getProductOrderId: (m) => m.productOrderId ?? '',
      getPaymentStatus: (m) => m.paymentStatus ?? 'unpaid',
      setOrderStatus: (m, v) {
        m.deliveredStatus = v;
      },
      setOrderStatusText: (m, v) {
        m.deliveredStatusString = v;
      },
    );
    await pumpFrames(tester, frames: 25);
    await drainToasts(tester);
  }

  /// Which of the sheet's seven statuses are drawn as rows right now.
  Set<int> renderedOptions() {
    final found = <int>{};

    for (final id in <int>[0, 1, 2, 3, 4, 5, 6, 7, 8]) {
      if (find.text(StatusBadgeHelper.getOrderDescription(id)).evaluate().isNotEmpty) {
        found.add(id);
      }
    }

    return found;
  }

  /// Every value the column holds, as a FROM-state. 7 and 8 are included because the server
  /// renders them (F29) and a merchant must be able to progress such an order.
  const fromStates = <int>[0, 1, 2, 3, 4, 5, 6, 7, 8];

  for (final c in kFourCombinations) {
    for (final from in fromStates) {
      testWidgets('out of $from the sheet offers exactly the permitted moves in ${c.name}',
          (tester) async {
        await openSheetFor(tester, c, from);

        expect(find.byIcon(Icons.close), findsWidgets,
            reason: 'the order-status sheet never opened, so this case is asserting an '
                'empty host and would pass whatever the sheet does');

        final rendered = renderedOptions();
        final permitted = OrderStatusTransitions.targetsFrom(from).toSet();

        // THE HALF THAT IS THE DEFECT: nothing refused may be offered.
        for (final id in <int>[0, 1, 2, 3, 4, 5, 6]) {
          if (id == from) continue;

          if (!permitted.contains(id)) {
            expect(rendered.contains(id), isFalse,
                reason: 'out of $from the sheet still offers $id, which the server refuses');
          }
        }

        // THE HALF THAT KEEPS IT HONEST: nothing permitted may be lost.
        for (final id in permitted) {
          expect(rendered.contains(id), isTrue,
              reason: 'out of $from the sheet no longer offers $id, which the server permits '
                  '-- the fix has cost the merchant a workflow');
        }

        // The order's OWN state is always drawn, so the sheet answers "where is this order"
        // and not only "what can I do with it".
        expect(rendered.contains(from), isTrue,
            reason: 'out of $from the sheet does not show the order its own status');

        expect(tester.takeException(), isNull);

        /// RENDERED EVIDENCE, and ONLY in a capture run -- `captureScreen` returns null with no
        /// `SS_CAPTURE_DIR`, so an ordinary `flutter test` is unchanged.
        ///
        /// THE ORDER-STATUS SHEET HAD NEVER BEEN PHOTOGRAPHED. `order_money_surface_
        /// accessibility_test.dart` drives it and measures its targets and names; nothing has ever
        /// looked at it as pixels. It is also the one surface where this change is VISIBLE -- the
        /// whole of the fix is which rows are drawn -- and the row count differs per from-state,
        /// so one capture per state is evidence rather than repetition.
        final captured = await captureScreen(
          tester,
          captureName('order-status-sheet-from-$from', c),
        );

        if (captureDir != null) {
          expect(captured, isNotNull,
              reason: 'a capture run produced no file for ${c.name} out of $from');
        }
      });
    }
  }

  group('a closed order', () {
    for (final from in <int>[2, 3]) {
      testWidgets('$from offers no move at all and says why', (tester) async {
        await openSheetFor(tester, kFourCombinations.first, from);

        expect(find.byIcon(Icons.close), findsWidgets,
            reason: 'the sheet never opened');

        final rendered = renderedOptions();

        expect(rendered, <int>{from},
            reason: 'a terminal order must draw its own status and nothing else');

        // NAMED RATHER THAN LEFT BLANK. An empty list and a broken screen look identical.
        expect(find.text('order_status_closed'.tr), findsOneWidget,
            reason: 'a closed order drew no moves and no explanation, which reads as a '
                'broken sheet rather than a closed order');

        expect(tester.takeException(), isNull);
      });

      testWidgets('$from cannot confirm a status change', (tester) async {
        await openSheetFor(tester, kFourCombinations.first, from);

        final button = tester.widget<AppButton>(
          find.widgetWithText(AppButton, 'confirm_update'.tr),
        );

        expect(button.onPressed, isNull,
            reason: 'Confirm was live on a closed order, so pressing it posted an echo the '
                'server answers without changing anything -- reported to the merchant as a '
                'successful update');

        expect(tester.takeException(), isNull);
      });

      testWidgets('$from can still record a note, which the server accepts', (tester) async {
        /// THE CAPABILITY THIS CHANGE NEARLY TOOK AWAY, and the reason it is asserted on a
        /// CLOSED order specifically: `Api\DashboardController::updateStatus`'s no-change return
        /// is guarded `&& !$request->filled('note')`, so a status echo carrying a note falls
        /// through and saves `delivery_comment`. A cancelled or returned order can never be
        /// moved again, so a note is the ONLY thing a merchant can still record against it --
        /// including why it was cancelled. Gating Confirm on the status comparison alone would
        /// have removed that, silently, on the orders where it matters most.
        await openSheetFor(tester, kFourCombinations.first, from);

        AppButton confirm() => tester.widget<AppButton>(
              find.widgetWithText(AppButton, 'confirm_update'.tr),
            );

        expect(confirm().onPressed, isNull, reason: 'premise: nothing to submit yet');

        await tester.enterText(
            find.widgetWithText(TextField, 'add_status_note'.tr), 'goods returned to shelf');
        await pumpFrames(tester, frames: 10);

        expect(confirm().onPressed, isNotNull,
            reason: 'a note was typed on a closed order and Confirm stayed dead, so the one '
                'thing still recordable against that order could not be submitted');

        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the closed sentence is Arabic in an Arabic locale', (tester) async {
      // The two new strings are in `ar.dart` and `en.dart` both; this is what proves the
      // ARABIC one is the one that renders, rather than the key or the English.
      final rtl = kFourCombinations.firstWhere((c) => c.name == 'light-rtl');
      await openSheetFor(tester, rtl, 2);

      expect(find.text('هذا الطلب مُغلق، لذا لا يمكن تغيير حالته.'), findsOneWidget,
          reason: 'the closed sentence did not render in Arabic');
      expect(find.text('This order is closed, so its status cannot be changed.'),
          findsNothing);
    });
  });

  group('an open order', () {
    testWidgets('Confirm is dead until a move is chosen, and live once it is', (tester) async {
      await openSheetFor(tester, kFourCombinations.first, 0);

      AppButton confirm() => tester.widget<AppButton>(
            find.widgetWithText(AppButton, 'confirm_update'.tr),
          );

      expect(confirm().onPressed, isNull,
          reason: 'the sheet opens with the order\'s own status selected, which is not a move');

      // 4 Confirmed is permitted out of 0 Pending.
      await tester.tap(find.text(StatusBadgeHelper.getOrderDescription(4)));
      await pumpFrames(tester, frames: 10);

      expect(confirm().onPressed, isNotNull,
          reason: 'a permitted move was selected and Confirm stayed dead');

      expect(tester.takeException(), isNull);
    });

    testWidgets('a note alone arms Confirm, with no status change', (tester) async {
      await openSheetFor(tester, kFourCombinations.first, 0);

      AppButton confirm() => tester.widget<AppButton>(
            find.widgetWithText(AppButton, 'confirm_update'.tr),
          );

      expect(confirm().onPressed, isNull, reason: 'premise: nothing to submit yet');

      await tester.enterText(
          find.widgetWithText(TextField, 'add_status_note'.tr), 'customer called');
      await pumpFrames(tester, frames: 10);

      expect(confirm().onPressed, isNotNull,
          reason: 'a note-only submission is a real request the server honours and the sheet '
              'would not let it be made');

      // And clearing it disarms the button again, so the rule is the note's CONTENT and not
      // merely that the field was ever touched.
      await tester.enterText(
          find.widgetWithText(TextField, 'add_status_note'.tr), '   ');
      await pumpFrames(tester, frames: 10);

      expect(confirm().onPressed, isNull,
          reason: 'whitespace is not a note, and submitting it is the echo this guards');

      expect(tester.takeException(), isNull);
    });

    testWidgets('the current status cannot be selected as a move', (tester) async {
      await openSheetFor(tester, kFourCombinations.first, 4);

      // Tapping the order's own row must not arm Confirm: it is drawn for information.
      await tester.tap(find.text(StatusBadgeHelper.getOrderDescription(4)));
      await pumpFrames(tester, frames: 10);

      final button = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'confirm_update'.tr),
      );

      expect(button.onPressed, isNull,
          reason: 'the current-status row behaved as a selectable move');

      expect(tester.takeException(), isNull);
    });

    testWidgets('the current status is labelled in words, not only by the tick', (tester) async {
      await openSheetFor(tester, kFourCombinations.first, 5);

      expect(find.text('current_order_status'.tr), findsOneWidget,
          reason: 'nothing on the sheet said which row is the order\'s own state, so once a '
              'merchant picks a target the tick moves and the fact is gone');
    });
  });
}
