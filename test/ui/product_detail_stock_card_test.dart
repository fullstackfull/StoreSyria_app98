import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/core/model/product_model.dart';
import 'package:store_go_app/view/screen/product_screen/product_detail_screen.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `P2-07-10` / `G7` — THE DETAIL SCREEN'S STATUS CARD, WHICH HAD THE SAME TWO HOLES AS THE LIST
/// CARD AND ONE OF ITS OWN.
/// =================================================================================================
///
/// `_buildStatusCard` adopted `resolveStockState()` under `P2-07-10` and then consumed it with an
/// `if / else if / else if / else` chain over three of its four states, so
/// `StockState.inVariant` landed in the `else`:
///
///     stockLabel = stockStatus.isEmpty ? 'unknown'.tr : stockStatus;
///
/// `stockStatus` is the RAW COLUMN, lower-cased, defaulted to `'in_stock'` thirty lines above. So
/// opening any variant product's detail screen printed the literal identifier **`in_stock`** to
/// the merchant, in a grey pill, in BOTH languages — the raw-identifier failure
/// `translation_keys_test` exists to prevent, arriving by a path that file cannot see because it
/// is not a `.tr` call at all. (Not "Unknown": `isEmpty` is only true when the payload sends an
/// empty string, and the default above it is `'in_stock'`.)
///
/// -------------------------------------------------------------------------------------------------
/// AND THE DOCUMENTED THRESHOLD LIMIT IS NOW LIFTABLE, WHICH IT WAS NOT WHEN IT WAS WRITTEN.
///
/// The comment on this screen's `resolveStockState()` call read:
///
///     The threshold is not available on this screen (the detail response does not carry it),
///     so 0 is used [...] A store with a non-zero threshold therefore still sees the list card
///     as authoritative; recorded rather than guessed.
///
/// That was honest and it was right at the time. It is no longer true, for a reason that arrived
/// with `P4-F116`: `ProductController.getProductData()` now lifts `out_of_stock_threshold` off
/// the `productlist` response onto the controller (before that fix it was only ever read from the
/// GetStorage cache, so it really was unavailable on a first run). The threshold is a per-STORE
/// setting, not a property of any one response, so the controller is the right holder and this
/// screen can simply read it — no API change, no new key on the detail response.
///
/// WHAT THAT WAS COSTING: a store with a threshold of 5 and a product at 5 units saw **Out of
/// stock** on the list card and **In stock** on the detail screen for the same product, one tap
/// apart. Two surfaces of the same app disagreeing is the defect class `G7` was raised to end.
///
/// `Get.isRegistered` rather than a bare `Get.find`: this screen is only ever pushed from
/// `products_screen.dart`, where the controller certainly exists, but a screen that takes its
/// product as a constructor argument is one route table away from being reachable without it, and
/// a `Get.find` miss throws. An absent controller falls back to `null`, which
/// `resolveStockState()` already reads as the setting's own default of 0 — i.e. exactly the
/// behaviour this screen had before.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  const light = GoldenCombination('light-ltr', dark: false, direction: TextDirection.ltr);
  const arabic = GoldenCombination('light-rtl', dark: false, direction: TextDirection.rtl);

  Map<String, Object?> productRow({
    required int productStock,
    int trackStock = 1,
    String? stockStatus = 'in_stock',
    int variantProduct = 0,
  }) =>
      <String, Object?>{
        'id': 1,
        'name': 'Detail Runner',
        'product_code': 'SS-1001',
        'price': 150,
        'final_price': 150,
        'product_stock': productStock,
        'track_stock': trackStock,
        'status': 1,
        'is_active': 1,
        'variant_product': variantProduct,
        'currency_symbol': r'$',
        'description': 'A shirt.',
        'category_id': 1,
        'created_at': '2026-11-20T10:00:00.000000Z',
        if (stockStatus != null) 'stock_status': stockStatus,
      };

  /// Mounts the real screen, with the controller holding [threshold] exactly as a real
  /// `productlist` fetch would have left it.
  Future<void> pumpDetail(
    WidgetTester tester,
    Map<String, Object?> row, {
    int threshold = 0,
    GoldenCombination combination = light,
  }) async {
    final ApiStub api = ApiStub()
      ..on(
        'viewproduct',
        <String, Object?>{
          'status': 1,
          'data': <String, Object?>{'Product': row, 'Sub_Image': <Object?>[]},
        },
      );

    await pumpScreen(
      tester,
      ProductDetailScreen(
        categoryId: '1',
        productId: '1',
        id: '1',
        product: ProductData.fromJson(row),
      ),
      api: api,
      combination: combination,
      register: () {
        Get.put(ProductController()).outOfStockThreshold.value = threshold;
      },
    );
    await drainToasts(tester);

    expect(
      find.text('Detail Runner'),
      findsWidgets,
      reason: 'the product name is not on screen, so the status card did not build and every '
          'assertion below would be about an empty screen',
    );
  }

  group('a variant product does not print its raw column to the merchant', () {
    testWidgets('the literal identifier never reaches the screen', (tester) async {
      await pumpDetail(tester, productRow(productStock: 0, variantProduct: 1));

      expect(
        find.text('in_stock'),
        findsNothing,
        reason: 'the else branch printed `stockStatus` -- the raw, lower-cased column, defaulted '
            'to `in_stock` -- so a variant product showed the merchant a database identifier',
      );
      expect(find.text('out_of_stock'), findsNothing);
      expect(find.text('on_backorder'), findsNothing);
    });

    testWidgets('it names the state in real copy instead', (tester) async {
      await pumpDetail(tester, productRow(productStock: 0, variantProduct: 1));

      expect(
        find.text('Multiple Variants'),
        findsOneWidget,
        reason: 'the same word the list card and the manual-order picker use for this state, so '
            'the app has one vocabulary for it',
      );
    });

    testWidgets('and in Arabic it is Arabic, not the key and not English', (tester) async {
      await pumpDetail(
        tester,
        productRow(productStock: 0, variantProduct: 1),
        combination: arabic,
      );

      expect(find.text('متعدد الخيارات'), findsOneWidget);
      expect(find.text('multiple_variants'), findsNothing);
      expect(find.text('Multiple Variants'), findsNothing);
    });

    /// `'unknown'.tr` WAS UNREACHABLE, AND MEASURING THAT IS WHAT MADE THE FIX SAFE.
    ///
    /// The `else` branch read `stockStatus.isEmpty ? 'unknown'.tr : stockStatus`, which looks
    /// like a two-way fallback and is not one. `resolveStockState()` returns exactly four
    /// states; the `if` chain above covers `inStock`, `outOfStock` and `onBackorder`; so `else`
    /// is reachable by `inVariant` ALONE. An empty `stock_status` on an untracked product hits
    /// that function's own `default:` and comes back `inStock`, never reaching here.
    ///
    /// This case was first written expecting "Unknown" and found nothing — the APP was right and
    /// the expectation wrong. It is kept, inverted, because it is the premise that lets the
    /// `else` become the variant branch outright: no reachable behaviour is lost, and if a later
    /// change to `resolveStockState` makes a fifth state or a different default reach here, this
    /// case says so.
    testWidgets('an empty column on an untracked product reads In Stock, not Unknown',
        (tester) async {
      await pumpDetail(
        tester,
        productRow(productStock: 5, trackStock: 0, stockStatus: ''),
      );

      expect(find.text('In Stock'), findsOneWidget);
      expect(
        find.text('Unknown'),
        findsNothing,
        reason: 'if this finds "Unknown" then the else branch has a second reachable caller and '
            'replacing it with the variant label removed real behaviour',
      );
    });
  });

  group('the per-store threshold reaches this screen', () {
    /// THE DEFECT. Threshold 5, stock 5: the web and the list card both say out of stock
    /// (`<=`), and this screen said In Stock because it passed no threshold at all.
    testWidgets('a product at the threshold reads Out of Stock', (tester) async {
      await pumpDetail(
        tester,
        productRow(productStock: 5, stockStatus: 'in_stock'),
        threshold: 5,
      );

      expect(
        find.text('Out of Stock'),
        findsOneWidget,
        reason: 'the list card one tap away says Out of stock for this product, because the '
            'store set its threshold to 5 and the web compares with `<=`. This screen hardcoded '
            '0, so the same app disagreed with itself about the same product.',
      );
      expect(find.text('In Stock'), findsNothing);
    });

    testWidgets('above the threshold it still reads In Stock', (tester) async {
      await pumpDetail(
        tester,
        productRow(productStock: 6, stockStatus: 'in_stock'),
        threshold: 5,
      );

      expect(find.text('In Stock'), findsOneWidget);
    });

    /// THE FALLBACK IS THE OLD BEHAVIOUR EXACTLY. A store that never set the threshold, or a
    /// controller that has not fetched yet, leaves 0 — which is what this screen used before.
    testWidgets('with no threshold set the screen behaves as it always did', (tester) async {
      await pumpDetail(tester, productRow(productStock: 5, stockStatus: 'in_stock'));

      expect(find.text('In Stock'), findsOneWidget);
    });

    /// P2-07-10's HEADLINE CASE MUST STILL HOLD HERE. A tracked product sold to zero with a
    /// stale `in_stock` column is out of stock on every surface.
    testWidgets('a sold-out product with a stale column still reads Out of Stock',
        (tester) async {
      await pumpDetail(tester, productRow(productStock: 0, stockStatus: 'in_stock'));

      expect(find.text('Out of Stock'), findsOneWidget);
    });

    testWidgets('an untracked product declared on backorder still reads On Backorder',
        (tester) async {
      await pumpDetail(
        tester,
        productRow(productStock: 0, trackStock: 0, stockStatus: 'on_backorder'),
      );

      expect(find.text('On Backorder'), findsOneWidget);
    });
  });
}
