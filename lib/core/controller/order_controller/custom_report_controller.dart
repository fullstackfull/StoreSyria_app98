import 'package:get/get.dart';
import 'package:store_go_app/config/repository/custom_report_repository.dart';
import 'package:store_go_app/core/model/custom_report_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `ANA-003` — THE CUSTOM-REPORT DEFINITIONS JOURNEY ON THE PHONE. The admin-API twin of the web
/// `analytics/reports` screen: list the store's saved definitions, build a new one, delete one.
///
/// A REFUSAL ARRIVES AT `onSuccess` (`ApiResponser::error()` is HTTP 200 `status:0`; never 401 on
/// this family), so `apiRefused(data)` is the first question on every call — most often an operator
/// with no store, or a staff member without `Manage Reports`. ERROR BEFORE EMPTY: a failed read keeps
/// [errorMessage] and the screen renders it rather than a false "no reports yet". The save and delete
/// return a [CustomReportWriteResult] so the screen can highlight the one field a bad save names and
/// show the server's own refusal sentence, then reload the list on success.
class CustomReportController extends GetxController {
  CustomReportController({CustomReportRepository? repository})
      : _repository = repository ?? CustomReportRepository();

  final CustomReportRepository _repository;

  final Rx<CustomReportLibrary> library = CustomReportLibrary.empty.obs;
  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasData => library.value.readable;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    if (!hasData) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.library();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            errorMessage.value = apiMessage(data, fallback: 'custom_reports_failed'.tr);
            return;
          }
          library.value = CustomReportLibrary.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ custom reports load: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'custom_reports_failed'.tr);
        },
      );
    } catch (e) {
      AppLog.d('❌ custom reports load threw: $e');
      errorMessage.value = 'custom_reports_failed'.tr;
    } finally {
      isLoading.value = false;
    }
  }

  /// SAVE OR REPLACE [definition]. Returns the outcome; on success the caller reloads the list.
  Future<CustomReportWriteResult> save(CustomReportDefinition definition) async {
    isSaving.value = true;
    try {
      final result = await _repository.save(definition.toBody());

      final CustomReportWriteResult outcome = result.fold(
        onSuccess: (data) {
          final o = CustomReportWriteResult.fromResponse(data);
          if (o.ok) {
            // A reload reconciles the list and the server's canonical ordering.
            load();
          }
          return o;
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ custom report save: $reason $message');
          return CustomReportWriteResult.offline;
        },
      );
      return outcome;
    } catch (e) {
      AppLog.d('❌ custom report save threw: $e');
      return CustomReportWriteResult.offline;
    } finally {
      isSaving.value = false;
    }
  }

  /// RUN the definition named [name] and return its result. A refusal (status 0) comes back as a
  /// [CustomReportResult] with `readable == false` and the server's sentence in `error`.
  Future<CustomReportResult> runReport(String name) async {
    try {
      final result = await _repository.run(name);

      final CustomReportResult out = result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            return CustomReportResult.failed(apiMessage(data, fallback: 'custom_reports_run_failed'.tr));
          }
          return CustomReportResult.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ custom report run: $reason $message');
          return CustomReportResult.failed(failureMessage(reason, message, 'custom_reports_run_failed'.tr));
        },
      );
      return out;
    } catch (e) {
      AppLog.d('❌ custom report run threw: $e');
      return CustomReportResult.failed('custom_reports_run_failed'.tr);
    }
  }

  /// DELETE the definition named [name]. Returns the outcome; on success the caller reloads the list.
  Future<CustomReportWriteResult> remove(String name) async {
    isSaving.value = true;
    try {
      final result = await _repository.remove(name);

      final CustomReportWriteResult outcome = result.fold(
        onSuccess: (data) {
          final o = CustomReportWriteResult.fromResponse(data);
          if (o.ok) {
            load();
          }
          return o;
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ custom report delete: $reason $message');
          return CustomReportWriteResult.offline;
        },
      );
      return outcome;
    } catch (e) {
      AppLog.d('❌ custom report delete threw: $e');
      return CustomReportWriteResult.offline;
    } finally {
      isSaving.value = false;
    }
  }
}
