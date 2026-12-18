import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `ORD-009` — the "needs follow-up" centre read door, which this app had no client for.
///
/// -----------------------------------------------------------------------------------------------
/// A GET THAT SENDS NO STORE ID
/// -----------------------------------------------------------------------------------------------
///
/// `OrderFollowUpApiController::index` resolves the store from the signed-in principal, never from
/// request input, so this client sends no `store_id`. `page`/`per_page` page the list; the server
/// clamps `per_page` to its own bounds.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// The reason HEADINGS and the one-line GUIDANCE are composed SERVER-SIDE. Without `lang` the handler
/// falls back to the merchant's stored language and then the application default, so a merchant
/// reading this app in Arabic while their account carries no language would be handed English
/// sentences inside an Arabic screen. The app knows which language it renders in, so it says.
class OrderFollowUpRepository {
  /// The follow-up centre, oldest first, every reason travelling with its heading and next step.
  ///
  /// [page] is the 1-based page; [perPage] bounds it (the server clamps to its own range).
  Future<Result<Map<String, dynamic>>> followUp({int? page, int? perPage}) {
    // ONE TRACEABLE ENDPOINT EXPRESSION, THEN `+=`, THIS APP'S OWN IDIOM: the endpoint-call-site
    // census resolves a bare identifier back to its nearest preceding `API.` assignment, so a path
    // this repository alone knew would be a route the server could rename with every test green.
    String endPoint = '${API.orderFollowUpUrl}${API.langUrl}${_lang()}';

    if (page != null && page > 0) {
      endPoint += '&page=$page';
    }

    if (perPage != null && perPage > 0) {
      endPoint += '&per_page=$perPage';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one. `en` is the fallback only because `Get.locale` is
  /// null before translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
