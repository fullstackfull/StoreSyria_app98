import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `INV-001` / `INV-002` / `INV-003` — the warehouse doors: two reads and two
/// writes.
///
/// THE PATH IS ONE TRACEABLE EXPRESSION, THEN `+=`, which is this app's own
/// idiom (`stock_hold_repository`, `order_repository`) and not a style choice:
/// `endpoint_call_site_census_test` enumerates the SAFE set rather than hunting
/// for dangerous spellings, so a call site passes only when its endpoint
/// expression resolves to `API.` fields and contributes no path text of its own.
/// A path assembled in a `StringBuffer` is an expression that resolver cannot
/// trace, and a path only this repository knows about is a route the server can
/// rename with every test in both repositories green and the failure landing on
/// an installed phone.
///
/// THE STORE ID TRAVELS AND IS NOT THE TENANT CHECK. `AdminApiStore` selects
/// among the PRINCIPAL's own stores only, so this value narrows a choice the
/// server has already bounded — a predicate built from caller input is not a
/// tenant check, it only compares the caller's own two values.
class WarehouseRepository {
  /// `GET api/admin/warehouses`
  Future<Result<Map<String, dynamic>>> warehouses() {
    final String endPoint =
        '${API.warehousesUrl}${API.storeIdUrl}'
        '${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// `GET api/admin/warehouses/stock`
  ///
  /// `page` is sent only when it is a later page, so the first request carries
  /// the same query string the server's own default produces and the two cannot
  /// disagree about which page is page one.
  Future<Result<Map<String, dynamic>>> stock({int? page, int? productId}) {
    String endPoint =
        '${API.warehouseStockUrl}${API.storeIdUrl}'
        '${Prefs.getStoreID()}&lang=${_lang()}';

    if (page != null && page > 1) {
      endPoint += '&page=$page';
    }

    if (productId != null && productId > 0) {
      endPoint += '${API.productIdUrl}$productId';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  /// `POST api/admin/warehouses/stock/{product}` — SET how many of this product
  /// sit in one warehouse.
  ///
  /// **`quantity: 0` IS A REAL OPERATION AND NOT A MISSING VALUE.** It clears the
  /// allocation and the server answers `status: 1`; the door parses with
  /// `FILTER_VALIDATE_INT` rather than the coercion its READ siblings use,
  /// precisely so that a merchant emptying a shelf is not told *"that is not a
  /// figure"*. So this method must not drop a zero on the client side either.
  ///
  /// `variantId` of `0` means the product itself, which is every simple product.
  /// A NEGATIVE IS NOT SENT: the server refuses it rather than silently writing
  /// the product's own dimension, and a client that clamped it here would hide a
  /// refusal the merchant needs to see.
  Future<Result<Map<String, dynamic>>> allocate({
    required int productId,
    required int warehouseId,
    required int quantity,
    int variantId = 0,
  }) {
    final String path =
        '${API.warehouseAllocateUrl.replaceFirst('{product}', productId.toString())}'
        '${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.postRequest(path, <String, dynamic>{
      'warehouse_id': warehouseId,
      'quantity': quantity,
      'variant_id': variantId,
    });
  }

  /// `POST api/admin/warehouses/transfer/{product}` — MOVE units between two of
  /// this store's warehouses.
  ///
  /// A MOVE AND NOT TWO SETS. The server does both legs in one transaction and
  /// preserves the product's total by construction; two `allocate` calls from
  /// here would be two requests with nothing between them, so a failure after
  /// the first would leave the units in neither place.
  ///
  /// THE DEFAULT WAREHOUSE IS A LEGITIMATE SOURCE AND DESTINATION HERE, which is
  /// the one way this door differs from [allocate]: that one refuses the default
  /// because its figure is the derived remainder and a stored row for it would
  /// sit inside the sum that derives it; a move needs no row of its own.
  Future<Result<Map<String, dynamic>>> transfer({
    required int productId,
    required int fromWarehouseId,
    required int toWarehouseId,
    required int quantity,
    int variantId = 0,
  }) {
    final String path =
        '${API.warehouseTransferUrl.replaceFirst('{product}', productId.toString())}'
        '${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.postRequest(path, <String, dynamic>{
      'from_warehouse_id': fromWarehouseId,
      'to_warehouse_id': toWarehouseId,
      'quantity': quantity,
      'variant_id': variantId,
    });
  }

  String _lang() => Get.locale?.languageCode ?? 'en';
}
