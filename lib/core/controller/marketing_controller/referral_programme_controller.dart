import 'package:get/get.dart';
import 'package:store_go_app/config/repository/referral_programme_repository.dart';
import 'package:store_go_app/core/model/referral_programme_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `MKT-005(a)` — THE FIRST-PARTY REFERRAL PROGRAMME ON THE PHONE: the rule the plan sets and a
/// summary of what the programme has done, read-only. The sibling of `LoyaltyProgrammeController`.
///
/// A REFUSAL ARRIVES AT `onSuccess`. `ApiResponser::error()` answers HTTP **200** with
/// `{"status": 0}`; 401 is never passed on this door, because the app force-clears its session on a
/// 401 and a driver's or shopper's token touching an admin door would log a merchant out of
/// everything. So the transport succeeds while the operation does not, and `apiRefused(data)` is the
/// first question asked — most often an operator with no store selected, or a staff member without
/// `Manage Referrals`.
///
/// ERROR BEFORE EMPTY. A failed fetch also leaves the view unreadable; telling a merchant their
/// programme is off when the request failed is a lie they would act on, so [errorMessage] is kept
/// apart from a readable view and the screen renders the error first.
class ReferralProgrammeController extends GetxController {
  ReferralProgrammeController({ReferralProgrammeRepository? repository})
      : _repository = repository ?? ReferralProgrammeRepository();

  final ReferralProgrammeRepository _repository;

  final Rx<ReferralView> view = ReferralView.empty().obs;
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
      final result = await _repository.referralProgramme();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            errorMessage.value = apiMessage(data, fallback: 'referral_programme_failed'.tr);
            if (!hasData) {
              view.value = ReferralView.empty();
            }
            return;
          }

          view.value = ReferralView.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadReferralProgramme onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'referral_programme_failed'.tr);
          if (!hasData) {
            view.value = ReferralView.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadReferralProgramme Error: $e');
      errorMessage.value = 'referral_programme_failed'.tr;
      if (!hasData) {
        view.value = ReferralView.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}
