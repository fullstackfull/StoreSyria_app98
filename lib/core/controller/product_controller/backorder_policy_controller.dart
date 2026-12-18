import 'package:get/get.dart';
import 'package:store_go_app/config/repository/backorder_policy_repository.dart';
import 'package:store_go_app/core/model/backorder_policy_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `INV-006(b)` — THE BACKORDER POLICY ON THE PHONE: which of a store's products permit ordering
/// beyond available stock, their promised-restock dates, and the choice a new product lands on.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// `ApiResponser::error()` answers HTTP **200** with `{"status": 0}`; 401 has to be passed explicitly
/// and this door deliberately never passes it, because this app force-clears its session on a 401 and
/// a driver's or shopper's token touching an admin door would log a merchant out of everything. So the
/// transport succeeds while the operation does not, and `apiRefused(data)` is the first question asked.
///
/// -----------------------------------------------------------------------------------------------
/// ERROR BEFORE EMPTY
/// -----------------------------------------------------------------------------------------------
///
/// A failed fetch also leaves the list empty. Telling a merchant their store has no backorder products
/// when the request failed is a lie they would act on. So [errorMessage] is kept separately from a
/// readable empty list and the screen renders the error first.
class BackorderPolicyController extends GetxController {
  BackorderPolicyController({BackorderPolicyRepository? repository})
      : _repository = repository ?? BackorderPolicyRepository();

  final BackorderPolicyRepository _repository;

  final Rx<BackorderPolicyPage> page = BackorderPolicyPage.empty().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasAnything => page.value.products.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Load the policy. [perPage] and [pageNumber] page the read; the server clamps them.
  Future<void> load({int? perPage, int? pageNumber}) async {
    if (!hasAnything) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.policy(perPage: perPage, page: pageNumber);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — most often `Manage Products` withheld, or an operator with
            // no store selected. The server's own sentence is the honest thing to print; it is the
            // same vocabulary the web screen prints.
            errorMessage.value = apiMessage(data, fallback: 'backorder_policy_failed'.tr);
            if (!hasAnything) {
              page.value = BackorderPolicyPage.empty();
            }
            return;
          }

          page.value = BackorderPolicyPage.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadBackorderPolicy onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'backorder_policy_failed'.tr);
          if (!hasAnything) {
            page.value = BackorderPolicyPage.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadBackorderPolicy Error: $e');
      errorMessage.value = 'backorder_policy_failed'.tr;
      if (!hasAnything) {
        page.value = BackorderPolicyPage.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}
