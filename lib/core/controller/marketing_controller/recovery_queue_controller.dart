import 'package:get/get.dart';
import 'package:store_go_app/config/repository/recovery_repository.dart';
import 'package:store_go_app/core/model/recovery_queue.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `MKT-007` — THE RECOVERY QUEUE ON THE PHONE: the abandoned baskets and unfinished payments worth
/// recovering, and the plain statement that nothing is being chased.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// `ApiResponser::error()` answers HTTP **200** with `{"status": 0}`; 401 has to be passed explicitly
/// and this door deliberately never passes it, because this app force-clears its session on a 401 and
/// a driver's token touching an admin door would log a merchant out of everything. So the transport
/// succeeds while the operation does not, and `apiRefused(data)` is the first question asked.
///
/// -----------------------------------------------------------------------------------------------
/// ERROR BEFORE EMPTY
/// -----------------------------------------------------------------------------------------------
///
/// A failed fetch also leaves the queue empty. Telling a merchant their store has no recoverable
/// baskets when the request failed is a lie they would act on. So [errorMessage] is kept separately
/// from a readable empty queue and the screen renders the error first.
class RecoveryQueueController extends GetxController {
  RecoveryQueueController({RecoveryRepository? repository})
      : _repository = repository ?? RecoveryRepository();

  final RecoveryRepository _repository;

  final Rx<RecoveryQueue> queue = RecoveryQueue.empty().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasAnything => queue.value.candidates.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Load the queue. [limit] and [offset] page the read; the server bounds them.
  Future<void> load({int? limit, int? offset}) async {
    if (!hasAnything) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.queue(limit: limit, offset: offset);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — most often `Abandon Cart` withheld, or an operator with
            // no store selected. The server's own sentence is the honest thing to print; it is the
            // same vocabulary the web screen prints.
            errorMessage.value = apiMessage(data, fallback: 'recovery_queue_failed'.tr);
            if (!hasAnything) {
              queue.value = RecoveryQueue.empty();
            }
            return;
          }

          queue.value = RecoveryQueue.fromData(apiValueAt(data, ['data']));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadRecoveryQueue onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'recovery_queue_failed'.tr);
          if (!hasAnything) {
            queue.value = RecoveryQueue.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadRecoveryQueue Error: $e');
      errorMessage.value = 'recovery_queue_failed'.tr;
      if (!hasAnything) {
        queue.value = RecoveryQueue.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}
