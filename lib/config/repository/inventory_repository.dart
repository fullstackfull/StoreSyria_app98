import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `INV-002` / `INV-009` — the stock-levels catalogue read door, which this app had no client for.
///
/// -----------------------------------------------------------------------------------------------
/// A GET THAT SENDS NO STORE ID AND NO BODY
/// -----------------------------------------------------------------------------------------------
///
/// `InventoryApiController::index` resolves the store from the signed-in principal, never from
/// request input, so this client sends no `store_id`. It writes nothing, so there is no body.
/// `per_page` and `page` page the read and are the only inputs; the server clamps `per_page` to
/// [1, 50] and floors `page` at 1, so an unbounded page cannot be asked for.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// The refusal sentences and the over-committed sentence are composed SERVER-SIDE. Without `lang` the
/// handler falls back to the merchant's stored `users.language` and then the application default, so
/// a merchant reading this app in Arabic while their account carries no language would be handed
/// English sentences inside an Arabic screen. The app knows which language it renders in, so it says.
class InventoryRepository {
  /// THE STORE'S STOCK-LEVELS CATALOGUE, ordered by name.
  ///
  /// [perPage] and [page] page the read; the server clamps [perPage] to its own bounds and floors
  /// [page] at 1, so an unbounded page cannot be asked for.
  Future<Result<Map<String, dynamic>>> inventory({int? perPage, int? page}) {
    // ONE TRACEABLE ENDPOINT EXPRESSION, THEN `+=`, THIS APP'S OWN IDIOM
    // (`price_list_repository`, `store_market_repository`): the endpoint-call-site census resolves a
    // bare identifier back to its nearest preceding assignment and credits only `API.` fields, so a
    // path this repository alone knows about would be a route the server could rename with every
    // test green and the failure landing on an installed phone.
    String endPoint = '${API.inventoryUrl}${API.langUrl}${_lang()}';

    if (perPage != null && perPage > 0) {
      endPoint += '&per_page=$perPage';
    }
    if (page != null && page > 0) {
      endPoint += '&page=$page';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one, so a locale this installation has no file for costs
  /// nothing. `en` is the fallback only because `Get.locale` is null before translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
