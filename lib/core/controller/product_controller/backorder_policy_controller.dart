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

  /// Write state, kept apart from [isLoading]/[errorMessage] so a save's progress and its outcome
  /// never overwrite the read's own loading/error signals. [writeMessage] carries the server's own
  /// sentence (the `saved` confirmation or a refusal) for a snackbar; [writeSuccess] says which.
  final RxBool isSaving = false.obs;
  final RxString writeMessage = ''.obs;
  final RxBool writeSuccess = false.obs;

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

  /// SET the store's default backorder choice. Returns true only when the server confirmed the write;
  /// [page] then holds the state the server read back through the one authority, and [writeMessage]
  /// carries the `saved` sentence. A refusal (HTTP 200 + `status: 0`, most often `invalid_choice`,
  /// `not_authorised` or `no_store`) is checked at `onSuccess` because this door never sends a 401.
  /// [fallback] is ALREADY TRANSLATED by the caller (`'...'.tr`), not a key — so every `.tr` on this
  /// surface stays a literal at its call site, which the `.tr`-on-non-literal census pins.
  Future<bool> setDefault(String choice, String fallback) async {
    return _write(() => _repository.setDefault(choice), fallback);
  }

  /// PROMISE a restock date for one product, or clear it with an empty [date]. Returns true only on a
  /// confirmed write; [page] then carries the refreshed policy. The product id rides the route, never
  /// the body. Refusals (`date_in_past`, `date_too_far`, `invalid_date`, `product_not_in_store`,
  /// `unknown_product`, `not_authorised`, `no_store`) arrive at `onSuccess`. [fallback] is already
  /// translated by the caller.
  Future<bool> promise(int productId, String date, String fallback) async {
    return _write(() => _repository.promiseDate(productId, date), fallback);
  }

  /// The shared write flow for both doors: run the request, adopt the refreshed policy on a confirmed
  /// write, and surface the server's sentence either way. The two doors differ only in the request
  /// they send, so the refusal handling, the envelope adoption and the write-state signals live here.
  Future<bool> _write(Future<Result<Map<String, dynamic>>> Function() request, String fallback) async {
    if (isSaving.value) {
      return false;
    }
    isSaving.value = true;
    writeMessage.value = '';
    writeSuccess.value = false;

    try {
      final result = await request();

      // `fold<bool>` is pinned so the result's static type is `bool`, not the `FutureOr<bool>` the
      // async context would otherwise widen it to inside this `try` (which the analyzer flags as an
      // unawaited Future). The callbacks are synchronous.
      final bool outcome = result.fold<bool>(
        onSuccess: (data) {
          if (apiRefused(data)) {
            writeSuccess.value = false;
            writeMessage.value = apiMessage(data, fallback: fallback);
            return false;
          }

          // The write door answers the read envelope, so adopt it — the screen then shows the state
          // the gate will enforce, read back through the one authority, not what was posted.
          page.value = BackorderPolicyPage.fromData(jsonMap(apiValueAt(data, ['data'])));
          writeSuccess.value = true;
          writeMessage.value = apiMessage(data, fallback: fallback);
          return true;
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ writeBackorderPolicy onFailure: $reason $message');
          writeSuccess.value = false;
          writeMessage.value = failureMessage(reason, message, fallback);
          return false;
        },
      );
      return outcome;
    } catch (e) {
      AppLog.d('❌ writeBackorderPolicy Error: $e');
      writeSuccess.value = false;
      writeMessage.value = fallback;
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}
