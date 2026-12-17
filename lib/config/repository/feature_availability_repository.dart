import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/translations/translation_service.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `GAP-1045` / ruling `J47` -- what THIS account has, in terms of this account.
///
/// > `J47` -- Keep internal pilot membership details private unless explicitly
/// > intended for merchant disclosure. Merchants should receive accurate
/// > explanations of their available features without exposing internal
/// > operational targeting.
///
/// NO STORE ID IS SENT, AND HERE THAT IS A SECURITY PROPERTY RATHER THAN A
/// CONVENIENCE -- which is what makes this repository different from its
/// release-note sibling, where there is simply nothing per-store to say.
/// Availability IS per store, and the server resolves the store from the
/// AUTHENTICATED PRINCIPAL. A store id this app could pass would be another
/// tenant's availability: a tenant breach and the targeting disclosure `J47`
/// forbids, in one request. The server's own handler takes no store parameter at
/// all, and this repository sends none, so neither half of the round trip has
/// anywhere to put one.
///
/// THE LANGUAGE IS SENT, for the reason `ReleaseNotesRepository` records: the
/// app's language is a DEVICE choice the server cannot otherwise know, and the
/// server renders each feature's explanatory sentence in the language asked for
/// rather than in the merchant's stored panel setting.
class FeatureAvailabilityRepository {
  /// The features this account has been told about, each with whether it is on.
  Future<Result<Map<String, dynamic>>> getMyFeatures() {
    return NetworkHttps.getRequest(
      API.myFeaturesUrl + API.langUrl + _language(),
    );
  }

  /// `ar` or `en` -- the language the merchant chose in THIS app.
  String _language() => TranslationService.currentLocale.languageCode;
}
