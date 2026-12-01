import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/view/widget/loading_widget.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// THE BLOCKING LOADER SAID NOTHING, TO ANYBODY USING A SCREEN READER.
/// =================================================================================================
///
/// This is the second of two PREMISE failures the scroll sweep produced, and the one that turned
/// out to be a real defect rather than a wrong premise.
///
/// `test/support/a11y_sweep.dart`'s `expectSweepSawSomething` asserts that a surface has at least
/// one LABELLED semantics node, on the grounds that an empty or nameless tree is what a screen that
/// threw in `fromJson` leaves behind. The loader-dialog case failed it in all four combinations:
/// **5 nodes visited, 0 of them labelled.** The sweep had reached the surface, so this was not the
/// instrument looking in the wrong place -- it was the surface.
///
/// MEASURED, by dumping the semantics tree before and after `showLoader()` on a host whose only
/// control is one labelled button:
///
///     before   5 nodes; the deepest is `rect=64x48 label="go" tap=true`
///     after    5 nodes; the deepest is `rect=36x36 label=""   tap=false`
///
/// TWO MECHANISMS, NEITHER OBVIOUS FROM THE WIDGET CODE.
///
///   * `Get.dialog` pushes a modal route, and `ModalRoute` wraps the routes beneath it in
///     `BlockSemantics`. The host button is not marked hidden -- it is **absent**. So every control
///     the merchant had been using is withdrawn from the accessibility tree the moment the loader
///     opens.
///   * `Loader.showLoader` passes `barrierDismissible: false`, and `ModalBarrier` sets its
///     `semanticsLabel` and `onDismiss` only when it IS dismissible. So the barrier contributes an
///     unnamed, actionless node.
///
/// The progress indicator was therefore the only content node on the surface, and it had no name.
/// A screen-reader user was handed a tree with not one label in it: no announcement that the app
/// was busy, nothing to focus, and their controls gone without explanation. The loader is used at
/// four live call sites, on the paths that save a plan and a category.
///
/// WHAT IS ASSERTED HERE, AND WHY EACH HALF IS NEEDED. The name alone would satisfy the sweep's
/// premise while still being silent in practice, because a name is only read by a user who goes
/// looking for it. `liveRegion` is what makes the surface announce itself when it appears. And the
/// third case pins the MECHANISM -- that the host's controls really do leave the tree -- because
/// that is the fact that makes the first two matter rather than being decoration; if a future
/// Flutter stops blocking semantics under a dialog, this file should say so instead of continuing
/// to assert a repair whose reason has changed.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  /// THE LOADER'S `_open` FLAG IS PROCESS-GLOBAL, AND A FAILED CASE LEAKS IT.
  ///
  /// Each case below ends with `hideLoader()`, which is never reached when an assertion fails.
  /// `showLoader()` then returns early in the NEXT case -- "never stack" -- so no dialog opens, the
  /// host screen stays in the semantics tree, and the mechanism case fails with a message about
  /// `BlockSemantics` that has nothing to do with its own subject. MEASURED while reverting the
  /// repair to check these assertions really fail: the four combination cases failed for the right
  /// reason and the mechanism case failed for this one, which passed in isolation.
  ///
  /// `hideLoader()` runs BEFORE `resetScreenHarness`, while Get still owns the route; after
  /// `Get.reset()` it is only the flag that is cleared, which is all that is needed.
  tearDown(() {
    Loader.hideLoader();
    resetScreenHarness();
  });

  /// The one visible control, so "the host's semantics are gone" is a measurable claim.
  Widget host() => const Scaffold(
        body: Center(
          child: ElevatedButton(onPressed: Loader.showLoader, child: Text('go')),
        ),
      );

  List<SemanticsData> walk(WidgetTester tester) {
    final List<SemanticsData> out = <SemanticsData>[];

    void visit(SemanticsNode n) {
      out.add(n.getSemanticsData());
      n.visitChildren((SemanticsNode c) {
        visit(c);
        return true;
      });
    }

    visit(tester.getSemantics(find.byType(View).first));

    return out;
  }

  for (final GoldenCombination c in kFourCombinations) {
    testWidgets('the loader announces itself in ${c.name}', (tester) async {
      await pumpScreen(tester, host(), api: ApiStub(), combination: c);
      await drainToasts(tester);

      await tester.tap(find.text('go'), warnIfMissed: false);
      await pumpFrames(tester, frames: 20);

      /// PREMISE. The loader draws a progress indicator rather than a `Dialog` subtree, so this
      /// is what proves it opened. Without it, every assertion below would be about the host
      /// screen and would report clean.
      expect(find.byType(CircularProgressIndicator), findsWidgets,
          reason: 'the loader never appeared, so nothing below is about the loader');

      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        final List<SemanticsData> nodes = walk(tester);

        expect(nodes, isNotEmpty, reason: 'the semantics walk found no node at all');

        final Iterable<SemanticsData> named = nodes.where(
          (SemanticsData d) => d.label.trim().isNotEmpty,
        );

        expect(named, isNotEmpty,
            reason: 'the blocking loader contributed no named node, so a screen reader has '
                'nothing to announce and nothing to focus while the app is busy. This is the '
                'measured defect: 5 nodes, 0 labelled, in all four combinations');

        /// THE SAME NODE CARRIES BOTH. A `liveRegion` above an empty label announces the empty
        /// one, which is why this is not two separate searches.
        final Iterable<SemanticsData> announced = named.where(
          (SemanticsData d) => d.flagsCollection.isLiveRegion,
        );

        expect(announced, isNotEmpty,
            reason: 'the loader has a name but is not a live region, so it is announced only to '
                'a user who goes looking for it -- not to the one whose controls it has just '
                'taken away');

        /// AND IT IS THE TRANSLATED NAME, not a key and not English on an Arabic screen. The
        /// `loading` key was already in both maps, so this adds no untranslated string.
        expect(
          announced.map((SemanticsData d) => d.label),
          contains(c.direction == TextDirection.rtl ? 'جاري التحميل...' : 'Loading...'),
          reason: 'the loader announced the wrong string for ${c.name}',
        );
      } finally {
        handle.dispose();
      }

      expect(tester.takeException(), isNull);

      Loader.hideLoader();
      await pumpFrames(tester, frames: 10);
    });
  }

  testWidgets('the mechanism: the host\'s own controls leave the tree entirely', (tester) async {
    await pumpScreen(tester, host(), api: ApiStub());
    await drainToasts(tester);

    final SemanticsHandle handle = tester.ensureSemantics();
    try {
      expect(
        walk(tester).map((SemanticsData d) => d.label),
        contains('go'),
        reason: 'the host button is not in the semantics tree before the loader opens either, so '
            'the comparison below would prove nothing',
      );

      await tester.tap(find.text('go'), warnIfMissed: false);
      await pumpFrames(tester, frames: 20);

      expect(
        walk(tester).map((SemanticsData d) => d.label),
        isNot(contains('go')),
        reason: 'the host control survived the dialog, so `BlockSemantics` is no longer '
            'withdrawing the screen underneath. That is the fact that makes the loader\'s own '
            'name load-bearing -- re-read this file rather than deleting the assertion',
      );
    } finally {
      handle.dispose();
    }

    Loader.hideLoader();
    await pumpFrames(tester, frames: 10);
  });
}
