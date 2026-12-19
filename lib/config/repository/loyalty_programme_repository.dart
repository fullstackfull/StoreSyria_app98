import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `MKT-005(a)` — the first-party loyalty-programme read door, which this app had no client for.
///
/// NOT the legacy `LoyaltyRepository` (that targets the VENDORED reward-club settings at
/// `/loyalitysetting` and POSTs a caller-supplied `store_id`). This reads `GET
/// api/admin/loyalty-programme`, whose `LoyaltyProgrammeApiController::index` resolves the store from
/// the signed-in principal — so this client sends NO `store_id`, takes no id of any kind, and writes
/// nothing (there is no body). `lang` is the only input, for the reason every admin-API reader in
/// this app sends it: the admin API never runs `SetLocate`, so a refusal sentence composed
/// server-side would otherwise fall back to the merchant's stored language and land English text in
/// an Arabic screen.
class LoyaltyProgrammeRepository {
  /// THE STORE'S LOYALTY PROGRAMME: the merchant's rules and a summary of what the programme has done.
  Future<Result<Map<String, dynamic>>> loyaltyProgramme() {
    // ONE TRACEABLE ENDPOINT EXPRESSION, THEN `+=`, this app's own idiom
    // (`shipping_zone_repository`, `store_market_repository`): the endpoint-call-site census resolves
    // a bare identifier back to its nearest preceding assignment and credits only `API.` fields, so a
    // path this repository alone knew about would be a route the server could rename with CI green.
    String endPoint = '${API.loyaltyProgrammeUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one. `en` is the fallback only because `Get.locale` is null
  /// before translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
