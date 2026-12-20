import 'package:get/get.dart';
import 'package:store_go_app/config/repository/merchant_analytics_repository.dart';
import 'package:store_go_app/core/model/merchant_analytics_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `ANA-SUMMARY` — THE MERCHANT ANALYTICS HEADLINE ON THE PHONE: the store's operational KPIs over a
/// period, each stated with the caveats that keep it honest.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// `ApiResponser::error()` answers HTTP **200** with `{"status": 0}`; 401 is never passed on this
/// door (this app force-clears its session on a 401, and a driver's token touching an admin door
/// would log a merchant out of everything). So `apiRefused(data)` is the first question asked. A
/// refusal is most often `no_store` or `not_authorised`.
///
/// -----------------------------------------------------------------------------------------------
/// ERROR BEFORE EMPTY
/// -----------------------------------------------------------------------------------------------
///
/// A failed fetch also leaves the figures unread. Showing a merchant confident zeroes when the
/// request failed is a lie they would act on, so [errorMessage] is kept separately and the screen
/// renders the error first.
class MerchantAnalyticsController extends GetxController {
  MerchantAnalyticsController({MerchantAnalyticsRepository? repository})
      : _repository = repository ?? MerchantAnalyticsRepository();

  final MerchantAnalyticsRepository _repository;

  final Rx<MerchantAnalyticsView> view = MerchantAnalyticsView.empty().obs;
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
      final result = await _repository.merchantAnalytics();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            errorMessage.value = apiMessage(data, fallback: 'merchant_analytics_failed'.tr);
            if (!hasData) {
              view.value = MerchantAnalyticsView.empty();
            }
            return;
          }

          view.value = MerchantAnalyticsView.fromData(apiValueAt(data, ['data']));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadMerchantAnalytics onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'merchant_analytics_failed'.tr);
          if (!hasData) {
            view.value = MerchantAnalyticsView.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadMerchantAnalytics Error: $e');
      errorMessage.value = 'merchant_analytics_failed'.tr;
      if (!hasData) {
        view.value = MerchantAnalyticsView.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}
