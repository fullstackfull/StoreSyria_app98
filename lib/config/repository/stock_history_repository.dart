import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `INV-003` — one product's stock-movement history read door, which this app had no client for.
///
/// -----------------------------------------------------------------------------------------------
/// A GET THAT SENDS THE PRODUCT ID IN THE QUERY AND NO STORE ID
/// -----------------------------------------------------------------------------------------------
///
/// `InventoryApiController::history` resolves the store from the signed-in principal, never from
/// request input, so this client sends no `store_id`. The product id rides the query (`?product=`)
/// and the server reads the row without a store filter and compares `store_id` itself, so a product
/// id belonging to another store comes back as a refusal (`foreign_product`), never as history.
/// `limit` bounds the read; the server clamps it to [1, 200].
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// The refusal sentences are composed SERVER-SIDE. Without `lang` the handler falls back to the
/// merchant's stored language and then the application default, so a merchant reading this app in
/// Arabic while their account carries no language would be handed English sentences inside an Arabic
/// screen. The app knows which language it renders in, so it says.
class StockHistoryRepository {
  /// ONE PRODUCT'S HISTORY, newest first, movements and corrections interleaved.
  ///
  /// [productId] is the product whose history to read; [limit] bounds the read (the server clamps it
  /// to its own bounds).
  Future<Result<Map<String, dynamic>>> stockHistory(int productId, {int? limit}) {
    // ONE TRACEABLE ENDPOINT EXPRESSION, THEN `+=`, THIS APP'S OWN IDIOM: the endpoint-call-site
    // census resolves a bare identifier back to its nearest preceding `API.` assignment, so a path
    // this repository alone knew would be a route the server could rename with every test green.
    String endPoint = '${API.inventoryHistoryUrl}${API.langUrl}${_lang()}';

    endPoint += '&product=$productId';

    if (limit != null && limit > 0) {
      endPoint += '&limit=$limit';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one. `en` is the fallback only because `Get.locale` is
  /// null before translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
