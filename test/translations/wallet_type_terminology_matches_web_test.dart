import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/translations/translation_service.dart';

/// THE APP AND THE WEB PANEL MUST SAY THE SAME THING IN ARABIC — owner decision `J12`.
/// =================================================================================================
///
/// THE RULING, verbatim: *"Unify wording on the approved web terminology."* So the web is the
/// reference and this client follows it; the direction is the whole decision, because the two sets
/// were each internally consistent and disagreed with each other, and unifying the other way would
/// have re-worded nine values instead of six.
///
/// WHAT DIVERGED, AND WHY IT IS NOT A TYPO. `store_wallet_transactions.type` carries nine values.
/// The web panel's `resources/lang/ar.json` spells them as **completed actions** — تم إلغاء الطلب,
/// تم استرداد الطلب — which is the right register for a transaction LOG, where every row is a thing
/// that already happened. This app's `ar.dart` glossed the same nine as **verbal nouns** — إلغاء
/// طلب, استرجاع طلب — and used **استرجاع** for refund where the web uses **استرداد** throughout
/// (`"Refund": "استرداد"`, `"Refund Request": "طلب استرداد"`). A merchant who runs the business from
/// both surfaces read two vocabularies for one ledger. Only `withdrawal_request` agreed exactly.
///
/// WHY THIS TABLE IS WRITTEN OUT HERE RATHER THAN READ FROM THE WEB REPOSITORY. The two live in
/// separate repositories and this one cannot see that file, so the approved wording is COPIED, and
/// copying a figure is this project's most reliable way of growing a stale one. Two things make it
/// safe: it is keyed on the web's own ENGLISH key (`"Order Refunded"`), which is what a reader
/// greps for, not a line number that rots on the next insertion; and if the web re-words one of
/// these, the app is already wrong in production and a red test here is the correct outcome rather
/// than noise. A census that reads the real file is the better instrument and needs a cross-repo
/// harness this lane does not have — recorded, not pretended.
///
/// SOURCE: `syriastore98:resources/lang/ar.json`, read by key on 2026-12-02.
const Map<String, String> kApprovedWebArabic = <String, String>{
  // key in this app          // the web's key          // the web's approved Arabic
  'order_paid': 'تم دفع الطلب', //            "Order Paid"
  'order_payment_reversed': 'تم عكس دفعة الطلب', //  "Order Payment Reversed"
  'order_cancelled': 'تم إلغاء الطلب', //     "Order Cancelled"
  'order_refunded': 'تم استرداد الطلب', //    "Order Refunded"
  'withdrawal_request': 'طلب سحب', //         "Withdrawal Request"  (already agreed)
  'withdrawal_refund': 'استرداد السحب', //    "Withdrawal Refund"
  'withdrawal_paid': 'تم دفع السحب', //       "Withdrawal Paid"
  // Not a transaction TYPE but the same vocabulary, and the divergence J12 names is exactly this
  // word: the web says استرداد, this app said استرجاع.
  'refund': 'استرداد', //                     "Refund"
  // These two already agreed and are pinned so a later edit cannot drift them apart.
  'sale': 'بيع', //                           "Sale"
  'adjustment': 'تسوية', //                   "Adjustment"
};

/// THE TWO THE WEB HAS NO ARABIC FOR, which is a different fact from "they agree" and must not be
/// reported as unification.
///
/// `"Manual Deposit"` and `"Manual Withdrawal"` are **absent from `ar.json` entirely** — measured,
/// not inferred: neither key is present and no Arabic string in that file glosses them. So there is
/// no approved web wording for this app to follow, and these two keep the app's own إيداع يدوي /
/// سحب يدوي rather than being given an invented "web" value. Pinned so that (a) a sweep cannot
/// quietly re-word them under J12's authority, which J12 does not grant, and (b) if the web ever
/// gains these two keys this file is where somebody will look.
const Map<String, String> kAppOwnWordingNoWebEquivalent = <String, String>{
  'manual_deposit': 'إيداع يدوي',
  'manual_withdrawal': 'سحب يدوي',
};

/// The word the app used before `J12`, kept as the negative control. Without it this file passes
/// identically whether or not the unification ever happened — and "استرجاع appears nowhere" is the
/// claim that actually says the sweep was complete.
const String kSupersededRefundWord = 'استرجاع';

void main() {
  Map<String, String> arabic() => TranslationService().keys['ar']!;
  Map<String, String> english() => TranslationService().keys['en']!;

  group('J12 — the wallet vocabulary follows the approved web terminology', () {
    test('PREMISE: every key this file rules on exists in the Arabic map', () {
      final Map<String, String> ar = arabic();
      final List<String> missing = <String>[
        ...kApprovedWebArabic.keys.where((String k) => !ar.containsKey(k)),
        ...kAppOwnWordingNoWebEquivalent.keys.where((String k) => !ar.containsKey(k)),
      ];
      expect(missing, isEmpty,
          reason: 'GetX `.tr` renders the KEY when copy is absent, so a missing key here would '
              'print a raw snake_case identifier to the merchant AND make every comparison below '
              'vacuous: ${missing.join(', ')}');
    });

    test('each type reads exactly what the web panel reads', () {
      final Map<String, String> ar = arabic();
      final List<String> wrong = <String>[];

      kApprovedWebArabic.forEach((String key, String approved) {
        if (ar[key] != approved) {
          wrong.add('$key: app says "${ar[key]}", the web says "$approved"');
        }
      });

      expect(
        wrong,
        isEmpty,
        reason: 'owner decision J12 is "unify wording on the approved web terminology", so these '
            'are drift from the reference rather than a free choice. If the WEB changed, change '
            'the table at the top of this file and say so; if the app changed, change it back.\n'
            '${wrong.join('\n')}',
      );
    });

    test('the superseded refund word is gone from the whole Arabic map', () {
      final List<String> remaining = arabic()
          .entries
          .where((MapEntry<String, String> e) => e.value.contains(kSupersededRefundWord))
          .map((MapEntry<String, String> e) => '${e.key}: "${e.value}"')
          .toList();

      expect(
        remaining,
        isEmpty,
        reason: 'the app glossed refund as "$kSupersededRefundWord" and the web uses "استرداد". '
            'J12 unifies on the web, so a surviving $kSupersededRefundWord means the sweep '
            'reached the three values somebody listed and not the map:\n${remaining.join('\n')}',
      );
    });

    test('the two with no web equivalent keep the app wording and are not invented', () {
      final Map<String, String> ar = arabic();
      kAppOwnWordingNoWebEquivalent.forEach((String key, String appOwn) {
        expect(
          ar[key],
          appOwn,
          reason: '$key was re-worded. The web panel has no Arabic for it at all, so there is no '
              'approved terminology to unify onto and J12 does not authorise choosing one. If the '
              'web has since gained this key, update the table at the top of this file with its '
              'value and move the entry.',
        );
      });
    });

    test('the ENGLISH screen is unchanged by the unification', () {
      // J12 is an ARABIC decision. The app's English for these nine already matches the web's own
      // keys byte for byte, which is why unifying Arabic needs no English change — asserted so a
      // later "tidy-up" of the English cannot ride along on this decision.
      const Map<String, String> englishUnchanged = <String, String>{
        'order_paid': 'Order Paid',
        'order_payment_reversed': 'Order Payment Reversed',
        'order_cancelled': 'Order Cancelled',
        'order_refunded': 'Order Refunded',
        'withdrawal_request': 'Withdrawal Request',
        'withdrawal_refund': 'Withdrawal Refund',
        'withdrawal_paid': 'Withdrawal Paid',
        'manual_deposit': 'Manual Deposit',
        'manual_withdrawal': 'Manual Withdrawal',
        'refund': 'Refund',
        'sale': 'Sale',
        'adjustment': 'Adjustment',
      };

      final Map<String, String> en = english();
      englishUnchanged.forEach((String key, String value) {
        expect(en[key], value,
            reason: 'J12 re-words the ARABIC. "$key" now reads "${en[key]}" in English, where '
                'both this app and the web panel use "$value".');
      });
    });
  });
}
