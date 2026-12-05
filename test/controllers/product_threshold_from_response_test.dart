import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/home_controller/cahe.dart';
import 'package:store_go_app/core/controller/home_controller/store_change_service.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/utils/prefer.dart';

import '../support/screen_harness.dart';

/// `P2-07-10` / `P4-F116` — THE PER-STORE OUT-OF-STOCK THRESHOLD WAS READ FROM THE CACHE AND
/// NEVER FROM THE RESPONSE, SO IT WAS 0 ON EVERY FIRST FETCH AND AFTER EVERY STORE SWITCH.
/// =================================================================================================
///
/// FOUND BY DRIVING, NOT BY READING. `test/ui/manual_order_picker_stock_test.dart` has a case
/// asserting that a store which set its threshold to 5 does not have 5 units offered for a manual
/// order. That case stayed red after the picker itself was fixed, and the reason was one line
/// away from the picker: `ProductController.getProductData()` builds a `ProductModel` from the
/// response and lifts `currency_symbol` off it —
///
///     currencySymbol.value = productModel?.data?.currencySymbol ?? '';
///
/// — and lifts **nothing else**. `outOfStockThreshold` had exactly two writers: a read of the
/// GetStorage cache in `_loadCachedProducts()` at `onInit`, and two resets to 0.
///
/// -------------------------------------------------------------------------------------------------
/// WHY THAT IS A DEFECT AND NOT A LATENCY DETAIL. `ProductModelData` already parses the key and
/// `products_screen.dart` already passes `productController.outOfStockThreshold.value` into the
/// list card, so the whole of `P2-07-10`'s threshold limb was wired — except that on the paths
/// that matter the value was never anything but 0:
///
///   * **A fresh install, or any launch after a logout clears storage.** No cache, so the first
///     catalogue a merchant ever sees compares against 0.
///   * **Immediately after a store switch**, which is the worst case because it is exactly when
///     the threshold changes. `resetForStoreChange()` calls `CacheService.clear(...)` and then
///     `getProductData(1)`, so the only source left is the response the fix now reads.
///
/// A store with a threshold of 5 was therefore told "In Stock" for 5 units while the web said
/// "Out of stock" — the same disagreement `P2-07-10` was raised to end, surviving inside the fix
/// for it. 0 is also the setting's own default, which is why this was invisible: it is correct
/// for every store that never changed the setting.
///
/// -------------------------------------------------------------------------------------------------
/// This file drives the real controller against the real repository with the stub answering, so it
/// measures the wiring and not a model factory. The cache case is a PREMISE: it says which half
/// was already working, so the next reader can tell that the fix is one assignment and not a
/// rewrite.
void main() {
  /// `ProductRepository.getProductData` reads `Prefs.getStoreID()`, which dereferences
  /// `getStorage!` — so without the harness's GetStorage initialisation this file throws
  /// "Null check operator used on a null value" from inside the repository and every case fails
  /// for a reason that has nothing to do with the threshold. Measured.
  setUpAll(() async {
    await initScreenHarness();
    Prefs.setStoreID('1');
  });
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Map<String, Object?> page({Object? threshold}) => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'currency_symbol': r'$',
          if (threshold != null) 'out_of_stock_threshold': threshold,
          'current_page': 1,
          'last_page': 1,
          'per_page': 10,
          'total': 1,
          'data': <Object?>[
            <String, Object?>{
              'id': 1,
              'name': 'Threshold Runner',
              'product_code': 'SS-1',
              'price': 100,
              'final_price': 100,
              'product_stock': 5,
              'track_stock': 1,
              'status': 1,
              'is_active': 1,
              'variant_product': 0,
              'stock_status': 'in_stock',
            },
          ],
        },
      };

  Future<ProductController> fetch(Map<String, Object?> body) async {
    final ApiStub api = ApiStub()..on('productlist', body);
    final controller = ProductController();

    await runWithApi(api, () => controller.getProductData(1));

    expect(
      api.sawRequestFor('productlist'),
      isTrue,
      reason: 'the controller never asked the stub for productlist, so the assertion below would '
          'be reading the field\'s initial value rather than what a response did to it. '
          'Recorded calls: ${api.calls}',
    );

    return controller;
  }

  /// THE DEFECT.
  test('a live response carries the threshold onto the controller', () async {
    final controller = await fetch(page(threshold: 5));

    expect(
      controller.outOfStockThreshold.value,
      5,
      reason: 'getProductData lifted `currency_symbol` off the parsed response and dropped '
          '`out_of_stock_threshold`, so a store that set its threshold to 5 compared against 0 '
          'on every fetch -- and the product list and the manual-order picker both read this '
          'field',
    );
  });

  /// THE PREMISE, so the diagnosis above is not taken on trust rather than asserted twice: the
  /// CACHE limb was never the broken one. This drives it for real — a page written to GetStorage
  /// under the controller's own cache key, then read back by `onInit` — which is why the defect
  /// survived: from the second launch onward the field was right.
  ///
  /// It also pins the half a careless fix would break. Moving the assignment into
  /// `_loadCachedProducts()` only, or replacing that read, would put the first launch back where
  /// it was.
  test('the cache limb was already populating it, and still does', () async {
    await CacheService.save('home_product_list_data', page(threshold: 7));

    // `onInit` registers with `StoreChangeService.instance`, which is a `Get.find`. `pumpScreen`
    // puts it for the widget cases; a bare `Get.put` of the controller does not, so without this
    // the case fails on a missing dependency and never reaches the cache at all.
    Get.put(StoreChangeService());

    final controller = Get.put(ProductController());

    expect(
      controller.outOfStockThreshold.value,
      7,
      reason: 'the cached-response limb is the one that already worked; if this fails the fix '
          'has moved the threshold read instead of adding one, and a returning merchant now '
          'waits for the network to find out what their own setting is',
    );
  });

  /// THE FALLBACK IS THE SETTING'S OWN DEFAULT, documented on the field and in
  /// `stock_state.dart`: an older server that does not send the key must behave exactly as it
  /// always did rather than refusing stock.
  test('a server that does not send the key leaves it at 0', () async {
    final controller = await fetch(page());

    expect(
      controller.outOfStockThreshold.value,
      0,
      reason: '0 is this setting\'s own default, so an older server must keep behaving as it did',
    );
  });

  /// A NON-NUMERIC VALUE MUST NOT TAKE THE FIELD WITH IT. `ProductModelData` parses this key
  /// defensively (`is num` then `int.tryParse`) precisely because the server composes settings
  /// from a string-keyed store, so a `"5"` and a `null` both reach it in practice.
  test('a stringly-typed threshold is still honoured', () async {
    final controller = await fetch(page(threshold: '5'));

    expect(controller.outOfStockThreshold.value, 5);
  });

  test('an unparseable threshold falls back to 0 rather than throwing', () async {
    final controller = await fetch(page(threshold: 'none'));

    expect(controller.outOfStockThreshold.value, 0);
  });
}
