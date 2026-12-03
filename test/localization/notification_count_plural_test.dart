// P06-WS8-I18N — the notification count, the one counted label that bypassed the plural path.
// =================================================================================================
//
// `notification_screen.dart` built its own label:
//
//     '$count notification${count == 1 ? '' : 's'}'
//
// which is English pluralisation compiled into a bilingual app. The Arabic screen printed
// `5 notifications` — Latin script, English noun, English suffix rule — under an Arabic heading.
//
// WHY THIS IS A SECOND TEST AND NOT A ROW IN `item_count_plural_test.dart`: that file owns the
// `items_count` family and the CLDR boundary rules of `pluralCategory()`, which are shared and are
// NOT re-tested here. What is specific to this family is its own six Arabic forms — إشعار declines
// on its own and a correct `عنصر` proves nothing about it — and the source census below, which has
// no counterpart there because the five item-count screens never carried an inline suffix rule.
//
// THE GRAMMAR, for the same reason the sibling file states it: Arabic counted nouns take six forms
// and the DUAL is obligatory, so `2 إشعار` is wrong, not merely unidiomatic.
//
//     0          لا إشعارات
//     1          إشعار واحد      the numeral is not written
//     2          إشعاران         DUAL
//     3 – 10     3 إشعارات       جمع قلة
//     11 – 99    11 إشعارًا       تمييز منصوب: singular, accusative, with tanwīn
//     100 +      100 إشعار       singular again
//
// WHERE THE VOCABULARY CAME FROM — it was sourced, not invented. إشعار / إشعارات are the web
// panel's own terms in `resources/lang/ar.json`. The panel could not supply the other two forms:
// it pluralises simply (`:n إشعارات`) and has no dual and no accusative, so إشعاران and إشعارًا
// follow إشعار's regular declension, which is the same pattern عنصر takes in the sibling family.
//
// THE CENSUS AT THE BOTTOM HAD TO STRIP COMMENTS, AND MEASURING THAT IS THE POINT. A grep for the
// removed idiom across `lib/` returns TWO hits on the fixed tree, and both are prose about the
// defect: this patch's own explanatory comments in `ar.dart` and `plural.dart`. Read naively, the
// census reports the defect as still present in the very change that removes it. Measured against
// the pre-fix tree the real-code count is 1 (the screen) and after it is 0.
//
// WHAT THIS FILE DOES NOT DO: it does not pump `NotificationScreen`, which needs a controller and
// a network round trip. The render group drives the label through the real locale plumbing, and
// the source census is what ties that helper to the screen. Those are two halves of one claim and
// neither is presented as the whole of it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';
import 'package:store_go_app/utils/plural.dart';

import '../support/golden_harness.dart';
import '../support/source_tree.dart';

/// Every category a key family must supply for Arabic.
const _categories = <String>['zero', 'one', 'two', 'few', 'many', 'other'];

/// The English pluralisation-by-ternary idiom this change removed.
///
/// A narrow pattern on purpose: it is the exact shape the defect had, and it reads as code rather
/// than as a dangerous-spellings list, so it cannot quietly match something innocent.
const _englishSuffixTernary = "== 1 ? '' : 's'";

void main() {
  group('the notifications_count key family', () {
    test('both maps carry all six CLDR categories', () {
      for (final c in _categories) {
        expect(ar, contains('notifications_count_$c'),
            reason: 'ar.dart is missing notifications_count_$c, so Arabic falls back to '
                '`_other` and loses that form');
        expect(en, contains('notifications_count_$c'),
            reason: 'en.dart is missing notifications_count_$c; translation_keys_test.dart '
                'fails any key defined on one side only');
      }
    });

    test('the six Arabic forms are six different strings', () {
      // The failure this catches is a copy-paste that leaves the dual or the accusative equal to
      // the plural — which is exactly the grammatical error being fixed, reintroduced quietly.
      final forms = <String>{
        for (final c in _categories) ar['notifications_count_$c']!,
      };

      expect(forms, hasLength(6),
          reason: 'two or more Arabic plural forms are identical, so the dual or the 11–99 '
              'accusative has been lost: '
              '${_categories.map((c) => ar['notifications_count_$c']).toList()}');
    });

    test('the dual, the singular and the zero do not carry the numeral, and the rest do', () {
      expect(ar['notifications_count_one'], isNot(contains('{0}')));
      expect(ar['notifications_count_two'], isNot(contains('{0}')));
      expect(ar['notifications_count_zero'], isNot(contains('{0}')));

      for (final c in <String>['few', 'many', 'other']) {
        expect(ar['notifications_count_$c'], contains('{0}'),
            reason: 'the Arabic `$c` form drops the number entirely');
      }
    });

    test('the four English forms English never selects are still English', () {
      for (final c in <String>['zero', 'two', 'few', 'many']) {
        expect(en['notifications_count_$c'], '{0} notifications',
            reason: 'en notifications_count_$c is unreachable through pluralCategory("en", n) '
                'and must simply be the English plural');
      }
      expect(en['notifications_count_one'], '{0} notification');
      expect(en['notifications_count_other'], '{0} notifications');
    });

    test('the family is suffixed exactly like the items_count family it sits beside', () {
      // Not decoration: `trPluralCount` resolves `<base>_<category.name>`, so a family that
      // spells its suffixes differently resolves nothing and silently prints the bare number.
      final notification = ar.keys.where((k) => k.startsWith('notifications_count_')).toSet();
      final items = ar.keys.where((k) => k.startsWith('items_count_')).toSet();

      expect(
        notification.map((k) => k.replaceFirst('notifications_count_', '')).toSet(),
        equals(items.map((k) => k.replaceFirst('items_count_', '')).toSet()),
      );
    });
  });

  group('what a merchant actually reads, through the real locale plumbing', () {
    setUpAll(loadAppFonts);
    setUp(resetThemeColours);
    tearDown(resetThemeColours);

    /// Renders the label inside the app's own `GetMaterialApp`, which is what makes this more
    /// than a map lookup: `goldenHost` sets `TranslationService` and the real locale objects, so
    /// `.tr` resolves here exactly as it does at runtime. A direct call outside a pumped app
    /// reads whatever locale happens to be left over, and would pass against the wrong map.
    Future<String> render(WidgetTester tester, int count, {required bool arabic}) async {
      pinGoldenSurface(tester);

      await tester.pumpWidget(goldenHost(
        dark: false,
        direction: arabic ? TextDirection.rtl : TextDirection.ltr,
        child: Builder(
          builder: (_) => Text(notificationCountLabel(count)),
        ),
      ));
      await tester.pumpAndSettle();

      return tester.widget<Text>(find.byType(Text)).data!;
    }

    const arabicExpectations = <int, String>{
      0: 'لا إشعارات',
      1: 'إشعار واحد',
      2: 'إشعاران',
      3: '3 إشعارات',
      11: '11 إشعارًا',
      100: '100 إشعار',
    };

    arabicExpectations.forEach((count, expected) {
      testWidgets('Arabic at $count reads $expected', (tester) async {
        expect(await render(tester, count, arabic: true), expected);
      });
    });

    const englishExpectations = <int, String>{
      0: '0 notifications',
      1: '1 notification',
      2: '2 notifications',
      5: '5 notifications',
    };

    englishExpectations.forEach((count, expected) {
      testWidgets('English at $count reads $expected', (tester) async {
        expect(await render(tester, count, arabic: false), expected);
      });
    });

    testWidgets('no count renders a raw key', (tester) async {
      // GetX returns THE KEY ITSELF for a missing translation, so a dropped key prints
      // `notifications_count_two` to a merchant rather than failing. Checked in both languages
      // at every boundary, because a key can be missing from one map only.
      for (final arabic in <bool>[true, false]) {
        for (final count in <int>[0, 1, 2, 3, 11, 100, 101]) {
          expect(await render(tester, count, arabic: arabic), isNot(contains('notifications_count')),
              reason: 'a notifications_count_* key is unresolved at count=$count '
                  '(arabic=$arabic) and the raw identifier reached the label');
        }
      }
    });
  });

  group('the screen goes through the helper, and no screen pluralises by suffix', () {
    test('the notification screen calls notificationCountLabel', () {
      final screen = libDartFiles().firstWhere(
        (f) => relative(f).endsWith('notification_screen/notification_screen.dart'),
      );

      expect(commentsStripped(screen.readAsStringSync()), contains('notificationCountLabel('),
          reason: 'the notification screen no longer routes its count through the plural path, '
              'so the render group above is testing a helper nothing calls');
    });

    test('no file under lib/ builds a count label with an English suffix rule', () {
      // COMMENTS MUST BE STRIPPED FIRST. On the fixed tree this idiom appears twice in `lib/`,
      // and both are this change's own prose about the defect (`ar.dart`, `plural.dart`). A raw
      // grep therefore reports the defect as present in the commit that removes it. Measured:
      // real-code hits were 1 before the fix (the screen) and are 0 after.
      final offenders = <String>[];

      for (final file in libDartFiles()) {
        if (commentsStripped(file.readAsStringSync()).contains(_englishSuffixTernary)) {
          offenders.add(relative(file));
        }
      }

      expect(offenders, isEmpty,
          reason: 'these files pluralise by appending `s` in Dart, which cannot express the '
              'Arabic dual and prints English copy on the Arabic screen — route the count '
              'through utils/plural.dart instead: $offenders');
    });
  });
}
