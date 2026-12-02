import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';

import '../support/golden_harness.dart';
import '../support/source_tree.dart';

/// THE RETRY CONTROL MUST BE IN THE PICTURE — the half `control_clipping_census_test.dart` names
/// and deliberately excludes.
/// =================================================================================================
///
/// OWNER DECISION `J51`: *"Prepare corrected Flutter golden baselines for actual human review.
/// Correct the clipped retry control first."* This file is the "first".
///
/// WHAT THE DEFECT ACTUALLY IS, because it has been described wrongly twice and the wrong
/// description sends you to fix the wrong thing. `ErrorState` is a `CustomScrollView` with a
/// `SliverFillRemaining(hasScrollBody: false)` (`lib/view/widget/error_empty_state.dart`). Given a
/// bounded box SHORTER than its content it does **not** clip and does **not** overflow — it
/// **scrolls**, and the retry `IconButton` at the bottom of the column goes below the fold. So:
///
///   * `tester.takeException()` is null. Nothing throws.
///   * `find.byType(IconButton)` finds it, at a real size, with a real rect.
///   * `tester.tap` presses it, because a test taps by geometry.
///   * `control_clipping_census_test.dart` reports clean, because it skips anything a viewport
///     does not show — *"a half-visible row is how a list is meant to look"*, which is correct for
///     a list and is exactly wrong for a one-shot specimen that will become a reference image.
///
/// So the only instrument that can see it is the one below: the control's painted rect against the
/// rect of the viewport it sits in, with scrolled-out-of-view treated as a FAILURE rather than as
/// an exemption, because a specimen is a single frame and has nowhere to scroll to.
///
/// AND IT IS A DEFECT OF AN EVIDENCE SPECIMEN, NOT OF THE PRODUCT. Stated plainly because
/// "correct the clipped retry control" reads like a `lib/` change and is not one. The live call
/// sites pass `MediaQuery.of(context).size.height * .5` and `* .6` — 400pt and 480pt on a 360x800
/// surface — and the component's metrics are ScreenUtil-scaled, so they shrink with the surface;
/// measured elsewhere in this suite at four surface sizes down to 320x480 with the control inside
/// the viewport every time. What was wrong was a test constant, in two copies that drifted:
/// `shared_states_golden_test.dart` had corrected itself to 300 and
/// `component_gallery_capture_test.dart` was still passing 210. **Both now read one constant**,
/// `kErrorStateSpecimenBox` in `test/support/golden_harness.dart`, and the last group below makes
/// a third copy impossible.
///
/// WHY NOT LEAVE IT TO A GOLDEN. A golden would catch it — once a human has reviewed and committed
/// the picture, which is `J51` itself and has not happened. Worse, for this particular defect a
/// golden captured *now* would **bake it in**: the reference image would show the error state
/// without its retry button and then defend that for ever. A baseline cannot be the instrument
/// that validates the frame the baseline is captured in.
void main() {
  setUpAll(loadAppFonts);
  setUp(resetThemeColours);
  tearDown(resetThemeColours);

  /// The viewport a render object sits in, if any. Same walk as the clipping census, for the same
  /// reason: a `CustomScrollView`'s clip is its viewport's, and naming the widget would miss it.
  RenderObject? viewportAbove(RenderObject node) {
    RenderObject? walk = node.parent;
    while (walk != null) {
      if (walk is RenderAbstractViewport) return walk;
      walk = walk.parent;
    }
    return null;
  }

  Rect globalRect(RenderBox box) => box.localToGlobal(Offset.zero) & box.size;

  /// Renders `ErrorState` alone in a box of [boxHeight], exactly as a specimen does, and returns
  /// the retry control's rect, its viewport's rect, and how far the control falls outside.
  Future<({Rect control, Rect viewport, double below, double above})> measure(
    WidgetTester tester, {
    required double boxHeight,
    required GoldenCombination combination,
  }) async {
    pinGoldenSurface(tester);

    await tester.pumpWidget(goldenHost(
      dark: combination.dark,
      direction: combination.direction,
      // Built inside a Builder: every metric in `ErrorState` is a `.w`/`.h`/`.sp`/`.r`, so it must
      // be constructed under the `ScreenUtilInit` subtree or it throws LateInitializationError
      // before an expectation can run. Same note as the golden file's.
      child: Builder(
        builder: (BuildContext context) => SizedBox(
          height: boxHeight,
          child: ErrorState(message: 'connection_failed'.tr, onRetry: () {}),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    /// `ErrorState` builds exactly ONE `IconButton`, and only when `onRetry != null`. Asserting
    /// that here rather than taking `.first` means a future second control cannot make this
    /// measurement silently about the wrong one.
    final Finder retry = find.byType(IconButton);
    expect(
      retry,
      findsOneWidget,
      reason: 'ErrorState rendered ${retry.evaluate().length} IconButtons in '
          '${combination.name}. This file measures THE retry control; it cannot tell you which '
          'of several it measured.',
    );

    final RenderBox control = tester.renderObject<RenderBox>(retry);
    final RenderObject? found = viewportAbove(control);
    expect(
      found,
      isA<RenderBox>(),
      reason: 'the retry control is no longer inside a scroll viewport with a box of its own, so '
          'ErrorState has stopped being a CustomScrollView and this measurement is about '
          'something else',
    );

    final RenderBox viewport = found! as RenderBox;
    final Rect c = globalRect(control);
    final Rect v = globalRect(viewport);

    return (
      control: c,
      viewport: v,
      below: (c.bottom - v.bottom).clamp(0.0, double.infinity),
      above: (v.top - c.top).clamp(0.0, double.infinity),
    );
  }

  // ===============================================================================================
  //  1. THE SPECIMEN CONSTANT IS BIG ENOUGH — the assertion J51 asked for
  // ===============================================================================================

  group('the retry control is wholly inside the specimen box', () {
    for (final GoldenCombination combination in kFourCombinations) {
      testWidgets('at kErrorStateSpecimenBox in ${combination.name}', (WidgetTester tester) async {
        final m = await measure(
          tester,
          boxHeight: kErrorStateSpecimenBox,
          combination: combination,
        );

        expect(
          m.below,
          0.0,
          reason: 'the retry control hangs ${m.below.toStringAsFixed(1)}pt BELOW the fold of a '
              '${kErrorStateSpecimenBox}pt specimen in ${combination.name} — control '
              '${m.control}, viewport ${m.viewport}. Nothing throws and the control is still '
              'tappable by a test, so the only symptom is that the captured image does not '
              'contain the button a merchant must press to recover. Raise '
              '`kErrorStateSpecimenBox`; do not shrink the control.',
        );
        expect(
          m.above,
          0.0,
          reason: 'the retry control sits ${m.above.toStringAsFixed(1)}pt ABOVE the top of the '
              '${kErrorStateSpecimenBox}pt specimen in ${combination.name}, which means the '
              'component is being scrolled the other way',
        );

        expect(tester.takeException(), isNull);
      });
    }
  });

  // ===============================================================================================
  //  2. THE MEASUREMENT HAS TEETH, PROVED ON THE REAL SUPERSEDED CONSTANT
  // ===============================================================================================

  /// 210 is not an invented number: it is what `component_gallery_capture_test.dart` passed until
  /// this change, and what the gallery's error-state captures were therefore taken at. Keeping it
  /// here as the negative control means the group above cannot quietly become vacuous — if
  /// `ErrorState` ever gets short enough to fit in 210, this case goes red and says so, instead of
  /// the suite reporting coverage for a measurement that can no longer fail.
  group('the measurement has teeth', () {
    const double kSupersededGalleryBox = 210;

    for (final GoldenCombination combination in kFourCombinations) {
      testWidgets('at the superseded 210 the control is below the fold in ${combination.name}',
          (WidgetTester tester) async {
        final m = await measure(
          tester,
          boxHeight: kSupersededGalleryBox,
          combination: combination,
        );

        expect(
          m.below,
          greaterThan(0.0),
          reason: 'at ${kSupersededGalleryBox}pt the retry control is INSIDE the viewport in '
              '${combination.name} — control ${m.control}, viewport ${m.viewport}. Either '
              'ErrorState shrank, in which case say so and re-pick this negative control, or this '
              'file is no longer measuring what it claims and group 1 above proves nothing.',
        );

        expect(tester.takeException(), isNull);
      });
    }
  });

  // ===============================================================================================
  //  3. THE CONTROL KEEPS THE APPROVED 44pt TARGET — fix it by giving it room, not by shrinking it
  // ===============================================================================================

  /// The owner's standing instruction on this: *"Preserve the approved premium 44px
  /// interaction-target objective. Do not globally reduce it to 24px to obtain closure."* The
  /// cheapest way to make a control fit a box it overflows is to make the control smaller, so the
  /// floor is asserted in the same file as the fit — otherwise a later "fix" to group 1 can be a
  /// regression nothing reports.
  group('the retry control keeps a 44pt target', () {
    for (final GoldenCombination combination in kFourCombinations) {
      testWidgets('in ${combination.name}', (WidgetTester tester) async {
        final m = await measure(
          tester,
          boxHeight: kErrorStateSpecimenBox,
          combination: combination,
        );

        expect(
          m.control.height,
          greaterThanOrEqualTo(44.0),
          reason: 'the retry control is ${m.control.height.toStringAsFixed(1)}pt tall in '
              '${combination.name}, under the approved 44pt interaction-target floor',
        );
        expect(
          m.control.width,
          greaterThanOrEqualTo(44.0),
          reason: 'the retry control is ${m.control.width.toStringAsFixed(1)}pt wide in '
              '${combination.name}, under the approved 44pt interaction-target floor',
        );
      });
    }
  });

  // ===============================================================================================
  //  4. THE GLYPH ON IT CAN BE SEEN, IN BOTH THEMES — found by contrast-checking the fix
  // ===============================================================================================

  /// WHY THIS GROUP IS HERE AND NOT IN A PALETTE ROW. Correcting the framing meant capturing the
  /// error state again and LOOKING at it, in all four combinations, which is the step `J51` exists
  /// to make happen. The light image showed a 44x44 core of `#335DA8` with a white glyph on it.
  /// The dark image showed **zero** pixels of that colour — because `AppColor.themeNavyBlueColor`
  /// is a process-global that `AppDarkTheme.darkColor()` reassigns, so the same `IconButton` is
  /// filled `#2AC3E5` in dark. White on `#2AC3E5` measures **2.09:1**, against the 3:1 WCAG 1.4.11
  /// asks of a graphic that carries meaning — and a refresh glyph on the only way out of an error
  /// screen carries all of it.
  ///
  /// Two independent instruments agree on those colours, which is the reason this is asserted and
  /// not merely suspected: the captured PNGs (`#335DA8` / `#2AC3E5` fill, `#FFFFFF` glyph, 1350
  /// fill pixels in both themes) and the resolved tree below.
  ///
  /// `2.09:1` IS A KNOWN NUMBER IN THIS PROJECT. `GAP-084` records exactly it for `CommonButton`'s
  /// white label on the dark primary, and records the repair as ALREADY PRESENT in this codebase:
  /// `AppButton.labelFor()` picks whichever of white and the app's near-black ink contrasts better
  /// with the fill, and measures **8.65:1** on this identical fill. This control is a second
  /// instance of that class, on the control `J51` named.
  ///
  /// NO PALETTE DECISION IS TAKEN HERE, deliberately, because that one is bundled for the owner
  /// (`GAP-269`/`271`/`272`). The fill is untouched and no brand colour moves; only the FOREGROUND
  /// is chosen by contrast from two values the app already ships, which is the same move the owner
  /// package records approvingly for `J52` — *"changes no brand colour and no fill, so no decision
  /// was taken on your behalf"*. Light is byte-identical afterwards: white already wins on
  /// `#335DA8`.
  group('the retry glyph is legible on its own fill', () {
    double luminance(Color c) {
      double channel(double v) =>
          v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
      return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
    }

    /// Composited onto the fill first, so a translucent glyph cannot read as opaque.
    double contrast(Color fg, Color bg) {
      final double a = fg.a;
      final Color flat = Color.from(
        alpha: 1,
        red: fg.r * a + bg.r * (1 - a),
        green: fg.g * a + bg.g * (1 - a),
        blue: fg.b * a + bg.b * (1 - a),
      );
      final double l1 = luminance(flat) + 0.05;
      final double l2 = luminance(bg) + 0.05;
      return l1 > l2 ? l1 / l2 : l2 / l1;
    }

    String hex(Color c) =>
        '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

    /// WCAG 2.1 SC 1.4.11: a non-text graphic that conveys meaning needs 3:1. The refresh glyph
    /// is the whole label of this control — it has no text at all, only a tooltip — so 1.4.11 is
    /// the governing criterion and 3.0 is the floor. Stated rather than rounded up to 4.5, which
    /// would be a stricter bar than the standard and would read as arbitrary the first time it
    /// fails.
    const double kGraphicFloor = 3.0;

    for (final GoldenCombination combination in kFourCombinations) {
      testWidgets('in ${combination.name}', (WidgetTester tester) async {
        pinGoldenSurface(tester);

        await tester.pumpWidget(goldenHost(
          dark: combination.dark,
          direction: combination.direction,
          child: Builder(
            builder: (BuildContext context) => SizedBox(
              height: kErrorStateSpecimenBox,
              child: ErrorState(message: 'connection_failed'.tr, onRetry: () {}),
            ),
          ),
        ));
        await tester.pumpAndSettle();

        /// The fill is read off the `Material` the button's ink is painted on, and the glyph
        /// colour off the `RichText` the `Icon` becomes — i.e. both AFTER the theme, the global
        /// `AppColor` reassignment and `IconTheme` have had their say. Reading the source
        /// constants instead is how the dark half of this defect stayed invisible: the source
        /// says `Colors.white` on `AppColor.themeNavyBlueColor` in both themes, and the second
        /// of those two names holds a different colour in each.
        final Finder button = find.byType(IconButton);
        final Material fill = tester.widget<Material>(
          find.descendant(of: button, matching: find.byType(Material)).first,
        );
        final RichText glyph = tester.widget<RichText>(
          find.descendant(of: button, matching: find.byType(RichText)).first,
        );

        final Color? background = fill.color;
        final Color? foreground = glyph.text.style?.color;

        expect(background, isNotNull,
            reason: 'the retry control no longer paints its own fill, so there is nothing to '
                'measure the glyph against and this case would pass vacuously');
        expect(foreground, isNotNull,
            reason: 'the retry glyph has no resolved colour, so it is inheriting from somewhere '
                'this measurement cannot see');

        final double ratio = contrast(foreground!, background!);

        expect(
          ratio,
          greaterThanOrEqualTo(kGraphicFloor),
          reason: 'the retry glyph measures ${ratio.toStringAsFixed(2)}:1 in '
              '${combination.name} — ${hex(foreground)} on ${hex(background)} — under WCAG '
              "1.4.11's $kGraphicFloor:1 for a graphic that conveys meaning. This control is "
              'the only way out of an error screen. Choose the foreground by contrast with '
              '`AppButton.labelFor(fill)` rather than pinning one colour: it changes no fill and '
              'no brand colour. Do NOT fix it by repainting the fill — that is a palette '
              'decision carried to the owner with GAP-269/271/272.',
        );
      });
    }
  });

  // ===============================================================================================
  //  5. NO THIRD COPY OF THE FIGURE
  // ===============================================================================================

  /// THE DIVERGENCE IS THE DEFECT, so this is the part that keeps it fixed. Two files held the
  /// same constant, one corrected itself and the other did not, and the stale one is the one that
  /// wrote the evidence. A re-pointing sweep would not have helped — there was nothing to
  /// re-point, just a second literal nobody knew about.
  ///
  /// SAFE SET, NOT DANGEROUS SPELLINGS, which is this project's rule for a census: the height
  /// handed to a box wrapping `EmptyState` or `ErrorState` in a test must be the shared constant,
  /// and **anything else fails by default** — a literal, an arithmetic expression, a locally
  /// declared `const`, or a spelling nobody has thought of yet.
  group('every specimen reads the shared constant', () {
    const Map<String, String> required = <String, String>{
      'ErrorState(': 'kErrorStateSpecimenBox',
      'EmptyState(': 'kEmptyStateSpecimenBox',
    };

    /// THE INSTRUMENT IS EXEMPT, AND ONLY THE INSTRUMENT. This file renders `ErrorState` at a
    /// PARAMETERISED height on purpose — including the superseded 210, which is the whole of
    /// group 2 — so policing itself would mean deleting the negative control that gives groups 1,
    /// 3 and 4 their meaning. Named as one path rather than matched by a pattern, so a second
    /// exemption cannot arrive unnoticed.
    const String instrument = 'test/a11y/error_state_retry_control_fit_test.dart';

    List<File> testDartFiles() {
      final Directory dir = Directory('${packageRoot().path}/test');
      final List<File> files = dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((File f) => f.path.endsWith('.dart'))
          .where((File f) => relative(f).replaceAll(r'\', '/') != instrument)
          .toList();
      files.sort((File a, File b) => a.path.compareTo(b.path));
      return files;
    }

    /// Every `height:` expression that a state component is constructed directly under, with the
    /// file and line it was read from. `codeOnly` blanks comments AND string literals, so this
    /// fires on code and never on prose about code — the census-reads-comments trap this
    /// repository has hit eight times.
    List<({String where, String component, String expression})> heightsGivenToStates() {
      final out = <({String where, String component, String expression})>[];

      for (final File file in testDartFiles()) {
        final String code = codeOnly(file.readAsStringSync());

        for (final MapEntry<String, String> entry in required.entries) {
          var from = 0;
          while (true) {
            final int at = code.indexOf(entry.key, from);
            if (at < 0) break;
            from = at + entry.key.length;

            // The construction's own enclosing box, if it has one: look back a short way for the
            // nearest `height:` and read the expression up to its comma. 200 characters covers
            // `SizedBox(height: X, child: C(` and the multi-line form of the same, and stops well
            // short of an unrelated box further up.
            final int window = at < 200 ? 0 : at - 200;
            final int h = code.lastIndexOf('height:', at);
            if (h < window) continue;

            final int comma = code.indexOf(',', h);
            if (comma < 0 || comma > at) continue;

            out.add((
              where: '${relative(file)}:'
                  '${code.substring(0, h).split('\n').length}',
              component: entry.key,
              expression: code.substring(h + 'height:'.length, comma).trim(),
            ));
          }
        }
      }

      return out;
    }

    test('PREMISE: the census finds the specimens it is meant to police', () {
      final found = heightsGivenToStates();

      expect(
        found.length,
        greaterThanOrEqualTo(4),
        reason: 'the census found only ${found.length} bounded state specimens across test/, '
            'where the golden file and the gallery contribute two each — and this file, the one '
            'exempt path, is not counted. A census that finds nothing reports "all correct" for '
            'ever.',
      );
      expect(
        File('${packageRoot().path}/$instrument').existsSync(),
        isTrue,
        reason: 'the one exempt path no longer exists, so the exemption is silently covering '
            'nothing — or covering the wrong file after a rename',
      );
      expect(
        found.map((f) => f.component).toSet(),
        containsAll(required.keys),
        reason: 'the census no longer sees one of the two components it covers, so half of it is '
            'decoration: ${found.map((f) => f.component).toSet()}',
      );
    });

    test('no specimen hard-codes its own box height', () {
      final offenders = heightsGivenToStates()
          .where((f) => f.expression != required[f.component])
          .map((f) => '${f.where}: ${f.component} is given `height: ${f.expression}` '
              'instead of `${required[f.component]}`')
          .toList();

      expect(
        offenders,
        isEmpty,
        reason: 'a second copy of a specimen box height is how the clipped retry control survived '
            'in the first place: `shared_states_golden_test.dart` corrected itself to 300 and '
            '`component_gallery_capture_test.dart` went on passing 210, so the gallery captures '
            'showed an error state with no retry button in it. Read the shared constant from '
            '`test/support/golden_harness.dart`.\n${offenders.join('\n')}',
      );
    });
  });
}
