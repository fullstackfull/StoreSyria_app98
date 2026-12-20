import 'package:get/get.dart';
import 'package:store_go_app/config/repository/tax_rate_repository.dart';
import 'package:store_go_app/core/model/tax_rate_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';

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

  /// A write (create/update/delete a rate) is in flight. The form disables its submit while true,
  /// so a double-tap cannot post twice.
  final RxBool isSaving = false.obs;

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

  /// -----------------------------------------------------------------------------------------------
  /// THE RATE WRITES — create / edit / delete a tax METHOD under a class
  /// -----------------------------------------------------------------------------------------------
  ///
  /// A REFUSAL ARRIVES AT `onSuccess` (HTTP 200 `{status:0}`), exactly as on the read, so each write
  /// asks `apiRefused(data)` before claiming success. A server-composed refusal message is surfaced
  /// verbatim; a transport failure gets the local fallback. On success the list is re-read so the
  /// screen shows the server's own state, never an optimistic guess the server might not have written
  /// (the F263/AUD-4 checks run server-side and can reject). Each returns whether the write landed, so
  /// the form knows to close.
  Future<bool> createMethod({
    required int taxClassId,
    required String name,
    required String taxRate,
    required int priority,
    required bool shippingTaxed,
    int? countryId,
    int? stateId,
    int? cityId,
  }) {
    return _write(() => _repository.createMethod(
          taxClassId: taxClassId,
          name: name,
          taxRate: taxRate,
          priority: priority,
          shippingTaxed: shippingTaxed,
          countryId: countryId,
          stateId: stateId,
          cityId: cityId,
        ));
  }

  Future<bool> updateMethod({
    required int taxMethodId,
    required String name,
    required String taxRate,
    required int priority,
    required bool shippingTaxed,
    int? countryId,
    int? stateId,
    int? cityId,
  }) {
    return _write(() => _repository.updateMethod(
          taxMethodId: taxMethodId,
          name: name,
          taxRate: taxRate,
          priority: priority,
          shippingTaxed: shippingTaxed,
          countryId: countryId,
          stateId: stateId,
          cityId: cityId,
        ));
  }

  Future<bool> deleteMethod({required int taxMethodId}) {
    return _write(() => _repository.deleteMethod(taxMethodId: taxMethodId));
  }

  /// The one write path all three share: run the call, decide landed-or-not the same way for each,
  /// toast once, reload on success. Keeps the refusal/empty/failure discipline in a single place so
  /// the three doors cannot drift apart.
  Future<bool> _write(Future<Result<Map<String, dynamic>>> Function() call) async {
    if (isSaving.value) {
      return false;
    }
    isSaving.value = true;

    try {
      final result = await call();

      final bool landed = result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            commonToast(
              apiMessage(data, fallback: 'tax_rates_write_failed'.tr),
              type: AppSnackBarType.error,
            );
            return false;
          }

          commonToast(
            apiMessage(data, fallback: 'tax_rates_write_saved'.tr),
            type: AppSnackBarType.success,
          );
          return true;
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ taxMethodWrite onFailure: $reason $message');
          commonToast(
            failureMessage(reason, message, 'tax_rates_write_failed'.tr),
            type: AppSnackBarType.error,
          );
          return false;
        },
      );

      // Re-read on success so the screen shows the server's own state, never an optimistic guess the
      // server's F263/AUD-4 checks might have rejected.
      if (landed) {
        await load();
      }
      return landed;
    } catch (e) {
      AppLog.d('❌ taxMethodWrite Error: $e');
      commonToast('tax_rates_write_failed'.tr, type: AppSnackBarType.error);
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}
