// `P04-RET-02` -- THE CLIENT'S COPY OF THE RETURN-WINDOW VOCABULARY, MEASURED AGAINST THE SERVER'S.
// =================================================================================================
//
// Owner Decision 10, 2026-12-05: *"Authorize a configurable return window. The proposed initial
// default is 14 calendar days from confirmed delivery, not from order creation ... Expose the policy
// consistently through the storefront, merchant interface and Flutter where applicable."*
//
// WHAT THE CLIENT IS ALLOWED TO DECIDE, AND IT IS LESS THAN `FulfilmentStage` DECIDES. That class
// derives which BUTTONS to draw, because the payload cannot carry a `targets` list. This one derives
// NOTHING about the entitlement: the server sends the state, the window, the closing date and the
// days remaining, and `ReturnWindow` chooses WHICH SENTENCE SAYS SO. It never counts a day.
//
// THAT RESTRAINT IS THE POINT, AND IT IS MEASURED SERVER-SIDE. The anchor is `orders.delivery_date`,
// a `date` column whose four writers all assign a Carbon carrying a time -- MySQL truncates it,
// SQLite keeps it -- so repo A verifies the arithmetic against a real MariaDB in
// `verify-return-window-boundary-on-mysql.php` (41 checks, 0 failed). A second count on a phone,
// against a clock the merchant can set, would be a third answer nobody verified. So the assertions
// below are about the VOCABULARY and the SENTENCES, which is all this class owns.
//
// THE FIVE STATE LITERALS ARE TRANSCRIBED FROM `App\Services\ReturnWindowPolicy`:
//
//     STATE_NOT_RECORDED             = 'policy_not_recorded'
//     STATE_NOT_DELIVERED            = 'not_delivered'
//     STATE_DELIVERY_DATE_NOT_RECORDED = 'delivery_date_not_recorded'
//     STATE_OPEN                     = 'open'
//     STATE_CLOSED                   = 'closed'
//
// and `forOrder()` answers exactly one of them for every order, so a sixth value is a value this
// product did not write.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/return_window.dart';
import 'package:store_go_app/translations/translation_service.dart';

const _ar = Locale('ar', 'AE');
const _en = Locale('en', 'US');

void main() {
  group('the vocabulary is the server\'s', () {
    test('the five state keys are the server\'s literals', () {
      // Byte-for-byte against `ReturnWindowPolicy`'s constants. These arrive on the wire as
      // `return_window_state` and the client compares them strictly.
      expect(ReturnWindow.notRecorded, 'policy_not_recorded');
      expect(ReturnWindow.notDelivered, 'not_delivered');
      expect(ReturnWindow.dateNotRecorded, 'delivery_date_not_recorded');
      expect(ReturnWindow.open, 'open');
      expect(ReturnWindow.closed, 'closed');
      expect(ReturnWindow.states, <String>[
        'policy_not_recorded',
        'not_delivered',
        'delivery_date_not_recorded',
        'open',
        'closed',
      ]);
    });

    test('an unrecognised value reads as the SILENT state, not as a window', () {
      // The fallback direction matters and is the opposite of `FulfilmentStage.stageOf`'s. There,
      // an unknown value reads as `''` so no control is offered. Here it reads as
      // `policy_not_recorded`, which draws NOTHING -- because every other state makes a claim
      // about a customer's entitlement, and this client would have no basis for making one.
      for (final junk in <Object?>[
        null,
        '',
        '   ',
        'Open',
        'OPEN',
        'expired',
        14,
        true,
        <String>['open'],
      ]) {
        expect(
          ReturnWindow.stateOf(junk),
          ReturnWindow.notRecorded,
          reason:
              '$junk must fall to the silent state rather than be coerced to a window',
        );
      }

      // Surrounding whitespace is trimmed, like the server's own `trim()` on the reason.
      expect(ReturnWindow.stateOf(' open '), ReturnWindow.open);
      expect(ReturnWindow.stateOf('closed'), ReturnWindow.closed);
    });

    test('only the recorded states are shown, and only `closed` is enforced', () {
      // THESE TWO PREDICATES ARE DIFFERENT QUESTIONS and conflating them is the defect this test
      // exists to refuse: THREE of the five states are NOT OPEN and NOT ENFORCED. Reading "not
      // open" as "refused" would have a merchant turn away a return the platform accepts.
      expect(ReturnWindow.isWorthShowing(ReturnWindow.notRecorded), isFalse);

      for (final state in <String>[
        ReturnWindow.notDelivered,
        ReturnWindow.dateNotRecorded,
        ReturnWindow.open,
        ReturnWindow.closed,
      ]) {
        expect(
          ReturnWindow.isWorthShowing(state),
          isTrue,
          reason: '$state must be stated',
        );
      }

      for (final state in ReturnWindow.states) {
        expect(
          ReturnWindow.isEnforced(state),
          state == ReturnWindow.closed,
          reason:
              '$state is ${ReturnWindow.isEnforced(state) ? '' : 'not '}reported as enforced',
        );
      }
    });
  });

  group('the copy is translated client-side from the KEY', () {
    setUp(() {
      Get.clearTranslations();
      Get.addTranslations(TranslationService().keys);
    });

    tearDown(() => Get.updateLocale(_en));

    test('every state resolves to real copy in both languages, and they differ', () {
      // GetX answers with the KEY when a lookup misses, so a sentence containing `_` is a missing
      // entry rendered to the merchant -- the defect `cost_price` produced in both languages at
      // once (see `translation_keys_test.dart`'s own note).
      for (final state in ReturnWindow.states) {
        Get.updateLocale(_en);
        final english = ReturnWindow.sentenceFor(
          state,
          daysLeft: 4,
          closesOn: '2026-03-24',
        );

        Get.updateLocale(_ar);
        final arabic = ReturnWindow.sentenceFor(
          state,
          daysLeft: 4,
          closesOn: '2026-03-24',
        );

        expect(
          english,
          isNot(contains('return_window')),
          reason: 'en.dart has no copy for the sentence of "$state"',
        );
        expect(
          arabic,
          isNot(contains('return_window')),
          reason: 'ar.dart has no copy for the sentence of "$state"',
        );
        expect(
          arabic,
          isNot(english),
          reason:
              '"$state" reads identically in both languages, so one map is falling back',
        );
      }
    });

    test('the statutory note is real copy in both languages', () {
      // *"Do not use the setting to remove mandatory rights relating to defective, incorrect or
      // otherwise protected goods."* The note is the only thing on the merchant's screen that says
      // a closed window still takes those back, so a missing entry here is a silent loss of the
      // ruling's carve-out rather than a cosmetic gap.
      Get.updateLocale(_en);
      final english = ReturnWindow.statutoryNote;

      Get.updateLocale(_ar);
      final arabic = ReturnWindow.statutoryNote;

      expect(english, isNot('return_window_statutory_note'));
      expect(arabic, isNot('return_window_statutory_note'));
      expect(arabic, isNot(english));
    });

    test('an open window states the figure it was given and never invents one', () {
      Get.updateLocale(_en);

      // The server's own boundary, verified on MariaDB: the closing day is INSIDE the window, so
      // `days_left == 0` means TODAY IS THE LAST DAY and must not read as "0 days left".
      final lastDay = ReturnWindow.sentenceFor(ReturnWindow.open, daysLeft: 0);
      final fourLeft = ReturnWindow.sentenceFor(ReturnWindow.open, daysLeft: 4);

      expect(lastDay, isNot(contains('0')));
      expect(fourLeft, contains('4'));
      expect(lastDay, isNot(fourLeft));

      // A NEGATIVE COUNT IS THE SAME SENTENCE AS ZERO, not a negative number printed at a
      // merchant: the server bounds it, and this is the line of defence past that.
      expect(
        ReturnWindow.sentenceFor(ReturnWindow.open, daysLeft: -3),
        lastDay,
      );

      // AND A MISSING COUNT FALLS BACK RATHER THAN PRINTING "null days".
      final unknown = ReturnWindow.sentenceFor(ReturnWindow.open);
      expect(unknown, isNot(contains('null')));
      expect(unknown, isNot(contains('@')));
      expect(unknown, isNot(fourLeft));
    });

    test('a closed window states its date, and says so without one', () {
      Get.updateLocale(_en);

      final dated = ReturnWindow.sentenceFor(
        ReturnWindow.closed,
        closesOn: '2026-03-24',
      );
      expect(dated, contains('2026-03-24'));

      for (final missing in <String?>[null, '', '   ']) {
        final undated = ReturnWindow.sentenceFor(
          ReturnWindow.closed,
          closesOn: missing,
        );

        expect(
          undated,
          isNot(contains('@')),
          reason: 'an unfilled placeholder reached the merchant',
        );
        expect(undated, isNot(contains('null')));
        expect(undated, isNot(dated));
      }
    });

    test('no sentence leaves an unfilled placeholder in either language', () {
      // `trParams` substitutes `@count` and `@date`. A key whose ARABIC copy spells the
      // placeholder differently would render the raw `@name` to the merchant, and the English
      // golden captures would never show it.
      for (final locale in <Locale>[_en, _ar]) {
        Get.updateLocale(locale);

        for (final state in ReturnWindow.states) {
          for (final days in <int?>[null, 0, 4]) {
            for (final date in <String?>[null, '2026-03-24']) {
              final sentence = ReturnWindow.sentenceFor(
                state,
                daysLeft: days,
                closesOn: date,
              );

              expect(
                sentence,
                isNot(contains('@')),
                reason:
                    'state "$state" in $locale with days=$days date=$date left a '
                    'placeholder: "$sentence"',
              );
            }
          }
        }
      }
    });
  });
}
