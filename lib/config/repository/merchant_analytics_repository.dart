import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `ANA-SUMMARY` — the merchant analytics headline read door, which this app had no client for.
///
/// -----------------------------------------------------------------------------------------------
/// A GET THAT SENDS NO STORE ID
/// -----------------------------------------------------------------------------------------------
///
/// `MerchantAnalyticsSummaryApiController::index` resolves the store from the signed-in principal
/// through `AdminApiStore::forPrincipal`, never from request input, so this client sends no
/// `store_id`. The money tiles stay on the web dashboard; this door reads only the operational KPIs.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` ALWAYS, `ss_period` ONLY WHEN CHOSEN
/// -----------------------------------------------------------------------------------------------
///
/// The admin API never runs `SetLocate`, so the app says which language it renders in; the server
/// validates it and falls back on its own. The period is OPT-IN: a request that carries no
/// `ss_period` gets the dashboard's default window, so the app sends one only when the merchant
/// chose it.
class MerchantAnalyticsRepository {
  /// This store's headline operational KPIs. [period] is an `AnalyticsPeriod` key (e.g.
  /// `last_30_days`); null means the server's default window.
  Future<Result<Map<String, dynamic>>> merchantAnalytics({String? period}) {
    // ONE TRACEABLE ENDPOINT EXPRESSION, THIS APP'S OWN IDIOM: the endpoint-call-site census resolves
    // a bare identifier back to its nearest preceding `API.` assignment.
    String endPoint = '${API.merchantAnalyticsUrl}${API.langUrl}${_lang()}';

    if (period != null && period.isNotEmpty) {
      endPoint += '&ss_period=$period';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
