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

  /// Write state, kept apart from [isLoading]/[errorMessage] so a save's progress and its outcome
  /// never overwrite the list's own loading/error signals. [writeMessage] carries the server's own
  /// sentence (success or refusal) for a snackbar; [writeSuccess] says which it was.
  final RxBool isSaving = false.obs;
  final RxString writeMessage = ''.obs;
  final RxBool writeSuccess = false.obs;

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

  /// CREATE a price-list row. Returns true only when the server confirmed the write; [writeMessage]
  /// then carries the success sentence and [page] holds the refreshed list the server returned.
  Future<bool> createPrice({
    required int productId,
    required String unitPrice,
    int? marketId,
    required int priority,
    required bool isActive,
  }) {
    return _write(
      () => _repository.createPriceList(
        productId: productId,
        unitPrice: unitPrice,
        marketId: marketId,
        priority: priority,
        isActive: isActive,
      ),
      'price_lists_save_failed'.tr,
    );
  }

  /// RE-PRICE / RE-TARGET an existing row. The product and segment are not touched (the web twin does
  /// not touch them either); only the price, market, priority and active flag change.
  Future<bool> updatePrice({
    required int id,
    required String unitPrice,
    required int? marketId,
    required int priority,
    required bool isActive,
  }) {
    return _write(
      () => _repository.updatePriceList(
        id: id,
        unitPrice: unitPrice,
        marketId: marketId,
        priority: priority,
        isActive: isActive,
      ),
      'price_lists_save_failed'.tr,
    );
  }

  /// REMOVE a row.
  Future<bool> deletePrice({required int id}) {
    return _write(
      () => _repository.deletePriceList(id: id),
      'price_lists_remove_failed'.tr,
    );
  }

  /// The shared write path: run [request], fold the result, and on a confirmed write adopt the fresh
  /// list the door returned so the screen shows the server's state, never a client-side guess. A
  /// refusal (HTTP 200 + `status: 0`) is checked at `onSuccess` because this door never sends a 401.
  /// [fallback] is ALREADY TRANSLATED by the caller (`'...'.tr`), not a key — so every `.tr` in this
  /// surface stays a literal at its call site, which the `.tr`-on-non-literal census pins.
  Future<bool> _write(
    Future<dynamic> Function() request,
    String fallback,
  ) async {
    if (isSaving.value) {
      return false;
    }
    isSaving.value = true;
    writeMessage.value = '';
    writeSuccess.value = false;

    try {
      final result = await request();

      return result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            writeSuccess.value = false;
            writeMessage.value = apiMessage(data, fallback: fallback);
            return false;
          }

          // The write doors return the refreshed list envelope under `data`, exactly as the read door
          // does, so the screen can adopt it without a second round-trip.
          page.value = PriceListPage.fromData(jsonMap(apiValueAt(data, ['data'])));
          writeSuccess.value = true;
          writeMessage.value = apiMessage(data, fallback: fallback);
          return true;
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ priceList write onFailure: $reason $message');
          writeSuccess.value = false;
          writeMessage.value = failureMessage(reason, message, fallback);
          return false;
        },
      );
    } catch (e) {
      AppLog.d('❌ priceList write Error: $e');
      writeSuccess.value = false;
      writeMessage.value = fallback;
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}
