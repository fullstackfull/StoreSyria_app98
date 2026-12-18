import 'package:get/get.dart';
import 'package:store_go_app/config/repository/tax_rate_repository.dart';
import 'package:store_go_app/core/model/tax_rate_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `TAX-RATES` — THE STORE'S TAX CLASSES AND RATES ON THE PHONE: what percentage each class charges
/// and where it applies.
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
/// A failed fetch also leaves the list empty. Telling a merchant they have no tax classes when the
/// request failed is a lie they would act on, so [errorMessage] is kept separately and the screen
/// renders the error first.
class TaxRateController extends GetxController {
  TaxRateController({TaxRateRepository? repository})
      : _repository = repository ?? TaxRateRepository();

  final TaxRateRepository _repository;

  final Rx<TaxRatesView> view = TaxRatesView.empty().obs;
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
      final result = await _repository.taxRates();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            errorMessage.value = apiMessage(data, fallback: 'tax_rates_failed'.tr);
            if (!hasData) {
              view.value = TaxRatesView.empty();
            }
            return;
          }

          view.value = TaxRatesView.fromData(apiValueAt(data, ['data']));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadTaxRates onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'tax_rates_failed'.tr);
          if (!hasData) {
            view.value = TaxRatesView.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadTaxRates Error: $e');
      errorMessage.value = 'tax_rates_failed'.tr;
      if (!hasData) {
        view.value = TaxRatesView.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}
