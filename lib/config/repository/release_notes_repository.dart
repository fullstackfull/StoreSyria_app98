import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/translations/translation_service.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `GAP-1045` / ruling `J46` -- what the product now does, as this merchant reads it.
///
/// NO STORE ID IS SENT, and that is the requirement rather than an omission.
/// Every other repository in this directory appends `API.storeIdUrl +
/// Prefs.getStoreID()`, because every other endpoint reads a tenant's own rows.
/// A release note has no audience at all -- the server's `ReleaseNotes` docblock
/// records that as a reading of `J47`, since a note shown to some merchants and
/// not others tells its recipients that a feature exists for a subset -- so
/// every merchant on the platform receives a byte-identical list and there is
/// nothing per-store to send or to come back.
///
/// THE LANGUAGE IS SENT, AND THAT ONE IS NECESSARY, for the reason
/// `SupportRepository` records: the app's language is a DEVICE choice
/// (`TranslationService`, backed by `Prefs`) and the server cannot know it. A
/// merchant whose `users.language` still says English and whose app is set to
/// Arabic would otherwise read English release notes. The server folds anything
/// it does not ship, so this is a presentation preference and never a selector
/// over data.
///
/// A SEPARATE REPOSITORY FROM `SupportRepository`, mirroring the server: repo A
/// declares this door in its own controller beside its own web twin, and one
/// file per surface is what makes a drift between the two halves visible in a
/// single grep.
class ReleaseNotesRepository {
  /// What the platform has published about the product, newest release first.
  Future<Result<Map<String, dynamic>>> getReleaseNotes() {
    return NetworkHttps.getRequest(
      API.merchantReleaseNotesUrl + API.langUrl + _language(),
    );
  }

  /// `ar` or `en` -- the language the merchant chose in THIS app.
  String _language() => TranslationService.currentLocale.languageCode;
}
