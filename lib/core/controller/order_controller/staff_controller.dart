import 'package:get/get.dart';
import 'package:store_go_app/config/repository/staff_repository.dart';
import 'package:store_go_app/core/model/staff_member_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `STAFF-001` — THE MERCHANT'S TEAM ON THE PHONE, READ-ONLY.
///
/// A REFUSAL ARRIVES AT `onSuccess` (`ApiResponser::error()` is HTTP 200 `status:0`; never 401 on
/// this family), so `apiRefused(data)` is the first question — most often a staff member without
/// `Manage User`, or the platform operator (who is refused by name on this surface). ERROR BEFORE
/// EMPTY: a failed read keeps [errorMessage] and the screen renders it rather than a false "no team".
class StaffController extends GetxController {
  StaffController({StaffRepository? repository}) : _repository = repository ?? StaffRepository();

  final StaffRepository _repository;

  final Rx<StaffRoster> roster = StaffRoster.empty.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasData => roster.value.readable;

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
      final result = await _repository.staff();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            errorMessage.value = apiMessage(data, fallback: 'store_staff_failed'.tr);
            return;
          }
          roster.value = StaffRoster.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ store staff load: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'store_staff_failed'.tr);
        },
      );
    } catch (e) {
      AppLog.d('❌ store staff load threw: $e');
      errorMessage.value = 'store_staff_failed'.tr;
    } finally {
      isLoading.value = false;
    }
  }
}
