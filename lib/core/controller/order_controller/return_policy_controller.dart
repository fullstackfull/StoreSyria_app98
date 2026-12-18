import 'package:get/get.dart';
import 'package:store_go_app/config/repository/return_policy_repository.dart';
import 'package:store_go_app/core/model/return_policy_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `RET-02` — THE RETURN WINDOW ON THE PHONE: the figure the storefront refund gate enforces, and the
/// reasons it can never bound.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// `ApiResponser::error()` answers HTTP **200** with `{"status": 0}`; 401 has to be passed explicitly
/// and this door deliberately never passes it, because this app force-clears its session on a 401 and
/// a driver's token touching an admin door would log a merchant out of everything. So the transport
/// succeeds while the operation does not, and `apiRefused(data)` is the first question asked. A
/// refusal is most often `no_store` (an operator who named none) or `not_authorised`.
///
/// -----------------------------------------------------------------------------------------------
/// ERROR BEFORE A READABLE VIEW
/// -----------------------------------------------------------------------------------------------
///
/// A failed fetch leaves no window to show. Showing a merchant "14 days" (the default) when the read
/// actually failed would be a figure they could act on wrongly, so [errorMessage] is kept separately
/// and the screen renders the error first rather than a defaulted window.
class ReturnPolicyController extends GetxController {
  ReturnPolicyController({ReturnPolicyRepository? repository})
      : _repository = repository ?? ReturnPolicyRepository();

  final ReturnPolicyRepository _repository;

  final Rx<ReturnPolicyView> view = ReturnPolicyView.empty().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasData => view.value.readable;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Load the return policy.
  Future<void> load() async {
    if (!hasData) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.returnPolicy();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — the server's own sentence is the honest thing to print.
            errorMessage.value = apiMessage(data, fallback: 'return_policy_failed'.tr);
            if (!hasData) {
              view.value = ReturnPolicyView.empty();
            }
            return;
          }

          view.value = ReturnPolicyView.fromData(apiValueAt(data, ['data']));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadReturnPolicy onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'return_policy_failed'.tr);
          if (!hasData) {
            view.value = ReturnPolicyView.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadReturnPolicy Error: $e');
      errorMessage.value = 'return_policy_failed'.tr;
      if (!hasData) {
        view.value = ReturnPolicyView.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}
