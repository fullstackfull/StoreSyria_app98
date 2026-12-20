import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `MKT-004` — the static-segment member doors, which this app had no client for.
///
/// `GET customer-segments/{id}/members` (list), `POST` the same URI (add, `customer_id` in the body)
/// and `DELETE customer-segments/{id}/members/{customer}` (remove). The server resolves the store
/// from the principal, so this client sends NO `store_id` of its own for isolation — only the
/// selecting `store_id` and `lang` on the query, the app's convention. The segment and customer ids
/// go in the PATH (or, for add, the customer id in the BODY), never anywhere the server reads as a
/// tenant selector.
class SegmentMemberRepository {
  /// THE SEGMENT'S MEMBERS, paginated at the server's own page size.
  Future<Result<Map<String, dynamic>>> members(int segmentId, {int page = 1}) {
    final String id = segmentId.toString();

    String endPoint =
        '${API.customerSegmentMembersUrl.replaceFirst('{segment}', id)}'
        '${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    if (page > 1) {
      endPoint += '${API.andPageUrl}$page';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  /// ADD a customer to the segment. The customer id rides the BODY, which the server resolves inside
  /// the store; a body value cannot select a tenant.
  Future<Result<Map<String, dynamic>>> addMember(int segmentId, int customerId) {
    final String id = segmentId.toString();

    String endPoint =
        '${API.customerSegmentMembersUrl.replaceFirst('{segment}', id)}'
        '${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.postRequest(endPoint, <String, dynamic>{'customer_id': customerId});
  }

  /// REMOVE a customer from the segment. Both ids are PATH placeholders.
  Future<Result<Map<String, dynamic>>> removeMember(int segmentId, int customerId) {
    String endPoint = API.customerSegmentMemberUrl
        .replaceFirst('{segment}', segmentId.toString())
        .replaceFirst('{customer}', customerId.toString());

    endPoint += '${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.deleteRequest(endPoint);
  }

  String _lang() => Get.locale?.languageCode ?? 'en';
}
