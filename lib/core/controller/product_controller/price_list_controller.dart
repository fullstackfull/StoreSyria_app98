import 'package:get/get.dart';
import 'package:store_go_app/config/repository/price_list_repository.dart';
import 'package:store_go_app/core/model/price_list_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `PRICE-002(b)` — THE STORE'S PRICE LISTS ON THE PHONE: the per-product base prices with their
/// customer segment, market, priority and active flag.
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
/// A failed fetch also leaves the list empty. Telling a merchant their store has no price lists when
/// the request failed is a lie they would act on. So [errorMessage] is kept separately from a readable
/// empty list and the screen renders the error first.
class PriceListController extends GetxController {
  PriceListController({PriceListRepository? repository})
      : _repository = repository ?? PriceListRepository();

  final PriceListRepository _repository;

  final Rx<PriceListPage> page = PriceListPage.empty().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasAnything => page.value.rows.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Load the price lists. [perPage] and [pageNumber] page the read; the server clamps them.
  Future<void> load({int? perPage, int? pageNumber}) async {
    if (!hasAnything) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.priceLists(perPage: perPage, page: pageNumber);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — most often an operator with no store selected, or a staff
            // member who is not the tenant owner. The server's own sentence is the honest thing to
            // print; it is the same vocabulary the web screen prints.
            errorMessage.value = apiMessage(data, fallback: 'price_lists_failed'.tr);
            if (!hasAnything) {
              page.value = PriceListPage.empty();
            }
            return;
          }

          page.value = PriceListPage.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadPriceLists onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'price_lists_failed'.tr);
          if (!hasAnything) {
            page.value = PriceListPage.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadPriceLists Error: $e');
      errorMessage.value = 'price_lists_failed'.tr;
      if (!hasAnything) {
        page.value = PriceListPage.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}
