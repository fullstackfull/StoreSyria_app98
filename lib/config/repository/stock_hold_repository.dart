import 'package:get/get.dart';
import 'package:store_go_app/core/model/stock_hold_model.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `INV-002` — the three reserved-stock doors, which this app had no client for at all.
///
/// -----------------------------------------------------------------------------------------------
/// EVERY PARAMETER GOES IN THE QUERY STRING, INCLUDING ON THE TWO POSTS
/// -----------------------------------------------------------------------------------------------
///
/// `StockHoldApiController` reads `store_id`, `lang`, `product_id` and `limit` with
/// `$request->query(...)`, never from the body. So a `store_id` posted in a body selects nothing
/// here — the server's route comment says exactly that — and the handler falls back to the
/// principal's `current_store`, or refuses with *"No store is selected."* when the merchant has
/// more than one store and no current one. `NotificationRepository` posts `store_id` in the body
/// because ITS handler reads the body; the difference is per handler and is not a house style, so
/// it is written down here rather than inferred from a sibling.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// Every sentence this feature shows — the holder-type labels, the over-committed explanation, the
/// ten refusals, both release outcomes — is composed SERVER-SIDE through `trans(..., $locale)`.
/// Without `lang` the handler falls back to the merchant's stored `users.language` and then to the
/// application default, so a merchant reading the app in Arabic while their account carries no
/// language would be handed English sentences inside an Arabic screen. The app knows which language
/// it is rendering in, so it says so.
class StockHoldRepository {
  /// WHAT IS RESERVED, AND WHAT IS FREE TO RESERVE.
  ///
  /// [productId] switches the handler from *"the lines that have holds"* to *"this product's
  /// lines"*. It is sent only when asked for: the server treats a non-positive value as absent, and
  /// sending `0` would be a client inventing a product id.
  Future<Result<Map<String, dynamic>>> holds({int? productId, int? limit}) {
    // THE PATH IS ONE TRACEABLE EXPRESSION, THEN `+=`, WHICH IS THIS APP'S OWN IDIOM
    // (`order_repository`, `wallet_repository`) AND NOT A STYLE CHOICE.
    // `endpoint_call_site_census_test` enumerates the SAFE set rather than hunting for dangerous
    // spellings: a call site passes only when its endpoint expression resolves to `API.` fields and
    // contributes no path text of its own, and it resolves a bare identifier back to its NEAREST
    // PRECEDING assignment. The first version of this method assembled the path in a `StringBuffer`
    // and passed `path.toString()` -- an expression the resolver cannot trace, so the census
    // reported it as UNACCOUNTED, and correctly: a path only this repository knows about is a route
    // the server can rename with every test in both repositories green and the failure landing on an
    // installed phone. The `+=` lines below are invisible to that resolver (its assignment pattern
    // does not match `+=`), so what it traces stays the expression here, and `&product_id=` /
    // `&limit=` contribute a QUERY fragment rather than a path segment.
    String endPoint = '${API.stockHoldsUrl}${API.storeIdUrl}${Prefs.getStoreID()}'
        '&lang=${_lang()}';

    if (productId != null && productId > 0) {
      endPoint += '${API.productIdUrl}$productId';
    }

    if (limit != null && limit > 0) {
      endPoint += '&limit=$limit';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  /// END ONE RESERVATION.
  ///
  /// THE ID GOES IN THE PATH AND NOWHERE ELSE. The server reads `{hold}` as a METHOD ARGUMENT
  /// precisely because `Request::__get` reads `all()` BEFORE route parameters — a posted body key of
  /// the same name would otherwise win, and the handler would authorise one row while releasing
  /// another. This client gives it no chance to: the body is empty.
  ///
  /// A SECOND RELEASE OF THE SAME ROW IS A SUCCESS, not a refusal. The idempotence key is the row's
  /// own `released_at` and there is no client token; a double tap answers `status: 1` with
  /// `released: false`, so a caller must read the SENTENCE rather than infer failure.
  Future<Result<Map<String, dynamic>>> release(int holdId) {
    final String id = holdId.toString();
    final String path =
        '${API.stockHoldReleaseUrl.replaceFirst('{hold}', id)}'
        '${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.postRequest(path, <String, dynamic>{});
  }

  /// RESERVE UNITS.
  ///
  /// The body carries only the hold's own content — see the class note and
  /// [StockHoldPlacement.body], which is where the field rules are written down.
  Future<Result<Map<String, dynamic>>> place({
    required int productId,
    required int variantId,
    required int quantity,
    required String holderType,
    required String holderId,
    required String expiresAt,
    String? note,
  }) {
    final String path = '${API.stockHoldsUrl}${API.storeIdUrl}'
        '${Prefs.getStoreID()}&lang=${_lang()}';

    return NetworkHttps.postRequest(
      path,
      StockHoldPlacement.body(
        productId: productId,
        variantId: variantId,
        quantity: quantity,
        holderType: holderType,
        holderId: holderId,
        expiresAt: expiresAt,
        note: note,
      ),
    );
  }

  /// The language this app is rendering in, as a bare two-letter code.
  ///
  /// The server validates it (`/^[a-z]{2}$/` and a matching `lang/<code>.json`) and falls back on
  /// its own when it does not recognise one, so a locale this installation has no file for costs
  /// nothing. `en` is the fallback here only because `Get.locale` is null before the app's
  /// translations are installed — in a test, for instance.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
