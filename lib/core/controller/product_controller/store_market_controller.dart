import 'package:get/get.dart';
import 'package:store_go_app/config/repository/store_market_repository.dart';
import 'package:store_go_app/core/model/store_market_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `PRICE-002(c)` — THE STORE'S MARKETS ON THE PHONE: the regions a store sells into, which one is
/// the default a shopper is priced in before choosing, and how many price rows each one carries.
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
/// A failed fetch also leaves the list empty. Telling a merchant their store has no markets when the
/// request failed is a lie they would act on. So [errorMessage] is kept separately from a readable
/// empty list and the screen renders the error first.
class StoreMarketController extends GetxController {
  StoreMarketController({StoreMarketRepository? repository})
      : _repository = repository ?? StoreMarketRepository();

  final StoreMarketRepository _repository;

  final Rx<StoreMarketPage> page = StoreMarketPage.empty().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasAnything => page.value.markets.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Load the markets. [perPage] and [pageNumber] page the read; the server clamps them.
  Future<void> load({int? perPage, int? pageNumber}) async {
    if (!hasAnything) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.storeMarkets(perPage: perPage, page: pageNumber);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — most often an operator with no store selected, or a staff
            // member who is not the tenant owner. The server's own sentence is the honest thing to
            // print; it is the same vocabulary the web screen prints.
            errorMessage.value = apiMessage(data, fallback: 'store_markets_failed'.tr);
            if (!hasAnything) {
              page.value = StoreMarketPage.empty();
            }
            return;
          }

          page.value = StoreMarketPage.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadStoreMarkets onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'store_markets_failed'.tr);
          if (!hasAnything) {
            page.value = StoreMarketPage.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadStoreMarkets Error: $e');
      errorMessage.value = 'store_markets_failed'.tr;
      if (!hasAnything) {
        page.value = StoreMarketPage.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}
