import 'package:get/get.dart';
import 'package:store_go_app/config/repository/return_policy_repository.dart';
import 'package:store_go_app/core/model/return_policy_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `RET-02` — THE RETURN WINDOW ON THE PHONE: the figure the storefront refund gate enforces, and the
/// reasons it can never bound.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// `ApiResponser::error()` answers HTTP **200** with `{"status": 0}`; 401 has to be passed explicitly
/// and this door deliberately never passes it, because this app force-clears its session on a 401 and
/// a driver's token touching an admin door would log a merchant out of everything. So the transport
/// succeeds while the operation does not, and `apiRefused(data)` is the first question asked. A
/// refusal is most often `no_store` (an operator who named none) or `not_authorised`.
///
/// -----------------------------------------------------------------------------------------------
/// ERROR BEFORE A READABLE VIEW
/// -----------------------------------------------------------------------------------------------
///
/// A failed fetch leaves no window to show. Showing a merchant "14 days" (the default) when the read
/// actually failed would be a figure they could act on wrongly, so [errorMessage] is kept separately
/// and the screen renders the error first rather than a defaulted window.
class ReturnPolicyController extends GetxController {
  ReturnPolicyController({ReturnPolicyRepository? repository})
      : _repository = repository ?? ReturnPolicyRepository();

  final ReturnPolicyRepository _repository;

  final Rx<ReturnPolicyView> view = ReturnPolicyView.empty().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  /// Write state, kept apart from [isLoading]/[errorMessage] so a save's progress and its outcome never
  /// overwrite the read's own loading/error signals. [writeMessage] carries the server's own sentence
  /// (the `saved` confirmation or a refusal) for a snackbar; [writeSuccess] says which it was.
  final RxBool isSaving = false.obs;
  final RxString writeMessage = ''.obs;
  final RxBool writeSuccess = false.obs;

  bool get hasData => view.value.readable;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Load the return policy.
  Future<void> load() async {
    if (!hasData) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.returnPolicy();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — the server's own sentence is the honest thing to print.
            errorMessage.value = apiMessage(data, fallback: 'return_policy_failed'.tr);
            if (!hasData) {
              view.value = ReturnPolicyView.empty();
            }
            return;
          }

          view.value = ReturnPolicyView.fromData(apiValueAt(data, ['data']));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadReturnPolicy onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'return_policy_failed'.tr);
          if (!hasData) {
            view.value = ReturnPolicyView.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadReturnPolicy Error: $e');
      errorMessage.value = 'return_policy_failed'.tr;
      if (!hasData) {
        view.value = ReturnPolicyView.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }

  /// SET the return window. Returns true only when the server confirmed the write; [writeMessage] then
  /// carries the `saved` sentence and [view] holds the figure the server read back through the one
  /// authority (so the fallback and ceiling are the server's, never a client guess). A refusal (HTTP
  /// 200 + `status: 0`, most often `invalid_window`, `not_authorised` or `no_store`) is checked at
  /// `onSuccess` because this door never sends a 401. [fallback] is ALREADY TRANSLATED by the caller
  /// (`'...'.tr`), not a key — so every `.tr` in this surface stays a literal at its call site, which
  /// the `.tr`-on-non-literal census pins.
  Future<bool> save(int days, String fallback) async {
    if (isSaving.value) {
      return false;
    }
    isSaving.value = true;
    writeMessage.value = '';
    writeSuccess.value = false;

    try {
      final result = await _repository.updateReturnWindow(days);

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

          // The write door answers the read envelope, so adopt it — the screen then shows the figure
          // the gate will enforce, not what was posted.
          view.value = ReturnPolicyView.fromData(apiValueAt(data, ['data']));
          writeSuccess.value = true;
          writeMessage.value = apiMessage(data, fallback: fallback);
          return true;
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ saveReturnPolicy onFailure: $reason $message');
          writeSuccess.value = false;
          writeMessage.value = failureMessage(reason, message, fallback);
          return false;
        },
      );
      return outcome;
    } catch (e) {
      AppLog.d('❌ saveReturnPolicy Error: $e');
      writeSuccess.value = false;
      writeMessage.value = fallback;
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}
