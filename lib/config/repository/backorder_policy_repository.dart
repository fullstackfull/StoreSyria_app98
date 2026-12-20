import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `INV-006(b)`/`INV-006(c)` — the backorder-policy client: a read the app had none for, and the two
/// writes that set the store default and promise a product's restock date.
///
/// -----------------------------------------------------------------------------------------------
/// THE STORE IS ALWAYS THE PRINCIPAL'S, SO NO CLIENT EVER SENDS A STORE ID
/// -----------------------------------------------------------------------------------------------
///
/// `BackorderPolicyApiController` resolves the store from the signed-in principal on every door,
/// never from request input, so none of these methods sends a `store_id`. The read
/// ({@link policy}) writes nothing and takes only `per_page`/`page` (the server clamps `per_page` to
/// [1, 100] and floors `page` at 1); the writes ({@link setDefault}, {@link promiseDate}) carry only
/// the one field each changes, and the product id of a promise rides the ROUTE, never the body.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// Every refusal sentence is composed SERVER-SIDE. Without `lang` the handler falls back to the
/// merchant's stored `users.language` and then the application default, so a merchant reading this
/// app in Arabic while their account carries no language would be handed English sentences inside an
/// Arabic screen. The app knows which language it is rendering in, so it says so.
class BackorderPolicyRepository {
  /// THE STORE'S BACKORDER-CHOICE PRODUCTS, ordered by name, with promised-restock dates.
  ///
  /// [perPage] and [page] page the read; the server clamps [perPage] to its own bounds and floors
  /// [page] at 1, so an unbounded page cannot be asked for.
  Future<Result<Map<String, dynamic>>> policy({int? perPage, int? page}) {
    // ONE TRACEABLE ENDPOINT EXPRESSION, THEN `+=`, THIS APP'S OWN IDIOM
    // (`recovery_repository`, `order_repository`): the endpoint-call-site census resolves a bare
    // identifier back to its nearest preceding assignment and credits only `API.` fields, so a path
    // this repository alone knows about would be a route the server could rename with every test
    // green and the failure landing on an installed phone.
    String endPoint = '${API.backorderPolicyUrl}${API.langUrl}${_lang()}';

    if (perPage != null && perPage > 0) {
      endPoint += '&per_page=$perPage';
    }
    if (page != null && page > 0) {
      endPoint += '&page=$page';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  /// SET the store's default backorder choice — `POST api/admin/backorder-policy/default`
  /// (`BackorderPolicyApiController::storeDefault`), the write twin of the web screen's own
  /// `Edit Products`-gated control. [choice] is one of the server's own vocabulary
  /// (`not_allow` | `notify_customer` | `allow`); the server refuses anything else as
  /// `invalid_choice`. The default applies to products CREATED FROM HERE ON and touches no existing
  /// product's permission. The store is resolved from the signed-in principal — never request input —
  /// so no `store_id` is sent, and the door answers the SAME envelope the read does with
  /// `outcome: saved`, so the caller adopts the authoritative state.
  Future<Result<Map<String, dynamic>>> setDefault(String choice) {
    // ONE TRACEABLE ENDPOINT EXPRESSION whose whole PATH is the `API.backorderPolicyDefaultUrl`
    // constant — no path text is contributed at the call site (`lang` is a query param, not a path),
    // which the endpoint-call-site census requires: a `/default` literal here would read as a route
    // this repository alone knew.
    final String endPoint = '${API.backorderPolicyDefaultUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.postRequest(endPoint, <String, dynamic>{'choice': choice});
  }

  /// PROMISE a restock date for one product, or clear it with an empty [date] —
  /// `POST api/admin/backorder-policy/products/{product}/promise`
  /// (`BackorderPolicyApiController::promise`). [productId] is the ROUTE segment, never a body key, so
  /// a posted id cannot redirect the write; the server re-checks the product's own store and refuses a
  /// foreign one AS foreign. [date] is `Y-m-d`; an empty string removes the promise (the screen's one
  /// control is a date field, and clearing it is how a merchant says "I no longer know when"). A date
  /// is information about an already-permitted sale, never a permission. No `store_id` is sent; the
  /// door answers the read envelope with `outcome: saved`.
  Future<Result<Map<String, dynamic>>> promiseDate(int productId, String date) {
    // The whole PATH is the `API.backorderPolicyPromiseUrl` constant with its `{product}` placeholder
    // resolved — the `membership_tier_repository` idiom — so the call site contributes no path text of
    // its own (the id substitutes a placeholder INSIDE the field, it does not append a segment) and
    // the endpoint census credits the `API.` field.
    final String endPoint =
        '${API.backorderPolicyPromiseUrl.replaceFirst('{product}', productId.toString())}'
        '${API.langUrl}${_lang()}';

    return NetworkHttps.postRequest(endPoint, <String, dynamic>{'available_from': date});
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one, so a locale this installation has no file for costs
  /// nothing. `en` is the fallback only because `Get.locale` is null before translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
