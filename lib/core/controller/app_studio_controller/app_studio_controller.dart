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
            errorMessage.value = apiMessage(data, fallback: 'app_studio_failed'.tr);
            if (!hasProject) {
              project.value = AppStudioProject.unreadable();
            }
            return;
          }

          project.value = AppStudioProject.fromData(jsonMap(apiValueAt(data, ['data'])));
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
  Future<bool> saveConfiguration(Map<String, dynamic> form, String fallback) {
    return _write(() => _repository.saveDraft(form, rowVersion: project.value.rowVersion), fallback);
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
            writeMessage.value = apiMessage(data, fallback: fallback);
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
