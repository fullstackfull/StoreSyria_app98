import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/customers/customer_controller.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/controller/product_controller/add_product_controller.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/core/controller/setting_controller/store_setting_controller.dart';
import 'package:store_go_app/core/model/product_model.dart';
import 'package:store_go_app/view/screen/customers/customers_details.dart';
import 'package:store_go_app/view/screen/product_screen/add_new_product_screen.dart';
import 'package:store_go_app/view/screen/product_screen/product_detail_screen.dart';
import 'package:store_go_app/view/screen/setting_screen/setting_screen.dart';
import 'package:store_go_app/view/screen/setting_screen/store_info_screen.dart';

import '../support/a11y_sweep.dart';
import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// THE PUSHED DETAIL SCREENS, DRIVEN AT THREE SIZES AND SCROLLED END TO END.
/// =================================================================================================
///
/// The five screens a merchant reaches by pushing a route rather than by a tab: a product's detail,
/// the add/update product form, a customer's detail, the "more" menu and the store-info form. They
/// are the long ones, and length is why they needed their own pass: **a control below the fold is
/// never built, so it is not in the semantics tree and no guideline can see it.** Every finding
/// below the first screenful in this file was invisible to a pass that pumped and judged once.
///
/// THREE SIZES, AND WHY THESE THREE. 360x800 is the app's own `designSize`, where ScreenUtil's
/// factors are 1.0 and a `.h` literal means what it says. 360x640 and 320x568 are the two shapes
/// where the measured `.h` factor is **0.875** -- NOT the viewport ratio -- so every `48.h` becomes
/// 42dp and every control sized exactly at the minimum falls under it. 320 wide also squeezes
/// fixed-width rows, which is how the "more" grid's clipping was found.
///
/// ── WHAT EACH INSTRUMENT IS SOUND FOR, BECAUSE THEY ARE NOT INTERCHANGEABLE ──────────────────────
///
/// `labeledTapTargetGuideline` IS USED AS SHIPPED, at every scroll offset. A label does not depend
/// on how much of a control is on screen, and the guideline reads MERGED semantics, which is the
/// only correct reading: `simpleAppBar`'s back button is a 48x48 node with an empty label of its
/// own and a labelled `Icon` child, and TalkBack announces the merged result. A raw tree walk
/// reports that as a missing label. It is not one.
///
/// THE 48dp MINIMUM IS MEASURED BY THE WALK BELOW, NOT BY `androidTapTargetGuideline`, and that is
/// a correction to how this sweep started. A node half-scrolled past the viewport edge reports its
/// CLIPPED rect: the `In Stock` chip measured 32.0dp tall at one offset and 7.9dp at the next, the
/// same control. Judging each offset separately therefore invents findings. Accumulating the
/// guideline's FAILURES and taking the largest is no better and is wrong in the dangerous
/// direction: a node that is fully visible and large enough PASSES, so it is never reported at all,
/// and the maximum over reported offsets reads low. Three of `StoreInfoScreen`'s text fields were
/// "42dp and 2.9dp targets" under that reading; they are 48dp, and this file measures them as such.
///
/// So the rule here is: walk the tree at every offset, record the LARGEST rect seen for each node
/// id whether it passes or fails, and judge that. A control shorter than a scroll step is fully
/// visible at some offset, so the largest rect is its unclipped size.
///
/// `takeException()` CARRIES THE OTHER TWO DEFECT CLASSES. A `RenderFlex overflowed` assertion and
/// a `FormatException` out of `build` are both exceptions, not accessibility findings, and both
/// were found here: five overflowing cards on the "more" grid at 320x568, and a product with no
/// `created_at` taking `ProductDetailScreen` down at every size. Neither is visible to a guideline,
/// and the second one is invisible to a status-code or "did it render" check too, because the error
/// box renders.
///
/// EVERY CASE ASSERTS ITS PREMISE FIRST. A screen that threw in `fromJson` renders nothing, and an
/// empty tree satisfies both guidelines and this walk. `ProductDetailData.fromJson` reads
/// `json['Product']` and `json['Sub_Image']` -- capital P, underscore, singular -- and a fixture
/// copied from a sibling screen's `product`/`sub_images` shape produces exactly that silent pass.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// The three sizes. The last two share the 0.875 height factor; 320x568 also narrows.
  const List<Size> kSizes = <Size>[
    Size(360, 800),
    Size(360, 640),
    Size(320, 568),
  ];

  /// Light-LTR and dark-RTL: the two diagonal corners of the four combinations, so a finding that
  /// depends on the theme or on mirroring is still reached without pumping 60 long forms.
  const List<GoldenCombination> kDiagonal = <GoldenCombination>[
    GoldenCombination('light-ltr', dark: false, direction: TextDirection.ltr),
    GoldenCombination('dark-rtl', dark: true, direction: TextDirection.rtl),
  ];

  /// Pumps, asserts the premise, then hands the surface to the shared sweep.
  ///
  /// The sweep itself, and the two measurement corrections behind it, now live in
  /// `test/support/a11y_sweep.dart` so the other surfaces in the roster can use them.
  Future<SweepResult> drive(
    WidgetTester tester,
    Size size, {
    required Finder premise,
    required String premiseReason,
  }) async {
    await pumpFrames(tester, frames: 18);
    await drainToasts(tester);

    expect(premise, findsWidgets, reason: premiseReason);

    final SweepResult result = await sweepSurface(
      tester,
      size: size,
      pump: () => pumpFrames(tester, frames: 8),
      onOffset: () =>
          expectLater(tester, meetsGuideline(labeledTapTargetGuideline)),
    );

    expectSweepSawSomething(result, 'this surface');

    return result;
  }

  // ── FIXTURES, EVERY ONE DERIVED FROM ITS MODEL ──────────────────────────────────────────────────

  /// `ProductDetailData.fromJson` reads `Product` and `Sub_Image`, and `ProductData` carries
  /// `created_at` as a nullable string. It is PRESENT here and ABSENT in the dedicated case below.
  Map<String, Object?> productRow({bool withCreatedAt = true}) =>
      <String, Object?>{
        'id': 1,
        'name': 'قميص قطن دمشقي',
        'product_code': 'SS-1001',
        'price': 150,
        'final_price': 150,
        'product_stock': 12,
        'track_stock': 1,
        'status': 1,
        'is_active': 1,
        'variant_product': 0,
        'currency_symbol': r'$',
        'description': 'A shirt.',
        'category_id': 1,
        if (withCreatedAt) 'created_at': '2026-11-20T10:00:00.000000Z',
      };

  Map<String, Object?> productDetail({bool withCreatedAt = true}) =>
      <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'Product': productRow(withCreatedAt: withCreatedAt),
          'Sub_Image': <Object?>[],
        },
      };

  /// `CreateProductModel` reads `data.category`, `data.variant` and `data.details` -- NOT the
  /// `tax`/`shipping` lists a reader might expect from the form's own sections.
  Map<String, Object?> createProduct() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'category': <Object?>[
            <String, Object?>{'id': 1, 'name': 'عطور'},
            <String, Object?>{'id': 2, 'name': 'ملابس'},
          ],
          'variant': <Object?>[
            <String, Object?>{'id': 7, 'name': 'Size'},
          ],
          'details': <String, Object?>{},
        },
      };

  /// `CustomerOrdersModel` reads `data.customer`, `data.orders` and `data.pagination`; the money
  /// ledger is `data.customer.ledger` (P05-08).
  Map<String, Object?> customerOrders() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'customer': <String, Object?>{
            'id': 4,
            'name': 'ليلى حداد',
            'email': 'layla@example.com',
            'mobile': '0991234567',
            'orders': 2,
            'total_spend': '420.00 USD',
            'aov': '210.00 USD',
            'ledger': <String, Object?>{
              'available': true,
              'payments_collected': '300.00 USD',
              'net_retained': '250.00 USD',
              'period': 'all time',
              'attribution': 'customer_id',
              'payments_collected_note': 'Money received from this customer.',
              'net_retained_note': 'What the store kept after refunds.',
              'order_value_note': 'The value of orders placed.',
            },
          },
          'orders': <Object?>[
            <String, Object?>{
              'id': 11,
              'order_id': '#1011',
              'order_status': 2,
              'order_status_text': 'Shipped',
              'payment_status': 'paid',
              'final_price': '210.00',
              'sub_total': '200.00',
              'paymnet_type': 'cod',
              'delivery_date': '2026-11-20',
              'product': <Object?>[
                <String, Object?>{
                  'product_id': 1,
                  'name': 'قميص',
                  'qty': 2,
                  'final_price': '200.00',
                  'total_orignal_price': '200.00',
                },
              ],
              'notes': <Object?>[],
            },
            <String, Object?>{
              'id': 12,
              'order_id': '#1012',
              'order_status': 4,
              'order_status_text': 'Delivered',
              'payment_status': 'paid',
              'final_price': '210.00',
              'sub_total': '200.00',
              'paymnet_type': 'cod',
              'delivery_date': '2026-11-22',
              'product': <Object?>[],
              'notes': <Object?>[],
            },
          ],
          'pagination': <String, Object?>{
            'total': 2,
            'per_page': 10,
            'current_page': 1,
            'last_page': 1,
            'has_more': false,
          },
        },
      };

  for (final GoldenCombination combination in kDiagonal) {
    for (final Size size in kSizes) {
      final String at = '${size.width.toInt()}x${size.height.toInt()} '
          '${combination.name}';

      testWidgets('product detail is reachable at $at', (tester) async {
        await pumpScreen(
          tester,
          ProductDetailScreen(
            categoryId: '1',
            productId: '1',
            id: '1',
            product: ProductData.fromJson(productRow()),
          ),
          api: ApiStub()..on('viewproduct', productDetail()),
          combination: combination,
          surface: size,
          register: () {
            Get.put(ProductController());
          },
        );

        final SweepResult swept = await drive(
          tester,
          size,
          premise: find.textContaining('قميص قطن دمشقي'),
          premiseReason:
              'the product name is not on screen, so the basic-info card did not build and '
              'the assertions below are about an empty screen',
        );

        expectEveryTargetReachable(swept, 'ProductDetailScreen at $at');
        expect(tester.takeException(), isNull);
      });

      testWidgets('add product is reachable at $at', (tester) async {
        await pumpScreen(
          tester,
          const AddNewProductScreen(isUpdate: false),
          api: ApiStub()..on('createproduct', createProduct()),
          combination: combination,
          surface: size,
          register: () {
            Get.put(ProductController());
            Get.put(AddProductController());
          },
        );

        final SweepResult swept = await drive(
          tester,
          size,
          premise: find.byType(TextFormField),
          premiseReason:
              'the form has no fields, so this is not a test of the add-product form',
        );

        expectEveryTargetReachable(swept, 'AddNewProductScreen at $at');
        expect(tester.takeException(), isNull);
      });

      testWidgets('customer detail is reachable at $at', (tester) async {
        await pumpScreen(
          tester,
          const CustomerDetailsScreen(customerId: '4'),
          api: ApiStub()..on('customer/orders', customerOrders()),
          combination: combination,
          surface: size,
          register: () {
            Get.put(CustomerController());
            Get.put(OrderController());
          },
        );

        final SweepResult swept = await drive(
          tester,
          size,
          premise: find.textContaining('ليلى حداد'),
          premiseReason:
              'the customer name is not on screen, so `CustomerOrdersModel` did not read '
              'this fixture',
        );

        expectEveryTargetReachable(swept, 'CustomerDetailsScreen at $at');
        expect(tester.takeException(), isNull);
      });

      testWidgets('the more menu is reachable at $at', (tester) async {
        await pumpScreen(
          tester,
          const SettingScreen(isBack: true),
          api: ApiStub(),
          combination: combination,
          surface: size,
        );

        final SweepResult swept = await drive(
          tester,
          size,
          premise: find.text('log_out'.tr),
          premiseReason: 'the "more" menu did not render its list',
        );

        expectEveryTargetReachable(swept, 'SettingScreen at $at');

        // THE CARD GRID CLIPPED ITSELF HERE. At 320x568 all five permission-gated cards
        // overflowed by 15 pixels, because `childAspectRatio` sized them from the card's WIDTH
        // while their content is a function of their TEXT. `settingCardRows` replaced it.
        expect(tester.takeException(), isNull,
            reason:
                'the "more" screen threw at $at -- five `RenderFlex overflowed by 15 pixels` '
                'assertions is what the card grid used to do at 320x568');
      });

      testWidgets('store info is reachable at $at', (tester) async {
        await pumpScreen(
          tester,
          const StoreInfoScreen(),
          api: ApiStub(),
          combination: combination,
          surface: size,
          register: () {
            Get.put(StoreSettingController());
          },
        );

        final SweepResult swept = await drive(
          tester,
          size,
          premise: find.byType(TextFormField),
          premiseReason: 'the store-info form has no fields',
        );

        expectEveryTargetReachable(swept, 'StoreInfoScreen at $at');
        expect(tester.takeException(), isNull);
      });
    }
  }

  // ── THE CRASH THIS PASS FOUND, AS ITS OWN CASE ──────────────────────────────────────────────────

  testWidgets('a product with no created_at still renders its detail', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      ProductDetailScreen(
        categoryId: '1',
        productId: '1',
        id: '1',
        product: ProductData.fromJson(productRow(withCreatedAt: false)),
      ),
      api: ApiStub()..on('viewproduct', productDetail(withCreatedAt: false)),
      register: () {
        Get.put(ProductController());
      },
    );
    await pumpFrames(tester, frames: 18);
    await drainToasts(tester);

    expect(
      tester.takeException(),
      isNull,
      reason:
          'a product with no `created_at` threw out of build. `dateFormatted(date: x ?? \'\')` '
          'called `DateTime.parse(\'\')`, which throws `FormatException: Invalid date format`, '
          'and it ran inside `_buildBasicInfoCard` -- so the merchant got an error box where '
          'the product was, at every size, for a row the server is entitled to send',
    );

    // NOT A TEST THAT PASSES BECAUSE THE SCREEN IS BLANK: the card that held the date is still
    // there, and so is everything after it.
    expect(find.textContaining('قميص قطن دمشقي'), findsWidgets);
    expect(find.textContaining('created_at'.tr), findsWidgets);
  });

  // THE SWEEP'S OWN NEGATIVE CONTROLS live beside it, in `test/support/a11y_sweep_test.dart`:
  // a 20dp target, an unlabelled one, one 2000px BELOW THE FOLD that a single-screenful pass
  // cannot see, and the clipping case that the measurement rule exists for.
}
