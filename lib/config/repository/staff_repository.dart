import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `STAFF-001` — the merchant's own team roster, read-only. `GET api/admin/store-staff`, whose
/// controller resolves the store from the principal — so this client sends no `store_id` for
/// isolation, only the selecting `store_id` and `lang` on the query, and writes nothing (inviting
/// and editing stay on the web).
class StaffRepository {
  Future<Result<Map<String, dynamic>>> staff() {
    final String endPoint =
        '${API.storeStaffUrl}${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  String _lang() => Get.locale?.languageCode ?? 'en';
}
