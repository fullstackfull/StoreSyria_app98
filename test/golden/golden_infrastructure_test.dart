// ROUTE 1 · the guard on the golden infrastructure itself. NOTHING HERE SKIPS.
// =================================================================================================
//
// The golden CASES in this directory skip while their baselines are absent, which is deliberate —
// see `test/support/golden_harness.dart`. But a suite full of silent skips is how a gap becomes
// permanent: it is green, nobody is told, and a year later the baselines still do not exist.
//
// So this file always runs, and it answers the questions a skipped case cannot:
//
//   * do the fonts a baseline will be painted with actually exist, and does the harness's list
//     still match what `pubspec.yaml` declares? A font added to the app and not to the harness
//     would silently stop appearing in captures, and the only symptom would be a pixel diff
//     nobody can account for.
//   * is the design size the baselines are captured at the same size the APP lays out against?
//   * is any baseline set HALF captured? Three green pictures out of four look like coverage and
//     are not — the direction defect that motivated these goldens existed in exactly one of the
//     four combinations.
//   * does the capture job route 1 step 1 describes actually EXIST in CI, is it
//     `workflow_dispatch`-only, and does it upload rather than commit?
//   * and — the one that protects the existing gate — does the blocking `flutter test` step still
//     run WITHOUT excluding the golden tag? Narrowing that gate by a flag is the easy way to make
//     this infrastructure look finished, and it is exactly what must not happen.
//
// It also prints the capture state as a plain count, so `flutter test` output says how much of the
// baseline set exists rather than leaving it to be inferred from skip lines.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/golden_harness.dart';
import '../support/source_tree.dart';

/// The surfaces this directory has golden cases for. Asserted against the test sources below, so
/// adding a case without listing it here fails rather than going uncounted.
const List<String> kGoldenSurfaces = <String>[
  'customer-card',
  'delivery-boy-card',
  // THE CATALOGUE SURFACES. A "surface" here is one captured image, not one widget: these two show
  // every status the badge can paint, in one column per type, because the badge carries nineteen
  // hardcoded colour pairs and one baseline each would be forty files. See the header of
  // status_badge_golden_test.dart for why a column catches more per picture than a chip does.
  'order-status-badge-column',
  'payment-status-badge-column',
  // The third card. `sample_cards.dart` already called it "the third card this project measures"
  // and two files measured it; none had rendered it. Two rows per image, credit and debit, because
  // the card is a switch and one fixture only drives one side of it.
  'transaction-card',
  // ---- WAVE 3 -------------------------------------------------------------------------------
  //
  // THE SHARED STATES AND CONTROLS. Each of these is its own row in the Phase 2.5 surface
  // inventory, and each replaces or decorates a whole screen rather than one cell — so a defect
  // in one is a defect everywhere at once, which is exactly the shape of thing a per-screen
  // capture cannot localise. Every one of them already carries a repair that was driven by a
  // MEASUREMENT and whose result nobody had seen: the empty state's 1.88:1 light text, the text
  // field's 1.09:1 dark focus ring, the settings card's icon tint, the status pill's tint-on-tint
  // label. See the headers of the three wave-3 files for the full list.
  'empty-error-stale-column',
  'blocking-loader',
  'text-field-column',
  'button-column',
  'app-bar-column',
  'search-filter-menu-column',
  'status-pill-pair',
  // THE CARD FAMILIES a merchant spends the day looking at, after wave 1's customer and
  // delivery-man cards. Each is captured in every state that takes a different code path, not in
  // its happy state alone: four product branches, two coupon branches, the permitted and refused
  // stat tile.
  'product-card-grid',
  'coupon-card-column',
  'setting-card-grid',
  'home-stat-tiles-column',
  // ---- WAVE 4 -------------------------------------------------------------------------------
  //
  // THE FIRST WHOLE SCREENS. Every surface above is a COMPONENT rendered in a bare Scaffold;
  // these two are real merchant screens pumped through `screen_harness.dart` — real controller,
  // stubbed network, app bar, search row, list and all. `GAP-062`'s next action asked for exactly
  // this and named the only two ways to get it: route 2's emulator, or a screen-level widget
  // harness. There is no emulator in these containers.
  //
  // Both carry the same cards the component surfaces above photograph, which is the point:
  // `3727efc` found both list cards stretching to fill any bounded box while the app looked right,
  // because the real screen's main axis is unbounded. A component baseline cannot see that; a
  // screen baseline beside it can.
  'customers-screen',
  'products-screen',
  // ---- WAVE 5 -------------------------------------------------------------------------------
  //
  // Two more whole screens. The orders list is the surface a merchant lives on and the one whose
  // status chips this project has measured as a catalogue but never seen in a real row; the
  // coupons list is the card repaired in 01a9a09, in the list it actually ships in.
  'orders-screen',
  'coupons-screen',
];

void main() {
  final root = packageRoot().path;

  group('the fonts a baseline will be painted with', () {
    test('every face the harness lists exists on disk', () {
      final missing = kAppFontFaces.keys
          .where((p) => !File('$root/$p').existsSync())
          .toList();

      expect(missing, isEmpty,
          reason: 'the harness would paint these in the fallback font, so a baseline captured now '
              'would record glyphs the app never draws: ${missing.join(', ')}');
    });

    test('the harness list matches what pubspec.yaml declares, in both directions', () {
      final pubspec = File('$root/pubspec.yaml').readAsStringSync();

      // The fonts: block, read as text rather than parsed: this repository has no yaml dependency
      // and adding one for a guard test would be a larger change than the guard.
      final declared = RegExp(r'-\s*asset:\s*(assets/fonts/[^\s]+)')
          .allMatches(pubspec)
          .map((m) => m.group(1)!)
          .toSet();

      expect(declared, isNotEmpty,
          reason: 'premise: pubspec.yaml really declares font assets. If this fails the regex has '
              'drifted from the manifest and every other assertion here is meaningless');

      expect(kAppFontFaces.keys.toSet(), declared,
          reason: 'the harness and the manifest disagree about which font faces the app has. '
              'A face in the manifest but not the harness never reaches a baseline; a face in the '
              'harness but not the manifest makes loadAppFonts() throw');
    });
  });

  group('the size a baseline is captured at', () {
    test('is the size the app itself lays out against', () {
      final appSource = File('$root/lib/store_go.dart').readAsStringSync();
      final match = RegExp(r'designSize:\s*const\s+Size\(\s*(\d+)\s*,\s*(\d+)\s*\)')
          .firstMatch(appSource);

      expect(match, isNotNull,
          reason: 'premise: lib/store_go.dart states its own designSize. If this fails, read the '
              'file — the harness constant can no longer be checked against the app');

      final appSize = Size(
        double.parse(match!.group(1)!),
        double.parse(match.group(2)!),
      );

      expect(kGoldenDesignSize, appSize,
          reason: 'baselines would be captured at a size the app never lays out against, so every '
              'picture would show ScreenUtil scaling that no device produces');
    });
  });

  group('the baseline set', () {
    test('is never HALF captured — all four combinations or none', () {
      final report = <String, List<String>>{};

      for (final surface in kGoldenSurfaces) {
        final present = kFourCombinations
            .where((c) => File('$root/test/golden/${goldenPath(surface, c)}').existsSync())
            .map((c) => c.name)
            .toList();
        report[surface] = present;
      }

      final partial = report.entries
          .where((e) => e.value.isNotEmpty && e.value.length != kFourCombinations.length)
          .map((e) => '${e.key} has only ${e.value.join(', ')}')
          .toList();

      expect(partial, isEmpty,
          reason: 'a partly captured surface is worse than an uncaptured one: the present '
              'combinations go green and read as coverage while the missing one — which is where '
              'the direction defect that motivated these goldens actually lived — is silently '
              'unchecked. ${partial.join('; ')}');

      // Not an assertion: the capture state, said out loud.
      final captured = report.values.where((v) => v.length == kFourCombinations.length).length;
      // ignore: avoid_print
      print('[golden] $captured of ${kGoldenSurfaces.length} surfaces have a reviewed baseline set '
          '(${captured * kFourCombinations.length} of '
          '${kGoldenSurfaces.length * kFourCombinations.length} images). '
          '${captured == kGoldenSurfaces.length ? 'Complete.' : 'Route 1 step 2 is outstanding: '
              'run the capture job, review the PNGs, commit them.'}');
    });

    test('every golden case in this directory is listed in kGoldenSurfaces', () {
      final files = Directory('$root/test/golden')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('_golden_test.dart'))
          .toList();

      expect(files, isNotEmpty, reason: 'premise: this directory holds golden test files');

      final referenced = <String>{};
      for (final file in files) {
        for (final m in RegExp(r"goldenPath\(\s*'([a-z0-9-]+)'")
            .allMatches(file.readAsStringSync())) {
          referenced.add(m.group(1)!);
        }
      }

      expect(referenced, kGoldenSurfaces.toSet(),
          reason: 'a golden case names a surface this file does not count, or this file counts one '
              'that no case renders, so the capture report above is wrong');
    });

    test("the directory's README promises the set a reviewer will actually be handed", () {
      // THE README IS THE ONLY ARTEFACT IN ROUTE 1 THAT A PERSON READS, and it was the only one
      // nothing pinned. Step 2 is "a person downloads that artifact and looks at every image",
      // so the README is what tells them how many images that is and which surfaces they cover.
      // The assertions above tie `kGoldenSurfaces` to the golden test sources in both directions;
      // this ties the prose to `kGoldenSurfaces`, which closes the loop.
      //
      // It is not a tidiness check. The capture job produces four images per surface, so a README
      // naming two surfaces while the suite renders twenty understates the review by 72 images --
      // and the size of that review is exactly what the open owner question about releasing these
      // baselines is asking about. A reviewer who stops after the eight they were promised ships
      // the other seventy-two unreviewed, which is the one thing this directory exists to prevent.
      final readme = File('$root/test/golden/goldens/README.md').readAsStringSync();

      final named = RegExp(r'`([a-z0-9-]+)`')
          .allMatches(readme)
          .map((m) => m.group(1)!)
          .where(kGoldenSurfaces.contains)
          .toSet();

      expect(named, kGoldenSurfaces.toSet(),
          reason: 'the README names a different set of surfaces than the suite renders. A '
              'reviewer is told to look at every image and this file is where they learn what '
              '"every" means.');

      // And the count, stated in digits, because that is the number a reviewer plans around.
      expect(readme, contains('${kGoldenSurfaces.length * 4}'),
          reason: 'the README does not state the number of images the capture job produces '
              '(${kGoldenSurfaces.length} surfaces x 4 combinations = '
              '${kGoldenSurfaces.length * 4}).');
    });
  });

  group('the CI wiring route 1 step 1 describes', () {
    late String workflow;
    late String workflowCode;

    setUp(() {
      workflow = File('$root/.github/workflows/ci.yml').readAsStringSync();

      // THE PROSE MUST NOT BE SEARCHED, and the first draft of this file got it wrong in a way
      // worth keeping the note for. `--exclude-tags` is the flag that would narrow the blocking
      // gate, and the comment block explaining WHY it was not used naturally contains the string.
      // So the whole-file search failed on this repository's own explanation of the thing it was
      // checking had not happened. Comments are stripped, the way
      // `test/support/source_tree.dart::codeOnly` does it for Dart.
      workflowCode = workflow
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('#'))
          .join('\n');
    });

    test('a capture job exists and runs --update-goldens', () {
      expect(workflowCode, contains('--update-goldens'),
          reason: 'route 1 step 1 is a job that regenerates the baselines and uploads them for '
              'human review. Without it the skip reason on every golden case points at nothing');
    });

    test('the capture job is workflow_dispatch-only', () {
      expect(workflowCode, contains('workflow_dispatch'),
          reason: 'the capture job must be triggered by hand. A capture that ran on every push '
              'would regenerate the baselines from whatever the code currently draws, which turns '
              'the pixel comparison into a no-op and removes the human review step entirely');

      final captureJob = RegExp(r'if:\s*github\.event_name\s*==\s*.workflow_dispatch.')
          .hasMatch(workflowCode);
      expect(captureJob, isTrue,
          reason: 'the capture job has no event guard, so it would also run on pull_request and '
              'push — see the reason above');
    });

    test('it uploads the images instead of committing them', () {
      expect(workflowCode, contains('upload-artifact'),
          reason: 'the captured PNGs must leave CI as an artifact a human downloads and reviews. A '
              'job that committed them would be the agent approving its own baselines');

      // SCOPED TO THE CAPTURE JOB, not the whole file. The previous form asked whether
      // `git commit` and `--update-goldens` both appear ANYWHERE in ci.yml, so an unrelated
      // `git commit` added to any other job would have failed it, and — worse — the real question
      // (does the job that captures also commit?) was never asked. Found by an adversarial review.
      final captureJobBody = workflowCode.contains('  goldens:')
          ? workflowCode.substring(workflowCode.indexOf('  goldens:'))
          : '';
      expect(captureJobBody, isNot(isEmpty),
          reason: 'the `goldens:` capture job is gone from ci.yml');
      expect(captureJobBody.contains('git commit') || captureJobBody.contains('git push'), isFalse,
          reason: 'the CAPTURE JOB commits or pushes. Route 1 step 2 is a human review of the '
              'images, and a job that commits them is the automation approving its own baselines');
    });

    test('THE EXISTING BLOCKING GATE IS NOT NARROWED', () {
      // The honest alternative to self-skipping cases was `flutter test --exclude-tags golden`,
      // which would have removed a flag's worth of coverage from the one gate that is declared
      // blocking and 100%. This asserts that was not done.
      expect(workflowCode, isNot(contains('--exclude-tags')),
          reason: 'the blocking `flutter test` step now excludes a tag. The golden cases skip '
              'themselves while their baselines are absent precisely so this gate did not have to '
              'be narrowed — restore the gate and let the cases skip');

      // And the gate itself is still there, unqualified. Asserting only the absence of a flag
      // would pass if somebody deleted the step outright.
      expect(workflowCode, contains('run: flutter test --reporter expanded'),
          reason: 'the blocking, unfiltered `flutter test` step is gone from ci.yml');
    });
  });

  group('the golden cases themselves', () {
    test('are tagged, so the capture job can select exactly them', () {
      final files = Directory('$root/test/golden')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('_golden_test.dart'));

      for (final file in files) {
        // COMMENTS STRIPPED HERE TOO. Counting `matchesGoldenFile` in RAW source means a mention
        // in a docstring inflates the expectation and the test fails for a reason that has nothing
        // to do with tagging — the mirror image of the dart_test.yaml trap above.
        final source = file
            .readAsLinesSync()
            .where((l) => !l.trimLeft().startsWith('//'))
            .join('\n');
        final goldenCalls = RegExp('matchesGoldenFile').allMatches(source).length;
        final tags = RegExp(r"tags:\s*const\s*<String>\[\s*'golden'\s*\]")
            .allMatches(source)
            .length;

        expect(tags, goldenCalls,
            reason: '${relative(file)} has $goldenCalls golden expectations but $tags tagged '
                'cases. An untagged case is not selected by `--tags golden`, so the capture job '
                'would never generate its baseline and it would skip for ever');
      }
    });

    test('the tag is declared, so the runner does not reject it', () {
      final config = File('$root/dart_test.yaml');
      expect(config.existsSync(), isTrue,
          reason: 'dart_test.yaml must declare the `golden` tag. An undeclared tag makes '
              '`--tags golden` print a warning and, with the runner configured strictly, fail');

      // COMMENTS STRIPPED, AND THE DECLARATION MATCHED STRUCTURALLY. The first version asserted
      // `contains('golden')` over the whole file — and dart_test.yaml's own comments say the word
      // "golden" five times explaining what the tag is for, so the assertion passed whether or not
      // the declaration existed. Delete the `tags:` block and it still went green. That is the
      // same prose trap this file already fixed for its ci.yml assertions, repeated six tests
      // later. Found by an adversarial review of this change.
      final declarations = config
          .readAsLinesSync()
          .where((l) => !l.trimLeft().startsWith('#'))
          .join('\n');

      expect(
        RegExp(r'^\s*tags\s*:\s*$', multiLine: true).hasMatch(declarations)
            && RegExp(r'^\s+golden\s*:', multiLine: true).hasMatch(declarations),
        isTrue,
        reason: 'dart_test.yaml no longer DECLARES a `golden:` entry under `tags:` — the word may '
            'still appear in its comments, which is what the previous version of this assertion '
            'was matching. Live YAML:\n$declarations',
      );
    });
  });
}
