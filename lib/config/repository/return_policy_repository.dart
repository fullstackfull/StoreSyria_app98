import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `RET-02` — the return-window read door, which this app had no client for.
///
/// -----------------------------------------------------------------------------------------------
/// A GET THAT SENDS NO STORE ID
/// -----------------------------------------------------------------------------------------------
///
/// `ReturnPolicyApiController::index` resolves the store from the signed-in principal, never from
/// request input, so this client sends no `store_id`. The web panel is the one that WRITES the
/// figure; this door only reads it.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// Only the refusal phrase is server-composed on this door, but the admin API still falls back to the
/// merchant's stored language then the application default without a `lang`, so a merchant reading
/// this app in Arabic while their account carries no language would be handed an English refusal. The
/// app knows which language it renders in, so it says.
class ReturnPolicyRepository {
  /// The store's return window and the statutory carve-out, as the one authority reports them.
  Future<Result<Map<String, dynamic>>> returnPolicy() {
    // ONE TRACEABLE ENDPOINT EXPRESSION, THIS APP'S OWN IDIOM: the endpoint-call-site census resolves
    // a bare identifier back to its nearest preceding `API.` assignment, so a path this repository
    // alone knew would be a route the server could rename with every test green.
    String endPoint = '${API.returnPolicyUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// SET the store's return window — `POST api/admin/return-policy`
  /// (`ReturnPolicyApiController::update`), the write twin of the web Refund-tab control
  /// (`ReturnPolicySettingController::update`). [days] is a whole number of calendar days the server
  /// validates as `0..365`; 0 is a legitimate window (the delivery day itself). The server resolves
  /// the store from the signed-in principal — never from request input — so no `store_id` is sent,
  /// and it answers the SAME envelope the read door does with `outcome: saved`, so the caller adopts
  /// the authoritative figure rather than echoing the posted value. It cannot remove the statutory
  /// carve-out and cannot move an order already placed; both are properties of the one authority.
  Future<Result<Map<String, dynamic>>> updateReturnWindow(int days) {
    // ONE TRACEABLE ENDPOINT EXPRESSION, this app's own idiom (`price_list_repository`): the endpoint
    // census credits only `API.` fields, so `lang` rides the query here exactly as the read does and
    // the write shares the read's own `API.returnPolicyUrl` constant — one path, two verbs.
    final String endPoint = '${API.returnPolicyUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.postRequest(endPoint, <String, dynamic>{'return_window_days': days});
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one. `en` is the fallback only because `Get.locale` is null
  /// before translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
