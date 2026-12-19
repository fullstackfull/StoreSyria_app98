import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `MKT-005` / `GAP-191` — the two membership-tier doors, which this app had no client for at all.
///
/// -----------------------------------------------------------------------------------------------
/// BOTH ARE GETs AND BOTH READ EVERYTHING FROM THE QUERY STRING
/// -----------------------------------------------------------------------------------------------
///
/// `CustomerSegmentTierApiController` reads `store_id` and `page` with `$request->query(...)`, so a
/// value in a posted body would select nothing. Neither door writes anything — not the tier, not a
/// view count, not a timestamp — so there is no body to send at all.
///
/// -----------------------------------------------------------------------------------------------
/// THE SEGMENT ID GOES IN THE **PATH** AND NOWHERE ELSE
/// -----------------------------------------------------------------------------------------------
///
/// The server reads `{id}` as a METHOD ARGUMENT precisely because `Request::__get` reads `all()`
/// BEFORE route parameters — a query key of the same name would otherwise win, and the handler would
/// authorise one row while answering for another. This client gives it no chance to: the id is
/// substituted into `API.customerSegmentTierUrl`'s `{segment}` placeholder, in the same style as
/// `stockHoldReleaseUrl`'s `{hold}`.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// `kind_label` and every refusal sentence are composed SERVER-SIDE. Without `lang` the handler falls
/// back to the merchant's stored `users.language` and then to the application default, so a merchant
/// reading this app in Arabic while their account carries no language would be handed English
/// sentences inside an Arabic screen. The app knows which language it is rendering in, so it says so.
class MembershipTierRepository {
  /// THE STORE'S SEGMENTS, WITH EACH ONE'S TIER SUMMARY.
  ///
  /// This is the door that makes the tier door reachable: nothing else in this app carries a segment
  /// id. Paginated at the server's own page size — the web screen's 25 — and the client never
  /// chooses it.
  Future<Result<Map<String, dynamic>>> segments({int page = 1}) {
    // THE PATH IS ONE TRACEABLE EXPRESSION, THEN `+=`, WHICH IS THIS APP'S OWN IDIOM
    // (`order_repository`, `wallet_repository`, `stock_hold_repository`) AND NOT A STYLE CHOICE.
    // `endpoint_call_site_census_test` enumerates the SAFE set rather than hunting for dangerous
    // spellings: a call site passes only when its endpoint expression resolves to `API.` fields and
    // contributes no path text of its own, and it resolves a bare identifier back to its NEAREST
    // PRECEDING assignment. A `StringBuffer` is an expression that resolver cannot trace, and a path
    // only this repository knows about is a route the server can rename with every test in both
    // repositories green and the failure landing on an installed phone.
    String endPoint = '${API.customerSegmentsUrl}${API.storeIdUrl}'
        '${Prefs.getStoreID()}&lang=${_lang()}';

    if (page > 1) {
      endPoint += '${API.andPageUrl}$page';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  /// ONE SEGMENT'S TIER, AS THE WEB PANEL SCREEN SHOWS IT.
  ///
  /// [segmentId] is substituted into the path. A non-positive id is not sent: the server would answer
  /// *"Segment not found."*, which is the right refusal for a FOREIGN id and a misleading one for a
  /// client that invented a zero.
  Future<Result<Map<String, dynamic>>> tier(int segmentId) {
    final String id = segmentId.toString();

    String endPoint =
        '${API.customerSegmentTierUrl.replaceFirst('{segment}', id)}'
        '${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// WRITE ONE SEGMENT'S TIER. The counterpart of [tier], and the door this app did not have.
  ///
  /// [changes] IS PASSED THROUGH AS THE BODY AND IS NOT NORMALISED HERE, WHICH IS THE WHOLE CONTRACT.
  /// The server treats a key it did not receive as "leave this column alone" and a key sent as
  /// `null` as "clear it", so this method must not helpfully fill in the fields the caller omitted —
  /// doing so would reinstate the defect that kept this door closed. A map is the honest shape for
  /// that, because Dart's optional parameters cannot distinguish "not passed" from "passed null".
  ///
  /// The id goes in the PATH, for [tier]'s reason: `Request::__get` reads `all()` before route
  /// parameters, so a body or query key of the same name would authorise one row while writing
  /// another.
  Future<Result<Map<String, dynamic>>> updateTier(
    int segmentId,
    Map<String, dynamic> changes,
  ) {
    final String id = segmentId.toString();

    String endPoint =
        '${API.customerSegmentTierUrl.replaceFirst('{segment}', id)}'
        '${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.postRequest(endPoint, changes);
  }

  /// CREATE a segment, or re-save one by name — `MKT-004`'s web UPSERT, `POST /customer-segments`.
  ///
  /// [body] IS PASSED THROUGH UNCHANGED, the same contract as [updateTier]: the server reads `name`,
  /// `kind` and the tier fields, treats the tier fields as write-on-create-only, and sanitises the
  /// rule itself. The app sends `kind: 'static'` only — it has no rule-builder, and a dynamic segment
  /// with no rule is refused server-side — so a merchant who needs a rule-based segment stays on the
  /// web. `store_id` and `lang` ride the QUERY, never the body: `AdminApiStore::forPrincipal()` reads
  /// `query('store_id')`, and a body value would select nothing and could never relocate the segment.
  Future<Result<Map<String, dynamic>>> create(Map<String, dynamic> body) {
    String endPoint = '${API.customerSegmentsUrl}${API.storeIdUrl}'
        '${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.postRequest(endPoint, body);
  }

  /// DELETE a segment and its memberships — `MKT-004`'s web delete, `DELETE /customer-segments/{id}`.
  ///
  /// [segmentId] is substituted into `API.customerSegmentUrl`'s `{segment}` placeholder, in the same
  /// style as [tier]; the server reads `{id}` as a METHOD ARGUMENT, so the id travels in the PATH and
  /// nowhere else. A non-positive id is not sent — the server would answer *"Segment not found."*,
  /// which is right for a FOREIGN id and misleading for a client that invented a zero.
  Future<Result<Map<String, dynamic>>> remove(int segmentId) {
    final String id = segmentId.toString();

    String endPoint =
        '${API.customerSegmentUrl.replaceFirst('{segment}', id)}'
        '${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.deleteRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code.
  ///
  /// The server validates it and falls back on its own when it does not recognise one, so a locale
  /// this installation has no file for costs nothing. `en` is the fallback here only because
  /// `Get.locale` is null before the app's translations are installed — in a test, for instance.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
