import 'package:get/get.dart';
import 'package:store_go_app/config/repository/price_explanation_repository.dart';
import 'package:store_go_app/core/model/price_explanation_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `PRICE-006` — the price-explanation screen's state.
///
/// ONE GET, held per product so two products opened in turn do not share one breakdown. The screen
/// `Get.put`s it with the product id as the tag and `Get.delete`s it on dispose, the same lifecycle
/// the warehouse screen uses.
///
/// **THE REFUSAL AND THE FAULT ARE KEPT APART, for the reason the warehouse controller's docblock
/// gives.** `ApiResponser::error()` answers HTTP **200** with `status: 0`, so a refusal (not
/// permitted, no store selected, no such product in this store) and a success arrive down the same
/// pipe. The refusal is reported in the SERVER's own words through [errorMessage]; a network fault
/// keeps the screen's own fallback. A screen that printed "could not load" for a permission refusal
/// would send a merchant hunting a network fault that is not there — the shape
/// `denial_not_empty_success_test` exists to catch.
class PriceExplanationController extends GetxController {
  PriceExplanationController({
    PriceExplanationRepository? repository,
    required this.productId,
    this.variantId = 0,
    this.qty = 1,
  }) : _repository = repository ?? PriceExplanationRepository();

  final PriceExplanationRepository _repository;

  final int productId;
  final int variantId;
  final int qty;

  final Rx<PriceExplanationResult> result = PriceExplanationResult.empty().obs;

  final RxBool isLoading = false.obs;

  /// The reason a load was refused, in the server's own words where it gave any. Empty on success.
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    isLoading.value = true;
    errorMessage.value = '';

    try {
      final response = await _repository.show(
        productId,
        variantId: variantId,
        qty: qty,
      );

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // THE SERVER'S SENTENCE, NOT A GENERIC ONE. Each refusal — the permission, no store
            // chosen, no such product in this store — sends a merchant to a different place.
            errorMessage.value = apiMessage(data, fallback: 'price_explanation_failed'.tr);
            result.value = PriceExplanationResult.empty();
            return;
          }

          final payload = data['data'];
          result.value = PriceExplanationResult.fromData(
            payload is Map ? Map<String, dynamic>.from(payload) : null,
          );
        },
        onFailure: (reason, message, errors) {
          AppLog.d('price explanation fetch failed: $message');
          errorMessage.value = failureMessage(
            reason,
            message,
            'price_explanation_failed'.tr,
          );
          result.value = PriceExplanationResult.empty();
        },
      );
    } catch (e) {
      AppLog.d('price explanation fetch threw: $e');
      errorMessage.value = 'connection_failed'.tr;
      result.value = PriceExplanationResult.empty();
    }

    isLoading.value = false;
  }
}
