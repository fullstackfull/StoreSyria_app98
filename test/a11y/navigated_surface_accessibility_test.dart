import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/customers/customer_controller.dart';
import 'package:store_go_app/core/controller/delivery_boy/delivery_boy_controller.dart';
import 'package:store_go_app/core/controller/home_controller/category_controller.dart';
import 'package:store_go_app/core/controller/home_controller/new_coupon_controller.dart';
import 'package:store_go_app/core/controller/home_controller/shipping_controller.dart';
import 'package:store_go_app/core/controller/home_controller/tax_controller.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/core/controller/wallet/wallet_controller.dart';
import 'package:store_go_app/view/new_widgets/customer_picker_bottom_sheet.dart';
import 'package:store_go_app/view/new_widgets/date_filter.dart';
import 'package:store_go_app/view/new_widgets/delivery_boy_bottom_sheet.dart';
import 'package:store_go_app/view/new_widgets/product_picker_bottom_sheet.dart';
import 'package:store_go_app/view/screen/category_screen/category_screen.dart';
import 'package:store_go_app/view/screen/coupon_screen/coupon_screen.dart';
import 'package:store_go_app/view/screen/customers/customer_screen.dart';
import 'package:store_go_app/view/screen/delivery_boys/delivery_boy_screen.dart';
import 'package:store_go_app/view/screen/home_screen/shipping_screen.dart';
import 'package:store_go_app/view/screen/home_screen/tax_screen.dart';
import 'package:store_go_app/view/screen/wallet/wallet_screen.dart';

import '../support/golden_harness.dart';
import '../support/list_page_fixtures.dart';
import '../support/screen_harness.dart';

/// ELEVEN MORE SURFACES: row-edit sheets, picker sheets, add sheets, and three landed screens.
/// =================================================================================================
///
/// The third pass of the guideline sweep. The first covered four list screens, the second three
/// bottom sheets; this one covers what was left of the roster, and it found **ten more defects**.
///
/// THE FIRST QUESTION IT SETTLED WAS WHETHER A FIX PROPAGATES. The two row-edit sheets --
/// `_editCoupon` and `Get.bottomSheet(AddNewCustomerWidget(isUpdate: true))` -- reuse the widgets
/// repaired in the previous pass, so they were *likely* clean. **Likely is not measured.** They
/// are clean, in both directions, and so are the row popup menus that open them, which nothing
/// had driven either. That is the fix propagating, demonstrated rather than assumed.
///
/// THEN THE REST OF THE ROSTER, which was not clean at all:
///
///   | surface                | control                     | was                     |
///   |------------------------|-----------------------------|-------------------------|
///   | categories add sheet   | trending switch             | **no name**, 39dp       |
///   | categories add sheet   | status switch               | **no name**, 39dp       |
///   | categories add sheet   | close plate                 | 42dp                    |
///   | delivery-man add sheet | close plate                 | **no name**, 42dp       |
///   | delivery-man add sheet | status switch               | **no accessible name**  |
///   | tax screen (landed)    | row EDIT control            | **no name**, 33dp       |
///   | tax screen (landed)    | row DELETE control          | **no name**, 33dp       |
///   | wallet screen (landed) | transaction filter          | **no name**, 46dp       |
///   | wallet screen (landed) | Withdraw                    | 46dp                    |
///   | wallet screen (landed) | Add Funds                   | 46dp                    |
///
/// THE TAX ROW IS THE WORST OF THEM. Two icon-only controls, no text anywhere, and the second
/// one DELETES A TAX RATE -- a destructive action announcing nothing at all. The two 33dp
/// targets are the smallest measured anywhere in this app.
///
/// AND TWO MORE LANDED SCREENS WERE NEVER IN THE FIRST PASS. `screen_accessibility_guidelines_test`
/// drives customers, products, coupons and orders, because those are the four with shared page
/// fixtures. Tax, shipping and wallet are landed screens too and nothing had checked them;
/// shipping was clean, the other two were not. The fixture set, not the surface list, decided
/// what got covered -- which is worth remembering when reading any coverage figure here.
///
/// EVERY REPAIR GROWS THE TARGET AND NOT THE PICTURE: the plates stay 42 and 33, the wallet
/// buttons stay 46, the Cupertino switches keep their own 39. `balance_card.dart`'s 46 is the box
/// its own contrast work chose, and moving it would overturn that measurement.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Map<String, Object?> page(List<Map<String, Object?>> rows) => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'current_page': 1, 'last_page': 1, 'per_page': 10, 'total': rows.length,
          'data': rows,
        },
      };

  /// A BARE LIST, NOT A PAGINATOR -- and this fixture was wrong until 2026-12-01.
  /// `DeliveryBoyModel.fromJson` reads `json['data']` only `if (json['data'] is List)`, so the
  /// `page(...)` envelope every other list here uses parsed to ZERO rows and this screen rendered
  /// its empty state. The add-sheet case below still tested the sheet it names -- the app bar's
  /// action does not need rows -- but the SCREEN behind it was empty, and the delivery ROW sheets
  /// were unreachable for that reason rather than any product one. Read the model, not the
  /// sibling fixture.
  Map<String, Object?> deliveryBoys() => <String, Object?>{
        'status': 1,
        'data': <Object?>[
          <String, Object?>{
            'id': 7, 'name': 'سامر', 'email': 's@e.com', 'contact': '0991',
            'status': 1, 'commission_percentage': '5', 'is_commission_enabled': 1,
          },
        ],
      };

  /// `ensureSemantics` is REQUIRED: without the handle the semantics tree is never built in a
  /// widget test and both guidelines evaluate an empty tree and pass.
  Future<void> assertAccessible(WidgetTester tester) async {
    final handle = tester.ensureSemantics();
    try {
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    } finally {
      handle.dispose();
    }
  }

  /// Mount a screen, optionally tap something, drain, assert. Toasts are drained AFTER the tap as
  /// well as before: a tap can raise a snackbar whose 3s timer is still pending at teardown,
  /// which fails as `A Timer is still pending` and reads nothing like an accessibility result.
  Future<void> drive(
    WidgetTester tester,
    Widget screen,
    ApiStub api,
    GoldenCombination c, {
    void Function()? register,
    Finder? tapFirst,
    bool expectSheet = false,
  }) async {
    await pumpScreen(tester, screen, api: api, combination: c, register: register);
    await drainToasts(tester);

    if (tapFirst != null) {
      await tester.tap(tapFirst.first, warnIfMissed: false);
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);
    }

    if (expectSheet) {
      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the sheet never opened, so this case is asserting the list screen twice');
    }

    await assertAccessible(tester);
    expect(tester.takeException(), isNull);
  }

  for (final c in kFourCombinations) {
    group(c.name, () {
      // ---- the propagation question -----------------------------------------------------------
      testWidgets('the coupon row menu and its edit sheet', (tester) async {
        await pumpScreen(tester, const CouponScreen(),
            api: ApiStub()..on('couponlist', couponListPage()),
            combination: c, register: () { Get.put(NewCouponController()); });
        await drainToasts(tester);

        await tester.tap(find.byType(PopupMenuButton<String>).first, warnIfMissed: false);
        await pumpFrames(tester, frames: 20);
        await drainToasts(tester);
        await assertAccessible(tester);

        await tester.tap(find.text('change'.tr).first, warnIfMissed: false);
        await pumpFrames(tester, frames: 25);
        await drainToasts(tester);
        expect(find.byType(BottomSheet), findsWidgets,
            reason: 'the coupon edit sheet never opened');
        await assertAccessible(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets('the customer row menu and its edit sheet', (tester) async {
        await pumpScreen(tester, const CustomerScreen(),
            api: ApiStub()..on('customerlist', customerListPage()),
            combination: c, register: () { Get.put(CustomerController()); });
        await drainToasts(tester);

        await tester.tap(find.byType(PopupMenuButton<String>).first, warnIfMissed: false);
        await pumpFrames(tester, frames: 20);
        await drainToasts(tester);
        await assertAccessible(tester);

        await tester.tap(find.text('change'.tr).first, warnIfMissed: false);
        await pumpFrames(tester, frames: 25);
        await drainToasts(tester);
        expect(find.byType(BottomSheet), findsWidgets,
            reason: 'the customer edit sheet never opened');
        await assertAccessible(tester);
        expect(tester.takeException(), isNull);
      });

      // ---- the picker sheets, opened directly -------------------------------------------------
      for (final picker in <String, ({ApiStub Function() api, void Function()? reg,
          void Function(BuildContext) open})>{
        'the date-range sheet': (
          api: ApiStub.new, reg: null,
          open: (ctx) { showDateRangeBottomSheet(context: ctx); },
        ),
        'the delivery-man picker': (
          api: () => ApiStub()..on('deliveryboy', deliveryBoys()),
          reg: () { Get.put(DeliveryBoyController()); },
          open: (ctx) { DeliveryBoyPickerBottomSheet.show(ctx); },
        ),
        'the customer picker': (
          api: () => ApiStub()..on('customerlist', customerListPage()),
          reg: () { Get.put(CustomerController()); },
          open: (ctx) { CustomerPickerBottomSheet.show(ctx); },
        ),
        'the product picker': (
          api: () => ApiStub()..on('productlist', productListPage()),
          reg: () { Get.put(ProductController()); },
          open: (ctx) { ProductPickerBottomSheet.show(ctx); },
        ),
      }.entries) {
        testWidgets(picker.key, (tester) async {
          late BuildContext ctx;
          await pumpScreen(
            tester,
            Builder(builder: (context) {
              ctx = context;
              return const Scaffold(body: SizedBox.shrink());
            }),
            api: picker.value.api(), combination: c, register: picker.value.reg,
          );
          await drainToasts(tester);

          picker.value.open(ctx);
          await pumpFrames(tester, frames: 25);
          await drainToasts(tester);

          expect(find.byType(BottomSheet), findsWidgets,
              reason: '${picker.key} never opened');
          await assertAccessible(tester);
          expect(tester.takeException(), isNull);
        });
      }

      // ---- the two remaining add sheets -------------------------------------------------------
      testWidgets('the category add sheet', (tester) async {
        await drive(tester, const CategoriesScreen(isBack: false),
            ApiStub()..on('categorylist', page(<Map<String, Object?>>[
              <String, Object?>{'id': 1, 'name': 'عطور', 'status': 1, 'trending': 0},
            ])), c,
            register: () { Get.put(CategoryController()); },
            tapFirst: find.byIcon(Icons.add), expectSheet: true);
      });

      testWidgets('the delivery-man add sheet', (tester) async {
        await drive(tester, const DeliveryBoyScreen(),
            ApiStub()..on('deliveryboy', deliveryBoys()), c,
            register: () { Get.put(DeliveryBoyController()); },
            tapFirst: find.byIcon(Icons.add), expectSheet: true);
      });

      // ---- three landed screens the first pass never had fixtures for -------------------------
      testWidgets('the tax screen', (tester) async {
        await drive(tester, const TaxScreen(),
            ApiStub()..on('taxlist', page(<Map<String, Object?>>[
              <String, Object?>{'id': 1, 'name': 'VAT', 'type': 'percentage', 'value': 15, 'status': 1},
            ])), c, register: () { Get.put(TaxController()); });
      });

      testWidgets('the shipping screen', (tester) async {
        await drive(tester, const ShippingScreen(),
            /// `ShippingData.status` is a **String?**, unlike the int every other list model
            /// uses here, so `'status': 1` throws `type 'int' is not a subtype of type
            /// 'String?'` inside `fromJson` and the screen renders nothing. The probe that
            /// preceded this file swallowed that exception and reported the screen CLEAN -- a
            /// guideline passes easily against an empty tree. `expect(takeException(), isNull)`
            /// is what turned a false clean into a red test.
            ApiStub()..on('shippinglist', page(<Map<String, Object?>>[
              <String, Object?>{
                'id': 1, 'title': 'Standard', 'amount': '10', 'status': '1',
                'charges_type': 'fixed',
              },
            ])), c, register: () { Get.put(ShippingController()); });
      });

      testWidgets('the wallet screen', (tester) async {
        await drive(tester, const WalletScreen(),
            ApiStub()..on('wallet', <String, Object?>{
              'status': 1,
              'data': <String, Object?>{'balance': '100.00', 'transactions': <Object?>[]},
            }), c, register: () { Get.put(WalletController()); });
      });
    });
  }

  /// THE REPAIRS KEPT THEIR LOOK. Each moved a TARGET; a later change that moves the PAINT would
  /// satisfy the guidelines above and silently resize a screen.
  group('the repairs grew the target and not the picture', () {
    testWidgets('the tax row controls still paint 33dp plates', (tester) async {
      await pumpScreen(tester, const TaxScreen(),
          api: ApiStub()..on('taxlist', page(<Map<String, Object?>>[
            <String, Object?>{'id': 1, 'name': 'VAT', 'type': 'percentage', 'value': 15, 'status': 1},
          ])), register: () { Get.put(TaxController()); });
      await drainToasts(tester);

      final plate = find.ancestor(
        of: find.byIcon(Icons.edit),
        matching: find.byType(Container),
      );
      expect(plate, findsWidgets);
      expect(tester.getSize(plate.first).height, closeTo(33, 1.0),
          reason: 'the tax edit plate grew to earn its target; only the hit area should move');
    });
  });
}
