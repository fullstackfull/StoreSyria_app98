import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/customers/customer_controller.dart';
import 'package:store_go_app/core/controller/home_controller/new_coupon_controller.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/view/screen/coupon_screen/coupon_screen.dart';
import 'package:store_go_app/view/screen/customers/customer_screen.dart';
import 'package:store_go_app/view/screen/product_screen/products_screen.dart';

import '../support/a11y_sweep.dart';
import '../support/golden_harness.dart';
import '../support/list_page_fixtures.dart';
import '../support/screen_harness.dart';

/// THE SURFACES A MERCHANT REACHES BY TAPPING, NOT BY LANDING.
/// =================================================================================================
///
/// `screen_accessibility_guidelines_test.dart` drives the four list screens a merchant lands on.
/// Nothing drove a surface reached by NAVIGATION -- and the control that file repaired, the
/// products category filter, OPENS A BOTTOM SHEET that no check had ever looked at.
///
/// Opening three of them found **six** defects, every one of them real and all now repaired:
///
///   | sheet     | control                           | was                      |
///   |-----------|-----------------------------------|--------------------------|
///   | products  | Reset / إلغاء الفلترة             | 31dp tall                |
///   | coupons   | generate-code button (autorenew)  | **no accessible name**   |
///   | coupons   | discount-type switch              | **no name**, 39dp        |
///   | coupons   | status switch                     | **no name**, 39dp        |
///   | coupons   | close plate                       | 42dp                     |
///   | customers | close plate                       | **no name**, 42dp        |
///   | customers | status switch                     | **no accessible name**   |
///
/// FOUR OF THE SEVEN WERE LEVEL-A NAME FAILURES, and three of those were TOGGLES: a switch with
/// no label announces its STATE and never its subject, so TalkBack said "on" without saying what
/// was on. The visible `Text` beside each one is a sibling, not a name, and a screen reader does
/// not infer one.
///
/// AND `icon_button_names_test.dart` COULD SEE NONE OF THEM. It walks `lib/` for icon-only
/// **`IconButton`** widgets; the generate-code control is an `OutlinedButton`, the customer close
/// is an `InkWell`, and a switch is neither. That is the third distinct spelling of this defect
/// this lane has met, and the argument for driving the surface rather than widening the census.
///
/// ARABIC IS WHY TWO OF THEM WERE FOUND AT ALL. The coupon sheet's two switches are **below the
/// fold in English and on screen in Arabic** -- the sheet is `isScrollControlled` and the
/// Arabic text wraps differently -- and a guideline only evaluates what is rendered. An
/// English-only pass reports this sheet clean.
///
/// EVERY REPAIR GROWS THE TARGET AND NOT THE PICTURE. The Reset button keeps `minimumSize:
/// Size.zero` and its padding and only swaps `shrinkWrap` for `padded`; the close plates stay
/// 42dp with the button moved OUTSIDE them; the Cupertino switches keep their own size inside a
/// `kMinInteractiveDimension` box. One repair had to be measured twice: putting `constraints` on
/// an `IconButton` whose decorated 42dp `Container` was still its PARENT changed nothing,
/// because the parent clamps.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Map<String, Object?> createProduct() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'category': <Object?>[
            <String, Object?>{'id': 1, 'name': 'عطور', 'status': 1},
            <String, Object?>{'id': 2, 'name': 'Soap', 'status': 1},
          ],
          'tax': <Object?>[],
          'shipping': <Object?>[],
        },
      };

  /// Both guidelines against the open sheet. `ensureSemantics` is REQUIRED: without the handle
  /// the semantics tree is never built in a widget test and both guidelines evaluate an empty
  /// tree and pass.
  Future<void> assertAccessible(WidgetTester tester, String where) async {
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

  for (final combination in kFourCombinations) {
    testWidgets('the products category-filter sheet in ${combination.name}', (tester) async {
      final api = ApiStub()
        ..on('createproduct', createProduct())
        ..on('productlist', productListPage());

      await pumpScreen(tester, const ProductsScreen(isBack: false), api: api,
          combination: combination, register: () { Get.put(ProductController()); });
      await drainToasts(tester);

      await tester.tap(find.byIcon(Icons.filter_list), warnIfMissed: false);
      await pumpFrames(tester, frames: 20);
      /// A tap can raise a snackbar, and its 3s timer is still pending when the tree is
      /// disposed -- which fails as `A Timer is still pending`, an invariant violation that
      /// reads nothing like an accessibility result. Drained here as well as before the tap.
      await drainToasts(tester);

      /// PREMISE. `_showCategoryFilterBottomSheet` opens NOTHING when the category list is
      /// empty -- `if (addProductController.categoryTypeList.isEmpty) return;` -- and that list
      /// comes from `createproduct`, not `categorylist`. A fixture that stubs the wrong endpoint
      /// leaves this test asserting the LIST screen twice and reporting clean.
      expect(find.byType(BottomSheet), findsOneWidget,
          reason: 'the category sheet never opened, so nothing below is about a sheet');

      await assertAccessible(tester, 'products filter sheet');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the coupon editor sheet in ${combination.name}', (tester) async {
      final api = ApiStub()..on('couponlist', couponListPage());

      await pumpScreen(tester, const CouponScreen(), api: api,
          combination: combination, register: () { Get.put(NewCouponController()); });
      await drainToasts(tester);

      await tester.tap(find.byIcon(Icons.add).first, warnIfMissed: false);
      await pumpFrames(tester, frames: 20);
      /// A tap can raise a snackbar, and its 3s timer is still pending when the tree is
      /// disposed -- which fails as `A Timer is still pending`, an invariant violation that
      /// reads nothing like an accessibility result. Drained here as well as before the tap.
      await drainToasts(tester);

      expect(find.byType(BottomSheet), findsOneWidget,
          reason: 'the coupon sheet never opened');
      await assertAccessible(tester, 'coupon sheet');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the customer editor sheet in ${combination.name}', (tester) async {
      final api = ApiStub()..on('customerlist', customerListPage());

      await pumpScreen(tester, const CustomerScreen(), api: api,
          combination: combination, register: () { Get.put(CustomerController()); });
      await drainToasts(tester);

      await tester.tap(find.byIcon(Icons.add).first, warnIfMissed: false);
      await pumpFrames(tester, frames: 20);
      /// A tap can raise a snackbar, and its 3s timer is still pending when the tree is
      /// disposed -- which fails as `A Timer is still pending`, an invariant violation that
      /// reads nothing like an accessibility result. Drained here as well as before the tap.
      await drainToasts(tester);

      expect(find.byType(BottomSheet), findsOneWidget,
          reason: 'the customer sheet never opened');
      await assertAccessible(tester, 'customer sheet');
      expect(tester.takeException(), isNull);
    });
  }

  /// THE REPAIRS KEPT THEIR LOOK. Every one of them moved a TARGET; a later change that moves the
  /// PAINT instead would satisfy the guidelines above and silently resize three sheets.
  group('the repairs grew the target and not the picture', () {
    testWidgets('the coupon close plate is still 42dp', (tester) async {
      final api = ApiStub()..on('couponlist', couponListPage());
      await pumpScreen(tester, const CouponScreen(), api: api,
          register: () { Get.put(NewCouponController()); });
      await drainToasts(tester);
      await tester.tap(find.byIcon(Icons.add).first, warnIfMissed: false);
      await pumpFrames(tester, frames: 20);
      /// A tap can raise a snackbar, and its 3s timer is still pending when the tree is
      /// disposed -- which fails as `A Timer is still pending`, an invariant violation that
      /// reads nothing like an accessibility result. Drained here as well as before the tap.
      await drainToasts(tester);

      final plate = find.ancestor(
        of: find.byIcon(Icons.close_rounded),
        matching: find.byType(Container),
      );
      expect(plate, findsWidgets);
      expect(tester.getSize(plate.first).height, closeTo(42, 0.5),
          reason: 'the close plate grew to earn its tap target; only the hit area was supposed '
              'to move');
    });

    testWidgets('the coupon switches are still Cupertino and still 39dp tall', (tester) async {
      final api = ApiStub()..on('couponlist', couponListPage());
      await pumpScreen(tester, const CouponScreen(), api: api,
          register: () { Get.put(NewCouponController()); });
      await drainToasts(tester);
      await tester.tap(find.byIcon(Icons.add).first, warnIfMissed: false);
      await pumpFrames(tester, frames: 20);
      /// A tap can raise a snackbar, and its 3s timer is still pending when the tree is
      /// disposed -- which fails as `A Timer is still pending`, an invariant violation that
      /// reads nothing like an accessibility result. Drained here as well as before the tap.
      await drainToasts(tester);

      final switches = find.byType(CupertinoSwitch);
      expect(switches, findsWidgets,
          reason: 'the Cupertino switches were replaced with another control, which is a visual '
              'decision this repair deliberately did not make');

      expect(tester.getSize(switches.first).height, closeTo(39, 1.0),
          reason: 'the switch itself grew. The target is carried by the box around it, so the '
              'switch keeps the size somebody chose.');
    });
  });
}
