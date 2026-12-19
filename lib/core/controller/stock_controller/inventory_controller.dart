import 'package:get/get.dart';
import 'package:store_go_app/config/repository/inventory_repository.dart';
import 'package:store_go_app/core/model/inventory_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `INV-002` / `INV-009` — THE STOCK-LEVELS CATALOGUE ON THE PHONE: the store's products and
/// variants, each with the three quantities a reorder decision needs.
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
/// A failed fetch also leaves the list empty. Telling a merchant their store has no products when the
/// request failed is a lie they would act on. So [errorMessage] is kept separately from a readable
/// empty catalogue and the screen renders the error first.
class InventoryController extends GetxController {
  InventoryController({InventoryRepository? repository})
      : _repository = repository ?? InventoryRepository();

  final InventoryRepository _repository;

  final Rx<InventoryCatalogue> catalogue = InventoryCatalogue.empty().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasAnything => catalogue.value.products.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Load the catalogue. [perPage] and [pageNumber] page the read; the server clamps them.
  Future<void> load({int? perPage, int? pageNumber}) async {
    if (!hasAnything) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.inventory(perPage: perPage, page: pageNumber);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — most often an operator with no store selected, or a staff
            // member who is not the tenant owner. The server's own sentence is the honest thing to
            // print; it is the same vocabulary the web screen prints.
            errorMessage.value = apiMessage(data, fallback: 'inventory_failed'.tr);
            if (!hasAnything) {
              catalogue.value = InventoryCatalogue.empty();
            }
            return;
          }

          catalogue.value = InventoryCatalogue.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadInventory onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'inventory_failed'.tr);
          if (!hasAnything) {
            catalogue.value = InventoryCatalogue.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadInventory Error: $e');
      errorMessage.value = 'inventory_failed'.tr;
      if (!hasAnything) {
        catalogue.value = InventoryCatalogue.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}
