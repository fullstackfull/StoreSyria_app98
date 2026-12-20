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

  /// `POST api/admin/warehouses` — CREATE a warehouse (a PLACE).
  ///
  /// THE PLACE, NOT THE STOCK. [allocate] and [transfer] move units; this adds
  /// the building they move between. The server makes a store's FIRST warehouse
  /// its default whether [isDefault] asks or not — a store with allocations and
  /// no default would have nowhere for the derived remainder to live — so the
  /// flag is PASSED THROUGH and the server decides, exactly as the web form does.
  ///
  /// `isActive` IS SENT EXPLICITLY on every call, because the server reads the
  /// key's PRESENCE to decide service state and an unchecked box posts nothing;
  /// sending the bool makes the intent unambiguous. `code` and `address` are sent
  /// only when they carry text, so a blank field is `null` and not `''`.
  Future<Result<Map<String, dynamic>>> createWarehouse({
    required String name,
    String? code,
    String? address,
    int priority = 0,
    bool isActive = true,
    bool isDefault = false,
  }) {
    final String endPoint =
        '${API.warehousesUrl}${API.storeIdUrl}'
        '${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.postRequest(endPoint, _placeBody(
      name: name,
      code: code,
      address: address,
      priority: priority,
      isActive: isActive,
      isDefault: isDefault,
    ));
  }

  /// `POST api/admin/warehouses/{warehouse}` — RENAME / re-flag a warehouse.
  ///
  /// A POST AND NOT A PUT, the `api/admin` write convention. The route id is the
  /// sole authority on WHICH warehouse; nothing posts an id in the body. The
  /// server never reassigns a row's store and never clears the last default
  /// without a successor, so a merchant who wants a different default promotes
  /// the OTHER warehouse — which is why [isDefault] is only ever sent as true.
  Future<Result<Map<String, dynamic>>> updateWarehouse({
    required int warehouseId,
    required String name,
    String? code,
    String? address,
    int priority = 0,
    bool isActive = true,
    bool isDefault = false,
  }) {
    final String endPoint =
        '${API.warehousePlaceUrl.replaceFirst('{warehouse}', warehouseId.toString())}'
        '${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.postRequest(endPoint, _placeBody(
      name: name,
      code: code,
      address: address,
      priority: priority,
      isActive: isActive,
      isDefault: isDefault,
    ));
  }

  /// `DELETE api/admin/warehouses/{warehouse}` — REMOVE a warehouse.
  ///
  /// A real `DELETE`, which the admin group already uses, and the store id rides
  /// on the query string because the delete carries no body. The server refuses
  /// the default while another warehouse exists (its figure is the derived
  /// remainder and would be homeless) and names that refusal in its own words.
  Future<Result<Map<String, dynamic>>> deleteWarehouse({
    required int warehouseId,
  }) {
    final String endPoint =
        '${API.warehousePlaceUrl.replaceFirst('{warehouse}', warehouseId.toString())}'
        '${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.deleteRequest(endPoint);
  }

  /// The body the two place writes share. `is_default` is sent only when true,
  /// because the server offers no way to CLEAR it (it would orphan the
  /// remainder); `is_active` is always sent, because its ABSENCE is how the
  /// server deactivates a place and a client must say which it means.
  Map<String, dynamic> _placeBody({
    required String name,
    required String? code,
    required String? address,
    required int priority,
    required bool isActive,
    required bool isDefault,
  }) {
    final Map<String, dynamic> body = <String, dynamic>{
      'name': name,
      'priority': priority,
      'is_active': isActive,
    };

    if (code != null && code.trim().isNotEmpty) {
      body['code'] = code.trim();
    }

    if (address != null && address.trim().isNotEmpty) {
      body['address'] = address.trim();
    }

    if (isDefault) {
      body['is_default'] = true;
    }

    return body;
  }

  String _lang() => Get.locale?.languageCode ?? 'en';
}
