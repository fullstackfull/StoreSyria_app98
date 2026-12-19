import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `PRICE-002(b)` — the price-lists read door, which this app had no client for at all.
///
/// -----------------------------------------------------------------------------------------------
/// A GET THAT SENDS NO STORE ID AND NO BODY
/// -----------------------------------------------------------------------------------------------
///
/// `PriceListApiController::index` resolves the store from the signed-in principal, never from
/// request input, so this client sends no `store_id` — and it sends no `market_id` and no segment id
/// either, which is the property the server's PRICE-002 boundary protects: the caller cannot steer
/// which rows or market a basket is priced in. It writes nothing and re-prices nothing, so there is
/// no body at all. `per_page` and `page` page the read and are the only inputs; the server clamps
/// `per_page` to [1, 100] and floors `page` at 1.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// Every refusal sentence is composed SERVER-SIDE. Without `lang` the handler falls back to the
/// merchant's stored `users.language` and then the application default, so a merchant reading this
/// app in Arabic while their account carries no language would be handed English sentences inside an
/// Arabic screen. The app knows which language it is rendering in, so it says so.
class PriceListRepository {
  /// THE STORE'S CONFIGURED PRICE-LIST ROWS, newest first.
  ///
  /// [perPage] and [page] page the read; the server clamps [perPage] to its own bounds and floors
  /// [page] at 1, so an unbounded page cannot be asked for.
  Future<Result<Map<String, dynamic>>> priceLists({int? perPage, int? page}) {
    // ONE TRACEABLE ENDPOINT EXPRESSION, THEN `+=`, THIS APP'S OWN IDIOM
    // (`backorder_policy_repository`, `recovery_repository`): the endpoint-call-site census resolves
    // a bare identifier back to its nearest preceding assignment and credits only `API.` fields, so
    // a path this repository alone knows about would be a route the server could rename with every
    // test green and the failure landing on an installed phone.
    String endPoint = '${API.priceListsUrl}${API.langUrl}${_lang()}';

    if (perPage != null && perPage > 0) {
      endPoint += '&per_page=$perPage';
    }
    if (page != null && page > 0) {
      endPoint += '&page=$page';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  /// CREATE a price-list row — `POST api/admin/price-lists` (`PriceListApiController::store`), the
  /// write twin of the web `PriceListController::store`. [productId] must be one of the store's own
  /// products and [unitPrice] must be greater than zero; the server rounds it to 2 dp. [marketId] is
  /// sent only when the merchant chose a market, so an omitted market means "every market". The
  /// customer segment is NOT set here — the admin API exposes no segment catalogue, so a row created
  /// in the app applies to every customer; segment targeting stays on the web panel. The server
  /// resolves the store from the principal, so no store id is sent.
  Future<Result<Map<String, dynamic>>> createPriceList({
    required int productId,
    required String unitPrice,
    int? marketId,
    required int priority,
    required bool isActive,
  }) {
    // ONE TRACEABLE ENDPOINT EXPRESSION (`API.` field + `+=`), this app's own idiom: the endpoint
    // census credits only `API.` fields, so `lang` rides the query here exactly as the read does.
    final String endPoint = '${API.priceListsUrl}${API.langUrl}${_lang()}';

    final Map<String, dynamic> body = <String, dynamic>{
      'product_id': productId,
      'unit_price': unitPrice,
      'priority': priority,
      'is_active': isActive ? 1 : 0,
    };
    if (marketId != null) {
      body['market_id'] = marketId;
    }

    return NetworkHttps.postRequest(endPoint, body);
  }

  /// RE-PRICE / RE-TARGET a row — `POST api/admin/price-lists/{priceList}`
  /// (`PriceListApiController::update`), the write twin of the web `PriceListController::update`. The
  /// web handler changes only the price, market, priority and active flag — never the product or
  /// segment — so this does the same.
  ///
  /// [marketId] IS ALWAYS PRESENT IN THE BODY, and that is deliberate: the server reads the key with
  /// `has()`, so a present key (even the empty string for "every market") CLEARS the market, while an
  /// absent key would leave it alone. Passing null here posts an empty string, which the merchant
  /// reads as "every market"; the server's `false` sentinel distinguishes that from "untouched". The
  /// shipped app always sends the field, so the merchant's choice always takes effect.
  Future<Result<Map<String, dynamic>>> updatePriceList({
    required int id,
    required String unitPrice,
    required int? marketId,
    required int priority,
    required bool isActive,
  }) {
    final String endPoint =
        '${API.priceListRowUrl.replaceFirst('{priceList}', '$id')}${API.langUrl}${_lang()}';

    final Map<String, dynamic> body = <String, dynamic>{
      'unit_price': unitPrice,
      // Always present: the empty string is "every market" and clears it; a real id targets it.
      'market_id': marketId ?? '',
      'priority': priority,
      'is_active': isActive ? 1 : 0,
    };

    return NetworkHttps.postRequest(endPoint, body);
  }

  /// REMOVE a row — `DELETE api/admin/price-lists/{priceList}` (`PriceListApiController::destroy`).
  /// The id is the path segment; the server's `where('store_id', ...)` is the whole tenancy control,
  /// so a foreign or missing id removes nothing and comes back "not found", never success.
  Future<Result<Map<String, dynamic>>> deletePriceList({required int id}) {
    final String endPoint =
        '${API.priceListRowUrl.replaceFirst('{priceList}', '$id')}${API.langUrl}${_lang()}';

    return NetworkHttps.deleteRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one, so a locale this installation has no file for costs
  /// nothing. `en` is the fallback only because `Get.locale` is null before translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
