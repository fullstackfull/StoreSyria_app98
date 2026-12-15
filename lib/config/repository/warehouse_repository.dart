import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `INV-001` / `INV-002` — the two warehouse READ doors.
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
    final String endPoint = '${API.warehousesUrl}${API.storeIdUrl}'
        '${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// `GET api/admin/warehouses/stock`
  ///
  /// `page` is sent only when it is a later page, so the first request carries
  /// the same query string the server's own default produces and the two cannot
  /// disagree about which page is page one.
  Future<Result<Map<String, dynamic>>> stock({int? page, int? productId}) {
    String endPoint = '${API.warehouseStockUrl}${API.storeIdUrl}'
        '${Prefs.getStoreID()}&lang=${_lang()}';

    if (page != null && page > 1) {
      endPoint += '&page=$page';
    }

    if (productId != null && productId > 0) {
      endPoint += '${API.productIdUrl}$productId';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  String _lang() => Get.locale?.languageCode ?? 'en';
}
