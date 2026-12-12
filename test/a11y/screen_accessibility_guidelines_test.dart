import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/customers/customer_controller.dart';
import 'package:store_go_app/core/controller/home_controller/new_coupon_controller.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/view/new_widgets/filter_tabs.dart';
import 'package:store_go_app/view/screen/coupon_screen/coupon_screen.dart';
import 'package:store_go_app/view/screen/customers/customer_screen.dart';
import 'package:store_go_app/view/screen/order_screen/order_screen.dart';
import 'package:store_go_app/view/screen/product_screen/products_screen.dart';
import 'package:store_go_app/view/widget/common_appbar_widget.dart';

import '../support/a11y_sweep.dart';
import '../support/golden_harness.dart';
import '../support/list_page_fixtures.dart';
import '../support/screen_harness.dart';

/// THE FRAMEWORK'S OWN ACCESSIBILITY GUIDELINES, RUN AGAINST MOUNTED SCREENS.
/// =================================================================================================
///
/// WHY THIS EXISTS BESIDE 27 OTHER FILES IN `test/a11y/`. Two of them already cover this ground --
/// and neither could see either defect this file was written after finding:
///
///   * `icon_button_names_test.dart` is a SOURCE CENSUS over `lib/` for icon-only **`IconButton`**
///     widgets. The products screen's category filter is a `GestureDetector` wrapping a
///     `Container` with an `Icon`, so it is the same defect in a spelling that census does not
///     look for. It had **no accessible name at all** -- the only way to filter the catalogue,
///     announcing nothing under TalkBack or VoiceOver.
///   * `tap_target_size_test.dart` pumps the button COMPONENTS in isolation and pins each at
///     `kMinInteractiveDimension`. It cannot see a control that is small on a SCREEN: the app
///     bar's primary action -- "New Product", "New Order", "Add Customer", "Add Coupon" -- was
///     **35.6dp tall**, below Material's 48 and Apple HIG's 44, on four merchant screens at once.
///
/// Both were found by `AccessibilityGuideline.evaluate` against the real semantics tree of a
/// mounted screen, which is the instrument neither existing file uses -- nothing in this
/// repository called `meetsGuideline` before. A guideline does not care what a control is built
/// from, so a spelling nobody thought of cannot hide from it. That is the inverted-census rule
/// this project keeps relearning, in the framework's own implementation rather than ours.
///
/// THE TAP-TARGET DEFECT IS THE ONE NO WIDGET TEST CAN EVER SEE: `tester.tap` hits a 35.6dp
/// target perfectly, and a thumb does not. Every test in this repository would have gone on
/// passing for as long as the control existed.
///
/// WHAT IS DRIVEN: four screens x two states x four combinations = 32 cases. The ERROR state
/// needs an **HTTP 500** -- a `{"status": 0}` body at HTTP 200, which is what
/// `ApiResponser::error()` really returns by default, routes none of these screens to their error
/// state, so a refusal stubbed that way silently tests the loaded screen twice.
///
/// ARABIC IS DRIVEN, NOT ASSUMED. A name present in English and absent in Arabic is the half-done
/// case, and `labeledTapTargetGuideline` reads the label the merchant's own locale produces --
/// the RTL cases above reported `"إضافة عميل"` and `"منتج جديد"` by name while they were failing
/// on size, which is how we know the check is reading the real localised tree.
///
/// WHAT IT DOES NOT COVER, named rather than implied:
///   * CONTRAST. `textContrastGuideline` is deliberately not run here: this repository measures
///     contrast off rendered pixels in sixteen dedicated files, because the guideline's own
///     sampling cannot see a translucent tint composited over a card -- which is the measurement
///     that produced `GAP-269`..`GAP-272`.
///   * Four screens, not six: `list_page_fixtures.dart` publishes a page fixture for these four.
///   * Anything reachable only by navigation -- a bottom sheet, a dialog, a pushed detail screen.
///     Those have their own files; this one is the list surfaces a merchant starts from.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  final cases = <String, ({String endpoint, Object body, Widget Function() build, void Function() register})>{
    'customers': (
      endpoint: 'customerlist',
      body: customerListPage(),
      build: () => const CustomerScreen(),
      register: () { Get.put(CustomerController()); },
    ),
    'products': (
      endpoint: 'productlist',
      body: productListPage(),
      build: () => const ProductsScreen(isBack: false),
      register: () { Get.put(ProductController()); },
    ),
    'coupons': (
      endpoint: 'couponlist',
      body: couponListPage(),
      build: () => const CouponScreen(),
      register: () { Get.put(NewCouponController()); },
    ),
    'orders': (
      endpoint: 'orderlist',
      body: orderListPage(),
      build: () => const OrderScreen(),
      register: () { Get.put(OrderController()); },
    ),
  };

  for (final entry in cases.entries) {
    for (final state in <String, int>{'loaded': 200, 'error': 500}.entries) {
      for (final combination in kFourCombinations) {
        testWidgets('${entry.key} (${state.key}) in ${combination.name}', (tester) async {
          final api = ApiStub()
            ..on('toporder', <String, Object?>{'status': 1, 'data': <Object?>[]})
            ..on(entry.value.endpoint, entry.value.body, status: state.value);

          await pumpScreen(
            tester,
            entry.value.build(),
            api: api,
            combination: combination,
            register: entry.value.register,
          );
          await drainToasts(tester);

          /// PREMISE. A screen that rendered no tappable node passes both guidelines for the
          /// wrong reason, which is this project's most common failure mode.
          final tappable = find.byWidgetPredicate(
            (w) => w is InkWell || w is GestureDetector || w is IconButton ||
                w is ElevatedButton || w is TextButton || w is OutlinedButton,
          );
          expect(
            tappable.evaluate().length,
            greaterThanOrEqualTo(2),
            reason: '${entry.key} rendered fewer than two tappable widgets in '
                '${combination.name}, so a clean guideline result means nothing. Either the '
                'fixture stopped parsing or the screen stopped rendering.',
          );

          /// `ensureSemantics` is REQUIRED: without the handle the semantics tree is not built
          /// in a widget test and both guidelines evaluate an empty tree, which passes.
          final handle = tester.ensureSemantics();
          try {
            await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
            await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          } finally {
            handle.dispose();
          }

          /// AND THEN THE REST OF THE LIST. Everything above judges the FIRST SCREENFUL, and
          /// these four are the longest surfaces in the app: a list screen's whole purpose is to
          /// be longer than the window. A row below the fold is never built, so it has no render
          /// object, no semantics node, and no guideline can fail on it -- which made a clean
          /// verdict here a clean verdict over an unknown. Measured on the five pushed detail
          /// screens: every finding in that batch, seven accessibility findings and one layout
          /// break, was past the first screenful.
          ///
          /// INSIDE `runWithApi`, AND THAT MATTERS MORE HERE THAN ANYWHERE ELSE. Three of these
          /// four screens fetch the NEXT PAGE when the list nears its end, and a fetch started
          /// after `pumpScreen` has returned runs outside the zone the stub lives in -- so it
          /// would reach the real `http` client, and the screen would render whatever that
          /// failure produces while this case reported on a healthy list. The pickers in
          /// `navigated_surface_accessibility_test.dart` were doing exactly that.
          await runWithApi(api, () async {
            final SweepResult swept = await sweepSurface(
              tester,
              size: kGoldenDesignSize,
              pump: () => pumpFrames(tester, frames: 8),
              onOffset: () =>
                  expectLater(tester, meetsGuideline(labeledTapTargetGuideline)),
            );

            expectSweepSawSomething(swept, '${entry.key} (${state.key})');
            expectEveryTargetReachable(swept, '${entry.key} (${state.key})');
          });

          /// AFTER the sweep, because the sweep is where the next-page fetch happens. A list
          /// driven to its end outside the stub's zone renders whatever the escaped request
          /// produced, and the offsets after that point would be judged against it.
          expectNoRealNetwork('${entry.key} (${state.key})');

          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  /// THE TWO REPAIRS KEPT THEIR LOOK, which is the whole argument for fixing the HIT AREA rather
  /// than the painted box: enlarging what is drawn would overturn a visual decision somebody
  /// made. So the painted sizes are pinned here -- a later "simplification" that drops the
  /// `SizedBox`/`Center` pair and simply grows the `Container` would satisfy the guidelines above
  /// and silently change four screens.
  group('the repairs grew the target and not the picture', () {
    testWidgets('the products category filter still paints a 44dp circle', (tester) async {
      final api = ApiStub()
        ..on('productlist', productListPage());

      await pumpScreen(tester, const ProductsScreen(isBack: false), api: api,
          register: () { Get.put(ProductController()); });
      await drainToasts(tester);

      final circle = find.ancestor(
        of: find.byIcon(Icons.filter_list),
        matching: find.byType(Container),
      );
      expect(circle, findsWidgets);

      final painted = tester.getSize(circle.first);
      expect(painted.height, closeTo(44, 0.5),
          reason: 'the filter circle grew to earn its tap target. The hit area is supposed to '
              'grow and the circle is not -- see SmallCommonIconButton for the same decision.');
      expect(painted.width, closeTo(44, 0.5));

      /// AND THE HIT AREA REALLY IS BIGGER -- a `SizedBox` without `HitTestBehavior.opaque` is
      /// decoration, and looks identical on screen. This is the half of the fix that is usually
      /// written wrong.
      final target = find.ancestor(
        of: find.byIcon(Icons.filter_list),
        matching: find.byType(SizedBox),
      );
      expect(
        tester.getSize(target.first).height,
        greaterThanOrEqualTo(kMinInteractiveDimension),
        reason: 'the filter control has no enlarged hit area at all',
      );
    });

    /// AND THE MARGIN HAS TO ANSWER A TAP, which the guidelines above CANNOT check and which my
    /// own first pass got away with. Measured: deleting `HitTestBehavior.opaque` from the app
    /// bar's action left all 32 guideline cases GREEN, because a guideline reads the semantics
    /// node's RECT -- the 48dp `SizedBox` -- and cannot tell a real hit area from a decorative
    /// one. `tap_target_size_test.dart` already records this trap for `SmallCommonIconButton`
    /// ('the extended margin actually responds to a tap'); these two repairs need the same
    /// guard or they can be reverted to decoration without a single test going red.
    testWidgets('the app bar action answers a tap in its new margin', (tester) async {
      var taps = 0;

      /// Through `pumpScreen`, not a bare `pumpWidget`: `simpleAppBar` reads `Get.height` and
      /// the app's own fonts and ScreenUtil surface, and a hand-rolled `ScreenUtilInit` throws
      /// a null-check before the bar is ever built.
      /// Through `pumpScreen`, and inside a `Builder`: `simpleAppBar` reads `Get.height` AS IT
      /// IS CALLED, so calling it in the test body throws a null check before anything is
      /// pumped -- GetX has no window yet. The real screens call it inside `build`, and this has
      /// to do the same to be the same code path.
      await pumpScreen(
        tester,
        Builder(
          builder: (context) => Scaffold(
            appBar: simpleAppBar(
              title: 'Products',
              label: 'New Product',
              onNewLabelTap: () => taps++,
            ) as PreferredSizeWidget,
            body: const SizedBox.shrink(),
          ),
        ),
        api: ApiStub(),
      );

      final box = find.ancestor(
        of: find.text('New Product'),
        matching: find.byType(SizedBox),
      );
      expect(box, findsWidgets, reason: 'the action has no enlarged hit area at all');

      final rect = tester.getRect(box.first);
      expect(rect.height, greaterThanOrEqualTo(kMinInteractiveDimension));

      /// A point inside the 48dp target and OUTSIDE the painted pill: two logical pixels below
      /// the pill's bottom edge, horizontally centred. If the SizedBox is decoration this misses
      /// and `taps` stays 0.
      final pill = tester.getRect(
        find.ancestor(of: find.text('New Product'), matching: find.byType(Container)).first,
      );
      expect(pill.height, lessThan(kMinInteractiveDimension),
          reason: 'the pill grew to meet the minimum, which is the visual change this repair '
              'deliberately avoided -- so this margin test no longer tests anything');

      await tester.tapAt(Offset(pill.center.dx, pill.bottom + 2));
      await tester.pump();

      expect(taps, 1,
          reason: 'a tap inside the 48dp target but outside the painted pill did nothing, so the '
              'enlarged hit area is decoration. `HitTestBehavior.opaque` is what makes the '
              'transparent margin tappable, and without it this looks identical on screen.');
    });

    /// THE THIRD REPAIR OF THE SAME SHAPE, on the order list's status filter. All ten tabs
    /// measured 36.0dp tall -- the control that decides which orders a merchant is looking at --
    /// and the pill is deliberately still 36dp, with the extra height carried by a transparent
    /// `SizedBox`/`Center` pair.
    testWidgets('the order status tab still paints a 36dp pill and answers a tap above it',
        (tester) async {
      var changed = -1;

      await pumpScreen(
        tester,
        Builder(
          builder: (BuildContext context) => Scaffold(
            body: orderStatusTabsWidget(
              context: context,
              selectedIndex: 0,
              onChanged: (int index) => changed = index,
            ),
          ),
        ),
        api: ApiStub(),
      );
      await pumpFrames(tester);

      final Finder pill = find.ancestor(
        of: find.text('all_orders'.tr),
        matching: find.byType(Container),
      );
      expect(pill, findsWidgets, reason: 'the first status tab did not render');

      final Rect painted = tester.getRect(pill.first);
      expect(painted.height, closeTo(36, 1),
          reason: 'the painted pill grew to meet the minimum. The hit area is supposed to grow '
              'and the pill is not -- and if the pill is now 48dp the tap assertion below is '
              'aiming inside it and proves nothing');

      final Finder target = find.ancestor(
        of: find.text('all_orders'.tr),
        matching: find.byType(SizedBox),
      );
      expect(tester.getSize(target.first).height,
          greaterThanOrEqualTo(kMinInteractiveDimension),
          reason: 'the status tab has no enlarged hit area at all');

      /// ONE LOGICAL PIXEL INSIDE THE TOP OF THE 48dp BOX AND ABOVE THE PILL. Without
      /// `HitTestBehavior.opaque` the transparent margin lets the tap through and `changed`
      /// stays -1, while the screen looks exactly the same.
      await tester.tapAt(Offset(painted.center.dx, painted.top - 2));
      await tester.pump();

      expect(changed, 0,
          reason: 'a tap inside the 48dp target but above the painted pill did nothing, so the '
              'enlarged hit area is decoration');
    });
  });
}
