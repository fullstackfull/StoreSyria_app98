import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `TAX-RATES` REGION PICKER — THE READER OF THE PLATFORM'S GEOGRAPHY.
/// =================================================================================================
///
/// The tax-rate form lets a merchant scope a rate to a country, a state or a city. The ids it posts
/// come from the platform's own `countries`/`states`/`cities` reference tables — the SAME tables the
/// web tax-method form picks from — read over three admin-API doors:
///
///   * `GET /countries`                         — the platform's countries (Syria today).
///   * `GET /getStatesByCountry?country_id=`    — a country's states.
///   * `GET /getCitiesByState?country_id=`      — every city of a COUNTRY (the door filters by
///     country, not state, despite its name), each row carrying its own `state_id` so the picker
///     narrows the list to the chosen state on the client.
///
/// -----------------------------------------------------------------------------------------------
/// WHY THIS IS A READER AND NOTHING MORE
/// -----------------------------------------------------------------------------------------------
///
/// NO store id and NO money travel on any of these. A jurisdiction is a policy parameter, not a
/// figure: the chosen ids ride the existing `AddTaxMethod`/`UpdateTaxMethod` writes, where the
/// server enforces the AUD-4 cascade (a state needs its country, a city needs its state) and the
/// F263 store ownership. This client invents none of that; it only lists what a merchant may pick.
///
/// A REFUSAL ARRIVES AT `onSuccess` (HTTP 200 `{status:0}`), the whole-app convention, so the caller
/// asks `apiRefused(data)` before reading `['data']`. These helpers hand back a parsed list and let
/// the controller decide how to surface an empty or failed read.
class GeoRepository {
  /// The platform's countries.
  Future<Result<Map<String, dynamic>>> countries() {
    String endPoint = API.getCountriesUrl;

    return NetworkHttps.getRequest(endPoint);
  }

  /// The states of [countryId].
  Future<Result<Map<String, dynamic>>> statesOf(int countryId) {
    // ONE TRACEABLE ENDPOINT EXPRESSION built only from `API.` fields plus a dynamic id — the
    // endpoint-call-site census resolves it to its `API.` parts and the id contributes no path.
    String endPoint = '${API.getStatesUrl}${API.countryQueryUrl}$countryId';

    return NetworkHttps.getRequest(endPoint);
  }

  /// Every city of [countryId]. The door filters by country, so the caller filters the result to the
  /// chosen state via each row's `state_id`.
  Future<Result<Map<String, dynamic>>> citiesOf(int countryId) {
    String endPoint = '${API.getCitiesUrl}${API.countryQueryUrl}$countryId';

    return NetworkHttps.getRequest(endPoint);
  }
}
