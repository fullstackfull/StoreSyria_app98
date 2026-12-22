import 'package:get/get.dart';
import 'package:store_go_app/config/repository/app_studio_repository.dart';
import 'package:store_go_app/core/model/app_studio_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `AB-04` (Phase 07 App Builder / منشئ تطبيقات المتجر) — THE MERCHANT APP STUDIO WORKSPACE on the
/// phone: the store's one app project, its state, and its working draft; plus creating the project and
/// saving the draft configuration.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// `ApiResponser::error()` answers HTTP **200** with `{"status": 0}`; 401 is never sent by these doors
/// because this app force-clears its session on a 401 and a shopper's or driver's token touching an
/// admin door would log a merchant out of everything. So the transport succeeds while the operation
/// does not, and `apiRefused(data)` is the first question asked. A stale-version save arrives the same
/// way with `outcome: conflict`.
///
/// -----------------------------------------------------------------------------------------------
/// ERROR BEFORE EMPTY
/// -----------------------------------------------------------------------------------------------
///
/// A failed read also leaves the project unreadable. Telling a merchant they have no app project when
/// the request failed is a lie they would act on (by creating a second), so [errorMessage] is kept
/// apart from the fail-closed [project] and the screen renders the error first.
class AppStudioController extends GetxController {
  AppStudioController({AppStudioRepository? repository})
      : _repository = repository ?? AppStudioRepository();

  final AppStudioRepository _repository;

  final Rx<AppStudioProject> project = AppStudioProject.unreadable().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  /// Write state, kept apart from the read's [isLoading]/[errorMessage] so a save's progress and
  /// outcome never overwrite the read's signals. [writeMessage] carries the server's own sentence
  /// (the `saved` confirmation or a refusal such as `conflict`/`not_authorised`/`no_store`).
  final RxBool isSaving = false.obs;
  final RxString writeMessage = ''.obs;
  final RxBool writeSuccess = false.obs;

  /// The store's uploaded assets, and the upload's own state signals (kept apart from the draft-save
  /// signals so an upload's progress/outcome never overwrites a config save's).
  final RxList<AppStudioAsset> assets = <AppStudioAsset>[].obs;
  final RxBool isUploading = false.obs;
  final RxString uploadMessage = ''.obs;
  final RxBool uploadSuccess = false.obs;

  bool get hasProject => project.value.created;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Load the project and its draft summary.
  Future<void> load() async {
    if (!hasProject) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.project();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — most often `not_authorised` (a non-merchant principal) or
            // `no_store` (an operator with no store selected). The server's own sentence is printed.
            errorMessage.value = _refusalText(data, 'app_studio_failed'.tr);
            if (!hasProject) {
              project.value = AppStudioProject.unreadable();
            }
            return;
          }

          project.value = AppStudioProject.fromData(jsonMap(apiValueAt(data, ['data'])));
          // Once a project exists, load its assets and the capability menu too (fire and forget).
          if (project.value.created) {
            loadAssets();
            loadCapabilities();
            loadExports();
          }
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadAppStudio onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'app_studio_failed'.tr);
          if (!hasProject) {
            project.value = AppStudioProject.unreadable();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadAppStudio Error: $e');
      errorMessage.value = 'app_studio_failed'.tr;
      if (!hasProject) {
        project.value = AppStudioProject.unreadable();
      }
    } finally {
      isLoading.value = false;
    }
  }

  /// CREATE the store's one project (idempotent). Returns true on a confirmed create; [project] then
  /// holds the state read back through the one authority. [fallback] is ALREADY TRANSLATED by the
  /// caller, so every `.tr` on this surface stays a literal at its call site.
  Future<bool> createProject(String fallback) {
    return _write(() => _repository.createProject(), fallback);
  }

  /// SAVE the working-draft configuration with the optimistic-lock version the read returned. [form] is
  /// the secret-free dashboard model. Returns true on a confirmed save; a stale version is refused with
  /// `outcome: conflict` and this returns false without overwriting. [fallback] is already translated.
  ///
  /// [form] is laid OVER what is saved, because the server stores what it is sent as the whole draft:
  /// sending the edited fields alone used to erase the merchant's feature choices. A null value removes
  /// a field.
  Future<bool> saveConfiguration(Map<String, dynamic> form, String fallback) {
    final Map<String, dynamic> merged = <String, dynamic>{...project.value.draftForm, ...form}
      ..removeWhere((_, value) => value == null);

    return _write(() => _repository.saveDraft(merged, rowVersion: project.value.rowVersion), fallback);
  }

  /// The store's builds, newest first, and the state of asking for one.
  final RxList<AppStudioExport> exports = <AppStudioExport>[].obs;
  final RxBool exportsFailed = false.obs;
  final RxBool isGenerating = false.obs;
  final RxString generateMessage = ''.obs;

  /// Read the build history. A failure is SHOWN ([exportsFailed]) unless a list is already on screen:
  /// "no builds yet" would be untrue, and a missed refresh should not take the list away.
  Future<void> loadExports() async {
    bool read = false;
    try {
      final result = await _repository.exports();
      read = result.fold<bool>(
        onSuccess: (data) {
          if (apiRefused(data)) {
            return false;
          }
          exports.assignAll(AppStudioExport.listFrom(jsonMap(apiValueAt(data, ['data']))['exports']));
          return true;
        },
        onFailure: (reason, message, validationErrors) => false,
      );
    } catch (e) {
      AppLog.d('❌ loadAppStudioExports Error: $e');
    }
    exportsFailed.value = !read && exports.isEmpty;
  }

  /// ASK FOR A BUILD. True once it is queued. A refusal that names issues puts them in [validation],
  /// so the merchant sees the same list the check shows.
  Future<bool> generate(String fallback) async {
    if (isGenerating.value) {
      return false;
    }
    isGenerating.value = true;
    generateMessage.value = '';

    try {
      final result = await _repository.generate();
      final bool ok = result.fold<bool>(
        onSuccess: (data) {
          if (apiRefused(data)) {
            generateMessage.value = _refusalText(data, fallback);
            final Map<String, dynamic> refused = jsonMap(apiValueAt(data, ['data']));
            if (refused['issues'] is List) {
              validation.value =
                  AppStudioValidation.fromData(<String, dynamic>{'ok': false, 'issues': refused['issues']});
              hasValidated.value = true;
            }
            return false;
          }
          return true;
        },
        onFailure: (reason, message, validationErrors) {
          generateMessage.value = failureMessage(reason, message, fallback);
          return false;
        },
      );
      if (ok) {
        await loadExports();
      }
      return ok;
    } catch (e) {
      AppLog.d('❌ generateAppStudio Error: $e');
      generateMessage.value = fallback;
      return false;
    } finally {
      isGenerating.value = false;
    }
  }

  /// Load the store's uploaded assets. Silent on failure (the list simply stays as it was); the asset
  /// section is secondary to the project read, so a failed asset fetch never overwrites the project's
  /// own error signal.
  Future<void> loadAssets() async {
    try {
      final result = await _repository.assets();
      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            return;
          }
          assets.assignAll(AppStudioAsset.listFrom(jsonMap(apiValueAt(data, ['data']))['assets']));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadAppStudioAssets onFailure: $reason $message');
        },
      );
    } catch (e) {
      AppLog.d('❌ loadAppStudioAssets Error: $e');
    }
  }

  /// Upload one asset (an app image or a Firebase client file). [kind] is `image`, `firebase_android`
  /// or `firebase_ios`; [filePath] is the picker's local path. Returns true only on a confirmed upload;
  /// the server's refusal (a bad type/size, `firebase_admin_credentials_present`, or the D-019
  /// `firebase_app_already_registered`) arrives at onSuccess as a 200 `status:0` and is surfaced in
  /// [uploadMessage]. On success the refreshed asset list is adopted from the envelope. [fallback] is
  /// already translated by the caller.
  Future<bool> uploadAsset(String kind, String filePath, String fallback) async {
    if (isUploading.value) {
      return false;
    }
    isUploading.value = true;
    uploadMessage.value = '';
    uploadSuccess.value = false;

    try {
      final result = await _repository.uploadAsset(kind, filePath);

      final bool outcome = result.fold<bool>(
        onSuccess: (data) {
          if (apiRefused(data)) {
            uploadSuccess.value = false;
            uploadMessage.value = _refusalText(data, fallback);
            return false;
          }
          final map = jsonMap(apiValueAt(data, ['data']));
          assets.assignAll(AppStudioAsset.listFrom(map['assets']));
          uploadSuccess.value = true;
          uploadMessage.value = apiMessage(data, fallback: fallback);
          return true;
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ uploadAppStudioAsset onFailure: $reason $message');
          uploadSuccess.value = false;
          uploadMessage.value = failureMessage(reason, message, fallback);
          return false;
        },
      );
      return outcome;
    } catch (e) {
      AppLog.d('❌ uploadAppStudioAsset Error: $e');
      uploadSuccess.value = false;
      uploadMessage.value = fallback;
      return false;
    } finally {
      isUploading.value = false;
    }
  }

  /// The last simulated validation preview, and its own state signals (kept apart from the read and the
  /// write so running a preview never disturbs either). [validation] fails closed to `unreadable`.
  final Rx<AppStudioValidation> validation = AppStudioValidation.unreadable().obs;
  final RxBool isValidating = false.obs;
  final RxString validationMessage = ''.obs;

  /// Whether a preview has been run and read in this session (so the screen shows the result panel only
  /// once the merchant has asked for a check, never an empty "0 issues" on first paint).
  final RxBool hasValidated = false.obs;

  /// RUN A SIMULATED validation preview over the saved draft — `GET app-studio/validate`. A refusal
  /// (non-merchant / no store) arrives at onSuccess as a 200 `status:0` and is surfaced in
  /// [validationMessage] without overwriting the last good result. [fallback] is already translated.
  Future<void> validateDraft(String fallback) async {
    if (isValidating.value) {
      return;
    }
    isValidating.value = true;
    validationMessage.value = '';

    try {
      final result = await _repository.validate();
      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            validationMessage.value = _refusalText(data, fallback);
            return;
          }
          validation.value = AppStudioValidation.fromData(jsonMap(apiValueAt(data, ['data'])));
          hasValidated.value = true;
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ validateAppStudio onFailure: $reason $message');
          validationMessage.value = failureMessage(reason, message, fallback);
        },
      );
    } catch (e) {
      AppLog.d('❌ validateAppStudio Error: $e');
      validationMessage.value = fallback;
    } finally {
      isValidating.value = false;
    }
  }

  /// The template's capability MENU merged with the merchant's saved choices, and the save's state.
  /// The template version string is kept for display ('' when none is published yet).
  final RxList<AppStudioCapability> capabilities = <AppStudioCapability>[].obs;
  final RxBool capabilitiesLoaded = false.obs;
  final RxString templateVersion = ''.obs;
  final RxBool isSavingCapabilities = false.obs;
  final RxString capabilityMessage = ''.obs;

  /// Load the capability menu. Silent on failure (secondary to the project read); when no template
  /// version is published the list is simply empty.
  Future<void> loadCapabilities() async {
    try {
      final result = await _repository.capabilities();
      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            return;
          }
          final map = jsonMap(apiValueAt(data, ['data']));
          templateVersion.value = map['template_version']?.toString() ?? '';
          capabilities.assignAll(AppStudioCapability.listFrom(map['capabilities']));
          capabilitiesLoaded.value = true;
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadAppStudioCapabilities onFailure: $reason $message');
        },
      );
    } catch (e) {
      AppLog.d('❌ loadAppStudioCapabilities Error: $e');
    }
  }

  /// Flip one capability locally (a locked one cannot be changed; the server would ignore it anyway).
  /// The change is only persisted on [saveCapabilities].
  void toggleCapability(String key, bool value) {
    final int i = capabilities.indexWhere((c) => c.key == key);
    if (i < 0 || capabilities[i].locked) {
      return;
    }
    capabilities[i] = capabilities[i].copyWith(selected: value);
  }

  /// SAVE the capability choices into the draft (`form.capabilities`), MERGING onto the last-saved form
  /// so identity/branding fields are preserved. Goes through the ordinary draft-save door — there is no
  /// separate capability write door. Returns true on a confirmed save; [fallback] is already translated.
  Future<bool> saveCapabilities(String fallback) async {
    if (isSavingCapabilities.value) {
      return false;
    }
    isSavingCapabilities.value = true;
    capabilityMessage.value = '';

    try {
      final Map<String, dynamic> form = Map<String, dynamic>.from(project.value.draftForm);
      final Map<String, dynamic> caps = <String, dynamic>{};
      for (final c in capabilities) {
        caps[c.key] = c.selected;
      }
      form['capabilities'] = caps;

      final result = await _repository.saveDraft(form, rowVersion: project.value.rowVersion);
      final bool ok = result.fold<bool>(
        onSuccess: (data) {
          if (apiRefused(data)) {
            capabilityMessage.value = _refusalText(data, fallback);
            return false;
          }
          project.value = AppStudioProject.fromData(jsonMap(apiValueAt(data, ['data'])));
          capabilityMessage.value = apiMessage(data, fallback: fallback);
          return true;
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ saveAppStudioCapabilities onFailure: $reason $message');
          capabilityMessage.value = failureMessage(reason, message, fallback);
          return false;
        },
      );
      if (ok) {
        await loadCapabilities();
      }
      return ok;
    } catch (e) {
      AppLog.d('❌ saveAppStudioCapabilities Error: $e');
      capabilityMessage.value = fallback;
      return false;
    } finally {
      isSavingCapabilities.value = false;
    }
  }

  /// Why the server refused, in the merchant's language. The server names the reason by a code and adds an
  /// English sentence, which is shown for a code this version of the app does not know.
  String _refusalText(dynamic data, String fallback) {
    final Map<String, dynamic> refused = jsonMap(apiValueAt(data, ['data']));
    for (final dynamic reason in <dynamic>[refused['code'], refused['outcome']]) {
      final String key = 'app_studio_refused_$reason';
      final String translated = key.tr;
      if (reason is String && translated != key) {
        return translated;
      }
    }
    return apiMessage(data, fallback: fallback);
  }

  /// The shared write flow: run the request, adopt the refreshed project on a confirmed write, and
  /// surface the server's sentence either way.
  Future<bool> _write(Future<Result<Map<String, dynamic>>> Function() request, String fallback) async {
    if (isSaving.value) {
      return false;
    }
    isSaving.value = true;
    writeMessage.value = '';
    writeSuccess.value = false;

    try {
      final result = await request();

      // `fold<bool>` is pinned so the static type is `bool`, not the `FutureOr<bool>` the async
      // context would widen it to (which the analyzer flags as an unawaited Future). Callbacks sync.
      final bool outcome = result.fold<bool>(
        onSuccess: (data) {
          if (apiRefused(data)) {
            writeSuccess.value = false;
            writeMessage.value = _refusalText(data, fallback);
            return false;
          }

          // The write door answers the read envelope, so adopt it — the screen then shows the state
          // read back through the one authority, not what was posted.
          project.value = AppStudioProject.fromData(jsonMap(apiValueAt(data, ['data'])));
          writeSuccess.value = true;
          writeMessage.value = apiMessage(data, fallback: fallback);
          return true;
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ writeAppStudio onFailure: $reason $message');
          writeSuccess.value = false;
          writeMessage.value = failureMessage(reason, message, fallback);
          return false;
        },
      );
      return outcome;
    } catch (e) {
      AppLog.d('❌ writeAppStudio Error: $e');
      writeSuccess.value = false;
      writeMessage.value = fallback;
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}
