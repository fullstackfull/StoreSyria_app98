// Localization completeness — measured, not assumed.
//
// SCOPE NOTE. Visual redesign is explicitly out of scope, so this file does
// NOT change a single screen and does not touch RTL layout. It measures two
// things that silently degrade the Arabic build and locks the measurements in
// as a ratchet.
//
// WHAT WAS MEASURED, as a DATED SNAPSHOT. Read the warning under the table
// before quoting any of these numbers.
//
//                                           taken   2026-10   2026-11-02
//   en.dart                                   640       646          676
//   ar.dart                                   642       648          678
//   distinct literal `.tr` keys used in lib/  523       527          550
//   used but defined in NEITHER map            47        46           44
//   defined on one side only                    2         2            2
//
// NOTHING IN THIS SUITE ASSERTS THESE FIVE NUMBERS, and that is why the middle
// column is wrong. It was written under a sentence reading "three of the five
// totals had drifted ... so they are corrected here rather than left to be
// quoted" -- and then FOUR of the five drifted again, en.dart and ar.dart by
// thirty keys each. The ratchet below never noticed, correctly: it asserts
// SET properties (did the gap grow, is a baseline stale, is a key one-sided),
// and a count in a comment is not one of them.
//
// So treat the right-hand column as what it is -- a measurement taken on one
// day, reproducible with this file's own `_declaredKeys` / `_usedKeys` helpers
// against `lib/`, and stale the moment copy is added. The invariants that are
// actually enforced are the three tests below, not this table. There are now
// NO one-sided keys -- `knownOneSidedKeys` is empty, see its own note for how
// the last two were closed -- and that IS asserted.
//
// 2026-11-02, P1-SEC-46 client half: the untranslated baseline FELL BY ONE
// AGAIN, and this time CI found it rather than a reading. `cost_price` was
// declared here as a known gap. `product_detail_screen` asks for it as
// `'cost_price'.tr` while `add_new_product_screen` asks for `'costPrice'.tr`,
// and only the second spelling was in either map -- so that screen rendered the
// raw identifier to the merchant, in BOTH languages. Supplying `cost_price` in
// en.dart and ar.dart made this baseline entry stale, `the baselines are not
// stale` failed on a real runner with `Actual: ['cost_price']`, and the entry
// was deleted. SAME SHAPE AS THE 2026-10-28 NOTE BELOW, and the second half of
// the ratchet's job both times: it refuses a baseline that has outlived its
// gap, not only a gap that grows. Worth noting that the Laravel repository's
// known-test-outcomes gate asserts its declared set in both directions for
// exactly the same reason, and failed in exactly the same way the same day.
//
// 2026-10-28, P2-07-9: the untranslated baseline FELL BY ONE. `'Page views over
// the selected period'` was a raw English `.tr` key with no entry in either map,
// and it was also a FALSE STATEMENT -- there is no period selector anywhere in
// this app. Removing its call site (the chart now derives its window from the
// data it plots, with `page_views_between` / `page_views_no_period` translated
// in both maps) left the baseline entry stale, and `the baselines are not stale`
// failed until it was deleted. That is the ratchet doing the second half of its
// job: it refuses a baseline that has outlived its gap, not only a gap that
// grows.
//
// GetX's `.tr` returns the KEY ITSELF when a translation is missing, so an
// untranslated key shows the merchant a raw identifier like `stock_status`, or
// an untranslated English fragment like `Please fill all field`, in BOTH
// languages. It is not a crash and it is not a security problem, which is why
// this is a ratchet rather than a hard failure: filling a gap needs real Arabic
// and English copy, which is the owner's to approve, not something to invent in
// a security pass.
//
// THERE IS NO SUCH KEY TODAY, AND THIS PARAGRAPH SAID THERE WERE 44 UNTIL
// 2026-12-04 -- in the PRESENT TENSE, as a statement of current harm ("each of
// those 44 keys shows the merchant a raw identifier"). `knownUntranslatedKeys`
// was emptied on 2026-12-01 by supplying copy for fourteen real gaps and
// retiring one phantom, and `knownOneSidedKeys` was emptied on 2026-11-29. Both
// sets ARE asserted, in both directions, by the tests below -- so the figure to
// read is the set, not this prose.
//
// WHY THIS SENTENCE OUTLIVED THE FIX, which is the lesson rather than the
// number. The warning above the table does its job for the TABLE: it says those
// five numbers are a dated snapshot and must not be quoted. This sentence was
// not in the table. It was ordinary prose stating a consequence, phrased in the
// present tense, and no reader scanning for "a figure" would have flagged it --
// the very next commit to empty the baseline left it behind, and it then said a
// merchant was seeing 44 raw identifiers when the answer was none. A dated
// snapshot is safe because it is dated; an undated consequence drawn from one is
// not. (It had already been corrected once, from 47, which is recorded here
// because being corrected once is no protection against going stale again.)
//
// HOW THE RATCHET WORKS. The baselines below are the gap as it stood. These
// tests fail if the gap GROWS -- a newly added `.tr` key with no translation,
// or a key added to one map and not the other. They do not fail on the
// existing gap. As copy is supplied, delete entries from the baselines; the
// tests then hold the smaller gap. Do not add to these lists to make a test
// pass.
//
// ALSO MEASURED, and reported rather than changed:
//   * `flutter_localizations` is declared in pubspec.yaml but GetMaterialApp
//     (lib/store_go.dart) sets neither `localizationsDelegates` nor
//     `supportedLocales`, so the Material/Cupertino/Widgets delegates are
//     never installed. Framework-supplied strings stay English and
//     `Directionality` resolves LTR from DefaultWidgetsLocalizations.
//   * RTL is handled ad hoc instead: four screens wrap themselves in
//     `Directionality` and six places force `TextDirection.ltr`.
//   Wiring the delegates in would mirror every screen in Arabic at once. That
//   is a visual change across the whole app, so it belongs to a UI pass with
//   the owner, not here.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/source_tree.dart';
import '../support/strips_comments.dart';

/// Keys used via `.tr` that are defined in NEITHER en.dart nor ar.dart.
/// This list may only ever shrink.
const Set<String> knownUntranslatedKeys = <String>{
  // EMPTY, 2026-12-01, and emptied by supplying copy rather than by relaxing anything.
  //
  // It held FIFTEEN entries. Fourteen were real gaps -- `Charges Type`, `Return Order Duration`,
  // `Enter Return Order Duration`, `Enter Description`, `Add attachment...`,
  // `Please fill all field`, `Last 7 days`, `No data`, `Other`,
  // `No_payment_methods_available`, `not trending`, `pricing`, `product_settings`,
  // `shipping_and_tax` -- every one a label a merchant reads, on the shipping sheet, the
  // statistics screen, the payment settings and the product editor. All fourteen are now in
  // both maps.
  //
  // The fifteenth, `Discount`, was never a gap at all: it is a PHANTOM of this file's own scan,
  // which read comments. Its only remaining `.tr` is inside a note explaining that the call was
  // removed. Stripping comments in `_usedKeys` retires it.
  //
  // AN EMPTY SET IS NOT A PLACE TO PARK THE NEXT ONE. A key with no copy renders as the raw
  // identifier to the merchant, in both languages; supply the copy, or -- if the string needs
  // NEW WORDING rather than a rendering of wording that already exists -- escalate it, because
  // real copy is the owner's to approve and not something to invent.
};

/// Keys defined in one translation map but not the other.
/// This list may only ever shrink.
///
/// 2026-11-29: EMPTY, and it is the first execution evidence on this tree that
/// emptied it. Both entries were dead: neither `add_delivery_men` nor
/// `price_label` had a single `.tr` call site anywhere in `lib/` or `test/`, so
/// neither could reach a merchant in either language.
///
/// They were removed from `ar.dart` rather than supplied in `en.dart`, because
/// supplying them was the worse of the two fixes. The comment above is explicit
/// that real copy "is the owner's to approve, not something to invent", and
/// `add_delivery_men` was not a missing translation at all -- it was a TYPO. The
/// two maps are positionally parallel, and that key sat in `ar.dart` at exactly
/// the slot `en.dart` fills with `"add_delivery_man": "Add Delivery Man"`,
/// between `no_delivery_man_name` and `edit_delivery_man`. The correctly
/// spelled `add_delivery_man` is present in BOTH maps already (ar.dart:706),
/// so writing an English value for the plural would have enshrined the typo in
/// both languages permanently instead of closing the gap. `price_label`
/// ("السعر:") was an unused colon variant of `price` and `price_col`, both of
/// which are already in both maps.
///
/// NOT INTRODUCED BY THE SUPPORT-002 MERGE. Measured on all three sides: both
/// keys were in `ar` and absent from `en` at the merge base cbf6283 and at both
/// parents, so the union merge neither created nor widened this gap.
///
/// Now that the set is empty, ANY one-sided key fails `no NEW key is defined in
/// only one language`. Do not add entries here to make that test pass -- that
/// is what the test's own reason string tells you not to do.
const Set<String> knownOneSidedKeys = <String>{};

Set<String> _declaredKeys(String path) {
  final source = File('${packageRoot().path}/$path').readAsStringSync();

  return RegExp(r'''^\s*['"]([^'"]+)['"]\s*:''', multiLine: true)
      .allMatches(source)
      .map((m) => m.group(1)!)
      .toSet();
}

Set<String> _usedKeys() {
  // Literal `.tr` call sites only. A key built at runtime cannot be checked
  // statically, and there is no point pretending otherwise.
  //
  // COMMENTS ARE STRIPPED FIRST, and that is a repair rather than a nicety.
  // This scan used to read the raw file, so a `.tr` call MENTIONED IN A COMMENT
  // counted as a live call site -- and one was: `'Discount'.tr` survives only
  // inside a note in `tax_screen.dart` explaining that the call was REMOVED.
  // That phantom kept `Discount` in `knownUntranslatedKeys` as a gap nobody
  // could close, because supplying copy would have made the entry stale while
  // deleting the entry would have made the key "missing". CLAUDE.md records
  // eight censuses satisfied or broken by prose about the thing they measure;
  // this was the ninth. `sourceWithoutComments` is shared with
  // `every_tr_key_resolves_test.dart` so the two scans cannot disagree about
  // what counts as code.
  final pattern = RegExp(r'''['"]([a-zA-Z0-9_. ]+)['"]\s*\.tr\b''');
  final used = <String>{};

  for (final file in libDartFiles()) {
    for (final m in pattern.allMatches(sourceWithoutComments(file.readAsStringSync()))) {
      used.add(m.group(1)!);
    }
  }

  return used;
}

void main() {
  late Set<String> en;
  late Set<String> ar;

  setUpAll(() {
    en = _declaredKeys('lib/translations/en.dart');
    ar = _declaredKeys('lib/translations/ar.dart');
  });

  group('translation completeness', () {
    test('both maps parse and are substantial', () {
      // Guards against a regex that silently matches nothing, which would make
      // every assertion below vacuously true.
      expect(en.length, greaterThan(500));
      expect(ar.length, greaterThan(500));
    });

    test('no NEW key is defined in only one language', () {
      final oneSided = en.difference(ar).union(ar.difference(en));
      final unexpected = oneSided.difference(knownOneSidedKeys).toList()..sort();

      expect(
        unexpected,
        isEmpty,
        reason:
            'These keys exist in one translation map but not the other. Add '
            'them to both (do NOT add them to knownOneSidedKeys):\n'
            '${unexpected.join('\n')}',
      );
    });

    test('no NEW .tr key is left without a translation', () {
      final used = _usedKeys();

      final missing = used
          .where((k) => !en.contains(k) || !ar.contains(k))
          .toSet()
          .difference(knownUntranslatedKeys)
          .toList()
        ..sort();

      expect(
        missing,
        isEmpty,
        reason:
            'These keys are used via .tr but are not defined in en.dart '
            'and/or ar.dart, so GetX will render the raw key to the merchant. '
            'Add the copy to both maps (do NOT add them to '
            'knownUntranslatedKeys):\n${missing.join('\n')}',
      );
    });

    test('the baselines are not stale', () {
      // When copy is supplied, the baseline entry must be deleted too --
      // otherwise the ratchet stops ratcheting.
      final used = _usedKeys();

      final fixed = knownUntranslatedKeys
          .where((k) => en.contains(k) && ar.contains(k))
          .toList()
        ..sort();

      expect(
        fixed,
        isEmpty,
        reason:
            'These keys now have translations and must be removed from '
            'knownUntranslatedKeys so the ratchet keeps its grip:\n'
            '${fixed.join('\n')}',
      );

      final noLongerUsed = knownUntranslatedKeys
          .where((k) => !used.contains(k))
          .toList()
        ..sort();

      expect(
        noLongerUsed,
        isEmpty,
        reason:
            'These keys are no longer used via .tr and must be removed from '
            'knownUntranslatedKeys:\n${noLongerUsed.join('\n')}',
      );
    });

    test('the error messages the network layer needs exist in both maps', () {
      // These are not cosmetic: without them a throttled or logged-out
      // merchant is shown a raw identifier instead of an explanation.
      for (final key in <String>[
        'too_many_requests',
        'too_many_requests_retry_after',
        'session_expired',
        'invalid_server_response',
        'connection_failed',
        'request_timeout',
        'no_internet_connection',
        'server_internal_error',
        'resource_not_found',
        'unexpected_error',
      ]) {
        expect(en, contains(key), reason: '$key missing from en.dart');
        expect(ar, contains(key), reason: '$key missing from ar.dart');
      }
    });
  });
}
