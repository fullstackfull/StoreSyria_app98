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

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one. `en` is the fallback only because `Get.locale` is null
  /// before translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
