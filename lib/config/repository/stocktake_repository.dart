import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `INV-003` — the stocktake doors: one read and two writes.
///
/// THE PATH IS ONE TRACEABLE EXPRESSION, THEN `+=`, which is this app's own
/// idiom (`warehouse_repository`, `stock_hold_repository`) and not a style
/// choice: `endpoint_call_site_census_test` enumerates the SAFE set rather than
/// hunting for dangerous spellings, so a call site passes only when its endpoint
/// expression resolves to `API.` fields and contributes no path text of its own.
/// A path assembled in a `StringBuffer` is an expression that resolver cannot
/// trace, and a path only this repository knows about is a route the server can
/// rename with every test in both repositories green and the failure landing on
/// an installed phone.
///
/// THE STORE ID TRAVELS IN THE QUERY STRING AND IS NOT THE TENANT CHECK.
/// `AdminApiStore::forPrincipal()` reads `query('store_id')` only and intersects
/// it with the stores the principal OWNS, so this value narrows a choice the
/// server has already bounded — a predicate built from caller input is not a
/// tenant check, it only compares the caller's own two values. A `store_id` put
/// in the JSON body would be IGNORED, which is a silent no-op rather than an
/// error, so every door here appends it to the path.
class StocktakeRepository {
  /// `GET api/admin/stocktake` — the catalogue with what each line holds.
  ///
  /// `page` is sent only when it is a later page, so the first request carries
  /// the same query string the server's own default produces and the two cannot
  /// disagree about which page is page one.
  Future<Result<Map<String, dynamic>>> lines({int? page}) {
    String endPoint =
        '${API.stocktakeUrl}${API.storeIdUrl}'
        '${Prefs.getStoreID()}&lang=${_lang()}';

    if (page != null && page > 1) {
      endPoint += '&page=$page';
    }

    return NetworkHttps.getRequest(endPoint);
  }

  /// `POST api/admin/stocktake/count` — *"I counted the shelf and there are
  /// seven."*
  ///
  /// **`shown` IS NOT OPTIONAL AND IS NOT THE CLIENT'S OWN IDEA OF THE FIGURE.**
  /// It must be the `recorded` the read door published, because the server writes
  /// only while the column still holds it: that is what turns a count typed
  /// against a stale screen into a refusal carrying the NEW figure instead of an
  /// overwrite of a sale that happened meanwhile. A client that computed `shown`
  /// locally, or omitted it, would defeat the one guarantee this door has.
  ///
  /// **`counted: 0` IS A REAL COUNT — AN EMPTY SHELF — AND IS SENT AS `0`.** The
  /// server parses with `FILTER_VALIDATE_INT` rather than the coercion its READ
  /// siblings use, precisely so that a merchant reporting an empty shelf is not
  /// told *"enter how many units you counted"*. So this method must not drop a
  /// zero on the client side either.
  ///
  /// `variantId` of `0` means the product itself, which is every simple product.
  /// A NEGATIVE IS NOT SENT: the server refuses it rather than silently writing
  /// the parent product's figure, and a client that clamped it here would hide a
  /// refusal the merchant needs to see.
  Future<Result<Map<String, dynamic>>> count({
    required int productId,
    required int counted,
    required int shown,
    int variantId = 0,
    String? note,
  }) {
    return NetworkHttps.postRequest(_path(API.stocktakeCountUrl), <String, dynamic>{
      'product_id': productId,
      'counted': counted,
      'shown': shown,
      'variant_id': variantId,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
  }

  /// `POST api/admin/stocktake/adjust` — units were damaged, lost, found or put
  /// back, and the merchant says which.
  ///
  /// **`delta` IS SIGNED AND A NEGATIVE IS THE ORDINARY CASE.** Three were
  /// damaged is `-3`. A `0` is refused by the server with its own sentence.
  ///
  /// **`reason` MUST COME FROM THE READ DOOR'S `adjustment_reasons`.** The server
  /// narrows it to the adjustment vocabulary at the door rather than in the
  /// service, because the service's own vocabulary serves every writer of the
  /// stock columns and a merchant must not be able to file their write-off as a
  /// catalogue edit. A reason invented here is refused, which is the right
  /// outcome and also a wasted round trip — so the picker is built from the list
  /// the server sent.
  Future<Result<Map<String, dynamic>>> adjust({
    required int productId,
    required int delta,
    required String reason,
    int variantId = 0,
    String? note,
  }) {
    return NetworkHttps.postRequest(_path(API.stocktakeAdjustUrl), <String, dynamic>{
      'product_id': productId,
      'delta': delta,
      'reason': reason,
      'variant_id': variantId,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
  }

  /// The store and the language, on the path, for a write.
  ///
  /// One place rather than two identical expressions, which keeps both writes
  /// traceable by the endpoint census in the same way and makes it impossible
  /// for one door to stop sending the store while the other keeps sending it.
  String _path(String endpoint) =>
      '$endpoint${API.storeIdUrl}${Prefs.getStoreID()}&lang=${_lang()}';

  String _lang() => Get.locale?.languageCode ?? 'en';
}
