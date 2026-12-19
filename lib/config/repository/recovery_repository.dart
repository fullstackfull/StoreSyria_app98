import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `MKT-007` — the recovery-queue read door, which this app had no client for at all.
///
/// -----------------------------------------------------------------------------------------------
/// A GET THAT SENDS NO STORE ID AND NO BODY
/// -----------------------------------------------------------------------------------------------
///
/// `RecoveryQueueApiController::index` resolves the store from the signed-in principal, never from
/// request input, so this client sends no `store_id`. It writes nothing — not a send, not a view
/// count, not a timestamp — so there is no body at all. `limit` and `offset` page the read and are
/// the only inputs.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// Every refusal sentence is composed SERVER-SIDE. Without `lang` the handler falls back to the
/// merchant's stored `users.language` and then the application default, so a merchant reading this
/// app in Arabic while their account carries no language would be handed English sentences inside an
/// Arabic screen. The app knows which language it is rendering in, so it says so.
class RecoveryRepository {
  /// THE STORE'S HELD RECOVERY CANDIDATES, NEWEST FIRST.
  ///
  /// [limit] and [offset] page the read; the server bounds [limit] to its own ceiling and clamps an
  /// out-of-range value to its default, so an unbounded page cannot be asked for.
  Future<Result<Map<String, dynamic>>> queue({int? limit, int? offset}) {
    // ONE TRACEABLE ENDPOINT EXPRESSION, THEN `+=`, THIS APP'S OWN IDIOM
    // (`order_repository`, `membership_tier_repository`): the endpoint-call-site census resolves a
    // bare identifier back to its nearest preceding assignment and credits only `API.` fields, so a
    // path this repository alone knows about would be a route the server could rename with every
    // test green and the failure landing on an installed phone.
    String endPoint = '${API.recoveryQueueUrl}${API.langUrl}${_lang()}';

    if (limit != null && limit > 0) {
      endPoint += '&limit=$limit';
    }
    if (offset != null && offset > 0) {
      endPoint += '&offset=$offset';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one, so a locale this installation has no file for costs
  /// nothing. `en` is the fallback only because `Get.locale` is null before translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
