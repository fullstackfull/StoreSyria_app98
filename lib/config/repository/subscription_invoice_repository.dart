import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `SAAS-001` — the subscription-invoice read doors, which this app had no client for at all.
///
/// -----------------------------------------------------------------------------------------------
/// TWO GETS THAT SEND NO BODY AND WRITE NOTHING
/// -----------------------------------------------------------------------------------------------
///
/// `SubscriptionInvoiceApiController` resolves the account from the signed-in principal, never from
/// request input, so this client sends no owner id. A GET on this door writes nothing — it does NOT
/// backfill a missing invoice the way the web billing page does (`issueMissing: false`), because a
/// read must not mint a financial document. The list takes nothing; the single invoice takes its
/// `number` in the query string, like every admin-API identifier.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// Every refusal sentence is composed SERVER-SIDE. Without `lang` the handler falls back to the
/// merchant's stored `users.language` and then the application default, so a merchant reading this
/// app in Arabic while their account carries no language would be handed English sentences inside an
/// Arabic screen.
class SubscriptionInvoiceRepository {
  /// THE ACCOUNT'S ISSUED INVOICES, NEWEST FIRST.
  Future<Result<Map<String, dynamic>>> list() {
    // ONE TRACEABLE ENDPOINT EXPRESSION built from an `API.` field, this app's idiom: the
    // endpoint-call-site census credits only `API.` fields, so a path this repository alone knew
    // would be a route the server could rename with every test green and the failure on a phone.
    final String endPoint = '${API.subscriptionInvoicesUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// ONE INVOICE IN FULL, BY ITS NUMBER. The server enforces the owner predicate, so a number that is
  /// not in this account answers a refusal rather than another tenant's document.
  Future<Result<Map<String, dynamic>>> show(String number) {
    final String endPoint =
        '${API.subscriptionInvoiceUrl}?number=${Uri.encodeQueryComponent(number)}&lang=${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one. `en` is the fallback only because `Get.locale` is null
  /// before translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
