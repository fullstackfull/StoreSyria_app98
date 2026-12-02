// ROUTE 1 · wave 3 — the shared STATE surfaces: empty, error, stale and the blocking loader.
// =================================================================================================
//
// WHY THESE, AND WHY THEY ARE WORTH A PICTURE. The Phase 2.5 inventory carries "Shared empty /
// error / stale states" and "Shared buttons / loader" as surfaces of their own, and it is right to:
// each one replaces a whole screen's body, so a defect in it is a defect on every list in the app
// at once. Three of them have already shipped broken, and every repair was driven by a MEASUREMENT
// rather than by anyone seeing the result:
//
//   * `EmptyState` painted its icon and its message in `Colors.grey.shade400` in light mode —
//     1.88:1 on the light background. A merchant whose list was empty was shown a sentence they
//     could not read telling them why (`error_empty_state.dart:62-79`).
//   * `ErrorState`'s offline glyph was `Colors.grey` at 2.68:1, under the 3:1 WCAG 1.4.11 asks of
//     a graphic that carries meaning (`:139-146`).
//   * `StaleDataNotice` shipped with a single `#D97706` amber for both themes — 2.86:1 in light —
//     and a `#777777` body line at 4.01:1 (`:232-262`).
//
// `test/a11y/empty_state_contrast_test.dart` and `stale_notice_contrast_test.dart` already assert
// the repaired ratios, and they are stronger than a picture. What no assertion covers is whether
// the three read as a coherent family, whether the Arabic lines break where they should, and
// whether the stale notice's directional inset really follows the reading direction. Those are
// questions only the image answers.
//
// THE READING ORDER, since nothing in the picture labels the specimens — the same choice
// `status_badge_golden_test.dart` made, and for the same reason: a caption is scaffolding the app
// never draws, and each of these three is visually unmistakable.
//
//   empty-error-stale-column   EmptyState (inbox glyph, one line) · ErrorState (wifi-off glyph in
//                              a tinted circle, a heading, a message and a round retry button) ·
//                              StaleDataNotice (the amber inline strip with its own retry link).
//   blocking-loader            `LoadingWidget`, the dialog `Loader.showLoader()` puts over the
//                              screen. It is one centred spinner and nothing else, which is the
//                              point: until P2.5-P2 it rendered NOTHING at all, because
//                              `showLoader()` constructed it as an expression and threw it away.
//                              Four live call sites showed the merchant no loader whatsoever.
//
// BOUNDED HEIGHTS ARE REQUIRED, NOT CHOSEN. `EmptyState` and `ErrorState` each build a
// `CustomScrollView` with a `SliverFillRemaining` (`EmptyState.build`, `ErrorState.build`): they
// are full-viewport bodies, not inline blocks, and in an unbounded column they throw "Vertical
// viewport was given unbounded height". The heights come from `golden_harness.dart`'s
// `kEmptyStateSpecimenBox` / `kErrorStateSpecimenBox`, which `component_gallery_capture_test.dart`
// reads too, so the two evidence sets photograph the same box BY CONSTRUCTION rather than by two
// files agreeing — which they did not.
//
// `pumpAndSettle` IS BANNED ON THE LOADER, and this is the trap that distinguishes this file from
// the three golden files before it. `LoadingWidget` is a bare `CircularProgressIndicator`
// (`loading_widget.dart:96-100`) — an INDETERMINATE animation that never completes, so
// `pumpAndSettle` has nothing to settle to and times out. A fixed pump schedule is used instead,
// which is deterministic because a widget test drives a fake clock: the same two pumps always land
// the spinner on the same frame. Verified by capturing twice and comparing the files byte for byte.
//
// NOTHING IS ASSERTED UNTIL A HUMAN HAS LOOKED. Each case skips while its baseline is absent and
// says in its skip reason how to capture it. See `test/support/golden_harness.dart` for why a
// baseline committed by the agent that wrote the test is worth nothing.

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import 'package:store_go_app/view/widget/loading_widget.dart';

import '../support/golden_harness.dart';

// The gutter between a specimen and the viewport edge — the only scaffolding in these images, for
// the reason `status_badge_golden_test.dart` records: every real call site sits inside a padded
// body, so a component flush against the physical edge is a framing the app never draws.
// Symmetric, so it adds no direction signal of its own.
const double kStateGutter = 12;

// THE BOUNDED BOXES THE TWO FULL-VIEWPORT COMPONENTS ARE GIVEN NOW LIVE IN ONE PLACE,
// `kEmptyStateSpecimenBox` / `kErrorStateSpecimenBox` in `test/support/golden_harness.dart`,
// AND THE REASON IS THE DEFECT OWNER DECISION `J51` ASKED TO HAVE CORRECTED FIRST.
//
// This file had already corrected itself to 300 — the note below is its own, kept because it is
// the finding — while `component_gallery_capture_test.dart` went on passing 210. Two copies of
// one figure, one of them stale, and the stale one is the one that wrote the evidence. Both now
// read the shared constant, so there is no second copy left to drift, and
// `test/a11y/error_state_retry_control_fit_test.dart` fails if a third appears.
//
// THE ORIGINAL NOTE, with its numbers now MEASURED rather than estimated (that file, all four
// combinations, identical in each):
//
//   The gallery gives `ErrorState` 210, and 210 IS TOO SHORT: the component stacks a 90pt circle,
//   a 24pt gap, a 20sp heading, a 12pt gap, a 15sp message, a 28pt gap and a round retry
//   `IconButton` (`ErrorState.build`), which comes to **252pt** exactly — "roughly 270" was the
//   estimate. At 210 the `SliverFillRemaining` SCROLLS — it does not clip and it does not throw —
//   and the retry control hangs **42.0pt** below the fold, so 6pt of a 48pt button is in the
//   picture. That is the "blue crescent" the first capture here showed. A baseline that froze it
//   would be pinning a framing the app never draws, and the control a merchant has to press to
//   recover would be the part missing from the picture.
//
// At 300 the control renders at y 228..276 inside a 0..300 viewport — 24pt of clearance — and its
// tap target measures 48.0 x 48.0, above the approved 44pt interaction-target floor.

void main() {
  setUpAll(loadAppFonts);

  // See trap 2 in golden_harness.dart: ThemeController.theme mutates the process-global AppColor,
  // so without this a dark case leaves every later light case rendering dark values.
  setUp(resetThemeColours);
  tearDown(resetThemeColours);

  // THE SKIP IS AT RUNTIME, NOT `skip:`. `testWidgets`'s `skip` is typed `bool?` — not `dynamic`
  // like `test()`'s — so a String reason cannot be passed to it and does not compile. The first
  // version of customer_card_golden_test.dart learned this the expensive way: eight cases skipped
  // in SILENCE inside a gate this repository declares blocking and 100 per cent.
  bool skipUnlessCaptured(String surface, GoldenCombination combination) {
    if (goldenReady(surface, combination)) return false;
    markTestSkipped(goldenSkipReason(surface, combination));
    return true;
  }

  for (final combination in kFourCombinations) {
    testWidgets(
      'the empty, error and stale states render as their baseline — ${combination.name}',
      (tester) async {
        if (skipUnlessCaptured('empty-error-stale-column', combination)) return;

        pinGoldenSurface(tester);

        await tester.pumpWidget(goldenHost(
          dark: combination.dark,
          direction: combination.direction,
          // Built inside a Builder: every measurement in these three is a .w/.h/.sp/.r, so they
          // must be constructed under the ScreenUtilInit subtree. Constructing eagerly outside
          // throws LateInitializationError before an expectation can run.
          child: Builder(
            builder: (context) => Padding(
              padding: const EdgeInsets.all(kStateGutter),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    height: kEmptyStateSpecimenBox,
                    child: EmptyState(message: 'no_orders_found'.tr),
                  ),
                  SizedBox(height: 8.h),
                  SizedBox(
                    height: kErrorStateSpecimenBox,
                    child: ErrorState(message: 'connection_failed'.tr, onRetry: () {}),
                  ),
                  SizedBox(height: 8.h),
                  // THE MESSAGE IS A SERVER STRING, NOT A KEY, and the specimen that invented a
                  // key was wrong: every call site is
                  // `StaleDataNotice(message: controller.errorMessage.value, ...)`, so a key
                  // rendered here would read as a missing translation in the component itself.
                  StaleDataNotice(message: 'connection_failed'.tr, onRetry: () {}),
                ],
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();

        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(goldenPath('empty-error-stale-column', combination)),
        );
      },
      tags: const <String>['golden'],
    );

    testWidgets(
      'the blocking loader renders as its baseline — ${combination.name}',
      (tester) async {
        if (skipUnlessCaptured('blocking-loader', combination)) return;

        pinGoldenSurface(tester);

        await tester.pumpWidget(goldenHost(
          dark: combination.dark,
          direction: combination.direction,
          // THE WHOLE SURFACE, because that is the loader's real framing: `showLoader()` puts
          // it up with `Get.dialog(const LoadingWidget(), barrierDismissible: false)`
          // (`loading_widget.dart:70-72`), so it covers the screen and centres in it. A 160pt
          // box would have centred the spinner somewhere no merchant ever sees it.
          //
          // WHAT THE PICTURE DOES NOT HOLD, said plainly: the dialog ROUTE is not pumped, so the
          // barrier scrim `Get.dialog` paints behind it is absent. The spinner, its size, its
          // stroke and its per-theme colour are the real thing; the backdrop is the plain
          // scaffold.
          child: SizedBox(
            width: kGoldenDesignSize.width,
            height: kGoldenDesignSize.height,
            child: const LoadingWidget(),
          ),
        ));

        // A FIXED SCHEDULE, NOT `pumpAndSettle` — see this file's header. The spinner is
        // indeterminate, so there is no quiescent state to settle to; these two pumps put it on
        // the same frame every run because the test clock is fake and advances only here.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(goldenPath('blocking-loader', combination)),
        );
      },
      tags: const <String>['golden'],
    );
  }
}
