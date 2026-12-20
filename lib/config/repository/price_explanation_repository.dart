import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `PRICE-006` — the price-explanation read door, which this app had no client for at all.
///
/// -----------------------------------------------------------------------------------------------
/// ONE GET THAT SENDS NO BODY AND WRITES NOTHING
/// -----------------------------------------------------------------------------------------------
///
/// `ProductPriceExplanationApiController` resolves the store from the signed-in principal, never
/// from request input, so this client sends no store id. The product is named by `id`; a `variant_id`
/// and a `qty` are OPTIONAL inputs to the price (the quantity selects a price-list tier, the server
/// clamps it to at least 1), and are sent only when they differ from the simple-product defaults so a
/// plain product's request stays the plain `?id=` the server's own web twin makes.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// Every refusal sentence is composed SERVER-SIDE. Without `lang` the handler falls back to the
/// merchant's stored `users.language` and then the application default, so a merchant reading this
/// app in Arabic while their account carries no language would be handed English sentences inside an
/// Arabic screen. The component labels and note prose travel already translated for the same reason.
class PriceExplanationRepository {
  /// Explain how one product line's price is calculated.
  ///
  /// [variantId] 0 and [qty] 1 are the simple-product defaults and are left off the wire so the
  /// request is byte-for-byte the one the web preview issues.
  Future<Result<Map<String, dynamic>>> show(
    int productId, {
    int variantId = 0,
    int qty = 1,
  }) {
    // ONE TRACEABLE ENDPOINT EXPRESSION built from an `API.` field, this app's idiom: the
    // endpoint-call-site census credits only `API.` fields, so a path this repository alone knew
    // would be a route the server could rename with every test green and the failure on a phone.
    final String endPoint =
        '${API.priceExplanationUrl}?id=$productId'
        '${variantId > 0 ? '&variant_id=$variantId' : ''}'
        '${qty > 1 ? '&qty=$qty' : ''}'
        '&lang=${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one. `en` is the fallback only because `Get.locale` is null
  /// before translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
