import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `ROLE-001` — the tenant's roles and their permissions, read-only. `GET api/admin/store-roles`,
/// whose controller resolves the store from the principal — so this client sends no `store_id` for
/// isolation, only the selecting `store_id` and `lang` on the query, and writes nothing (creating
/// and editing a role stay on the web).
class StoreRoleRepository {
  Future<Result<Map<String, dynamic>>> roles() {
    final String endPoint =
        '${API.storeRolesUrl}${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  String _lang() => Get.locale?.languageCode ?? 'en';
}
