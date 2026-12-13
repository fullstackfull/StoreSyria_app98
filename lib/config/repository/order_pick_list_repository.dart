import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `ORD-008` — the warehouse wave, which this app had no client for at all.
///
/// -----------------------------------------------------------------------------------------------
/// THE ORDER IDS GO IN THE QUERY STRING AS `orders[]=`, REPEATED — NOT IN A BODY AND NOT JOINED
/// -----------------------------------------------------------------------------------------------
///
/// `OrderPickListApiController::index()` reads `$request->query('orders')`, not `input()`, so a BODY
/// key cannot name the wave — and it is a GET because it READS: nothing is picked, reserved or
/// deducted by asking for the list. PHP reads `orders[]=1&orders[]=2` as an ARRAY; a comma-joined
/// single value (`orders=1,2`) would arrive as one unparseable string and the server would drop it,
/// answering *"Choose at least one order to pick."* against a request that named two real orders.
///
/// -----------------------------------------------------------------------------------------------
/// THE CEILING IS THE SERVER'S AND IS NOT ENFORCED HERE
/// -----------------------------------------------------------------------------------------------
///
/// `PickList::MAX_ORDERS` is 50 and travels back on every answer as `max_orders`, so a screen can
/// stop a merchant at the same number rather than discovering it through a refusal. This repository
/// sends what it is given: a client-side cap would be a SECOND number to keep in step with the
/// server's, and the one that drifts is always the copy.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// Every refusal sentence this door can answer with is composed server-side from the web twin's own
/// constants. Without `lang` the handler falls back to the merchant's stored `users.language` and
/// then to the application default.
class OrderPickListRepository {
  /// WHAT TO FETCH OFF THE SHELVES FOR THIS BATCH OF ORDERS.
  ///
  /// [orderIds] is sent one `orders[]=` fragment per id. An empty list is still sent — the server's
  /// *"Choose at least one order to pick."* is the honest answer to an empty wave and is a sentence a
  /// merchant can act on, which a client-side guard would replace with silence.
  Future<Result<Map<String, dynamic>>> wave(List<int> orderIds) {
    // ONE TRACEABLE EXPRESSION, THEN `+=` — see `MembershipTierRepository` for why the idiom is
    // load-bearing rather than stylistic. `API.andOrdersUrl` contributes a QUERY fragment rather
    // than path text, so the whole path still resolves to `API.` fields for the call-site census.
    String endPoint = '${API.orderPickListUrl}${API.storeIdUrl}'
        '${Prefs.getStoreID()}&lang=${_lang()}';

    for (final int id in orderIds) {
      if (id <= 0) {
        // A NON-POSITIVE ID IS NOT SENT, and the server would drop it anyway — but it would also
        // COUNT it as refused, and the screen prints that figure. Sending a zero this client
        // invented would make the app report that the server dropped one of the merchant's orders.
        continue;
      }

      endPoint += '${API.andOrdersUrl}$id';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  String _lang() => Get.locale?.languageCode ?? 'en';
}
