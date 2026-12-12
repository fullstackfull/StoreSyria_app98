import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/translations/translation_service.dart';

/// P05-08 — THE CUSTOMER MONEY FIGURES MUST BE CALLED WHAT THE WEB PANEL CALLS THEM.
/// =================================================================================================
///
/// THE SAME DECISION THAT GOVERNS THE WALLET VOCABULARY GOVERNS THIS ONE, and the companion file
/// `wallet_type_terminology_matches_web_test.dart` is the precedent: `J12`'s ruling is *"unify
/// wording on the approved web terminology"*, so the web is the reference and this client follows
/// it. A merchant runs the business from both surfaces and must not have to learn two names for one
/// number.
///
/// WHAT DIVERGED HERE, AND IT WAS NOT A SHADE OF MEANING — IT WAS A DANGLING CROSS-REFERENCE. The
/// `P05-08` web slice repointed the customer surfaces by SENTENCE rather than by value: the string
/// the server prints under the order-value figure now NAMES the figure that does answer *what is
/// this customer worth*, by the label the panel prints for it. In English that sentence reads
/// *"A customer's lifetime value is the **Payments collected** figure, which reads the financial
/// record; this one does not"*, and in Arabic *"القيمة الدائمة للزبون هي رقم **المدفوعات
/// المُحصَّلة**"*. This app printed that sentence verbatim — it is a server string — while labelling
/// the very figure it points at `lifetime_value`: *"Lifetime value"* / *"القيمة الدائمة"*. So the
/// screen told the merchant to go and read a figure whose name was nowhere on it, in both
/// languages. The label is what moved; no figure, key or value did.
///
/// WHY THE **TIMELINE** SPELLING AND NOT THE GRID'S. The web says this twice, and the two are not
/// byte-identical: `customer/timeline.blade.php` prints `Payments collected` / `Net retained after
/// refunds`, and `CustomerDataTable`'s column headers abbreviate to `Payments Collected` /
/// `Net Retained` (and in Arabic `المدفوعات المحصّلة` / `الصافي المحتفظ به`, with lighter
/// diacritics). The timeline is the surface this screen is the analogue of — one customer, with
/// the period and the server's hint under each figure — and, decisively, the timeline spelling is
/// the one the SERVER'S OWN cross-referencing sentence contains, because
/// `CustomerMoneyTiles::spendHint()` interpolates `__('Payments collected')`. Following the grid
/// instead would leave the cross-reference dangling in a subtler way. [kWebCrossReference] asserts
/// that directly rather than leaving it as a claim.
///
/// WHY THIS TABLE IS COPIED RATHER THAN READ. The two repositories are separate and this one cannot
/// see `syriastore98:resources/lang/ar.json`, so the approved wording is COPIED — with the same two
/// safeguards the wallet file names: it is keyed on the web's own ENGLISH key, which is what a
/// reader greps for and does not rot on the next insertion; and if the web re-words one of these,
/// this app is already wrong in production and a red test here is the correct outcome.
///
/// SOURCE: `syriastore98:resources/lang/{en,ar}.json` and
/// `syriastore98:resources/views/customer/timeline.blade.php`, read by key on 2026-12-03.
const Map<String, WebFigureLabel> kApprovedWebMoneyLabels = <String, WebFigureLabel>{
  // app key                        web English key (and the app's English)   web approved Arabic
  'payments_collected': WebFigureLabel(
    'Payments collected',
    'المدفوعات المُحصَّلة',
  ),
  'net_retained_after_refunds': WebFigureLabel(
    'Net retained after refunds',
    'الصافي المحتفظ به بعد المبالغ المعادة',
  ),
  // Already agreed when the app first grew it, and pinned so a later edit cannot drift it.
  'order_value': WebFigureLabel(
    'Order Value',
    'قيمة الطلبات',
  ),
  // The panel's own heading over the two ledger figures. It is in the table because it is the
  // panel's answer to "where do these two numbers come from", and because the owner instruction
  // quoted in `timeline.blade.php` is that the ledger pair and the order-value figure must never be
  // blurred into one another — the heading is how the web keeps them apart.
  'from_the_financial_record': WebFigureLabel(
    'From the financial record',
    'من السجل المالي',
  ),
};

/// The exact sentence the SERVER prints under the order-value figure, in both languages, with
/// `:figure` already substituted as the server substitutes it. Copied from
/// `syriastore98:resources/lang/{en,ar}.json` on 2026-12-03.
///
/// This is the negative space the labels have to fit: each value below must CONTAIN this app's
/// label for the collected figure. Nothing in the app composes these sentences — they arrive per
/// customer in the response — so this constant exists only to prove the names agree.
/// EACH VALUE IS ONE LITERAL ON ONE LINE, deliberately: an adjacent-string concatenation across a
/// line break is one dropped space away from a sentence that no longer contains the label, which
/// would make the containment assertions below fail for a reason that has nothing to do with the
/// app.
const Map<String, String> kWebCrossReference = <String, String>{
  'en': "A customer's lifetime value is the Payments collected figure, which reads the financial record; this one does not.",
  'ar': 'القيمة الدائمة للزبون هي رقم المدفوعات المُحصَّلة، وهو الذي يقرأ السجل المالي؛ أما هذا الرقم فلا يقرأه.',
};

/// THE LABEL THIS APP USED AND THE PANEL NEVER DID, kept as the negative control. Without it this
/// file passes identically whether or not the relabelling ever happened.
///
/// `lifetime_value` was this client's own name for the collected figure. *Lifetime value* is a
/// perfectly good description of what the figure MEANS — `PHASE-05-METRIC-DEFINITIONS.md` §15.3
/// says so, and the server's own `payments_collected_note` says so on screen, in both languages —
/// but it is not what either surface LABELS it, and a second label is a second vocabulary.
///
/// ASSERTED AS EQUALITY, NOT AS `contains`, AND THE DIFFERENCE MATTERS. The phrase القيمة الدائمة
/// legitimately appears inside the server's sentences, which is the whole point of
/// [kWebCrossReference]. What must not exist is a LABEL in this app's own maps that is a second
/// name for the figure.
const Map<String, String> kSupersededLabel = <String, String>{
  'en': 'Lifetime value',
  'ar': 'القيمة الدائمة',
};

const String kSupersededLabelKey = 'lifetime_value';

/// One figure's approved wording on the web panel, in both languages. Public because the table
/// above is public and the analyzer is right that a private type in a public API is a trap.
class WebFigureLabel {
  const WebFigureLabel(this.english, this.arabic);

  final String english;
  final String arabic;
}

void main() {
  Map<String, String> arabic() => TranslationService().keys['ar']!;
  Map<String, String> english() => TranslationService().keys['en']!;

  group('P05-08 — the customer money labels follow the approved web terminology', () {
    test('PREMISE: every key this file rules on exists in BOTH maps', () {
      final Map<String, String> ar = arabic();
      final Map<String, String> en = english();
      final List<String> missing = <String>[
        for (final String k in kApprovedWebMoneyLabels.keys) ...<String>[
          if (!ar.containsKey(k)) 'ar:$k',
          if (!en.containsKey(k)) 'en:$k',
        ],
      ];

      expect(missing, isEmpty,
          reason: 'GetX `.tr` renders the KEY when copy is absent, so a missing key would print a '
              'raw snake_case identifier to the merchant AND make every comparison below '
              'vacuous: ${missing.join(', ')}');
    });

    test('each label reads exactly what the web panel reads, in Arabic', () {
      final Map<String, String> ar = arabic();
      final List<String> wrong = <String>[];

      kApprovedWebMoneyLabels.forEach((String key, WebFigureLabel web) {
        if (ar[key] != web.arabic) {
          wrong.add('$key: app says "${ar[key]}", the web says "${web.arabic}"');
        }
      });

      expect(
        wrong,
        isEmpty,
        reason: 'the ruling is "unify wording on the approved web terminology", so these are '
            'drift from the reference rather than a free choice. If the WEB changed, change the '
            'table at the top of this file and say so; if the app changed, change it back.\n'
            '${wrong.join('\n')}',
      );
    });

    test('each label reads exactly what the web panel reads, in English', () {
      final Map<String, String> en = english();
      final List<String> wrong = <String>[];

      kApprovedWebMoneyLabels.forEach((String key, WebFigureLabel web) {
        if (en[key] != web.english) {
          wrong.add('$key: app says "${en[key]}", the web says "${web.english}"');
        }
      });

      expect(wrong, isEmpty,
          reason: 'unlike the wallet unification, which was Arabic-only, the English here moved '
              'too: this app called the collected figure "Lifetime value" where both web '
              'surfaces call it "Payments collected".\n${wrong.join('\n')}');
    });

    /// THE CROSS-REFERENCE, WHICH IS THE DEFECT THIS SLICE ACTUALLY CLOSES. The server's sentence
    /// names the figure by the panel's label; if this app labels the same figure anything else,
    /// that sentence points at a name the merchant cannot find on the screen printing it.
    test("the server's own sentence names this app's label for the collected figure", () {
      final Map<String, Map<String, String>> maps = <String, Map<String, String>>{
        'en': english(),
        'ar': arabic(),
      };

      maps.forEach((String locale, Map<String, String> map) {
        final String label = map['payments_collected']!;

        expect(
          kWebCrossReference[locale],
          contains(label),
          reason: 'in $locale the server prints "${kWebCrossReference[locale]}" under the '
              'order-value figure, and this app labels the figure it names "$label". The '
              'merchant is being sent to read a figure whose name is nowhere on the screen.',
        );
      });
    });

    test('the superseded label is gone from both maps', () {
      final Map<String, Map<String, String>> maps = <String, Map<String, String>>{
        'en': english(),
        'ar': arabic(),
      };

      maps.forEach((String locale, Map<String, String> map) {
        expect(map.containsKey(kSupersededLabelKey), isFalse,
            reason: '$locale still defines `$kSupersededLabelKey`. The key is unused once the '
                'figure carries the panel\'s name, and an unused label is exactly what drifts '
                'back onto a screen.');

        final List<String> remaining = map.entries
            .where((MapEntry<String, String> e) => e.value == kSupersededLabel[locale])
            .map((MapEntry<String, String> e) => '${e.key}: "${e.value}"')
            .toList();

        expect(remaining, isEmpty,
            reason: 'in $locale a label still reads "${kSupersededLabel[locale]}", which is a '
                'second name for the collected figure. The MEANING is right and the server says '
                'it in a sentence; the LABEL belongs to the panel.\n${remaining.join('\n')}');
      });
    });

    /// The two figures are DIFFERENT METRICS — the owner instruction quoted in the web view is
    /// "never silently label either one as the other" — so the two labels must not be each other.
    test('collected and retained are not labelled the same thing', () {
      for (final Map<String, String> map in <Map<String, String>>[english(), arabic()]) {
        expect(map['payments_collected'], isNot(map['net_retained_after_refunds']),
            reason: 'historical collected payments include amounts collected before a later '
                'cancellation or refund; net retained excludes the completed reversals. One '
                'label for both would blur exactly what the owner instruction forbids blurring.');
      }
    });
  });
}
