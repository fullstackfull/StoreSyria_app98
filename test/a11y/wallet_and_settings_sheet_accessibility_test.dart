import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/home_controller/category_controller.dart';
import 'package:store_go_app/core/controller/home_controller/tax_controller.dart';
import 'package:store_go_app/core/controller/setting_controller/store_setting_controller.dart';
import 'package:store_go_app/core/controller/wallet/wallet_controller.dart';
import 'package:store_go_app/core/model/currency_model.dart';
import 'package:store_go_app/view/new_widgets/balance_bottomsheet.dart';
import 'package:store_go_app/view/new_widgets/exchange_currency_widget.dart';
import 'package:store_go_app/view/screen/category_screen/category_screen.dart';
import 'package:store_go_app/view/screen/home_screen/tax_screen.dart';
import 'package:store_go_app/view/screen/wallet/wallet_screen.dart';
import 'package:store_go_app/view/widget/common_button.dart';

import '../support/a11y_sweep.dart';
import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// THE WALLET AND SETTINGS SHEETS -- money first, then the cheap shapes.
/// =================================================================================================
///
/// `balance_bottomsheet` writes the WALLET BALANCE -- add funds and withdraw -- so it is a money
/// surface and was taken before the usability ones, ahead of the list it was sitting on.
/// `showEditExchangeRateSheet` edits a CURRENCY RATE, which prices everything the store sells.
///
/// THREE DEFECTS, all the same shape and all repaired:
///
///   | surface                    | control | was               |
///   |----------------------------|---------|-------------------|
///   | balance sheet (add)        | close   | **no name**, 30dp |
///   | balance sheet (withdraw)   | close   | **no name**, 30dp |
///   | exchange-rate sheet        | close   | **no name**, 30dp |
///   | tax add/edit sheet         | status switch | **no accessible name** |
///
/// The tax sheet's switch is the FIFTH unlabelled toggle found in this app. Every one announced
/// its state and never its subject: TalkBack says "on" without saying what is on, and the visible
/// `Text` beside it is a sibling rather than a name.
///
/// TWO SURFACES WERE ALREADY CLEAN and are driven so they stay that way: the wallet's transaction
/// FILTER sheet, and the CATEGORY row-edit sheet. The latter is the third row-edit to inherit a
/// repair made elsewhere -- after the coupon and customer ones -- so "the fix propagates" is now
/// measured three times rather than assumed once.
///
/// EVERY CASE PROVES ITS SURFACE RENDERED BEFORE ASSERTING. That is mandatory here, not good
/// practice: twice in two batches a surface that never opened reported clean, once because a
/// fixture threw inside `fromJson` and once because a tap landed on a `Text` instead of its
/// `GestureDetector` ancestor. Both guidelines pass easily against an empty tree.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Future<void> assertAccessible(WidgetTester tester,
      [String where = 'the surface under test']) async {
    final handle = tester.ensureSemantics();
    try {
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    } finally {
      handle.dispose();
    }

    /// AND THEN THE REST OF THE SURFACE. Everything above judges the FIRST SCREENFUL. A control
    /// below the fold is never built, so it has no render object, no semantics node, and no
    /// guideline can fail on it -- which made a clean verdict here a clean verdict over an
    /// UNKNOWN. Measured on the five pushed detail screens: every finding in that batch, seven
    /// accessibility findings and one layout break, was past the first screenful.
    ///
    /// The sweep drives the whole scroll extent and measures each target UNCLIPPED. The two
    /// measurement corrections behind that -- clipped rects mid-scroll, and why accumulating the
    /// guideline's own failures reads LOW -- are documented in `test/support/a11y_sweep.dart`.
    ///
    /// A surface with nothing below the fold reports `scrolled: false`. That is a real negative,
    /// not an omission, so it is not asserted: see the sweep's own controls in
    /// `test/support/a11y_sweep_test.dart`.
    final SweepResult swept = await sweepSurface(
      tester,
      size: kGoldenDesignSize,
      pump: () => pumpFrames(tester, frames: 8),
      onOffset: () =>
          expectLater(tester, meetsGuideline(labeledTapTargetGuideline)),
    );

    expectSweepSawSomething(swept, where);
    expectEveryTargetReachable(swept, where);
  }

  Future<BuildContext> bareHost(
      WidgetTester tester, GoldenCombination c, void Function() register) async {
    late BuildContext ctx;
    await pumpScreen(
      tester,
      Builder(builder: (context) {
        ctx = context;
        return const Scaffold(body: SizedBox.shrink());
      }),
      api: ApiStub(), combination: c, register: register,
    );
    await drainToasts(tester);
    return ctx;
  }

  Map<String, Object?> taxPage() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'current_page': 1, 'last_page': 1, 'per_page': 10, 'total': 1,
          'data': <Object?>[
            <String, Object?>{
              'id': 1, 'name': 'VAT', 'type': 'percentage', 'value': 15, 'status': 1,
            },
          ],
        },
      };

  for (final c in kFourCombinations) {
    for (final isAdd in <bool>[true, false]) {
      testWidgets('the wallet balance sheet (${isAdd ? 'add funds' : 'withdraw'}) in ${c.name}',
          (tester) async {
        final ctx = await bareHost(tester, c, () { Get.put(WalletController()); });

        showBalanceSheet(
          isAdd: isAdd, context: ctx,
          controller: Get.find<WalletController>(), isDark: c.dark,
        );
        await pumpFrames(tester, frames: 25);
        await drainToasts(tester);

        expect(find.byType(BottomSheet), findsWidgets,
            reason: 'the balance sheet never opened, so this case asserts an empty host -- '
                'which both guidelines pass');
        expect(find.byType(TextFormField), findsWidgets,
            reason: 'the sheet opened with no amount field, so it is not the form under test');

        await assertAccessible(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the exchange-rate sheet in ${c.name}', (tester) async {
      final ctx = await bareHost(tester, c, () { Get.put(StoreSettingController()); });

      showEditExchangeRateSheet(
        context: ctx,
        controller: Get.find<StoreSettingController>(),
        item: CurrencyRateItem(
          id: 1, currencyCode: 'SYP', currencyName: 'Syrian Pound',
          symbol: 'ل.س', ratePerUsd: 13000, isActive: true,
        ),
        baseCode: 'USD', baseRatePerUsd: 1, currentDisplayRate: 13000, isDark: c.dark,
      );
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the exchange-rate sheet never opened');
      expect(find.byType(TextFormField), findsWidgets,
          reason: 'the sheet opened with no rate field');

      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the tax add sheet in ${c.name}', (tester) async {
      await pumpScreen(tester, const TaxScreen(),
          api: ApiStub()..on('taxlist', taxPage()),
          combination: c, register: () { Get.put(TaxController()); });
      await pumpFrames(tester, frames: 12);
      await drainToasts(tester);

      /// `CommonIconButton` BY TYPE, not by its title. The title is `'Add Tax'.tr`, which has no
      /// Arabic entry, so a text finder matches in English and misses in Arabic -- measured, and
      /// it silently skipped both RTL cases before this changed.
      final trigger = find.byType(CommonIconButton);
      expect(trigger, findsWidgets, reason: 'the tax screen has no add control');

      await tester.tap(trigger.first, warnIfMissed: false);
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the tax sheet never opened');
      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the wallet transaction-filter sheet in ${c.name}', (tester) async {
      await pumpScreen(tester, const WalletScreen(),
          api: ApiStub()..on('wallet', <String, Object?>{
            'status': 1,
            'data': <String, Object?>{'balance': '100.00', 'transactions': <Object?>[]},
          }),
          combination: c, register: () { Get.put(WalletController()); });
      await pumpFrames(tester, frames: 12);
      await drainToasts(tester);

      final trigger = find.byIcon(Icons.filter_alt_outlined);
      expect(trigger, findsWidgets, reason: 'the wallet filter control is not on screen');

      await tester.tap(trigger.first, warnIfMissed: false);
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the wallet filter sheet never opened');
      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the category row-edit sheet in ${c.name}', (tester) async {
      await pumpScreen(tester, const CategoriesScreen(isBack: false),
          api: ApiStub()..on('categorylist', <String, Object?>{
            'status': 1,
            'data': <String, Object?>{
              'current_page': 1, 'last_page': 1, 'per_page': 10, 'total': 1,
              'data': <Object?>[
                <String, Object?>{'id': 1, 'name': 'عطور', 'status': 1, 'trending': 0},
              ],
            },
          }),
          combination: c, register: () { Get.put(CategoryController()); });
      await drainToasts(tester);

      final menu = find.byType(PopupMenuButton<String>);
      expect(menu, findsWidgets, reason: 'the category row drew no menu');

      await tester.tap(menu.first, warnIfMissed: false);
      await pumpFrames(tester, frames: 20);
      await drainToasts(tester);

      await tester.tap(find.text('change'.tr).first, warnIfMissed: false);
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the category edit sheet never opened');
      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
