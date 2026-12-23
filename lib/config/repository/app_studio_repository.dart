import 'package:get/get.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';

/// `AB-04` (Phase 07 App Builder / منشئ تطبيقات المتجر) — the merchant App Studio workspace client:
/// read the store's one project and its working draft, create the project, and save the draft.
///
/// -----------------------------------------------------------------------------------------------
/// THE STORE IS ALWAYS THE PRINCIPAL'S, SO NO CLIENT EVER SENDS A STORE ID
/// -----------------------------------------------------------------------------------------------
///
/// `AppStudioApiController` resolves the store from the signed-in principal on every door
/// (`AdminApiStore::forPrincipal`, never request input), so none of these methods sends a `store_id`.
/// A non-`User` token (a customer's or driver's, which both pass `custom.auth`) is refused with HTTP
/// **200** `status:0` — never 401, which this app turns into a forced logout.
///
/// -----------------------------------------------------------------------------------------------
/// NO SOURCE, NO EXPORT, NO MONEY TRAVELS HERE
/// -----------------------------------------------------------------------------------------------
///
/// These doors carry the dashboard CONFIGURATION only (an app name, colours, capability toggles) plus
/// state and versions. They never carry generated app source, an export archive or a download link —
/// that surface is owner-gated (source redistribution, disabled pending rights) and has no client here.
///
/// `lang` is sent because the admin API never runs `SetLocate`: every refusal sentence is composed
/// server-side, and without `lang` the handler would fall back to the merchant's stored language and
/// then English, handing an Arabic screen English sentences.
class AppStudioRepository {
  /// THE STORE'S APP STUDIO PROJECT and its working draft, or a `not_created` state —
  /// `GET api/admin/app-studio` (`AppStudioApiController::show`).
  Future<Result<Map<String, dynamic>>> project() {
    // ONE TRACEABLE ENDPOINT EXPRESSION, then `+=` — this app's idiom, so the endpoint-call-site
    // census credits the `API.` field rather than a path this repository alone knew.
    final String endPoint = '${API.appStudioUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// CREATE the store's one App Studio project (idempotent; a second call returns the same project) —
  /// `POST api/admin/app-studio/project` (`AppStudioApiController::storeProject`). No body: the store
  /// is the principal's and the project is one-per-store, so there is nothing to send.
  Future<Result<Map<String, dynamic>>> createProject() {
    final String endPoint = '${API.appStudioProjectUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.postRequest(endPoint, <String, dynamic>{});
  }

  /// SAVE the working draft — `POST api/admin/app-studio/draft` (`AppStudioApiController::saveDraft`).
  /// [form] is the secret-free dashboard model (app name, colours, capability toggles). [rowVersion],
  /// when given, is the optimistic-concurrency token the read returned: the server refuses a stale one
  /// with `outcome: conflict` rather than silently overwriting a change made in another tab. The server
  /// answers the read envelope with `outcome: saved`, so the caller adopts the authoritative state.
  Future<Result<Map<String, dynamic>>> saveDraft(Map<String, dynamic> form, {int? rowVersion}) {
    final String endPoint = '${API.appStudioDraftUrl}${API.langUrl}${_lang()}';

    final Map<String, dynamic> body = <String, dynamic>{'form': form};
    if (rowVersion != null) {
      body['row_version'] = rowVersion;
    }

    return NetworkHttps.postRequest(endPoint, body);
  }

  /// THE STORE'S UPLOADED ASSETS (secret-free summaries) — `GET api/admin/app-studio/assets`.
  Future<Result<Map<String, dynamic>>> assets() {
    final String endPoint = '${API.appStudioAssetsUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// UPLOAD one asset — `POST api/admin/app-studio/assets` (multipart). [kind] is `image`,
  /// `firebase_android` or `firebase_ios`; [filePath] is the local file the picker returned. The file
  /// rides the multipart body (never a path in a field the server would read); the store is resolved
  /// from the principal, so no store id is sent. The server refuses a Firebase file carrying
  /// server-credential material (`firebase_admin_credentials_present`) and a cross-store duplicate
  /// (`firebase_app_already_registered`) as a 200 `status:0` with the reason in `data.code`.
  Future<Result<Map<String, dynamic>>> uploadAsset(String kind, String filePath) {
    final String endPoint = '${API.appStudioAssetsUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.multipartRequest(
      endPoint: endPoint,
      fields: <String, String>{'kind': kind},
      files: <String, String>{'file': filePath},
    );
  }

  /// A SIMULATED validation preview of the saved draft — `GET api/admin/app-studio/validate`
  /// (`AppStudioApiController::validateDraft`). The server runs a platform-side preview check (NO
  /// generator, persists nothing) over the saved draft + its uploaded asset kinds and answers
  /// `{simulated: true, ok, issues}`, each issue carrying only `code`/`field`/`severity`. A `pass`
  /// here does NOT promise the authoritative build will accept the configuration — it is a heads-up
  /// for the merchant before an export is ever requested.
  Future<Result<Map<String, dynamic>>> validate() {
    final String endPoint = '${API.appStudioValidateUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// THE CAPABILITY MENU — `GET api/admin/app-studio/capabilities`
  /// (`AppStudioApiController::capabilities`). The optional features the active template version
  /// declares (operator-defined, with non-secret bilingual labels), each merged with the merchant's own
  /// saved choice. READ ONLY: a toggle is saved through [saveDraft] under `form.capabilities`, never
  /// here. When no template version is published the menu is empty. No source/export travels.
  Future<Result<Map<String, dynamic>>> capabilities() {
    final String endPoint = '${API.appStudioCapabilitiesUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// ASK FOR A BUILD of the saved draft — `POST api/admin/app-studio/generate`
  /// (`AppStudioApiController::generate`). No body: the store is the principal's and the template
  /// version is the platform's. A second press returns the build already queued. A form that cannot
  /// become an app is refused with `code: configuration_incomplete` and the same `issues` as [validate].
  Future<Result<Map<String, dynamic>>> generate() {
    final String endPoint = '${API.appStudioGenerateUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.postRequest(endPoint, <String, dynamic>{});
  }

  /// THE STORE'S BUILDS, newest first — `GET api/admin/app-studio/exports`.
  Future<Result<Map<String, dynamic>>> exports() {
    final String endPoint = '${API.appStudioExportsUrl}${API.langUrl}${_lang()}';

    return NetworkHttps.getRequest(endPoint);
  }

  /// The language this app is rendering in, as a bare two-letter code; the server validates it and
  /// falls back on its own for an unknown one. `en` only because `Get.locale` is null before
  /// translations install.
  String _lang() => Get.locale?.languageCode ?? 'en';
}
