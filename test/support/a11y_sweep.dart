import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// DRIVING A SURFACE'S WHOLE SCROLL EXTENT, NOT ITS FIRST SCREENFUL.
/// =================================================================================================
///
/// WHY THIS EXISTS. A widget below the fold is **never built**, so it has no render object, no
/// semantics node, and no accessibility guideline can see it. A pass that pumps a surface and
/// judges once therefore returns a clean verdict over an unknown -- and the unknown is most of a
/// long form. Measured on the five pushed detail screens: **every** finding in that batch, seven
/// accessibility findings and one layout break, was past the first screenful. Nothing below the
/// fold had ever been measured on any surface in this app before that batch.
///
/// A SURFACE WITH NOTHING BELOW THE FOLD IS A REAL NEGATIVE, and this helper reports it as one.
/// `SweepResult.scrolled` is false when no scrollable on the surface had any extent to give, which
/// is a measurement ("there is nothing more to see") rather than an omission ("we did not look").
/// The distinction matters for counting: a roster that calls both "swept" is overstating itself.
///
/// EVERY SCROLLABLE, NOT THE FIRST. A modal bottom sheet sits over a screen that usually scrolls
/// too, and `find.byType(Scrollable).first` is whichever the element tree yields first -- often the
/// screen underneath, so the sheet never moves and the sweep reports a confident zero. Each round
/// therefore re-resolves every `Scrollable` and drags the one with the most extent left.
///
/// ── THE 48dp MINIMUM IS MEASURED HERE, NOT BY `androidTapTargetGuideline`, AND THAT IS A ─────────
/// ── CORRECTION PAID FOR TWICE ────────────────────────────────────────────────────────────────────
///
/// A node half-scrolled past the viewport edge reports its **clipped** rect. The `In Stock` chip on
/// the product form measured 32.0dp tall at one offset and 7.9dp at the next: the same control.
/// Judging each offset separately therefore invents findings.
///
/// Accumulating the guideline's FAILURES and keeping the largest is no better, and is wrong in the
/// dangerous direction: a node that is fully visible and large enough **passes**, so it is never
/// reported at all, and the maximum over reported offsets reads low. Under that reading three of
/// `StoreInfoScreen`'s text fields were "42dp and 2.9dp targets". They are 48dp. A shared text
/// field was nearly changed app-wide on that false reading.
///
/// So the rule is: walk the tree at every offset and keep the LARGEST rect seen for each node id,
/// whether it passes or fails. A control shorter than one scroll step is fully visible at some
/// offset, so its largest observed rect is its unclipped size.
///
/// THE LABEL HALF STAYS WITH FLUTTER'S OWN GUIDELINE, which reads MERGED semantics -- the only
/// correct reading. `simpleAppBar`'s back control is a 48x48 node with an empty label of its own
/// and a labelled `Icon` child, and a raw tree walk calls that a missing label. It is not one.
/// So callers assert `meetsGuideline(labeledTapTargetGuideline)`; `SweepResult.unlabelled` is
/// exposed only as a diagnostic and must not be asserted on.

/// One tappable node, as the sweep measured it: the largest rect seen for that node id across the
/// whole scroll extent, which is its unclipped size.
class SweptTarget {
  SweptTarget(this.id, this.width, this.height, this.label);

  final int id;
  double width;
  double height;
  String label;

  bool get undersized =>
      width < kMinInteractiveDimension || height < kMinInteractiveDimension;

  @override
  String toString() => '"${label.replaceAll('\n', ' / ')}" '
      '${width.toStringAsFixed(1)}x${height.toStringAsFixed(1)}';
}

class SweepResult {
  SweepResult({
    required this.targets,
    required this.steps,
    required this.scrolled,
    required this.pixels,
    required this.nodesVisited,
    required this.labelledNodes,
  });

  /// Every tappable node seen anywhere in the sweep, by node id.
  final Map<int, SweptTarget> targets;

  /// How many drags the sweep performed.
  final int steps;

  /// Whether the surface had ANY scroll extent. False is a real negative: there is nothing below
  /// the fold on this surface, so judging its first screenful judged all of it.
  final bool scrolled;

  /// Total pixels dragged, summed across scrollables.
  final double pixels;

  /// Every semantics node the walk visited, and how many of them carried a label. These are the
  /// PREMISE: a surface may legitimately have no tappable control -- the announcement help sheet
  /// is text and a dismiss barrier -- but no real surface has an empty semantics tree, and an
  /// empty tree is what a screen that threw in `fromJson` leaves behind.
  final int nodesVisited;
  final int labelledNodes;

  Iterable<SweptTarget> get undersized =>
      targets.values.where((SweptTarget t) => t.undersized);

  Iterable<SweptTarget> get unlabelled => targets.values
      .where((SweptTarget t) => t.label.trim().isEmpty);
}

/// THE WHOLE APP, NOT THE SCREEN. A modal bottom sheet and a dialog are separate ROUTES in the
/// Navigator's overlay, which sits ABOVE the screen's `Scaffold` -- so a walk rooted at the
/// `Scaffold` sees the screen underneath and none of the sheet. Measured: with a sheet open over a
/// one-button screen, the `Scaffold` walk found **1** tappable node and this one found **3**.
///
/// `rootPipelineOwner.semanticsOwner` IS NULL in a widget test (measured), so the non-deprecated
/// binding route does not lead to a root node at all; `View` is the outermost widget whose nearest
/// enclosing semantics node covers every route. `Navigator` gives the same answer and is the
/// fallback for a surface pumped without a `View` in the tree.
///
/// This was wrong in the first revision of this helper, and `expectSweepSawSomething` is what
/// said so: 36 sheet and dialog cases reported no tappable node at all rather than passing over
/// an empty walk. A premise assertion earns its keep on the day the instrument breaks.
Finder _root() {
  final Finder view = find.byType(View);
  return view.evaluate().isNotEmpty ? view.first : find.byType(Navigator).first;
}

/// Counters for the premise, reset per sweep.
int _visited = 0;
int _labelled = 0;

void _visit(SemanticsNode n, Matrix4 parent, Map<int, SweptTarget> into) {
  final Matrix4 t = parent.multiplied(n.transform ?? Matrix4.identity());
  final Rect r = MatrixUtils.transformRect(t, n.rect);
  final SemanticsData d = n.getSemanticsData();

  _visited++;
  if (d.label.trim().isNotEmpty) _labelled++;

  // THE SAME NODES FLUTTER'S OWN GUIDELINE SKIPS, AND FOR ITS REASONS -- read from
  // `flutter_test/lib/src/accessibility.dart` (`MinimumTapTargetGuideline._traverse` and
  // `shouldSkipNode`) rather than guessed at:
  //
  //   * `isMergedIntoParent` -- a label or icon merged into the control that owns it is not a
  //     separate target. `TextButton.icon`'s own `Text` is one, and counting it reports a 17dp
  //     "target" for a 48dp button.
  //   * `isHidden` -- offstage or otherwise not presented.
  //   * `isLink` -- WCAG 2.1 exempts links from the target-size rule
  //     (w3.org/WAI/WCAG21/Understanding/target-size.html), so the framework exempts them and so
  //     does this. Disagreeing with the guideline about WHAT a target is would make the two
  //     halves of this sweep answer different questions.
  //   * no tap action -- a decorative box is not a target.
  //
  // WHAT IS DELIBERATELY NOT COPIED is the framework's boundary exemption, which skips any node
  // touching a scrollable's edge on the grounds that it may be partly scrolled off. That is its
  // answer to the clipping problem and it is weaker than this one: it DISCARDS the observation,
  // so a control that is undersized AND near an edge is never judged at all. Keeping the largest
  // rect seen across every offset judges it, from the offset where it is whole.
  // AND THE MODAL BARRIER, WHICH IS NOT A CONTROL OF THIS APP'S. Every open sheet and dialog
  // contributes a tappable barrier node -- Flutter's "tap outside to dismiss" scrim, sized to
  // whatever the sheet leaves uncovered, which was 360x41 above a tall sheet. It is reported in
  // every combination and there is nothing to repair.
  //
  // KEYED ON `SemanticsAction.dismiss`, NOT ON THE LABEL. `ModalBarrier` sets `onTap` and
  // `onDismiss` from the same condition (`modal_barrier.dart`), so a tappable barrier always
  // carries dismiss, while the label comes from `MaterialLocalizations.modalBarrierDismissLabel`
  // and is localised -- "Scrim" in English, "تمويه" in Arabic. A string match would hold in one
  // locale and let the other through, which is the exact shape of defect this lane keeps finding
  // in censuses. `onDismiss` appears nowhere in `lib/` (measured, zero occurrences), so this
  // excludes the framework's barrier and nothing of the app's.
  //
  // Keying on the WIDGET was tried first and does not work: `tester.getSemantics` on the
  // `ModalBarrier` element returns the nearest enclosing node, which is not the barrier's own.
  final bool skip = n.isMergedIntoParent ||
      d.flagsCollection.isHidden ||
      d.flagsCollection.isLink ||
      d.hasAction(SemanticsAction.dismiss);

  if (!skip && d.hasAction(SemanticsAction.tap)) {
    final SweptTarget? prev = into[n.id];
    if (prev == null) {
      into[n.id] = SweptTarget(n.id, r.width, r.height, d.label);
    } else {
      if (r.width > prev.width) prev.width = r.width;
      if (r.height > prev.height) prev.height = r.height;
      if (d.label.length > prev.label.length) prev.label = d.label;
    }
  }

  n.visitChildren((SemanticsNode c) {
    _visit(c, t, into);
    return true;
  });
}

/// The next scrollable to drive: the one that has been dragged FEWEST times, breaking ties by
/// the most extent left. Null when none has any extent left.
///
/// FEWEST-FIRST, NOT MOST-TO-GIVE, AND THAT IS A CORRECTION PAID FOR BY A FALSE FINDING.
///
/// This began as "whichever scrollable has the most extent left", which is the obvious rule and
/// is wrong on any surface holding a long list: a paginated list keeps growing as the sweep
/// drives it, so it always has the most left to give and it takes every single step. MEASURED on
/// the orders screen: **40 drags, 10,667px, all of them into the order list**, and the
/// horizontally scrolling status filter above it was never moved at all. Its last chip was
/// therefore recorded at its CLIPPED width -- `"Cancelled" 19.8x36.0` -- which is a finding the
/// sweep invented, exactly the failure this file's header describes for the vertical axis.
///
/// Fewest-first guarantees every scrollable on the surface is driven before any is driven twice,
/// so a list that never ends cannot starve the row beside it. The budget is shared, so a surface
/// with many scrollables gets fewer offsets each -- which is the right trade: a clipped reading
/// is worse than a coarse one, because it is a measurement of something that is not there.
({int index, Axis axis, double remaining})? _nextToDrive(
  WidgetTester tester,
  Map<ScrollPosition, int> used,
) {
  final Finder scrollables = find.byType(Scrollable);
  final int count = scrollables.evaluate().length;

  ({int index, Axis axis, double remaining, int steps})? best;

  for (var i = 0; i < count; i++) {
    final ScrollableState state =
        tester.state<ScrollableState>(scrollables.at(i));
    final ScrollPosition position = state.position;
    if (!position.hasContentDimensions) continue;

    final double remaining = position.maxScrollExtent - position.pixels;
    if (remaining <= 1) continue;

    final int steps = used[position] ?? 0;
    final ({int index, Axis axis, double remaining, int steps}) candidate =
        (index: i, axis: position.axis, remaining: remaining, steps: steps);

    if (best == null ||
        candidate.steps < best.steps ||
        (candidate.steps == best.steps && candidate.remaining > best.remaining)) {
      best = candidate;
    }
  }

  if (best == null) return null;

  return (index: best.index, axis: best.axis, remaining: best.remaining);
}

/// Sweeps whatever is currently on screen, collecting every tappable node as it goes.
///
/// [pump] is the caller's own settle step, so a surface with a shimmer, a toast or a `GetBuilder`
/// is given the same frames it was given before the drag. [onOffset] runs at every offset -- this
/// is where a caller puts `expectLater(tester, meetsGuideline(labeledTapTargetGuideline))`, which
/// is offset independent but needs the nodes below the fold to exist before it can see them.
Future<SweepResult> sweepSurface(
  WidgetTester tester, {
  required Size size,
  required Future<void> Function() pump,
  Future<void> Function()? onOffset,
  int maxSteps = 40,
}) async {
  final Map<int, SweptTarget> targets = <int, SweptTarget>{};
  final Map<ScrollPosition, int> used = <ScrollPosition, int>{};
  _visited = 0;
  _labelled = 0;
  var steps = 0;
  var pixels = 0.0;
  var everHadExtent = false;

  final SemanticsHandle handle = tester.ensureSemantics();

  try {
    while (true) {
      if (onOffset != null) await onOffset();

      _visit(tester.getSemantics(_root()), Matrix4.identity(), targets);

      final ({int index, Axis axis, double remaining})? next =
          _nextToDrive(tester, used);
      if (next == null) break;
      everHadExtent = true;
      if (steps >= maxSteps) break;

      final Finder target = find.byType(Scrollable).at(next.index);

      /// ALONG THE SCROLLABLE'S OWN AXIS. Dragging vertically at a horizontal row moves nothing,
      /// so its off-screen children are never seen whole and are recorded at their clipped size.
      final double by =
          (next.axis == Axis.horizontal ? size.width : size.height) / 3;
      final Offset delta =
          next.axis == Axis.horizontal ? Offset(-by, 0) : Offset(0, -by);

      used[tester.state<ScrollableState>(target).position] =
          (used[tester.state<ScrollableState>(target).position] ?? 0) + 1;

      await tester.drag(target, delta, warnIfMissed: false);
      pixels += by;
      steps++;
      await pump();
    }
  } finally {
    handle.dispose();
  }

  return SweepResult(
    targets: targets,
    steps: steps,
    scrolled: everHadExtent,
    pixels: pixels,
    nodesVisited: _visited,
    labelledNodes: _labelled,
  );
}

/// Fails naming every tap target under 48dp, measured unclipped across the whole sweep.
void expectEveryTargetReachable(SweepResult result, String where) {
  final List<String> small =
      result.undersized.map((SweptTarget t) => t.toString()).toList();

  expect(small, isEmpty,
      reason: '$where has ${small.length} tap target(s) under '
          '${kMinInteractiveDimension}dp, measured UNCLIPPED across the whole scroll '
          'extent (${result.steps} drag(s), ${result.pixels.toStringAsFixed(0)}px): '
          '${small.join('; ')}');
}

/// Fails if the sweep saw nothing at all, which no real surface is.
///
/// IT ASKS FOR NODES, NOT FOR CONTROLS, and that is a correction -- with a retraction attached,
/// because the first version of this note gave the wrong reason for it.
///
/// It began as `result.targets, isNotEmpty` -- "the sweep found a tappable node" -- and failed on
/// the announcement help sheet, four cases, one per combination. THAT WAS WRITTEN UP AS A SURFACE
/// THAT LEGITIMATELY HAS NO TAPPABLE CONTROL. **It was not.** The sheet's fetch was escaping the
/// test's HTTP stub, so the sheet was rendering its ERROR banner; with the stub actually in force
/// it draws a tappable article -- and that article turned out to be a 35dp target, a real defect
/// the relaxed premise had been hiding. Measured both ways in
/// `test/a11y/help_email_and_dialog_accessibility_test.dart`, which now asserts that the stub was
/// asked and that the article rendered.
///
/// THE RELAXATION IS STILL RIGHT, FOR A DIFFERENT SURFACE. The blocking loader dialog really does
/// have zero tappable nodes: a progress indicator has no tap action, and the non-dismissible modal
/// barrier is excluded here by design. So `targets, isNotEmpty` would fail on a correct surface --
/// but only that one, and only for that reason.
///
/// What IS true of every real surface is that it has a semantics tree with labelled content in
/// it, and an empty tree is exactly what a screen that threw in `fromJson` leaves behind -- the
/// failure mode this premise exists to catch. It caught the loader as well, which had **5 nodes
/// and not one label**: see `test/a11y/loader_announces_itself_test.dart`.
void expectSweepSawSomething(SweepResult result, String where) {
  expect(result.nodesVisited, greaterThan(0),
      reason: '$where: the sweep visited no semantics node at all, so every assertion '
          'about this surface would pass vacuously. Either nothing rendered or the walk '
          'is rooted in the wrong place');
  expect(result.labelledNodes, greaterThan(0),
      reason: '$where: the sweep found ${result.nodesVisited} node(s) and not one of them '
          'carried a label, which no rendered surface in this app is');
}
