import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'a11y_sweep.dart';
import 'screen_harness.dart';

/// THE SWEEP'S NEGATIVE CONTROLS.
/// =================================================================================================
///
/// Every surface the sweep is pointed at passes. A measurement that cannot fail reports exactly
/// what a clean codebase reports, so it is pointed here at surfaces built to be wrong.
///
/// THE THIRD TEST IS THE ONE THAT JUSTIFIES THE WHOLE BATCH. It puts an undersized control 2000px
/// down and asserts that a pass which pumps once **cannot see it** while the sweep can. That is
/// the hole the roster had: 37 of 42 surfaces were judged on whatever their first screenful
/// happened to build, and a control that is never built has no semantics node to fail.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Future<SweepResult> run(WidgetTester tester, Widget body,
          {Size size = const Size(360, 800)}) async {
    await pumpScreen(tester, Scaffold(body: body), api: ApiStub(), surface: size);
    await pumpFrames(tester, frames: 6);

    return sweepSurface(
      tester,
      size: size,
      pump: () => pumpFrames(tester, frames: 6),
    );
  }

  testWidgets('it reports a 20dp target and an empty label', (tester) async {
    final SweepResult result = await run(
      tester,
      Column(
        children: <Widget>[
          GestureDetector(
            onTap: () {},
            child: const SizedBox(
                width: 113, height: 20, child: Text('too small')),
          ),
          GestureDetector(
            onTap: () {},
            child: const SizedBox(width: 80, height: 80),
          ),
        ],
      ),
    );

    expect(result.undersized, hasLength(1),
        reason: 'the deliberately 20dp-tall target was not reported, so '
            '`expectEveryTargetReachable` is not measuring anything');
    expect(result.undersized.single.height, 20.0);
    expect(result.unlabelled, isNotEmpty,
        reason: 'the unlabelled tappable box was not seen');

    // AND FLUTTER'S GUIDELINE CATCHES THE LABEL, which is why the label half is left to it: it
    // reads merged semantics, so a 48x48 button whose label lives on its `Icon` child --
    // `simpleAppBar`'s back control -- is correctly NOT a finding there, and IS one here.
    await expectLater(tester, doesNotMeetGuideline(labeledTapTargetGuideline));
  });

  testWidgets('a surface with nothing below the fold reports scrolled: false', (
    tester,
  ) async {
    final SweepResult result = await run(
      tester,
      Center(
        child: GestureDetector(
          onTap: () {},
          child: const SizedBox(width: 80, height: 80, child: Text('fits')),
        ),
      ),
    );

    expect(result.scrolled, isFalse,
        reason: 'this surface has no scroll extent at all. Reporting it as swept would '
            'overstate the roster; reporting `scrolled: false` is the measurement that '
            'there is nothing more to see');
    expect(result.steps, 0);
    expect(result.targets, hasLength(1));
  });

  testWidgets('it reaches a target 2000px below the fold, which one pump cannot', (
    tester,
  ) async {
    const Size size = Size(360, 800);

    await pumpScreen(
      tester,
      Scaffold(
        body: ListView(
          children: <Widget>[
            const SizedBox(height: 2000),
            GestureDetector(
              onTap: () {},
              child: const SizedBox(
                  width: 120, height: 20, child: Text('far below')),
            ),
          ],
        ),
      ),
      api: ApiStub(),
      surface: size,
    );
    await pumpFrames(tester, frames: 6);

    // WITHOUT SWEEPING: the control is not built, so there is nothing to find and nothing to
    // fail. This is the clean verdict over an unknown that 37 surfaces were carrying.
    expect(find.text('far below'), findsNothing);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    final SweepResult result = await sweepSurface(
      tester,
      size: size,
      pump: () => pumpFrames(tester, frames: 6),
    );

    expect(result.scrolled, isTrue);
    expect(result.steps, greaterThan(2));
    expect(
      result.undersized.map((SweptTarget t) => t.label),
      contains('far below'),
      reason: 'the sweep did not reach the control below the fold, so adding it to the '
          'other 37 surfaces buys nothing',
    );
  });

  testWidgets('it drags a HORIZONTAL row along its own axis', (tester) async {
    const Size size = Size(360, 800);

    // Six 300dp chips in a horizontally scrolling row: 1800dp of content in a 360dp window, so
    // the last one is far off the trailing edge. 40dp tall, so it is a real finding once seen --
    // and WIDE, so a clipped reading would report the wrong width for it as well.
    await pumpScreen(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (var i = 0; i < 6; i++)
                GestureDetector(
                  onTap: () {},
                  child: SizedBox(
                      width: 300, height: 40, child: Text('chip $i')),
                ),
            ],
          ),
        ),
      ),
      api: ApiStub(),
      surface: size,
    );
    await pumpFrames(tester, frames: 6);

    final SweepResult result = await sweepSurface(
      tester,
      size: size,
      pump: () => pumpFrames(tester, frames: 6),
    );

    expect(result.scrolled, isTrue,
        reason: 'a horizontally scrolling row has extent, and reporting none would mean the '
            'sweep had decided there was nothing more to see');

    final Iterable<String> labels =
        result.targets.values.map((SweptTarget t) => t.label);

    expect(labels, contains('chip 5'),
        reason: 'the sweep never reached the far end of the row. Before this it dragged '
            'vertically at every scrollable, which moves a horizontal row not at all');

    final SweptTarget last =
        result.targets.values.firstWhere((SweptTarget t) => t.label == 'chip 5');

    /// `closeTo`, BECAUSE A SCROLLED NODE'S RECT IS TRANSFORMED. The row is mid-drag when the
    /// chip is widest, and the accumulated transform puts the measured width at 300.16 rather
    /// than 300.0. A tolerance of 1dp is far tighter than the 280dp this assertion exists to
    /// tell apart from a clipped sliver.
    expect(last.width, closeTo(300.0, 1.0),
        reason: 'the last chip was recorded at its clipped width. That is how '
            '`"Cancelled" 19.8x36.0` was invented on the orders screen: the chip is 19.8dp of '
            'itself showing, not a 19.8dp control');
    expect(last.height, closeTo(40.0, 1.0));
  });

  testWidgets('an endless list does not starve the row beside it', (tester) async {
    const Size size = Size(360, 800);

    // THE ORDERS SCREEN, IN MINIATURE. A horizontally scrolling filter row above a list that
    // never ends -- `ListView.builder` with no `itemCount` is the test-side equivalent of a
    // paginated list whose stub keeps answering. Under "most extent left wins" every step went
    // to the list, 40 of them, and the row above was never moved.
    await pumpScreen(
      tester,
      Scaffold(
        body: Column(
          children: <Widget>[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (var i = 0; i < 6; i++)
                    GestureDetector(
                      onTap: () {},
                      child: SizedBox(
                          width: 300, height: 40, child: Text('filter $i')),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemBuilder: (_, int i) => SizedBox(height: 120, child: Text('row $i')),
              ),
            ),
          ],
        ),
      ),
      api: ApiStub(),
      surface: size,
    );
    await pumpFrames(tester, frames: 6);

    final SweepResult result = await sweepSurface(
      tester,
      size: size,
      pump: () => pumpFrames(tester, frames: 6),
    );

    expect(result.steps, 40,
        reason: 'the endless list should have taken the sweep to its step cap, so this case is '
            'not exercising the starvation it exists to rule out');

    expect(
      result.targets.values.map((SweptTarget t) => t.label),
      contains('filter 5'),
      reason: 'the far end of the filter row was never reached, so the endless list took every '
          'step. Fewest-dragged-first is what stops that',
    );
  });

  testWidgets('a control is measured unclipped, not at the viewport edge', (
    tester,
  ) async {
    const Size size = Size(360, 800);

    // 44dp tall -- undersized, and deliberately placed so an early offset shows only a sliver of
    // it. The CLIPPED reading would be a few pixels; the rule keeps the largest rect seen.
    await pumpScreen(
      tester,
      Scaffold(
        body: ListView(
          children: <Widget>[
            const SizedBox(height: 790),
            GestureDetector(
              onTap: () {},
              child: const SizedBox(
                  width: 300, height: 44, child: Text('at the edge')),
            ),
            const SizedBox(height: 1200),
          ],
        ),
      ),
      api: ApiStub(),
      surface: size,
    );
    await pumpFrames(tester, frames: 6);

    final SweepResult result = await sweepSurface(
      tester,
      size: size,
      pump: () => pumpFrames(tester, frames: 6),
    );

    final SweptTarget target = result.targets.values
        .firstWhere((SweptTarget t) => t.label == 'at the edge');

    expect(target.height, 44.0,
        reason: 'the control was recorded at its clipped height. A node half past the '
            'viewport edge reports a sliver -- the chip that measured 32.0dp at one offset '
            'and 7.9dp at the next -- so the sweep must keep the LARGEST rect it saw');
    expect(target.undersized, isTrue);
  });
}
