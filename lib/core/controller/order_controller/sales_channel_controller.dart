import 'package:get/get.dart';
import 'package:store_go_app/config/repository/sales_channel_repository.dart';
import 'package:store_go_app/core/model/sales_channel_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `CHAN-001` — THE SALES-CHANNEL LIST ON THE PHONE: every channel the store registered, whether it
/// is in step or failing, and the external orders claimed.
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
/// A failed fetch also leaves the list empty. Telling a merchant they have no channels when the
/// request failed is a lie they would act on, so [errorMessage] is kept separately and the screen
/// renders the error first.
class SalesChannelController extends GetxController {
  SalesChannelController({SalesChannelRepository? repository})
      : _repository = repository ?? SalesChannelRepository();

  final SalesChannelRepository _repository;

  final Rx<SalesChannelView> view = SalesChannelView.empty().obs;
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
      final result = await _repository.salesChannels();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            errorMessage.value = apiMessage(data, fallback: 'sales_channels_failed'.tr);
            if (!hasData) {
              view.value = SalesChannelView.empty();
            }
            return;
          }

          view.value = SalesChannelView.fromData(apiValueAt(data, ['data']));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadSalesChannels onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'sales_channels_failed'.tr);
          if (!hasData) {
            view.value = SalesChannelView.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadSalesChannels Error: $e');
      errorMessage.value = 'sales_channels_failed'.tr;
      if (!hasData) {
        view.value = SalesChannelView.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}
