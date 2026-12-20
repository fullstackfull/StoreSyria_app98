import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `MKT-camp` — the marketing-campaigns list read door, the sibling of the loyalty/referral
/// repositories. `GET api/admin/marketing-campaigns`, whose controller resolves the store from the
/// principal — so this client sends no `store_id` for isolation, only the selecting `store_id` and
/// `lang` on the query, and writes nothing (the app LISTS; sending stays on the web).
class CampaignRepository {
  Future<Result<Map<String, dynamic>>> campaigns({int page = 1}) {
    String endPoint = '${API.marketingCampaignsUrl}${API.storeIdUrl}'
        '${Prefs.getStoreID()}&lang=${_lang()}';

    if (page > 1) {
      endPoint += '${API.andPageUrl}$page';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  String _lang() => Get.locale?.languageCode ?? 'en';
}
