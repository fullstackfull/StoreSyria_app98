import 'package:get/get.dart';
import 'package:store_go_app/config/repository/campaign_repository.dart';
import 'package:store_go_app/core/model/campaign_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `MKT-camp` — THE MERCHANT'S MARKETING CAMPAIGNS ON THE PHONE, READ-ONLY. The sibling of the
/// loyalty/referral controllers.
///
/// A REFUSAL ARRIVES AT `onSuccess` (`ApiResponser::error()` is HTTP 200 `status:0`; never 401 on
/// this family), so `apiRefused(data)` is the first question — most often an operator with no store,
/// or a staff member without `Manage Campaigns`. ERROR BEFORE EMPTY: a failed read keeps
/// [errorMessage] and the screen renders it rather than a false "no campaigns yet".
class CampaignController extends GetxController {
  CampaignController({CampaignRepository? repository})
      : _repository = repository ?? CampaignRepository();

  final CampaignRepository _repository;

  final Rx<CampaignPage> page = CampaignPage.empty.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasData => page.value.readable;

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
      final result = await _repository.campaigns();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            errorMessage.value = apiMessage(data, fallback: 'campaigns_failed'.tr);
            return;
          }
          page.value = CampaignPage.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ campaigns load: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'campaigns_failed'.tr);
        },
      );
    } catch (e) {
      AppLog.d('❌ campaigns load threw: $e');
      errorMessage.value = 'campaigns_failed'.tr;
    } finally {
      isLoading.value = false;
    }
  }
}
