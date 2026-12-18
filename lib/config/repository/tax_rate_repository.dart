import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `TAX-RATES` — the tax-rates read door AND the tax-METHOD (rate) write doors.
///
/// -----------------------------------------------------------------------------------------------
/// THE READ SENDS NO STORE ID; THE WRITES DO
/// -----------------------------------------------------------------------------------------------
///
/// `TaxRateApiController::index` (READ) resolves the store from the signed-in principal through
/// `AdminApiStore::forPrincipal`, never from request input, so [taxRates] sends no `store_id`. The
/// WRITE doors (`DashboardController::AddTaxMethod`/`UpdateTaxMethod`/`DeleteTaxMethod`) follow the
/// admin-API WRITE convention and take `store_id` in the request, validated by ownership
/// (`resolveOwnedStore`); the stored [Prefs.getStoreID] is what the whole admin app already sends on
/// every other write, so these do too. Tax-CLASS writes (add/rename/delete a class) remain on the
/// web panel; these are the RATE writes the read screen surfaces.
///
/// A RATE IS A MONEY INPUT (it taxes a basket), so [createMethod]/[updateMethod] forward the same
/// fields the web form posts — including the jurisdiction ids round-tripped from the read, so an
/// edit cannot silently reset a regional rate to "everywhere". The server re-checks ownership, the
/// F263 `tax_id`-through-store control and the AUD-4 jurisdiction rule; this client invents none of
/// that.
///
/// -----------------------------------------------------------------------------------------------
/// `lang` IS SENT ON THE READ BECAUSE THE ADMIN API NEVER RUNS `SetLocate`
/// -----------------------------------------------------------------------------------------------
///
/// Only the refusal phrase is server-composed, but the admin API still falls back to the merchant's
/// stored language then the application default without a `lang`. The app knows which language it
/// renders in, so it says.
class TaxRateRepository {
  /// This store's tax classes, each with its rate methods.
  Future<Result<Map<String, dynamic>>> taxRates() {
    // ONE TRACEABLE ENDPOINT EXPRESSION, THIS APP'S OWN IDIOM: the endpoint-call-site census resolves
    // a bare identifier back to its nearest preceding `API.` assignment.
    String endPoint = '${API.taxRatesUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// Create a rate under [taxClassId]. Jurisdiction is chosen in the form; null ids mean
  /// "everywhere". The server resolves [taxClassId] through the caller's own store (F263) and
  /// re-checks the AUD-4 cascade (a state needs its country, a city its state), so a foreign class
  /// or an inconsistent region is refused. The ids are forwarded exactly as the edit door's are.
  Future<Result<Map<String, dynamic>>> createMethod({
    required int taxClassId,
    required String name,
    required String taxRate,
    required int priority,
    required bool shippingTaxed,
    int? countryId,
    int? stateId,
    int? cityId,
  }) {
    String endPoint = API.addTaxMethodUrl;

    return NetworkHttps.postRequest(endPoint, <String, dynamic>{
      'store_id': Prefs.getStoreID(),
      'tax_id': taxClassId,
      'name': name,
      'tax_rate': taxRate,
      'priority': priority,
      'enable_shipping': shippingTaxed ? '1' : null,
      'country_id': countryId,
      'state_id': stateId,
      'city_id': cityId,
    });
  }

  /// Edit the rate [taxMethodId]. The jurisdiction ids are round-tripped so a regional rate keeps
  /// its scope across the edit; `tax_id`/`store_id` are never changed by the server (the row is
  /// found by the caller's store).
  Future<Result<Map<String, dynamic>>> updateMethod({
    required int taxMethodId,
    required String name,
    required String taxRate,
    required int priority,
    required bool shippingTaxed,
    int? countryId,
    int? stateId,
    int? cityId,
  }) {
    String endPoint = API.updateTaxMethodUrl;

    return NetworkHttps.postRequest(endPoint, <String, dynamic>{
      'store_id': Prefs.getStoreID(),
      'tax_method_id': taxMethodId,
      'name': name,
      'tax_rate': taxRate,
      'priority': priority,
      'enable_shipping': shippingTaxed ? '1' : null,
      'country_id': countryId,
      'state_id': stateId,
      'city_id': cityId,
    });
  }

  /// Delete the rate [taxMethodId]. DELETE carries its ids in the query string.
  Future<Result<Map<String, dynamic>>> deleteMethod({required int taxMethodId}) {
    String endPoint =
        '${API.deleteTaxMethodUrl}${API.storeIdUrl}${Prefs.getStoreID()}${API.taxMethodIdUrl}$taxMethodId';

    return NetworkHttps.deleteRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code. The server validates it and
  /// falls back on its own for an unknown one.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
