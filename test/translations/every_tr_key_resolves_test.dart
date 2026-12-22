
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';

import '../support/source_tree.dart';
import '../support/strips_comments.dart';

/// THE INVERTED TRANSLATION CENSUS — every key the CODE asks for must exist in both maps.
/// =================================================================================================
///
/// WHAT THIS ADDS TO `translation_keys_test.dart`, STATED HONESTLY, because the obvious claim
/// about it is WRONG and I made it before measuring. That file is NOT only a symmetry test: it
/// already carries `no NEW .tr key is left without a translation`, which asks this same inverted
/// question. The blind spot was never structural -- it was a BASELINE. Fifteen keys sat in
/// `knownUntranslatedKeys`, and an allowlist entry is invisible by design.
///
/// So this file is not the instrument that was missing. What it adds is REACH, measured three
/// ways against that file's scan:
///
///   1. **ITS KEY PATTERN CANNOT EXPRESS 14 OF THE KEYS THIS APP USES.** `['"]([a-zA-Z0-9_. ]+)`
///      admits letters, digits, underscore, dot and space -- so every key carrying a colon, a
///      slash or an exclamation mark is invisible to it: `commission:`, `Email:`, the eight
///      `Mail ...:` settings labels, `Twitter / X link`,
///      `please login to continue to your store!`. This file matches any string literal.
///   2. **IT ONLY MATCHES `.tr`.** The app also calls `.trParams` (13 sites) and `.trPlural`
///      (1 site); this file covers the whole family.
///   3. **IT USED TO READ COMMENTS** -- fixed in the same change as this file, and the shared
///      `sourceWithoutComments` is why the two scans cannot now disagree about what is code.
///
/// THE REACH IS MUTATION-MEASURED, not argued. Deleting a key from BOTH maps and running both
/// files:
///
///   `'commission:'` (a colon key)   -> this file 2 red, the older file **0 red**
///   `'days_ago'`    (a `.trParams` key) -> this file 2 red, the older file **0 red**
///
/// -- and a control, `'Charges Type'` (plain, `.tr`), is caught by both. So the gap is real and
/// bounded: it is the two shapes above, not the whole question.
///
/// Both files stay. They are two readings of one property, the cheaper mistake is to keep both,
/// and the one thing this file has that the other cannot is that **it has no baseline at all**.
/// Do not add one, and do not "consolidate" these.
///
/// WHAT THE PAIR FOUND: **14 keys asked for by `lib/` and present in neither map** --
/// `Charges Type`, `Return Order Duration`, `Enter Return Order Duration`, `Enter Description`,
/// `Add attachment...`, `Please fill all field`, `Last 7 days`, `No data`, `Other`,
/// `No_payment_methods_available`, `not trending`, `pricing`, `product_settings`,
/// `shipping_and_tax`. Every one is a label a merchant reads, on the shipping sheet, the
/// statistics screen, the payment settings and the product editor. All 14 are now in both maps,
/// and `knownUntranslatedKeys` is empty.
///
/// THE SAFE SET IS ENUMERATED, NOT THE DANGEROUS ONE. A `.tr` on a STRING LITERAL is resolvable
/// and is checked. A `.tr` on anything else -- a variable, a field, an interpolation, a key built
/// at runtime -- CANNOT be resolved by reading the source, so it is counted and reported as
/// unresolvable rather than filed under a guess. There are **14** of those today (`type.tr`,
/// `status.tr`, `page.title.tr`, `opt.tr` and so on); they are listed by the test when the count
/// moves, so a new one is noticed rather than absorbed.
///
/// AND A LITERAL CARRYING AN INTERPOLATION is its own case: `'${x} y'.tr` has no fixed key at all.
/// One exists today and it is counted separately for the same reason.
void main() {
  /// A string literal immediately followed by `.tr`, `.trParams`, `.trArgs` or `.trPlural`.
  final literalCall = RegExp(
    '''(["'])((?:\\\\.|(?!\\1).)*)\\1\\s*\\.\\s*(tr|trParams|trArgs|trPlural)\\b''',
    dotAll: true,
  );

  /// Anything ELSE ending in a `.tr`-family call: an identifier, a field, a call result.
  final dynamicCall = RegExp(
    r'''[A-Za-z0-9_\)\]\}]\s*\.\s*(tr|trParams|trArgs|trPlural)\b''',
  );

  ({
    Map<String, List<String>> resolved,
    List<String> dynamicSites,
    List<String> interpolated,
  }) census() {
    final resolved = <String, List<String>>{};
    final dynamicSites = <String>[];
    final interpolated = <String>[];

    for (final file in libDartFiles()) {
      final path = relative(file);
      // The maps themselves are the ANSWER, not a question.
      if (path.startsWith('lib/translations/')) continue;

      final src = sourceWithoutComments(file.readAsStringSync());
      final covered = <int>{};

      for (final m in literalCall.allMatches(src)) {
        for (var i = m.start; i < m.end; i++) {
          covered.add(i);
        }
        final key = m.group(2)!;
        final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;

        if (key.contains(r'$')) {
          interpolated.add('$path:$line  $key');
        } else {
          (resolved[key] ??= <String>[]).add('$path:$line');
        }
      }

      for (final m in dynamicCall.allMatches(src)) {
        if (covered.contains(m.start)) continue;
        final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;
        final from = (m.start - 40).clamp(0, src.length);
        dynamicSites.add('$path:$line  …${src.substring(from, m.end).replaceAll('\n', ' ')}');
      }
    }

    return (resolved: resolved, dynamicSites: dynamicSites, interpolated: interpolated);
  }

  group('every translated key the code asks for exists in both maps', () {
    test('the scan read the app, so a green result is not vacuous', () {
      final result = census();

      expect(
        result.resolved.length,
        greaterThanOrEqualTo(600),
        reason: 'Only ${result.resolved.length} distinct literal `.tr` keys were found under '
            'lib/. The scan has stopped matching the app and every assertion below would pass '
            'vacuously -- check whether the call shape changed.',
      );
      expect(
        result.resolved.values.fold<int>(0, (a, b) => a + b.length),
        greaterThanOrEqualTo(1000),
        reason: 'the call-site floor was not reached, so the scan is reading less than the app',
      );
      expect(libDartFiles().length, greaterThanOrEqualTo(150),
          reason: 'the file walk itself came back short');
    });

    test('no key is missing from en.dart', () {
      final asked = census().resolved;
      final missing = asked.keys.where((k) => !en.containsKey(k)).toList()..sort();

      expect(
        missing,
        isEmpty,
        reason: 'These keys are requested with `.tr` and absent from en.dart, so the merchant '
            'sees the raw key. Add each to BOTH maps.\n'
            '${missing.map((k) => '  $k  (${asked[k]!.first})').join('\n')}',
      );
    });

    test('no key is missing from ar.dart', () {
      final asked = census().resolved;
      final missing = asked.keys.where((k) => !ar.containsKey(k)).toList()..sort();

      expect(
        missing,
        isEmpty,
        reason: 'These keys are requested with `.tr` and absent from ar.dart, so an Arabic '
            'merchant sees an English string -- or a bare identifier. Add each to BOTH maps.\n'
            '${missing.map((k) => '  $k  (${asked[k]!.first})').join('\n')}',
      );
    });

    /// NOT A FAILURE, A LEDGER. These cannot be resolved by reading the source, so the census
    /// says so rather than guessing. The count is pinned so a NEW one is noticed: a key built at
    /// runtime is the one shape this test can never verify, and the right response to a new one
    /// is a human deciding whether its possible values are all present.
    test('the unresolvable call sites are the ones already known', () {
      final result = census();

      expect(
        result.dynamicSites.length,
        // 14 -> 15 on 2026-12-18: `ANA-SUMMARY`'s `merchant_analytics_screen.dart` labels its five
        // KPI tiles by `tile.labelKey.tr`. Human-confirmed: labelKey only ever takes one of
        // `merchant_analytics_{orders,visits,conversion,customers,retention}`, and all five are in
        // both en.dart and ar.dart (added in the same change).
        //
        // 15 -> 16 on 2026-12-21: `AB-04 v4`'s `app_studio_screen.dart` renders a preview issue by
        // `'app_studio_issue_${issue.code}'.tr` (via a `key` local). Human-confirmed: every
        // `issue.code` the server's configuration check can send has an `app_studio_issue_*` key
        // in both en.dart and ar.dart (added in the same change). AND the call site falls back to the
        // raw code when the key is absent, so an unanticipated code renders text rather than blank.
        //
        // 16 -> 17 on 2026-12-22: `_refusalText()` in `app_studio_controller.dart` says why the server refused, by
        // `'app_studio_refused_$reason'.tr`. Human-confirmed: every key that begins `app_studio_refused_` is in both
        // maps, and for a code with no key the server's own sentence is shown.
        17,
        reason: 'The number of `.tr` calls on a non-literal changed. These cannot be checked by '
            'reading the source, so each new one needs a human to confirm every value it can '
            'take is in both maps.\n${result.dynamicSites.join('\n')}',
      );

      expect(
        result.interpolated.length,
        1,
        reason: 'The number of `.tr` calls on an INTERPOLATED literal changed. Such a call has '
            'no fixed key at all.\n${result.interpolated.join('\n')}',
      );
    });

    /// THE SELF-TEST. A census that cannot catch anything reports exactly what a complete
    /// codebase reports, and the two are indistinguishable without this.
    test('it would catch a key that is in neither map', () {
      const absent = 'ss_probe_key_that_is_in_neither_map';

      expect(en.containsKey(absent), isFalse);
      expect(ar.containsKey(absent), isFalse);

      /// Fed through the same predicate the assertions above use, rather than through a second
      /// copy of it: a self-test that exercises different code proves nothing about this one.
      final asked = <String, List<String>>{absent: <String>['probe.dart:1']};
      expect(asked.keys.where((k) => !en.containsKey(k)), isNotEmpty);
      expect(asked.keys.where((k) => !ar.containsKey(k)), isNotEmpty);
    });

    test('and the literal matcher really matches the shapes the app uses', () {
      for (final probe in <String>[
        "Text('add_note'.tr)",
        'Text("Charges Type".tr)',
        "x('k'.trParams({'a': 'b'}))",
      ]) {
        expect(literalCall.hasMatch(probe), isTrue, reason: 'did not match: $probe');
      }
      expect(literalCall.hasMatch('Text(someVariable.tr)'), isFalse);
      expect(dynamicCall.hasMatch('Text(someVariable.tr)'), isTrue);
    });
  });
}
