import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `MKT-005(a)` — the first-party referral-programme read door, the sibling of
/// `LoyaltyProgrammeRepository`.
///
/// This reads `GET api/admin/referral-programme`, whose `ReferralProgrammeApiController::index`
/// resolves the store from the signed-in principal — so this client sends NO `store_id`, takes no id
/// of any kind, and writes nothing (there is no body). `lang` is the only input, for the reason every
/// admin-API reader in this app sends it: the admin API never runs `SetLocate`, so a refusal sentence
/// composed server-side would otherwise fall back to the merchant's stored language and land English
/// text in an Arabic screen.
class ReferralProgrammeRepository {
  /// THE STORE'S REFERRAL PROGRAMME: the rule the plan sets and a summary of what it has done.
  Future<Result<Map<String, dynamic>>> referralProgramme() {
    // ONE TRACEABLE ENDPOINT EXPRESSION, THEN `+=`, this app's own idiom
    // (`loyalty_programme_repository`, `store_market_repository`): the endpoint-call-site census
    // resolves a bare identifier back to its nearest preceding assignment and credits only `API.`
    // fields, so a path this repository alone knew about would be a route the server could rename
    // with CI green.
    String endPoint = '${API.referralProgrammeUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one. `en` is the fallback only because `Get.locale` is null
  /// before translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
