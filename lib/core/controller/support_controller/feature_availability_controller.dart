import 'package:get/get.dart';
import 'package:store_go_app/config/repository/feature_availability_repository.dart';
import 'package:store_go_app/core/model/merchant_feature_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `GAP-1045` / ruling `J47` -- the feature-availability screen's state.
///
/// -----------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE -- see
/// `ReleaseNotesController` for the whole argument. `ApiResponser::error()`
/// answers HTTP 200 with `{"status": 0}`, so the transport succeeds and the
/// operation does not.
///
/// -----------------------------------------------------------------------------
/// ERROR BEFORE EMPTY, AND ON THIS SCREEN THE TWO ARE EASIEST TO CONFUSE.
///
/// An empty list is a REAL ANSWER here and a common one: the operator has
/// disclosed no feature, this store has no merchant-visible feature governed, or
/// no store resolved. A failed fetch leaves the list empty too -- so without a
/// separate error state a merchant whose network dropped would read the empty
/// state and conclude their account has nothing, which is the one wrong thing
/// this screen could tell them.
///
/// AND THE EMPTY STATE DOES NOT GUESS WHY. The server deliberately sends no
/// discriminator between its three empty cases, because two of the three are
/// internal facts; a client that inferred one would be reintroducing the
/// distinction `J47` forbids.
class FeatureAvailabilityController extends GetxController {
  final FeatureAvailabilityRepository _repository =
      FeatureAvailabilityRepository();

  final RxList<MerchantFeature> features = <MerchantFeature>[].obs;

  /// How many of the listed features this account has. Shown as a summary line,
  /// and kept as its own observable rather than computed in the view so the
  /// screen rebuilds once per fetch instead of once per frame.
  final RxInt availableCount = 0.obs;

  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    getMyFeatures();
  }

  Future<void> getMyFeatures() async {
    if (features.isEmpty) {
      isLoading.value = true;
    }

    errorMessage.value = '';

    try {
      final response = await _repository.getMyFeatures();

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0`. See the class docblock.
            if (features.isEmpty) {
              errorMessage.value = apiMessage(
                data,
                fallback: 'my_features_failed'.tr,
              );
            }
            return;
          }

          final model = MyFeaturesModel.fromJson(data);

          features.value = model.features;
          availableCount.value = model.availableCount;
          features.refresh();
        },
        onFailure: (reason, message, errors) {
          AppLog.d('my-features fetch failed: $message');

          if (features.isEmpty) {
            errorMessage.value = failureMessage(
              reason,
              message,
              'my_features_failed'.tr,
            );
          }
        },
      );
    } catch (e) {
      AppLog.d('my-features fetch threw: $e');

      if (features.isEmpty) {
        errorMessage.value = 'connection_failed'.tr;
      }
    }

    isLoading.value = false;
  }
}
