import 'package:get/get.dart';
import 'package:store_go_app/config/repository/store_role_repository.dart';
import 'package:store_go_app/core/model/store_role_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `ROLE-001` — THE STORE'S ROLES ON THE PHONE, READ-ONLY. The companion to the staff controller.
///
/// A REFUSAL ARRIVES AT `onSuccess` (`ApiResponser::error()` is HTTP 200 `status:0`; never 401), so
/// `apiRefused(data)` is the first question — most often a staff member without `Manage Role`, or
/// the platform operator (refused by name on this surface). ERROR BEFORE EMPTY.
class StoreRoleController extends GetxController {
  StoreRoleController({StoreRoleRepository? repository})
      : _repository = repository ?? StoreRoleRepository();

  final StoreRoleRepository _repository;

  final Rx<StoreRoleList> roster = StoreRoleList.empty.obs;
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
      final result = await _repository.roles();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            errorMessage.value = apiMessage(data, fallback: 'store_roles_failed'.tr);
            return;
          }
          roster.value = StoreRoleList.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ store roles load: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'store_roles_failed'.tr);
        },
      );
    } catch (e) {
      AppLog.d('❌ store roles load threw: $e');
      errorMessage.value = 'store_roles_failed'.tr;
    } finally {
      isLoading.value = false;
    }
  }
}
