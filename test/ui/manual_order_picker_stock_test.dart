import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/core/model/product_model.dart';
import 'package:store_go_app/view/new_widgets/product_picker_bottom_sheet.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `P4-F116` / `P04-FL-02` — THE MANUAL-ORDER PRODUCT PICKER DECIDED "IN STOCK" FROM THE STALE
/// COLUMN, AND IT DID NOT MERELY MISLABEL THE ROW: IT LET THE MERCHANT SELL THE PRODUCT.
/// =================================================================================================
///
/// The server-side finding is `P4-F116`, *"Manual-order product picker reads the stale
/// `stock_status` column (client-side only; the `searchProductsByName` half of the claim is
/// wrong)"*. Both halves of that disposition were driven on the Laravel side by
/// `tests/Feature/Commerce/ManualOrderPickerStockFieldsTest`, which measured:
///
///   1. `products.stock_status` REALLY goes stale. `ProductStockService` decrements
///      `product_stock` / `product_variants.stock` with a conditional `UPDATE` and never
///      recomputes `stock_status`, so selling the last unit leaves `0` with `'in_stock'` beside
///      it, on the product and on the variant.
///   2. The picker's payload carries the live figure anyway, because `searchProductsByName`
///      paginates whole `Product` models with the variants eager-loaded.
///
/// So the fix is the client's, and the server needs no change. That is what makes this file
/// possible at all: everything it asserts is decidable from the response the app already gets.
///
/// -------------------------------------------------------------------------------------------------
/// WHY THIS IS WORSE HERE THAN ON THE PRODUCT LIST, which is where `P2-07-10` already fixed the
/// same column read. On the list card a stale column produced a WRONG LABEL. In this sheet the
/// same value is spent twice:
///
///     final String stock = product.stockStatus ?? '';
///     final canSelect = stock == 'in_stock' || stock == 'on_backorder';
///
/// — so a tracked product sold down to zero was not just *described* as in stock, it was
/// **selectable for a manual order**, at the exact moment the product list one screen over was
/// calling it out of stock. The merchant's own app offered them the sale.
///
/// And the row rendered `"${getStockLabel(stock)} ($productStock)"`, i.e. the literal string
/// **"In Stock (0)"** — the label and the number in the same pill, contradicting each other.
///
/// -------------------------------------------------------------------------------------------------
/// THE RULE IS NOT INVENTED HERE. `resolveStockState()` (`lib/core/stock/stock_state.dart`) is the
/// web's own rule, transcribed under `P2-07-10` and asserted against the web's branches by
/// `test/ui/stock_state_parity_test.dart`. This sheet was simply the one surface that never
/// adopted it. Reaching for the shared function rather than re-deriving the comparison is the
/// whole point: there is now one place where "in stock" is decided for this app.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// A `productlist` page carrying exactly the rows a case needs.
  ///
  /// `out_of_stock_threshold` is a TOP-LEVEL key of `data`, beside the paginator fields, because
  /// that is where `Api/DashboardController::ProductList` puts it and where `ProductModelData`
  /// reads it. It is the per-store setting, not a per-row one.
  Map<String, Object?> page(
    List<Map<String, Object?>> rows, {
    int threshold = 0,
  }) =>
      <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'currency_symbol': r'$',
          'out_of_stock_threshold': threshold,
          'current_page': 1,
          'last_page': 1,
          'per_page': 10,
          'total': rows.length,
          'data': rows,
        },
      };

  Map<String, Object?> row({
    required int id,
    required String name,
    required int productStock,
    required int trackStock,
    required String? stockStatus,
    int variantProduct = 0,
  }) =>
      <String, Object?>{
        'id': id,
        'name': name,
        'product_code': 'SS-$id',
        'price': 100,
        'final_price': 100,
        'product_stock': productStock,
        'track_stock': trackStock,
        'status': 1,
        'is_active': 1,
        'variant_product': variantProduct,
        if (stockStatus != null) 'stock_status': stockStatus,
      };

  /// Opens the real sheet over a bare scaffold and returns the future it resolves with, so a case
  /// can assert what the picker HANDED BACK and not merely what it drew.
  ///
  /// The fetch must happen inside [runWithApi]: the sheet's own `initState` calls
  /// `getProductData(1)`, and outside that wrapper it reaches the real client and the sheet
  /// renders empty — the exact blindness recorded above
  /// `test/a11y/navigated_surface_accessibility_test.dart`'s picker roster.
  /// The return type is a RECORD and not a bare `Future`, deliberately. An `async` function
  /// whose declared return is `Future<ProductData?>` FLATTENS a returned future, so
  /// `await openPicker(...)` would await the picker's own result -- which never completes while
  /// the sheet is open, i.e. in every case that asserts a row was REFUSED. Wrapping it keeps the
  /// unresolved future unresolved. The compiler caught this; it is recorded because the hang it
  /// would have produced reads exactly like a broken harness.
  Future<({Future<ProductData?> result})> openPicker(
    WidgetTester tester,
    Map<String, Object?> body, {
    GoldenCombination combination = const GoldenCombination(
      'light-ltr',
      dark: false,
      direction: TextDirection.ltr,
    ),
  }) async {
    final ApiStub api = ApiStub()..on('productlist', body);
    late BuildContext ctx;

    await pumpScreen(
      tester,
      Builder(builder: (context) {
        ctx = context;
        return const Scaffold(body: SizedBox.shrink());
      }),
      api: api,
      combination: combination,
      register: () {
        Get.put(ProductController());
      },
    );
    await drainToasts(tester);

    late Future<ProductData?> picked;
    await runWithApi(api, () async {
      picked = ProductPickerBottomSheet.show(ctx);
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);
    });

    expect(find.byType(BottomSheet), findsWidgets, reason: 'the picker never opened');
    expectNoRealNetwork('the manual-order product picker');
    expect(
      api.sawRequestFor('productlist'),
      isTrue,
      reason: 'the picker never asked the stub for productlist, so it is showing whatever the '
          'real client produced -- an empty list -- and every assertion below would be judging '
          'an empty sheet. Recorded calls: ${api.calls}',
    );

    return (result: picked);
  }

  /// Taps the row titled [name] and reports whether the picker ACCEPTED it.
  ///
  /// Acceptance is measured by the sheet closing and the future resolving with a product, not by
  /// any colour or label: that is the consequence a merchant actually gets, and it is the half
  /// that turns a mislabelled row into a sale of goods that are not there.
  Future<ProductData?> tapRow(
    WidgetTester tester,
    Future<ProductData?> picked,
    String name,
  ) async {
    await tester.tap(find.text(name));
    await pumpFrames(tester, frames: 20);
    await drainToasts(tester);

    if (find.byType(BottomSheet).evaluate().isNotEmpty) return null;
    return picked;
  }

  group('a TRACKED product is judged by its live quantity, not by the stored column', () {
    /// THE DEFECT. Sold out, stale `in_stock` column: the picker offered the sale.
    testWidgets('sold out with a stale in_stock column cannot be selected', (tester) async {
      final sheet = await openPicker(
        tester,
        page(<Map<String, Object?>>[
          row(
            id: 1,
            name: 'Sold Out Runner',
            productStock: 0,
            trackStock: 1,
            stockStatus: 'in_stock', // stale: never recomputed when the stock drained
          ),
        ]),
      );

      expect(
        await tapRow(tester, sheet.result, 'Sold Out Runner'),
        isNull,
        reason: 'the picker accepted a tracked product with zero stock because it trusted '
            '`stock_status`, a column the server never recomputes when stock drains. The '
            'merchant could put goods that do not exist on a manual order, while the product '
            'list one screen over called the same product out of stock.',
      );
    });

    testWidgets('its pill does not claim the product is in stock', (tester) async {
      await openPicker(
        tester,
        page(<Map<String, Object?>>[
          row(
            id: 1,
            name: 'Sold Out Runner',
            productStock: 0,
            trackStock: 1,
            stockStatus: 'in_stock',
          ),
        ]),
      );

      expect(
        find.textContaining('In Stock'),
        findsNothing,
        reason: 'the row read "In Stock (0)" -- the label and the quantity in one pill, '
            'contradicting each other',
      );
      expect(
        find.textContaining('Out of Stock'),
        findsOneWidget,
        reason: 'the row must say what the product list says about the same product',
      );
    });

    testWidgets('it still shows the live quantity, which is the number that is true',
        (tester) async {
      await openPicker(
        tester,
        page(<Map<String, Object?>>[
          row(
            id: 1,
            name: 'Sold Out Runner',
            productStock: 0,
            trackStock: 1,
            stockStatus: 'in_stock',
          ),
        ]),
      );

      expect(
        find.textContaining('(0)'),
        findsOneWidget,
        reason: 'the quantity is the authoritative figure here and dropping it would hide the '
            'reason the row is refused',
      );
    });

    testWidgets('stock above the threshold is selectable even with a stale out_of_stock column',
        (tester) async {
      final sheet = await openPicker(
        tester,
        page(<Map<String, Object?>>[
          row(
            id: 1,
            name: 'Restocked Runner',
            productStock: 7,
            trackStock: 1,
            stockStatus: 'out_of_stock', // equally stale, in the other direction
          ),
        ]),
      );

      final product = await tapRow(tester, sheet.result, 'Restocked Runner');
      expect(
        product?.id,
        1,
        reason: 'a restocked product was refused because the stored column still said '
            'out_of_stock -- the mirror image of the headline defect, and the one that costs the '
            'merchant a sale they could have made',
      );
    });

    /// THE THRESHOLD IS A PER-STORE SETTING. The web compares with `<=`, so a quantity equal to
    /// the threshold is out of stock (`list.blade.php:124`). Hardcoding 0 would be right only for
    /// stores that never changed it.
    testWidgets('the per-store out_of_stock_threshold decides the boundary', (tester) async {
      final sheet = await openPicker(
        tester,
        page(
          <Map<String, Object?>>[
            row(
              id: 1,
              name: 'At Threshold Runner',
              productStock: 5,
              trackStock: 1,
              stockStatus: 'in_stock',
            ),
          ],
          threshold: 5,
        ),
      );

      expect(
        await tapRow(tester, sheet.result, 'At Threshold Runner'),
        isNull,
        reason: 'the store set its out-of-stock threshold to 5, so 5 units is out of stock on the '
            'web; the picker must not offer what the web refuses',
      );
    });
  });

  group('an UNTRACKED product is still judged by the stored column', () {
    /// `track_stock == 0` means the merchant declares the status by hand and the quantity column
    /// means nothing. The fix must not quietly start refusing these: `product_stock` is 0 on a
    /// great many of them precisely because nobody maintains it.
    testWidgets('declared in stock with a zero quantity is selectable', (tester) async {
      final sheet = await openPicker(
        tester,
        page(<Map<String, Object?>>[
          row(
            id: 1,
            name: 'Made To Order Runner',
            productStock: 0,
            trackStock: 0,
            stockStatus: 'in_stock',
          ),
        ]),
      );

      expect(
        (await tapRow(tester, sheet.result, 'Made To Order Runner'))?.id,
        1,
        reason: 'an untracked product keeps its merchant-declared status; reading the quantity '
            'for one would refuse every made-to-order product in the catalogue',
      );
    });

    testWidgets('declared out of stock cannot be selected', (tester) async {
      final sheet = await openPicker(
        tester,
        page(<Map<String, Object?>>[
          row(
            id: 1,
            name: 'Discontinued Runner',
            productStock: 99,
            trackStock: 0,
            stockStatus: 'out_of_stock',
          ),
        ]),
      );

      expect(
        await tapRow(tester, sheet.result, 'Discontinued Runner'),
        isNull,
        reason: 'the merchant declared this one out of stock and the quantity column is not '
            'maintained for untracked products, so 99 is not evidence of anything',
      );
    });

    testWidgets('on_backorder stays selectable', (tester) async {
      final sheet = await openPicker(
        tester,
        page(<Map<String, Object?>>[
          row(
            id: 1,
            name: 'Backorder Runner',
            productStock: 0,
            trackStock: 0,
            stockStatus: 'on_backorder',
          ),
        ]),
      );

      expect(
        (await tapRow(tester, sheet.result, 'Backorder Runner'))?.id,
        1,
        reason: 'on_backorder is a sellable state on both surfaces and the picker already '
            'allowed it; this fix must not remove a capability',
      );
    });

    testWidgets('its pill shows no quantity, because the number is not maintained',
        (tester) async {
      await openPicker(
        tester,
        page(<Map<String, Object?>>[
          row(
            id: 1,
            name: 'Made To Order Runner',
            productStock: 0,
            trackStock: 0,
            stockStatus: 'in_stock',
          ),
        ]),
      );

      expect(
        find.textContaining('(0)'),
        findsNothing,
        reason: 'the row printed "In Stock (0)" for a product whose quantity column nobody '
            'maintains -- a number that looks authoritative and is not. The product list prints '
            '"Stock: -" for exactly this case (`product_widget.dart` stockText).',
      );
    });
  });

  group('a VARIANT product does not claim a quantity it cannot know', () {
    /// The parent's `product_stock` is not a variant product's stock, and the list endpoint does
    /// not send the `product_variants` rows that hold the real figures. The web prints
    /// "In Variant" in place of the price for exactly this reason.
    testWidgets('no parent quantity is shown', (tester) async {
      await openPicker(
        tester,
        page(<Map<String, Object?>>[
          row(
            id: 1,
            name: 'Variant Runner',
            productStock: 0,
            trackStock: 1,
            stockStatus: 'in_stock',
            variantProduct: 1,
          ),
        ]),
      );

      expect(
        find.textContaining('(0)'),
        findsNothing,
        reason: 'the parent row carries `product_stock: 0` for every variant product, so '
            'printing it told the merchant the product was empty when its variants may be full',
      );
    });

    /// A CAPABILITY THAT MUST SURVIVE. Today a variant product is selectable whenever its parent
    /// column says `in_stock`, which is the common case. Refusing variant products would remove
    /// a working path from the manual-order flow, which is not what `P4-F116` asks for.
    testWidgets('it is still selectable', (tester) async {
      final sheet = await openPicker(
        tester,
        page(<Map<String, Object?>>[
          row(
            id: 1,
            name: 'Variant Runner',
            productStock: 0,
            trackStock: 1,
            stockStatus: 'in_stock',
            variantProduct: 1,
          ),
        ]),
      );

      expect(
        (await tapRow(tester, sheet.result, 'Variant Runner'))?.id,
        1,
        reason: 'the app cannot tell whether a variant product has stock, so refusing it would '
            'remove a working capability on a guess. The quantity claim is the defect, not the '
            'selectability.',
      );
    });
  });
}
