import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/translations/translation_service.dart';

/// `P03-D-03` — THE WALLET CARD NAMES THE FIGURE IT ACTUALLY SHOWS, AND NAMES IT AS THE WEB DOES.
/// =================================================================================================
///
/// Owner Decision 6 of 2026-12-05, verbatim: *"Preserve the distinction between available balance
/// and wallet balance. Do not merge different financial concepts merely to simplify translation."*
///
/// WHAT WAS WRONG HERE, MEASURED. `balance_card.dart` renders
/// `controller.availableBalance.value` — which is `WalletData.availableBalance`, which is the API's
/// `available_balance` field, nothing else — under the label `current_balance`: *"Current Balance"*
/// / *"الرصيد الحالي"*. So the one money figure the admin app puts on the merchant's wallet screen
/// was labelled with a **third** name, belonging to neither of the two concepts the web panel keeps
/// apart. It is the merge Decision 6 refuses, arrived at by vagueness rather than by translation:
/// a merchant who reads *"الرصيد المتاح غير كافٍ"* on the web and *"الرصيد الحالي"* in the app has
/// to guess that they are the same number, and a merchant told *"رصيد المحفظة غير كافٍ"* has to
/// guess that they are not.
///
/// THE KEY MOVED TOO, and on purpose. `current_balance` named the wrong concept, and a key is what
/// the next reader greps for. GetX renders the KEY when a value is absent, so a renamed key with a
/// missed call site prints `available_balance` to the merchant — which `every_tr_key_resolves_test`
/// catches, and which the last case below catches from the other end by asserting the old key is
/// gone from the source as well as from the maps.
///
/// WHY THE TABLE IS COPIED RATHER THAN READ, same as its two precedents
/// (`wallet_type_terminology_matches_web_test`, `customer_money_terminology_matches_web_test`): the
/// two repositories are separate and this one cannot see `syriastore98:resources/lang/ar.json`. It
/// is keyed on the web's own ENGLISH key, so a reader greps for it; and if the web re-words it,
/// this app is already wrong in production and a red test here is the correct outcome.
///
/// SOURCE: `syriastore98:resources/lang/{en,ar}.json`, keys `Available Balance` and
/// `Insufficient wallet balance.`, and `syriastore98:docs/development/phase-3/
/// ARABIC-COMMERCIAL-GLOSSARY.md` §1, read on 2026-12-05.
///
/// **THE ARABIC IS NOT NATIVE-REVIEWED.** `الرصيد المتاح` is the web's shipped value and this file
/// makes the app agree with it; whether it is the best Arabic is the question
/// `syriastore98:docs/development/phase-3/P03-D-03-ARABIC-NATIVE-REVIEW.md` asks, and that artefact
/// is UNSIGNED.
const Map<String, WebBalanceLabel> kApprovedBalanceLabels = <String, WebBalanceLabel>{
  'available_balance': WebBalanceLabel('Available Balance', 'الرصيد المتاح'),
};

/// The web's Arabic for the OTHER balance. Nothing in this app may use it for the figure above.
const String kWebWalletBalanceArabic = 'رصيد المحفظة';

/// The vague label this slice retired, in both languages.
const List<String> kRetiredBalanceLabels = <String>['Current Balance', 'الرصيد الحالي'];

class WebBalanceLabel {
  const WebBalanceLabel(this.english, this.arabic);

  final String english;
  final String arabic;
}

void main() {
  Map<String, String> arabic() => TranslationService().keys['ar']!;
  Map<String, String> english() => TranslationService().keys['en']!;

  group('P03-D-03 — the wallet card balance label follows the approved web terminology', () {
    test('PREMISE: every key this file rules on exists in BOTH maps', () {
      final Map<String, String> ar = arabic();
      final Map<String, String> en = english();
      final List<String> missing = <String>[
        for (final String k in kApprovedBalanceLabels.keys) ...<String>[
          if (!ar.containsKey(k)) 'ar:$k',
          if (!en.containsKey(k)) 'en:$k',
        ],
      ];

      expect(missing, isEmpty,
          reason: 'GetX `.tr` renders the KEY when copy is absent, so a missing key prints a raw '
              'snake_case identifier on the merchant\'s wallet card AND makes every comparison '
              'below vacuous: ${missing.join(', ')}');
    });

    test('the label reads exactly what the web panel reads, in both languages', () {
      final Map<String, String> ar = arabic();
      final Map<String, String> en = english();
      final List<String> wrong = <String>[];

      kApprovedBalanceLabels.forEach((String key, WebBalanceLabel web) {
        if (en[key] != web.english) {
          wrong.add('$key [en]: app says "${en[key]}", the web says "${web.english}"');
        }
        if (ar[key] != web.arabic) {
          wrong.add('$key [ar]: app says "${ar[key]}", the web says "${web.arabic}"');
        }
      });

      expect(wrong, isEmpty,
          reason: 'a merchant runs the business from both surfaces and must not have to learn two '
              'names for one number.\n${wrong.join('\n')}');
    });

    test('the available balance is NOT labelled with the wallet-balance wording', () {
      final Map<String, String> ar = arabic();

      expect(ar['available_balance'], isNot(contains(kWebWalletBalanceArabic)),
          reason: 'the card shows `available_balance` from the API and would now be calling it '
              'the WALLET balance. Those are two different pots of money on the web panel, which '
              'refuses one sentence for both; Decision 6 refuses the merge here too.');
    });

    test('the retired vague label is gone from both maps and from the source', () {
      final Map<String, String> ar = arabic();
      final Map<String, String> en = english();

      expect(ar.containsKey('current_balance'), isFalse,
          reason: 'the key that named a third concept is still in ar.dart.');
      expect(en.containsKey('current_balance'), isFalse,
          reason: 'the key that named a third concept is still in en.dart.');

      for (final String retired in kRetiredBalanceLabels) {
        expect(ar.values, isNot(contains(retired)), reason: 'ar.dart still carries "$retired".');
        expect(en.values, isNot(contains(retired)), reason: 'en.dart still carries "$retired".');
      }

      /*
       * READ FROM THE SOURCE, because a map assertion cannot see a stranded call site. GetX falls
       * back to the key, so `'current_balance'.tr` with the key deleted prints
       * `current_balance` on the card: a map-only check would be green while the merchant reads a
       * snake_case identifier where a money label belongs.
       */
      final File card = File('lib/view/new_widgets/balance_card.dart');
      expect(card.existsSync(), isTrue,
          reason: 'the wallet card has moved; this case cites a path and a stale citation is the '
              'defect this project keeps paying for.');

      final String source = card.readAsStringSync();

      expect(source, isNot(contains("'current_balance'")),
          reason: 'the card still asks for the retired key, which GetX will render verbatim.');
      expect(source, contains("'available_balance'"),
          reason: 'the card no longer asks for the approved key at all, so the two map cases above '
              'are ruling on a string nothing displays.');
    });
  });
}
