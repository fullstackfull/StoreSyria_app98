import 'package:get/get.dart';
import 'package:store_go_app/config/repository/loyalty_programme_repository.dart';
import 'package:store_go_app/core/model/loyalty_programme_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `MKT-005(a)` — THE FIRST-PARTY LOYALTY PROGRAMME ON THE PHONE: the merchant's rules and a summary
/// of what the programme has done, read-only.
///
/// A REFUSAL ARRIVES AT `onSuccess`. `ApiResponser::error()` answers HTTP **200** with
/// `{"status": 0}`; 401 is never passed on this door, because the app force-clears its session on a
/// 401 and a driver's or shopper's token touching an admin door would log a merchant out of
/// everything. So the transport succeeds while the operation does not, and `apiRefused(data)` is the
/// first question asked — most often an operator with no store selected, or a staff member without
/// `Manage Loyalty`.
///
/// ERROR BEFORE EMPTY. A failed fetch also leaves the view unreadable; telling a merchant their
/// programme is off when the request failed is a lie they would act on, so [errorMessage] is kept
/// apart from a readable view and the screen renders the error first.
class LoyaltyProgrammeController extends GetxController {
  LoyaltyProgrammeController({LoyaltyProgrammeRepository? repository})
      : _repository = repository ?? LoyaltyProgrammeRepository();

  final LoyaltyProgrammeRepository _repository;

  final Rx<LoyaltyView> view = LoyaltyView.empty().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasData => view.value.readable;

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
      final result = await _repository.loyaltyProgramme();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            errorMessage.value = apiMessage(data, fallback: 'loyalty_programme_failed'.tr);
            if (!hasData) {
              view.value = LoyaltyView.empty();
            }
            return;
          }

          view.value = LoyaltyView.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadLoyaltyProgramme onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'loyalty_programme_failed'.tr);
          if (!hasData) {
            view.value = LoyaltyView.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadLoyaltyProgramme Error: $e');
      errorMessage.value = 'loyalty_programme_failed'.tr;
      if (!hasData) {
        view.value = LoyaltyView.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}
