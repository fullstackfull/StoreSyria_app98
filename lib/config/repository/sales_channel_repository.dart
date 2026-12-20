import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `CHAN-001` — the sales-channel list read door, which this app had no client for.
///
/// -----------------------------------------------------------------------------------------------
/// A GET THAT SENDS NO STORE ID
/// -----------------------------------------------------------------------------------------------
///
/// `SalesChannelApiController::index` resolves the store from the signed-in principal through
/// `MerchantChannelAccess`, never from request input, so this client sends no `store_id`. Every
/// channel write stays on the web panel behind `OperatorCatalogueWrite`.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// Only the refusal phrase is server-composed on this door, but the admin API still falls back to
/// the merchant's stored language then the application default without a `lang`. The app knows which
/// language it renders in, so it says.
class SalesChannelRepository {
  /// This store's registered channels, their sync state, and the ledger of external orders claimed.
  Future<Result<Map<String, dynamic>>> salesChannels() {
    // ONE TRACEABLE ENDPOINT EXPRESSION, THIS APP'S OWN IDIOM: the endpoint-call-site census resolves
    // a bare identifier back to its nearest preceding `API.` assignment.
    String endPoint = '${API.salesChannelsUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
