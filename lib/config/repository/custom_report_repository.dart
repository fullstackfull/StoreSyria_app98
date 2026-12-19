import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `ANA-003` — the custom-report DEFINITIONS journey, the admin-API twin of the web
/// `analytics/reports` screen. `GET api/admin/analytics-custom-reports` lists this store's saved
/// definitions plus the closed vocabulary; `POST` saves or replaces one; `DELETE` removes one by
/// name. The server resolves the store from the principal, so this client sends NO `store_id` of its
/// own for isolation — only the selecting `store_id` and `lang` on the query, the app's convention.
///
/// A definition is METADATA (one grouping, one-to-five measures, an optional order-state filter and
/// a name): no figure is computed and no money travels. The report NAME on DELETE rides the QUERY as
/// an URL-encoded component rather than a path segment — a merchant-typed name may hold a slash, a
/// question mark or Arabic letters, and the server reads it with `$request->input('name')`, which
/// reads the query as well as the body, so a body-less DELETE still reaches it.
class CustomReportRepository {
  /// THE SAVED DEFINITIONS AND THE VOCABULARY, in one read.
  Future<Result<Map<String, dynamic>>> library() {
    final String endPoint =
        '${API.analyticsCustomReportsUrl}${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// SAVE OR REPLACE a definition. [body] is the value object's own shape
  /// (`{name, dimension, measures, order_state?}`); re-posting a name replaces it, the web twin's
  /// contract.
  Future<Result<Map<String, dynamic>>> save(Map<String, dynamic> body) {
    final String endPoint =
        '${API.analyticsCustomReportsUrl}${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.postRequest(endPoint, body);
  }

  /// DELETE a definition by name. The name is URL-encoded onto the query; resolution is inside the
  /// principal's own store, so a name belonging to another store deletes nothing.
  Future<Result<Map<String, dynamic>>> remove(String name) {
    final String encoded = Uri.encodeQueryComponent(name);
    final String endPoint =
        '${API.analyticsCustomReportsUrl}${API.storeIdUrl}${Prefs.getStoreID()}'
        '&lang=${_lang()}&name=$encoded';

    return NetworkHttps.deleteRequest(endPoint);
  }

  /// RUN a saved definition by name over the default window. The name is URL-encoded onto the query;
  /// the server resolves it inside the principal's own store and computes the result. Money comes
  /// back as composed strings and counts as integers.
  Future<Result<Map<String, dynamic>>> run(String name) {
    final String encoded = Uri.encodeQueryComponent(name);
    final String endPoint =
        '${API.analyticsCustomReportRunUrl}${API.storeIdUrl}${Prefs.getStoreID()}'
        '&lang=${_lang()}&report=$encoded';

    return NetworkHttps.getRequest(endPoint);
  }

  String _lang() => Get.locale?.languageCode ?? 'en';
}
