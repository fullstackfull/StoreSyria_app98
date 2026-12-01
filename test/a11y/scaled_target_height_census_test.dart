import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/source_tree.dart';
import '../support/strips_comments.dart';

/// EVERY SCALED HEIGHT THAT COULD FALL UNDER THE MINIMUM TARGET, enumerated rather than sampled.
/// =================================================================================================
///
/// WHY A CENSUS AND NOT MORE SURFACES. `small_surface_target_test.dart` proves the defect CLASS
/// exists by rendering four surfaces at three sizes. It cannot prove the class is EXHAUSTED --
/// for that you have to read every candidate in `lib/`, and until this file there was no
/// committed test that did. The class was established by a one-off scan the repository could not
/// re-run, which is the same shape as a figure in a document that nothing asserts.
///
/// THE MECHANISM. ScreenUtil's `.h` and `.w` multiply by a factor derived from the surface
/// against the app's own `designSize` of 360x800 (`store_go.dart`). **Measured in this harness**,
/// not derived from the viewport ratio -- which would have given the wrong number:
///
///     360x800   1.h = 1.00000   48.h = 48.00     (the design size; the factor is exactly 1)
///     360x640   1.h = 0.87500   48.h = 42.00
///     320x568   1.h = 0.87500   48.h = 42.00     1.w = 0.88889
///
/// The guideline corroborates it independently: `androidTapTargetGuideline` reported the balance
/// sheet's `52.h` submit button as **45.5** at 360x640, and 52 x 0.875 = 45.5.
///
/// SO ANY SCALED HEIGHT UNDER 54.86 IS A TARGET THAT FAILS SOMEWHERE. A literal of 48 is exactly
/// the minimum at the design size and 42 below it; a literal of 55 clears 48 everywhere
/// (55 x 0.875 = 48.1). Everything below that clears the minimum on a reference device at best.
///
/// IT COVERED ONLY [48, 54.86) UNTIL THE PUSHED-SCREEN SWEEP, AND THE HALF IT LEFT OUT WAS THE
/// LARGER ONE. The band was drawn around "a value that LOOKS compliant and is not", which is the
/// subtle case -- but a literal already BELOW 48 at the design size fails at every size, and
/// nothing enumerated those at all. Six were live when this was extended, found by execution, not
/// by this census: `customer_contact.dart`'s three contact pills at `42.h` (36.8dp on a small
/// phone -- call, WhatsApp and e-mail, the controls for reaching a customer), `AppButton`'s own
/// `48.h` default reached through `height ?? 48.h`, and six `AppButton(height: 40.h | 44.h | 45.h)`
/// call sites including both buttons of every confirm dialog in the app. So the rule now runs from
/// zero to the band top, and the two halves have different reasons to exist rather than one.
///
/// THE SAFE SET IS ENUMERATED, WHICH IS THE WHOLE POINT. Such a height is compliant only if its
/// statement carries a FLOOR -- an explicit `kMinInteractiveDimension` guard. Any other spelling
/// fails, including one nobody has thought of yet. The alternative, a pattern of known-bad
/// spellings, is what this project has been wrong about eight times.
///
/// IT JUDGES INTERACTIVITY, AND THE LEDGER IS WHY. An earlier revision of this header claimed the
/// rule "applies regardless of whether the widget is interactive" while the code below has always
/// asked -- `notTargets` exists for exactly that answer. The claim was the wrong one to leave
/// standing: below 48 the app is full of decorative boxes at `20.h`, `30.h`, `40.h`, and a rule
/// that flagged them would be a nuisance ratchet, which is the kind a workstream argues for
/// weakening. The non-target LEDGER is still pinned only over the original [48, 54.86) band,
/// where its eight entries are few enough to re-confirm by hand and where a decorative box that
/// gains an `onTap` is the thing worth noticing.
///
/// COMMENTS ARE STRIPPED FIRST, through the shared `sourceWithoutComments`. This repository has
/// been bitten eight times by a census satisfied or broken by prose about the thing it measures,
/// and this lane found the ninth -- a `Get.dialog` inside a comment inflating a dialog count.
void main() {
  /// The band, from the measurement in the header. `bandTop` is exclusive.
  const double minimumTarget = kMinInteractiveDimension; // 48
  const double smallestFactor = 0.875;
  const double bandTop = minimumTarget / smallestFactor; // 54.857…

  /// `height: <number>.h` or `height: <number>.w` -- the two ScreenUtil units this app uses for
  /// a vertical dimension. A unitless `height: 48` does not scale and is always compliant.
  final scaledHeight = RegExp(r'height:\s*([0-9]+(?:\.[0-9]+)?)\s*\.\s*([hw])\b');

  /// A floor is any `kMinInteractiveDimension` in the same statement. Statements are delimited by
  /// `,` at this nesting level in practice, so the window is the rest of the line plus the next:
  /// the shipped spelling is `height: 52.h < kMinInteractiveDimension ? kMinInteractiveDimension
  /// : 52.h,` which can wrap.
  bool hasFloor(String src, int matchEnd) {
    final window = src.substring(matchEnd, (matchEnd + 160).clamp(0, src.length));
    final statement = window.split(RegExp(r',\s*\n')).first;
    return statement.contains('kMinInteractiveDimension');
  }

  /// The text of the widget call that ENCLOSES [at] -- found by balanced parentheses, not by a
  /// character window. Scanning back for the first unmatched `(` and forward to its partner is
  /// what makes "the same constructor" a measurement rather than a guess about line distance.
  String enclosingCall(String src, int at) {
    var depth = 0;
    var open = -1;
    for (var i = at; i >= 0; i--) {
      final c = src[i];
      if (c == ')') {
        depth++;
      } else if (c == '(') {
        if (depth == 0) {
          open = i;
          break;
        }
        depth--;
      }
    }
    if (open < 0) return '';

    depth = 0;
    for (var i = open; i < src.length; i++) {
      final c = src[i];
      if (c == '(') {
        depth++;
      } else if (c == ')') {
        depth--;
        if (depth == 0) return src.substring(open, i + 1);
      }
    }
    return src.substring(open);
  }

  /// A height is a TOUCH TARGET when the call it sits in also takes an interaction callback.
  /// That is the whole interactivity test, and it is deliberately the only one: deciding by
  /// WIDGET NAME would need a list of interactive widgets, and a list is always short by the one
  /// nobody thought of -- this app's own controls include `CommonIconButton`, `AppButton` and
  /// `SmallCommonIconButton`, none of which a framework-name list would hold.
  final callback = RegExp(r'\b(onTap|onPressed|onChanged|onLongPress)\s*:');

  ({List<String> inBand, List<String> floored, List<String> notTargets, int total}) census() {
    final inBand = <String>[];
    final floored = <String>[];
    final notTargets = <String>[];
    var total = 0;

    for (final file in libDartFiles()) {
      final path = relative(file);
      final src = sourceWithoutComments(file.readAsStringSync());

      for (final m in scaledHeight.allMatches(src)) {
        total++;
        final value = double.parse(m.group(1)!);
        if (value >= bandTop) continue;

        final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;
        final where = '$path:$line  height: ${m.group(1)}.${m.group(2)}';

        if (!callback.hasMatch(enclosingCall(src, m.start))) {
          // The ledger is pinned over the ORIGINAL band only -- see the header.
          if (value >= minimumTarget) notTargets.add(where);
          continue;
        }

        // The floor may sit before the value (`height: 52.h < kMin... ? ...`) so look from the
        // start of the match, not only after it.
        if (hasFloor(src, m.start)) {
          floored.add(where);
        } else {
          inBand.add(where);
        }
      }
    }

    return (inBand: inBand, floored: floored, notTargets: notTargets, total: total);
  }

  group('no scaled height can fall under the minimum target', () {
    test('the scan read the app, so a green result is not vacuous', () {
      final result = census();

      expect(result.total, greaterThanOrEqualTo(150),
          reason: 'Only ${result.total} scaled heights were found in lib/. The scan has stopped '
              'matching the app and every assertion below would pass vacuously.');
      expect(libDartFiles().length, greaterThanOrEqualTo(150),
          reason: 'the file walk itself came back short');
    });

    test('the band is the one the measurement produced', () {
      /// Pinned so a later edit cannot widen the band to make a failure go away. 48 is Material's
      /// minimum; 0.875 is the measured factor at both smaller sizes in the set.
      expect(minimumTarget, 48.0);
      expect(smallestFactor, 0.875);
      expect(bandTop, closeTo(54.857, 0.001));
    });

    test('every height in the band carries a floor', () {
      final result = census();

      expect(
        result.inBand,
        isEmpty,
        reason: 'These heights are below ${bandTop.toStringAsFixed(2)} on a control, so they '
            "fall under Material's 48 somewhere in the supported set: one between 48 and "
            '${bandTop.toStringAsFixed(2)} clears it at the design size (360x800) and fails on '
            'every shorter device, which renders it at 87.5%, and one already below 48 fails '
            'everywhere. Floor each one:\n'
            '    height: X.h < kMinInteractiveDimension ? kMinInteractiveDimension : X.h\n'
            'which is inert at the design size and only restores the minimum where the scale '
            'had eroded it.\n${result.inBand.join('\n')}',
      );
    });

    test('the floors that exist are still there, so the ratchet cannot quietly unwind', () {
      final result = census();

      expect(
        result.floored.length,
        greaterThanOrEqualTo(5),
        reason: 'Fewer floors than the five this class was repaired with. A floor removed '
            'without the height changing is the silent reversal this test exists to catch.\n'
            '${result.floored.join('\n')}',
      );
    });

    /// A LEDGER, NOT A FAILURE. Eight heights in the band sit on DECORATIVE boxes -- icon
    /// plates, avatars, a notification type icon, a dialog's icon well -- whose enclosing call
    /// takes no interaction callback. They are not touch targets and flooring them would be
    /// noise. The count is pinned so a NEW one is noticed: if a decorative box in this band
    /// later gains an `onTap`, it moves out of this list and into the assertion above.
    test('the in-band heights that are not touch targets are the ones already known', () {
      final result = census();

      expect(
        result.notTargets.length,
        8,
        reason: 'The number of in-band heights on non-interactive boxes changed. Each needs a '
            'human to confirm it is still decorative -- one that gained a callback is a target '
            'and must be floored.\n${result.notTargets.join('\n')}',
      );
    });

    /// THE SELF-TEST. A census that cannot catch anything reports what a clean codebase reports.
    test('it catches an unfloored height in the band, and leaves the rest alone', () {
      bool flagged(String source) {
        final src = sourceWithoutComments(source);
        for (final m in scaledHeight.allMatches(src)) {
          final value = double.parse(m.group(1)!);
          if (value >= bandTop) continue;
          if (!callback.hasMatch(enclosingCall(src, m.start))) continue;
          if (!hasFloor(src, m.start)) return true;
        }
        return false;
      }

      // BELOW 48, no floor -> caught. The half the band used to miss; `42.h` is the measured
      // spelling from `customer_contact.dart` and `40.h` the one from every confirm dialog.
      expect(flagged('SizedBox(height: 42.h, child: x, onTap: y)'), isTrue);
      expect(flagged('AppButton(height: 40.h, onPressed: y)'), isTrue);
      expect(flagged('B(height: 1.h, onTap: y)'), isTrue);

      // In the band, no floor -> caught.
      expect(flagged('SizedBox(height: 52.h, child: x, onTap: y)'), isTrue);
      expect(flagged('SizedBox(height: 48.h, child: x, onPressed: y)'), isTrue);
      expect(flagged('SizedBox(height: 54.h, child: x, onChanged: y)'), isTrue);
      expect(flagged('CommonIconButton(height: 51.h, onPressed: y)'), isTrue);
      expect(flagged('SizedBox(height: 50.w, child: x, onTap: y)'), isTrue);

      // In the band WITH a floor -> allowed.
      expect(
        flagged('B(height: 52.h < kMinInteractiveDimension ? kMinInteractiveDimension : 52.h,'
            ' onPressed: y)'),
        isFalse,
      );

      // Above the band top -> not this test's business. `44.h` used to be here, on the ground
      // that a value already undersized at the design size was "a different defect"; it is the
      // same defect found earlier, and it is now caught above.
      expect(flagged('SizedBox(height: 56.h, child: x, onTap: y)'), isFalse,
          reason: '56 x 0.875 = 49, which clears the minimum everywhere');
      expect(flagged('SizedBox(height: 48, child: x, onTap: y)'), isFalse,
          reason: 'a unitless height does not scale');

      // And a COMMENT about a bad height must not trip it -- the ninth-instance trap.
      expect(flagged('// was B(height: 52.h, onTap: y) before the floor\nconst x = 1;'), isFalse);

      // AND A DECORATIVE BOX IS NOT THIS TEST'S BUSINESS, at any height.
      expect(flagged('Container(width: 48.w, height: 48.w, decoration: d)'), isFalse,
          reason: 'a box with no interaction callback is not a touch target');
      expect(flagged('Container(width: 20.w, height: 20.w, decoration: d)'), isFalse,
          reason: 'nor is a small one -- which is why the ledger below 48 is not pinned');
    });
  });
}
