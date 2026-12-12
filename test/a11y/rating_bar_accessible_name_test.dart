import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/product_controller/add_review_controller.dart';
import 'package:store_go_app/view/new_widgets/accessible_rating_bar.dart';
import 'package:store_go_app/view/screen/product_screen/add_rating_screen.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `G4` / `P02-K15` — THE STAR RATING, WHICH WAS FIVE ANONYMOUS BUTTONS AND A SILENT NUMBER.
/// =================================================================================================
///
/// `semantics_breadth_census_test.dart` listed `add_rating_screen.dart` as one of only TWO entries
/// in its residue that it called *genuinely open*, and said the question could not be answered
/// without driving a tree: *"whether the wrapper's label reaches the stars or replaces them depends
/// on how that package's nodes merge"*. It was driven. The answer, measured on the real screen in
/// English LTR light with `rate: 3.0`:
///
/// ```
///   [6]  label="Select your Rate"                          actions=
///   [7]  label=""  value=""  flags=(none)                  actions=tap,scrollLeft,scrollRight
///   [8]  label=""  value=""  flags=(none)                  actions=tap,scrollLeft,scrollRight
///   [9]  label=""  value=""  flags=(none)                  actions=tap,scrollLeft,scrollRight
///   [10] label=""  value=""  flags=(none)                  actions=tap,scrollLeft,scrollRight
///   [11] label=""  value=""  flags=(none)                  actions=tap,scrollLeft,scrollRight
///   [12] label="3 / 5"                                     actions=
/// ```
///
/// **Five nameless buttons and a number that belongs to none of them.** `flutter_rating_bar`
/// contains no `Semantics`, no `semanticLabel` and no `MergeSemantics` anywhere — measured by
/// reading `rating_bar.dart` in the pinned 4.0.1 — so each star is a bare `GestureDetector`. A
/// screen-reader user met five identical anonymous controls, could not learn the current rating
/// from any of them, and had no way to know that the third one means three stars. The `3 / 5`
/// caption is a separate text node with no relationship to the control, so hearing it does not tell
/// you what to press.
///
/// **AND THE READ-ONLY BAR WAS WORSE, which the census did not know.** `product_detail_screen.dart`
/// draws the same bar with `ignoreGestures: true` to show what a shopper scored a product. Driven
/// in isolation, that produces **five nodes with no label and no actions at all** — so the rating
/// is never announced AND the reader has five blank stops to walk past. `IgnorePointer` strips the
/// gestures; it does not remove the nodes.
///
/// ── THE SHAPE CHOSEN, AND WHY IT IS NOT FIVE LABELS ──────────────────────────────────────────────
///
/// One adjustable control, which is what Material's own `Slider` exposes: a name, a spoken value,
/// and increase/decrease actions, with the five star nodes EXCLUDED. Labelling the stars
/// individually would leave a reader tapping blind at a target whose meaning depends on where
/// inside it the finger lands (`onTapDown` reads `details.localPosition.dx`), and would still never
/// announce the current value. Excluding them costs a screen-reader user nothing they had: they
/// could already not tell the five apart.
///
/// Touch and mouse are untouched — semantics exclusion is not hit-test exclusion, so a sighted
/// merchant still taps whichever star they mean.
///
/// The read-only bar becomes ONE content node naming the score, with no actions, because a review's
/// rating is a fact on the card rather than a control.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(() {
    Get.delete<AddReviewController>(force: true);
    resetScreenHarness();
  });

  /// Every semantics node under the rating bar, flattened, so a case can assert about the SET
  /// rather than about one node it happened to find.
  List<SemanticsData> nodesUnder(WidgetTester tester, Finder finder) {
    final SemanticsNode root = tester.getSemantics(finder);
    final List<SemanticsData> out = <SemanticsData>[];

    void walk(SemanticsNode node) {
      out.add(node.getSemanticsData());
      node.visitChildren((child) {
        walk(child);
        return true;
      });
    }

    walk(root);
    return out;
  }

  /// How many stars are painted as FULL. The package wraps every star at or above the rating in a
  /// private `_NoRatingWidget` that recolours it through a `ColorFiltered`, so the full ones are the
  /// `Icon`s with no `ColorFiltered` ancestor inside the bar.
  int fullStars(WidgetTester tester) {
    final Iterable<Element> icons = find
        .descendant(
          of: find.byType(AccessibleRatingBar),
          matching: find.byType(Icon),
        )
        .evaluate();

    int full = 0;
    for (final element in icons) {
      bool masked = false;
      element.visitAncestorElements((ancestor) {
        if (ancestor.widget is AccessibleRatingBar) return false;
        if (ancestor.widget is ColorFiltered) {
          masked = true;
          return false;
        }
        return true;
      });
      if (!masked) full++;
    }
    return full;
  }

  /// Dispatch an accessibility action at the bar, through the node's OWN owner.
  ///
  /// `tester.binding.pipelineOwner` is deprecated, and the non-deprecated
  /// `rootPipelineOwner.semanticsOwner` is NULL in a widget test — measured by this repository
  /// already, in `test/support/a11y_sweep.dart`'s own header. `SemanticsNode.owner` is neither:
  /// it is public, current, and reached from the node the finder already gives us.
  ///
  /// The node is re-found on every call deliberately. The increase and decrease callbacks capture
  /// the rating of the build that produced them, so an action must be sent to the node of the
  /// CURRENT frame or it writes the previous value back.
  void adjust(WidgetTester tester, SemanticsAction action) {
    final SemanticsNode node = tester.getSemantics(find.byType(AccessibleRatingBar));
    node.owner!.performAction(node.id, action);
  }

  group('the rating control a merchant sets', () {
    for (final combination in kFourCombinations) {
      testWidgets('is one named, valued, adjustable node in ${combination.name}',
          (tester) async {
        final handle = tester.ensureSemantics();

        await pumpScreen(
          tester,
          Builder(
            builder: (_) => const AddRatingScreen(
              categoryId: '3',
              productId: '41',
              id: '41',
              isUpdate: true,
              rate: 3.0,
            ),
          ),
          api: ApiStub(),
          combination: combination,
        );
        await pumpFrames(tester, frames: 14);
        await drainToasts(tester);

        final Finder bar = find.byType(AccessibleRatingBar);
        expect(bar, findsOneWidget,
            reason: 'the rating screen must draw the accessible bar in ${combination.name}');

        final List<SemanticsData> nodes = nodesUnder(tester, bar);

        // THE TEETH ON "ONE": five anonymous tappables were the defect, so the count is asserted
        // and not merely the presence of a good node.
        expect(nodes.length, 1,
            reason: 'the five star nodes must be replaced by one control, not joined by it — '
                'measured labels: ${nodes.map((n) => '"${n.label}"').join(', ')}');

        final SemanticsData control = nodes.single;

        expect(control.flagsCollection.isSlider, isTrue,
            reason: 'an adjustable rating must be announced as adjustable in ${combination.name}');

        final bool arabic = combination.direction == TextDirection.rtl;

        expect(control.label, arabic ? 'اختر تقييمك' : 'Select your Rate');
        expect(control.value, arabic ? '3 من 5' : '3 of 5');
        expect(control.increasedValue, arabic ? '4 من 5' : '4 of 5');
        expect(control.decreasedValue, arabic ? '2 من 5' : '2 of 5');

        expect(control.hasAction(SemanticsAction.increase), isTrue);
        expect(control.hasAction(SemanticsAction.decrease), isTrue);

        handle.dispose();
      });
    }

    testWidgets('increase and decrease really move the merchant\'s rating', (tester) async {
      final handle = tester.ensureSemantics();

      await pumpScreen(
        tester,
        Builder(
          builder: (_) => const AddRatingScreen(
            categoryId: '3',
            productId: '41',
            id: '41',
            isUpdate: true,
            rate: 3.0,
          ),
        ),
        api: ApiStub(),
        combination: kFourCombinations.first,
      );
      await pumpFrames(tester, frames: 14);

      final controller = Get.find<AddReviewController>();
      expect(controller.rate.value, 3.0, reason: 'premise: the screen opened at three stars');

      adjust(tester, SemanticsAction.increase);
      await pumpFrames(tester, frames: 6);
      expect(controller.rate.value, 4.0,
          reason: 'increase must write the new rating where the submit button reads it');

      // ONE ACTION PER REBUILD, deliberately, and the first draft of this case got it wrong in a
      // way worth recording: two `performAction` calls with no pump between them both wrote 3.0,
      // because the node's `onDecrease` closure captures the rating of the build it came from.
      // Material's own `Slider` behaves the same way and a real reader dispatches one gesture per
      // frame, so this is the honest driving rather than a workaround.
      adjust(tester, SemanticsAction.decrease);
      await pumpFrames(tester, frames: 6);
      adjust(tester, SemanticsAction.decrease);
      await pumpFrames(tester, frames: 6);
      expect(controller.rate.value, 2.0);

      // The spoken value follows, rather than being computed once at build.
      expect(tester.getSemantics(find.byType(AccessibleRatingBar)).value, '2 of 5');

      handle.dispose();
    });

    testWidgets('offers no action past either end, and never leaves the 1..5 range',
        (tester) async {
      final handle = tester.ensureSemantics();

      await pumpScreen(
        tester,
        Builder(
          builder: (_) => const AddRatingScreen(
            categoryId: '3',
            productId: '41',
            id: '41',
            isUpdate: true,
            rate: 5.0,
          ),
        ),
        api: ApiStub(),
        combination: kFourCombinations.first,
      );
      await pumpFrames(tester, frames: 14);

      final controller = Get.find<AddReviewController>();

      SemanticsData control() =>
          tester.getSemantics(find.byType(AccessibleRatingBar)).getSemanticsData();

      // At the top: no increase offered, and no `increasedValue` to read out either. A reader that
      // is offered an action which does nothing is worse than one that is offered none.
      expect(control().hasAction(SemanticsAction.increase), isFalse);
      expect(control().increasedValue, '');
      expect(control().hasAction(SemanticsAction.decrease), isTrue);

      // Walk to the bottom and check the floor is the bar's own `minRating`, not zero: a review
      // with no stars is not a rating the server accepts.
      for (int i = 0; i < 6; i++) {
        if (!control().hasAction(SemanticsAction.decrease)) break;
        adjust(tester, SemanticsAction.decrease);
        await pumpFrames(tester, frames: 4);
      }

      expect(controller.rate.value, 1.0);
      expect(control().hasAction(SemanticsAction.decrease), isFalse);
      expect(control().decreasedValue, '');
      expect(control().value, '1 of 5');

      handle.dispose();
    });

    testWidgets('an unrated review announces that it is unrated, not "0 of 5"', (tester) async {
      final handle = tester.ensureSemantics();

      await pumpScreen(
        tester,
        Builder(
          builder: (_) => const AddRatingScreen(
            categoryId: '3',
            productId: '41',
            id: '41',
            isUpdate: false,
          ),
        ),
        api: ApiStub(),
        combination: kFourCombinations.first,
      );
      await pumpFrames(tester, frames: 14);

      final SemanticsData control =
          tester.getSemantics(find.byType(AccessibleRatingBar)).getSemanticsData();

      expect(control.value, 'Not rated',
          reason: 'zero is the absence of a rating here, not a score of zero — the bar\'s own '
              'minRating is 1 and the caption says "Tap a star to rate"');
      expect(control.decreasedValue, '',
          reason: 'there is nothing below an absent rating');
      expect(control.hasAction(SemanticsAction.decrease), isFalse);
      expect(control.hasAction(SemanticsAction.increase), isTrue);
      expect(control.increasedValue, '1 of 5');

      handle.dispose();
    });
  });

  group('a rating shown as a fact', () {
    for (final combination in kFourCombinations) {
      testWidgets('is one content node naming the score in ${combination.name}', (tester) async {
        final handle = tester.ensureSemantics();

        await pumpScreen(
          tester,
          Center(
            child: AccessibleRatingBar(
              rating: 4,
              itemSize: 13,
              itemBuilder: (_, __) => const Icon(Icons.star_rounded),
            ),
          ),
          api: ApiStub(),
          combination: combination,
        );
        await pumpFrames(tester, frames: 6);

        final List<SemanticsData> nodes =
            nodesUnder(tester, find.byType(AccessibleRatingBar));

        expect(nodes.length, 1,
            reason: 'five blank nodes were the measured defect here — '
                'labels: ${nodes.map((n) => '"${n.label}"').join(', ')}');

        final SemanticsData fact = nodes.single;
        final bool arabic = combination.direction == TextDirection.rtl;

        expect(fact.label, arabic ? 'تقييم 4 من 5' : 'Rated 4 of 5');
        expect(fact.flagsCollection.isSlider, isFalse,
            reason: 'a review\'s score is content, not a control the merchant can move');
        expect(fact.hasAction(SemanticsAction.increase), isFalse);
        expect(fact.hasAction(SemanticsAction.decrease), isFalse);
        expect(fact.hasAction(SemanticsAction.tap), isFalse);

        handle.dispose();
      });
    }

    /// THE NAME DESCRIBES WHAT IS PAINTED, WHICH IS NOT THE SAME AS THE VALUE.
    ///
    /// This case replaced one that asserted `Rated 3.5 of 5`, which was wrong and wrong in the
    /// direction that matters: `allowHalfRating` is false, so the package paints a whole star for
    /// every index below the value and `3.5` is drawn as **four** stars. The first version of this
    /// widget announced the raw value while claiming in a comment to be reading out what was drawn
    /// — an accessible name describing something not on the screen.
    ///
    /// A fraction cannot arrive today, measured: `ReviewData.fromJson` reads
    /// `json['rating_no'] as int?`. The case is kept anyway, because the agreement between the
    /// spoken and the painted count is the property, and it is cheap to hold.
    testWidgets('names the stars that are painted, not the raw value', (tester) async {
      final handle = tester.ensureSemantics();

      for (final probe in const <List<Object>>[
        <Object>[3.0, 'Rated 3 of 5', 3],
        <Object>[3.5, 'Rated 4 of 5', 4],
        <Object>[5.0, 'Rated 5 of 5', 5],
        <Object>[0.0, 'Rated 0 of 5', 0],
      ]) {
        await pumpScreen(
          tester,
          Center(
            child: AccessibleRatingBar(
              rating: probe[0] as double,
              itemSize: 13,
              unratedColor: const Color(0xFFBDBDBD),
              itemBuilder: (_, __) => const Icon(Icons.star_rounded),
            ),
          ),
          api: ApiStub(),
          combination: kFourCombinations.first,
        );
        await pumpFrames(tester, frames: 6);

        expect(tester.getSemantics(find.byType(AccessibleRatingBar)).label, probe[1] as String);

        // AND THE PAINTED COUNT IS MEASURED, not assumed from the same arithmetic the widget uses:
        // the full stars are the ones the package does NOT wrap in its unrated-mask widget, so
        // they are the icons drawn in the full colour.
        final int painted = tester
            .widgetList<Icon>(find.descendant(
              of: find.byType(AccessibleRatingBar),
              matching: find.byType(Icon),
            ))
            .length;
        expect(painted, 5, reason: 'premise: five star glyphs are always built');

        expect(fullStars(tester), probe[2] as int,
            reason: 'the spoken count and the painted count must agree for ${probe[0]}');
      }
      // NO `resetScreenHarness()` INSIDE THIS LOOP. It tears GetX's translations down, so the
      // second iteration read back the raw key `rated_rating_of_count` instead of its copy --
      // which would have looked like a translation defect rather than a harness one. `pumpScreen`
      // replaces the whole tree on each call, so re-pumping is enough.

      handle.dispose();
    });
  });
}
