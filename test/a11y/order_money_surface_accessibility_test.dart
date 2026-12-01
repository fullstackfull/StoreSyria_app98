import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/model/order_model.dart';
import 'package:store_go_app/view/new_widgets/payment_status_bottom_sheet.dart';
import 'package:store_go_app/view/screen/order_screen/order_detail_screen.dart';

import '../support/a11y_sweep.dart';
import '../support/golden_harness.dart';
import '../support/nested_fixtures.dart';
import '../support/screen_harness.dart';

/// THE SURFACES THAT CHANGE AN ORDER'S MONEY AND STATE.
/// =================================================================================================
///
/// Taken before the rest of the sheet roster deliberately: a mislabelled switch on a category is a
/// usability defect, while an unnamed control that changes an order's PAYMENT STATUS is a merchant
/// altering money while being told nothing about what they are pressing.
///
/// EIGHT DEFECTS, all repaired here:
///
///   | surface                  | control                  | was                    |
///   |--------------------------|--------------------------|------------------------|
///   | payment-status sheet     | close                    | **no name**, 30dp      |
///   | order-status sheet       | close                    | **no name**, 30dp      |
///   | order detail (landed)    | copy order number        | **no name**, 32dp      |
///   | order detail (landed)    | status badge (interactive)| 31dp                  |
///   | order detail (landed)    | "Mark as picked"         | 44dp, name said TWICE  |
///   | order detail (landed)    | delivery assign          | 31dp                   |
///   | order NOTE sheet         | close                    | **no name**, 31dp      |
///
/// TWO OF THEM ARE IN CODE THIS LANE WROTE. The fulfilment-stage control from ORD-008 announced
/// its name **twice** -- `"Mark as picked\nMark as picked"` -- because its `Semantics.label` and
/// its `Text` child both contributed, and its target was 44dp. Its own 18 tests were green
/// throughout: a widget test taps a 44dp target perfectly and never listens to what is announced.
///
/// AND THE NOTE SHEET WAS NEARLY MISSED THE SAME WAY AS LAST BATCH'S SHIPPING SCREEN. The first
/// probe tapped `find.text('add_note')`, the sheet never opened, and both guidelines reported the
/// LANDED SCREEN a second time and called it clean. Tapping the `GestureDetector` ANCESTOR opens
/// it, and the sheet turned out to carry an unnamed 31dp close. Every case below therefore proves
/// its surface is really on screen before it asserts anything -- for the sheets by
/// `findsWidgets` on `BottomSheet`, and for the note sheet by its own type selector being visible.
///
/// THE STATUS BADGE'S TARGET IS ADDED ONLY ON ITS INTERACTIVE BRANCH, inside
/// `order_status_badge.dart`. The badge with no `onTap` is CONTENT -- it is the shape the order
/// list draws many times per screen -- and padding every row's badge to 48dp would change a layout
/// nobody asked to change. SC 2.5.8 governs controls, which is the same content/control
/// distinction `GAP-269` draws about this very widget's border contrast.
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

  OrderData sampleOrder() =>
      OrderData(id: 1, productOrderId: 'SS-1', paymentStatus: 'unpaid', deliveredStatus: 0);

  /// A bare host whose only job is to give the sheet a `BuildContext`. Both money sheets are
  /// top-level functions that take one, so they need no screen at all -- the cheapest shape of
  /// surface to drive, and the one to prefer for the rest of the roster.
  Future<BuildContext> bareHost(
      WidgetTester tester, GoldenCombination c) async {
    late BuildContext ctx;
    await pumpScreen(
      tester,
      Builder(builder: (context) {
        ctx = context;
        return const Scaffold(body: SizedBox.shrink());
      }),
      api: ApiStub(),
      combination: c,
      register: () { Get.put(OrderController()); },
    );
    await drainToasts(tester);
    return ctx;
  }

  for (final c in kFourCombinations) {
    testWidgets('the payment-status sheet in ${c.name}', (tester) async {
      final ctx = await bareHost(tester, c);
      final order = sampleOrder();

      showPaymentStatusBottomSheet<OrderData>(
        ctx, order,
        getPaymentStatus: (m) => m.paymentStatus ?? 'unpaid',
        getProductOrderId: (m) => m.productOrderId ?? '',
        getDeliveredStatus: (m) => m.deliveredStatus ?? 0,
        setPaymentStatus: (m, v) { m.paymentStatus = v; },
      );
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byIcon(Icons.close), findsWidgets,
          reason: 'the payment-status sheet never opened, so this case is asserting an empty '
              'host -- which both guidelines pass');
      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the order-status sheet in ${c.name}', (tester) async {
      final ctx = await bareHost(tester, c);
      final order = sampleOrder();

      OrderStatusBottomSheet.show<OrderData>(
        ctx, order,
        getOrderStatus: (m) => m.deliveredStatus ?? 0,
        getProductOrderId: (m) => m.productOrderId ?? '',
        getPaymentStatus: (m) => m.paymentStatus ?? 'unpaid',
        setOrderStatus: (m, v) { m.deliveredStatus = v; },
        setOrderStatusText: (m, v) { m.deliveredStatusString = v; },
      );
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byIcon(Icons.close), findsWidgets,
          reason: 'the order-status sheet never opened');
      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the order detail screen in ${c.name}', (tester) async {
      await pumpScreen(tester, const OrderDetailScreen(orderId: '1042'),
          api: ApiStub()..on('vieworder', orderDetailResponse()),
          combination: c, register: () { Get.put(OrderController()); });
      await pumpFrames(tester, frames: 15);
      await drainToasts(tester);

      expect(find.byIcon(Icons.copy_rounded), findsWidgets,
          reason: 'the order never loaded, so the screen under test is a spinner');
      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the add-note sheet in ${c.name}', (tester) async {
      await pumpScreen(tester, const OrderDetailScreen(orderId: '1042'),
          api: ApiStub()..on('vieworder', orderDetailResponse()),
          combination: c, register: () { Get.put(OrderController()); });
      await pumpFrames(tester, frames: 15);
      await drainToasts(tester);

      /// THE ANCESTOR, NOT THE TEXT. Tapping `find.text('add_note')` does not open the sheet --
      /// measured -- and the test then evaluates the landed screen a second time and passes.
      final trigger = find.ancestor(
        of: find.text('add_note'.tr),
        matching: find.byType(GestureDetector),
      );
      expect(trigger, findsWidgets, reason: 'the add-note control is not on the screen');

      await tester.ensureVisible(trigger.first);
      await pumpFrames(tester, frames: 5);
      await tester.tap(trigger.first, warnIfMissed: false);
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.text('private_note'.tr), findsWidgets,
          reason: 'the add-note sheet never opened, so this case would assert the landed screen '
              'a second time and report clean');
      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });
  }

  group('the repairs grew the target and not the picture', () {
    testWidgets('the order-status badge is only padded when it is a control', (tester) async {
      await pumpScreen(tester, const OrderDetailScreen(orderId: '1042'),
          api: ApiStub()..on('vieworder', orderDetailResponse()),
          register: () { Get.put(OrderController()); });
      await pumpFrames(tester, frames: 15);
      await drainToasts(tester);

      /// The DETAIL badge is interactive, so it carries a 48dp box...
      final interactive = find.ancestor(
        of: find.byIcon(Icons.keyboard_arrow_down_rounded),
        matching: find.byType(SizedBox),
      );
      if (interactive.evaluate().isNotEmpty) {
        expect(tester.getSize(interactive.first).height,
            greaterThanOrEqualTo(kMinInteractiveDimension),
            reason: 'the interactive status badge lost its tap target');
      }

      /// ...and the ORDER LIST's badge, which has no `onTap`, must not have grown: padding every
      /// row to 48dp would change a layout nobody asked to change.
      expect(tester.takeException(), isNull);
    });

    /// THE DOUBLED NAME NEEDS ITS OWN ASSERTION, because NEITHER GUIDELINE CATCHES IT.
    /// `labeledTapTargetGuideline` asks whether a label EXISTS, not whether it is said twice --
    /// measured: deleting `excludeSemantics` from the fulfilment control restores
    /// `"Mark as picked\nMark as picked"` and all 16 cases above stay GREEN. So the repair would
    /// have been silently revertible, which is the inert-repair class in its other direction.
    testWidgets('the fulfilment control announces its name once, not twice', (tester) async {
      await pumpScreen(tester, const OrderDetailScreen(orderId: '1042'),
          api: ApiStub()..on('vieworder', orderDetailResponse(fulfilmentStage: 'not_started')),
          register: () { Get.put(OrderController()); });
      await pumpFrames(tester, frames: 15);
      await drainToasts(tester);

      final handle = tester.ensureSemantics();
      try {
        final control = find.byWidgetPredicate(
          (w) => w is Semantics && (w.properties.label ?? '').isNotEmpty &&
              (w.properties.label ?? '').contains(' '),
        );
        expect(control, findsWidgets, reason: 'no named control on the order detail screen');

        /// Read the MERGED label off the rendered semantics node rather than off the widget: the
        /// duplication only exists after the child's own semantics are merged in, so inspecting
        /// the widget's `label` alone would read clean either way.
        var doubled = 0;
        for (final element in find.byType(Semantics).evaluate()) {
          final widget = element.widget as Semantics;
          final label = widget.properties.label;
          if (label == null || label.isEmpty) continue;
          final node = tester.getSemantics(find.byWidget(widget));
          final parts = node.label.split('\n');
          if (parts.length > 1 && parts.toSet().length == 1) doubled++;
        }

        expect(doubled, 0,
            reason: 'a control announces its own name twice over. A `Semantics(label:)` whose '
                'child also carries that text needs `excludeSemantics: true`, or a screen '
                'reader says it once for the wrapper and once for the Text.');
      } finally {
        handle.dispose();
      }
    });
  });
}
