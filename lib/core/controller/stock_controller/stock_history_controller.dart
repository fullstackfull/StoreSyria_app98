import 'package:get/get.dart';
import 'package:store_go_app/config/repository/stock_history_repository.dart';
import 'package:store_go_app/core/model/stock_history_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `INV-003` — ONE PRODUCT'S STOCK-MOVEMENT HISTORY ON THE PHONE: the time-ordered answer to
/// *"why is this 7 and not 9"*.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// `ApiResponser::error()` answers HTTP **200** with `{"status": 0}`; 401 has to be passed explicitly
/// and this door deliberately never passes it, because this app force-clears its session on a 401 and
/// a driver's token touching an admin door would log a merchant out of everything. So the transport
/// succeeds while the operation does not, and `apiRefused(data)` is the first question asked. A
/// refusal is most often `not_found` (the product), `foreign_product` (another store's), `no_store`
/// (an operator who named none), or `not_authorised`.
///
/// -----------------------------------------------------------------------------------------------
/// ERROR BEFORE EMPTY
/// -----------------------------------------------------------------------------------------------
///
/// A failed fetch also leaves the history empty. Telling a merchant their product has no recorded
/// movements when the request failed is a lie they would act on. So [errorMessage] is kept separately
/// from a readable empty history and the screen renders the error first.
class StockHistoryController extends GetxController {
  StockHistoryController({required this.productId, this.productName, StockHistoryRepository? repository})
      : _repository = repository ?? StockHistoryRepository();

  final int productId;

  /// The name as the caller already knew it (from the stock-levels row), shown while the header
  /// loads and as a fallback if the payload carries none.
  final String? productName;

  final StockHistoryRepository _repository;

  final Rx<StockHistoryView> view = StockHistoryView.empty().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasData => view.value.readable;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Load the product's history. [limit] bounds the read; the server clamps it.
  Future<void> load({int? limit}) async {
    if (!hasData) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.stockHistory(productId, limit: limit);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — the server's own sentence is the honest thing to print.
            errorMessage.value = apiMessage(data, fallback: 'stock_history_failed'.tr);
            if (!hasData) {
              view.value = StockHistoryView.empty();
            }
            return;
          }

          view.value = StockHistoryView.fromData(apiValueAt(data, ['data']));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadStockHistory onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'stock_history_failed'.tr);
          if (!hasData) {
            view.value = StockHistoryView.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadStockHistory Error: $e');
      errorMessage.value = 'stock_history_failed'.tr;
      if (!hasData) {
        view.value = StockHistoryView.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}
