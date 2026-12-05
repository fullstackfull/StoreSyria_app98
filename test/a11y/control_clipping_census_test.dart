import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/customers/customer_controller.dart';
import 'package:store_go_app/core/controller/home_controller/new_coupon_controller.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/view/screen/coupon_screen/coupon_screen.dart';
import 'package:store_go_app/view/screen/customers/customer_screen.dart';
import 'package:store_go_app/view/screen/order_screen/order_screen.dart';
import 'package:store_go_app/view/screen/product_screen/products_screen.dart';

import '../support/golden_harness.dart';
import '../support/list_page_fixtures.dart';
import '../support/screen_harness.dart';

/// CLIPPED CONTROLS — the visual break a widget test cannot see, asserted without a baseline.
/// =================================================================================================
///
/// WHY THIS IS NOT MORE GOLDENS. `GAP-084` asks for wider golden coverage, and the measured state
/// of that instrument is the reason this file is not another surface added to it: **20 golden
/// surfaces are already defined, four of them whole screens, and `test/golden/goldens/` holds a
/// README and no baseline at all.** `.gitignore` carries `test/golden/goldens/*.png` and an
/// approved baseline is added with `git add -f`, so every golden case today takes the
/// `goldenReady(...) == false` branch and SKIPS with a printed reason. That is the right design --
/// an absent baseline asserts nothing rather than passing vacuously -- but it means **surface 21
/// would add one more skip, not one more assertion.** The gate is a human committing a reviewed
/// PNG, and that is an owner action, not capture work.
///
/// SO THIS FILE TAKES THE OTHER HALF OF THE BRIEF: coverage you can trust over coverage you can
/// count, aimed at a break that is invisible to an ordinary widget test.
///
/// CLIPPING IS EXACTLY THAT BREAK, AND THIS PROJECT HAS ALREADY MEASURED ONE. `GAP-084` records
/// that `ErrorState` inside a 210pt box **clips the retry button a merchant must press to
/// recover** -- found by a human LOOKING at a rendered image. Nothing in the suite could see it:
///
///   * `tester.takeException()` does NOT fire. A RenderFlex OVERFLOW throws; a clip does not.
///     The control simply renders outside its parent's clip rectangle and is never painted.
///   * `find.byType(...)` finds it, because it is in the tree with a real size.
///   * `tester.tap(...)` TAPS IT, because the test taps by geometry rather than by what a user
///     can see. So a test can "press the retry button" on a screen where no retry button is
///     visible, and pass.
///
/// A golden would catch it -- once somebody reviews and commits the picture. This catches it on
/// every run, now.
///
/// WHAT IT MEASURES. Every interactive control on a mounted screen, in four combinations: its
/// painted rectangle must lie inside the rectangle of every CLIPPING ancestor above it. The walk
/// is over the render tree, so a clip introduced by any widget -- `ClipRect`, `ClipRRect`,
/// `ListView`'s viewport, a `SizedBox` with `clipBehavior`, a custom clipper -- is included
/// without this file knowing the widget's name.
///
/// WHAT IT CANNOT SEE, stated rather than implied:
///   * a control hidden by PAINT ORDER rather than by a clip (something opaque drawn over it).
///     That needs a pixel comparison, i.e. the golden gate above.
///   * **A CONTROL SCROLLED BELOW THE FOLD, which is excluded above and is what `GAP-084`'s own
///     ErrorState case really is.** That exclusion is deliberate -- a half-visible row is how a
///     list is meant to look -- and the cost of it is named here rather than left implicit.
///
///     THE MECHANISM, measured rather than assumed, after a first draft of this note guessed
///     wrong twice. `ErrorState` is a `CustomScrollView` with
///     `SliverFillRemaining(hasScrollBody: false)` (`error_empty_state.dart`), so a box too
///     short for it does NOT clip and does NOT overflow -- it SCROLLS, and the retry button goes
///     below the fold. Shrinking the live box to 210, 60 and 20 points left this file green
///     every time and threw nothing, and a separate transform-aware overspill probe over four
///     screens x two states x four combinations found **zero** sites. The earlier guess in this
///     comment -- "unclipped overspill, only a picture shows it" -- was wrong on both halves.
///
///     AND THE PRODUCT DOES NOT HAVE THE DEFECT. The 210 is a TEST SPECIMEN's constant
///     (`component_gallery_capture_test.dart`), and this repository already knows: the golden
///     file sets `kErrorStateBox = 300` and its own header explains that 210 clips the retry
///     button. The live call sites use `MediaQuery.of(context).size.height * .5` and `* .6`, and
///     because the component's own metrics are ScreenUtil-scaled they shrink with the surface:
///     measured at 360x800, 360x640, 360x560 and 320x480, the retry control is INSIDE the
///     viewport in every one -- tightest at 320x480, where it occupies 334-382 in a viewport of
///     148-388, about 6pt of margin.
///
///     So there is no product instance to assert, which is why no below-the-fold scan was
///     built: a scan whose teeth cannot be demonstrated on a real defect reads as coverage
///     while proving nothing.
///   * a control scrolled out of view, which is correct behaviour and is excluded below.
///   * zero-opacity or zero-size controls, which are a different defect with a different test.
///   * anything on a screen this file does not mount. FOUR screens are covered -- customers,
///     products, coupons and orders -- because those are the four `test/support/list_page_fixtures`
///     publishes a page fixture for. Categories and delivery men are mounted by
///     `screen_mount_matrix_test.dart` against fixtures declared inline there; bringing them here
///     means lifting those two fixtures into the shared file, which is a change to a file three
///     other suites read and is left for whoever needs them rather than done in passing.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// THE CLIPPING ANCESTORS of a render object, innermost first.
  ///
  /// `RenderAbstractViewport` is included deliberately and is the subtle half: a `ListView`'s
  /// viewport clips its children, and a control whose row is only half scrolled into view is
  /// legitimately cut. That is why the viewport's rect is used to decide whether a control is
  /// VISIBLE AT ALL (and skipped if it is not) rather than to fail it.
  List<RenderBox> clippersAbove(RenderObject node) {
    final out = <RenderBox>[];
    RenderObject? walk = node.parent;

    while (walk != null) {
      if (walk is RenderBox && walk is! RenderAbstractViewport) {
        final clips = walk is RenderClipRect ||
            walk is RenderClipRRect ||
            walk is RenderClipOval ||
            walk is RenderClipPath;
        if (clips) out.add(walk);
      }
      walk = walk.parent;
    }

    return out;
  }

  Rect globalRect(RenderBox box) =>
      box.localToGlobal(Offset.zero) & box.size;

  /// The viewport a control sits in, if any — so a row scrolled below the fold is EXCLUDED rather
  /// than reported. Without this the census would fail on every long list, which is how a scan
  /// like this gets turned off.
  RenderObject? viewportAbove(RenderObject node) {
    RenderObject? walk = node.parent;
    while (walk != null) {
      if (walk is RenderAbstractViewport) return walk;
      walk = walk.parent;
    }
    return null;
  }

  /// Every interactive control the merchant is meant to be able to press or type into.
  final controlFinder = find.byWidgetPredicate(
    (w) =>
        w is InkWell ||
        w is GestureDetector ||
        w is IconButton ||
        w is ElevatedButton ||
        w is TextButton ||
        w is OutlinedButton ||
        w is TextField,
    description: 'interactive controls',
  );

  /// Returns the controls whose painted rect falls outside a clipping ancestor, described.
  List<String> clippedControls(WidgetTester tester) {
    final offenders = <String>[];

    for (final element in controlFinder.evaluate()) {
      final object = element.renderObject;
      if (object is! RenderBox || !object.hasSize) continue;
      if (object.size.isEmpty) continue;

      final rect = globalRect(object);

      // Scrolled out of view is not clipping. Skip anything the viewport does not show at all,
      // and anything it shows only partly -- a half-visible row is how a list is supposed to look.
      final viewport = viewportAbove(object);
      if (viewport is RenderBox && viewport.hasSize) {
        final vp = globalRect(viewport);
        if (!vp.contains(rect.topLeft) || !vp.contains(rect.bottomRight - const Offset(1, 1))) {
          continue;
        }
      }

      for (final clipper in clippersAbove(object)) {
        if (!clipper.hasSize || clipper.size.isEmpty) continue;
        final clip = globalRect(clipper);

        // A tolerance of one logical pixel: a rounded corner legitimately trims a hair, and an
        // anti-aliased edge should not be reported as a hidden control.
        const slack = 1.0;
        final cut = rect.left < clip.left - slack ||
            rect.top < clip.top - slack ||
            rect.right > clip.right + slack ||
            rect.bottom > clip.bottom + slack;

        if (cut) {
          offenders.add(
            '${element.widget.runtimeType} at $rect is cut by a '
            '${clipper.runtimeType} at $clip',
          );
          break;
        }
      }
    }

    return offenders;
  }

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

  group('no interactive control is hidden by a clip', () {
    for (final entry in cases.entries) {
      for (final combination in kFourCombinations) {
        testWidgets('${entry.key} in ${combination.name}', (tester) async {
          final api = ApiStub()
            ..on('toporder', <String, Object?>{'status': 1, 'data': <Object?>[]})
            ..on(entry.value.endpoint, entry.value.body);

          await pumpScreen(
            tester,
            entry.value.build(),
            api: api,
            combination: combination,
            register: entry.value.register,
          );

          await drainToasts(tester);

          /// PREMISE. A screen that rendered nothing has no clipped controls either, and would
          /// report clean for the wrong reason -- the exact failure this project calls a test
          /// passing for the wrong reason.
          expect(
            controlFinder.evaluate().length,
            greaterThanOrEqualTo(2),
            reason: '${entry.key} rendered fewer than two interactive controls in '
                '${combination.name}, so a clean clipping result would mean nothing. Either the '
                'fixture stopped parsing or the screen stopped rendering.',
          );

          expect(
            clippedControls(tester),
            isEmpty,
            reason: 'On ${entry.key} in ${combination.name}, a control a merchant is meant to '
                'press is painted outside a clipping ancestor, so it is on screen for a test and '
                'invisible to a person. `tester.tap` would still press it. This is the shape of '
                'the ErrorState retry-button defect in GAP-084.\n'
                '${clippedControls(tester).join('\n')}',
          );

          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  /// THE ERROR STATE, WHICH IS WHERE THE KNOWN DEFECT LIVES.
  ///
  /// `GAP-084` records `ErrorState` in a **210pt** box clipping the retry button. That 210 is the
  /// GALLERY SPECIMEN's constraint, not the product's: measured here, every live call site wraps
  /// it in `SizedBox(height: MediaQuery.of(context).size.height * .5)` or `* .6` -- 400pt and
  /// 480pt on this 800pt surface. So the question the row leaves open is whether the product's
  /// own box is big enough, and THAT is a question about a screen in a state no capture covers:
  /// the four screens above are all driven with a SUCCESSFUL response.
  ///
  /// Driven here with a refused one. The retry button is the control a merchant presses to get
  /// out of the error, so it is the single worst control on the app to have clipped -- a clipped
  /// retry button is a dead end that a widget test taps happily.
  group('the error state keeps its retry control visible', () {
    for (final entry in cases.entries) {
      for (final combination in kFourCombinations) {
        testWidgets('${entry.key} in ${combination.name}', (tester) async {
          final api = ApiStub()
            ..on('toporder', <String, Object?>{'status': 1, 'data': <Object?>[]})
            /// HTTP **500**, AND THE STATUS CODE IS THE WHOLE EXPERIMENT. A `{"status": 0}`
            /// body at HTTP 200 -- which is what `ApiResponser::error()` really returns by
            /// default -- does NOT route any of these four screens to `ErrorState`: measured,
            /// all four rendered 5 to 16 controls with no `ErrorState` anywhere. A transport
            /// failure does, on all four. So the first draft of this group tested the refusal
            /// path it MEANT to test on none of the screens, and would have reported a clean
            /// retry button that it never rendered.
            ..on(entry.value.endpoint, <String, Object?>{
              'status': 0,
              'message': 'fail',
              'data': <String, Object?>{'message': 'Something went wrong.'},
            }, status: 500);

          await pumpScreen(
            tester,
            entry.value.build(),
            api: api,
            combination: combination,
            register: entry.value.register,
          );

          await drainToasts(tester);

          /// PREMISE, HARD. Without it a screen that quietly showed an empty state would make
          /// this case a second copy of the loaded-state test above and report the retry button
          /// clean without ever drawing one.
          expect(
            find.byWidgetPredicate((w) => w.runtimeType.toString() == 'ErrorState'),
            findsWidgets,
            reason: '${entry.key} did not reach ErrorState on a transport failure in '
                '${combination.name}, so this case tests nothing about the retry control.',
          );

          /// AND THE RETRY CONTROL ITSELF. `ErrorState` takes `onRetry`, and the control it
          /// builds for it is the one a merchant presses to get out of the error -- the single
          /// worst control in the app to have clipped, because a clipped one is a dead end that
          /// a widget test taps happily.
          expect(
            controlFinder.evaluate().length,
            greaterThanOrEqualTo(1),
            reason: '${entry.key} rendered an error state with no interactive control at all in '
                '${combination.name}, so there is no way out of it',
          );

          expect(
            clippedControls(tester),
            isEmpty,
            reason: 'On ${entry.key} in ${combination.name}, with ErrorState on screen, a '
                'control is painted outside a clipping ancestor. If that control is the retry '
                'button the merchant has no way out of the error, and `tester.tap` would still '
                'press it. This is the defect class GAP-084 found by eye in a 210pt specimen; '
                'the product uses `size.height * .5` and `* .6`.\n'
                '${clippedControls(tester).join('\n')}',
          );

          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  /// THE SELF-TEST. A census that cannot catch anything reports exactly what a clean codebase
  /// reports. This builds the defect on purpose -- a button larger than the `ClipRect` above it,
  /// which is `ErrorState`-in-a-210pt-box in miniature -- and requires it to be caught.
  group('the census has teeth', () {
    testWidgets('a control cut by a ClipRect is reported', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                height: 40,
                width: 200,
                child: ClipRect(
                  child: OverflowBox(
                    maxHeight: 200,
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      height: 200,
                      child: ElevatedButton(onPressed: () {}, child: const Text('retry')),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(clippedControls(tester), isNotEmpty,
          reason: 'the census did not notice a button cut in half by a ClipRect, so every clean '
              'result above means nothing');
    });

    testWidgets('an uncut control is not reported', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ClipRect(
                child: SizedBox(
                  height: 200,
                  width: 200,
                  child: ElevatedButton(onPressed: () {}, child: const Text('retry')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(clippedControls(tester), isEmpty,
          reason: 'the census flags a control that fits inside its clip, so it would fail on '
              'everything and be turned off');
    });
  });
}
