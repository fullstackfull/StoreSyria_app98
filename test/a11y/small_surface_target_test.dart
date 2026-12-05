import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/home_controller/tax_controller.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/controller/wallet/wallet_controller.dart';
import 'package:store_go_app/core/model/order_model.dart';
import 'package:store_go_app/view/new_widgets/balance_bottomsheet.dart';
import 'package:store_go_app/view/new_widgets/payment_status_bottom_sheet.dart';
import 'package:store_go_app/view/screen/home_screen/tax_screen.dart';
import 'package:store_go_app/view/screen/wallet/wallet_screen.dart';
import 'package:store_go_app/view/widget/common_button.dart';

import '../support/screen_harness.dart';

/// THE SURFACE-SIZE PASS -- run once, over the scroll-controlled set, and it found a class.
/// =================================================================================================
///
/// WHY THIS EXISTS. Three separate findings in this sweep turned on what was ON SCREEN rather
/// than what was in the tree: the coupon sheet's two switches are below the fold in English and
/// visible in Arabic; a `.tr` finder matched an English string on an Arabic screen; and the email
/// test-mail button needed `ensureVisible` because it sits below the fold. Every other file in
/// `test/a11y/` drives ONE surface, 360x800, so every clean verdict they hold is a verdict at
/// that size.
///
/// THE THREE SIZES, AND WHY THESE. They are dp viewports of real devices, not round numbers:
///
///   **360x800** -- the size the other files use, AND the app's own `designSize`
///                  (`store_go.dart`). ScreenUtil's scale factor is exactly 1 here, so it is the
///                  one size at which a `.h` value means what it says. Common Android (Pixel 5,
///                  Galaxy S21 at default density).
///   **360x640** -- the dp viewport Android phones used for years (Galaxy S5/S7, Moto G, Pixel 1
///                  at default density). **Same width, 20% shorter**, which is the point: it
///                  isolates the FOLD as the single variable. Changing width and height together
///                  would confound reflow with the fold and prove neither.
///   **320x568** -- 320dp is Android's documented smallest normal width and the iPhone SE (1st
///                  generation) viewport. The narrowest and shortest a merchant realistically has.
///
/// WHAT IT FOUND, and it is a CLASS rather than an instance. ScreenUtil's `.h` multiplies by the
/// viewport height over the design height, so **a height between 48 and ~55 clears Material's 48
/// only at the design size.** Five interactive controls were in that band, every one of them a
/// primary action:
///
///   `balance_bottomsheet`          submit     52.h -> **45.5** at 360x640
///   `payment_status_bottom_sheet`  confirm    52.h
///   `wallet_screen`                filter apply 48.h -- exactly 48 at the design size, less below
///   `store_info_screen`            save       52.h
///   `tax_screen`                   add tax    51.h
///
/// The first two are money surfaces. All five are floored now, and **the floor is inert at the
/// design size**, so nothing a reference device draws changes.
///
/// THE EARLIER VERDICTS WERE NARROWER THAN THEY LOOKED, and that is worth saying plainly: the
/// balance sheet was reported CLEAN by `wallet_and_settings_sheet_accessibility_test.dart`, and
/// that reading was true at 360x800 and false at 360x640. No earlier finding is withdrawn -- the
/// defects found were real -- but a clean verdict from those files means "clean at the design
/// size" until this file says otherwise.
///
/// AND NOTHING WAS UNREACHABLE. The distinction asked for: every control the fold affected here
/// is **present, on screen and tappable** -- it is the TARGET that shrank, not the reachability.
/// No control in the scroll-controlled set became unreachable at a smaller size, and none needed
/// scrolling that it did not already need. That is the good half of the result.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// Real device dp viewports. See the header for why each is in the set.
  const sizes = <String, Size>{
    '360x800 (design size)': Size(360, 800),
    '360x640 (short Android)': Size(360, 640),
    '320x568 (smallest normal)': Size(320, 568),
  };

  Future<void> assertTargets(WidgetTester tester) async {
    final handle = tester.ensureSemantics();
    try {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    } finally {
      handle.dispose();
    }
  }

  Map<String, Object?> taxPage() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'current_page': 1, 'last_page': 1, 'per_page': 10, 'total': 1,
          'data': <Object?>[
            <String, Object?>{'id': 1, 'name': 'VAT', 'type': 'percentage',
              'value': 15, 'status': 1},
          ],
        },
      };

  for (final s in sizes.entries) {
    testWidgets('the wallet balance sheet at ${s.key}', (tester) async {
      late BuildContext ctx;
      await pumpScreen(
        tester,
        Builder(builder: (context) {
          ctx = context;
          return const Scaffold(body: SizedBox.shrink());
        }),
        api: ApiStub(), surface: s.value,
        register: () { Get.put(WalletController()); },
      );
      await drainToasts(tester);

      showBalanceSheet(isAdd: true, context: ctx,
          controller: Get.find<WalletController>(), isDark: false);
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the balance sheet never opened at ${s.key}');
      expect(find.text('add_funds'.tr), findsWidgets,
          reason: 'the submit button -- the control this case is about -- is not on screen');

      await assertTargets(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the payment-status sheet at ${s.key}', (tester) async {
      late BuildContext ctx;
      await pumpScreen(
        tester,
        Builder(builder: (context) {
          ctx = context;
          return const Scaffold(body: SizedBox.shrink());
        }),
        api: ApiStub(), surface: s.value,
        register: () { Get.put(OrderController()); },
      );
      await drainToasts(tester);

      final order = OrderData(
          id: 1, productOrderId: 'SS-1', paymentStatus: 'unpaid', deliveredStatus: 0);
      showPaymentStatusBottomSheet<OrderData>(
        ctx, order,
        getPaymentStatus: (m) => m.paymentStatus ?? 'unpaid',
        getProductOrderId: (m) => m.productOrderId ?? '',
        getDeliveredStatus: (m) => m.deliveredStatus ?? 0,
        setPaymentStatus: (m, v) { m.paymentStatus = v; },
      );
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byIcon(Icons.close), findsWidgets,
          reason: 'the payment-status sheet never opened at ${s.key}');
      await assertTargets(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the tax screen and its add control at ${s.key}', (tester) async {
      await pumpScreen(tester, const TaxScreen(),
          api: ApiStub()..on('taxlist', taxPage()),
          surface: s.value, register: () { Get.put(TaxController()); });
      await pumpFrames(tester, frames: 15);
      await drainToasts(tester);

      expect(find.byType(CommonIconButton), findsWidgets,
          reason: 'the tax add control is not on screen at ${s.key}');
      await assertTargets(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the wallet screen at ${s.key}', (tester) async {
      await pumpScreen(tester, const WalletScreen(),
          api: ApiStub()..on('wallet', <String, Object?>{
            'status': 1,
            'data': <String, Object?>{'balance': '100.00', 'transactions': <Object?>[]},
          }),
          surface: s.value, register: () { Get.put(WalletController()); });
      await pumpFrames(tester, frames: 15);
      await drainToasts(tester);

      expect(find.byIcon(Icons.filter_alt_outlined), findsWidgets,
          reason: 'the wallet screen did not render at ${s.key}');
      await assertTargets(tester);
      expect(tester.takeException(), isNull);
    });
  }

  /// THE FLOOR IS INERT AT THE DESIGN SIZE. If a later change turns one of these into a plain
  /// scale again, the cases above catch it at the two smaller sizes -- but this pins the other
  /// half: that the repair did NOT grow anything on the reference device.
  testWidgets('the floors change nothing at 360x800', (tester) async {
    late BuildContext ctx;
    await pumpScreen(
      tester,
      Builder(builder: (context) {
        ctx = context;
        return const Scaffold(body: SizedBox.shrink());
      }),
      api: ApiStub(), surface: const Size(360, 800),
      register: () { Get.put(WalletController()); },
    );
    await drainToasts(tester);

    showBalanceSheet(isAdd: true, context: ctx,
        controller: Get.find<WalletController>(), isDark: false);
    await pumpFrames(tester, frames: 25);
    await drainToasts(tester);

    final submit = find.ancestor(
      of: find.text('add_funds'.tr),
      matching: find.byType(ElevatedButton),
    );
    expect(submit, findsWidgets);
    expect(tester.getSize(submit.first).height, closeTo(52, 0.5),
        reason: 'the balance submit button is no longer 52dp at the design size, so the floor '
            'has started changing what a reference device draws');
  });
}
